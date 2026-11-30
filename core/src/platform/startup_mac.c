/* startup_mac.c — launchd items and code signatures on macOS.
 *
 * LaunchAgents / LaunchDaemons are property lists; Program or
 * ProgramArguments[0] is what runs. /System/Library/... belongs to Apple and
 * is protected by SIP, so it is skipped. Login Items live in a database only
 * root can read (macOS 13+); the app asks System Events for them and
 * describes each one with hs_startup_describe(). */
#if defined(__APPLE__)

#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
#include <dirent.h>
#include <pwd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "../internal.h"
#include "platform.h"

#define MAX_PLIST_BYTES (1024 * 1024)

/* ------------------------------------------------------------ helpers ---- */

static char *cf_to_utf8(CFStringRef s) {
    if (!s || CFGetTypeID(s) != CFStringGetTypeID()) return NULL;
    CFIndex len = CFStringGetLength(s);
    CFIndex cap = CFStringGetMaximumSizeForEncoding(len, kCFStringEncodingUTF8) + 1;
    char *buf = (char *)malloc((size_t)cap);
    if (!buf) return NULL;
    if (!CFStringGetCString(s, buf, cap, kCFStringEncodingUTF8)) {
        free(buf);
        return NULL;
    }
    return buf;
}

static const char *home_dir(void) {
    const char *h = getenv("HOME");
    if (h && *h) return h;
    struct passwd *pw = getpwuid(getuid());
    return pw ? pw->pw_dir : NULL;
}

static int under(const char *path, const char *dir) {
    if (!dir || !*dir) return 0;
    size_t n = strlen(dir);
    while (n > 1 && dir[n - 1] == '/') n--;
    return strncmp(path, dir, n) == 0 && (path[n] == '/' || path[n] == '\0');
}

uint32_t hs_plat_location_flags(const char *path) {
    uint32_t f = 0;
    if (!path || path[0] != '/') {
        if (path && path[0] == '~') f |= HS_FLAG_USER_FOLDER;
    } else {
        static const char *const temps[] = { "/tmp", "/private/tmp", "/var/tmp", "/private/var/tmp", "/var/folders",
                                             "/private/var/folders" };
        for (size_t i = 0; i < sizeof temps / sizeof temps[0]; i++) {
            if (under(path, temps[i])) f |= HS_FLAG_TEMP_FOLDER;
        }
        const char *tmpdir = getenv("TMPDIR");
        if (tmpdir && *tmpdir && under(path, tmpdir)) f |= HS_FLAG_TEMP_FOLDER;
        if (under(path, home_dir()) || under(path, "/Users/Shared")) f |= HS_FLAG_USER_FOLDER;
    }
    if (path) {
        /* Any component starting with '.' (but not "." or ".."). */
        for (const char *p = path; *p; p++) {
            if ((p == path || p[-1] == '/') && p[0] == '.' && p[1] && p[1] != '/' && !(p[1] == '.' && (p[2] == '/' || !p[2]))) {
                f |= HS_FLAG_HIDDEN;
            }
        }
    }
    return f;
}

int hs_plat_is_interpreter(const char *program) {
    static const char *const names[] = { "sh",     "bash",    "zsh",   "dash",   "ksh",  "csh",  "tcsh",
                                         "python", "python3", "perl",  "ruby",   "osascript", "node",
                                         "env",    "php",     "curl",  "nohup" };
    if (!program) return 0;
    const char *base = strrchr(program, '/');
    base = base ? base + 1 : program;
    for (size_t i = 0; i < sizeof names / sizeof names[0]; i++) {
        size_t n = strlen(names[i]);
        /* python3.12, perl5.30 ... */
        if (strncmp(base, names[i], n) == 0 && (base[n] == '\0' || base[n] == '.' || (base[n] >= '0' && base[n] <= '9'))) {
            return 1;
        }
    }
    return 0;
}

/* launchd items name their program explicitly, so this is only used for
 * Login Items described by a bare command: the whole string is the path. */
char *hs_plat_command_program(const char *command) {
    if (!command || !*command) return NULL;
    return hs_strdup(command);
}

/* ------------------------------------------------------------ signatures - */

static CFStringRef cert_summary(CFDictionaryRef info) {
    CFArrayRef certs = (CFArrayRef)CFDictionaryGetValue(info, kSecCodeInfoCertificates);
    if (!certs || CFGetTypeID(certs) != CFArrayGetTypeID() || CFArrayGetCount(certs) == 0) return NULL;
    SecCertificateRef leaf = (SecCertificateRef)CFArrayGetValueAtIndex(certs, 0);
    return leaf ? SecCertificateCopySubjectSummary(leaf) : NULL;
}

hs_status hs_plat_code_signature(const char *path, int *out_status, char *signer, uint32_t signer_cap) {
    *out_status = HS_SIG_UNKNOWN;
    if (signer && signer_cap) signer[0] = '\0';

    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8 *)path, (CFIndex)strlen(path), false);
    if (!url) return HS_ERR_NOMEM;
    SecStaticCodeRef code = NULL;
    OSStatus os = SecStaticCodeCreateWithPath(url, kSecCSDefaultFlags, &code);
    CFRelease(url);
    if (os != errSecSuccess || !code) {
        /* Not code at all (a script, a data file): treat as unsigned. */
        *out_status = HS_SIG_UNSIGNED;
        return HS_OK;
    }

    /* Resources of big bundles take seconds to hash; the executable's own
     * signature is what matters here. */
    const SecCSFlags check = kSecCSDoNotValidateResources | kSecCSCheckAllArchitectures;
    os = SecStaticCodeCheckValidity(code, check, NULL);
    if (os == errSecCSUnsigned) {
        *out_status = HS_SIG_UNSIGNED;
    } else if (os != errSecSuccess) {
        *out_status = HS_SIG_INVALID;
    } else {
        CFDictionaryRef info = NULL;
        *out_status = HS_SIG_SIGNED;
        if (SecCodeCopySigningInformation(code, kSecCSSigningInformation, &info) == errSecSuccess && info) {
            uint32_t flags = 0;
            CFNumberRef nflags = (CFNumberRef)CFDictionaryGetValue(info, kSecCodeInfoFlags);
            if (nflags && CFGetTypeID(nflags) == CFNumberGetTypeID()) CFNumberGetValue(nflags, kCFNumberSInt32Type, &flags);
            if (flags & kSecCodeSignatureAdhoc) {
                *out_status = HS_SIG_ADHOC;
            } else {
                SecRequirementRef apple = NULL;
                if (SecRequirementCreateWithString(CFSTR("anchor apple"), kSecCSDefaultFlags, &apple) == errSecSuccess) {
                    if (SecStaticCodeCheckValidity(code, check, apple) == errSecSuccess) *out_status = HS_SIG_SYSTEM;
                    CFRelease(apple);
                }
            }
            if (signer && signer_cap && *out_status != HS_SIG_ADHOC) {
                CFStringRef team = (CFStringRef)CFDictionaryGetValue(info, kSecCodeInfoTeamIdentifier);
                CFStringRef summary = cert_summary(info);
                char *s = NULL;
                if (*out_status == HS_SIG_SYSTEM) s = hs_strdup("Apple");
                else if (summary && team) {
                    char *a = cf_to_utf8(summary), *b = cf_to_utf8(team);
                    if (a && b && strstr(a, b)) { /* "Developer ID Application: X (TEAM)" */
                        s = a;
                        a = NULL;
                    } else if (a && b) {
                        size_t n = strlen(a) + strlen(b) + 4;
                        s = (char *)malloc(n);
                        if (s) snprintf(s, n, "%s (%s)", a, b);
                    }
                    free(a);
                    free(b);
                } else if (summary) s = cf_to_utf8(summary);
                else if (team) s = cf_to_utf8(team);
                if (s) snprintf(signer, signer_cap, "%s", s);
                free(s);
                if (summary) CFRelease(summary);
            }
            CFRelease(info);
        }
    }
    CFRelease(code);
    return HS_OK;
}

/* ------------------------------------------------------------ launchd ---- */

static CFPropertyListRef read_plist(const char *path) {
    FILE *f = hs_plat_fopen(path, "rb");
    if (!f) return NULL;
    unsigned char *buf = (unsigned char *)malloc(MAX_PLIST_BYTES);
    size_t n = buf ? fread(buf, 1, MAX_PLIST_BYTES, f) : 0;
    fclose(f);
    if (!buf || n == 0) {
        free(buf);
        return NULL;
    }
    CFDataRef data = CFDataCreate(NULL, buf, (CFIndex)n);
    free(buf);
    if (!data) return NULL;
    CFPropertyListRef pl = CFPropertyListCreateWithData(NULL, data, kCFPropertyListImmutable, NULL, NULL);
    CFRelease(data);
    if (pl && CFGetTypeID(pl) != CFDictionaryGetTypeID()) {
        CFRelease(pl);
        pl = NULL;
    }
    return pl;
}

/* Joins arguments, quoting the ones with spaces. */
static char *join_args(CFArrayRef args) {
    CFIndex n = CFArrayGetCount(args);
    size_t cap = 1, len = 0;
    char *out = (char *)calloc(1, 1);
    for (CFIndex i = 0; out && i < n; i++) {
        char *a = cf_to_utf8((CFStringRef)CFArrayGetValueAtIndex(args, i));
        if (!a) continue;
        int quote = strchr(a, ' ') != NULL;
        size_t need = len + strlen(a) + 4;
        if (need > cap) {
            cap = need * 2;
            char *grown = (char *)realloc(out, cap);
            if (!grown) {
                free(a);
                free(out);
                return NULL;
            }
            out = grown;
        }
        len += (size_t)snprintf(out + len, cap - len, "%s%s%s%s", len ? " " : "", quote ? "\"" : "", a, quote ? "\"" : "");
        free(a);
    }
    return out;
}

static int is_plist_name(const char *name) {
    size_t n = strlen(name);
    return name[0] != '.' && n > 6 && strcmp(name + n - 6, ".plist") == 0;
}

void hs_startup_scan_launchd_dir(hs_startup_vec *v, const char *dir, int kind, int system_wide) {
    DIR *d = opendir(dir);
    if (!d) return;
    struct dirent *de;
    while ((de = readdir(d)) != NULL) {
        if (!is_plist_name(de->d_name)) continue;
        size_t plen = strlen(dir) + strlen(de->d_name) + 2;
        char *path = (char *)malloc(plen);
        if (!path) {
            v->oom = 1;
            break;
        }
        snprintf(path, plen, "%s/%s", dir, de->d_name);

        hs_startup_item it;
        memset(&it, 0, sizeof it);
        it.kind = kind;
        it.system_wide = system_wide;
        it.enabled = 1;
        it.location = path;

        CFDictionaryRef pl = (CFDictionaryRef)read_plist(path);
        if (pl) {
            it.name = cf_to_utf8((CFStringRef)CFDictionaryGetValue(pl, CFSTR("Label")));
            CFTypeRef program = CFDictionaryGetValue(pl, CFSTR("Program"));
            CFTypeRef args = CFDictionaryGetValue(pl, CFSTR("ProgramArguments"));
            CFTypeRef disabled = CFDictionaryGetValue(pl, CFSTR("Disabled"));
            if (program) it.program = cf_to_utf8((CFStringRef)program);
            if (args && CFGetTypeID(args) == CFArrayGetTypeID() && CFArrayGetCount((CFArrayRef)args) > 0) {
                it.command = join_args((CFArrayRef)args);
                if (!it.program) it.program = cf_to_utf8((CFStringRef)CFArrayGetValueAtIndex((CFArrayRef)args, 0));
            } else if (it.program) {
                it.command = hs_strdup(it.program);
            }
            if (disabled && CFGetTypeID(disabled) == CFBooleanGetTypeID() && CFBooleanGetValue((CFBooleanRef)disabled)) {
                it.enabled = 0;
            }
            CFRelease(pl);
        }
        if (!it.name) it.name = hs_strdup(de->d_name);
        hs_startup_add(v, &it);
    }
    closedir(d);
}

hs_status hs_plat_startup_collect(hs_startup_vec *v) {
    const char *home = home_dir();
    if (home) {
        size_t n = strlen(home) + 32;
        char *user_agents = (char *)malloc(n);
        if (!user_agents) return HS_ERR_NOMEM;
        snprintf(user_agents, n, "%s/Library/LaunchAgents", home);
        hs_startup_scan_launchd_dir(v, user_agents, HS_STARTUP_LAUNCH_AGENT, 0);
        free(user_agents);
    }
    hs_startup_scan_launchd_dir(v, "/Library/LaunchAgents", HS_STARTUP_LAUNCH_AGENT, 1);
    hs_startup_scan_launchd_dir(v, "/Library/LaunchDaemons", HS_STARTUP_LAUNCH_DAEMON, 1);
    return HS_OK;
}

#endif
