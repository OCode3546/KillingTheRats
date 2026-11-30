/* layers.c — extra detection layers run after ClamAV (Phase 7):
 *   1. SHA-256 hash lists (e.g. MalwareBazaar exports), kept as one sorted
 *      array and searched with bsearch;
 *   2. YARA rules (libyara), compiled from rule folders.
 * Both hang off hs_engine and are swapped under its write lock, so scans
 * running on other threads see either the old or the new set, never half. */
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"
#include "platform/platform.h"

#ifdef HS_HAVE_YARA
#  include <yara.h>
#  ifdef _WIN32
#    include <io.h>
#  endif
#endif

/* Files above this size skip the extra layers (ClamAV's own default limit). */
#define LAYER_MAX_SIZE HS_DEFAULT_MAX_FILESIZE
#define HASH_CHUNK     (256u * 1024u)
#define YARA_TIMEOUT_S 30

/* ------------------------------------------------------------ hash lists - */

typedef struct {
    unsigned char sha[32];
    uint16_t      list; /* index into hs_hashlist.names */
} hash_entry;

struct hs_hashlist {
    hash_entry *entries;
    size_t      count;
    char      **names; /* "HashList.<file stem>" per list */
    int         nnames;
};

static void hashlist_free(hs_hashlist *h) {
    if (!h) return;
    for (int i = 0; i < h->nnames; i++) free(h->names[i]);
    free(h->names);
    free(h->entries);
    free(h);
}

static int hexval(int c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

/* Finds the first run of exactly 64 hex digits in `line`. */
int hs_parse_hash_line(const char *line, unsigned char out[32]) {
    const char *p = line;
    while (*p == ' ' || *p == '\t') p++;
    if (*p == '#' || *p == '\0') return 0;
    for (; *p; p++) {
        if (hexval((unsigned char)*p) < 0) continue;
        if (p > line && hexval((unsigned char)p[-1]) >= 0) continue; /* inside a longer run */
        size_t n = 0;
        while (hexval((unsigned char)p[n]) >= 0) n++;
        if (n == 64) {
            for (int i = 0; i < 32; i++) {
                out[i] = (unsigned char)((hexval((unsigned char)p[2 * i]) << 4) | hexval((unsigned char)p[2 * i + 1]));
            }
            return 1;
        }
        p += n - 1;
    }
    return 0;
}

static int cmp_entry(const void *a, const void *b) {
    return memcmp(((const hash_entry *)a)->sha, ((const hash_entry *)b)->sha, 32);
}

static char *list_name(const char *path) {
    const char *base = path;
    for (const char *p = path; *p; p++) {
        if (*p == '/' || *p == '\\') base = p + 1;
    }
    size_t n = strlen(base);
    const char *dot = strrchr(base, '.');
    if (dot && dot != base) n = (size_t)(dot - base);
    if (n > 200) n = 200;
    char *name = (char *)malloc(n + 10);
    if (name) {
        memcpy(name, "HashList.", 9);
        memcpy(name + 9, base, n);
        name[9 + n] = '\0';
    }
    return name;
}

static hs_status load_hashlists(const char **files, int nfiles, hs_hashlist **out) {
    *out = NULL;
    hs_hashlist *h = (hs_hashlist *)calloc(1, sizeof *h);
    if (!h) return HS_ERR_NOMEM;
    h->names = (char **)calloc((size_t)nfiles + 1, sizeof(char *));
    if (!h->names) {
        hashlist_free(h);
        return HS_ERR_NOMEM;
    }
    size_t cap = 0;
    char line[1024];
    for (int i = 0; i < nfiles && i < 65535; i++) {
        if (!files[i] || !*files[i]) continue;
        FILE *f = hs_plat_fopen(files[i], "rb");
        if (!f) continue; /* missing lists are ignored */
        int idx = h->nnames;
        h->names[idx] = list_name(files[i]);
        if (!h->names[idx]) {
            fclose(f);
            hashlist_free(h);
            return HS_ERR_NOMEM;
        }
        h->nnames++;
        while (fgets(line, sizeof line, f)) {
            unsigned char sha[32];
            if (!hs_parse_hash_line(line, sha)) continue;
            if (h->count == cap) {
                size_t ncap = cap ? cap * 2 : 4096;
                hash_entry *grown = (hash_entry *)realloc(h->entries, ncap * sizeof *grown);
                if (!grown) {
                    fclose(f);
                    hashlist_free(h);
                    return HS_ERR_NOMEM;
                }
                h->entries = grown;
                cap = ncap;
            }
            memcpy(h->entries[h->count].sha, sha, 32);
            h->entries[h->count].list = (uint16_t)idx;
            h->count++;
        }
        fclose(f);
    }
    if (h->count > 1) {
        qsort(h->entries, h->count, sizeof *h->entries, cmp_entry);
        size_t w = 1; /* drop duplicates, keep the first list that has it */
        for (size_t r = 1; r < h->count; r++) {
            if (memcmp(h->entries[r].sha, h->entries[w - 1].sha, 32) != 0) h->entries[w++] = h->entries[r];
        }
        h->count = w;
    }
    *out = h;
    return HS_OK;
}

static int check_hashes(const hs_hashlist *h, int fd, hs_hit *hit) {
    if (!h || h->count == 0) return 0;
    hash_entry key;
    if (hs_sha256_fd(fd, key.sha) != 0) return 0;
    const hash_entry *found = (const hash_entry *)bsearch(&key, h->entries, h->count, sizeof key, cmp_entry);
    if (!found) return 0;
    snprintf(hit->name, sizeof hit->name, "%s", h->names[found->list]);
    hit->source = HS_SOURCE_HASHLIST;
    hit->severity = HS_SEVERITY_THREAT;
    return 1;
}

hs_status hs_engine_set_hash_lists(hs_engine *e, const char **files, int nfiles, uint64_t *out_count) {
    if (out_count) *out_count = 0;
    if (!e || nfiles < 0 || (nfiles > 0 && !files)) return HS_ERR_ARGS;
    hs_hashlist *fresh = NULL;
    if (nfiles > 0) {
        hs_status st = load_hashlists(files, nfiles, &fresh);
        if (st != HS_OK) return st;
        if (fresh->count == 0) {
            hashlist_free(fresh);
            fresh = NULL;
        }
    }
    uint64_t fp = fresh ? fresh->count : 0;
    for (size_t i = 0; fresh && i < fresh->count; i++) {
        uint64_t v = 0;
        memcpy(&v, fresh->entries[i].sha, 8);
        fp = (fp ^ v) * 1099511628211ull;
    }
    hs_rwlock_wrlock(&e->lock);
    hs_hashlist *old = e->hashes;
    e->hashes = fresh;
    e->hash_fp = fp;
    hs_rwlock_wrunlock(&e->lock);
    hashlist_free(old);
    if (out_count) *out_count = fresh ? fresh->count : 0;
    return HS_OK;
}

uint64_t hs_engine_hash_count(const hs_engine *e) {
    if (!e) return 0;
    hs_rwlock_rdlock((hs_rwlock *)&e->lock);
    uint64_t n = e->hashes ? e->hashes->count : 0;
    hs_rwlock_rdunlock((hs_rwlock *)&e->lock);
    return n;
}

/* ------------------------------------------------------------ YARA ------- */

#ifdef HS_HAVE_YARA

static int g_yara_rc = -1;

/* Called once from the engine's global init (hs_plat_once has one flag per
 * process, so it can't be used again here). */
void hs_layers_global_init(void) { g_yara_rc = yr_initialize(); }

int hs_yara_available(void) { return 1; }

typedef struct {
    char    *files[4096];
    int      n;
    int      oom;
} rule_files;

static int has_rule_ext(const char *path) {
    size_t n = strlen(path);
    const char *exts[] = { ".yar", ".yara" };
    for (int i = 0; i < 2; i++) {
        size_t m = strlen(exts[i]);
        if (n > m) {
            int eq = 1;
            for (size_t k = 0; k < m; k++) {
                if (tolower((unsigned char)path[n - m + k]) != exts[i][k]) eq = 0;
            }
            if (eq) return 1;
        }
    }
    return 0;
}

static hs_walk_action collect_rule(const hs_walk_entry *we, void *user) {
    rule_files *rf = (rule_files *)user;
    if (we->kind == HS_WALK_FILE && has_rule_ext(we->path) && rf->n < (int)(sizeof rf->files / sizeof rf->files[0])) {
        rf->files[rf->n] = hs_strdup(we->path);
        if (rf->files[rf->n]) rf->n++;
        else rf->oom = 1;
    }
    return HS_WALK_CONTINUE;
}

static int cmp_str(const void *a, const void *b) { return strcmp(*(char *const *)a, *(char *const *)b); }

typedef struct {
    char *err;
    uint32_t cap;
    int errors;
} compile_msgs;

static void on_compile_msg(int level, const char *file, int line, const YR_RULE *rule, const char *message, void *user) {
    (void)rule;
    compile_msgs *m = (compile_msgs *)user;
    if (level != YARA_ERROR_LEVEL_ERROR) return;
    if (m->errors++ == 0 && m->err && m->cap) {
        snprintf(m->err, m->cap, "%s(%d): %s", file ? file : "?", line, message ? message : "error");
    }
}

/* Compiles one file into `c`. Returns the number of errors. */
static int add_rule_file(YR_COMPILER *c, const char *path, int ns_index, compile_msgs *msgs) {
    FILE *f = hs_plat_fopen(path, "rb");
    if (!f) {
        if (msgs->errors++ == 0 && msgs->err && msgs->cap) snprintf(msgs->err, msgs->cap, "%s: cannot open", path);
        return 1;
    }
    char ns[32];
    snprintf(ns, sizeof ns, "f%d", ns_index); /* own namespace: same rule name in two files is fine */
    yr_compiler_set_callback(c, on_compile_msg, msgs);
    int errors = yr_compiler_add_file(c, f, ns, path);
    fclose(f);
    return errors;
}

hs_status hs_engine_set_yara_rules(hs_engine *e, const char **dirs, int ndirs, uint32_t *out_rules,
                                   uint32_t *out_bad_files, char *err, uint32_t err_cap) {
    if (out_rules) *out_rules = 0;
    if (out_bad_files) *out_bad_files = 0;
    if (err && err_cap) err[0] = '\0';
    if (!e || ndirs < 0 || (ndirs > 0 && !dirs)) return HS_ERR_ARGS;
    if (g_yara_rc != ERROR_SUCCESS) return HS_ERR_INIT;

    YR_RULES *rules = NULL;
    uint32_t count = 0, bad = 0;
    uint64_t fp = 1469598103934665603ull;
    if (ndirs > 0) {
        rule_files rf;
        memset(&rf, 0, sizeof rf);
        hs_walk_opts wo = { 1, 0, 1 };
        for (int i = 0; i < ndirs; i++) {
            if (!dirs[i] || !*dirs[i]) continue;
            /* A folder that ships a manifest must match it (bundled rules). */
            char badname[256];
            hs_status vs = hs_rules_verify(dirs[i], badname, sizeof badname);
            if (vs != HS_OK && vs != HS_ERR_NOT_FOUND) {
                bad++;
                if (err && err_cap && !*err) snprintf(err, err_cap, "%s: rule files were modified (%s)", dirs[i], badname);
                continue;
            }
            hs_plat_walk(dirs[i], &wo, collect_rule, &rf);
        }
        if (rf.oom) {
            for (int i = 0; i < rf.n; i++) free(rf.files[i]);
            return HS_ERR_NOMEM;
        }
        qsort(rf.files, (size_t)rf.n, sizeof rf.files[0], cmp_str);

        YR_COMPILER *c = NULL;
        hs_status st = HS_OK;
        if (rf.n > 0 && yr_compiler_create(&c) != ERROR_SUCCESS) st = HS_ERR_NOMEM;
        compile_msgs msgs = { err && *err ? NULL : err, err_cap, 0 };
        for (int i = 0; st == HS_OK && i < rf.n; i++) {
            /* A compiler can't be used after an error, so try each file on
             * its own first and only add the ones that compile. */
            YR_COMPILER *probe = NULL;
            if (yr_compiler_create(&probe) != ERROR_SUCCESS) {
                st = HS_ERR_NOMEM;
                break;
            }
            int perr = add_rule_file(probe, rf.files[i], i, &msgs);
            yr_compiler_destroy(probe);
            if (perr > 0) {
                bad++;
                continue;
            }
            compile_msgs quiet = { NULL, 0, 0 };
            if (add_rule_file(c, rf.files[i], i, &quiet) > 0) st = HS_ERR_DB; /* can't happen after the probe */
            char hex[65];
            if (hs_sha256_file(rf.files[i], hex) == HS_OK) {
                for (int k = 0; k < 64; k++) fp = (fp ^ (unsigned char)hex[k]) * 1099511628211ull;
            }
        }
        if (st == HS_OK && c && yr_compiler_get_rules(c, &rules) != ERROR_SUCCESS) st = HS_ERR_NOMEM;
        if (c) yr_compiler_destroy(c);
        for (int i = 0; i < rf.n; i++) free(rf.files[i]);
        if (st != HS_OK) {
            if (rules) yr_rules_destroy(rules);
            return st;
        }
        if (rules) {
            const YR_RULE *rule;
            yr_rules_foreach(rules, rule) { count++; }
            if (count == 0) {
                yr_rules_destroy(rules);
                rules = NULL;
            }
        }
    }

    hs_rwlock_wrlock(&e->lock);
    YR_RULES *old = (YR_RULES *)e->yara;
    e->yara = rules;
    e->yara_rules = count;
    e->yara_fp = rules ? fp : 0;
    hs_rwlock_wrunlock(&e->lock);
    if (old) yr_rules_destroy(old);
    if (out_rules) *out_rules = count;
    if (out_bad_files) *out_bad_files = bad;
    return HS_OK;
}

static int on_yara_match(YR_SCAN_CONTEXT *ctx, int message, void *data, void *user) {
    (void)ctx;
    if (message != CALLBACK_MSG_RULE_MATCHING) return CALLBACK_CONTINUE;
    const YR_RULE *rule = (const YR_RULE *)data;
    hs_hit *hit = (hs_hit *)user;
    int severity = HS_SEVERITY_THREAT;
    const char *name = NULL;
    const YR_META *meta;
    yr_rule_metas_foreach(rule, meta) {
        if (meta->type != META_TYPE_STRING || !meta->identifier || !meta->string) continue;
        if (strcmp(meta->identifier, "severity") == 0 && strcmp(meta->string, "suspicious") == 0) {
            severity = HS_SEVERITY_SUSPICIOUS;
        } else if (strcmp(meta->identifier, "threat_name") == 0) {
            name = meta->string;
        }
    }
    if (name) snprintf(hit->name, sizeof hit->name, "%s", name);
    else snprintf(hit->name, sizeof hit->name, "YARA.%s", rule->identifier);
    hit->source = HS_SOURCE_YARA;
    hit->severity = severity;
    return CALLBACK_ABORT; /* the first match is enough */
}

static int check_yara(void *rules, int fd, hs_hit *hit) {
    if (!rules) return 0;
    hit->name[0] = '\0';
#ifdef _WIN32
    YR_FILE_DESCRIPTOR yfd = (YR_FILE_DESCRIPTOR)_get_osfhandle(fd);
#else
    YR_FILE_DESCRIPTOR yfd = fd;
#endif
    yr_rules_scan_fd((YR_RULES *)rules, yfd, SCAN_FLAGS_FAST_MODE | SCAN_FLAGS_REPORT_RULES_MATCHING, on_yara_match,
                     hit, YARA_TIMEOUT_S);
    /* Errors (timeouts, unreadable) leave ClamAV's "clean" verdict standing. */
    return hit->name[0] != '\0';
}

static void free_yara(void *rules) {
    if (rules) yr_rules_destroy((YR_RULES *)rules);
}

#else /* !HS_HAVE_YARA */

int hs_yara_available(void) { return 0; }

void hs_layers_global_init(void) {}

hs_status hs_engine_set_yara_rules(hs_engine *e, const char **dirs, int ndirs, uint32_t *out_rules,
                                   uint32_t *out_bad_files, char *err, uint32_t err_cap) {
    (void)e;
    (void)dirs;
    (void)ndirs;
    if (out_rules) *out_rules = 0;
    if (out_bad_files) *out_bad_files = 0;
    if (err && err_cap) snprintf(err, err_cap, "this build has no YARA support");
    return HS_ERR_UNSUPPORTED;
}

static int check_yara(void *rules, int fd, hs_hit *hit) {
    (void)rules;
    (void)fd;
    (void)hit;
    return 0;
}

static void free_yara(void *rules) { (void)rules; }

#endif

uint32_t hs_engine_yara_rule_count(const hs_engine *e) {
    if (!e) return 0;
    hs_rwlock_rdlock((hs_rwlock *)&e->lock);
    uint32_t n = e->yara_rules;
    hs_rwlock_rdunlock((hs_rwlock *)&e->lock);
    return n;
}

/* ------------------------------------------------------------ engine ----- */

int hs_layers_scan(hs_engine *e, int fd, uint64_t size, hs_hit *hit) {
    if (size > LAYER_MAX_SIZE) return 0;
    if (check_hashes(e->hashes, fd, hit)) return 1;
    return check_yara(e->yara, fd, hit);
}

/* ------------------------------------------------------------ manifest --- */

int hs_manifest_parse_line(const char *line, size_t n, unsigned char sha[32], const char **name, size_t *name_len) {
    while (n > 0 && (line[n - 1] == '\n' || line[n - 1] == '\r')) n--;
    size_t i = 0;
    while (i < n && (line[i] == ' ' || line[i] == '\t')) i++;
    if (i == n || line[i] == '#') return 0;
    if (n - i < 64 + 2) return -1;
    for (int k = 0; k < 32; k++) {
        int hi = hexval((unsigned char)line[i + 2 * k]), lo = hexval((unsigned char)line[i + 2 * k + 1]);
        if (hi < 0 || lo < 0) return -1;
        sha[k] = (unsigned char)(hi << 4 | lo);
    }
    i += 64;
    if (line[i] != ' ' && line[i] != '\t') return -1;
    while (i < n && (line[i] == ' ' || line[i] == '\t' || line[i] == '*')) i++;
    if (i == n) return -1;
    const char *nm = line + i;
    size_t len = n - i;
    /* Relative names only: no absolute paths, no "..", no NULs. */
    if (nm[0] == '/' || nm[0] == '\\' || memchr(nm, '\0', len) || (len >= 2 && nm[1] == ':')) return -1;
    for (size_t k = 0; k + 1 < len; k++) {
        if (nm[k] == '.' && nm[k + 1] == '.' && (k == 0 || nm[k - 1] == '/' || nm[k - 1] == '\\') &&
            (k + 2 == len || nm[k + 2] == '/' || nm[k + 2] == '\\'))
            return -1;
    }
    *name = nm;
    *name_len = len;
    return 1;
}

#define MANIFEST_MAX_FILES 4096

typedef struct {
    char **names; /* relative, '/'-separated */
    int    n;
    size_t root_len;
    int    unlisted; /* first rule file not in the manifest */
    char   first_unlisted[256];
} manifest_walk;

static hs_walk_action check_listed(const hs_walk_entry *we, void *user) {
    manifest_walk *mw = (manifest_walk *)user;
    if (we->kind != HS_WALK_FILE || mw->unlisted) return HS_WALK_CONTINUE;
#ifdef HS_HAVE_YARA
    if (!has_rule_ext(we->path)) return HS_WALK_CONTINUE;
#else
    size_t pl = strlen(we->path);
    if (!(pl > 4 && (strcmp(we->path + pl - 4, ".yar") == 0 || (pl > 5 && strcmp(we->path + pl - 5, ".yara") == 0))))
        return HS_WALK_CONTINUE;
#endif
    const char *rel = we->path + mw->root_len;
    while (*rel == '/' || *rel == '\\') rel++;
    for (int i = 0; i < mw->n; i++) {
        const char *a = mw->names[i], *b = rel;
        while (*a && *b && (*a == *b || ((*a == '/' || *a == '\\') && (*b == '/' || *b == '\\')))) a++, b++;
        if (!*a && !*b) return HS_WALK_CONTINUE;
    }
    mw->unlisted = 1;
    snprintf(mw->first_unlisted, sizeof mw->first_unlisted, "%s", rel);
    return HS_WALK_STOP;
}

hs_status hs_rules_verify(const char *dir, char *bad, uint32_t bad_cap) {
    if (bad && bad_cap) bad[0] = '\0';
    if (!dir || !*dir) return HS_ERR_ARGS;
    size_t dl = strlen(dir);
    char *mpath = (char *)malloc(dl + 32);
    if (!mpath) return HS_ERR_NOMEM;
    snprintf(mpath, dl + 32, "%s%cMANIFEST.sha256", dir, HS_PATH_SEP);
    FILE *f = hs_plat_fopen(mpath, "rb");
    free(mpath);
    if (!f) return HS_ERR_NOT_FOUND;

    manifest_walk mw;
    memset(&mw, 0, sizeof mw);
    mw.names = (char **)calloc(MANIFEST_MAX_FILES, sizeof(char *));
    hs_status st = mw.names ? HS_OK : HS_ERR_NOMEM;
    char line[4096 + 128];
    while (st == HS_OK && fgets(line, sizeof line, f)) {
        unsigned char want[32];
        const char *name;
        size_t nlen;
        int r = hs_manifest_parse_line(line, strlen(line), want, &name, &nlen);
        if (r == 0) continue;
        if (r < 0 || mw.n >= MANIFEST_MAX_FILES) {
            st = HS_ERR_VERIFY;
            if (bad && bad_cap) snprintf(bad, bad_cap, "MANIFEST.sha256");
            break;
        }
        char *full = (char *)malloc(dl + nlen + 2);
        mw.names[mw.n] = (char *)malloc(nlen + 1);
        if (!full || !mw.names[mw.n]) {
            free(full);
            st = HS_ERR_NOMEM;
            break;
        }
        memcpy(mw.names[mw.n], name, nlen);
        mw.names[mw.n][nlen] = '\0';
        mw.n++;
        snprintf(full, dl + nlen + 2, "%s%c%.*s", dir, HS_PATH_SEP, (int)nlen, name);
        int fd = -1;
        unsigned char got[32];
        int ok = hs_plat_open_read(full, &fd) == 0;
        ok = ok && hs_sha256_fd(fd, got) == 0 && memcmp(got, want, 32) == 0;
        if (fd >= 0) hs_plat_close(fd);
        free(full);
        if (!ok) {
            st = HS_ERR_VERIFY;
            if (bad && bad_cap) snprintf(bad, bad_cap, "%.*s", (int)nlen, name);
        }
    }
    fclose(f);
    if (st == HS_OK) {
        mw.root_len = dl;
        hs_walk_opts wo = { 1, 0, 1 };
        hs_plat_walk(dir, &wo, check_listed, &mw);
        if (mw.unlisted) {
            st = HS_ERR_VERIFY;
            if (bad && bad_cap) snprintf(bad, bad_cap, "%s (not in the manifest)", mw.first_unlisted);
        }
    }
    for (int i = 0; mw.names && i < mw.n; i++) free(mw.names[i]);
    free(mw.names);
    return st;
}

void hs_layers_free(hs_engine *e) {
    hashlist_free(e->hashes);
    e->hashes = NULL;
    free_yara(e->yara);
    e->yara = NULL;
    e->yara_rules = 0;
}
