/* display_none.c — no full-screen detection on this system. */
#if !defined(_WIN32) && !defined(__APPLE__)

#include "platform.h"

int hs_plat_fullscreen_active(void) { return -1; }

#endif
