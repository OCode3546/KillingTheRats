/* display_mac.c — is another app running full screen? (quiet mode, Phase 10)
 *
 * Looks for an on-screen, normal-level window of another process that covers
 * a whole display. Window bounds, layer and owner PID are readable without
 * the Screen Recording permission (only titles need it). */
#if defined(__APPLE__)

#include <ApplicationServices/ApplicationServices.h>
#include <unistd.h>

#include "platform.h"

static int dict_int(CFDictionaryRef d, CFStringRef key, int *out) {
    CFNumberRef n = (CFNumberRef)CFDictionaryGetValue(d, key);
    return n && CFGetTypeID(n) == CFNumberGetTypeID() && CFNumberGetValue(n, kCFNumberIntType, out);
}

int hs_plat_fullscreen_active(void) {
    CGDirectDisplayID displays[16];
    uint32_t ndisplays = 0;
    if (CGGetActiveDisplayList(16, displays, &ndisplays) != kCGErrorSuccess || ndisplays == 0) return -1;

    CFArrayRef windows = CGWindowListCopyWindowInfo(
        kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID);
    if (!windows) return -1;
    int found = 0;
    pid_t self = getpid();
    CFIndex count = CFArrayGetCount(windows);
    for (CFIndex i = 0; i < count && !found; i++) {
        CFDictionaryRef w = (CFDictionaryRef)CFArrayGetValueAtIndex(windows, i);
        int layer = -1, pid = -1;
        if (!dict_int(w, kCGWindowLayer, &layer) || layer != 0) continue;
        if (!dict_int(w, kCGWindowOwnerPID, &pid) || pid == self) continue;
        CFDictionaryRef b = (CFDictionaryRef)CFDictionaryGetValue(w, kCGWindowBounds);
        CGRect r;
        if (!b || !CGRectMakeWithDictionaryRepresentation(b, &r)) continue;
        for (uint32_t d = 0; d < ndisplays; d++) {
            CGRect s = CGDisplayBounds(displays[d]);
            if (CGRectEqualToRect(CGRectIntegral(r), CGRectIntegral(s))) {
                found = 1;
                break;
            }
        }
    }
    CFRelease(windows);
    return found;
}

#endif
