/* watch_win.c — folder watching with ReadDirectoryChangesW: one overlapped
 * request per watched folder (recursive), all waited on by one thread. */
#if defined(_WIN32)

#ifndef WIN32_LEAN_AND_MEAN
#  define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <errno.h>
#include <process.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

#include "platform.h"
#include "win_util.h"

#define WATCH_BUF_BYTES (64 * 1024) /* network shares cap a request at 64 KB */
#define WATCH_FILTER                                                                                   \
    (FILE_NOTIFY_CHANGE_FILE_NAME | FILE_NOTIFY_CHANGE_SIZE | FILE_NOTIFY_CHANGE_LAST_WRITE |          \
     FILE_NOTIFY_CHANGE_CREATION)

typedef struct {
    HANDLE     dir;
    OVERLAPPED ov;
    DWORD     *buf; /* DWORD-aligned, as ReadDirectoryChangesW requires */
    wchar_t   *root;
    size_t     root_len;
    int        dead; /* folder vanished or the request failed: no longer armed */
} dir_watch;

struct hs_plat_watch {
    HANDLE           stop_event;
    HANDLE           never;  /* never signalled; stands in for dead folders */
    HANDLE           thread;
    int              n;
    dir_watch       *dirs;
    hs_plat_watch_cb cb;
    void            *user;
};

static int arm(dir_watch *d) {
    ResetEvent(d->ov.hEvent);
    if (!ReadDirectoryChangesW(d->dir, d->buf, WATCH_BUF_BYTES, TRUE, WATCH_FILTER, NULL, &d->ov, NULL)) {
        return hs_win_errno_from(GetLastError());
    }
    return 0;
}

static void deliver(hs_plat_watch *w, dir_watch *d, DWORD bytes) {
    const unsigned char *p = (const unsigned char *)d->buf;
    const unsigned char *end = p + bytes;
    while (p + sizeof(FILE_NOTIFY_INFORMATION) <= end) {
        const FILE_NOTIFY_INFORMATION *fni = (const FILE_NOTIFY_INFORMATION *)p;
        if (fni->Action == FILE_ACTION_ADDED || fni->Action == FILE_ACTION_MODIFIED ||
            fni->Action == FILE_ACTION_RENAMED_NEW_NAME) {
            size_t nlen = fni->FileNameLength / sizeof(wchar_t);
            wchar_t *full = (wchar_t *)malloc((d->root_len + 1 + nlen + 1) * sizeof(wchar_t));
            if (full) {
                memcpy(full, d->root, d->root_len * sizeof(wchar_t));
                size_t pos = d->root_len;
                if (pos > 0 && full[pos - 1] != L'\\') full[pos++] = L'\\';
                memcpy(full + pos, fni->FileName, nlen * sizeof(wchar_t));
                full[pos + nlen] = L'\0';
                char *utf8 = hs_win_narrow(full);
                if (utf8) {
                    w->cb(utf8, w->user);
                    free(utf8);
                }
                free(full);
            }
        }
        if (fni->NextEntryOffset == 0) break;
        p += fni->NextEntryOffset;
    }
}

static unsigned __stdcall run(void *arg) {
    hs_plat_watch *w = (hs_plat_watch *)arg;
    HANDLE handles[MAXIMUM_WAIT_OBJECTS];
    handles[0] = w->stop_event;
    for (int i = 0; i < w->n; i++) handles[i + 1] = w->dirs[i].dead ? w->never : w->dirs[i].ov.hEvent;

    for (;;) {
        DWORD r = WaitForMultipleObjects((DWORD)(w->n + 1), handles, FALSE, INFINITE);
        if (r == WAIT_OBJECT_0) break;
        if (r == WAIT_FAILED || r < WAIT_OBJECT_0 + 1 || r > WAIT_OBJECT_0 + (DWORD)w->n) {
            Sleep(100);
            continue;
        }
        int i = (int)(r - WAIT_OBJECT_0 - 1);
        dir_watch *d = &w->dirs[i];
        DWORD bytes = 0;
        if (GetOverlappedResult(d->dir, &d->ov, &bytes, FALSE)) {
            /* bytes == 0: the buffer overflowed and the details were lost. The
             * next write to a file still produces an event. */
            if (bytes > 0) deliver(w, d, bytes);
            if (arm(d) != 0) d->dead = 1;
        } else {
            d->dead = 1; /* e.g. the folder was deleted */
        }
        if (d->dead) handles[i + 1] = w->never;
    }
    return 0;
}

static void close_dir(dir_watch *d) {
    if (d->dir && d->dir != INVALID_HANDLE_VALUE) {
        if (!d->dead) {
            DWORD bytes;
            CancelIoEx(d->dir, &d->ov);
            GetOverlappedResult(d->dir, &d->ov, &bytes, TRUE); /* wait for the cancel to land */
        }
        CloseHandle(d->dir);
    }
    if (d->ov.hEvent) CloseHandle(d->ov.hEvent);
    _aligned_free(d->buf);
    free(d->root);
}

static void free_watch(hs_plat_watch *w) {
    for (int i = 0; i < w->n; i++) close_dir(&w->dirs[i]);
    free(w->dirs);
    if (w->stop_event) CloseHandle(w->stop_event);
    if (w->never) CloseHandle(w->never);
    free(w);
}

int hs_plat_watch_start(const char **paths, int npaths, hs_plat_watch_cb cb, void *user, hs_plat_watch **out) {
    *out = NULL;
    if (npaths <= 0 || npaths > MAXIMUM_WAIT_OBJECTS - 1) return E2BIG;
    hs_plat_watch *w = (hs_plat_watch *)calloc(1, sizeof *w);
    if (!w) return ENOMEM;
    w->cb = cb;
    w->user = user;
    w->dirs = (dir_watch *)calloc((size_t)npaths, sizeof(dir_watch));
    w->stop_event = CreateEventW(NULL, TRUE, FALSE, NULL);
    w->never = CreateEventW(NULL, TRUE, FALSE, NULL);
    if (!w->dirs || !w->stop_event || !w->never) {
        free_watch(w);
        return ENOMEM;
    }

    int rc = 0;
    for (int i = 0; i < npaths && rc == 0; i++) {
        dir_watch *d = &w->dirs[i];
        w->n = i + 1;
        d->root = hs_win_widen(paths[i]);
        d->buf = (DWORD *)_aligned_malloc(WATCH_BUF_BYTES, sizeof(DWORD));
        d->ov.hEvent = CreateEventW(NULL, TRUE, FALSE, NULL);
        if (!d->root || !d->buf || !d->ov.hEvent) {
            rc = ENOMEM;
            break;
        }
        d->root_len = wcslen(d->root);
        d->dir = CreateFileW(d->root, FILE_LIST_DIRECTORY, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                             NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OVERLAPPED, NULL);
        if (d->dir == INVALID_HANDLE_VALUE) {
            rc = hs_win_errno_from(GetLastError());
            d->dead = 1;
            break;
        }
        rc = arm(d);
        if (rc != 0) d->dead = 1;
    }
    if (rc == 0) {
        uintptr_t t = _beginthreadex(NULL, 0, run, w, 0, NULL);
        if (t == 0) rc = EAGAIN;
        else w->thread = (HANDLE)t;
    }
    if (rc != 0) {
        free_watch(w);
        return rc;
    }
    *out = w;
    return 0;
}

void hs_plat_watch_stop(hs_plat_watch *w) {
    if (!w) return;
    SetEvent(w->stop_event);
    WaitForSingleObject(w->thread, INFINITE);
    CloseHandle(w->thread);
    free_watch(w);
}

#endif /* _WIN32 */
