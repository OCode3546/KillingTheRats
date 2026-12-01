/* proto.c — see proto.h. */
#include "proto.h"

#include <stdlib.h>
#include <string.h>

/* ------------------------------------------------------------ paths ------ */

static int is_sep(char c) {
#ifdef _WIN32
    return c == '\\' || c == '/';
#else
    return c == '/';
#endif
}

int hs_agent_valid_path(const char *p) {
    if (!p) return 0;
    size_t n = strlen(p);
    if (n == 0 || n > HS_AGENT_MAX_PATH) return 0;
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)p[i];
        if (c < 0x20 || c == 0x7f) return 0;
    }
    size_t start;
#ifdef _WIN32
    if (n >= 3 && ((p[0] >= 'A' && p[0] <= 'Z') || (p[0] >= 'a' && p[0] <= 'z')) && p[1] == ':' && is_sep(p[2])) {
        start = 3;
    } else if (n >= 5 && is_sep(p[0]) && is_sep(p[1]) && !is_sep(p[2]) && p[2] != '?' && p[2] != '.') {
        start = 2; /* \\server\share\... (no \\?\ or \\.\ device paths) */
    } else {
        return 0;
    }
    /* Alternate data streams and device names are not ours to touch. */
    if (strchr(p + start, ':')) return 0;
#else
    if (p[0] != '/') return 0;
    start = 1;
#endif
    /* Reject "." and ".." components. */
    size_t i = start;
    while (i <= n) {
        size_t j = i;
        while (j < n && !is_sep(p[j])) j++;
        size_t len = j - i;
        if ((len == 1 && p[i] == '.') || (len == 2 && p[i] == '.' && p[i + 1] == '.')) return 0;
        i = j + 1;
    }
    return 1;
}

static int valid_vault_name(const char *s) {
    if (!s || strlen(s) != 36) return 0;
    for (int i = 0; i < 36; i++) {
        char c = s[i];
        int dash = i == 8 || i == 13 || i == 18 || i == 23;
        if (dash ? c != '-' : !((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return 0;
    }
    return 1;
}

/* ------------------------------------------------------------ requests --- */

static const struct {
    const char *name;
    int         cmd;
} CMDS[] = {
    { "hello", HS_REQ_HELLO },
    { "ping", HS_REQ_PING },
    { "init", HS_REQ_INIT },
    { "info", HS_REQ_INFO },
    { "reload", HS_REQ_RELOAD },
    { "scan", HS_REQ_SCAN },
    { "cancel", HS_REQ_CANCEL },
    { "pause", HS_REQ_PAUSE },
    { "watch_start", HS_REQ_WATCH_START },
    { "watch_stop", HS_REQ_WATCH_STOP },
    { "set_yara", HS_REQ_SET_YARA },
    { "set_hashes", HS_REQ_SET_HASHES },
    { "quarantine", HS_REQ_QUARANTINE },
    { "restore", HS_REQ_RESTORE },
    { "vault_delete", HS_REQ_VAULT_DELETE },
    { "sha256", HS_REQ_SHA256 },
    { "cache_clear", HS_REQ_CACHE_CLEAR },
    { "shutdown", HS_REQ_SHUTDOWN },
};

/* Collects a string array of valid paths. Missing key → empty list. */
static int path_list(const hs_json *obj, const char *key, int required, const char ***out, int *count,
                     const char **err) {
    *out = NULL;
    *count = 0;
    const hs_json *arr = hs_json_get(obj, key);
    if (!arr || arr->type == HS_JNULL) {
        if (required) {
            *err = "missing path list";
            return -1;
        }
        arr = NULL;
    } else if (arr->type != HS_JARRAY) {
        *err = "path list must be an array";
        return -1;
    }
    size_t n = arr ? arr->len : 0;
    if (n > HS_AGENT_MAX_PATHS) {
        *err = "too many paths";
        return -1;
    }
    const char **v = (const char **)calloc(n + 1, sizeof *v);
    if (!v) {
        *err = "out of memory";
        return -1;
    }
    int i = 0;
    for (const hs_json *c = arr ? arr->child : NULL; c; c = c->next) {
        if (c->type != HS_JSTRING || !hs_agent_valid_path(c->v.s)) {
            free(v);
            *err = "invalid path";
            return -1;
        }
        v[i++] = c->v.s;
    }
    *out = v;
    *count = i;
    return 0;
}

static int opt_bool(const hs_json *o, const char *key, int fallback) {
    int b;
    return hs_json_bool(o, key, &b) ? b : fallback;
}

static int opt_path(const hs_json *o, const char *key, const char **out, const char **err) {
    const char *s = hs_json_str(o, key);
    if (!s || !hs_agent_valid_path(s)) {
        *err = "invalid path";
        return -1;
    }
    *out = s;
    return 0;
}

void hs_agent_req_free(hs_agent_req *r) {
    if (!r) return;
    free((void *)r->paths);
    free((void *)r->exclusions);
    hs_json_free(r->doc);
    memset(r, 0, sizeof *r);
}

int hs_agent_parse_request(const char *line, size_t n, hs_agent_req *r, const char **err) {
    memset(r, 0, sizeof *r);
    r->recursive = 1;
    r->use_cache = 1;
    r->id = 0;
    const char *e = NULL;
    if (n > HS_AGENT_MAX_LINE) {
        *err = "message too long";
        return -1;
    }
    r->doc = hs_json_parse(line, n, &e);
    if (!r->doc) {
        *err = e ? e : "bad JSON";
        return -1;
    }
    const hs_json *o = hs_json_root(r->doc);
    if (o->type != HS_JOBJECT) {
        *err = "message must be an object";
        goto fail;
    }
    int64_t id = 0;
    if (hs_json_get(o, "id") && (!hs_json_int(o, "id", &id) || id < 0)) {
        *err = "bad id";
        goto fail;
    }
    r->id = id;
    const char *cmd = hs_json_str(o, "cmd");
    if (!cmd) {
        *err = "missing cmd";
        goto fail;
    }
    for (size_t i = 0; i < sizeof CMDS / sizeof CMDS[0]; i++) {
        if (strcmp(cmd, CMDS[i].name) == 0) r->cmd = CMDS[i].cmd;
    }
    if (!r->cmd) {
        *err = "unknown cmd";
        goto fail;
    }

    int64_t v;
    if (hs_json_get(o, "max_file_size")) {
        if (!hs_json_int(o, "max_file_size", &v) || v < 0) {
            *err = "bad max_file_size";
            goto fail;
        }
        r->max_file_size = (uint64_t)v;
    }
    if (hs_json_get(o, "settle_ms")) {
        if (!hs_json_int(o, "settle_ms", &v) || v < 0 || v > 600000) {
            *err = "bad settle_ms";
            goto fail;
        }
        r->settle_ms = (uint32_t)v;
    }
    if (hs_json_get(o, "threads")) {
        if (!hs_json_int(o, "threads", &v) || v < 0 || v > 64) {
            *err = "bad threads";
            goto fail;
        }
        r->threads = (int)v;
    }
    r->recursive = opt_bool(o, "recursive", 1);
    r->low_priority = opt_bool(o, "low_priority", 0);
    r->use_cache = opt_bool(o, "use_cache", 1);
    r->auto_quarantine = opt_bool(o, "auto_quarantine", 0);
    r->behavior = opt_bool(o, "behavior", 1);
    r->paused = opt_bool(o, "paused", 0);

    switch (r->cmd) {
    case HS_REQ_HELLO:
        r->token = hs_json_str(o, "token");
        if (!r->token || strlen(r->token) != HS_AGENT_TOKEN_HEX) {
            *err = "bad token";
            goto fail;
        }
        break;
    case HS_REQ_SCAN:
        if (path_list(o, "paths", 1, &r->paths, &r->npaths, err) ||
            path_list(o, "exclusions", 0, &r->exclusions, &r->nexclusions, err))
            goto fail;
        if (r->npaths == 0) {
            *err = "nothing to scan";
            goto fail;
        }
        break;
    case HS_REQ_WATCH_START:
        if (path_list(o, "paths", 1, &r->paths, &r->npaths, err) ||
            path_list(o, "exclusions", 0, &r->exclusions, &r->nexclusions, err))
            goto fail;
        break;
    case HS_REQ_SET_YARA:
    case HS_REQ_SET_HASHES:
        if (path_list(o, "paths", 1, &r->paths, &r->npaths, err)) goto fail;
        break;
    case HS_REQ_QUARANTINE:
    case HS_REQ_SHA256:
        if (opt_path(o, "path", &r->path, err)) goto fail;
        break;
    case HS_REQ_RESTORE:
        if (opt_path(o, "path", &r->path, err)) goto fail;
        /* fall through: needs a vault name too */
    case HS_REQ_VAULT_DELETE:
        r->name = hs_json_str(o, "name");
        if (!valid_vault_name(r->name)) {
            *err = "invalid vault name";
            goto fail;
        }
        break;
    case HS_REQ_PAUSE:
        if (!hs_json_get(o, "paused")) {
            *err = "missing paused";
            goto fail;
        }
        break;
    default:
        break;
    }
    return 0;

fail: {
    int64_t keep = r->id;
    hs_agent_req_free(r);
    r->id = keep;
    return -1;
}
}

/* ------------------------------------------------------------ state ------ */

void hs_agent_state_init(hs_agent_state *s) {
    memset(s, 0, sizeof *s);
    s->behavior = 1;
}

static void strv_free(char **v, int n) {
    if (!v) return;
    for (int i = 0; i < n; i++) free(v[i]);
    free(v);
}

void hs_agent_state_free(hs_agent_state *s) {
    strv_free(s->folders, s->nfolders);
    strv_free(s->exclusions, s->nexclusions);
    strv_free(s->yara_dirs, s->nyara);
    strv_free(s->hash_files, s->nhashes);
    memset(s, 0, sizeof *s);
}

int hs_agent_strv_set(char ***dst, int *ndst, const char *const *src, int n) {
    char **v = n > 0 ? (char **)calloc((size_t)n, sizeof *v) : NULL;
    if (n > 0 && !v) return -1;
    for (int i = 0; i < n; i++) {
        size_t len = strlen(src[i]) + 1;
        v[i] = (char *)malloc(len);
        if (!v[i]) {
            strv_free(v, i);
            return -1;
        }
        memcpy(v[i], src[i], len);
    }
    strv_free(*dst, *ndst);
    *dst = v;
    *ndst = n;
    return 0;
}

/* Copies the valid paths of a JSON array. */
static int copy_paths(const hs_json *arr, char ***dst, int *ndst) {
    const char *tmp[HS_AGENT_MAX_PATHS];
    int n = 0;
    if (arr && arr->type == HS_JARRAY) {
        for (const hs_json *c = arr->child; c && n < HS_AGENT_MAX_PATHS; c = c->next) {
            if (c->type == HS_JSTRING && hs_agent_valid_path(c->v.s)) tmp[n++] = c->v.s;
        }
    }
    return hs_agent_strv_set(dst, ndst, tmp, n);
}

int hs_agent_state_parse(const char *text, size_t n, hs_agent_state *s) {
    hs_agent_state_init(s);
    hs_json_doc *doc = hs_json_parse(text, n, NULL);
    if (!doc) return -1;
    const hs_json *o = hs_json_root(doc);
    int rc = -1;
    if (o->type != HS_JOBJECT) goto out;
    const hs_json *w = hs_json_get(o, "watch");
    if (w && w->type == HS_JOBJECT) {
        int64_t v;
        s->watching = 1;
        if (copy_paths(hs_json_get(w, "folders"), &s->folders, &s->nfolders) ||
            copy_paths(hs_json_get(w, "exclusions"), &s->exclusions, &s->nexclusions))
            goto out;
        if (hs_json_int(w, "max_file_size", &v) && v >= 0) s->max_file_size = (uint64_t)v;
        if (hs_json_int(w, "settle_ms", &v) && v >= 0 && v <= 600000) s->settle_ms = (uint32_t)v;
        s->auto_quarantine = opt_bool(w, "auto_quarantine", 0);
        s->behavior = opt_bool(w, "behavior", 1);
        if (s->nfolders == 0) s->watching = 0;
    }
    const hs_json *y = hs_json_get(o, "yara_dirs");
    if (y && y->type == HS_JARRAY) {
        s->yara_set = 1;
        if (copy_paths(y, &s->yara_dirs, &s->nyara)) goto out;
    }
    const hs_json *h = hs_json_get(o, "hash_files");
    if (h && h->type == HS_JARRAY) {
        s->hashes_set = 1;
        if (copy_paths(h, &s->hash_files, &s->nhashes)) goto out;
    }
    rc = 0;
out:
    hs_json_free(doc);
    if (rc) hs_agent_state_free(s);
    return rc;
}

static void put_list(hs_jw *w, const char *key, char **v, int n) {
    hs_jw_arr_begin(w, key);
    for (int i = 0; i < n; i++) hs_jw_str(w, NULL, v[i]);
    hs_jw_arr_end(w);
}

char *hs_agent_state_encode(const hs_agent_state *s) {
    hs_jw w;
    hs_jw_init(&w);
    hs_jw_obj_begin(&w);
    hs_jw_int(&w, "version", 1);
    if (s->watching) {
        hs_jw_key(&w, "watch");
        hs_jw_obj_begin(&w);
        put_list(&w, "folders", s->folders, s->nfolders);
        put_list(&w, "exclusions", s->exclusions, s->nexclusions);
        hs_jw_uint(&w, "max_file_size", s->max_file_size);
        hs_jw_uint(&w, "settle_ms", s->settle_ms);
        hs_jw_bool(&w, "auto_quarantine", s->auto_quarantine);
        hs_jw_bool(&w, "behavior", s->behavior);
        hs_jw_obj_end(&w);
    }
    if (s->yara_set) put_list(&w, "yara_dirs", s->yara_dirs, s->nyara);
    if (s->hashes_set) put_list(&w, "hash_files", s->hash_files, s->nhashes);
    hs_jw_obj_end(&w);
    if (!hs_jw_line(&w, NULL)) {
        hs_jw_free(&w);
        return NULL;
    }
    return w.buf; /* ownership passes to the caller */
}

int hs_agent_token_equal(const char *a, const char *b) {
    size_t na = strlen(a), nb = strlen(b);
    unsigned char diff = (unsigned char)(na != nb);
    size_t n = na < nb ? na : nb;
    for (size_t i = 0; i < n; i++) diff |= (unsigned char)(a[i] ^ b[i]);
    return diff == 0;
}
