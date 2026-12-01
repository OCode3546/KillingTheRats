/* engine.c — libclamav lifecycle: create, reload, destroy, metadata. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"
#include "platform/platform.h"

#ifndef HS_CORE_VERSION
#  define HS_CORE_VERSION "0.9.0"
#endif

static cl_error_t g_init_rc = CL_SUCCESS;
static void find_certs_dir(void);

static void global_init(void) {
    g_init_rc = cl_init(CL_INIT_DEFAULT);
    find_certs_dir();
    hs_layers_global_init();
}

char *hs_strdup(const char *s) {
    size_t n = strlen(s) + 1;
    char *d = (char *)malloc(n);
    if (d) memcpy(d, s, n);
    return d;
}

const char *hs_version(void) { return HS_CORE_VERSION; }

const char *hs_status_str(hs_status s) {
    switch (s) {
    case HS_OK: return "ok";
    case HS_ERR_ARGS: return "invalid arguments";
    case HS_ERR_INIT: return "scanner engine could not be initialised";
    case HS_ERR_DB: return "virus signatures are missing or could not be loaded";
    case HS_ERR_IO: return "file could not be read or written";
    case HS_ERR_CANCELLED: return "cancelled";
    case HS_ERR_NOMEM: return "out of memory";
    case HS_ERR_EXISTS: return "destination already exists";
    case HS_ERR_NOT_FOUND: return "not found";
    case HS_ERR_VERIFY: return "copy verification failed";
    case HS_ERR_UNSUPPORTED: return "not supported on this platform";
    }
    return "unknown error";
}

void hs_scan_opts_init(hs_scan_opts *opts) {
    if (!opts) return;
    memset(opts, 0, sizeof *opts);
    opts->recursive = 1;
    opts->follow_symlinks = 0;
    opts->skip_cloud_placeholders = 1;
    opts->max_file_size = 0;
    opts->exclusions = NULL;
    opts->threads = 0;
    opts->low_priority = 0;
    opts->cache = NULL;
}

int hs_cpu_count(void) { return hs_plat_cpu_count(); }

int hs_fullscreen_active(void) { return hs_plat_fullscreen_active(); }

uint64_t hs_engine_fingerprint(hs_engine *e) {
    hs_rwlock_rdlock(&e->lock);
    uint64_t parts[5] = { e->db_version_num, e->db_time, e->signatures, e->yara_fp, e->hash_fp };
    hs_rwlock_rdunlock(&e->lock);
    uint64_t h = 1469598103934665603ull;
    for (int i = 0; i < 5; i++) {
        for (int k = 0; k < 8; k++) {
            h ^= (parts[i] >> (8 * k)) & 0xff;
            h *= 1099511628211ull;
        }
    }
    return h;
}

/* ClamAV 1.5 checks the signature databases' detached signatures (.sign)
 * against a root certificate in a "certs" folder. Its default is <exe dir>\\certs
 * on Windows and the build prefix on macOS, which a relocated app bundle or a
 * test binary does not have. Use, in order: $HS_CLAMAV_CERTS, <exe dir>/certs,
 * <exe dir>/../Resources/certs (macOS bundle). Otherwise keep the default.
 * Found once per process (global_init); static, so it outlives every engine. */
static char g_certs_dir[4096];

static int is_dir(const char *path) {
    hs_plat_stat st;
    return hs_plat_stat_path(path, &st) == 0 && st.exists && st.is_dir;
}

static void find_certs_dir(void) {
    const char *env = getenv("HS_CLAMAV_CERTS");
    if (env && *env && strlen(env) < sizeof g_certs_dir && is_dir(env)) {
        snprintf(g_certs_dir, sizeof g_certs_dir, "%s", env);
        return;
    }
    char *dir = hs_plat_exe_dir();
    if (!dir) return;
    static const char *const rel[] = { "certs", "../Resources/certs" };
    for (size_t i = 0; i < sizeof rel / sizeof rel[0]; i++) {
        char cand[sizeof g_certs_dir];
        int n = snprintf(cand, sizeof cand, "%s/%s", dir, rel[i]);
        if (n > 0 && (size_t)n < sizeof cand && is_dir(cand)) {
            memcpy(g_certs_dir, cand, (size_t)n + 1);
            break;
        }
    }
    free(dir);
}

static void set_certs_dir(struct cl_engine *cl) {
#if defined(CLAMAV_VERSION_NUM) && CLAMAV_VERSION_NUM >= 0x010500
    if (g_certs_dir[0]) cl_engine_set_str(cl, CL_ENGINE_CVDCERTSDIR, g_certs_dir);
#else
    (void)cl;
#endif
}

/* Builds and compiles a new libclamav engine from db_dir. */
static hs_status build_engine(const char *db_dir, struct cl_engine **out, unsigned int *sigs) {
    struct cl_engine *cl = cl_engine_new();
    if (!cl) return HS_ERR_NOMEM;

    cl_engine_set_num(cl, CL_ENGINE_MAX_FILESIZE, (long long)HS_DEFAULT_MAX_FILESIZE);
    cl_engine_set_num(cl, CL_ENGINE_MAX_SCANSIZE, (long long)HS_DEFAULT_MAX_SCANSIZE);
    cl_engine_set_num(cl, CL_ENGINE_MAX_RECURSION, HS_DEFAULT_MAX_RECURSION);
    set_certs_dir(cl);

    unsigned int count = 0;
    cl_error_t rc = cl_load(db_dir, cl, &count, CL_DB_STDOPT);
    if (rc != CL_SUCCESS || count == 0) {
        cl_engine_free(cl);
        return HS_ERR_DB;
    }
    rc = cl_engine_compile(cl);
    if (rc != CL_SUCCESS) {
        cl_engine_free(cl);
        return HS_ERR_DB;
    }
    *out = cl;
    *sigs = count;
    return HS_OK;
}

static void read_metadata(hs_engine *e) {
    int err = 0;
    long long v = cl_engine_get_num(e->cl, CL_ENGINE_DB_VERSION, &err);
    e->db_version_num = (err == CL_SUCCESS && v > 0) ? (uint64_t)v : 0;
    err = 0;
    long long t = cl_engine_get_num(e->cl, CL_ENGINE_DB_TIME, &err);
    e->db_time = (err == CL_SUCCESS && t > 0) ? (uint64_t)t : 0;
    if (e->db_version_num) {
        snprintf(e->db_version, sizeof e->db_version, "%llu", (unsigned long long)e->db_version_num);
    } else {
        snprintf(e->db_version, sizeof e->db_version, "custom");
    }
}

hs_status hs_engine_create(const char *db_dir, hs_engine **out) {
    if (!out) return HS_ERR_ARGS;
    *out = NULL;
    if (!db_dir || !*db_dir) return HS_ERR_ARGS;

    hs_plat_once(global_init);
    if (g_init_rc != CL_SUCCESS) return HS_ERR_INIT;

    hs_engine *e = (hs_engine *)calloc(1, sizeof *e);
    if (!e) return HS_ERR_NOMEM;
    e->db_dir = hs_strdup(db_dir);
    if (!e->db_dir) {
        free(e);
        return HS_ERR_NOMEM;
    }
    hs_atomic_init(&e->cancel, 0);
    hs_atomic_init(&e->paused, 0);

    hs_status st = build_engine(db_dir, &e->cl, &e->signatures);
    if (st != HS_OK) {
        free(e->db_dir);
        free(e);
        return st;
    }
    hs_rwlock_init(&e->lock);
    read_metadata(e);
    *out = e;
    return HS_OK;
}

hs_status hs_engine_reload(hs_engine *e) {
    if (!e) return HS_ERR_ARGS;
    struct cl_engine *fresh = NULL;
    unsigned int sigs = 0;
    hs_status st = build_engine(e->db_dir, &fresh, &sigs);
    if (st != HS_OK) return st; /* keep the old engine working */
    /* Swap under the write lock: waits for files being scanned right now. */
    hs_rwlock_wrlock(&e->lock);
    struct cl_engine *old = e->cl;
    e->cl = fresh;
    e->signatures = sigs;
    read_metadata(e);
    hs_rwlock_wrunlock(&e->lock);
    cl_engine_free(old);
    return HS_OK;
}

const char *hs_engine_db_version(const hs_engine *e) { return e ? e->db_version : ""; }

uint64_t hs_engine_db_time(const hs_engine *e) { return e ? e->db_time : 0; }

uint64_t hs_engine_signature_count(const hs_engine *e) { return e ? e->signatures : 0; }

void hs_engine_destroy(hs_engine *e) {
    if (!e) return;
    if (e->cl) cl_engine_free(e->cl);
    hs_layers_free(e);
    hs_rwlock_destroy(&e->lock);
    free(e->db_dir);
    free(e);
}
