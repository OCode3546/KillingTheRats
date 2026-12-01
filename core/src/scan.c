/* scan.c — directory walk + scan loop + event emission.
 *
 * The walk runs on the calling thread and every event is delivered on it
 * (the FFI bridge relies on that). Files are scanned either right there
 * (threads == 1) or by a small pool of worker threads that share the engine
 * (Phase 10): the walker queues files, workers scan them, and the calling
 * thread turns their results into events and counters. */
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"
#include "platform/platform.h"

#define HS_PROGRESS_INTERVAL_MS 100 /* ~10 progress events per second */
#define HS_MAX_SCAN_THREADS 8
#define HS_JOBS_PER_THREAD 4

/* libclamav reads the file through this callback instead of receiving our
 * descriptor: on Windows a CRT descriptor is only valid inside the C runtime
 * that opened it, and the official libclamav.dll links the release CRT while
 * Debug builds of the core (and of the Flutter plugin) link the debug one.
 * Passing the fd across crashed every scan with 0xc0000409. */
static off_t map_pread(void *handle, void *buf, size_t count, off_t offset) {
    if (offset < 0) return (off_t)-1;
    long long got = hs_plat_pread((int)(intptr_t)handle, buf, count, (uint64_t)offset);
    return got < 0 ? (off_t)-1 : (off_t)got;
}

/* off_t is 32-bit on Windows; libclamav skips files this large anyway. */
#define HS_MAP_MAX ((uint64_t)0x7fffffff)

static cl_error_t scan_clamav(hs_engine *e, int fd, const char *path, uint64_t size, const char **name,
                              struct cl_scan_options *opts) {
    unsigned long scanned = 0;
    if (size == 0) return CL_CLEAN; /* nothing to match; the hash lists still run */
    cl_fmap_t *map = cl_fmap_open_handle((void *)(intptr_t)fd, 0, (size_t)(size > HS_MAP_MAX ? HS_MAP_MAX : size),
                                         map_pread, 1);
    if (!map) return CL_EMEM;
    cl_error_t rc = cl_scanmap_callback(map, path, name, &scanned, e->cl, opts, NULL);
    cl_fmap_close(map);
    return rc;
}

cl_error_t hs_scan_fd(hs_engine *e, int fd, const char *path, uint64_t size, hs_hit *hit) {
    struct cl_scan_options opts;
    memset(&opts, 0, sizeof opts);
    opts.general = CL_SCAN_GENERAL_HEURISTICS;
    opts.parse = ~0u; /* look inside archives, PDFs, Office files, ... */

    const char *name = NULL;
    hs_rwlock_rdlock(&e->lock);
    cl_error_t rc = scan_clamav(e, fd, path, size, &name, &opts);
    if (rc == CL_VIRUS && hit) {
        snprintf(hit->name, sizeof hit->name, "%s", name ? name : "Unknown");
        hit->source = HS_SOURCE_CLAMAV;
        hit->severity = HS_SEVERITY_THREAT;
    } else if (rc == CL_CLEAN && hit && hs_layers_scan(e, fd, size, hit)) {
        rc = CL_VIRUS;
    }
    hs_rwlock_rdunlock(&e->lock);
    return rc;
}

/* ------------------------------------------------------------ one file --- */

enum { R_CLEAN, R_CACHED, R_THREAT, R_ERROR, R_DROPPED };

typedef struct {
    int         kind;
    char       *path; /* owned (pool mode) or borrowed (single mode) */
    uint64_t    size;
    hs_hit      hit;
    const char *message; /* static strings only */
    int         code;
} file_result;

typedef struct {
    hs_engine     *e;
    hs_scan_cache *cache;
    uint64_t       fp;
} file_env;

static int cancelled(hs_engine *e) { return hs_atomic_load(&e->cancel) != 0; }

/* Waits while the engine is paused. 0 to go on, 1 if cancelled meanwhile. */
static int wait_while_paused(hs_engine *e) {
    while (hs_atomic_load(&e->paused)) {
        if (cancelled(e)) return 1;
        hs_plat_sleep_ms(100);
    }
    return cancelled(e);
}

/* Scans one file without emitting anything. Thread-safe. */
static void scan_one(const file_env *env, const char *path, uint64_t size, file_result *r) {
    memset(r, 0, sizeof *r);
    r->size = size;
    if (wait_while_paused(env->e)) {
        r->kind = R_DROPPED;
        return;
    }

    hs_plat_stat st;
    memset(&st, 0, sizeof st); /* only read when have_stat; silences MSVC C4701 */
    int have_stat = env->cache && hs_plat_stat_path(path, &st) == 0;

    int fd = -1;
    int oserr = hs_plat_open_read(path, &fd);
    if (oserr != 0) {
        r->kind = R_ERROR;
        r->message = hs_plat_strerror(oserr);
        r->code = oserr;
        return;
    }

    unsigned char known[32], now[32];
    int hashed = 0;
    if (have_stat && hs_cache_lookup(env->cache, path, st.size, st.mtime_ns, env->fp, known)) {
        hashed = hs_sha256_fd(fd, now) == 0;
        if (hashed && memcmp(known, now, 32) == 0) {
            hs_plat_close(fd);
            r->kind = R_CACHED;
            return;
        }
    }

    cl_error_t rc = hs_scan_fd(env->e, fd, path, size, &r->hit);
    if (rc == CL_CLEAN) {
        r->kind = R_CLEAN;
        if (have_stat && (hashed || hs_sha256_fd(fd, now) == 0)) {
            hs_cache_put(env->cache, path, st.size, st.mtime_ns, env->fp, now);
        }
    } else if (rc == CL_VIRUS) {
        r->kind = R_THREAT;
    } else {
        r->kind = R_ERROR;
        r->message = cl_strerror(rc);
        r->code = (int)rc;
    }
    hs_plat_close(fd);
}

/* ------------------------------------------------------------ context ---- */

struct pool;

typedef struct {
    hs_engine          *e;
    const hs_scan_opts *opts;
    hs_event_cb         cb;
    void               *user;
    hs_event            counters; /* running totals; type/path filled per emit */
    uint64_t            last_progress_ms;
    int                 cancelled;
    file_env            env;
    struct pool        *pool; /* NULL: scan on this thread */
} scan_ctx;

static void emit_hit(scan_ctx *c, hs_event_type type, const char *path, const hs_hit *hit,
                     const char *message, int code) {
    if (!c->cb) return;
    hs_event ev = c->counters;
    ev.type = type;
    ev.path = path;
    ev.threat_name = hit ? hit->name : NULL;
    ev.error_message = message;
    ev.error_code = code;
    ev.source = hit ? hit->source : HS_SOURCE_CLAMAV;
    ev.severity = hit ? hit->severity : HS_SEVERITY_THREAT;
    c->cb(&ev, c->user);
}

static void emit(scan_ctx *c, hs_event_type type, const char *path, const char *message, int code) {
    emit_hit(c, type, path, NULL, message, code);
}

static void maybe_progress(scan_ctx *c, const char *path, int force) {
    uint64_t now = hs_plat_now_ms();
    if (force || now - c->last_progress_ms >= HS_PROGRESS_INTERVAL_MS) {
        c->last_progress_ms = now;
        emit(c, HS_EVT_PROGRESS, path, NULL, 0);
    }
}

/* Turns a result into counters and an event (calling thread only). */
static void deliver(scan_ctx *c, const file_result *r) {
    switch (r->kind) {
    case R_CACHED:
        c->counters.files_cached++;
        /* fall through: a cached file counts as scanned and clean */
    case R_CLEAN:
        c->counters.files_scanned++;
        c->counters.bytes_scanned += r->size;
        emit(c, HS_EVT_FILE_CLEAN, r->path, NULL, 0);
        break;
    case R_THREAT:
        c->counters.files_scanned++;
        c->counters.bytes_scanned += r->size;
        c->counters.threats_found++;
        emit_hit(c, HS_EVT_THREAT, r->path, &r->hit, NULL, 0);
        break;
    case R_ERROR:
        c->counters.errors++;
        emit(c, HS_EVT_FILE_ERROR, r->path, r->message, r->code);
        break;
    default: /* dropped after a cancel */
        break;
    }
}

/* ------------------------------------------------------------ pool ------- */

typedef struct pool {
    hs_mutex     m;
    hs_cond      has_job;
    hs_cond      has_result;
    char       **jobs;      /* ring of paths */
    uint64_t    *job_sizes;
    size_t       jcap, jhead, jcount;
    file_result *results;   /* ring; capacity jcap + nthreads covers every job in flight */
    size_t       rcap, rhead, rcount;
    size_t       inflight;
    int          stop;
    hs_thread    threads[HS_MAX_SCAN_THREADS];
    int          nthreads;
    file_env     env;
    int          low_priority;
} pool;

static void worker_main(void *arg) {
    pool *p = (pool *)arg;
    if (p->low_priority) hs_plat_thread_background(1);
    for (;;) {
        hs_mutex_lock(&p->m);
        while (p->jcount == 0 && !p->stop) hs_cond_wait_ms(&p->has_job, &p->m, 200);
        if (p->jcount == 0) {
            hs_mutex_unlock(&p->m);
            break;
        }
        char *path = p->jobs[p->jhead];
        uint64_t size = p->job_sizes[p->jhead];
        p->jhead = (p->jhead + 1) % p->jcap;
        p->jcount--;
        p->inflight++;
        hs_mutex_unlock(&p->m);

        file_result r;
        if (cancelled(p->env.e)) {
            memset(&r, 0, sizeof r);
            r.kind = R_DROPPED;
        } else {
            scan_one(&p->env, path, size, &r);
        }
        r.path = path;

        hs_mutex_lock(&p->m);
        p->results[(p->rhead + p->rcount) % p->rcap] = r;
        p->rcount++;
        p->inflight--;
        hs_cond_broadcast(&p->has_result);
        hs_mutex_unlock(&p->m);
    }
}

static pool *pool_start(const file_env *env, int nthreads, int low_priority) {
    pool *p = (pool *)calloc(1, sizeof *p);
    if (!p) return NULL;
    p->jcap = (size_t)nthreads * HS_JOBS_PER_THREAD;
    p->rcap = p->jcap + (size_t)nthreads;
    p->jobs = (char **)calloc(p->jcap, sizeof *p->jobs);
    p->job_sizes = (uint64_t *)calloc(p->jcap, sizeof *p->job_sizes);
    p->results = (file_result *)calloc(p->rcap, sizeof *p->results);
    if (!p->jobs || !p->job_sizes || !p->results) goto fail;
    p->env = *env;
    p->low_priority = low_priority;
    hs_mutex_init(&p->m);
    hs_cond_init(&p->has_job);
    hs_cond_init(&p->has_result);
    for (int i = 0; i < nthreads; i++) {
        if (hs_thread_start(&p->threads[i], worker_main, p) != 0) break;
        p->nthreads++;
    }
    if (p->nthreads == 0) {
        hs_cond_destroy(&p->has_result);
        hs_cond_destroy(&p->has_job);
        hs_mutex_destroy(&p->m);
        goto fail;
    }
    return p;
fail:
    free(p->jobs);
    free(p->job_sizes);
    free(p->results);
    free(p);
    return NULL;
}

/* Delivers finished results. With `wait`, blocks until at least one result
 * arrives or nothing is left in flight. */
static void pool_drain(scan_ctx *c, int wait) {
    pool *p = c->pool;
    file_result batch[HS_MAX_SCAN_THREADS * (HS_JOBS_PER_THREAD + 1)];
    size_t n = 0;
    hs_mutex_lock(&p->m);
    if (wait) {
        while (p->rcount == 0 && (p->jcount > 0 || p->inflight > 0)) hs_cond_wait_ms(&p->has_result, &p->m, 100);
    }
    while (p->rcount > 0 && n < sizeof batch / sizeof batch[0]) {
        batch[n++] = p->results[p->rhead];
        p->rhead = (p->rhead + 1) % p->rcap;
        p->rcount--;
    }
    hs_mutex_unlock(&p->m);
    for (size_t i = 0; i < n; i++) {
        deliver(c, &batch[i]);
        free(batch[i].path);
    }
}

/* Queues a file, delivering results while the queue is full. */
static int pool_push(scan_ctx *c, const char *path, uint64_t size) {
    pool *p = c->pool;
    char *copy = hs_strdup(path);
    if (!copy) return -1;
    hs_mutex_lock(&p->m);
    while (p->jcount == p->jcap) {
        hs_mutex_unlock(&p->m);
        pool_drain(c, 1);
        hs_mutex_lock(&p->m);
    }
    size_t slot = (p->jhead + p->jcount) % p->jcap;
    p->jobs[slot] = copy;
    p->job_sizes[slot] = size;
    p->jcount++;
    hs_cond_signal(&p->has_job);
    hs_mutex_unlock(&p->m);
    pool_drain(c, 0);
    return 0;
}

/* Delivers everything still queued or in flight, then stops the threads. */
static void pool_finish(scan_ctx *c) {
    pool *p = c->pool;
    for (;;) {
        hs_mutex_lock(&p->m);
        int busy = p->jcount > 0 || p->inflight > 0 || p->rcount > 0;
        hs_mutex_unlock(&p->m);
        if (!busy) break;
        pool_drain(c, 1);
    }
    hs_mutex_lock(&p->m);
    p->stop = 1;
    hs_cond_broadcast(&p->has_job);
    hs_mutex_unlock(&p->m);
    for (int i = 0; i < p->nthreads; i++) hs_thread_join(&p->threads[i]);
    hs_cond_destroy(&p->has_result);
    hs_cond_destroy(&p->has_job);
    hs_mutex_destroy(&p->m);
    free(p->jobs);
    free(p->job_sizes);
    free(p->results);
    free(p);
    c->pool = NULL;
}

/* ------------------------------------------------------------ walk ------- */

static int is_excluded(const scan_ctx *c, const char *path) {
    if (!c->opts->exclusions) return 0;
    for (const char **ex = c->opts->exclusions; *ex; ex++) {
        if (**ex && hs_plat_path_has_prefix(path, *ex)) return 1;
    }
    return 0;
}

static void skip(scan_ctx *c, const char *path, int reason) {
    c->counters.files_skipped++;
    emit(c, HS_EVT_FILE_SKIPPED, path, NULL, reason);
}

static void scan_file(scan_ctx *c, const char *path, uint64_t size) {
    emit(c, HS_EVT_FILE_START, path, NULL, 0);
    maybe_progress(c, path, 0);
    if (c->pool) {
        if (pool_push(c, path, size) == 0) return;
        /* Out of memory: scan it here instead. */
    }
    file_result r;
    scan_one(&c->env, path, size, &r);
    r.path = (char *)path;
    deliver(c, &r);
}

static hs_walk_action on_entry(const hs_walk_entry *we, void *user) {
    scan_ctx *c = (scan_ctx *)user;

    if (cancelled(c->e)) {
        c->cancelled = 1;
        return HS_WALK_STOP;
    }

    switch (we->kind) {
    case HS_WALK_DIR:
        if (we->depth > 0 && is_excluded(c, we->path)) {
            skip(c, we->path, HS_SKIP_EXCLUDED);
            return HS_WALK_SKIP;
        }
        return HS_WALK_CONTINUE;

    case HS_WALK_FILE:
        if (is_excluded(c, we->path)) {
            skip(c, we->path, HS_SKIP_EXCLUDED);
        } else if (c->opts->max_file_size && we->size > c->opts->max_file_size) {
            skip(c, we->path, HS_SKIP_TOO_LARGE);
        } else {
            scan_file(c, we->path, we->size);
        }
        break;

    case HS_WALK_SKIPPED:
        skip(c, we->path, we->code);
        break;

    case HS_WALK_ERROR:
        c->counters.errors++;
        emit(c, HS_EVT_FILE_ERROR, we->path, hs_plat_strerror(we->code), we->code);
        break;
    }

    /* Check again so a cancel during a long file stops before the next one. */
    if (cancelled(c->e)) {
        c->cancelled = 1;
        return HS_WALK_STOP;
    }
    return HS_WALK_CONTINUE;
}

static int thread_count(const hs_scan_opts *o) {
    if (o->threads > 0) return o->threads > HS_MAX_SCAN_THREADS ? HS_MAX_SCAN_THREADS : (int)o->threads;
    int cpus = hs_plat_cpu_count();
    /* Leave a core for the rest of the computer; background scans take half. */
    int n = o->low_priority ? cpus / 2 : cpus - 1;
    if (n < 1) n = 1;
    return n > HS_MAX_SCAN_THREADS ? HS_MAX_SCAN_THREADS : n;
}

hs_status hs_scan_path(hs_engine *e, const char *path, const hs_scan_opts *opts,
                       hs_event_cb cb, void *user) {
    if (!e || !e->cl || !path || !*path) return HS_ERR_ARGS;

    hs_scan_opts defaults;
    if (!opts) {
        hs_scan_opts_init(&defaults);
        opts = &defaults;
    }

    scan_ctx c;
    memset(&c, 0, sizeof c);
    c.e = e;
    c.opts = opts;
    c.cb = cb;
    c.user = user;
    c.last_progress_ms = hs_plat_now_ms();
    c.env.e = e;
    c.env.cache = opts->cache;
    c.env.fp = opts->cache ? hs_engine_fingerprint(e) : 0;

    hs_atomic_store(&e->cancel, 0);

    /* A single file needs no pool. */
    hs_plat_stat root;
    int is_dir = hs_plat_stat_path(path, &root) == 0 && root.is_dir;
    int nthreads = is_dir ? thread_count(opts) : 1;
    if (nthreads > 1) c.pool = pool_start(&c.env, nthreads, opts->low_priority);
    if (!c.pool && opts->low_priority) hs_plat_thread_background(1);

    hs_walk_opts wo = { opts->recursive, opts->follow_symlinks, opts->skip_cloud_placeholders };
    int werr = hs_plat_walk(path, &wo, on_entry, &c);
    if (c.pool) pool_finish(&c);
    else if (opts->low_priority) hs_plat_thread_background(0);
    if (cancelled(e)) c.cancelled = 1;

    hs_status st = HS_OK;
    const char *msg = NULL;
    if (c.cancelled) {
        st = HS_ERR_CANCELLED;
    } else if (werr == ENOENT || werr == ENOTDIR) {
        st = HS_ERR_NOT_FOUND;
        msg = hs_plat_strerror(werr);
    } else if (werr == ENOMEM) {
        st = HS_ERR_NOMEM;
    } else if (werr != 0) {
        st = HS_ERR_IO;
        msg = hs_plat_strerror(werr);
    }

    maybe_progress(&c, NULL, 1);
    emit(&c, HS_EVT_DONE, path, msg, (int)st);
    return st;
}

void hs_scan_cancel(hs_engine *e) {
    if (e) hs_atomic_store(&e->cancel, 1);
}

void hs_scan_pause(hs_engine *e, int paused) {
    if (e) hs_atomic_store(&e->paused, paused ? 1 : 0);
}
