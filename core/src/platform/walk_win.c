/* walk_win.c — recursive directory walk with FindFirstFileExW (Windows). */
#if defined(_WIN32)

#ifndef WIN32_LEAN_AND_MEAN
#  define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

#include "hs_core.h"
#include "platform.h"
#include "win_util.h"

#ifndef FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS
#  define FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS 0x00400000
#endif
#ifndef FILE_ATTRIBUTE_RECALL_ON_OPEN
#  define FILE_ATTRIBUTE_RECALL_ON_OPEN 0x00040000
#endif

typedef struct {
    wchar_t *path;
    int      depth;
} dir_item;

typedef struct {
    dir_item *items;
    size_t    len, cap;
} dir_stack;

typedef struct {
    DWORD    volume;
    uint64_t index;
} file_id;

typedef struct {
    file_id *ids;
    size_t   len, cap;
} id_set;

static int stack_push(dir_stack *s, wchar_t *path, int depth) {
    if (s->len == s->cap) {
        size_t nc = s->cap ? s->cap * 2 : 64;
        dir_item *n = (dir_item *)realloc(s->items, nc * sizeof *n);
        if (!n) return ENOMEM;
        s->items = n;
        s->cap = nc;
    }
    s->items[s->len].path = path;
    s->items[s->len].depth = depth;
    s->len++;
    return 0;
}

/* Returns 1 if the directory was already visited (loop), 0 if newly added. */
static int id_set_visit(id_set *set, const wchar_t *dir) {
    HANDLE h = CreateFileW(dir, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL,
                           OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
    if (h == INVALID_HANDLE_VALUE) return 0;
    BY_HANDLE_FILE_INFORMATION info;
    BOOL ok = GetFileInformationByHandle(h, &info);
    CloseHandle(h);
    if (!ok) return 0;
    file_id id = { info.dwVolumeSerialNumber, ((uint64_t)info.nFileIndexHigh << 32) | info.nFileIndexLow };
    for (size_t i = 0; i < set->len; i++) {
        if (set->ids[i].volume == id.volume && set->ids[i].index == id.index) return 1;
    }
    if (set->len == set->cap) {
        size_t nc = set->cap ? set->cap * 2 : 64;
        file_id *n = (file_id *)realloc(set->ids, nc * sizeof *n);
        if (!n) return 0;
        set->ids = n;
        set->cap = nc;
    }
    set->ids[set->len++] = id;
    return 0;
}

static wchar_t *join_w(const wchar_t *dir, const wchar_t *name) {
    size_t dl = wcslen(dir), nl = wcslen(name);
    int need_sep = dl > 0 && dir[dl - 1] != L'\\' && dir[dl - 1] != L'/';
    wchar_t *out = (wchar_t *)malloc((dl + nl + 2) * sizeof(wchar_t));
    if (!out) return NULL;
    memcpy(out, dir, dl * sizeof(wchar_t));
    if (need_sep) out[dl++] = L'\\';
    memcpy(out + dl, name, (nl + 1) * sizeof(wchar_t));
    return out;
}

static hs_walk_action emit(hs_walk_cb cb, void *user, hs_walk_kind kind, const wchar_t *wpath,
                           uint64_t size, int code, int depth) {
    char *p = hs_win_narrow(wpath);
    if (!p) return HS_WALK_CONTINUE;
    hs_walk_entry e = { kind, p, size, code, depth };
    hs_walk_action a = cb(&e, user);
    free(p);
    return a;
}

int hs_plat_walk(const char *root, const hs_walk_opts *opts, hs_walk_cb cb, void *user) {
    wchar_t *wroot = hs_win_widen(root);
    if (!wroot) return EINVAL;

    DWORD attrs = GetFileAttributesW(wroot);
    if (attrs == INVALID_FILE_ATTRIBUTES) {
        int e = hs_win_errno_from(GetLastError());
        free(wroot);
        return e;
    }

    if (!(attrs & FILE_ATTRIBUTE_DIRECTORY)) {
        WIN32_FILE_ATTRIBUTE_DATA fa;
        uint64_t size = 0;
        if (GetFileAttributesExW(wroot, GetFileExInfoStandard, &fa)) {
            size = ((uint64_t)fa.nFileSizeHigh << 32) | fa.nFileSizeLow;
        }
        if (opts->skip_cloud_placeholders &&
            (attrs & (FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS | FILE_ATTRIBUTE_RECALL_ON_OPEN | FILE_ATTRIBUTE_OFFLINE))) {
            emit(cb, user, HS_WALK_SKIPPED, wroot, 0, HS_SKIP_CLOUD_PLACEHOLDER, 0);
        } else {
            emit(cb, user, HS_WALK_FILE, wroot, size, 0, 0);
        }
        free(wroot);
        return 0;
    }

    dir_stack stack = { 0 };
    id_set visited = { 0 };
    int rc = 0;
    int stop = 0;

    if (emit(cb, user, HS_WALK_DIR, wroot, 0, 0, 0) != HS_WALK_CONTINUE) {
        free(wroot);
        return 0;
    }
    if (opts->follow_symlinks) id_set_visit(&visited, wroot);
    if (stack_push(&stack, wroot, 0) != 0) {
        free(wroot);
        return ENOMEM;
    }

    while (stack.len > 0 && !stop) {
        dir_item cur = stack.items[--stack.len];
        wchar_t *pattern = join_w(cur.path, L"*");
        if (!pattern) {
            free(cur.path);
            rc = ENOMEM;
            break;
        }

        WIN32_FIND_DATAW fd;
        HANDLE h = FindFirstFileExW(pattern, FindExInfoBasic, &fd, FindExSearchNameMatch, NULL,
                                    FIND_FIRST_EX_LARGE_FETCH);
        free(pattern);
        if (h == INVALID_HANDLE_VALUE) {
            DWORD err = GetLastError();
            if (err != ERROR_FILE_NOT_FOUND) {
                if (emit(cb, user, HS_WALK_ERROR, cur.path, 0, hs_win_errno_from(err), cur.depth) == HS_WALK_STOP) stop = 1;
            }
            free(cur.path);
            continue;
        }

        do {
            if (wcscmp(fd.cFileName, L".") == 0 || wcscmp(fd.cFileName, L"..") == 0) continue;
            wchar_t *child = join_w(cur.path, fd.cFileName);
            if (!child) {
                rc = ENOMEM;
                stop = 1;
                break;
            }
            int depth = cur.depth + 1;
            DWORD a = fd.dwFileAttributes;
            hs_walk_action act = HS_WALK_CONTINUE;
            int keep_child = 0;

            /* Only real links count as symlinks. OneDrive/cloud files are reparse
             * points too (other tags) and must still be scanned. */
            int is_link = (a & FILE_ATTRIBUTE_REPARSE_POINT) &&
                          (fd.dwReserved0 == IO_REPARSE_TAG_SYMLINK || fd.dwReserved0 == IO_REPARSE_TAG_MOUNT_POINT);
            if (is_link && !opts->follow_symlinks) {
                act = emit(cb, user, HS_WALK_SKIPPED, child, 0, HS_SKIP_SYMLINK, depth);
            } else if (a & FILE_ATTRIBUTE_DIRECTORY) {
                if (opts->recursive) {
                    if (opts->follow_symlinks && id_set_visit(&visited, child)) {
                        act = emit(cb, user, HS_WALK_SKIPPED, child, 0, HS_SKIP_LOOP, depth);
                    } else {
                        act = emit(cb, user, HS_WALK_DIR, child, 0, 0, depth);
                        if (act == HS_WALK_CONTINUE) {
                            if (stack_push(&stack, child, depth) == 0) keep_child = 1;
                        }
                    }
                }
            } else if (a & FILE_ATTRIBUTE_DEVICE) {
                act = emit(cb, user, HS_WALK_SKIPPED, child, 0, HS_SKIP_SPECIAL, depth);
            } else if (opts->skip_cloud_placeholders &&
                       (a & (FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS | FILE_ATTRIBUTE_RECALL_ON_OPEN | FILE_ATTRIBUTE_OFFLINE))) {
                act = emit(cb, user, HS_WALK_SKIPPED, child, 0, HS_SKIP_CLOUD_PLACEHOLDER, depth);
            } else {
                uint64_t size = ((uint64_t)fd.nFileSizeHigh << 32) | fd.nFileSizeLow;
                act = emit(cb, user, HS_WALK_FILE, child, size, 0, depth);
            }

            if (!keep_child) free(child);
            if (act == HS_WALK_STOP) {
                stop = 1;
                break;
            }
        } while (FindNextFileW(h, &fd));

        FindClose(h);
        free(cur.path);
    }

    while (stack.len > 0) free(stack.items[--stack.len].path);
    free(stack.items);
    free(visited.ids);
    return rc;
}

#endif /* _WIN32 */
