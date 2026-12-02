/* test_core.c — hs_core tests. Run one with `hs_core_tests <name>`, all with no argument.
 *
 * Tests are hermetic: they create a temporary signature DB containing a single
 * MD5 hash signature for EICAR, so no freshclam download is needed. The EICAR
 * string is assembled at runtime from two halves so this source file is never
 * flagged by other antivirus products. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "hs_core.h"
#include "platform/platform.h" /* hs_mutex, hs_plat_sleep_ms (tests link the static core) */
#include "internal.h"          /* hs_startup_scan_launchd_dir */
#include "proto.h"             /* agent protocol (Phase 8) */

#ifdef _WIN32
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>
#  include <direct.h>
#  define SEP "\\"
#else
#  include <limits.h>
#  include <stdlib.h>
#  include <sys/stat.h>
#  include <unistd.h>
#  define SEP "/"
#endif

/* ------------------------------------------------------------ harness ---- */

static int g_failures;

#define CHECK(cond)                                                              \
    do {                                                                         \
        if (!(cond)) {                                                           \
            fprintf(stderr, "  FAILED %s:%d: %s\n", __FILE__, __LINE__, #cond);  \
            g_failures++;                                                        \
            return;                                                              \
        }                                                                        \
    } while (0)

#define CHECK_EQ_INT(a, b)                                                                   \
    do {                                                                                     \
        long long _a = (long long)(a), _b = (long long)(b);                                  \
        if (_a != _b) {                                                                      \
            fprintf(stderr, "  FAILED %s:%d: %s == %s (%lld vs %lld)\n", __FILE__, __LINE__, \
                    #a, #b, _a, _b);                                                         \
            g_failures++;                                                                    \
            return;                                                                          \
        }                                                                                    \
    } while (0)

/* ------------------------------------------------------------ fs helpers - */

static char g_tmp[1024];

static void path_join(char *out, size_t cap, const char *a, const char *b) {
    snprintf(out, cap, "%s" SEP "%s", a, b);
}

static int make_dir(const char *p) {
#ifdef _WIN32
    wchar_t w[1024];
    MultiByteToWideChar(CP_UTF8, 0, p, -1, w, 1024);
    return CreateDirectoryW(w, NULL) ? 0 : -1;
#else
    return mkdir(p, 0700);
#endif
}

static FILE *open_w(const char *p) {
#ifdef _WIN32
    wchar_t w[1024];
    MultiByteToWideChar(CP_UTF8, 0, p, -1, w, 1024);
    return _wfopen(w, L"wb");
#else
    return fopen(p, "wb");
#endif
}

static int write_file(const char *p, const void *data, size_t n) {
    FILE *f = open_w(p);
    if (!f) return -1;
    size_t w = fwrite(data, 1, n, f);
    fclose(f);
    return w == n ? 0 : -1;
}

static int file_exists(const char *p) {
#ifdef _WIN32
    wchar_t w[1024];
    MultiByteToWideChar(CP_UTF8, 0, p, -1, w, 1024);
    return GetFileAttributesW(w) != INVALID_FILE_ATTRIBUTES;
#else
    struct stat sb;
    return stat(p, &sb) == 0;
#endif
}

static void make_tmp_root(void) {
#ifdef _WIN32
    char base[MAX_PATH];
    GetTempPathA(MAX_PATH, base);
    snprintf(g_tmp, sizeof g_tmp, "%shs_core_test_%lu_%lu", base, (unsigned long)GetCurrentProcessId(),
             (unsigned long)GetTickCount());
    make_dir(g_tmp);
#else
    const char *base = getenv("TMPDIR");
    if (!base || !*base) base = "/tmp";
    snprintf(g_tmp, sizeof g_tmp, "%s/hs_core_test_XXXXXX", base);
    if (!mkdtemp(g_tmp)) {
        perror("mkdtemp");
        exit(2);
    }
#endif
}

static void remove_tree(const char *p) {
    char cmd[2048];
#ifdef _WIN32
    snprintf(cmd, sizeof cmd, "rmdir /s /q \"%s\" >NUL 2>&1", p);
#else
    snprintf(cmd, sizeof cmd, "chmod -R u+rwx '%s' 2>/dev/null; rm -rf '%s'", p, p);
#endif
    if (system(cmd) != 0) { /* best effort */ }
}

/* ------------------------------------------------------------ fixtures --- */

static const char *eicar(void) {
    static char buf[80];
    static const char a[] = "X5O!P%@AP[4\\PZX54(P^)7CC)7}$EI";
    static const char b[] = "CAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*";
    snprintf(buf, sizeof buf, "%s%s", a, b);
    return buf;
}

static void write_eicar(const char *p) { write_file(p, eicar(), strlen(eicar())); }

static char g_db[1024];

static void make_db(void) {
    char hdb[1100];
    path_join(g_db, sizeof g_db, g_tmp, "db");
    make_dir(g_db);
    path_join(hdb, sizeof hdb, g_db, "ktr_test.hdb");
    const char *sig = "44d88612fea8a8f36de82e1278abb02f:68:KTR.Test.EICAR\n";
    write_file(hdb, sig, strlen(sig));
}

static hs_engine *g_engine;

static hs_engine *engine(void) {
    if (!g_engine) {
        const char *real = getenv("HS_TEST_DB_DIR");
        hs_status st = hs_engine_create(real && *real ? real : g_db, &g_engine);
        if (st != HS_OK) {
            fprintf(stderr, "engine create failed: %s\n", hs_status_str(st));
            exit(2);
        }
    }
    return g_engine;
}

/* Makes a fresh folder for one test. */
static void case_dir(char *out, size_t cap, const char *name) {
    path_join(out, cap, g_tmp, name);
    make_dir(out);
}

/* Minimal ZIP writer: one stored (uncompressed) entry. */
static unsigned long crc32_of(const unsigned char *p, size_t n) {
    unsigned long c = 0xFFFFFFFFul;
    for (size_t i = 0; i < n; i++) {
        c ^= p[i];
        for (int k = 0; k < 8; k++) c = (c >> 1) ^ (0xEDB88320ul & (0ul - (c & 1ul)));
    }
    return c ^ 0xFFFFFFFFul;
}

static void put16(FILE *f, unsigned v) { fputc(v & 0xff, f); fputc((v >> 8) & 0xff, f); }
static void put32(FILE *f, unsigned long v) { put16(f, v & 0xffff); put16(f, (v >> 16) & 0xffff); }

static void write_zip(const char *zip_path, const char *entry, const char *data) {
    FILE *f = open_w(zip_path);
    if (!f) return;
    size_t n = strlen(data), nl = strlen(entry);
    unsigned long crc = crc32_of((const unsigned char *)data, n);
    /* local file header */
    put32(f, 0x04034b50ul); put16(f, 20); put16(f, 0); put16(f, 0); put16(f, 0); put16(f, 0x21);
    put32(f, crc); put32(f, (unsigned long)n); put32(f, (unsigned long)n); put16(f, (unsigned)nl); put16(f, 0);
    fwrite(entry, 1, nl, f);
    fwrite(data, 1, n, f);
    long cd_off = ftell(f);
    /* central directory */
    put32(f, 0x02014b50ul); put16(f, 20); put16(f, 20); put16(f, 0); put16(f, 0); put16(f, 0); put16(f, 0x21);
    put32(f, crc); put32(f, (unsigned long)n); put32(f, (unsigned long)n); put16(f, (unsigned)nl);
    put16(f, 0); put16(f, 0); put16(f, 0); put16(f, 0); put32(f, 0); put32(f, 0);
    fwrite(entry, 1, nl, f);
    long cd_end = ftell(f);
    /* end of central directory */
    put32(f, 0x06054b50ul); put16(f, 0); put16(f, 0); put16(f, 1); put16(f, 1);
    put32(f, (unsigned long)(cd_end - cd_off)); put32(f, (unsigned long)cd_off); put16(f, 0);
    fclose(f);
}

/* ------------------------------------------------------------ recorder --- */

typedef struct {
    int      starts, cleans, threats, errors, skipped, progress, done;
    int      skip_reasons[8];
    char     threat_path[1024];
    char     threat_name[256];
    int      threat_source;
    int      threat_severity;
    hs_event last_done;
    int      cancel_after_clean; /* >0: call hs_scan_cancel after this many cleans */
} recorder;

static void record(const hs_event *ev, void *user) {
    recorder *r = (recorder *)user;
    switch (ev->type) {
    case HS_EVT_FILE_START: r->starts++; break;
    case HS_EVT_FILE_CLEAN:
        r->cleans++;
        if (r->cancel_after_clean && r->cleans == r->cancel_after_clean) hs_scan_cancel(engine());
        break;
    case HS_EVT_THREAT:
        r->threats++;
        snprintf(r->threat_path, sizeof r->threat_path, "%s", ev->path);
        snprintf(r->threat_name, sizeof r->threat_name, "%s", ev->threat_name);
        r->threat_source = ev->source;
        r->threat_severity = ev->severity;
        break;
    case HS_EVT_FILE_ERROR: r->errors++; break;
    case HS_EVT_FILE_SKIPPED:
        r->skipped++;
        if (ev->error_code > 0 && ev->error_code < 8) r->skip_reasons[ev->error_code]++;
        break;
    case HS_EVT_PROGRESS: r->progress++; break;
    case HS_EVT_DONE:
        r->done++;
        r->last_done = *ev;
        r->last_done.path = NULL; /* not valid after the callback */
        r->last_done.error_message = NULL;
        break;
    }
}

/* ------------------------------------------------------------ tests ------ */

static void test_version(void) {
    CHECK(hs_version() != NULL && strlen(hs_version()) > 0);
    CHECK(strcmp(hs_status_str(HS_OK), "ok") == 0);
    hs_scan_opts o;
    hs_scan_opts_init(&o);
    CHECK_EQ_INT(o.recursive, 1);
    CHECK_EQ_INT(o.follow_symlinks, 0);
    CHECK_EQ_INT(o.skip_cloud_placeholders, 1);
}

static void test_sha256(void) {
    char dir[1100], p[1200], hex[65];
    case_dir(dir, sizeof dir, "sha");
    path_join(p, sizeof p, dir, "abc.txt");
    write_file(p, "abc", 3);
    CHECK_EQ_INT(hs_sha256_file(p, hex), HS_OK);
    CHECK(strcmp(hex, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") == 0);
    path_join(p, sizeof p, dir, "missing.txt");
    CHECK_EQ_INT(hs_sha256_file(p, hex), HS_ERR_IO);
}

static void test_clean_file(void) {
    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "clean");
    path_join(p, sizeof p, dir, "hello.txt");
    write_file(p, "hello world\n", 12);
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, NULL, record, &r), HS_OK);
    CHECK_EQ_INT(r.cleans, 1);
    CHECK_EQ_INT(r.threats, 0);
    CHECK_EQ_INT(r.done, 1);
    CHECK_EQ_INT(r.last_done.files_scanned, 1);
    CHECK_EQ_INT(r.last_done.bytes_scanned, 12);
    CHECK_EQ_INT(r.last_done.error_code, HS_OK);
}

static void test_eicar(void) {
    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "eicar");
    path_join(p, sizeof p, dir, "eicar.com");
    write_eicar(p);
    path_join(p, sizeof p, dir, "clean.txt");
    write_file(p, "fine", 4);
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, NULL, record, &r), HS_OK);
    CHECK_EQ_INT(r.threats, 1);
    CHECK_EQ_INT(r.cleans, 1);
    CHECK(strstr(r.threat_path, "eicar.com") != NULL);
    CHECK(strstr(r.threat_name, "EICAR") != NULL || strstr(r.threat_name, "Eicar") != NULL);
    CHECK_EQ_INT(r.last_done.threats_found, 1);
}

static void test_eicar_in_zip(void) {
    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "zip");
    path_join(p, sizeof p, dir, "archive.zip");
    write_zip(p, "inner/eicar.txt", eicar());
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, NULL, record, &r), HS_OK);
    CHECK_EQ_INT(r.threats, 1);
    CHECK(strstr(r.threat_path, "archive.zip") != NULL);
}

static void test_unreadable_file(void) {
#ifdef _WIN32
    fprintf(stderr, "  (skipped on Windows)\n");
#else
    if (geteuid() == 0) {
        fprintf(stderr, "  (skipped as root)\n");
        return;
    }
    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "unreadable");
    path_join(p, sizeof p, dir, "a_locked.txt");
    write_file(p, "secret", 6);
    chmod(p, 0000);
    path_join(p, sizeof p, dir, "b_open.txt");
    write_file(p, "open", 4);
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, NULL, record, &r), HS_OK);
    CHECK_EQ_INT(r.errors, 1);
    CHECK_EQ_INT(r.cleans, 1); /* the scan continued */
    CHECK_EQ_INT(r.last_done.errors, 1);
#endif
}

static void test_cancel(void) {
    char dir[1100], p[1200], name[64];
    case_dir(dir, sizeof dir, "cancel");
    for (int i = 0; i < 50; i++) {
        snprintf(name, sizeof name, "f%02d.txt", i);
        path_join(p, sizeof p, dir, name);
        write_file(p, "x", 1);
    }
    /* On the calling thread: stops within one file. */
    hs_scan_opts one;
    hs_scan_opts_init(&one);
    one.threads = 1;
    recorder r = { 0 };
    r.cancel_after_clean = 1;
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &one, record, &r), HS_ERR_CANCELLED);
    CHECK_EQ_INT(r.cleans, 1); /* stopped within one file */
    CHECK_EQ_INT(r.done, 1);
    CHECK_EQ_INT(r.last_done.error_code, HS_ERR_CANCELLED);

    /* With a pool: no new file starts, only those already in flight finish. */
    hs_scan_opts pooled;
    hs_scan_opts_init(&pooled);
    pooled.threads = 4;
    recorder rp = { 0 };
    rp.cancel_after_clean = 1;
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &pooled, record, &rp), HS_ERR_CANCELLED);
    CHECK(rp.cleans <= 1 + 4 * 5); /* the queue holds at most 4 jobs per thread */
    CHECK(rp.cleans < 50);
    CHECK_EQ_INT(rp.done, 1);

    /* The next scan must not inherit the cancel flag. */
    recorder r2 = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, NULL, record, &r2), HS_OK);
    CHECK_EQ_INT(r2.cleans, 50);
}

static void test_unicode_names(void) {
    char dir[1100], sub[1200], p[1300];
    case_dir(dir, sizeof dir, "unicode");
    path_join(sub, sizeof sub, dir, "m\xc3\xa4pp\xc3\xa9");          /* mäppé */
    make_dir(sub);
    path_join(p, sizeof p, sub, "t\xc3\xabst \xe6\x96\x87\xe4\xbb\xb6.txt"); /* tëst 文件.txt */
    write_eicar(p);
    CHECK(file_exists(p));
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, NULL, record, &r), HS_OK);
    CHECK_EQ_INT(r.errors, 0);
    CHECK_EQ_INT(r.threats, 1);
    CHECK(strcmp(r.threat_path, p) == 0);
}

static void test_exclusions(void) {
    char dir[1100], sub[1200], p[1300];
    case_dir(dir, sizeof dir, "exclude");
    path_join(sub, sizeof sub, dir, "skipme");
    make_dir(sub);
    path_join(p, sizeof p, sub, "eicar.com");
    write_eicar(p);
    path_join(p, sizeof p, dir, "skipme2.txt"); /* shares the prefix text but is not inside */
    write_file(p, "x", 1);

    const char *ex[] = { sub, NULL };
    hs_scan_opts o;
    hs_scan_opts_init(&o);
    o.exclusions = ex;
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r), HS_OK);
    CHECK_EQ_INT(r.threats, 0);
    CHECK_EQ_INT(r.cleans, 1);
    CHECK_EQ_INT(r.skip_reasons[HS_SKIP_EXCLUDED], 1);
}

static void test_max_file_size(void) {
    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "maxsize");
    path_join(p, sizeof p, dir, "eicar.com");
    write_eicar(p);
    hs_scan_opts o;
    hs_scan_opts_init(&o);
    o.max_file_size = 10;
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r), HS_OK);
    CHECK_EQ_INT(r.threats, 0);
    CHECK_EQ_INT(r.skip_reasons[HS_SKIP_TOO_LARGE], 1);
}

static void test_symlink_skipped(void) {
#ifdef _WIN32
    fprintf(stderr, "  (skipped on Windows: symlinks need developer mode)\n");
#else
    char dir[1100], target[1200], link_path[1200], loop_path[1200];
    case_dir(dir, sizeof dir, "symlink");
    path_join(target, sizeof target, g_tmp, "eicar_outside.com");
    write_eicar(target);
    path_join(link_path, sizeof link_path, dir, "link.com");
    CHECK(symlink(target, link_path) == 0);
    path_join(loop_path, sizeof loop_path, dir, "loop");
    CHECK(symlink(dir, loop_path) == 0);

    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, NULL, record, &r), HS_OK);
    CHECK_EQ_INT(r.threats, 0);
    CHECK_EQ_INT(r.skip_reasons[HS_SKIP_SYMLINK], 2);

    /* Following links must find the target and survive the loop. */
    hs_scan_opts o;
    hs_scan_opts_init(&o);
    o.follow_symlinks = 1;
    recorder r2 = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r2), HS_OK);
    CHECK_EQ_INT(r2.threats, 1);
#endif
}

static void test_missing_root(void) {
    char p[1200];
    path_join(p, sizeof p, g_tmp, "does-not-exist");
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), p, NULL, record, &r), HS_ERR_NOT_FOUND);
    CHECK_EQ_INT(r.done, 1);
    CHECK_EQ_INT(hs_scan_path(engine(), "", NULL, record, &r), HS_ERR_ARGS);
    CHECK_EQ_INT(hs_scan_path(NULL, p, NULL, record, &r), HS_ERR_ARGS);
}

static void test_missing_db(void) {
    char dir[1100];
    case_dir(dir, sizeof dir, "emptydb");
    hs_engine *e = (hs_engine *)0x1;
    CHECK_EQ_INT(hs_engine_create(dir, &e), HS_ERR_DB);
    CHECK(e == NULL);
    CHECK_EQ_INT(hs_engine_create(NULL, &e), HS_ERR_ARGS);
}

static void test_quarantine_restore_delete(void) {
    char dir[1100], vault[1200], p[1200], vp[1300], name[64], before[65], after[65];
    case_dir(dir, sizeof dir, "quarantine");
    path_join(vault, sizeof vault, g_tmp, "vault");
    path_join(p, sizeof p, dir, "bad.exe");
    write_eicar(p);
    CHECK_EQ_INT(hs_sha256_file(p, before), HS_OK);

    CHECK_EQ_INT(hs_quarantine(p, vault, name), HS_OK);
    CHECK_EQ_INT((long long)strlen(name), 36);
    CHECK(!file_exists(p));
    path_join(vp, sizeof vp, vault, name);
    CHECK(file_exists(vp));
#ifndef _WIN32
    struct stat sb;
    CHECK(stat(vp, &sb) == 0);
    CHECK_EQ_INT(sb.st_mode & 0777, 0600);
    CHECK(stat(vault, &sb) == 0);
    CHECK_EQ_INT(sb.st_mode & 0777, 0700);
#endif

    /* restore refuses to overwrite */
    write_file(p, "new", 3);
    CHECK_EQ_INT(hs_restore(vault, name, p), HS_ERR_EXISTS);
    char p2[1300];
    path_join(p2, sizeof p2, dir, "bad_restored.exe");
    CHECK_EQ_INT(hs_restore(vault, name, p2), HS_OK);
    CHECK(!file_exists(vp));
    CHECK_EQ_INT(hs_sha256_file(p2, after), HS_OK);
    CHECK(strcmp(before, after) == 0);

    /* quarantine again, then delete permanently */
    CHECK_EQ_INT(hs_quarantine(p2, vault, name), HS_OK);
    CHECK_EQ_INT(hs_vault_delete(vault, name), HS_OK);
    path_join(vp, sizeof vp, vault, name);
    CHECK(!file_exists(vp));
    CHECK_EQ_INT(hs_vault_delete(vault, name), HS_ERR_NOT_FOUND);

    /* errors */
    CHECK_EQ_INT(hs_quarantine(p2, vault, name), HS_ERR_NOT_FOUND);
    CHECK_EQ_INT(hs_quarantine(dir, vault, name), HS_ERR_ARGS);
}

static void test_vault_name_validation(void) {
    char vault[1100];
    path_join(vault, sizeof vault, g_tmp, "vault2");
    CHECK_EQ_INT(hs_vault_delete(vault, "../../etc/passwd"), HS_ERR_ARGS);
    CHECK_EQ_INT(hs_vault_delete(vault, "00000000-0000-4000-8000-00000000000G"), HS_ERR_ARGS);
    CHECK_EQ_INT(hs_vault_delete(vault, NULL), HS_ERR_ARGS);
    CHECK_EQ_INT(hs_restore(vault, "..", "x"), HS_ERR_ARGS);
    CHECK_EQ_INT(hs_vault_delete(vault, "00000000-0000-4000-8000-000000000000"), HS_ERR_NOT_FOUND);
}


static long read_file(const char *p, char *buf, size_t cap) {
#ifdef _WIN32
    wchar_t w[1024];
    MultiByteToWideChar(CP_UTF8, 0, p, -1, w, 1024);
    FILE *f = _wfopen(w, L"rb");
#else
    FILE *f = fopen(p, "rb");
#endif
    if (!f) return -1;
    size_t n = fread(buf, 1, cap, f);
    fclose(f);
    return (long)n;
}

static void test_vault_encoded(void) {
    char dir[1100], vault[1200], p[1200], vp[1300], name[64], sha[65], before[65], buf[4096];
    case_dir(dir, sizeof dir, "vault_enc");
    path_join(vault, sizeof vault, dir, "vault");
    path_join(p, sizeof p, dir, "tool.sh");
    write_eicar(p);
#ifndef _WIN32
    chmod(p, 0751);
#endif
    CHECK_EQ_INT(hs_sha256_file(p, before), HS_OK);
    CHECK_EQ_INT(hs_quarantine_ex(p, vault, name, sha), HS_OK);
    CHECK(strcmp(sha, before) == 0);
    CHECK(!file_exists(p));

    /* Stored encoded with a header: no plain EICAR in the vault. */
    path_join(vp, sizeof vp, vault, name);
    long n = read_file(vp, buf, sizeof buf - 1);
    CHECK_EQ_INT(n, 64 + (long)strlen(eicar()));
    buf[n] = 0;
    CHECK(memcmp(buf, "KTRVLT01", 8) == 0);
    for (long i = 0; i + 5 <= n; i++) CHECK(memcmp(buf + i, "EICAR", 5) != 0);

    /* Scanning the vault finds nothing. */
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), vault, NULL, record, &r), HS_OK);
    CHECK_EQ_INT(r.threats, 0);

    /* Restore decodes, verifies and brings the permissions back. */
    CHECK_EQ_INT(hs_restore(vault, name, p), HS_OK);
    CHECK(!file_exists(vp));
    char after[65];
    CHECK_EQ_INT(hs_sha256_file(p, after), HS_OK);
    CHECK(strcmp(after, before) == 0);
#ifndef _WIN32
    struct stat sb;
    CHECK(stat(p, &sb) == 0);
    CHECK_EQ_INT(sb.st_mode & 0777, 0751);
#endif
}

static void test_vault_tamper_detected(void) {
    char dir[1100], vault[1200], p[1200], vp[1300], name[64], buf[4096];
    case_dir(dir, sizeof dir, "vault_tamper");
    path_join(vault, sizeof vault, dir, "vault");
    path_join(p, sizeof p, dir, "a.bin");
    write_file(p, "0123456789abcdef", 16);
    CHECK_EQ_INT(hs_quarantine(p, vault, name), HS_OK);
    path_join(vp, sizeof vp, vault, name);
    long n = read_file(vp, buf, sizeof buf);
    CHECK(n == 64 + 16);
    buf[70] ^= 0x01; /* flip one payload bit */
    CHECK_EQ_INT(write_file(vp, buf, (size_t)n), 0);
    CHECK_EQ_INT(hs_restore(vault, name, p), HS_ERR_VERIFY);
    CHECK(!file_exists(p));
    CHECK(file_exists(vp)); /* the item stays in the vault */
}

static void test_vault_legacy_item(void) {
    char dir[1100], vault[1200], vp[1300], dest[1200], buf[64];
    case_dir(dir, sizeof dir, "vault_legacy");
    path_join(vault, sizeof vault, dir, "vault");
    make_dir(vault);
    path_join(vp, sizeof vp, vault, "11111111-2222-4333-8444-555555555555");
    write_file(vp, "plain old item", 14);
    path_join(dest, sizeof dest, dir, "restored.txt");
    CHECK_EQ_INT(hs_restore(vault, "11111111-2222-4333-8444-555555555555", dest), HS_OK);
    CHECK_EQ_INT(read_file(dest, buf, sizeof buf), 14);
    CHECK(memcmp(buf, "plain old item", 14) == 0);
}

static void test_quarantine_refuses_symlink(void) {
#ifdef _WIN32
    fprintf(stderr, "  (skipped on Windows)\n");
#else
    char dir[1100], vault[1200], target[1200], link_path[1200], name[64];
    case_dir(dir, sizeof dir, "vault_link");
    path_join(vault, sizeof vault, dir, "vault");
    path_join(target, sizeof target, dir, "target.txt");
    write_file(target, "x", 1);
    path_join(link_path, sizeof link_path, dir, "link.txt");
    CHECK(symlink(target, link_path) == 0);
    CHECK_EQ_INT(hs_quarantine(link_path, vault, name), HS_ERR_ARGS);
    CHECK(file_exists(target));
#endif
}

/* ------------------------------------------------------------ watcher ---- */

typedef struct {
    hs_mutex mu;
    int      clean, threats, errors, quarantined;
    char     last_path[1024];
    char     last_threat[256];
    char     last_vault[64];
    int      last_severity;
    int      last_source;
    uint64_t last_size;
    int      for_path; /* events whose path equals `match` */
    char     match[1024];
    int      behavior; /* HS_WATCH_BEHAVIOR alerts */
    char     behavior_path[1024];
    uint32_t behavior_files, behavior_notes;
    int      behavior_source, behavior_severity;
} watch_rec;

static void watch_rec_init(watch_rec *r) {
    memset(r, 0, sizeof *r);
    hs_mutex_init(&r->mu);
}

static void on_watch(hs_watch_event *ev, void *user) {
    watch_rec *r = (watch_rec *)user;
    hs_mutex_lock(&r->mu);
    if (ev->type == HS_WATCH_CLEAN) r->clean++;
    if (ev->type == HS_WATCH_THREAT) {
        r->threats++;
        snprintf(r->last_threat, sizeof r->last_threat, "%s", ev->threat_name ? ev->threat_name : "");
        r->last_severity = ev->severity;
        r->last_source = ev->source;
        if (ev->vault_name) {
            r->quarantined++;
            snprintf(r->last_vault, sizeof r->last_vault, "%s", ev->vault_name);
        }
    }
    if (ev->type == HS_WATCH_ERROR) r->errors++;
    if (ev->type == HS_WATCH_BEHAVIOR) {
        r->behavior++;
        snprintf(r->behavior_path, sizeof r->behavior_path, "%s", ev->path);
        r->behavior_files = ev->file_count;
        r->behavior_notes = ev->note_count;
        r->behavior_source = ev->source;
        r->behavior_severity = ev->severity;
        hs_mutex_unlock(&r->mu);
        hs_watch_event_free(ev);
        return;
    }
    snprintf(r->last_path, sizeof r->last_path, "%s", ev->path);
    r->last_size = ev->size;
    if (r->match[0] && strcmp(ev->path, r->match) == 0) r->for_path++;
    hs_mutex_unlock(&r->mu);
    hs_watch_event_free(ev);
}

static int rec_get(watch_rec *r, const int *field) {
    hs_mutex_lock(&r->mu);
    int v = *field;
    hs_mutex_unlock(&r->mu);
    return v;
}

/* Waits up to `ms` for *field >= want. */
static int wait_for(watch_rec *r, const int *field, int want, int ms) {
    for (int t = 0; t < ms; t += 50) {
        if (rec_get(r, field) >= want) return 1;
        hs_plat_sleep_ms(50);
    }
    return rec_get(r, field) >= want;
}

/* FSEvents reports resolved paths (/private/var/... for /var/...). */
static void canon(char *p, size_t cap) {
#ifdef _WIN32
    (void)p;
    (void)cap;
#else
    char tmp[PATH_MAX];
    if (realpath(p, tmp)) snprintf(p, cap, "%s", tmp);
#endif
}

static hs_watcher *start_watch(const char *dir, watch_rec *r, uint32_t settle, const char *vault) {
    hs_watch_opts o;
    hs_watch_opts_init(&o);
    o.settle_ms = settle;
    o.quarantine_dir = vault;
    const char *paths[] = { dir };
    hs_watcher *w = NULL;
    hs_status st = hs_watch_start(engine(), paths, 1, &o, on_watch, r, &w);
    if (st != HS_OK) {
        fprintf(stderr, "  hs_watch_start: %s\n", hs_status_str(st));
        return NULL;
    }
    hs_plat_sleep_ms(300); /* let the OS stream start before writing */
    return w;
}

static void test_watch_detects_eicar(void) {
    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "watch_eicar");
    canon(dir, sizeof dir);
    watch_rec r;
    watch_rec_init(&r);
    hs_watcher *w = start_watch(dir, &r, 500, NULL);
    CHECK(w != NULL);
    path_join(p, sizeof p, dir, "download.com");
    uint64_t t0 = hs_plat_now_ms();
    write_eicar(p);
    int ok = wait_for(&r, &r.threats, 1, 5000);
    uint64_t took = hs_plat_now_ms() - t0;
    hs_watch_stop(w);
    CHECK(ok);
    CHECK(took < 5000);
    CHECK(strcmp(r.last_path, p) == 0);
    CHECK(strstr(r.last_threat, "EICAR") != NULL);
    CHECK(file_exists(p)); /* notify only */
}

static void test_watch_default_settle_within_5s(void) {
    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "watch_default");
    canon(dir, sizeof dir);
    watch_rec r;
    watch_rec_init(&r);
    hs_watcher *w = start_watch(dir, &r, 2000, NULL);
    CHECK(w != NULL);
    path_join(p, sizeof p, dir, "eicar.txt");
    write_eicar(p);
    int ok = wait_for(&r, &r.threats, 1, 5000);
    hs_watch_stop(w);
    CHECK(ok);
}

static void test_watch_debounce_many_saves(void) {
    char dir[1100], p[1200], content[64];
    case_dir(dir, sizeof dir, "watch_saves");
    canon(dir, sizeof dir);
    watch_rec r;
    watch_rec_init(&r);
    path_join(p, sizeof p, dir, "doc.txt");
    snprintf(r.match, sizeof r.match, "%s", p);
    hs_watcher *w = start_watch(dir, &r, 500, NULL);
    CHECK(w != NULL);
    for (int i = 0; i < 50; i++) {
        snprintf(content, sizeof content, "version %d of the document", i);
        write_file(p, content, strlen(content));
        hs_plat_sleep_ms(10);
    }
    CHECK(wait_for(&r, &r.for_path, 1, 5000));
    hs_plat_sleep_ms(1500); /* any extra scans would arrive by now */
    hs_watch_stop(w);
    CHECK_EQ_INT(r.for_path, 1);
    CHECK_EQ_INT(r.clean, 1);
}

static void test_watch_growing_file_scanned_once(void) {
    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "watch_big");
    canon(dir, sizeof dir);
    watch_rec r;
    watch_rec_init(&r);
    path_join(p, sizeof p, dir, "big.bin");
    snprintf(r.match, sizeof r.match, "%s", p);
    hs_watcher *w = start_watch(dir, &r, 500, NULL);
    CHECK(w != NULL);

    /* HS_TEST_BIG=1 copies 2 GB like the roadmap test; the default writes
     * 32 MB slowly (longer than the settle time) to exercise the same path. */
    const char *big = getenv("HS_TEST_BIG");
    int chunks = (big && *big == '1') ? 2048 : 32;
    int pause = (big && *big == '1') ? 0 : 60;
    size_t chunk = 1024 * 1024;
    char *buf = (char *)calloc(1, chunk);
    CHECK(buf != NULL);
    FILE *f = open_w(p);
    CHECK(f != NULL);
    for (int i = 0; i < chunks; i++) {
        fwrite(buf, 1, chunk, f);
        fflush(f);
        if (pause) hs_plat_sleep_ms((uint32_t)pause);
    }
    fclose(f);
    free(buf);

    CHECK(wait_for(&r, &r.for_path, 1, 10000));
    hs_plat_sleep_ms(1500);
    hs_watch_stop(w);
    CHECK_EQ_INT(r.for_path, 1);
    CHECK_EQ_INT((long long)r.last_size, (long long)chunks * (long long)chunk);
}

static void test_watch_ignores_partial_downloads(void) {
    char dir[1100], part[1200], final_path[1200];
    case_dir(dir, sizeof dir, "watch_part");
    canon(dir, sizeof dir);
    watch_rec r;
    watch_rec_init(&r);
    hs_watcher *w = start_watch(dir, &r, 300, NULL);
    CHECK(w != NULL);
    path_join(part, sizeof part, dir, "setup.exe.crdownload");
    write_eicar(part);
    hs_plat_sleep_ms(1500);
    CHECK_EQ_INT(rec_get(&r, &r.threats), 0);
    CHECK_EQ_INT(rec_get(&r, &r.clean), 0);

    path_join(final_path, sizeof final_path, dir, "setup.exe");
    CHECK(rename(part, final_path) == 0);
    int ok = wait_for(&r, &r.threats, 1, 5000);
    hs_watch_stop(w);
    CHECK(ok);
    CHECK(strcmp(r.last_path, final_path) == 0);
}

static void test_watch_auto_quarantine(void) {
    char dir[1100], vault[1200], p[1200], vp[1300];
    case_dir(dir, sizeof dir, "watch_auto");
    canon(dir, sizeof dir);
    path_join(vault, sizeof vault, g_tmp, "watch_vault");
    watch_rec r;
    watch_rec_init(&r);
    hs_watcher *w = start_watch(dir, &r, 300, vault);
    CHECK(w != NULL);
    path_join(p, sizeof p, dir, "payload.bin");
    write_eicar(p);
    int ok = wait_for(&r, &r.quarantined, 1, 5000);
    hs_watch_stop(w);
    CHECK(ok);
    CHECK(!file_exists(p));
    path_join(vp, sizeof vp, vault, r.last_vault);
    CHECK(file_exists(vp));
}

static void test_watch_notify_and_reload(void) {
    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "watch_notify");
    watch_rec r;
    watch_rec_init(&r);
    hs_watch_opts o;
    hs_watch_opts_init(&o);
    o.settle_ms = 100;
    hs_watcher *w = NULL;
    CHECK_EQ_INT(hs_watch_start(engine(), NULL, 0, &o, on_watch, &r, &w), HS_OK);

    /* Reload the engine while the watcher threads are alive. */
    CHECK_EQ_INT(hs_engine_reload(engine()), HS_OK);
    path_join(p, sizeof p, dir, "x.com");
    write_eicar(p);
    CHECK_EQ_INT(hs_watch_notify(w, p), HS_OK);
    CHECK_EQ_INT(hs_engine_reload(engine()), HS_OK);
    int ok = wait_for(&r, &r.threats, 1, 3000);
    hs_watch_stop(w);
    CHECK(ok);
}

static void test_watch_missing_folder(void) {
    char p[1200];
    path_join(p, sizeof p, g_tmp, "no-such-folder");
    const char *paths[] = { p };
    watch_rec r;
    watch_rec_init(&r);
    hs_watcher *w = (hs_watcher *)0x1;
    CHECK_EQ_INT(hs_watch_start(engine(), paths, 1, NULL, on_watch, &r, &w), HS_ERR_NOT_FOUND);
    CHECK(w == NULL);
    CHECK_EQ_INT(hs_watch_start(engine(), paths, 1, NULL, NULL, &r, &w), HS_ERR_ARGS);
}

/* ------------------------------------------------------------ main ------- */


/* ------------------------------------------------------------ layers ----- */

#ifndef HS_RULES_DIR
#  define HS_RULES_DIR ""
#endif

/* The self-test marker: two halves, so this source never contains it whole. */
static void write_marker(const char *p) {
    char buf[64];
    snprintf(buf, sizeof buf, "%s%s", "KTR-YARA-SELF", "TEST-7f3a91c2");
    write_file(p, buf, strlen(buf));
}

static void reset_layers(void) {
    hs_engine_set_yara_rules(engine(), NULL, 0, NULL, NULL, NULL, 0);
    hs_engine_set_hash_lists(engine(), NULL, 0, NULL);
}

static void test_yara_bundled_rules(void) {
    if (!hs_yara_available()) {
        fprintf(stderr, "  (skipped: built without libyara)\n");
        return;
    }
    const char *dirs[] = { HS_RULES_DIR };
    uint32_t rules = 0, bad = 0;
    char err[512];
    CHECK_EQ_INT(hs_engine_set_yara_rules(engine(), dirs, 1, &rules, &bad, err, sizeof err), HS_OK);
    CHECK_EQ_INT(bad, 0);
    CHECK(rules >= 4);
    CHECK_EQ_INT(hs_engine_yara_rule_count(engine()), rules);

    /* The rule files themselves never match. */
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), HS_RULES_DIR, NULL, record, &r), HS_OK);
    CHECK_EQ_INT(r.threats, 0);

    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "yara_marker");
    path_join(p, sizeof p, dir, "marker.txt");
    write_marker(p);
    memset(&r, 0, sizeof r);
    CHECK_EQ_INT(hs_scan_path(engine(), dir, NULL, record, &r), HS_OK);
    reset_layers();
    CHECK_EQ_INT(r.threats, 1);
    CHECK(strcmp(r.threat_name, "YARA.KTR.TestMarker") == 0);
    CHECK_EQ_INT(r.threat_source, HS_SOURCE_YARA);
    CHECK_EQ_INT(r.threat_severity, HS_SEVERITY_THREAT);
}

static void test_yara_custom_rule_and_severity(void) {
    if (!hs_yara_available()) return;
    char rules_dir[1100], sub[1200], p[1300], files[1100];
    case_dir(rules_dir, sizeof rules_dir, "yara_rules");
    path_join(sub, sizeof sub, rules_dir, "nested");
    make_dir(sub);
    path_join(p, sizeof p, sub, "mine.YARA");
    const char *rule = "rule Custom_Word { strings: $a = \"custom-needle-42\" condition: $a }\n"
                       "rule Maybe_Bad { meta: severity = \"suspicious\" strings: $b = \"odd-needle-77\" condition: $b }\n";
    write_file(p, rule, strlen(rule));
    path_join(p, sizeof p, rules_dir, "ignored.txt"); /* not a rule file */
    write_file(p, "rule {", 6);

    const char *dirs[] = { rules_dir, "/definitely/not/here" };
    uint32_t n = 0, bad = 0;
    CHECK_EQ_INT(hs_engine_set_yara_rules(engine(), dirs, 2, &n, &bad, NULL, 0), HS_OK);
    CHECK_EQ_INT(n, 2);
    CHECK_EQ_INT(bad, 0);

    case_dir(files, sizeof files, "yara_custom");
    path_join(p, sizeof p, files, "a.bin");
    write_file(p, "xx custom-needle-42 yy", 22);
    recorder r = { 0 };
    hs_scan_path(engine(), p, NULL, record, &r);
    CHECK_EQ_INT(r.threats, 1);
    CHECK(strcmp(r.threat_name, "YARA.Custom_Word") == 0);
    CHECK_EQ_INT(r.threat_severity, HS_SEVERITY_THREAT);

    path_join(p, sizeof p, files, "b.bin");
    write_file(p, "odd-needle-77", 13);
    memset(&r, 0, sizeof r);
    hs_scan_path(engine(), p, NULL, record, &r);
    CHECK_EQ_INT(r.threats, 1);
    CHECK_EQ_INT(r.threat_severity, HS_SEVERITY_SUSPICIOUS);

    /* ClamAV still wins for known malware. */
    path_join(p, sizeof p, files, "eicar.com");
    write_eicar(p);
    memset(&r, 0, sizeof r);
    hs_scan_path(engine(), p, NULL, record, &r);
    CHECK_EQ_INT(r.threat_source, HS_SOURCE_CLAMAV);

    /* Removing the rules makes the file clean again. */
    CHECK_EQ_INT(hs_engine_set_yara_rules(engine(), NULL, 0, &n, NULL, NULL, 0), HS_OK);
    CHECK_EQ_INT(n, 0);
    path_join(p, sizeof p, files, "a.bin");
    memset(&r, 0, sizeof r);
    hs_scan_path(engine(), p, NULL, record, &r);
    CHECK_EQ_INT(r.threats, 0);
}

static void test_yara_bad_file_skipped(void) {
    if (!hs_yara_available()) return;
    char rules_dir[1100], p[1200], files[1100];
    case_dir(rules_dir, sizeof rules_dir, "yara_bad");
    path_join(p, sizeof p, rules_dir, "a_good.yar");
    const char *good = "rule Good_One { strings: $a = \"good-needle-1\" condition: $a }\n";
    write_file(p, good, strlen(good));
    path_join(p, sizeof p, rules_dir, "b_broken.yar");
    const char *broken = "rule Broken { strings: $a = \"x\" condition: $nope }\n";
    write_file(p, broken, strlen(broken));

    const char *dirs[] = { rules_dir };
    uint32_t n = 0, bad = 0;
    char err[512];
    CHECK_EQ_INT(hs_engine_set_yara_rules(engine(), dirs, 1, &n, &bad, err, sizeof err), HS_OK);
    CHECK_EQ_INT(n, 1);
    CHECK_EQ_INT(bad, 1);
    CHECK(strstr(err, "b_broken.yar") != NULL);

    case_dir(files, sizeof files, "yara_bad_files");
    path_join(p, sizeof p, files, "g.txt");
    write_file(p, "good-needle-1", 13);
    recorder r = { 0 };
    hs_scan_path(engine(), files, NULL, record, &r);
    reset_layers();
    CHECK_EQ_INT(r.threats, 1);
}

static void test_hash_list(void) {
    char dir[1100], list[1200], p[1200], other[1200], hex[65];
    case_dir(dir, sizeof dir, "hashlist");
    path_join(p, sizeof p, dir, "sample.bin");
    write_file(p, "pretend malware sample", 22);
    CHECK_EQ_INT(hs_sha256_file(p, hex), HS_OK);
    path_join(other, sizeof other, dir, "other.bin");
    write_file(other, "something else", 14);

    char text[512];
    snprintf(text, sizeof text,
             "################\n# MalwareBazaar recent\n#\n"
             "0000000000000000000000000000000000000000000000000000000000000000\n"
             "\"2024-01-01\",\"%s\",\"x\"\n"   /* CSV style */
             "%s\n",                          /* and a duplicate */
             hex, hex);
    path_join(list, sizeof list, g_tmp, "malwarebazaar.txt");
    write_file(list, text, strlen(text));
    const char *lists[] = { list, "/missing/list.txt" };
    uint64_t count = 0;
    CHECK_EQ_INT(hs_engine_set_hash_lists(engine(), lists, 2, &count), HS_OK);
    CHECK_EQ_INT(count, 2); /* zero hash + sample, duplicate dropped */
    CHECK_EQ_INT(hs_engine_hash_count(engine()), 2);

    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, NULL, record, &r), HS_OK);
    CHECK_EQ_INT(r.threats, 1);
    CHECK_EQ_INT(r.cleans, 1);
    CHECK(strstr(r.threat_path, "sample.bin") != NULL);
    CHECK(strcmp(r.threat_name, "HashList.malwarebazaar") == 0);
    CHECK_EQ_INT(r.threat_source, HS_SOURCE_HASHLIST);

    CHECK_EQ_INT(hs_engine_set_hash_lists(engine(), NULL, 0, &count), HS_OK);
    CHECK_EQ_INT(count, 0);
    memset(&r, 0, sizeof r);
    hs_scan_path(engine(), dir, NULL, record, &r);
    CHECK_EQ_INT(r.threats, 0);
}

/* ------------------------------------------------------------ startup ---- */

static void test_code_signature(void) {
#if defined(__APPLE__)
    int sig = -1;
    char signer[256];
    CHECK_EQ_INT(hs_code_signature("/bin/ls", &sig, signer, sizeof signer), HS_OK);
    CHECK_EQ_INT(sig, HS_SIG_SYSTEM);
    CHECK(strcmp(signer, "Apple") == 0);

    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "codesig");
    path_join(p, sizeof p, dir, "tool.sh");
    write_file(p, "#!/bin/sh\necho hi\n", 18);
    CHECK_EQ_INT(hs_code_signature(p, &sig, signer, sizeof signer), HS_OK);
    CHECK_EQ_INT(sig, HS_SIG_UNSIGNED);
    path_join(p, sizeof p, dir, "missing");
    CHECK_EQ_INT(hs_code_signature(p, &sig, NULL, 0), HS_ERR_NOT_FOUND);
#else
    fprintf(stderr, "  (macOS only for now)\n");
#endif
}

static void test_startup_describe(void) {
#if defined(__APPLE__) || defined(_WIN32)
    hs_startup_item *it = NULL;
#  if defined(__APPLE__)
    const char *shell = "/bin/sh", *cmd = "/bin/sh -c \"echo ZWNobyBoaQ== | base64 -d | sh\"";
#  else
    const char *shell = "C:\\Windows\\System32\\WindowsPowerShell\\v1.0\\powershell.exe",
               *cmd = "powershell.exe -w hidden -enc ZQBjAGgAbwAgAGgAaQA=";
#  endif
    CHECK_EQ_INT(hs_startup_describe(HS_STARTUP_LOGIN_ITEM, 0, "x", NULL, shell, cmd, &it), HS_OK);
    CHECK(it != NULL);
    CHECK(it->flags & HS_FLAG_INTERPRETER);
    CHECK(it->flags & HS_FLAG_ENCODED);
    CHECK_EQ_INT(it->suspicious, 1);
    CHECK_EQ_INT(it->program_exists, 1);
    CHECK_EQ_INT(it->signature, HS_SIG_SYSTEM);
    hs_startup_list_free(it, 1);
    CHECK_EQ_INT(hs_startup_describe(HS_STARTUP_LOGIN_ITEM, 0, "x", NULL, NULL, NULL, &it), HS_ERR_ARGS);
#else
    fprintf(stderr, "  (no startup scanner on this OS)\n");
#endif
}

#if defined(__APPLE__)
static void write_plist(const char *path, const char *label, const char *const *args, int nargs, int disabled) {
    char buf[4096];
    size_t n = (size_t)snprintf(buf, sizeof buf,
                                "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
                                "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" "
                                "\"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">\n"
                                "<plist version=\"1.0\"><dict><key>Label</key><string>%s</string>"
                                "<key>ProgramArguments</key><array>",
                                label);
    for (int i = 0; i < nargs; i++) n += (size_t)snprintf(buf + n, sizeof buf - n, "<string>%s</string>", args[i]);
    n += (size_t)snprintf(buf + n, sizeof buf - n, "</array>%s<key>RunAtLoad</key><true/></dict></plist>\n",
                          disabled ? "<key>Disabled</key><true/>" : "");
    write_file(path, buf, n);
}
#endif

static void test_startup_launchd_dir(void) {
#if defined(__APPLE__)
    char dir[1100], p[1200], script[1200], hidden_dir[1200], hidden[1300];
    case_dir(dir, sizeof dir, "launchagents");
    canon(dir, sizeof dir);
    path_join(script, sizeof script, dir, "payload.sh");
    write_file(script, "#!/bin/sh\n", 10);
    chmod(script, 0755);
    path_join(hidden_dir, sizeof hidden_dir, dir, ".cache");
    make_dir(hidden_dir);
    path_join(hidden, sizeof hidden, hidden_dir, "run.py");
    write_file(hidden, "print(1)\n", 9);

    const char *a1[] = { "/bin/ls", "-l" };
    path_join(p, sizeof p, dir, "a.system.plist");
    write_plist(p, "com.example.system", a1, 2, 0);
    const char *a2[] = { script };
    path_join(p, sizeof p, dir, "b.temp.plist");
    write_plist(p, "com.example.temp", a2, 1, 0);
    const char *a3[] = { "/no/such/program" };
    path_join(p, sizeof p, dir, "c.missing.plist");
    write_plist(p, "com.example.missing", a3, 1, 1);
    const char *a4[] = { "/usr/bin/python3", hidden };
    path_join(p, sizeof p, dir, "d.interp.plist");
    write_plist(p, "com.example.interp", a4, 2, 0);
    path_join(p, sizeof p, dir, ".hidden.plist"); /* dot files are skipped */
    write_plist(p, "com.example.dot", a1, 1, 0);
    path_join(p, sizeof p, dir, "notes.txt");
    write_file(p, "x", 1);

    hs_startup_vec v;
    memset(&v, 0, sizeof v);
    hs_startup_scan_launchd_dir(&v, dir, HS_STARTUP_LAUNCH_AGENT, 0);
    hs_startup_vec_done(&v);
    int found = 0;
    for (int i = 0; i < v.count; i++) {
        const hs_startup_item *it = &v.items[i];
        CHECK_EQ_INT(it->kind, HS_STARTUP_LAUNCH_AGENT);
        CHECK(it->location && strstr(it->location, ".plist"));
        if (strcmp(it->name, "com.example.system") == 0) {
            found++;
            CHECK_EQ_INT(it->signature, HS_SIG_SYSTEM);
            CHECK_EQ_INT(it->suspicious, 0);
            CHECK(it->command && strcmp(it->command, "/bin/ls -l") == 0);
            CHECK_EQ_INT(it->enabled, 1);
        } else if (strcmp(it->name, "com.example.temp") == 0) {
            found++;
            CHECK_EQ_INT(it->signature, HS_SIG_UNSIGNED);
            CHECK(it->flags & HS_FLAG_TEMP_FOLDER);
            CHECK_EQ_INT(it->suspicious, 1);
        } else if (strcmp(it->name, "com.example.missing") == 0) {
            found++;
            CHECK(it->flags & HS_FLAG_MISSING);
            CHECK_EQ_INT(it->program_exists, 0);
            CHECK_EQ_INT(it->enabled, 0);
            CHECK_EQ_INT(it->suspicious, 0);
        } else if (strcmp(it->name, "com.example.interp") == 0) {
            found++;
            CHECK(it->flags & HS_FLAG_INTERPRETER);
            CHECK(it->flags & HS_FLAG_HIDDEN);
            CHECK_EQ_INT(it->suspicious, 1);
        }
    }
    CHECK_EQ_INT(v.count, 4);
    CHECK_EQ_INT(found, 4);
    hs_startup_list_free(v.items, v.count);

    hs_startup_item *items = NULL;
    int n = -1;
    CHECK_EQ_INT(hs_startup_list(&items, &n), HS_OK);
    CHECK(n >= 0);
    for (int i = 0; i < n; i++) CHECK(items[i].name != NULL && items[i].location != NULL);
    hs_startup_list_free(items, n);
#else
    fprintf(stderr, "  (macOS only)\n");
#endif
}

static void test_watch_suspicious_not_quarantined(void) {
    if (!hs_yara_available()) return;
    char rules_dir[1100], p[1200], dir[1100], vault[1100];
    case_dir(rules_dir, sizeof rules_dir, "watch_rules");
    path_join(p, sizeof p, rules_dir, "s.yar");
    const char *rule = "rule Watch_Susp { meta: severity = \"suspicious\" strings: $a = \"watch-needle-9\" condition: $a }\n";
    write_file(p, rule, strlen(rule));
    const char *dirs[] = { rules_dir };
    CHECK_EQ_INT(hs_engine_set_yara_rules(engine(), dirs, 1, NULL, NULL, NULL, 0), HS_OK);

    case_dir(dir, sizeof dir, "watch_susp");
    canon(dir, sizeof dir);
    case_dir(vault, sizeof vault, "watch_susp_vault");
    watch_rec r;
    watch_rec_init(&r);
    hs_watcher *w = start_watch(dir, &r, 300, vault);
    CHECK(w != NULL);
    path_join(p, sizeof p, dir, "maybe.txt");
    write_file(p, "watch-needle-9", 14);
    int ok = wait_for(&r, &r.threats, 1, 5000);
    hs_watch_stop(w);
    reset_layers();
    CHECK(ok);
    CHECK_EQ_INT(r.quarantined, 0);
    CHECK_EQ_INT(r.last_severity, HS_SEVERITY_SUSPICIOUS);
    CHECK_EQ_INT(r.last_source, HS_SOURCE_YARA);
    CHECK(file_exists(p));
}


/* ------------------------------------------------------------ Phase 8 ---- */

static void test_agent_json(void) {
    const char *err = NULL;
    const char *text = "{\"a\":[1,-2,3.5,\"x\\u00e9\\ud83d\\ude00\\n\",true,null],\"b\":{\"c\":\"d\"}}";
    hs_json_doc *d = hs_json_parse(text, strlen(text), &err);
    CHECK(d != NULL);
    const hs_json *root = hs_json_root(d);
    const hs_json *a = hs_json_get(root, "a");
    CHECK(a && a->type == HS_JARRAY && a->len == 6);
    CHECK_EQ_INT(a->child->v.i, 1);
    CHECK_EQ_INT(a->child->next->v.i, -2);
    CHECK(strcmp(a->child->next->next->next->v.s, "x\xc3\xa9\xf0\x9f\x98\x80\n") == 0);
    CHECK(strcmp(hs_json_str(hs_json_get(root, "b"), "c"), "d") == 0);
    hs_json_free(d);

    const char *bad[] = { "", "{", "{\"a\":}", "[1,]", "{\"a\":1}x", "\"\\ud800\"", "\"\x01\"", "\"\xc0\xaf\"",
                          "\"\\u0000\"", "01", "1e", "[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[1]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]]" };
    for (size_t i = 0; i < sizeof bad / sizeof bad[0]; i++) {
        hs_json_doc *x = hs_json_parse(bad[i], strlen(bad[i]), &err);
        if (x) fprintf(stderr, "  accepted: %s\n", bad[i]);
        CHECK(x == NULL);
    }

    hs_jw w;
    hs_jw_init(&w);
    hs_jw_obj_begin(&w);
    hs_jw_str(&w, "s", "q\"\\\n\x01");
    hs_jw_key(&w, "o");
    hs_jw_obj_begin(&w);
    hs_jw_int(&w, "i", -5);
    hs_jw_obj_end(&w);
    hs_jw_arr_begin(&w, "l");
    hs_jw_str(&w, NULL, "a");
    hs_jw_str(&w, NULL, "b");
    hs_jw_arr_end(&w);
    hs_jw_bool(&w, "t", 1);
    hs_jw_obj_end(&w);
    size_t n;
    const char *line = hs_jw_line(&w, &n);
    CHECK(line != NULL);
    CHECK(strcmp(line, "{\"s\":\"q\\\"\\\\\\n\\u0001\",\"o\":{\"i\":-5},\"l\":[\"a\",\"b\"],\"t\":true}\n") == 0);
    d = hs_json_parse(line, n - 1, &err);
    CHECK(d != NULL);
    hs_json_free(d);
    hs_jw_free(&w);
}

static void test_agent_paths(void) {
#ifdef _WIN32
    CHECK(hs_agent_valid_path("C:\\Users\\me\\Downloads"));
    CHECK(hs_agent_valid_path("\\\\server\\share\\file"));
    CHECK(!hs_agent_valid_path("Downloads"));
    CHECK(!hs_agent_valid_path("C:\\a\\..\\b"));
    CHECK(!hs_agent_valid_path("C:\\a\\file.txt:stream"));
    CHECK(!hs_agent_valid_path("\\\\?\\C:\\x"));
    CHECK(!hs_agent_valid_path("\\\\.\\PhysicalDrive0"));
#else
    CHECK(hs_agent_valid_path("/Users/me/Downloads"));
    CHECK(hs_agent_valid_path("/"));
    CHECK(hs_agent_valid_path("/a/.hidden/..file"));
    CHECK(!hs_agent_valid_path("relative/path"));
    CHECK(!hs_agent_valid_path("/a/../etc/passwd"));
    CHECK(!hs_agent_valid_path("/a/./b"));
    CHECK(!hs_agent_valid_path("/a/.."));
    CHECK(!hs_agent_valid_path("/a\nb"));
#endif
    CHECK(!hs_agent_valid_path(""));
    CHECK(!hs_agent_valid_path(NULL));
    char longp[HS_AGENT_MAX_PATH + 10];
    memset(longp, 'a', sizeof longp);
    longp[0] = '/';
    longp[sizeof longp - 1] = '\0';
    CHECK(!hs_agent_valid_path(longp));
}

static int parse_req(const char *line, hs_agent_req *r) {
    const char *err = NULL;
    return hs_agent_parse_request(line, strlen(line), r, &err);
}

static void test_agent_requests(void) {
    hs_agent_req r;
#ifdef _WIN32
#  define P1 "C:\\\\a"
#  define P2 "C:\\\\b"
#  define PBAD "C:\\\\a\\\\..\\\\b"
#else
#  define P1 "/a"
#  define P2 "/b"
#  define PBAD "/a/../b"
#endif
    CHECK_EQ_INT(parse_req("{\"id\":4,\"cmd\":\"scan\",\"paths\":[\"" P1 "\",\"" P2 "\"],\"exclusions\":[\"" P1
                           "\"],\"max_file_size\":10,\"low_priority\":true,\"threads\":2}",
                           &r),
                 0);
    CHECK_EQ_INT(r.cmd, HS_REQ_SCAN);
    CHECK_EQ_INT(r.id, 4);
    CHECK_EQ_INT(r.npaths, 2);
    CHECK_EQ_INT(r.nexclusions, 1);
    CHECK_EQ_INT(r.max_file_size, 10);
    CHECK_EQ_INT(r.low_priority, 1);
    CHECK_EQ_INT(r.threads, 2);
    CHECK_EQ_INT(r.use_cache, 1);
    CHECK(r.paths[2] == NULL);
    hs_agent_req_free(&r);
    CHECK_EQ_INT(parse_req("{\"id\":2,\"cmd\":\"watch_start\",\"paths\":[\"" P1 "\"]}", &r), 0);
    CHECK_EQ_INT(r.behavior, 1);
    hs_agent_req_free(&r);
    CHECK_EQ_INT(parse_req("{\"id\":3,\"cmd\":\"watch_start\",\"paths\":[\"" P1 "\"],\"behavior\":false}", &r), 0);
    CHECK_EQ_INT(r.behavior, 0);
    hs_agent_req_free(&r);

    /* Path validation applies to every list and field. */
    CHECK_EQ_INT(parse_req("{\"id\":5,\"cmd\":\"scan\",\"paths\":[\"" PBAD "\"]}", &r), -1);
    CHECK_EQ_INT(r.id, 5); /* still known, so the error reply can name it */
    CHECK_EQ_INT(parse_req("{\"id\":6,\"cmd\":\"scan\",\"paths\":[\"" P1 "\"],\"exclusions\":[\"rel\"]}", &r), -1);
    CHECK_EQ_INT(parse_req("{\"id\":7,\"cmd\":\"scan\",\"paths\":[]}", &r), -1);
    CHECK_EQ_INT(parse_req("{\"id\":8,\"cmd\":\"quarantine\",\"path\":\"rel\"}", &r), -1);
    CHECK_EQ_INT(parse_req("{\"id\":9,\"cmd\":\"restore\",\"name\":\"../../etc\",\"path\":\"" P1 "\"}", &r), -1);
    CHECK_EQ_INT(parse_req("{\"id\":9,\"cmd\":\"restore\",\"name\":\"0123abcd-0123-4abc-8def-0123456789ab\",\"path\":\""
                           P1 "\"}",
                           &r),
                 0);
    hs_agent_req_free(&r);
    CHECK_EQ_INT(parse_req("{\"id\":1,\"cmd\":\"rm_rf\"}", &r), -1);
    CHECK_EQ_INT(parse_req("{\"id\":-1,\"cmd\":\"ping\"}", &r), -1);
    CHECK_EQ_INT(parse_req("[1,2]", &r), -1);
    CHECK_EQ_INT(parse_req("{\"cmd\":\"hello\",\"token\":\"short\"}", &r), -1);
    CHECK_EQ_INT(parse_req("{\"id\":1,\"cmd\":\"scan\",\"paths\":[\"" P1 "\"],\"max_file_size\":-1}", &r), -1);
    CHECK_EQ_INT(parse_req("{\"id\":1,\"cmd\":\"watch_start\",\"paths\":[\"" P1 "\"],\"settle_ms\":99999999}", &r), -1);
    CHECK(hs_agent_token_equal("abc", "abc"));
    CHECK(!hs_agent_token_equal("abc", "abd"));
    CHECK(!hs_agent_token_equal("abc", "abcd"));
}

static void test_agent_state(void) {
    hs_agent_state s;
    hs_agent_state_init(&s);
    const char *folders[] = { P1, P2 };
    CHECK_EQ_INT(hs_agent_strv_set(&s.folders, &s.nfolders, folders, 2), 0);
    s.watching = 1;
    s.settle_ms = 1500;
    s.auto_quarantine = 1;
    CHECK_EQ_INT(s.behavior, 1); /* on unless the app turns it off */
    s.behavior = 0;
    s.yara_set = 1; /* an empty list: YARA explicitly off */
    char *text = hs_agent_state_encode(&s);
    CHECK(text != NULL);
    hs_agent_state t;
    CHECK_EQ_INT(hs_agent_state_parse(text, strlen(text), &t), 0);
    CHECK_EQ_INT(t.watching, 1);
    CHECK_EQ_INT(t.nfolders, 2);
    CHECK_EQ_INT(t.settle_ms, 1500);
    CHECK_EQ_INT(t.auto_quarantine, 1);
    CHECK_EQ_INT(t.behavior, 0);
    CHECK_EQ_INT(t.yara_set, 1);
    CHECK_EQ_INT(t.nyara, 0);
    CHECK_EQ_INT(t.hashes_set, 0);
    hs_agent_state_free(&t);
    free(text);
    hs_agent_state_free(&s);
    /* Bad paths in a hand-edited file are dropped, not trusted. */
    const char *edited = "{\"watch\":{\"folders\":[\"" PBAD "\",\"" P1 "\"]}}";
    CHECK_EQ_INT(hs_agent_state_parse(edited, strlen(edited), &t), 0);
    CHECK_EQ_INT(t.nfolders, 1);
    CHECK_EQ_INT(t.behavior, 1); /* state files from before Phase 11 */
    hs_agent_state_free(&t);
    CHECK_EQ_INT(hs_agent_state_parse("{oops", 5, &t), -1);
}

static void sha_hex(const char *path, char out[65]) {
    if (hs_sha256_file(path, out) != HS_OK) out[0] = '\0';
}

static void test_rules_manifest(void) {
    char dir[1100], a[1200], b[1200], m[1200], line[256], hex[65], bad[256];
    case_dir(dir, sizeof dir, "manifest");
    path_join(a, sizeof a, dir, "a.yar");
    const char *rule = "rule manifest_rule { strings: $a = \"manifest-needle-1\" condition: $a }\n";
    write_file(a, rule, strlen(rule));
    path_join(m, sizeof m, dir, "MANIFEST.sha256");
    CHECK_EQ_INT(hs_rules_verify(dir, bad, sizeof bad), HS_ERR_NOT_FOUND);
    sha_hex(a, hex);
    snprintf(line, sizeof line, "# bundled rules\n%s  a.yar\n", hex);
    write_file(m, line, strlen(line));
    CHECK_EQ_INT(hs_rules_verify(dir, bad, sizeof bad), HS_OK);

    /* An extra rule file that isn't listed. */
    path_join(b, sizeof b, dir, "b.yar");
    write_file(b, rule, strlen(rule));
    CHECK_EQ_INT(hs_rules_verify(dir, bad, sizeof bad), HS_ERR_VERIFY);
    CHECK(strstr(bad, "b.yar") != NULL);
    hs_plat_unlink(b);

    /* A modified rule file. */
    write_file(a, "rule x { condition: true }\n", 27);
    CHECK_EQ_INT(hs_rules_verify(dir, bad, sizeof bad), HS_ERR_VERIFY);
    CHECK(strstr(bad, "a.yar") != NULL);
    if (hs_yara_available()) {
        const char *dirs[] = { dir };
        uint32_t rules = 9, badn = 0;
        char err[256];
        CHECK_EQ_INT(hs_engine_set_yara_rules(engine(), dirs, 1, &rules, &badn, err, sizeof err), HS_OK);
        CHECK_EQ_INT(rules, 0); /* the tampered folder is skipped... */
        CHECK_EQ_INT(badn, 1);  /* ...and reported */
        CHECK(strstr(err, "modified") != NULL);
        hs_engine_set_yara_rules(engine(), NULL, 0, NULL, NULL, NULL, 0);
    }

    /* Manifest lines can't point outside the folder. */
    unsigned char sha[32];
    const char *name;
    size_t len;
    snprintf(line, sizeof line, "%s  ../x.yar", hex);
    CHECK_EQ_INT(hs_manifest_parse_line(line, strlen(line), sha, &name, &len), -1);
    snprintf(line, sizeof line, "%s  /etc/x.yar", hex);
    CHECK_EQ_INT(hs_manifest_parse_line(line, strlen(line), sha, &name, &len), -1);
    CHECK_EQ_INT(hs_manifest_parse_line("  # c", 5, sha, &name, &len), 0);
}

static void test_bundled_rules_manifest(void) {
    char bad[256];
    hs_status st = hs_rules_verify(HS_RULES_DIR, bad, sizeof bad);
    if (st != HS_OK) fprintf(stderr, "  bundled rules: %s %s\n", hs_status_str(st), bad);
    CHECK_EQ_INT(st, HS_OK);
}

static void test_vault_header_check(void) {
    char dir[1100], vault[1100], p[1200], item[1300], name[64];
    case_dir(dir, sizeof dir, "vhdr");
    case_dir(vault, sizeof vault, "vhdr_vault");
    path_join(p, sizeof p, dir, "x.bin");
    write_file(p, "hello vault", 11);
    CHECK_EQ_INT(hs_quarantine(p, vault, name), HS_OK);
    path_join(item, sizeof item, vault, name);
    unsigned char hdr[64];
    FILE *f = hs_plat_fopen(item, "rb");
    CHECK(f != NULL);
    size_t got = fread(hdr, 1, sizeof hdr, f);
    fclose(f);
    CHECK_EQ_INT(got, 64);
    uint64_t size = 0;
    CHECK_EQ_INT(hs_vault_header_check(hdr, 64, &size, NULL), 1);
    CHECK_EQ_INT(size, 11);
    CHECK_EQ_INT(hs_vault_header_check(hdr, 63, NULL, NULL), 0);
    hdr[60] = 1; /* reserved byte */
    CHECK_EQ_INT(hs_vault_header_check(hdr, 64, NULL, NULL), 0);
}

/* ------------------------------------------------------------ Phase 10 --- */

static void fill_mixed_tree(const char *dir, int clean, int threats) {
    char sub[1200], p[1300], name[64];
    path_join(sub, sizeof sub, dir, "sub");
    make_dir(sub);
    for (int i = 0; i < clean; i++) {
        snprintf(name, sizeof name, "c%03d.txt", i);
        path_join(p, sizeof p, i % 2 ? sub : dir, name);
        char body[64];
        int n = snprintf(body, sizeof body, "clean file %d", i);
        write_file(p, body, (size_t)n);
    }
    for (int i = 0; i < threats; i++) {
        snprintf(name, sizeof name, "t%02d.com", i);
        path_join(p, sizeof p, i % 2 ? sub : dir, name);
        write_eicar(p);
    }
}

static void test_scan_threads_same_result(void) {
    char dir[1100];
    case_dir(dir, sizeof dir, "threads");
    fill_mixed_tree(dir, 60, 3);
    for (uint32_t t = 1; t <= 8; t *= 2) {
        hs_scan_opts o;
        hs_scan_opts_init(&o);
        o.threads = t;
        recorder r = { 0 };
        CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r), HS_OK);
        CHECK_EQ_INT(r.cleans, 60);
        CHECK_EQ_INT(r.threats, 3);
        CHECK_EQ_INT(r.last_done.files_scanned, 63);
        CHECK_EQ_INT(r.last_done.threats_found, 3);
        CHECK_EQ_INT(r.done, 1);
    }
    /* Automatic thread count, low priority. */
    hs_scan_opts o;
    hs_scan_opts_init(&o);
    o.low_priority = 1;
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r), HS_OK);
    CHECK_EQ_INT(r.last_done.files_scanned, 63);
    CHECK(hs_cpu_count() >= 1);
}

typedef struct {
    hs_engine *e;
    uint32_t   delay_ms;
    int        cancel;
} pause_ctl;

static void unpause_later(void *arg) {
    pause_ctl *c = (pause_ctl *)arg;
    hs_plat_sleep_ms(c->delay_ms);
    if (c->cancel) hs_scan_cancel(c->e);
    else hs_scan_pause(c->e, 0);
}

static void test_scan_pause(void) {
    char dir[1100];
    case_dir(dir, sizeof dir, "pause");
    fill_mixed_tree(dir, 10, 0);
    for (uint32_t t = 1; t <= 4; t += 3) {
        hs_scan_opts o;
        hs_scan_opts_init(&o);
        o.threads = t;
        hs_scan_pause(engine(), 1);
        pause_ctl ctl = { engine(), 400, 0 };
        hs_thread th;
        CHECK_EQ_INT(hs_thread_start(&th, unpause_later, &ctl), 0);
        uint64_t t0 = hs_plat_now_ms();
        recorder r = { 0 };
        hs_status st = hs_scan_path(engine(), dir, &o, record, &r);
        uint64_t took = hs_plat_now_ms() - t0;
        hs_thread_join(&th);
        CHECK_EQ_INT(st, HS_OK);
        CHECK(took >= 350);
        CHECK_EQ_INT(r.cleans, 10);
    }
    /* Cancel works while paused. */
    hs_scan_pause(engine(), 1);
    pause_ctl ctl = { engine(), 200, 1 };
    hs_thread th;
    CHECK_EQ_INT(hs_thread_start(&th, unpause_later, &ctl), 0);
    recorder r = { 0 };
    hs_status st = hs_scan_path(engine(), dir, NULL, record, &r);
    hs_thread_join(&th);
    hs_scan_pause(engine(), 0);
    CHECK_EQ_INT(st, HS_ERR_CANCELLED);
    CHECK_EQ_INT(r.cleans, 0);
}

static void test_scan_cache(void) {
    char dir[1100], cpath[1100], p[1300];
    case_dir(dir, sizeof dir, "cache");
    fill_mixed_tree(dir, 20, 2);
    path_join(cpath, sizeof cpath, g_tmp, "scan-cache.bin");
    hs_scan_cache *cache = NULL;
    CHECK_EQ_INT(hs_cache_open(cpath, &cache), HS_OK);
    CHECK_EQ_INT(hs_cache_count(cache), 0);

    hs_scan_opts o;
    hs_scan_opts_init(&o);
    o.cache = cache;
    recorder r = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r), HS_OK);
    CHECK_EQ_INT(r.last_done.files_cached, 0);
    CHECK_EQ_INT(hs_cache_count(cache), 20); /* threats are never cached */

    recorder r2 = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r2), HS_OK);
    CHECK_EQ_INT(r2.last_done.files_cached, 20);
    CHECK_EQ_INT(r2.last_done.files_scanned, 22);
    CHECK_EQ_INT(r2.threats, 2); /* threats are still found */

    /* A changed file (same size, new content and time) is scanned again. */
    path_join(p, sizeof p, dir, "c000.txt");
    hs_plat_sleep_ms(20);
    write_eicar(p);
    recorder r3 = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r3), HS_OK);
    CHECK_EQ_INT(r3.threats, 3);
    CHECK_EQ_INT(r3.last_done.files_cached, 19);

    /* Saved and loaded again. */
    CHECK_EQ_INT(hs_cache_save(cache), HS_OK);
    hs_cache_close(cache);
    cache = NULL;
    CHECK_EQ_INT(hs_cache_open(cpath, &cache), HS_OK);
    CHECK_EQ_INT(hs_cache_count(cache), 20); /* includes the old entry of c000.txt */
    o.cache = cache;
    recorder r4 = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r4), HS_OK);
    CHECK_EQ_INT(r4.last_done.files_cached, 19);

    /* New detection layers invalidate every entry. */
    char list[1200];
    path_join(list, sizeof list, g_tmp, "cache-list.txt");
    const char *line = "0000000000000000000000000000000000000000000000000000000000000001\n";
    write_file(list, line, strlen(line));
    const char *files[] = { list };
    CHECK_EQ_INT(hs_engine_set_hash_lists(engine(), files, 1, NULL), HS_OK);
    recorder r5 = { 0 };
    CHECK_EQ_INT(hs_scan_path(engine(), dir, &o, record, &r5), HS_OK);
    CHECK_EQ_INT(r5.last_done.files_cached, 0);
    hs_engine_set_hash_lists(engine(), NULL, 0, NULL);

    hs_cache_clear(cache);
    CHECK_EQ_INT(hs_cache_count(cache), 0);
    hs_cache_close(cache);

    /* A damaged file starts empty instead of failing. */
    write_file(cpath, "KTRCACH1\x05\x00\x00\x00garbage", 19);
    CHECK_EQ_INT(hs_cache_open(cpath, &cache), HS_OK);
    CHECK_EQ_INT(hs_cache_count(cache), 0);
    hs_cache_close(cache);
}

static void test_fullscreen_query(void) {
    int v = hs_fullscreen_active();
    CHECK(v == -1 || v == 0 || v == 1);
}

typedef struct {
    const char *name;
    void (*fn)(void);
} test_case;

/* ------------------------------------------------------------ behavior --- */

static void write_random(const char *path, size_t n, const char *header) {
    unsigned char *buf = (unsigned char *)malloc(n);
    CHECK(buf != NULL);
    if (!buf) return;
    CHECK(hs_plat_random(buf, n) == 0);
    if (header) memcpy(buf, header, strlen(header));
    write_file(path, (const char *)buf, n);
    free(buf);
}

static void test_behavior_classify(void) {
    unsigned char rnd[65536], text[65536];
    CHECK(hs_plat_random(rnd, sizeof rnd) == 0);
    for (size_t i = 0; i < sizeof text; i++) text[i] = (unsigned char)("the quick brown fox jumps "[i % 26]);
    CHECK(hs_behavior_entropy(rnd, sizeof rnd) > 7.9);
    CHECK(hs_behavior_entropy(text, sizeof text) < 5.0);
    CHECK(hs_behavior_entropy(rnd, 0) == 0.0);

    CHECK(hs_behavior_known_compressed((const unsigned char *)"PK\x03\x04....", 8));
    CHECK(hs_behavior_known_compressed((const unsigned char *)"\xff\xd8\xff\xe0", 4));
    CHECK(hs_behavior_known_compressed((const unsigned char *)"\0\0\0\x20" "ftypisom", 12));
    CHECK(!hs_behavior_known_compressed((const unsigned char *)"\x13\x37\x00\x42", 4));

    CHECK(hs_behavior_is_ransom_ext("/u/Documents/report.docx.locked"));
    CHECK(hs_behavior_is_ransom_ext("C:\\Users\\a\\photo.JPG.WNCRY"));
    CHECK(!hs_behavior_is_ransom_ext("/u/Documents/locked.docx"));
    CHECK(hs_behavior_is_ransom_note("/u/Documents/HOW_TO_DECRYPT_FILES.txt"));
    CHECK(hs_behavior_is_ransom_note("/u/Documents/_readme.txt"));
    CHECK(hs_behavior_is_ransom_note("C:\\x\\Restore-Files.html"));
    CHECK(!hs_behavior_is_ransom_note("/u/Documents/readme.txt"));
    CHECK(!hs_behavior_is_ransom_note("/u/Documents/decrypt.py"));

    char dir[1100], p[1200];
    case_dir(dir, sizeof dir, "behavior_classify");
    struct { const char *name; size_t size; const char *header; int want; } cases[] = {
        /* Random after a fixed start: about 1 in 1,600 random buffers begins
         * like an MPEG frame, gzip, zlib or MZ and would count as compressed. */
        { "blob.docx", 32768, "\x13\x37\x42\x42", HS_BH_ENCRYPTED },
        { "archive.zip", 32768, "PK\x03\x04", HS_BH_NONE }, /* compressed on purpose */
        { "tiny.bin", 1000, NULL, HS_BH_NONE },               /* too small to judge */
        { "a.pdf.locked", 10, NULL, HS_BH_RANSOM_EXT },
        { "HOW_TO_DECRYPT.txt", 10, NULL, HS_BH_NOTE },
    };
    for (size_t i = 0; i < sizeof cases / sizeof cases[0]; i++) {
        path_join(p, sizeof p, dir, cases[i].name);
        write_random(p, cases[i].size, cases[i].header);
        int fd = -1;
        CHECK(hs_plat_open_read(p, &fd) == 0);
        CHECK_EQ_INT(hs_behavior_classify(p, fd, cases[i].size), cases[i].want);
        hs_plat_close(fd);
    }
    path_join(p, sizeof p, dir, "notes.txt");
    write_file(p, (const char *)text, sizeof text);
    int fd = -1;
    CHECK(hs_plat_open_read(p, &fd) == 0);
    CHECK_EQ_INT(hs_behavior_classify(p, fd, sizeof text), HS_BH_NONE);
    hs_plat_close(fd);
    /* git objects are zlib streams written in bulk: never counted */
    CHECK_EQ_INT(hs_behavior_classify("/r/.git/objects/ab/cdef.locked", -1, 0), HS_BH_NONE);
}

static void test_behavior_tracker(void) {
    char path[64], *dir = NULL;
    uint32_t files = 0;
    int notes = 0;

    hs_behavior *b = hs_behavior_new(10, 5000);
    CHECK(b != NULL);
    for (int i = 0; i < 9; i++) {
        snprintf(path, sizeof path, "/home/u/Docs/sub%d/f%d.bin", i % 2, i);
        CHECK_EQ_INT(hs_behavior_record(b, path, HS_BH_ENCRYPTED, 1000 + (uint64_t)i, &dir, &files, &notes), 0);
    }
    /* the same file again does not count twice */
    CHECK_EQ_INT(hs_behavior_record(b, "/home/u/Docs/sub0/f0.bin", HS_BH_ENCRYPTED, 1100, &dir, &files, &notes), 0);
    CHECK_EQ_INT(hs_behavior_record(b, "/home/u/Docs/f9.bin.locked", HS_BH_RANSOM_EXT, 1200, &dir, &files, &notes), 1);
    CHECK(dir != NULL && strcmp(dir, "/home/u/Docs") == 0);
    CHECK_EQ_INT((int)files, 10);
    CHECK_EQ_INT(notes, 0);
    free(dir);
    dir = NULL;
    /* cooldown: an ongoing attack does not alert again right away */
    for (int i = 0; i < 20; i++) {
        snprintf(path, sizeof path, "/home/u/Docs/g%d.bin", i);
        CHECK_EQ_INT(hs_behavior_record(b, path, HS_BH_ENCRYPTED, 2000 + (uint64_t)i, &dir, &files, &notes), 0);
    }
    hs_behavior_free(b);

    /* old sightings fall out of the window */
    b = hs_behavior_new(5, 1000);
    for (int i = 0; i < 4; i++) {
        snprintf(path, sizeof path, "/d/a%d", i);
        hs_behavior_record(b, path, HS_BH_ENCRYPTED, 0, &dir, &files, &notes);
    }
    CHECK_EQ_INT(hs_behavior_record(b, "/d/a4", HS_BH_ENCRYPTED, 5000, &dir, &files, &notes), 0);
    hs_behavior_free(b);

    /* a ransom note lowers the bar to a quarter of the threshold (min 3) */
    b = hs_behavior_new(20, 30000);
    CHECK_EQ_INT(hs_behavior_record(b, "/d/x/HOW_TO_DECRYPT.txt", HS_BH_NOTE, 0, &dir, &files, &notes), 0);
    for (int i = 0; i < 4; i++) {
        snprintf(path, sizeof path, "/d/x/f%d", i);
        CHECK_EQ_INT(hs_behavior_record(b, path, HS_BH_ENCRYPTED, 10, &dir, &files, &notes), 0);
    }
    CHECK_EQ_INT(hs_behavior_record(b, "/d/x/f4", HS_BH_ENCRYPTED, 10, &dir, &files, &notes), 1);
    CHECK(dir != NULL && strcmp(dir, "/d/x") == 0);
    CHECK_EQ_INT(notes, 1);
    free(dir);
    hs_behavior_free(b);
}

static hs_watcher *start_behavior_watch(const char *dir, watch_rec *r, uint32_t threshold) {
    hs_watch_opts o;
    hs_watch_opts_init(&o);
    o.settle_ms = 300;
    o.report_clean = 0;
    o.behavior_threshold = threshold;
    const char *paths[] = { dir };
    hs_watcher *w = NULL;
    if (hs_watch_start(engine(), paths, 1, &o, on_watch, r, &w) != HS_OK) return NULL;
    hs_plat_sleep_ms(300);
    return w;
}

static void test_watch_ransomware_alert(void) {
    char dir[1100], sub[1200], p[1300], name[64];
    case_dir(dir, sizeof dir, "watch_ransom");
    canon(dir, sizeof dir);
    path_join(sub, sizeof sub, dir, "Photos");
    make_dir(sub);
    watch_rec r;
    watch_rec_init(&r);
    hs_watcher *w = start_behavior_watch(dir, &r, 0); /* default threshold: 20 */
    CHECK(w != NULL);
    for (int i = 0; i < 30; i++) {
        snprintf(name, sizeof name, "IMG_%04d.jpg", i);
        path_join(p, sizeof p, sub, name);
        write_random(p, 16384, NULL); /* "encrypted": no JPEG header any more */
    }
    int ok = wait_for(&r, &r.behavior, 1, 8000);
    hs_plat_sleep_ms(1000); /* the rest of the batch must not alert again */
    hs_watch_stop(w);
    CHECK(ok);
    CHECK_EQ_INT(r.behavior, 1);
    CHECK(strcmp(r.behavior_path, sub) == 0);
    CHECK(r.behavior_files >= 20);
    CHECK_EQ_INT(r.behavior_source, HS_SOURCE_BEHAVIOR);
    CHECK_EQ_INT(r.behavior_severity, HS_SEVERITY_SUSPICIOUS);
    CHECK(file_exists(p)); /* nothing is moved */
}

static void test_watch_behavior_ignores_archives(void) {
    char dir[1100], p[1200], name[64];
    case_dir(dir, sizeof dir, "watch_archives");
    canon(dir, sizeof dir);
    watch_rec r;
    watch_rec_init(&r);
    hs_watcher *w = start_behavior_watch(dir, &r, 5);
    CHECK(w != NULL);
    for (int i = 0; i < 20; i++) {
        snprintf(name, sizeof name, "photo%d.jpg", i);
        path_join(p, sizeof p, dir, name);
        write_random(p, 16384, "\xff\xd8\xff\xe0");
        snprintf(name, sizeof name, "bundle%d.zip", i);
        path_join(p, sizeof p, dir, name);
        write_random(p, 16384, "PK\x03\x04");
    }
    hs_plat_sleep_ms(2500);
    hs_watch_stop(w);
    CHECK_EQ_INT(r.behavior, 0);
}

static void test_watch_behavior_off(void) {
    char dir[1100], p[1200], name[64];
    case_dir(dir, sizeof dir, "watch_behavior_off");
    canon(dir, sizeof dir);
    watch_rec r;
    watch_rec_init(&r);
    hs_watch_opts o;
    hs_watch_opts_init(&o);
    o.settle_ms = 300;
    o.behavior = 0;
    o.behavior_threshold = 3;
    const char *paths[] = { dir };
    hs_watcher *w = NULL;
    CHECK_EQ_INT(hs_watch_start(engine(), paths, 1, &o, on_watch, &r, &w), HS_OK);
    hs_plat_sleep_ms(300);
    for (int i = 0; i < 6; i++) {
        snprintf(name, sizeof name, "f%d.locked", i);
        path_join(p, sizeof p, dir, name);
        write_random(p, 8192, NULL);
    }
    hs_plat_sleep_ms(2000);
    hs_watch_stop(w);
    CHECK_EQ_INT(r.behavior, 0);
}

static const test_case TESTS[] = {
    { "version", test_version },
    { "sha256", test_sha256 },
    { "clean_file", test_clean_file },
    { "eicar", test_eicar },
    { "eicar_in_zip", test_eicar_in_zip },
    { "unreadable_file", test_unreadable_file },
    { "cancel", test_cancel },
    { "unicode_names", test_unicode_names },
    { "exclusions", test_exclusions },
    { "max_file_size", test_max_file_size },
    { "symlink_skipped", test_symlink_skipped },
    { "missing_root", test_missing_root },
    { "missing_db", test_missing_db },
    { "quarantine_restore_delete", test_quarantine_restore_delete },
    { "vault_name_validation", test_vault_name_validation },
    { "vault_encoded", test_vault_encoded },
    { "vault_tamper_detected", test_vault_tamper_detected },
    { "vault_legacy_item", test_vault_legacy_item },
    { "quarantine_refuses_symlink", test_quarantine_refuses_symlink },
    { "watch_detects_eicar", test_watch_detects_eicar },
    { "watch_default_settle_within_5s", test_watch_default_settle_within_5s },
    { "watch_debounce_many_saves", test_watch_debounce_many_saves },
    { "watch_growing_file_scanned_once", test_watch_growing_file_scanned_once },
    { "watch_ignores_partial_downloads", test_watch_ignores_partial_downloads },
    { "watch_auto_quarantine", test_watch_auto_quarantine },
    { "watch_notify_and_reload", test_watch_notify_and_reload },
    { "watch_missing_folder", test_watch_missing_folder },
    { "yara_bundled_rules", test_yara_bundled_rules },
    { "yara_custom_rule_and_severity", test_yara_custom_rule_and_severity },
    { "yara_bad_file_skipped", test_yara_bad_file_skipped },
    { "hash_list", test_hash_list },
    { "code_signature", test_code_signature },
    { "startup_describe", test_startup_describe },
    { "startup_launchd_dir", test_startup_launchd_dir },
    { "watch_suspicious_not_quarantined", test_watch_suspicious_not_quarantined },
    { "agent_json", test_agent_json },
    { "agent_paths", test_agent_paths },
    { "agent_requests", test_agent_requests },
    { "agent_state", test_agent_state },
    { "rules_manifest", test_rules_manifest },
    { "bundled_rules_manifest", test_bundled_rules_manifest },
    { "vault_header_check", test_vault_header_check },
    { "scan_threads_same_result", test_scan_threads_same_result },
    { "scan_pause", test_scan_pause },
    { "scan_cache", test_scan_cache },
    { "fullscreen_query", test_fullscreen_query },
    { "behavior_classify", test_behavior_classify },
    { "behavior_tracker", test_behavior_tracker },
    { "watch_ransomware_alert", test_watch_ransomware_alert },
    { "watch_behavior_ignores_archives", test_watch_behavior_ignores_archives },
    { "watch_behavior_off", test_watch_behavior_off },
};

int main(int argc, char **argv) {
    make_tmp_root();
    make_db();

    int ran = 0;
    for (size_t i = 0; i < sizeof TESTS / sizeof TESTS[0]; i++) {
        if (argc > 1 && strcmp(argv[1], TESTS[i].name) != 0) continue;
        int before = g_failures;
        TESTS[i].fn();
        printf("%s %s\n", g_failures == before ? "PASS" : "FAIL", TESTS[i].name);
        ran++;
    }
    if (ran == 0) {
        fprintf(stderr, "unknown test: %s\n", argc > 1 ? argv[1] : "");
        g_failures++;
    }

    hs_engine_destroy(g_engine);
    remove_tree(g_tmp);
    return g_failures ? 1 : 0;
}
