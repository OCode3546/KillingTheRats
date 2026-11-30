/* watch_mac.c — folder watching with FSEvents (file-level events). */
#if defined(__APPLE__)

#include "platform.h"

#include <CoreServices/CoreServices.h>
#include <dispatch/dispatch.h>
#include <errno.h>
#include <stdlib.h>

struct hs_plat_watch {
    FSEventStreamRef  stream;
    dispatch_queue_t  queue;
    hs_plat_watch_cb  cb;
    void             *user;
};

static void on_events(ConstFSEventStreamRef stream, void *info, size_t n, void *event_paths,
                      const FSEventStreamEventFlags flags[], const FSEventStreamEventId ids[]) {
    (void)stream;
    (void)ids;
    hs_plat_watch *w = (hs_plat_watch *)info;
    char **paths = (char **)event_paths;
    for (size_t i = 0; i < n; i++) {
        /* Only files; the watcher stats each path, so removals and renames
         * away are filtered there. kFSEventStreamEventFlagMustScanSubDirs
         * (dropped events) is rare and not handled: the next change to a
         * file still triggers a scan. */
        if (flags[i] & kFSEventStreamEventFlagItemIsFile) w->cb(paths[i], w->user);
    }
}

static void noop(void *ctx) { (void)ctx; }

int hs_plat_watch_start(const char **paths, int npaths, hs_plat_watch_cb cb, void *user, hs_plat_watch **out) {
    *out = NULL;
    hs_plat_watch *w = (hs_plat_watch *)calloc(1, sizeof *w);
    if (!w) return ENOMEM;
    w->cb = cb;
    w->user = user;

    CFMutableArrayRef arr = CFArrayCreateMutable(NULL, npaths, &kCFTypeArrayCallBacks);
    if (!arr) {
        free(w);
        return ENOMEM;
    }
    for (int i = 0; i < npaths; i++) {
        CFStringRef s = CFStringCreateWithCString(NULL, paths[i], kCFStringEncodingUTF8);
        if (!s) {
            CFRelease(arr);
            free(w);
            return EINVAL;
        }
        CFArrayAppendValue(arr, s);
        CFRelease(s);
    }

    FSEventStreamContext ctx = { 0, w, NULL, NULL, NULL };
    w->stream = FSEventStreamCreate(NULL, on_events, &ctx, arr, kFSEventStreamEventIdSinceNow, 0.3,
                                    kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer);
    CFRelease(arr);
    if (!w->stream) {
        free(w);
        return EIO;
    }
    w->queue = dispatch_queue_create("ktr.watch", DISPATCH_QUEUE_SERIAL);
    FSEventStreamSetDispatchQueue(w->stream, w->queue);
    if (!FSEventStreamStart(w->stream)) {
        FSEventStreamInvalidate(w->stream);
        FSEventStreamRelease(w->stream);
        dispatch_release(w->queue);
        free(w);
        return EIO;
    }
    *out = w;
    return 0;
}

void hs_plat_watch_stop(hs_plat_watch *w) {
    if (!w) return;
    FSEventStreamStop(w->stream);
    FSEventStreamInvalidate(w->stream);
    FSEventStreamRelease(w->stream);
    dispatch_sync_f(w->queue, NULL, noop); /* wait for a callback that is still running */
    dispatch_release(w->queue);
    free(w);
}

#endif /* __APPLE__ */
