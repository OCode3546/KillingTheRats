/* sys_posix.c — macOS / Linux implementation of platform.h (files, time, random). */
#if !defined(_WIN32)

#if defined(__linux__) && !defined(_GNU_SOURCE)
#  define _GNU_SOURCE
#endif

#include "platform.h"

#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include <sys/resource.h>

#include <limits.h>

#if defined(__APPLE__)
#  include <mach-o/dyld.h> /* _NSGetExecutablePath */
#  include <stdio.h> /* renamex_np */
#  include <sys/sysctl.h>
#elif defined(__linux__)
#  include <sys/random.h>
#  include <sys/syscall.h>
#endif

static pthread_once_t g_once = PTHREAD_ONCE_INIT;
static void (*g_once_fn)(void);
static void once_trampoline(void) { g_once_fn(); }

void hs_plat_once(void (*fn)(void)) {
    g_once_fn = fn;
    pthread_once(&g_once, once_trampoline);
}

int hs_plat_cpu_count(void) {
    long n = sysconf(_SC_NPROCESSORS_ONLN);
    return n > 0 ? (int)(n > 256 ? 256 : n) : 1;
}

char *hs_plat_exe_dir(void) {
    char raw[PATH_MAX], real[PATH_MAX];
#if defined(__APPLE__)
    uint32_t n = sizeof raw;
    if (_NSGetExecutablePath(raw, &n) != 0) return NULL;
#elif defined(__linux__)
    ssize_t n = readlink("/proc/self/exe", raw, sizeof raw - 1);
    if (n <= 0) return NULL;
    raw[n] = '\0';
#else
    return NULL;
#endif
    if (!realpath(raw, real)) return NULL;
    char *slash = strrchr(real, '/');
    if (!slash) return NULL;
    *slash = '\0';
    return strdup(real[0] ? real : "/");
}

void hs_plat_thread_background(int on) {
#if defined(__APPLE__)
    /* Lowers CPU priority and throttles disk I/O for this thread only. */
    setpriority(PRIO_DARWIN_THREAD, 0, on ? PRIO_DARWIN_BG : 0);
#elif defined(__linux__)
    setpriority(PRIO_PROCESS, (id_t)syscall(SYS_gettid), on ? 10 : 0);
#else
    (void)on;
#endif
}

uint64_t hs_plat_now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000u + (uint64_t)ts.tv_nsec / 1000000u;
}

int hs_plat_random(void *buf, size_t n) {
#if defined(__APPLE__)
    arc4random_buf(buf, n);
    return 0;
#elif defined(__linux__)
    unsigned char *p = buf;
    while (n > 0) {
        ssize_t r = getrandom(p, n, 0);
        if (r < 0) {
            if (errno == EINTR) continue;
            return errno;
        }
        p += r;
        n -= (size_t)r;
    }
    return 0;
#else
#  error "no random source for this platform"
#endif
}

int hs_plat_last_error(void) { return errno; }

void hs_plat_sleep_ms(uint32_t ms) {
    struct timespec ts = { (time_t)(ms / 1000), (long)(ms % 1000) * 1000000L };
    while (nanosleep(&ts, &ts) != 0 && errno == EINTR) {
    }
}

/* --- threads ------------------------------------------------------------- */

void hs_mutex_init(hs_mutex *m) { pthread_mutex_init(&m->m, NULL); }
void hs_mutex_destroy(hs_mutex *m) { pthread_mutex_destroy(&m->m); }
void hs_mutex_lock(hs_mutex *m) { pthread_mutex_lock(&m->m); }
void hs_mutex_unlock(hs_mutex *m) { pthread_mutex_unlock(&m->m); }

void hs_cond_init(hs_cond *c) { pthread_cond_init(&c->c, NULL); }
void hs_cond_destroy(hs_cond *c) { pthread_cond_destroy(&c->c); }
void hs_cond_signal(hs_cond *c) { pthread_cond_signal(&c->c); }
void hs_cond_broadcast(hs_cond *c) { pthread_cond_broadcast(&c->c); }

void hs_cond_wait_ms(hs_cond *c, hs_mutex *m, uint32_t ms) {
#if defined(__APPLE__)
    struct timespec rel = { (time_t)(ms / 1000), (long)(ms % 1000) * 1000000L };
    pthread_cond_timedwait_relative_np(&c->c, &m->m, &rel);
#else
    struct timespec ts;
    clock_gettime(CLOCK_REALTIME, &ts);
    ts.tv_sec += (time_t)(ms / 1000);
    ts.tv_nsec += (long)(ms % 1000) * 1000000L;
    if (ts.tv_nsec >= 1000000000L) {
        ts.tv_sec++;
        ts.tv_nsec -= 1000000000L;
    }
    pthread_cond_timedwait(&c->c, &m->m, &ts);
#endif
}

void hs_rwlock_init(hs_rwlock *l) { pthread_rwlock_init(&l->l, NULL); }
void hs_rwlock_destroy(hs_rwlock *l) { pthread_rwlock_destroy(&l->l); }
void hs_rwlock_rdlock(hs_rwlock *l) { pthread_rwlock_rdlock(&l->l); }
void hs_rwlock_rdunlock(hs_rwlock *l) { pthread_rwlock_unlock(&l->l); }
void hs_rwlock_wrlock(hs_rwlock *l) { pthread_rwlock_wrlock(&l->l); }
void hs_rwlock_wrunlock(hs_rwlock *l) { pthread_rwlock_unlock(&l->l); }

typedef struct {
    void (*fn)(void *);
    void *arg;
} thread_start;

static void *thread_trampoline(void *p) {
    thread_start s = *(thread_start *)p;
    free(p);
    s.fn(s.arg);
    return NULL;
}

int hs_thread_start(hs_thread *t, void (*fn)(void *arg), void *arg) {
    thread_start *s = (thread_start *)malloc(sizeof *s);
    if (!s) return ENOMEM;
    s->fn = fn;
    s->arg = arg;
    int rc = pthread_create(&t->t, NULL, thread_trampoline, s);
    if (rc != 0) free(s);
    return rc;
}

void hs_thread_join(hs_thread *t) { pthread_join(t->t, NULL); }

const char *hs_plat_strerror(int code) { return strerror(code); }

#if defined(__APPLE__) && !defined(SF_DATALESS)
#  define SF_DATALESS 0x40000000 /* iCloud "dataless" placeholder */
#endif

static void fill_stat(const struct stat *sb, hs_plat_stat *st) {
    st->exists = 1;
    st->is_dir = S_ISDIR(sb->st_mode);
    st->is_regular = S_ISREG(sb->st_mode);
    st->is_link = S_ISLNK(sb->st_mode);
    st->mode = (uint32_t)(sb->st_mode & 07777);
    st->size = (uint64_t)sb->st_size;
#if defined(__APPLE__)
    st->mtime_ns = (uint64_t)sb->st_mtimespec.tv_sec * 1000000000ull + (uint64_t)sb->st_mtimespec.tv_nsec;
    st->is_cloud = (sb->st_flags & SF_DATALESS) != 0;
#else
    st->mtime_ns = (uint64_t)sb->st_mtim.tv_sec * 1000000000ull + (uint64_t)sb->st_mtim.tv_nsec;
#endif
}

int hs_plat_stat_path(const char *path, hs_plat_stat *st) {
    struct stat sb;
    memset(st, 0, sizeof *st);
    if (stat(path, &sb) != 0) {
        return errno == ENOENT || errno == ENOTDIR ? 0 : errno;
    }
    fill_stat(&sb, st);
    return 0;
}

int hs_plat_lstat_path(const char *path, hs_plat_stat *st) {
    struct stat sb;
    memset(st, 0, sizeof *st);
    if (lstat(path, &sb) != 0) {
        return errno == ENOENT || errno == ENOTDIR ? 0 : errno;
    }
    fill_stat(&sb, st);
    return 0;
}

int hs_plat_chmod(const char *path, uint32_t mode) {
    return chmod(path, (mode_t)(mode & 07777)) == 0 ? 0 : errno;
}

int hs_plat_open_read(const char *path, int *out_fd) {
    int fd;
    do {
        fd = open(path, O_RDONLY | O_CLOEXEC | O_NOCTTY | O_NONBLOCK);
    } while (fd < 0 && errno == EINTR);
    if (fd < 0) return errno;
    /* O_NONBLOCK only so that opening a FIFO that slipped through can't hang. */
    int flags = fcntl(fd, F_GETFL);
    if (flags >= 0) fcntl(fd, F_SETFL, flags & ~O_NONBLOCK);
    *out_fd = fd;
    return 0;
}

void hs_plat_close(int fd) {
    if (fd >= 0) close(fd);
}

/* One C runtime per process here: libclamav can use our descriptor. */
int hs_plat_clam_fd(int fd) { return fd; }

void hs_plat_clam_fd_close(int clam_fd, int fd) { (void)clam_fd; (void)fd; }

long long hs_plat_pread(int fd, void *buf, size_t n, uint64_t offset) {
    ssize_t r;
    do {
        r = pread(fd, buf, n, (off_t)offset);
    } while (r < 0 && errno == EINTR);
    return (long long)r;
}

FILE *hs_plat_fopen(const char *path, const char *mode) { return fopen(path, mode); }

int hs_plat_rename_noreplace(const char *from, const char *to) {
#if defined(__APPLE__)
    if (renamex_np(from, to, RENAME_EXCL) == 0) return 0;
    return errno;
#elif defined(__linux__) && defined(SYS_renameat2)
    if (syscall(SYS_renameat2, AT_FDCWD, from, AT_FDCWD, to, 1 /* RENAME_NOREPLACE */) == 0) return 0;
    if (errno != ENOSYS && errno != EINVAL) return errno;
    /* fall back: link + unlink is atomic w.r.t. existing targets */
    if (link(from, to) != 0) return errno;
    if (unlink(from) != 0) return errno;
    return 0;
#else
    if (link(from, to) != 0) return errno;
    if (unlink(from) != 0) return errno;
    return 0;
#endif
}

int hs_plat_unlink(const char *path) { return unlink(path) == 0 ? 0 : errno; }

int hs_plat_mkdir_private(const char *path) {
    if (mkdir(path, 0700) == 0) return 0;
    if (errno != EEXIST) return errno;
    struct stat sb;
    if (stat(path, &sb) != 0) return errno;
    if (!S_ISDIR(sb.st_mode)) return ENOTDIR;
    if ((sb.st_mode & 0777) != 0700 && chmod(path, 0700) != 0) return errno;
    return 0;
}

int hs_plat_make_private_noexec(const char *path) {
    return chmod(path, 0600) == 0 ? 0 : errno;
}

int hs_plat_path_has_prefix(const char *path, const char *prefix) {
    size_t n = strlen(prefix);
    while (n > 1 && prefix[n - 1] == '/') n--; /* "/a/b/" behaves like "/a/b" */
    if (n == 0) return 0;
    if (strncmp(path, prefix, n) != 0) return 0;
    return path[n] == '\0' || path[n] == '/' || (n == 1 && prefix[0] == '/');
}

#endif /* !_WIN32 */
