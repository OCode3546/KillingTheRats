/* watch_none.c — platforms without a folder watcher yet (Linux: inotify is
 * a stretch goal). hs_watch_start() reports HS_ERR_UNSUPPORTED; watchers
 * with no paths (hs_watch_notify only) still work. */
#if !defined(__APPLE__) && !defined(_WIN32)

#include "platform.h"

#include <errno.h>

int hs_plat_watch_start(const char **paths, int npaths, hs_plat_watch_cb cb, void *user, hs_plat_watch **out) {
    (void)paths;
    (void)npaths;
    (void)cb;
    (void)user;
    *out = NULL;
    return ENOSYS;
}

void hs_plat_watch_stop(hs_plat_watch *w) { (void)w; }

#endif
