/* agent.c — hs-agent: the scanner process (Phase 8).
 *
 * Owns the ClamAV engine, the folder watcher and the quarantine vault, and
 * serves one UI client over loopback TCP with newline-delimited JSON (see
 * proto.h). If a malicious file crashes libclamav, only this process dies;
 * the UI restarts it. Protection keeps running while the UI is closed: the
 * watcher config and detection layers are saved in agent-state.json and
 * restored on start, and watcher events that arrive with no client connected
 * are kept in agent-pending.jsonl and replayed to the next client.
 *
 *   hs-agent [--data DIR] [--db DIR] [--port N]
 *
 * DIR defaults to the app's data folder (macOS ~/Library/Application
 * Support/KillingTheRats, Windows %LOCALAPPDATA%\KillingTheRats), which is
 * how the login item (SMAppService LaunchAgent / Run key) starts it.
 *
 * Files in DIR:
 *   agent.json           {"port":…,"token":…,"pid":…} (0600; the client reads it)
 *   agent.lock           single-instance lock
 *   agent-state.json     what to restore after a restart
 *   agent-pending.jsonl  watcher events nobody received yet
 *   scan-cache.bin       files known to be clean (Phase 10)
 *   quarantine/          the vault
 *   logs/agent.log, logs/agent-crash.log
 *
 * Threads: the main thread does all socket reads (select), a scan thread
 * runs scans one after another, an ops thread runs everything slow
 * (loading signatures, quarantine, rules), and the watcher has its own.
 * Writes to the client are serialised by `wlock`.
 *
 * Exit codes: 0 normal or already running (so launchd's KeepAlive doesn't
 * retry), 2 bad arguments / startup failure, 4 refused to run as
 * root/administrator. */
#include <errno.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "hs_core.h"
#include "platform/atomic.h"
#include "platform/platform.h"
#include "proto.h"

#ifdef _WIN32
#  ifndef WIN32_LEAN_AND_MEAN
#    define WIN32_LEAN_AND_MEAN
#  endif
#  include <winsock2.h>
#  include <ws2tcpip.h>
#  include <windows.h>
#  include <io.h>
#  include <process.h>
typedef SOCKET sock_t;
#  define BAD_SOCK INVALID_SOCKET
#  define close_sock closesocket
#  define getpid_ _getpid
#  pragma comment(lib, "ws2_32.lib")
#else
#  include <arpa/inet.h>
#  include <fcntl.h>
#  include <netinet/in.h>
#  include <netinet/tcp.h>
#  include <sys/file.h>
#  include <sys/select.h>
#  include <sys/socket.h>
#  include <sys/stat.h>
#  include <unistd.h>
#  if defined(__APPLE__)
#    include <execinfo.h>
#  endif
typedef int sock_t;
#  define BAD_SOCK (-1)
#  define close_sock close
#  define getpid_ getpid
#endif

#ifndef HS_CORE_VERSION
#  define HS_CORE_VERSION "0"
#endif

#define HELLO_TIMEOUT_MS 5000
#define PENDING_MAX_BYTES (2u * 1024 * 1024)
#define LOG_MAX_BYTES (1u * 1024 * 1024)

enum { ENGINE_NONE, ENGINE_LOADING, ENGINE_READY, ENGINE_FAILED };

typedef struct job {
    struct job  *next;
    hs_agent_req req;
} job;

typedef struct {
    job     *head;
    job     *tail;
    hs_mutex m;
    hs_cond  c;
} queue;

typedef struct {
    sock_t s;
    char  *buf;
    size_t len;
    uint64_t deadline; /* pending handshake only */
} conn;

static struct {
    char *data_dir, *db_dir, *vault_dir, *logs_dir;
    char *info_path, *state_path, *pending_path, *cache_path, *log_path, *crash_path;
    char  token[HS_AGENT_TOKEN_HEX + 1];
    int   port;

    hs_mutex lock;  /* engine fields, state, watcher */
    hs_mutex elock; /* publishes `engine` to the reader thread (cancel/pause) */
    hs_engine *engine;
    int        engine_state;
    int        engine_error; /* hs_status of the last failed load */
    hs_watcher *watcher;
    hs_agent_state state;
    hs_scan_cache *cache;

    hs_mutex wlock; /* client socket writes + pending journal */
    sock_t   client;
    int      client_broken;

    queue scans, ops;
    int64_t last_scan_id;
    hs_atomic_int cancel_upto; /* scans with id <= this are cancelled */
    hs_atomic_int paused;
    hs_atomic_int stopping;
    sock_t listener;

    FILE *log;
    hs_mutex log_lock;
} g;

/* ------------------------------------------------------------ logging ---- */

static void log_msg(const char *fmt, ...) {
    hs_mutex_lock(&g.log_lock);
    if (g.log) {
        time_t t = time(NULL);
        struct tm tmv;
#ifdef _WIN32
        localtime_s(&tmv, &t);
#else
        localtime_r(&t, &tmv);
#endif
        char ts[32];
        strftime(ts, sizeof ts, "%Y-%m-%d %H:%M:%S", &tmv);
        fprintf(g.log, "%s [%d] ", ts, (int)getpid_());
        va_list ap;
        va_start(ap, fmt);
        vfprintf(g.log, fmt, ap);
        va_end(ap);
        fputc('\n', g.log);
        fflush(g.log);
    }
    hs_mutex_unlock(&g.log_lock);
}

static char *join2(const char *a, const char *b) {
    size_t na = strlen(a), nb = strlen(b);
    char *p = (char *)malloc(na + nb + 2);
    if (!p) return NULL;
    memcpy(p, a, na);
    p[na] = HS_PATH_SEP;
    memcpy(p + na + 1, b, nb + 1);
    return p;
}

static void open_log(void) {
    hs_plat_stat st;
    if (hs_plat_stat_path(g.log_path, &st) == 0 && st.size > LOG_MAX_BYTES) {
        size_t cap = strlen(g.log_path) + 3;
        char *old = (char *)malloc(cap);
        if (old) {
            snprintf(old, cap, "%s.1", g.log_path);
            hs_plat_unlink(old);
            rename(g.log_path, old);
            free(old);
        }
    }
    g.log = hs_plat_fopen(g.log_path, "a");
}

/* --------------------------------------------------------- crash notes --- */

#ifdef _WIN32
static HANDLE g_crash_handle = INVALID_HANDLE_VALUE;

static LONG WINAPI on_crash(EXCEPTION_POINTERS *info) {
    if (g_crash_handle != INVALID_HANDLE_VALUE) {
        char msg[128];
        int n = _snprintf(msg, sizeof msg, "hs-agent crashed: exception 0x%08lx at %p\n",
                          (unsigned long)info->ExceptionRecord->ExceptionCode,
                          info->ExceptionRecord->ExceptionAddress);
        DWORD w;
        if (n > 0) WriteFile(g_crash_handle, msg, (DWORD)n, &w, NULL);
    }
    return EXCEPTION_CONTINUE_SEARCH;
}

static void install_crash_handler(void) {
    wchar_t *w = NULL;
    int n = MultiByteToWideChar(CP_UTF8, 0, g.crash_path, -1, NULL, 0);
    if (n > 0 && (w = (wchar_t *)malloc((size_t)n * sizeof *w)) != NULL) {
        MultiByteToWideChar(CP_UTF8, 0, g.crash_path, -1, w, n);
        g_crash_handle = CreateFileW(w, FILE_APPEND_DATA, FILE_SHARE_READ, NULL, OPEN_ALWAYS, 0, NULL);
        free(w);
    }
    SetUnhandledExceptionFilter(on_crash);
}
#else
static int g_crash_fd = -1;

static void write_str(int fd, const char *s) {
    ssize_t r = write(fd, s, strlen(s));
    (void)r;
}

static void on_crash(int sig) {
    if (g_crash_fd >= 0) {
        char num[16];
        int n = sig, i = 15;
        num[i] = '\0';
        do {
            num[--i] = (char)('0' + n % 10);
            n /= 10;
        } while (n && i > 0);
        write_str(g_crash_fd, "hs-agent crashed: signal ");
        write_str(g_crash_fd, num + i);
        write_str(g_crash_fd, "\n");
#  if defined(__APPLE__)
        void *frames[64];
        int count = backtrace(frames, 64);
        backtrace_symbols_fd(frames, count, g_crash_fd);
#  endif
        write_str(g_crash_fd, "--\n");
    }
    signal(sig, SIG_DFL);
    raise(sig);
}

static void install_crash_handler(void) {
    g_crash_fd = open(g.crash_path, O_WRONLY | O_CREAT | O_APPEND, 0600);
    int sigs[] = { SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGABRT };
    for (size_t i = 0; i < sizeof sigs / sizeof sigs[0]; i++) signal(sigs[i], on_crash);
}
#endif

/* ------------------------------------------------------------ files ------ */

/* Writes `text` to `path` through a temporary file (0600) and a rename. */
static int write_private(const char *path, const char *text) {
    size_t n = strlen(path);
    char *tmp = (char *)malloc(n + 5);
    if (!tmp) return ENOMEM;
    snprintf(tmp, n + 5, "%s.tmp", path);
    hs_plat_unlink(tmp);
    FILE *f = hs_plat_fopen(tmp, "wb");
    if (!f) {
        free(tmp);
        return EACCES;
    }
    hs_plat_make_private_noexec(tmp);
    size_t len = strlen(text);
    int ok = fwrite(text, 1, len, f) == len;
    ok = (fclose(f) == 0) && ok;
    if (ok) {
#ifdef _WIN32
        hs_plat_unlink(path);
#endif
        ok = rename(tmp, path) == 0;
    }
    if (!ok) hs_plat_unlink(tmp);
    free(tmp);
    return ok ? 0 : EIO;
}

static char *read_all(const char *path, size_t max, size_t *len) {
    FILE *f = hs_plat_fopen(path, "rb");
    if (!f) return NULL;
    char *buf = (char *)malloc(max + 1);
    size_t n = buf ? fread(buf, 1, max, f) : 0;
    fclose(f);
    if (!buf) return NULL;
    buf[n] = '\0';
    *len = n;
    return buf;
}

static void save_state_locked(void) {
    char *text = hs_agent_state_encode(&g.state);
    if (!text || write_private(g.state_path, text) != 0) log_msg("could not save %s", g.state_path);
    free(text);
}

/* ------------------------------------------------------------ sending ---- */

static int send_all(sock_t s, const char *p, size_t n) {
    while (n > 0) {
#ifdef _WIN32
        int w = send(s, p, (int)(n > 0x7fffffff ? 0x7fffffff : n), 0);
#elif defined(MSG_NOSIGNAL)
        ssize_t w = send(s, p, n, MSG_NOSIGNAL);
#else
        ssize_t w = send(s, p, n, 0);
#endif
        if (w <= 0) {
#ifndef _WIN32
            if (w < 0 && errno == EINTR) continue;
#endif
            return -1;
        }
        p += w;
        n -= (size_t)w;
    }
    return 0;
}

/* Sends one line to the client. With `journal`, keeps it for the next client
 * when nobody is connected. */
static void send_line(const char *line, size_t n, int journal) {
    hs_mutex_lock(&g.wlock);
    if (g.client != BAD_SOCK && !g.client_broken) {
        if (send_all(g.client, line, n) != 0) g.client_broken = 1;
        else journal = 0;
    }
    if (journal) {
        hs_plat_stat st;
        int ok = hs_plat_stat_path(g.pending_path, &st) != 0 || st.size + n <= PENDING_MAX_BYTES;
        FILE *f = ok ? hs_plat_fopen(g.pending_path, "ab") : NULL;
        if (f) {
            hs_plat_make_private_noexec(g.pending_path);
            fwrite(line, 1, n, f);
            fclose(f);
        }
    }
    hs_mutex_unlock(&g.wlock);
}

static void send_jw(hs_jw *w, int journal) {
    size_t n;
    const char *line = hs_jw_line(w, &n);
    if (line) send_line(line, n, journal);
    hs_jw_free(w);
}

static void reply_begin(hs_jw *w, int64_t id, int ok) {
    hs_jw_init(w);
    hs_jw_obj_begin(w);
    hs_jw_int(w, "id", id);
    hs_jw_bool(w, "ok", ok);
}

static void reply_ok(int64_t id) {
    if (id < 0) return;
    hs_jw w;
    reply_begin(&w, id, 1);
    hs_jw_obj_end(&w);
    send_jw(&w, 0);
}

static void reply_err(int64_t id, int status, const char *msg) {
    if (id < 0) return;
    hs_jw w;
    reply_begin(&w, id, 0);
    hs_jw_int(&w, "status", status);
    hs_jw_str(&w, "error", msg ? msg : hs_status_str((hs_status)status));
    hs_jw_obj_end(&w);
    send_jw(&w, 0);
}

static const char *engine_word(int s) {
    switch (s) {
    case ENGINE_LOADING: return "loading";
    case ENGINE_READY: return "ready";
    case ENGINE_FAILED: return "failed";
    default: return "none";
    }
}

/* Appends engine and protection facts. Caller holds g.lock. */
static void put_info_locked(hs_jw *w) {
    hs_jw_int(w, "protocol", HS_AGENT_PROTOCOL);
    hs_jw_int(w, "pid", (int64_t)getpid_());
    hs_jw_str(w, "core_version", hs_version());
    hs_jw_str(w, "engine", engine_word(g.engine_state));
    if (g.engine_state == ENGINE_FAILED) hs_jw_int(w, "engine_error", g.engine_error);
    hs_jw_bool(w, "yara_available", hs_yara_available());
    if (g.engine) {
        hs_jw_str(w, "db_version", hs_engine_db_version(g.engine));
        hs_jw_uint(w, "db_time", hs_engine_db_time(g.engine));
        hs_jw_uint(w, "signatures", hs_engine_signature_count(g.engine));
        hs_jw_uint(w, "yara_rules", hs_engine_yara_rule_count(g.engine));
        hs_jw_uint(w, "hashes", hs_engine_hash_count(g.engine));
    }
    hs_jw_bool(w, "watching", g.watcher != NULL);
    hs_jw_bool(w, "auto_quarantine", g.watcher != NULL && g.state.auto_quarantine);
    hs_jw_uint(w, "cache_entries", g.cache ? hs_cache_count(g.cache) : 0);
    hs_jw_bool(w, "paused", hs_atomic_load(&g.paused) != 0);
}

static void reply_info(int64_t id) {
    if (id < 0) return;
    hs_jw w;
    reply_begin(&w, id, 1);
    hs_mutex_lock(&g.lock);
    put_info_locked(&w);
    hs_mutex_unlock(&g.lock);
    hs_jw_obj_end(&w);
    send_jw(&w, 0);
}

static void send_state_event(void) {
    hs_jw w;
    hs_jw_init(&w);
    hs_jw_obj_begin(&w);
    hs_jw_str(&w, "evt", "state");
    hs_mutex_lock(&g.lock);
    put_info_locked(&w);
    hs_mutex_unlock(&g.lock);
    hs_jw_obj_end(&w);
    send_jw(&w, 0);
}

/* ------------------------------------------------------------ queues ----- */

static void queue_init(queue *q) {
    q->head = q->tail = NULL;
    hs_mutex_init(&q->m);
    hs_cond_init(&q->c);
}

static void queue_push(queue *q, job *j) {
    j->next = NULL;
    hs_mutex_lock(&q->m);
    if (q->tail) q->tail->next = j;
    else q->head = j;
    q->tail = j;
    hs_cond_signal(&q->c);
    hs_mutex_unlock(&q->m);
}

/* NULL once stopping and empty. */
static job *queue_pop(queue *q) {
    hs_mutex_lock(&q->m);
    while (!q->head && !hs_atomic_load(&g.stopping)) hs_cond_wait_ms(&q->c, &q->m, 500);
    job *j = q->head;
    if (j) {
        q->head = j->next;
        if (!q->head) q->tail = NULL;
    }
    hs_mutex_unlock(&q->m);
    return j;
}

static void queue_wake(queue *q) {
    hs_mutex_lock(&q->m);
    hs_cond_broadcast(&q->c);
    hs_mutex_unlock(&q->m);
}

static void job_free(job *j) {
    hs_agent_req_free(&j->req);
    free(j);
}

/* ------------------------------------------------------------ watcher ---- */

static void on_watch(hs_watch_event *ev, void *user) {
    (void)user;
    hs_jw w;
    hs_jw_init(&w);
    hs_jw_obj_begin(&w);
    hs_jw_str(&w, "evt", "watch");
    hs_jw_str(&w, "type", ev->type == HS_WATCH_THREAT     ? "threat"
                          : ev->type == HS_WATCH_ERROR    ? "error"
                          : ev->type == HS_WATCH_BEHAVIOR ? "behavior"
                                                          : "clean");
    hs_jw_str(&w, "path", ev->path);
    hs_jw_uint(&w, "size", ev->size);
    if (ev->type == HS_WATCH_THREAT) {
        hs_jw_str(&w, "threat", ev->threat_name);
        hs_jw_int(&w, "source", ev->source);
        hs_jw_int(&w, "severity", ev->severity);
        if (ev->vault_name) hs_jw_str(&w, "vault", ev->vault_name);
        if (ev->sha256) hs_jw_str(&w, "sha256", ev->sha256);
        hs_jw_int(&w, "qstatus", ev->quarantine_status);
        log_msg("watch: %s in %s%s%s", ev->threat_name ? ev->threat_name : "?", ev->path ? ev->path : "?",
                ev->vault_name ? " -> quarantined as " : "", ev->vault_name ? ev->vault_name : "");
    }
    if (ev->type == HS_WATCH_BEHAVIOR) {
        hs_jw_str(&w, "threat", ev->threat_name);
        hs_jw_int(&w, "source", ev->source);
        hs_jw_int(&w, "severity", ev->severity);
        hs_jw_uint(&w, "files", ev->file_count);
        hs_jw_uint(&w, "notes", ev->note_count);
        log_msg("watch: %s in %s (%u files, %u notes)", ev->threat_name ? ev->threat_name : "?",
                ev->path ? ev->path : "?", ev->file_count, ev->note_count);
    }
    if (ev->error_message) hs_jw_str(&w, "error", ev->error_message);
    if (ev->type == HS_WATCH_ERROR) hs_jw_int(&w, "code", ev->error_code);
    hs_jw_obj_end(&w);
    /* Clean results only matter to a live client; threats and errors are kept. */
    send_jw(&w, ev->type != HS_WATCH_CLEAN);
    hs_watch_event_free(ev);
}

/* Caller holds g.lock and the engine is ready. */
static hs_status start_watcher_locked(void) {
    if (g.watcher) {
        hs_watch_stop(g.watcher);
        g.watcher = NULL;
    }
    if (!g.state.watching || g.state.nfolders == 0) return HS_OK;
    hs_watch_opts o;
    hs_watch_opts_init(&o);
    if (g.state.settle_ms) o.settle_ms = g.state.settle_ms;
    o.max_file_size = g.state.max_file_size;
    o.quarantine_dir = g.state.auto_quarantine ? g.vault_dir : NULL;
    o.behavior = g.state.behavior;
    const char **excl = (const char **)calloc((size_t)g.state.nexclusions + 1, sizeof *excl);
    if (!excl) return HS_ERR_NOMEM;
    for (int i = 0; i < g.state.nexclusions; i++) excl[i] = g.state.exclusions[i];
    o.exclusions = g.state.nexclusions ? excl : NULL;
    hs_status st = hs_watch_start(g.engine, (const char **)g.state.folders, g.state.nfolders, &o, on_watch, NULL,
                                  &g.watcher);
    free(excl);
    log_msg("watcher %s (%d folders): %s", st == HS_OK ? "started" : "failed", g.state.nfolders, hs_status_str(st));
    return st;
}

/* ------------------------------------------------------------ scans ------ */

typedef struct {
    int64_t    id;
    hs_engine *e;
    uint64_t base[6]; /* files, bytes, threats, skipped, errors, cached */
    uint64_t cur[6];
} scan_run;

static void put_counters(hs_jw *w, const scan_run *r) {
    static const char *names[6] = { "files", "bytes", "threats", "skipped", "errors", "cached" };
    for (int i = 0; i < 6; i++) hs_jw_uint(w, names[i], r->base[i] + r->cur[i]);
}

static void scan_event_begin(hs_jw *w, const scan_run *r, const char *type) {
    hs_jw_init(w);
    hs_jw_obj_begin(w);
    hs_jw_str(w, "evt", "scan");
    hs_jw_int(w, "scan", r->id);
    hs_jw_str(w, "type", type);
}

static void on_scan_event(const hs_event *ev, void *user) {
    scan_run *r = (scan_run *)user;
    r->cur[0] = ev->files_scanned;
    r->cur[1] = ev->bytes_scanned;
    r->cur[2] = ev->threats_found;
    r->cur[3] = ev->files_skipped;
    r->cur[4] = ev->errors;
    r->cur[5] = ev->files_cached;
    hs_jw w;
    switch (ev->type) {
    case HS_EVT_FILE_START:
        /* Closes the race where cancel lands between two paths. */
        if (hs_atomic_load(&g.cancel_upto) >= r->id) hs_scan_cancel(r->e);
        return;
    case HS_EVT_PROGRESS:
        scan_event_begin(&w, r, "progress");
        if (ev->path) hs_jw_str(&w, "path", ev->path);
        put_counters(&w, r);
        break;
    case HS_EVT_THREAT:
        scan_event_begin(&w, r, "threat");
        hs_jw_str(&w, "path", ev->path ? ev->path : "");
        hs_jw_str(&w, "threat", ev->threat_name ? ev->threat_name : "Unknown");
        hs_jw_int(&w, "source", ev->source);
        hs_jw_int(&w, "severity", ev->severity);
        log_msg("scan %lld: %s in %s", (long long)r->id, ev->threat_name ? ev->threat_name : "?",
                ev->path ? ev->path : "?");
        break;
    case HS_EVT_FILE_ERROR:
        scan_event_begin(&w, r, "error");
        hs_jw_str(&w, "path", ev->path ? ev->path : "");
        hs_jw_str(&w, "message", ev->error_message ? ev->error_message : "error");
        hs_jw_int(&w, "code", ev->error_code);
        break;
    default:
        return;
    }
    hs_jw_obj_end(&w);
    send_jw(&w, 0);
}

static void send_done(scan_run *r, int status, const char *message) {
    hs_jw w;
    scan_event_begin(&w, r, "done");
    put_counters(&w, r);
    hs_jw_int(&w, "status", status);
    if (message) hs_jw_str(&w, "message", message);
    hs_jw_obj_end(&w);
    send_jw(&w, 0);
}

static void run_scan(hs_agent_req *q) {
    scan_run r;
    memset(&r, 0, sizeof r);
    r.id = q->id;
    if (hs_atomic_load(&g.cancel_upto) >= q->id) {
        send_done(&r, HS_ERR_CANCELLED, NULL);
        return;
    }
    hs_mutex_lock(&g.lock);
    hs_engine *e = g.engine_state == ENGINE_READY ? g.engine : NULL;
    hs_scan_cache *cache = q->use_cache ? g.cache : NULL;
    hs_mutex_unlock(&g.lock);
    if (!e) {
        send_done(&r, HS_ERR_INIT, "signatures are not loaded");
        return;
    }
    r.e = e;

    hs_scan_opts o;
    hs_scan_opts_init(&o);
    o.recursive = q->recursive;
    o.max_file_size = q->max_file_size;
    o.exclusions = q->nexclusions ? q->exclusions : NULL;
    o.threads = (uint32_t)q->threads;
    o.low_priority = q->low_priority;
    o.cache = cache;

    int status = HS_OK;
    const char *message = NULL;
    int single = q->npaths == 1;
    log_msg("scan %lld: %d path(s)%s", (long long)q->id, q->npaths, q->low_priority ? ", low priority" : "");
    for (int i = 0; i < q->npaths; i++) {
        if (hs_atomic_load(&g.cancel_upto) >= q->id || hs_atomic_load(&g.stopping)) {
            status = HS_ERR_CANCELLED;
            break;
        }
        memset(r.cur, 0, sizeof r.cur);
        hs_status st = hs_scan_path(e, q->paths[i], &o, on_scan_event, &r);
        for (int k = 0; k < 6; k++) r.base[k] += r.cur[k];
        memset(r.cur, 0, sizeof r.cur);
        if (st == HS_ERR_CANCELLED) {
            status = st;
            break;
        }
        if (st != HS_OK) {
            if (single) {
                status = st;
                message = q->paths[i];
            } else if (st != HS_ERR_NOT_FOUND) {
                hs_jw w;
                scan_event_begin(&w, &r, "error");
                hs_jw_str(&w, "path", q->paths[i]);
                hs_jw_str(&w, "message", hs_status_str(st));
                hs_jw_int(&w, "code", -(int)st);
                hs_jw_obj_end(&w);
                send_jw(&w, 0);
            }
        }
    }
    if (cache) hs_cache_save(cache);
    send_done(&r, status, message);
}

static void scan_thread(void *arg) {
    (void)arg;
    job *j;
    while ((j = queue_pop(&g.scans)) != NULL) {
        run_scan(&j->req);
        job_free(j);
    }
}

/* ------------------------------------------------------------ ops -------- */

static void apply_layers_locked(void) {
    if (g.state.yara_set && hs_yara_available()) {
        uint32_t rules = 0, bad = 0;
        char err[256] = "";
        hs_status st = hs_engine_set_yara_rules(g.engine, (const char **)g.state.yara_dirs, g.state.nyara, &rules,
                                                &bad, err, sizeof err);
        log_msg("yara: %s, %u rules, %u bad file(s)%s%s", hs_status_str(st), rules, bad, *err ? ": " : "", err);
    }
    if (g.state.hashes_set) {
        uint64_t count = 0;
        hs_status st = hs_engine_set_hash_lists(g.engine, (const char **)g.state.hash_files, g.state.nhashes, &count);
        log_msg("hash lists: %s, %llu hashes", hs_status_str(st), (unsigned long long)count);
    }
}

static void op_init(int64_t id) {
    hs_mutex_lock(&g.lock);
    if (g.engine_state == ENGINE_READY) {
        hs_mutex_unlock(&g.lock);
        reply_info(id);
        return;
    }
    g.engine_state = ENGINE_LOADING;
    hs_mutex_unlock(&g.lock);
    send_state_event();

    uint64_t t0 = hs_plat_now_ms();
    hs_engine *e = NULL;
    hs_status st = hs_engine_create(g.db_dir, &e);
    log_msg("engine: %s (%llu ms)", hs_status_str(st), (unsigned long long)(hs_plat_now_ms() - t0));

    hs_mutex_lock(&g.lock);
    if (st == HS_OK) {
        hs_mutex_lock(&g.elock);
        g.engine = e;
        hs_mutex_unlock(&g.elock);
        apply_layers_locked();
        if (g.state.watching) start_watcher_locked();
        g.engine_state = ENGINE_READY;
    } else {
        g.engine_state = ENGINE_FAILED;
        g.engine_error = st;
    }
    hs_mutex_unlock(&g.lock);
    send_state_event();
    if (st == HS_OK) {
        reply_info(id);
    } else {
        reply_err(id, st, g.db_dir);
    }
}

static hs_engine *ready_engine_locked(int64_t id) {
    if (g.engine_state != ENGINE_READY) {
        reply_err(id, HS_ERR_INIT, "signatures are not loaded");
        return NULL;
    }
    return g.engine;
}

static void run_op(hs_agent_req *q) {
    hs_jw w;
    switch (q->cmd) {
    case HS_REQ_INIT:
        op_init(q->id);
        return;

    case HS_REQ_RELOAD: {
        hs_mutex_lock(&g.lock);
        hs_engine *e = ready_engine_locked(q->id);
        hs_mutex_unlock(&g.lock);
        if (!e) return;
        /* Reload without g.lock: it takes seconds and the core is thread-safe. */
        hs_status st = hs_engine_reload(e);
        log_msg("reload: %s", hs_status_str(st));
        if (st != HS_OK) {
            reply_err(q->id, st, NULL);
            return;
        }
        reply_info(q->id);
        return;
    }

    case HS_REQ_WATCH_START: {
        hs_mutex_lock(&g.lock);
        if (!ready_engine_locked(q->id)) {
            hs_mutex_unlock(&g.lock);
            return;
        }
        int rc = hs_agent_strv_set(&g.state.folders, &g.state.nfolders, q->paths, q->npaths) |
                 hs_agent_strv_set(&g.state.exclusions, &g.state.nexclusions, q->exclusions, q->nexclusions);
        g.state.watching = q->npaths > 0;
        g.state.max_file_size = q->max_file_size;
        g.state.settle_ms = q->settle_ms;
        g.state.auto_quarantine = q->auto_quarantine;
        g.state.behavior = q->behavior;
        hs_status st = rc ? HS_ERR_NOMEM : start_watcher_locked();
        if (st != HS_OK) g.state.watching = 0;
        save_state_locked();
        hs_mutex_unlock(&g.lock);
        if (st != HS_OK) reply_err(q->id, st, NULL);
        else reply_ok(q->id);
        return;
    }

    case HS_REQ_WATCH_STOP:
        hs_mutex_lock(&g.lock);
        if (g.watcher) {
            hs_watch_stop(g.watcher);
            g.watcher = NULL;
            log_msg("watcher stopped");
        }
        g.state.watching = 0;
        save_state_locked();
        hs_mutex_unlock(&g.lock);
        reply_ok(q->id);
        return;

    case HS_REQ_SET_YARA: {
        hs_mutex_lock(&g.lock);
        hs_engine *e = ready_engine_locked(q->id);
        if (!e) {
            hs_mutex_unlock(&g.lock);
            return;
        }
        uint32_t rules = 0, bad = 0;
        char err[512] = "";
        hs_status st = hs_engine_set_yara_rules(e, q->paths, q->npaths, &rules, &bad, err, sizeof err);
        if (st == HS_OK) {
            g.state.yara_set = 1;
            hs_agent_strv_set(&g.state.yara_dirs, &g.state.nyara, q->paths, q->npaths);
            save_state_locked();
        }
        hs_mutex_unlock(&g.lock);
        if (st != HS_OK) {
            reply_err(q->id, st, *err ? err : NULL);
            return;
        }
        reply_begin(&w, q->id, 1);
        hs_jw_uint(&w, "rules", rules);
        hs_jw_uint(&w, "bad_files", bad);
        if (*err) hs_jw_str(&w, "first_error", err);
        hs_jw_obj_end(&w);
        send_jw(&w, 0);
        return;
    }

    case HS_REQ_SET_HASHES: {
        hs_mutex_lock(&g.lock);
        hs_engine *e = ready_engine_locked(q->id);
        if (!e) {
            hs_mutex_unlock(&g.lock);
            return;
        }
        uint64_t count = 0;
        hs_status st = hs_engine_set_hash_lists(e, q->paths, q->npaths, &count);
        if (st == HS_OK) {
            g.state.hashes_set = 1;
            hs_agent_strv_set(&g.state.hash_files, &g.state.nhashes, q->paths, q->npaths);
            save_state_locked();
        }
        hs_mutex_unlock(&g.lock);
        if (st != HS_OK) {
            reply_err(q->id, st, NULL);
            return;
        }
        reply_begin(&w, q->id, 1);
        hs_jw_uint(&w, "count", count);
        hs_jw_obj_end(&w);
        send_jw(&w, 0);
        return;
    }

    case HS_REQ_QUARANTINE: {
        char name[64], sha[65];
        hs_status st = hs_quarantine_ex(q->path, g.vault_dir, name, sha);
        log_msg("quarantine %s: %s", q->path, hs_status_str(st));
        if (st != HS_OK) {
            reply_err(q->id, st, NULL);
            return;
        }
        reply_begin(&w, q->id, 1);
        hs_jw_str(&w, "name", name);
        hs_jw_str(&w, "sha256", sha);
        hs_jw_obj_end(&w);
        send_jw(&w, 0);
        return;
    }

    case HS_REQ_RESTORE: {
        hs_status st = hs_restore(g.vault_dir, q->name, q->path);
        log_msg("restore %s to %s: %s", q->name, q->path, hs_status_str(st));
        if (st != HS_OK) reply_err(q->id, st, NULL);
        else reply_ok(q->id);
        return;
    }

    case HS_REQ_VAULT_DELETE: {
        hs_status st = hs_vault_delete(g.vault_dir, q->name);
        log_msg("vault delete %s: %s", q->name, hs_status_str(st));
        if (st != HS_OK) reply_err(q->id, st, NULL);
        else reply_ok(q->id);
        return;
    }

    case HS_REQ_SHA256: {
        char hex[65];
        hs_status st = hs_sha256_file(q->path, hex);
        if (st != HS_OK) {
            reply_err(q->id, st, NULL);
            return;
        }
        reply_begin(&w, q->id, 1);
        hs_jw_str(&w, "sha256", hex);
        hs_jw_obj_end(&w);
        send_jw(&w, 0);
        return;
    }

    case HS_REQ_CACHE_CLEAR:
        hs_mutex_lock(&g.lock);
        if (g.cache) {
            hs_cache_clear(g.cache);
            hs_cache_save(g.cache);
        }
        hs_mutex_unlock(&g.lock);
        reply_ok(q->id);
        return;

    default:
        reply_err(q->id, HS_ERR_ARGS, "unexpected command");
        return;
    }
}

static void ops_thread(void *arg) {
    (void)arg;
    job *j;
    while ((j = queue_pop(&g.ops)) != NULL) {
        run_op(&j->req);
        job_free(j);
    }
}

/* ------------------------------------------------------------ dispatch --- */

static void handle_request(const char *line, size_t n) {
    job *j = (job *)calloc(1, sizeof *j);
    if (!j) return;
    const char *err = NULL;
    if (hs_agent_parse_request(line, n, &j->req, &err) != 0) {
        reply_err(j->req.id, HS_ERR_ARGS, err);
        free(j);
        return;
    }
    hs_agent_req *q = &j->req;
    switch (q->cmd) {
    case HS_REQ_HELLO:
    case HS_REQ_INFO:
        reply_info(q->id);
        break;
    case HS_REQ_PING:
        reply_ok(q->id);
        break;
    case HS_REQ_SCAN:
        if (q->id > g.last_scan_id) g.last_scan_id = q->id;
        reply_ok(q->id);
        queue_push(&g.scans, j);
        return;
    case HS_REQ_CANCEL:
        hs_atomic_store(&g.cancel_upto, (int)g.last_scan_id);
        hs_mutex_lock(&g.elock);
        if (g.engine) hs_scan_cancel(g.engine);
        hs_mutex_unlock(&g.elock);
        reply_ok(q->id);
        break;
    case HS_REQ_PAUSE:
        hs_atomic_store(&g.paused, q->paused ? 1 : 0);
        hs_mutex_lock(&g.elock);
        if (g.engine) hs_scan_pause(g.engine, q->paused);
        hs_mutex_unlock(&g.elock);
        reply_ok(q->id);
        break;
    case HS_REQ_SHUTDOWN:
        log_msg("shutdown requested");
        reply_ok(q->id);
        hs_atomic_store(&g.stopping, 1);
        break;
    default:
        queue_push(&g.ops, j);
        return;
    }
    job_free(j);
}

/* Hands over watcher events that arrived while nobody was connected. */
static void replay_pending(void) {
    hs_mutex_lock(&g.wlock);
    size_t n = 0;
    char *text = read_all(g.pending_path, PENDING_MAX_BYTES, &n);
    if (text) {
        if (g.client != BAD_SOCK && send_all(g.client, text, n) == 0) {
            hs_plat_unlink(g.pending_path);
            log_msg("replayed %zu bytes of pending events", n);
        }
        free(text);
    }
    hs_mutex_unlock(&g.wlock);
}

/* ------------------------------------------------------------ sockets ---- */

static int conn_read(conn *c) {
    if (!c->buf) {
        c->buf = (char *)malloc(HS_AGENT_MAX_LINE + 1);
        if (!c->buf) return -1;
        c->len = 0;
    }
    if (c->len >= HS_AGENT_MAX_LINE) return -1; /* a line that never ends */
#ifdef _WIN32
    int r = recv(c->s, c->buf + c->len, (int)(HS_AGENT_MAX_LINE - c->len), 0);
#else
    ssize_t r = recv(c->s, c->buf + c->len, HS_AGENT_MAX_LINE - c->len, 0);
    if (r < 0 && errno == EINTR) return 0;
#endif
    if (r <= 0) return -1;
    c->len += (size_t)r;
    return 0;
}

/* Returns the next complete line (without '\n') or NULL. *n gets its length;
 * call conn_consume(c, n + 1) after handling it. */
static char *conn_line(conn *c, size_t *n) {
    char *nl = c->buf ? (char *)memchr(c->buf, '\n', c->len) : NULL;
    if (!nl) return NULL;
    *n = (size_t)(nl - c->buf);
    *nl = '\0';
    return c->buf;
}

static void conn_consume(conn *c, size_t n) {
    memmove(c->buf, c->buf + n, c->len - n);
    c->len -= n;
}

static void conn_close(conn *c) {
    if (c->s != BAD_SOCK) close_sock(c->s);
    c->s = BAD_SOCK;
    free(c->buf);
    c->buf = NULL;
    c->len = 0;
}

static void set_send_timeout(sock_t s, int ms) {
#ifdef _WIN32
    DWORD t = (DWORD)ms;
    setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, (const char *)&t, sizeof t);
#else
    struct timeval tv = { ms / 1000, (ms % 1000) * 1000 };
    setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof tv);
#  ifdef SO_NOSIGPIPE
    int one = 1;
    setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof one);
#  endif
#endif
    int nodelay = 1;
    setsockopt(s, IPPROTO_TCP, TCP_NODELAY, (const char *)&nodelay, sizeof nodelay);
}

static sock_t listen_loopback(int port, int *out_port) {
    sock_t s = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if (s == BAD_SOCK) return BAD_SOCK;
#ifdef _WIN32
    BOOL excl = TRUE;
    setsockopt(s, SOL_SOCKET, SO_EXCLUSIVEADDRUSE, (const char *)&excl, sizeof excl);
#endif
    struct sockaddr_in a;
    memset(&a, 0, sizeof a);
    a.sin_family = AF_INET;
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    a.sin_port = htons((unsigned short)port);
    if (bind(s, (struct sockaddr *)&a, sizeof a) != 0 || listen(s, 4) != 0) {
        close_sock(s);
        return BAD_SOCK;
    }
    socklen_t len = sizeof a;
    if (getsockname(s, (struct sockaddr *)&a, &len) != 0) {
        close_sock(s);
        return BAD_SOCK;
    }
    *out_port = ntohs(a.sin_port);
    return s;
}

static void install_client(conn *c, conn *client) {
    /* A newer client replaces the old one (the UI restarted). */
    hs_mutex_lock(&g.wlock);
    if (client->s != BAD_SOCK) {
        log_msg("client replaced");
        conn_close(client);
    }
    *client = *c;
    c->s = BAD_SOCK;
    c->buf = NULL;
    c->len = 0;
    g.client = client->s;
    g.client_broken = 0;
    hs_mutex_unlock(&g.wlock);
}

static void drop_client(conn *client) {
    hs_mutex_lock(&g.wlock);
    g.client = BAD_SOCK;
    g.client_broken = 0;
    conn_close(client);
    hs_mutex_unlock(&g.wlock);
    /* Nobody is listening for scan results any more. */
    hs_atomic_store(&g.cancel_upto, (int)g.last_scan_id);
    hs_mutex_lock(&g.elock);
    if (g.engine) hs_scan_cancel(g.engine);
    hs_mutex_unlock(&g.elock);
    log_msg("client disconnected");
}

/* Handles a pending connection's first line. 1 = authenticated, 0 = wait, -1 = reject. */
static int handshake(conn *c) {
    size_t n;
    char *line = conn_line(c, &n);
    if (!line) return 0;
    hs_agent_req q;
    const char *err = NULL;
    int ok = hs_agent_parse_request(line, n, &q, &err) == 0 && q.cmd == HS_REQ_HELLO &&
             hs_agent_token_equal(q.token, g.token);
    int64_t id = q.id;
    if (ok) hs_agent_req_free(&q);
    conn_consume(c, n + 1);
    if (!ok) {
        log_msg("rejected a connection (%s)", err ? err : "bad hello");
        return -1;
    }
    /* Reply on this socket before it becomes the client. */
    hs_jw w;
    reply_begin(&w, id, 1);
    hs_mutex_lock(&g.lock);
    put_info_locked(&w);
    hs_mutex_unlock(&g.lock);
    hs_jw_obj_end(&w);
    size_t len;
    const char *text = hs_jw_line(&w, &len);
    int sent = text && send_all(c->s, text, len) == 0;
    hs_jw_free(&w);
    return sent ? 1 : -1;
}

static void serve(void) {
    conn pending = { BAD_SOCK, NULL, 0, 0 };
    conn client = { BAD_SOCK, NULL, 0, 0 };
    while (!hs_atomic_load(&g.stopping)) {
        fd_set rd;
        FD_ZERO(&rd);
        FD_SET(g.listener, &rd);
        sock_t maxfd = g.listener;
        /* Remember what was polled: a socket accepted or installed later in
         * this iteration must not be read on a stale readiness bit (the
         * sockets block, so that read would stall the whole loop). */
        sock_t polled_pending = pending.s, polled_client = client.s;
        if (pending.s != BAD_SOCK) {
            FD_SET(pending.s, &rd);
            if (pending.s > maxfd) maxfd = pending.s;
        }
        if (client.s != BAD_SOCK) {
            FD_SET(client.s, &rd);
            if (client.s > maxfd) maxfd = client.s;
        }
        struct timeval tv = { 0, 250 * 1000 };
        int n = select((int)maxfd + 1, &rd, NULL, NULL, &tv);
        if (n < 0) {
#ifndef _WIN32
            if (errno == EINTR) continue;
#endif
            log_msg("select failed");
            break;
        }

        if (n > 0 && FD_ISSET(g.listener, &rd)) {
            sock_t s = accept(g.listener, NULL, NULL);
            if (s != BAD_SOCK) {
                if (pending.s != BAD_SOCK) conn_close(&pending);
                pending.s = s;
                pending.deadline = hs_plat_now_ms() + HELLO_TIMEOUT_MS;
                set_send_timeout(s, 10000);
            }
        }

        if (pending.s != BAD_SOCK) {
            int r = 0;
            if (n > 0 && pending.s == polled_pending && FD_ISSET(pending.s, &rd))
                r = conn_read(&pending) == 0 ? handshake(&pending) : -1;
            if (r == 0 && hs_plat_now_ms() > pending.deadline) r = -1;
            if (r < 0) conn_close(&pending);
            if (r > 0) {
                size_t leftover = pending.len;
                install_client(&pending, &client);
                log_msg("client connected%s", leftover ? " (with queued requests)" : "");
                replay_pending();
            }
        }

        if (client.s != BAD_SOCK) {
            int broken;
            hs_mutex_lock(&g.wlock);
            broken = g.client_broken;
            hs_mutex_unlock(&g.wlock);
            if (!broken && n > 0 && client.s == polled_client && FD_ISSET(client.s, &rd) && conn_read(&client) != 0)
                broken = 1;
            size_t len;
            char *line;
            while (!broken && (line = conn_line(&client, &len)) != NULL) {
                size_t used = len + 1;
                if (len > 0 && line[len - 1] == '\r') line[--len] = '\0';
                if (len > 0) handle_request(line, len);
                conn_consume(&client, used);
            }
            if (broken) drop_client(&client);
        }
    }
    conn_close(&pending);
    if (client.s != BAD_SOCK) drop_client(&client);
}

/* ------------------------------------------------------------ startup ---- */

#ifdef _WIN32
static HANDLE g_lock_handle = INVALID_HANDLE_VALUE;
#else
static int g_lock_fd = -1;
#endif

/* 0 = got it, 1 = another agent holds it, -1 = error. */
static int take_instance_lock(void) {
    char *path = join2(g.data_dir, "agent.lock");
    if (!path) return -1;
    int rc;
#ifdef _WIN32
    wchar_t *w = NULL;
    int n = MultiByteToWideChar(CP_UTF8, 0, path, -1, NULL, 0);
    if (n > 0 && (w = (wchar_t *)malloc((size_t)n * sizeof *w)) != NULL) {
        MultiByteToWideChar(CP_UTF8, 0, path, -1, w, n);
        g_lock_handle = CreateFileW(w, GENERIC_READ | GENERIC_WRITE, 0, NULL, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
        free(w);
    }
    rc = g_lock_handle != INVALID_HANDLE_VALUE ? 0 : (GetLastError() == ERROR_SHARING_VIOLATION ? 1 : -1);
#else
    g_lock_fd = open(path, O_RDWR | O_CREAT | O_CLOEXEC, 0600);
    if (g_lock_fd < 0) {
        rc = -1;
    } else if (flock(g_lock_fd, LOCK_EX | LOCK_NB) != 0) {
        rc = errno == EWOULDBLOCK ? 1 : -1;
    } else {
        rc = 0;
    }
#endif
    free(path);
    return rc;
}

static int running_privileged(void) {
#ifdef _WIN32
    HANDLE tok;
    TOKEN_ELEVATION el;
    DWORD len;
    int elevated = 0;
    if (OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &tok)) {
        if (GetTokenInformation(tok, TokenElevation, &el, sizeof el, &len)) elevated = el.TokenIsElevated != 0;
        CloseHandle(tok);
    }
    return elevated;
#else
    return geteuid() == 0;
#endif
}

static void on_stop_signal(int sig) {
    (void)sig;
    hs_atomic_store(&g.stopping, 1);
}

static void usage(void) {
    fprintf(stderr, "usage: hs-agent [--data DIR] [--db DIR] [--port N]\n");
}

/* The app's data folder (AppPaths in the Flutter app). malloc'd. */
static char *default_data_dir(void) {
#ifdef _WIN32
    const char *base = getenv("LOCALAPPDATA");
    if (!base || !*base) return NULL;
    return join2(base, "KillingTheRats");
#else
    const char *home = getenv("HOME");
    if (!home || !*home) return NULL;
#  if defined(__APPLE__)
    char *support = join2(home, "Library/Application Support");
#  else
    const char *xdg = getenv("XDG_DATA_HOME");
    if (xdg && *xdg) return join2(xdg, "KillingTheRats");
    char *support = join2(home, ".local/share");
#  endif
    if (!support) return NULL;
    char *dir = join2(support, "KillingTheRats");
    free(support);
    return dir;
#endif
}

static int write_info_file(void) {
    hs_jw w;
    hs_jw_init(&w);
    hs_jw_obj_begin(&w);
    hs_jw_int(&w, "protocol", HS_AGENT_PROTOCOL);
    hs_jw_int(&w, "port", g.port);
    hs_jw_str(&w, "token", g.token);
    hs_jw_int(&w, "pid", (int64_t)getpid_());
    hs_jw_str(&w, "version", hs_version());
    hs_jw_obj_end(&w);
    const char *text = hs_jw_line(&w, NULL);
    int rc = text ? write_private(g.info_path, text) : ENOMEM;
    hs_jw_free(&w);
    return rc;
}

static void load_state(void) {
    size_t n = 0;
    char *text = read_all(g.state_path, 1u << 20, &n);
    if (!text) return;
    if (hs_agent_state_parse(text, n, &g.state) != 0) {
        log_msg("ignoring unreadable %s", g.state_path);
        hs_agent_state_init(&g.state);
    }
    free(text);
}

int main(int argc, char **argv) {
    const char *data = NULL, *db = NULL;
    int port = 0;
    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--data") == 0 && i + 1 < argc) {
            data = argv[++i];
        } else if (strcmp(argv[i], "--db") == 0 && i + 1 < argc) {
            db = argv[++i];
        } else if (strcmp(argv[i], "--port") == 0 && i + 1 < argc) {
            port = atoi(argv[++i]);
        } else if (strcmp(argv[i], "--version") == 0) {
            printf("hs-agent %s (protocol %d)\n", hs_version(), HS_AGENT_PROTOCOL);
            return 0;
        } else {
            usage();
            return 2;
        }
    }
    char *default_dir = NULL;
    if (!data) data = default_dir = default_data_dir();
    if (!data || port < 0 || port > 65535) {
        usage();
        return 2;
    }
    if (running_privileged()) {
        fprintf(stderr, "hs-agent: refusing to run as root/administrator\n");
        return 4;
    }
#ifndef _WIN32
    umask(077);
    signal(SIGPIPE, SIG_IGN);
#endif

    memset(&g, 0, sizeof g);
    g.client = BAD_SOCK;
    g.listener = BAD_SOCK;
    hs_mutex_init(&g.lock);
    hs_mutex_init(&g.elock);
    hs_mutex_init(&g.wlock);
    hs_mutex_init(&g.log_lock);
    hs_atomic_init(&g.cancel_upto, 0);
    hs_atomic_init(&g.paused, 0);
    hs_atomic_init(&g.stopping, 0);
    queue_init(&g.scans);
    queue_init(&g.ops);
    hs_agent_state_init(&g.state);

    g.data_dir = (char *)data;
    g.db_dir = db ? (char *)db : join2(data, "db");
    g.vault_dir = join2(data, "quarantine");
    g.logs_dir = join2(data, "logs");
    g.info_path = join2(data, "agent.json");
    g.state_path = join2(data, "agent-state.json");
    g.pending_path = join2(data, "agent-pending.jsonl");
    g.cache_path = join2(data, "scan-cache.bin");
    if (!g.db_dir || !g.vault_dir || !g.logs_dir || !g.info_path || !g.state_path || !g.pending_path ||
        !g.cache_path)
        return 2;
    if (hs_plat_mkdir_private(data) != 0) {
        fprintf(stderr, "hs-agent: cannot create %s\n", data);
        return 2;
    }
    hs_plat_mkdir_private(g.vault_dir);
    hs_plat_mkdir_private(g.logs_dir);
    g.log_path = join2(g.logs_dir, "agent.log");
    g.crash_path = join2(g.logs_dir, "agent-crash.log");
    if (!g.log_path || !g.crash_path) return 2;

    int lock = take_instance_lock();
    if (lock != 0) {
        fprintf(stderr, "hs-agent: %s\n", lock > 0 ? "already running" : "cannot create the lock file");
        return lock > 0 ? 0 : 2;
    }
    open_log();
    install_crash_handler();
    log_msg("hs-agent %s starting (data %s)", hs_version(), data);

#ifdef _WIN32
    WSADATA wsa;
    if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) return 2;
#endif

    unsigned char rnd[HS_AGENT_TOKEN_HEX / 2];
    if (hs_plat_random(rnd, sizeof rnd) != 0) return 2;
    for (size_t i = 0; i < sizeof rnd; i++) snprintf(g.token + 2 * i, 3, "%02x", rnd[i]);

    g.listener = listen_loopback(port, &g.port);
    if (g.listener == BAD_SOCK) {
        log_msg("cannot listen on 127.0.0.1:%d", port);
        fprintf(stderr, "hs-agent: cannot listen on 127.0.0.1:%d\n", port);
        return 2;
    }
    if (write_info_file() != 0) {
        log_msg("cannot write %s", g.info_path);
        return 2;
    }
    log_msg("listening on 127.0.0.1:%d", g.port);

    signal(SIGINT, on_stop_signal);
    signal(SIGTERM, on_stop_signal);

    load_state();
    if (hs_cache_open(g.cache_path, &g.cache) != HS_OK) g.cache = NULL;

    hs_thread scan_t, ops_t;
    if (hs_thread_start(&scan_t, scan_thread, NULL) != 0 || hs_thread_start(&ops_t, ops_thread, NULL) != 0) return 2;

    /* Load signatures right away so protection resumes without a UI. */
    job *boot = (job *)calloc(1, sizeof *boot);
    if (boot) {
        boot->req.cmd = HS_REQ_INIT;
        boot->req.id = -1;
        queue_push(&g.ops, boot);
    }

    serve();

    log_msg("stopping");
    hs_atomic_store(&g.stopping, 1);
    hs_atomic_store(&g.cancel_upto, 0x7fffffff);
    hs_mutex_lock(&g.elock);
    if (g.engine) hs_scan_cancel(g.engine);
    hs_mutex_unlock(&g.elock);
    queue_wake(&g.scans);
    queue_wake(&g.ops);
    hs_thread_join(&scan_t);
    hs_thread_join(&ops_t);
    /* Drop jobs nobody will run. */
    job *j;
    while ((j = g.scans.head) != NULL) {
        g.scans.head = j->next;
        job_free(j);
    }
    while ((j = g.ops.head) != NULL) {
        g.ops.head = j->next;
        job_free(j);
    }

    hs_mutex_lock(&g.lock);
    if (g.watcher) hs_watch_stop(g.watcher);
    g.watcher = NULL;
    if (g.cache) {
        hs_cache_save(g.cache);
        hs_cache_close(g.cache);
        g.cache = NULL;
    }
    hs_mutex_lock(&g.elock);
    if (g.engine) hs_engine_destroy(g.engine);
    g.engine = NULL;
    hs_mutex_unlock(&g.elock);
    hs_mutex_unlock(&g.lock);

    close_sock(g.listener);
    hs_plat_unlink(g.info_path);
    hs_agent_state_free(&g.state);
    log_msg("stopped");
    if (g.log) fclose(g.log);
    free(default_dir);
#ifdef _WIN32
    WSACleanup();
#endif
    return 0;
}
