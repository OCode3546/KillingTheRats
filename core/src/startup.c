/* startup.c — what starts with the computer, and whether it looks right.
 * The platform files (platform/startup_*.c) find the items and check code
 * signatures; this file turns those facts into flags and a "suspicious"
 * verdict the same way on every OS. */
#include <stdlib.h>
#include <string.h>

#include "internal.h"
#include "platform/platform.h"

void hs_startup_item_clear(hs_startup_item *it) {
    if (!it) return;
    free(it->name);
    free(it->location);
    free(it->program);
    free(it->command);
    free(it->signer);
    memset(it, 0, sizeof *it);
}

void hs_startup_list_free(hs_startup_item *items, int count) {
    if (!items) return;
    for (int i = 0; i < count; i++) hs_startup_item_clear(&items[i]);
    free(items);
}

static int is_path_start(const char *s) {
    if (s[0] == '/' || s[0] == '~') return 1;
    if (s[0] == '\\' && s[1] == '\\') return 1; /* UNC */
    return ((s[0] >= 'A' && s[0] <= 'Z') || (s[0] >= 'a' && s[0] <= 'z')) && s[1] == ':' &&
           (s[2] == '\\' || s[2] == '/');
}

/* Location flags of every path-looking token in a command line, so
 * `sh ~/.x/run.sh` or `powershell -File %TEMP%\a.ps1` gets noticed. */
static uint32_t command_path_flags(const char *command) {
    uint32_t flags = 0;
    size_t n = strlen(command);
    char *buf = (char *)malloc(n + 1);
    if (!buf) return 0;
    const char *p = command;
    while (*p) {
        while (*p == ' ' || *p == '\t' || *p == '=' || *p == ',') p++;
        if (!*p) break;
        char quote = 0;
        if (*p == '"' || *p == '\'') quote = *p++;
        size_t k = 0;
        while (*p && (quote ? *p != quote : (*p != ' ' && *p != '\t'))) buf[k++] = *p++;
        if (quote && *p) p++;
        buf[k] = '\0';
        if (k > 2 && is_path_start(buf)) flags |= hs_plat_location_flags(buf);
    }
    free(buf);
    return flags;
}

static int contains_ci(const char *hay, const char *needle) {
    size_t m = strlen(needle);
    for (const char *p = hay; *p; p++) {
        size_t i = 0;
        while (i < m && p[i]) {
            char a = p[i], b = needle[i];
            if (a >= 'A' && a <= 'Z') a = (char)(a - 'A' + 'a');
            if (a != b) break;
            i++;
        }
        if (i == m) return 1;
    }
    return 0;
}

/* -enc / -EncodedCommand (PowerShell), base64 -d / --decode piped to a shell,
 * eval/exec of a decoded blob. Only checked for interpreters. */
static int looks_encoded(const char *command) {
    static const char *const markers[] = { " -enc ", " -encodedcommand ", " -ec ", " -e jab", "base64 -d",
                                           "base64 --decode", "frombase64string", "b64decode" };
    size_t n = strlen(command);
    char *padded = (char *)malloc(n + 3);
    if (!padded) return 0;
    padded[0] = ' ';
    memcpy(padded + 1, command, n);
    padded[n + 1] = ' ';
    padded[n + 2] = '\0';
    int hit = 0;
    for (size_t i = 0; !hit && i < sizeof markers / sizeof markers[0]; i++) hit = contains_ci(padded, markers[i]);
    free(padded);
    return hit;
}

void hs_startup_vec_done(hs_startup_vec *v) {
    for (int i = 0; i < v->ncache; i++) {
        free(v->cache_path[i]);
        free(v->cache_signer[i]);
    }
    v->ncache = 0;
}

static void check_signature(hs_startup_vec *v, hs_startup_item *it) {
    for (int i = 0; i < v->ncache; i++) {
        if (strcmp(v->cache_path[i], it->program) == 0) {
            it->signature = v->cache_sig[i];
            if (v->cache_signer[i]) it->signer = hs_strdup(v->cache_signer[i]);
            return;
        }
    }
    char signer[256] = { 0 };
    int sig = HS_SIG_UNKNOWN;
    if (hs_plat_code_signature(it->program, &sig, signer, sizeof signer) != HS_OK) sig = HS_SIG_UNKNOWN;
    it->signature = sig;
    if (signer[0]) it->signer = hs_strdup(signer);
    if (v->ncache < HS_SIG_CACHE) {
        char *p = hs_strdup(it->program);
        if (p) {
            v->cache_path[v->ncache] = p;
            v->cache_signer[v->ncache] = signer[0] ? hs_strdup(signer) : NULL;
            v->cache_sig[v->ncache] = sig;
            v->ncache++;
        }
    }
}

static void evaluate(hs_startup_vec *v, hs_startup_item *it) {
    it->flags = 0;
    it->program_exists = 0;
    it->signature = HS_SIG_UNKNOWN;
    free(it->signer);
    it->signer = NULL;

    if (!it->program && it->command) it->program = hs_plat_command_program(it->command);

    if (it->program && is_path_start(it->program)) {
        hs_plat_stat st;
        if (hs_plat_stat_path(it->program, &st) == 0 && st.exists) {
            it->program_exists = 1;
            check_signature(v, it);
        } else {
            it->flags |= HS_FLAG_MISSING;
        }
        it->flags |= hs_plat_location_flags(it->program);
    }
    switch (it->signature) {
    case HS_SIG_UNSIGNED: it->flags |= HS_FLAG_UNSIGNED; break;
    case HS_SIG_ADHOC: it->flags |= HS_FLAG_ADHOC; break;
    case HS_SIG_INVALID: it->flags |= HS_FLAG_BAD_SIGNATURE; break;
    default: break;
    }

    uint32_t arg_flags = 0;
    if (it->program && hs_plat_is_interpreter(it->program)) {
        it->flags |= HS_FLAG_INTERPRETER;
        if (it->command) {
            arg_flags = command_path_flags(it->command) & (HS_FLAG_USER_FOLDER | HS_FLAG_TEMP_FOLDER | HS_FLAG_HIDDEN);
            it->flags |= arg_flags;
            if (looks_encoded(it->command)) it->flags |= HS_FLAG_ENCODED;
        }
    }

    const uint32_t weak_sig = HS_FLAG_UNSIGNED | HS_FLAG_ADHOC;
    const uint32_t odd_place = HS_FLAG_USER_FOLDER | HS_FLAG_HIDDEN;
    it->suspicious = (it->flags & HS_FLAG_BAD_SIGNATURE) || (it->flags & HS_FLAG_TEMP_FOLDER) ||
                     ((it->flags & weak_sig) && (it->flags & odd_place)) ||
                     ((it->flags & HS_FLAG_INTERPRETER) && ((arg_flags & (odd_place | HS_FLAG_TEMP_FOLDER)) ||
                                                            (it->flags & HS_FLAG_ENCODED)));
}

void hs_startup_add(hs_startup_vec *v, hs_startup_item *it) {
    if (v->count == v->cap) {
        int ncap = v->cap ? v->cap * 2 : 32;
        hs_startup_item *grown = (hs_startup_item *)realloc(v->items, (size_t)ncap * sizeof *grown);
        if (!grown) {
            v->oom = 1;
            hs_startup_item_clear(it);
            return;
        }
        v->items = grown;
        v->cap = ncap;
    }
    evaluate(v, it);
    v->items[v->count++] = *it;
    memset(it, 0, sizeof *it);
}

hs_status hs_startup_list(hs_startup_item **out, int *count) {
    if (!out || !count) return HS_ERR_ARGS;
    *out = NULL;
    *count = 0;
    hs_startup_vec v;
    memset(&v, 0, sizeof v);
    hs_status st = hs_plat_startup_collect(&v);
    hs_startup_vec_done(&v);
    if (st == HS_OK && v.oom) st = HS_ERR_NOMEM;
    if (st != HS_OK) {
        hs_startup_list_free(v.items, v.count);
        return st;
    }
    *out = v.items;
    *count = v.count;
    return HS_OK;
}

static char *dup_opt(const char *s) { return s && *s ? hs_strdup(s) : NULL; }

hs_status hs_startup_describe(int kind, int system_wide, const char *name, const char *location,
                              const char *program, const char *command, hs_startup_item **out) {
    if (!out) return HS_ERR_ARGS;
    *out = NULL;
    if ((!program || !*program) && (!command || !*command)) return HS_ERR_ARGS;
    hs_startup_item it;
    memset(&it, 0, sizeof it);
    it.kind = kind;
    it.system_wide = system_wide ? 1 : 0;
    it.enabled = 1;
    it.name = dup_opt(name);
    it.location = dup_opt(location);
    it.program = dup_opt(program);
    it.command = dup_opt(command ? command : program);
    hs_startup_vec v;
    memset(&v, 0, sizeof v);
    hs_startup_add(&v, &it);
    hs_startup_vec_done(&v);
    if (v.oom || v.count != 1) {
        hs_startup_list_free(v.items, v.count);
        return HS_ERR_NOMEM;
    }
    *out = v.items;
    return HS_OK;
}

hs_status hs_code_signature(const char *path, int *out_status, char *signer, uint32_t signer_cap) {
    if (!path || !*path || !out_status) return HS_ERR_ARGS;
    *out_status = HS_SIG_UNKNOWN;
    if (signer && signer_cap) signer[0] = '\0';
    hs_plat_stat st;
    if (hs_plat_stat_path(path, &st) != 0 || !st.exists) return HS_ERR_NOT_FOUND;
    return hs_plat_code_signature(path, out_status, signer, signer_cap);
}
