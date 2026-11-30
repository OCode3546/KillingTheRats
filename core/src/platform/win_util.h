/* win_util.h — UTF-8/UTF-16 helpers shared by the Windows platform files. */
#ifndef HS_WIN_UTIL_H
#define HS_WIN_UTIL_H
#if defined(_WIN32)

#include <wchar.h>
#include <windows.h>

wchar_t *hs_win_widen(const char *utf8);   /* malloc'd, NULL on failure */
char    *hs_win_narrow(const wchar_t *w);  /* malloc'd, NULL on failure */
int      hs_win_errno_from(DWORD err);
/* 1 if `w` is a symlink or junction (not a cloud-file reparse point). */
int      hs_win_is_link(const wchar_t *w);

#endif
#endif
