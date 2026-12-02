/* sys_win.c — Windows implementation of platform.h (files, time, random).
 * All paths cross the API boundary as UTF-8 and are converted to UTF-16 here. */
#if defined(_WIN32)

#ifndef WIN32_LEAN_AND_MEAN
#  define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <bcrypt.h>
#include <process.h>
#include <errno.h>
#include <fcntl.h>
#include <io.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

#include "platform.h"
#include "win_util.h"

#pragma comment(lib, "bcrypt.lib")

/* --- UTF-8 <-> UTF-16 ---------------------------------------------------- */

wchar_t *hs_win_widen(const char *utf8) {
    if (!utf8) return NULL;
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8, -1, NULL, 0);
    if (n <= 0) return NULL;
    wchar_t *w = (wchar_t *)malloc((size_t)n * sizeof(wchar_t));
    if (!w) return NULL;
    if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8, -1, w, n) <= 0) {
        free(w);
        return NULL;
    }
    return w;
}

char *hs_win_narrow(const wchar_t *wide) {
    if (!wide) return NULL;
    int n = WideCharToMultiByte(CP_UTF8, 0, wide, -1, NULL, 0, NULL, NULL);
    if (n <= 0) return NULL;
    char *s = (char *)malloc((size_t)n);
    if (!s) return NULL;
    if (WideCharToMultiByte(CP_UTF8, 0, wide, -1, s, n, NULL, NULL) <= 0) {
        free(s);
        return NULL;
    }
    return s;
}

int hs_win_errno_from(DWORD err) {
    switch (err) {
    case ERROR_SUCCESS: return 0;
    case ERROR_FILE_NOT_FOUND:
    case ERROR_PATH_NOT_FOUND:
    case ERROR_INVALID_NAME:
    case ERROR_BAD_NETPATH: return ENOENT;
    case ERROR_ACCESS_DENIED:
    case ERROR_SHARING_VIOLATION:
    case ERROR_LOCK_VIOLATION: return EACCES;
    case ERROR_FILE_EXISTS:
    case ERROR_ALREADY_EXISTS: return EEXIST;
    case ERROR_NOT_SAME_DEVICE: return EXDEV;
    case ERROR_NOT_ENOUGH_MEMORY:
    case ERROR_OUTOFMEMORY: return ENOMEM;
    case ERROR_DIRECTORY: return ENOTDIR;
    case ERROR_DISK_FULL:
    case ERROR_HANDLE_DISK_FULL: return ENOSPC;
    default: return EIO;
    }
}

int hs_win_is_link(const wchar_t *w) {
    WIN32_FIND_DATAW fd;
    HANDLE h = FindFirstFileExW(w, FindExInfoBasic, &fd, FindExSearchNameMatch, NULL, 0);
    if (h == INVALID_HANDLE_VALUE) return 0;
    FindClose(h);
    return (fd.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) &&
           (fd.dwReserved0 == IO_REPARSE_TAG_SYMLINK || fd.dwReserved0 == IO_REPARSE_TAG_MOUNT_POINT);
}

/* --- process ------------------------------------------------------------- */

static INIT_ONCE g_once = INIT_ONCE_STATIC_INIT;

static BOOL CALLBACK once_trampoline(PINIT_ONCE once, PVOID param, PVOID *ctx) {
    (void)once;
    (void)ctx;
    ((void (*)(void))param)();
    return TRUE;
}

void hs_plat_once(void (*fn)(void)) {
    InitOnceExecuteOnce(&g_once, once_trampoline, (PVOID)fn, NULL);
}

uint64_t hs_plat_now_ms(void) { return (uint64_t)GetTickCount64(); }

int hs_plat_random(void *buf, size_t n) {
    NTSTATUS st = BCryptGenRandom(NULL, (PUCHAR)buf, (ULONG)n, BCRYPT_USE_SYSTEM_PREFERRED_RNG);
    return st == 0 ? 0 : EIO;
}

int hs_plat_last_error(void) { return errno; }

void hs_plat_sleep_ms(uint32_t ms) { Sleep(ms); }

int hs_plat_cpu_count(void) {
    DWORD n = GetActiveProcessorCount(ALL_PROCESSOR_GROUPS);
    return n > 0 ? (int)(n > 256 ? 256 : n) : 1;
}

char *hs_plat_exe_dir(void) {
    wchar_t buf[32768];
    DWORD n = GetModuleFileNameW(NULL, buf, (DWORD)(sizeof buf / sizeof buf[0]));
    if (n == 0 || n >= sizeof buf / sizeof buf[0]) return NULL;
    wchar_t *slash = wcsrchr(buf, L'\\');
    if (!slash) return NULL;
    *slash = L'\0';
    return hs_win_narrow(buf);
}

void hs_plat_thread_background(int on) {
    /* Background mode lowers CPU, I/O and memory priority of this thread. */
    SetThreadPriority(GetCurrentThread(), on ? THREAD_MODE_BACKGROUND_BEGIN : THREAD_MODE_BACKGROUND_END);
}

/* --- threads (SRW locks + condition variables) ---------------------------- */

void hs_mutex_init(hs_mutex *m) { InitializeSRWLock((PSRWLOCK)m); }
void hs_mutex_destroy(hs_mutex *m) { (void)m; }
void hs_mutex_lock(hs_mutex *m) { AcquireSRWLockExclusive((PSRWLOCK)m); }
void hs_mutex_unlock(hs_mutex *m) { ReleaseSRWLockExclusive((PSRWLOCK)m); }

void hs_cond_init(hs_cond *c) { InitializeConditionVariable((PCONDITION_VARIABLE)c); }
void hs_cond_destroy(hs_cond *c) { (void)c; }
void hs_cond_signal(hs_cond *c) { WakeConditionVariable((PCONDITION_VARIABLE)c); }
void hs_cond_broadcast(hs_cond *c) { WakeAllConditionVariable((PCONDITION_VARIABLE)c); }
void hs_cond_wait_ms(hs_cond *c, hs_mutex *m, uint32_t ms) {
    SleepConditionVariableSRW((PCONDITION_VARIABLE)c, (PSRWLOCK)m, ms, 0);
}

void hs_rwlock_init(hs_rwlock *l) { InitializeSRWLock((PSRWLOCK)l); }
void hs_rwlock_destroy(hs_rwlock *l) { (void)l; }
void hs_rwlock_rdlock(hs_rwlock *l) { AcquireSRWLockShared((PSRWLOCK)l); }
void hs_rwlock_rdunlock(hs_rwlock *l) { ReleaseSRWLockShared((PSRWLOCK)l); }
void hs_rwlock_wrlock(hs_rwlock *l) { AcquireSRWLockExclusive((PSRWLOCK)l); }
void hs_rwlock_wrunlock(hs_rwlock *l) { ReleaseSRWLockExclusive((PSRWLOCK)l); }

typedef struct {
    void (*fn)(void *);
    void *arg;
} thread_start;

static unsigned __stdcall thread_trampoline(void *p) {
    thread_start s = *(thread_start *)p;
    free(p);
    s.fn(s.arg);
    return 0;
}

int hs_thread_start(hs_thread *t, void (*fn)(void *arg), void *arg) {
    thread_start *s = (thread_start *)malloc(sizeof *s);
    if (!s) return ENOMEM;
    s->fn = fn;
    s->arg = arg;
    uintptr_t h = _beginthreadex(NULL, 0, thread_trampoline, s, 0, NULL);
    if (h == 0) {
        free(s);
        return EAGAIN;
    }
    t->handle = (void *)h;
    return 0;
}

void hs_thread_join(hs_thread *t) {
    if (!t->handle) return;
    WaitForSingleObject((HANDLE)t->handle, INFINITE);
    CloseHandle((HANDLE)t->handle);
    t->handle = NULL;
}

const char *hs_plat_strerror(int code) { return strerror(code); }

/* --- files --------------------------------------------------------------- */

#ifndef FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS
#  define FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS 0x00400000
#endif

static uint64_t filetime_ns(FILETIME ft) {
    uint64_t t = ((uint64_t)ft.dwHighDateTime << 32) | ft.dwLowDateTime;
    const uint64_t epoch = 116444736000000000ull; /* 1601 -> 1970 in 100 ns */
    return t > epoch ? (t - epoch) * 100u : 0;
}

static int stat_impl(const char *path, hs_plat_stat *st, int nofollow) {
    memset(st, 0, sizeof *st);
    wchar_t *w = hs_win_widen(path);
    if (!w) return EINVAL;
    WIN32_FILE_ATTRIBUTE_DATA fa;
    BOOL ok = GetFileAttributesExW(w, GetFileExInfoStandard, &fa);
    DWORD err = ok ? 0 : GetLastError();
    if (ok && !nofollow && (fa.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) && hs_win_is_link(w)) {
        /* Follow the link: query the target through a handle. */
        HANDLE h = CreateFileW(w, FILE_READ_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                               NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
        BY_HANDLE_FILE_INFORMATION info;
        if (h != INVALID_HANDLE_VALUE && GetFileInformationByHandle(h, &info)) {
            fa.dwFileAttributes = info.dwFileAttributes;
            fa.ftLastWriteTime = info.ftLastWriteTime;
            fa.nFileSizeHigh = info.nFileSizeHigh;
            fa.nFileSizeLow = info.nFileSizeLow;
        } else {
            ok = FALSE;
            err = GetLastError();
        }
        if (h != INVALID_HANDLE_VALUE) CloseHandle(h);
    }
    int link = ok && nofollow && (fa.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) && hs_win_is_link(w);
    free(w);
    if (!ok) {
        int e = hs_win_errno_from(err);
        return e == ENOENT ? 0 : e;
    }
    st->exists = 1;
    st->is_link = link;
    st->is_dir = (fa.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0;
    st->is_regular = !st->is_dir && !st->is_link && !(fa.dwFileAttributes & FILE_ATTRIBUTE_DEVICE);
    st->is_cloud = nofollow && (fa.dwFileAttributes & FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS) != 0;
    st->size = ((uint64_t)fa.nFileSizeHigh << 32) | fa.nFileSizeLow;
    st->mtime_ns = filetime_ns(fa.ftLastWriteTime);
    return 0;
}

int hs_plat_stat_path(const char *path, hs_plat_stat *st) { return stat_impl(path, st, 0); }

int hs_plat_lstat_path(const char *path, hs_plat_stat *st) { return stat_impl(path, st, 1); }

int hs_plat_chmod(const char *path, uint32_t mode) {
    (void)path;
    (void)mode;
    return 0;
}

int hs_plat_open_read(const char *path, int *out_fd) {
    wchar_t *w = hs_win_widen(path);
    if (!w) return EINVAL;
    /* Share flags so files open in other programs can still be scanned. */
    HANDLE h = CreateFileW(w, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                           NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL | FILE_FLAG_SEQUENTIAL_SCAN, NULL);
    DWORD err = h == INVALID_HANDLE_VALUE ? GetLastError() : 0;
    free(w);
    if (h == INVALID_HANDLE_VALUE) return hs_win_errno_from(err);
    int fd = _open_osfhandle((intptr_t)h, _O_RDONLY | _O_BINARY);
    if (fd < 0) {
        CloseHandle(h);
        return EMFILE;
    }
    *out_fd = fd;
    return 0;
}

void hs_plat_close(int fd) {
    if (fd >= 0) _close(fd);
}

/* libclamav.dll (the official build) links the release UCRT, ucrtbase.dll,
 * and calls _get_osfhandle/_fstat64 on the descriptors it is given, even on
 * a cl_fmap made from a handle. A descriptor from the debug CRT (Debug builds
 * of the core, the tests and the Flutter plugin) is invalid there and the
 * UCRT fails fast with 0xc0000409. So libclamav gets its own descriptor,
 * opened by ucrtbase.dll on a duplicate of the same OS handle. In Release
 * builds both tables are the same and this is merely a second descriptor. */
typedef int(__cdecl *hs_open_osfhandle_fn)(intptr_t, int);
typedef int(__cdecl *hs_close_fn)(int);
static hs_open_osfhandle_fn g_clam_open;
static hs_close_fn          g_clam_close;
static INIT_ONCE            g_clam_once = INIT_ONCE_STATIC_INIT;

static BOOL CALLBACK clam_crt_init(PINIT_ONCE once, PVOID param, PVOID *ctx) {
    (void)once;
    (void)param;
    (void)ctx;
    HMODULE m = GetModuleHandleW(L"ucrtbase.dll"); /* loaded by libclamav.dll */
    if (m) {
        g_clam_open = (hs_open_osfhandle_fn)(void (*)(void))GetProcAddress(m, "_open_osfhandle");
        g_clam_close = (hs_close_fn)(void (*)(void))GetProcAddress(m, "_close");
    }
    if (!g_clam_open || !g_clam_close) {
        g_clam_open = NULL;
        g_clam_close = NULL;
    }
    return TRUE;
}

int hs_plat_clam_fd(int fd) {
    InitOnceExecuteOnce(&g_clam_once, clam_crt_init, NULL, NULL);
    if (!g_clam_open) return fd; /* no release UCRT in the process: libclamav shares ours */
    HANDLE h = (HANDLE)_get_osfhandle(fd);
    if (h == INVALID_HANDLE_VALUE) return -1;
    HANDLE dup = NULL;
    if (!DuplicateHandle(GetCurrentProcess(), h, GetCurrentProcess(), &dup, 0, FALSE, DUPLICATE_SAME_ACCESS)) {
        return -1;
    }
    int cfd = g_clam_open((intptr_t)dup, _O_RDONLY | _O_BINARY);
    if (cfd < 0) CloseHandle(dup);
    return cfd;
}

void hs_plat_clam_fd_close(int clam_fd, int fd) {
    if (clam_fd >= 0 && clam_fd != fd && g_clam_close) g_clam_close(clam_fd);
}

long long hs_plat_pread(int fd, void *buf, size_t n, uint64_t offset) {
    HANDLE h = (HANDLE)_get_osfhandle(fd);
    if (h == INVALID_HANDLE_VALUE) return -1;
    OVERLAPPED ov;
    memset(&ov, 0, sizeof ov);
    ov.Offset = (DWORD)(offset & 0xffffffffu);
    ov.OffsetHigh = (DWORD)(offset >> 32);
    DWORD want = n > 0x40000000u ? 0x40000000u : (DWORD)n, got = 0;
    if (!ReadFile(h, buf, want, &got, &ov)) {
        return GetLastError() == ERROR_HANDLE_EOF ? 0 : -1;
    }
    return (long long)got;
}

FILE *hs_plat_fopen(const char *path, const char *mode) {
    wchar_t *w = hs_win_widen(path);
    wchar_t *wm = hs_win_widen(mode);
    FILE *f = NULL;
    if (w && wm) f = _wfopen(w, wm);
    free(w);
    free(wm);
    return f;
}

int hs_plat_rename_noreplace(const char *from, const char *to) {
    wchar_t *wf = hs_win_widen(from);
    wchar_t *wt = hs_win_widen(to);
    int rc = 0;
    if (!wf || !wt) {
        rc = EINVAL;
    } else if (!MoveFileExW(wf, wt, 0 /* no REPLACE_EXISTING, no COPY_ALLOWED */)) {
        rc = hs_win_errno_from(GetLastError());
    }
    free(wf);
    free(wt);
    return rc;
}

int hs_plat_unlink(const char *path) {
    wchar_t *w = hs_win_widen(path);
    if (!w) return EINVAL;
    /* Clear read-only so DeleteFile can succeed. */
    DWORD attrs = GetFileAttributesW(w);
    if (attrs != INVALID_FILE_ATTRIBUTES && (attrs & FILE_ATTRIBUTE_READONLY)) {
        SetFileAttributesW(w, attrs & ~FILE_ATTRIBUTE_READONLY);
    }
    int rc = DeleteFileW(w) ? 0 : hs_win_errno_from(GetLastError());
    free(w);
    return rc;
}

int hs_plat_mkdir_private(const char *path) {
    /* %LOCALAPPDATA% is already per-user; inherit its ACL. */
    wchar_t *w = hs_win_widen(path);
    if (!w) return EINVAL;
    int rc = 0;
    if (!CreateDirectoryW(w, NULL)) {
        DWORD err = GetLastError();
        if (err == ERROR_ALREADY_EXISTS) {
            DWORD a = GetFileAttributesW(w);
            rc = (a != INVALID_FILE_ATTRIBUTES && (a & FILE_ATTRIBUTE_DIRECTORY)) ? 0 : ENOTDIR;
        } else {
            rc = hs_win_errno_from(err);
        }
    }
    free(w);
    return rc;
}

int hs_plat_make_private_noexec(const char *path) {
    /* Windows decides executability by extension; vault names have none.
     * Mark the file not-content-indexed so Search doesn't open it. */
    wchar_t *w = hs_win_widen(path);
    if (!w) return EINVAL;
    DWORD a = GetFileAttributesW(w);
    int rc = 0;
    if (a == INVALID_FILE_ATTRIBUTES ||
        !SetFileAttributesW(w, (a & ~FILE_ATTRIBUTE_NORMAL) | FILE_ATTRIBUTE_NOT_CONTENT_INDEXED)) {
        rc = hs_win_errno_from(GetLastError());
    }
    free(w);
    return rc;
}

static int is_sep(char c) { return c == '\\' || c == '/'; }

static char fold(char c) {
    if (c >= 'A' && c <= 'Z') return (char)(c - 'A' + 'a');
    if (c == '/') return '\\';
    return c;
}

int hs_plat_path_has_prefix(const char *path, const char *prefix) {
    size_t n = strlen(prefix);
    while (n > 3 && is_sep(prefix[n - 1])) n--; /* keep "C:\" intact */
    if (n == 0) return 0;
    for (size_t i = 0; i < n; i++) {
        if (path[i] == '\0' || fold(path[i]) != fold(prefix[i])) return 0;
    }
    return path[n] == '\0' || is_sep(path[n]) || is_sep(prefix[n - 1]);
}

#endif /* _WIN32 */
