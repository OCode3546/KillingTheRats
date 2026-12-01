/* watch.c — real-time protection: debounce file-change notifications from
 * the OS watcher (platform/watch_*.c) and scan settled files on a small pool
 * of threads that share the engine.
 *
 *   OS event ──► entry PENDING ──(size+mtime unchanged for settle_ms)──► QUEUED
 *        ▲                                                               │
 *        └── changed again while SCANNING (dirty) ◄── SCANNING ◄─────────┘
 *                                                       │
 *                                                       ▼
 *                                         DONE (remembers size+mtime, so a
 *                                         later event without a real change
 *                                         doesn't scan the file again)
 */
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"
#include "platform/platform.h"

#define BUCKETS        1024u
#define TICK_MS        200u
#define GC_EVERY_MS    5000u
#define DONE_TTL_MS    (10u * 60u * 1000u)
#define MAX_PER_TICK   512
#define MAX_THREADS    16u
#define DEFAULT_SETTLE 2000u

typedef enum { ST_PENDING, ST_QUEUED, ST_SCANNING, ST_DONE } entry_state;

typedef struct watch_entry {
    struct watch_entry *next;  /* hash chain */
    struct watch_entry *qnext; /* scan queue */
    char         *path;
    uint32_t      hash;
    entry_state   state;
    int           dirty; /* changed again while being scanned */
    uint64_t      last_event_ms;
    uint64_t      stable_since_ms;
    int           seen_valid;
    uint64_t      seen_size, seen_mtime;
    int           scanned_valid;
    uint64_t      scanned_size, scanned_mtime;
    uint64_t      done_ms;
} watch_entry;

struct hs_watcher {
    hs_engine     *e;
    hs_watch_cb    cb;
    void          *user;
    uint32_t       settle_ms;
    uint64_t       max_file_size;
    int            report_clean;
    char         **exclusions; /* NULL-terminated copy */
    char          *vault;
    hs_behavior   *bh;         /* NULL when behavior detection is off; guarded by mu */

    hs_plat_watch *pw;
    hs_mutex       mu;
    hs_cond        cv_timer;
    hs_cond        cv_work;
    watch_entry         *buckets[BUCKETS];
    watch_entry         *qhead, *qtail;
    int            stop;

    hs_thread      timer;
    int            timer_started;
    hs_thread      workers[MAX_THREADS];
    uint32_t       nworkers;
};

/* ------------------------------------------------------------ filters ---- */

static int ends_with_ci(const char *s, size_t n, const char *suffix) {
    size_t m = strlen(suffix);
    if (n < m) return 0;
    for (size_t i = 0; i < m; i++) {
        char a = s[n - m + i], b = suffix[i];
        if (a >= 'A' && a <= 'Z') a = (char)(a - 'A' + 'a');
        if (a != b) return 0;
    }
    return 1;
}

/* Browsers write downloads under a temporary name (or, Safari, inside a
 * "*.download" folder) and rename them when complete. */
static int is_temporary(const char *path) {
    static const char *const suffixes[] = { ".crdownload", ".part", ".partial", ".download", ".opdownload" };
    const char *seg = path;
    for (const char *p = path;; p++) {
        if (*p == '/' || *p == '\\' || *p == '\0') {
            size_t n = (size_t)(p - seg);
            for (size_t i = 0; i < sizeof suffixes / sizeof suffixes[0]; i++) {
                if (ends_with_ci(seg, n, suffixes[i])) return 1;
            }
            if (*p == '\0') {
                return n == 9 && memcmp(seg, ".DS_Store", 9) == 0;
            }
            seg = p + 1;
        }
    }
}

static int is_ignored(const hs_watcher *w, const char *path) {
    if (!path || !*path) return 1;
    if (w->vault && hs_plat_path_has_prefix(path, w->vault)) return 1;
    if (w->exclusions) {
        for (char **ex = w->exclusions; *ex; ex++) {
            if (**ex && hs_plat_path_has_prefix(path, *ex)) return 1;
        }
    }
    return is_temporary(path);
}

/* ------------------------------------------------------------ table ------ */

static uint32_t fnv1a(const char *s) {
    uint32_t h = 2166136261u;
    for (; *s; s++) {
        h ^= (unsigned char)*s;
        h *= 16777619u;
    }
    return h;
}

/* Caller holds w->mu. */
static watch_entry *find(hs_watcher *w, const char *path, uint32_t h) {
    for (watch_entry *it = w->buckets[h % BUCKETS]; it; it = it->next) {
        if (it->hash == h && strcmp(it->path, path) == 0) return it;
    }
    return NULL;
}

static void unlink_entry(hs_watcher *w, watch_entry *e) {
    watch_entry **pp = &w->buckets[e->hash % BUCKETS];
    while (*pp && *pp != e) pp = &(*pp)->next;
    if (*pp) *pp = e->next;
    free(e->path);
    free(e);
}

static void enqueue(hs_watcher *w, watch_entry *e) {
    e->state = ST_QUEUED;
    e->qnext = NULL;
    if (w->qtail) w->qtail->qnext = e;
    else w->qhead = e;
    w->qtail = e;
    hs_cond_signal(&w->cv_work);
}

static void on_path(hs_watcher *w, const char *path) {
    if (is_ignored(w, path)) return;
    uint32_t h = fnv1a(path);
    uint64_t now = hs_plat_now_ms();
    hs_mutex_lock(&w->mu);
    if (!w->stop) {
        watch_entry *e = find(w, path, h);
        if (!e) {
            e = (watch_entry *)calloc(1, sizeof *e);
            if (e) e->path = hs_strdup(path);
            if (e && e->path) {
                e->hash = h;
                e->state = ST_PENDING;
                e->stable_since_ms = now;
                e->next = w->buckets[h % BUCKETS];
                w->buckets[h % BUCKETS] = e;
            } else {
                free(e);
                e = NULL;
            }
        }
        if (e) {
            e->last_event_ms = now;
            if (e->state == ST_DONE) {
                e->state = ST_PENDING;
                e->stable_since_ms = now;
            } else if (e->state == ST_SCANNING) {
                e->dirty = 1;
            }
        }
    }
    hs_mutex_unlock(&w->mu);
}

static void on_plat_event(const char *path, void *user) { on_path((hs_watcher *)user, path); }

/* ------------------------------------------------------------ timer ------ */

static void timer_main(void *arg) {
    hs_watcher *w = (hs_watcher *)arg;
    char *batch[MAX_PER_TICK];
    uint64_t last_gc = hs_plat_now_ms();

    hs_mutex_lock(&w->mu);
    while (!w->stop) {
        hs_cond_wait_ms(&w->cv_timer, &w->mu, TICK_MS);
        if (w->stop) break;
        uint64_t now = hs_plat_now_ms();

        /* Collect pending paths that had no event in the last tick. */
        int n = 0;
        for (uint32_t b = 0; b < BUCKETS && n < MAX_PER_TICK; b++) {
            for (watch_entry *e = w->buckets[b]; e && n < MAX_PER_TICK; e = e->next) {
                if (e->state == ST_PENDING && now - e->last_event_ms >= TICK_MS) {
                    char *copy = hs_strdup(e->path);
                    if (copy) batch[n++] = copy;
                }
            }
        }
        hs_mutex_unlock(&w->mu);

        for (int i = 0; i < n; i++) {
            hs_plat_stat st;
            int err = hs_plat_lstat_path(batch[i], &st);
            uint32_t h = fnv1a(batch[i]);
            now = hs_plat_now_ms();
            hs_mutex_lock(&w->mu);
            watch_entry *e = find(w, batch[i], h);
            if (e && e->state == ST_PENDING) {
                if (err != 0 || !st.exists || !st.is_regular || st.is_link || st.is_cloud) {
                    unlink_entry(w, e); /* deleted, a folder, a link, or a placeholder */
                } else if (!e->seen_valid || st.size != e->seen_size || st.mtime_ns != e->seen_mtime) {
                    e->seen_valid = 1;
                    e->seen_size = st.size;
                    e->seen_mtime = st.mtime_ns;
                    e->stable_since_ms = now;
                } else if (now - e->stable_since_ms >= w->settle_ms && now - e->last_event_ms >= w->settle_ms) {
                    if (e->scanned_valid && e->scanned_size == st.size && e->scanned_mtime == st.mtime_ns) {
                        e->state = ST_DONE; /* already scanned exactly this content */
                        e->done_ms = now;
                    } else {
                        enqueue(w, e);
                    }
                }
            }
            hs_mutex_unlock(&w->mu);
            free(batch[i]);
        }

        hs_mutex_lock(&w->mu);
        now = hs_plat_now_ms();
        if (now - last_gc >= GC_EVERY_MS) {
            last_gc = now;
            for (uint32_t b = 0; b < BUCKETS; b++) {
                watch_entry *e = w->buckets[b];
                while (e) {
                    watch_entry *next = e->next;
                    if (e->state == ST_DONE && now - e->done_ms >= DONE_TTL_MS) unlink_entry(w, e);
                    e = next;
                }
            }
        }
    }
    hs_mutex_unlock(&w->mu);
}

/* ------------------------------------------------------------ workers ---- */

static hs_watch_event *new_event(int type, const char *path, uint64_t size) {
    hs_watch_event *ev = (hs_watch_event *)calloc(1, sizeof *ev);
    if (!ev) return NULL;
    ev->type = type;
    ev->path = hs_strdup(path);
    ev->size = size;
    ev->quarantine_status = -1;
    if (!ev->path) {
        free(ev);
        return NULL;
    }
    return ev;
}

static char *dup_or_null(const char *s) { return s ? hs_strdup(s) : NULL; }

/* Ransomware behavior: what the settled file looks like (behavior.c). Uses
 * its own descriptor because pread moves the file pointer on Windows. */
static int classify_one(const hs_watcher *w, const char *path, const hs_plat_stat *st) {
    if (!w->bh || !st->exists || !st->is_regular || st->is_link || st->is_cloud) return HS_BH_NONE;
    int kind = hs_behavior_classify(path, -1, st->size); /* name checks */
    if (kind != HS_BH_NONE) return kind;
    int fd = -1;
    if (hs_plat_open_read(path, &fd) != 0) return HS_BH_NONE;
    kind = hs_behavior_classify(path, fd, st->size);
    hs_plat_close(fd);
    return kind;
}

/* Scans one file. Returns the event to deliver (or NULL) and sets *gone when
 * the file was moved into the vault. */
static hs_watch_event *scan_one(hs_watcher *w, const char *path, const hs_plat_stat *st, int *gone) {
    *gone = 0;
    if (!st->exists || !st->is_regular || st->is_link || st->is_cloud) return NULL;
    if (w->max_file_size && st->size > w->max_file_size) return NULL;

    int fd = -1;
    int oserr = hs_plat_open_read(path, &fd);
    if (oserr != 0) {
        if (oserr == ENOENT) return NULL; /* deleted meanwhile */
        hs_watch_event *ev = new_event(HS_WATCH_ERROR, path, st->size);
        if (ev) {
            ev->error_code = oserr;
            ev->error_message = dup_or_null(hs_plat_strerror(oserr));
        }
        return ev;
    }
    hs_hit hit;
    cl_error_t rc = hs_scan_fd(w->e, fd, path, st->size, &hit);
    hs_plat_close(fd);

    if (rc == CL_CLEAN) return w->report_clean ? new_event(HS_WATCH_CLEAN, path, st->size) : NULL;

    if (rc != CL_VIRUS) {
        hs_watch_event *ev = new_event(HS_WATCH_ERROR, path, st->size);
        if (ev) {
            ev->error_code = (int)rc;
            ev->error_message = dup_or_null(cl_strerror(rc));
        }
        return ev;
    }

    hs_watch_event *ev = new_event(HS_WATCH_THREAT, path, st->size);
    if (!ev) return NULL;
    ev->threat_name = hs_strdup(hit.name);
    ev->source = hit.source;
    ev->severity = hit.severity;
    if (w->vault && hit.severity == HS_SEVERITY_THREAT) {
        char name[64], sha[65];
        hs_status qs = hs_quarantine_ex(path, w->vault, name, sha);
        ev->quarantine_status = (int)qs;
        if (qs == HS_OK) {
            ev->vault_name = hs_strdup(name);
            ev->sha256 = hs_strdup(sha);
            *gone = 1;
        } else {
            ev->error_message = dup_or_null(hs_status_str(qs));
        }
    }
    return ev;
}

static void worker_main(void *arg) {
    hs_watcher *w = (hs_watcher *)arg;
    hs_mutex_lock(&w->mu);
    for (;;) {
        while (!w->stop && !w->qhead) hs_cond_wait_ms(&w->cv_work, &w->mu, 1000);
        if (w->stop) break;

        watch_entry *e = w->qhead;
        w->qhead = e->qnext;
        if (!w->qhead) w->qtail = NULL;
        e->qnext = NULL;
        e->state = ST_SCANNING;
        e->dirty = 0;
        char *path = hs_strdup(e->path);
        uint32_t h = e->hash;
        hs_mutex_unlock(&w->mu);

        hs_watch_event *ev = NULL, *alert = NULL;
        hs_plat_stat st;
        int gone = 0, kind = HS_BH_NONE;
        memset(&st, 0, sizeof st);
        if (path && hs_plat_lstat_path(path, &st) == 0) {
            kind = classify_one(w, path, &st); /* before a threat is moved into the vault */
            ev = scan_one(w, path, &st, &gone);
        }

        hs_mutex_lock(&w->mu);
        watch_entry *cur = path ? find(w, path, h) : NULL;
        if (!cur) cur = e; /* only the timer unlinks, and never while SCANNING */
        if (gone || !st.exists) {
            unlink_entry(w, cur);
        } else {
            cur->scanned_valid = 1;
            cur->scanned_size = st.size;
            cur->scanned_mtime = st.mtime_ns;
            uint64_t now = hs_plat_now_ms();
            if (cur->dirty) {
                cur->state = ST_PENDING;
                cur->stable_since_ms = now;
                cur->last_event_ms = now;
            } else {
                cur->state = ST_DONE;
                cur->done_ms = now;
            }
        }
        char *dir = NULL;
        uint32_t nfiles = 0;
        int nnotes = 0;
        if (kind != HS_BH_NONE && w->bh &&
            hs_behavior_record(w->bh, path, kind, hs_plat_now_ms(), &dir, &nfiles, &nnotes)) {
            alert = new_event(HS_WATCH_BEHAVIOR, dir ? dir : path, 0);
            if (alert) {
                alert->threat_name = hs_strdup(nnotes ? "Behavior.Ransomware.EncryptionWithNote"
                                                      : "Behavior.Ransomware.MassEncryption");
                alert->source = HS_SOURCE_BEHAVIOR;
                alert->severity = HS_SEVERITY_SUSPICIOUS;
                alert->file_count = nfiles;
                alert->note_count = (uint32_t)nnotes;
            }
        }
        free(dir);
        hs_mutex_unlock(&w->mu);

        if (ev) w->cb(ev, w->user); /* the receiver owns ev */
        if (alert) w->cb(alert, w->user);
        free(path);
        hs_mutex_lock(&w->mu);
    }
    hs_mutex_unlock(&w->mu);
}

/* ------------------------------------------------------------ public ----- */

void hs_watch_opts_init(hs_watch_opts *opts) {
    if (!opts) return;
    memset(opts, 0, sizeof *opts);
    opts->settle_ms = DEFAULT_SETTLE;
    opts->threads = 2;
    opts->report_clean = 1;
    opts->behavior = 1;
    opts->behavior_threshold = 20;
    opts->behavior_window_ms = 30000;
}

static void free_watcher(hs_watcher *w) {
    for (uint32_t b = 0; b < BUCKETS; b++) {
        watch_entry *e = w->buckets[b];
        while (e) {
            watch_entry *next = e->next;
            free(e->path);
            free(e);
            e = next;
        }
    }
    if (w->exclusions) {
        for (char **ex = w->exclusions; *ex; ex++) free(*ex);
        free(w->exclusions);
    }
    free(w->vault);
    hs_behavior_free(w->bh);
    hs_cond_destroy(&w->cv_work);
    hs_cond_destroy(&w->cv_timer);
    hs_mutex_destroy(&w->mu);
    free(w);
}

static void stop_threads(hs_watcher *w) {
    hs_mutex_lock(&w->mu);
    w->stop = 1;
    hs_cond_broadcast(&w->cv_timer);
    hs_cond_broadcast(&w->cv_work);
    hs_mutex_unlock(&w->mu);
    if (w->timer_started) hs_thread_join(&w->timer);
    for (uint32_t i = 0; i < w->nworkers; i++) hs_thread_join(&w->workers[i]);
}

hs_status hs_watch_start(hs_engine *e, const char **paths, int npaths, const hs_watch_opts *opts,
                         hs_watch_cb cb, void *user, hs_watcher **out) {
    if (!out) return HS_ERR_ARGS;
    *out = NULL;
    if (!e || !e->cl || !cb || npaths < 0 || (npaths > 0 && !paths)) return HS_ERR_ARGS;
    for (int i = 0; i < npaths; i++) {
        hs_plat_stat st;
        if (!paths[i] || !*paths[i]) return HS_ERR_ARGS;
        if (hs_plat_stat_path(paths[i], &st) != 0 || !st.exists || !st.is_dir) return HS_ERR_NOT_FOUND;
    }

    hs_watch_opts defaults;
    if (!opts) {
        hs_watch_opts_init(&defaults);
        opts = &defaults;
    }

    hs_watcher *w = (hs_watcher *)calloc(1, sizeof *w);
    if (!w) return HS_ERR_NOMEM;
    w->e = e;
    w->cb = cb;
    w->user = user;
    w->settle_ms = opts->settle_ms;
    w->max_file_size = opts->max_file_size;
    w->report_clean = opts->report_clean;
    hs_mutex_init(&w->mu);
    hs_cond_init(&w->cv_timer);
    hs_cond_init(&w->cv_work);

    int oom = 0;
    if (opts->quarantine_dir && *opts->quarantine_dir) {
        w->vault = hs_strdup(opts->quarantine_dir);
        oom |= !w->vault;
    }
    if (opts->exclusions) {
        size_t n = 0;
        while (opts->exclusions[n]) n++;
        w->exclusions = (char **)calloc(n + 1, sizeof(char *));
        oom |= !w->exclusions;
        for (size_t i = 0; w->exclusions && i < n; i++) {
            w->exclusions[i] = hs_strdup(opts->exclusions[i]);
            oom |= !w->exclusions[i];
        }
    }
    if (opts->behavior) {
        w->bh = hs_behavior_new(opts->behavior_threshold ? opts->behavior_threshold : 20,
                                opts->behavior_window_ms ? opts->behavior_window_ms : 30000);
        oom |= !w->bh;
    }
    if (oom) {
        free_watcher(w);
        return HS_ERR_NOMEM;
    }

    uint32_t threads = opts->threads == 0 ? 1 : (opts->threads > MAX_THREADS ? MAX_THREADS : opts->threads);
    int terr = hs_thread_start(&w->timer, timer_main, w);
    w->timer_started = terr == 0;
    for (uint32_t i = 0; terr == 0 && i < threads; i++) {
        terr = hs_thread_start(&w->workers[i], worker_main, w);
        if (terr == 0) w->nworkers++;
    }
    if (terr != 0) {
        stop_threads(w);
        free_watcher(w);
        return HS_ERR_INIT;
    }

    if (npaths > 0) {
        int rc = hs_plat_watch_start(paths, npaths, on_plat_event, w, &w->pw);
        if (rc != 0) {
            stop_threads(w);
            free_watcher(w);
            if (rc == ENOSYS) return HS_ERR_UNSUPPORTED;
            if (rc == ENOENT || rc == ENOTDIR) return HS_ERR_NOT_FOUND;
            if (rc == ENOMEM) return HS_ERR_NOMEM;
            return HS_ERR_IO;
        }
    }
    *out = w;
    return HS_OK;
}

hs_status hs_watch_notify(hs_watcher *w, const char *path) {
    if (!w || !path || !*path) return HS_ERR_ARGS;
    on_path(w, path);
    return HS_OK;
}

void hs_watch_stop(hs_watcher *w) {
    if (!w) return;
    if (w->pw) hs_plat_watch_stop(w->pw); /* no more OS events after this */
    w->pw = NULL;
    stop_threads(w);
    free_watcher(w);
}

void hs_watch_event_free(hs_watch_event *ev) {
    if (!ev) return;
    free(ev->path);
    free(ev->threat_name);
    free(ev->vault_name);
    free(ev->sha256);
    free(ev->error_message);
    free(ev);
}
