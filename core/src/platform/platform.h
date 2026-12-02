/*
 * platform.h — the only OS-specific surface of hs_core.
 * Implementations live in sys_posix.c / sys_win.c and walk_posix.c / walk_win.c.
 * Everything here takes UTF-8 paths. Functions returning int return 0 on
 * success or an errno-style code (EACCES, ENOENT, EEXIST, EXDEV, ...).
 */
#ifndef HS_PLATFORM_H
#define HS_PLATFORM_H

#include <stddef.h>
#include <stdint.h>
#include <stdio.h>

#ifdef _WIN32
#  define HS_PATH_SEP '\\'
#else
#  define HS_PATH_SEP '/'
#endif

/* --- process ----------------------------------------------------------- */
void     hs_plat_once(void (*fn)(void));       /* runs fn exactly once per process */
uint64_t hs_plat_now_ms(void);                 /* monotonic clock */
int      hs_plat_random(void *buf, size_t n);  /* cryptographic random bytes */
int      hs_plat_last_error(void);             /* errno-style code of the last failure */
const char *hs_plat_strerror(int code);        /* thread-unsafe text is fine for logs */

void     hs_plat_sleep_ms(uint32_t ms);
int      hs_plat_cpu_count(void);
/* Folder of the running executable (UTF-8, malloc'd), NULL if unknown. */
char    *hs_plat_exe_dir(void);
/* Background (low) CPU and I/O priority for the calling thread; 0 restores. */
void     hs_plat_thread_background(int on);
/* 1 full-screen app in front, 0 no, -1 unknown (display_*.c). */
int      hs_plat_fullscreen_active(void);

/* --- threads ----------------------------------------------------------- */
#ifdef _WIN32
/* Layout-compatible with SRWLOCK / CONDITION_VARIABLE / HANDLE, so this
 * header doesn't need <windows.h>. */
typedef struct { void *ptr; } hs_mutex;
typedef struct { void *ptr; } hs_cond;
typedef struct { void *ptr; } hs_rwlock;
typedef struct { void *handle; } hs_thread;
#else
#  include <pthread.h>
typedef struct { pthread_mutex_t m; } hs_mutex;
typedef struct { pthread_cond_t c; } hs_cond;
typedef struct { pthread_rwlock_t l; } hs_rwlock;
typedef struct { pthread_t t; } hs_thread;
#endif

void hs_mutex_init(hs_mutex *m);
void hs_mutex_destroy(hs_mutex *m);
void hs_mutex_lock(hs_mutex *m);
void hs_mutex_unlock(hs_mutex *m);

void hs_cond_init(hs_cond *c);
void hs_cond_destroy(hs_cond *c);
void hs_cond_signal(hs_cond *c);
void hs_cond_broadcast(hs_cond *c);
/* Waits up to `ms`; spurious wake-ups are possible, so re-check the condition. */
void hs_cond_wait_ms(hs_cond *c, hs_mutex *m, uint32_t ms);

void hs_rwlock_init(hs_rwlock *l);
void hs_rwlock_destroy(hs_rwlock *l);
void hs_rwlock_rdlock(hs_rwlock *l);
void hs_rwlock_rdunlock(hs_rwlock *l);
void hs_rwlock_wrlock(hs_rwlock *l);
void hs_rwlock_wrunlock(hs_rwlock *l);

int  hs_thread_start(hs_thread *t, void (*fn)(void *arg), void *arg); /* 0 or errno-style */
void hs_thread_join(hs_thread *t);

/* --- files ------------------------------------------------------------- */
typedef struct {
    int      exists;
    int      is_dir;
    int      is_regular;
    int      is_link;           /* only set by hs_plat_lstat_path */
    int      is_cloud;          /* cloud placeholder; only set by hs_plat_lstat_path */
    uint32_t mode;              /* POSIX permission bits (07777); 0 on Windows */
    uint64_t size;
    uint64_t mtime_ns;          /* modification time, nanoseconds since the epoch */
} hs_plat_stat;

int   hs_plat_stat_path(const char *path, hs_plat_stat *st);  /* follows symlinks */
int   hs_plat_lstat_path(const char *path, hs_plat_stat *st); /* does not follow symlinks */
int   hs_plat_chmod(const char *path, uint32_t mode);         /* no-op on Windows */
int   hs_plat_open_read(const char *path, int *out_fd);       /* CRT fd (ours) */
void  hs_plat_close(int fd);
/* A descriptor for `fd` that is valid inside libclamav's C runtime, or -1.
 * POSIX: `fd` itself. Windows: the official libclamav.dll uses the release
 * UCRT, while Debug builds of the core use the debug CRT, whose descriptor
 * table is separate (sys_win.c). Release it with hs_plat_clam_fd_close. */
int   hs_plat_clam_fd(int fd);
void  hs_plat_clam_fd_close(int clam_fd, int fd);
/* Reads up to n bytes at `offset` (ignores the file position). Returns the
 * byte count (0 at end of file) or -1. */
long long hs_plat_pread(int fd, void *buf, size_t n, uint64_t offset);
FILE *hs_plat_fopen(const char *path, const char *mode);
int   hs_plat_rename_noreplace(const char *from, const char *to); /* EEXIST if `to` exists, EXDEV across volumes */
int   hs_plat_unlink(const char *path);
int   hs_plat_mkdir_private(const char *path);                /* 0700; ok if it already exists */
int   hs_plat_make_private_noexec(const char *path);          /* 0600 / strip execute */
/* 1 if `path` equals `prefix` or lies inside it (case-insensitive and
 * separator-agnostic on Windows). */
int   hs_plat_path_has_prefix(const char *path, const char *prefix);

/* --- directory walk ---------------------------------------------------- */
typedef enum {
    HS_WALK_FILE,      /* regular file: path, size valid */
    HS_WALK_DIR,       /* directory before descending: return HS_WALK_SKIP to prune */
    HS_WALK_SKIPPED,   /* not scanned: reason in `code` (hs_skip_reason) */
    HS_WALK_ERROR      /* could not read: errno-style `code` */
} hs_walk_kind;

typedef enum {
    HS_WALK_CONTINUE = 0,
    HS_WALK_SKIP,      /* only meaningful for HS_WALK_DIR */
    HS_WALK_STOP
} hs_walk_action;

typedef struct {
    hs_walk_kind kind;
    const char  *path;   /* UTF-8, valid during the callback */
    uint64_t     size;
    int          code;
    int          depth;  /* 0 = the root itself */
} hs_walk_entry;

typedef struct {
    int recursive;
    int follow_symlinks;
    int skip_cloud_placeholders;
} hs_walk_opts;

typedef hs_walk_action (*hs_walk_cb)(const hs_walk_entry *entry, void *user);

/* Returns 0 when the walk finished or was stopped by the callback, or an
 * errno-style code if the root itself could not be opened. */
int hs_plat_walk(const char *root, const hs_walk_opts *opts, hs_walk_cb cb, void *user);

/* --- folder watching (watch_mac.c / watch_win.c / watch_none.c) -------- */
/* Called from a platform thread with the UTF-8 path of a file that may have
 * been created, modified or renamed into place. Can be called for
 * directories and deleted files too; the caller stats the path. */
typedef void (*hs_plat_watch_cb)(const char *path, void *user);
typedef struct hs_plat_watch hs_plat_watch;

/* Watches every path (recursively). Returns 0, ENOSYS if unsupported, or an
 * errno-style code. After hs_plat_watch_stop() returns, `cb` is not called again. */
int  hs_plat_watch_start(const char **paths, int npaths, hs_plat_watch_cb cb, void *user, hs_plat_watch **out);
void hs_plat_watch_stop(hs_plat_watch *w);

#endif /* HS_PLATFORM_H */
