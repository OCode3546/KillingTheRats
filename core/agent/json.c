/* json.c — see json.h. */
#include "json.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ------------------------------------------------------------ arena ------ */

typedef struct block {
    struct block *next;
    size_t        used;
    size_t        cap;
    /* data follows; aligned for hs_json */
} block;

struct hs_json_doc {
    block   *blocks;
    hs_json *root;
    size_t   nodes;
};

#define ALIGN 16u
#define BLOCK_MIN 4096u

static void *arena_alloc(hs_json_doc *d, size_t n) {
    n = (n + ALIGN - 1) & ~(size_t)(ALIGN - 1);
    block *b = d->blocks;
    if (!b || b->cap - b->used < n) {
        size_t cap = n > BLOCK_MIN ? n : BLOCK_MIN;
        size_t hdr = (sizeof(block) + ALIGN - 1) & ~(size_t)(ALIGN - 1);
        block *nb = (block *)malloc(hdr + cap);
        if (!nb) return NULL;
        nb->next = d->blocks;
        nb->used = 0;
        nb->cap = cap;
        d->blocks = nb;
        b = nb;
    }
    size_t hdr = (sizeof(block) + ALIGN - 1) & ~(size_t)(ALIGN - 1);
    void *p = (char *)b + hdr + b->used;
    b->used += n;
    return p;
}

void hs_json_free(hs_json_doc *d) {
    if (!d) return;
    block *b = d->blocks;
    while (b) {
        block *n = b->next;
        free(b);
        b = n;
    }
    free(d);
}

const hs_json *hs_json_root(const hs_json_doc *d) { return d ? d->root : NULL; }

/* ------------------------------------------------------------ utf-8 ------ */

int hs_utf8_valid(const char *str, size_t n) {
    const unsigned char *s = (const unsigned char *)str;
    size_t i = 0;
    while (i < n) {
        unsigned c = s[i];
        if (c == 0) return 0;
        if (c < 0x80) {
            i++;
            continue;
        }
        size_t need;
        unsigned min;
        unsigned cp;
        if ((c & 0xE0) == 0xC0) {
            need = 1, min = 0x80, cp = c & 0x1F;
        } else if ((c & 0xF0) == 0xE0) {
            need = 2, min = 0x800, cp = c & 0x0F;
        } else if ((c & 0xF8) == 0xF0) {
            need = 3, min = 0x10000, cp = c & 0x07;
        } else {
            return 0;
        }
        if (n - i <= need) return 0;
        for (size_t k = 1; k <= need; k++) {
            if ((s[i + k] & 0xC0) != 0x80) return 0;
            cp = (cp << 6) | (s[i + k] & 0x3F);
        }
        if (cp < min || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF)) return 0;
        i += need + 1;
    }
    return 1;
}

/* ------------------------------------------------------------ parser ----- */

typedef struct {
    const char  *p;
    const char  *end;
    hs_json_doc *doc;
    const char  *err;
} parser;

static void ws(parser *ps) {
    while (ps->p < ps->end && (*ps->p == ' ' || *ps->p == '\t' || *ps->p == '\n' || *ps->p == '\r')) ps->p++;
}

static hs_json *new_node(parser *ps, hs_json_type t) {
    if (++ps->doc->nodes > HS_JSON_MAX_NODES) {
        ps->err = "too many values";
        return NULL;
    }
    hs_json *j = (hs_json *)arena_alloc(ps->doc, sizeof *j);
    if (!j) {
        ps->err = "out of memory";
        return NULL;
    }
    memset(j, 0, sizeof *j);
    j->type = t;
    return j;
}

static int hexval(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

static int read_hex4(parser *ps, unsigned *out) {
    if (ps->end - ps->p < 4) return 0;
    unsigned v = 0;
    for (int i = 0; i < 4; i++) {
        int h = hexval(ps->p[i]);
        if (h < 0) return 0;
        v = (v << 4) | (unsigned)h;
    }
    ps->p += 4;
    *out = v;
    return 1;
}

static size_t put_utf8(char *o, unsigned cp) {
    if (cp < 0x80) {
        o[0] = (char)cp;
        return 1;
    }
    if (cp < 0x800) {
        o[0] = (char)(0xC0 | (cp >> 6));
        o[1] = (char)(0x80 | (cp & 0x3F));
        return 2;
    }
    if (cp < 0x10000) {
        o[0] = (char)(0xE0 | (cp >> 12));
        o[1] = (char)(0x80 | ((cp >> 6) & 0x3F));
        o[2] = (char)(0x80 | (cp & 0x3F));
        return 3;
    }
    o[0] = (char)(0xF0 | (cp >> 18));
    o[1] = (char)(0x80 | ((cp >> 12) & 0x3F));
    o[2] = (char)(0x80 | ((cp >> 6) & 0x3F));
    o[3] = (char)(0x80 | (cp & 0x3F));
    return 4;
}

/* Called with ps->p after the opening quote. */
static const char *parse_string(parser *ps, size_t *out_len) {
    /* Find the closing quote to size the buffer (decoded text is never longer). */
    const char *q = ps->p;
    while (q < ps->end && *q != '"') {
        if (*q == '\\') q++;
        q++;
    }
    if (q >= ps->end) {
        ps->err = "unterminated string";
        return NULL;
    }
    size_t raw = (size_t)(q - ps->p);
    char *out = (char *)arena_alloc(ps->doc, raw + 1);
    if (!out) {
        ps->err = "out of memory";
        return NULL;
    }
    size_t n = 0;
    while (ps->p < q) {
        unsigned char c = (unsigned char)*ps->p;
        if (c < 0x20) {
            ps->err = "control character in string";
            return NULL;
        }
        if (c != '\\') {
            out[n++] = (char)c;
            ps->p++;
            continue;
        }
        ps->p++;
        if (ps->p >= q) {
            ps->err = "bad escape";
            return NULL;
        }
        char e = *ps->p++;
        switch (e) {
        case '"': out[n++] = '"'; break;
        case '\\': out[n++] = '\\'; break;
        case '/': out[n++] = '/'; break;
        case 'b': out[n++] = '\b'; break;
        case 'f': out[n++] = '\f'; break;
        case 'n': out[n++] = '\n'; break;
        case 'r': out[n++] = '\r'; break;
        case 't': out[n++] = '\t'; break;
        case 'u': {
            unsigned cp;
            if (!read_hex4(ps, &cp)) {
                ps->err = "bad \\u escape";
                return NULL;
            }
            if (cp >= 0xD800 && cp <= 0xDBFF) {
                unsigned lo;
                if (q - ps->p < 6 || ps->p[0] != '\\' || ps->p[1] != 'u') {
                    ps->err = "lone surrogate";
                    return NULL;
                }
                ps->p += 2;
                if (!read_hex4(ps, &lo) || lo < 0xDC00 || lo > 0xDFFF) {
                    ps->err = "lone surrogate";
                    return NULL;
                }
                cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00);
            } else if (cp >= 0xDC00 && cp <= 0xDFFF) {
                ps->err = "lone surrogate";
                return NULL;
            }
            if (cp == 0) {
                ps->err = "NUL in string";
                return NULL;
            }
            /* \uXXXX is 6 bytes of input and at most 3 of output; a pair is 12 → 4. */
            n += put_utf8(out + n, cp);
            break;
        }
        default:
            ps->err = "bad escape";
            return NULL;
        }
    }
    out[n] = '\0';
    if (!hs_utf8_valid(out, n)) {
        ps->err = "invalid UTF-8";
        return NULL;
    }
    ps->p = q + 1;
    *out_len = n;
    return out;
}

static hs_json *parse_value(parser *ps, int depth);

static hs_json *parse_number(parser *ps) {
    const char *s = ps->p;
    const char *p = s;
    int is_int = 1;
    if (p < ps->end && *p == '-') p++;
    if (p >= ps->end) goto bad;
    if (*p == '0') {
        p++;
    } else if (*p >= '1' && *p <= '9') {
        while (p < ps->end && *p >= '0' && *p <= '9') p++;
    } else {
        goto bad;
    }
    if (p < ps->end && *p == '.') {
        is_int = 0;
        p++;
        if (p >= ps->end || *p < '0' || *p > '9') goto bad;
        while (p < ps->end && *p >= '0' && *p <= '9') p++;
    }
    if (p < ps->end && (*p == 'e' || *p == 'E')) {
        is_int = 0;
        p++;
        if (p < ps->end && (*p == '+' || *p == '-')) p++;
        if (p >= ps->end || *p < '0' || *p > '9') goto bad;
        while (p < ps->end && *p >= '0' && *p <= '9') p++;
    }
    size_t len = (size_t)(p - s);
    if (len >= 64) goto bad;
    char tmp[64];
    memcpy(tmp, s, len);
    tmp[len] = '\0';
    ps->p = p;
    if (is_int) {
        /* Parse by hand to detect overflow without errno. */
        const char *t = tmp;
        int neg = 0;
        if (*t == '-') neg = 1, t++;
        uint64_t v = 0;
        int overflow = 0;
        for (; *t; t++) {
            unsigned dgt = (unsigned)(*t - '0');
            if (v > (UINT64_MAX - dgt) / 10) {
                overflow = 1;
                break;
            }
            v = v * 10 + dgt;
        }
        uint64_t lim = neg ? (uint64_t)INT64_MAX + 1u : (uint64_t)INT64_MAX;
        if (!overflow && v <= lim) {
            hs_json *j = new_node(ps, HS_JINT);
            if (j) j->v.i = neg ? (v == (uint64_t)INT64_MAX + 1u ? INT64_MIN : -(int64_t)v) : (int64_t)v;
            return j;
        }
    }
    hs_json *j = new_node(ps, HS_JDOUBLE);
    if (j) {
        j->v.d = strtod(tmp, NULL);
        if (!isfinite(j->v.d)) {
            ps->err = "number out of range";
            return NULL;
        }
    }
    return j;
bad:
    ps->err = "bad number";
    return NULL;
}

static int match(parser *ps, const char *lit) {
    size_t n = strlen(lit);
    if ((size_t)(ps->end - ps->p) < n || memcmp(ps->p, lit, n) != 0) return 0;
    ps->p += n;
    return 1;
}

static hs_json *parse_container(parser *ps, int depth, int is_obj) {
    hs_json *j = new_node(ps, is_obj ? HS_JOBJECT : HS_JARRAY);
    if (!j) return NULL;
    ps->p++; /* { or [ */
    ws(ps);
    char close = is_obj ? '}' : ']';
    if (ps->p < ps->end && *ps->p == close) {
        ps->p++;
        return j;
    }
    hs_json **tail = &j->child;
    for (;;) {
        const char *key = NULL;
        if (is_obj) {
            ws(ps);
            if (ps->p >= ps->end || *ps->p != '"') {
                ps->err = "expected member name";
                return NULL;
            }
            ps->p++;
            size_t kl;
            key = parse_string(ps, &kl);
            if (!key) return NULL;
            ws(ps);
            if (ps->p >= ps->end || *ps->p != ':') {
                ps->err = "expected ':'";
                return NULL;
            }
            ps->p++;
        }
        hs_json *v = parse_value(ps, depth + 1);
        if (!v) return NULL;
        v->key = key;
        *tail = v;
        tail = &v->next;
        j->len++;
        ws(ps);
        if (ps->p >= ps->end) {
            ps->err = "unexpected end";
            return NULL;
        }
        if (*ps->p == ',') {
            ps->p++;
            continue;
        }
        if (*ps->p == close) {
            ps->p++;
            return j;
        }
        ps->err = is_obj ? "expected ',' or '}'" : "expected ',' or ']'";
        return NULL;
    }
}

static hs_json *parse_value(parser *ps, int depth) {
    if (depth > HS_JSON_MAX_DEPTH) {
        ps->err = "nested too deeply";
        return NULL;
    }
    ws(ps);
    if (ps->p >= ps->end) {
        ps->err = "unexpected end";
        return NULL;
    }
    switch (*ps->p) {
    case '{': return parse_container(ps, depth, 1);
    case '[': return parse_container(ps, depth, 0);
    case '"': {
        ps->p++;
        size_t n;
        const char *s = parse_string(ps, &n);
        if (!s) return NULL;
        hs_json *j = new_node(ps, HS_JSTRING);
        if (j) {
            j->v.s = s;
            j->len = n;
        }
        return j;
    }
    case 't':
    case 'f': {
        int val = *ps->p == 't';
        if (!match(ps, val ? "true" : "false")) break;
        hs_json *j = new_node(ps, HS_JBOOL);
        if (j) j->v.b = val;
        return j;
    }
    case 'n':
        if (!match(ps, "null")) break;
        return new_node(ps, HS_JNULL);
    default:
        if (*ps->p == '-' || (*ps->p >= '0' && *ps->p <= '9')) return parse_number(ps);
        break;
    }
    ps->err = "unexpected character";
    return NULL;
}

hs_json_doc *hs_json_parse(const char *text, size_t n, const char **err) {
    if (err) *err = NULL;
    if (!text) {
        if (err) *err = "no input";
        return NULL;
    }
    hs_json_doc *d = (hs_json_doc *)calloc(1, sizeof *d);
    if (!d) {
        if (err) *err = "out of memory";
        return NULL;
    }
    parser ps = { text, text + n, d, NULL };
    d->root = parse_value(&ps, 0);
    if (d->root) {
        ws(&ps);
        if (ps.p != ps.end) {
            ps.err = "trailing characters";
            d->root = NULL;
        }
    }
    if (!d->root) {
        if (err) *err = ps.err ? ps.err : "parse error";
        hs_json_free(d);
        return NULL;
    }
    return d;
}

/* ------------------------------------------------------------ lookups ---- */

const hs_json *hs_json_get(const hs_json *obj, const char *key) {
    if (!obj || obj->type != HS_JOBJECT || !key) return NULL;
    const hs_json *found = NULL;
    for (const hs_json *c = obj->child; c; c = c->next) {
        if (strcmp(c->key, key) == 0) found = c; /* last duplicate wins, like most parsers */
    }
    return found;
}

const char *hs_json_str(const hs_json *obj, const char *key) {
    const hs_json *j = hs_json_get(obj, key);
    return j && j->type == HS_JSTRING ? j->v.s : NULL;
}

int hs_json_int(const hs_json *obj, const char *key, int64_t *out) {
    const hs_json *j = hs_json_get(obj, key);
    if (!j) return 0;
    if (j->type == HS_JINT) {
        *out = j->v.i;
        return 1;
    }
    if (j->type == HS_JDOUBLE && j->v.d == floor(j->v.d) && j->v.d >= -9.2e18 && j->v.d <= 9.2e18) {
        *out = (int64_t)j->v.d;
        return 1;
    }
    return 0;
}

int hs_json_bool(const hs_json *obj, const char *key, int *out) {
    const hs_json *j = hs_json_get(obj, key);
    if (!j || j->type != HS_JBOOL) return 0;
    *out = j->v.b;
    return 1;
}

/* ------------------------------------------------------------ writer ----- */

void hs_jw_init(hs_jw *w) { memset(w, 0, sizeof *w); }

void hs_jw_free(hs_jw *w) {
    free(w->buf);
    memset(w, 0, sizeof *w);
}

static void put(hs_jw *w, const char *s, size_t n) {
    if (w->oom) return;
    if (w->len + n + 2 > w->cap) {
        size_t cap = w->cap ? w->cap : 256;
        while (cap < w->len + n + 2) cap *= 2;
        char *nb = (char *)realloc(w->buf, cap);
        if (!nb) {
            w->oom = 1;
            return;
        }
        w->buf = nb;
        w->cap = cap;
    }
    memcpy(w->buf + w->len, s, n);
    w->len += n;
    w->buf[w->len] = '\0';
}

static void puts_(hs_jw *w, const char *s) { put(w, s, strlen(s)); }

static void put_escaped(hs_jw *w, const char *s) {
    put(w, "\"", 1);
    const unsigned char *p = (const unsigned char *)s;
    const unsigned char *run = p;
    for (; *p; p++) {
        const char *rep = NULL;
        char tmp[8];
        switch (*p) {
        case '"': rep = "\\\""; break;
        case '\\': rep = "\\\\"; break;
        case '\n': rep = "\\n"; break;
        case '\r': rep = "\\r"; break;
        case '\t': rep = "\\t"; break;
        default:
            if (*p < 0x20) {
                snprintf(tmp, sizeof tmp, "\\u%04x", *p);
                rep = tmp;
            }
        }
        if (rep) {
            put(w, (const char *)run, (size_t)(p - run));
            puts_(w, rep);
            run = p + 1;
        }
    }
    put(w, (const char *)run, (size_t)(p - run));
    put(w, "\"", 1);
}

static void sep(hs_jw *w, const char *key) {
    uint64_t bit = (uint64_t)1 << (w->depth & 63);
    if (w->need_comma & bit) put(w, ",", 1);
    w->need_comma |= bit;
    if (key) {
        put_escaped(w, key);
        put(w, ":", 1);
    }
}

static void open_(hs_jw *w, const char *key, const char *ch) {
    if (w->depth > 0) sep(w, key);
    put(w, ch, 1);
    w->depth++;
    w->need_comma &= ~((uint64_t)1 << (w->depth & 63));
}

static void close_(hs_jw *w, const char *ch) {
    w->need_comma &= ~((uint64_t)1 << (w->depth & 63));
    w->depth--;
    put(w, ch, 1);
}

void hs_jw_obj_begin(hs_jw *w) { open_(w, NULL, "{"); }
void hs_jw_obj_end(hs_jw *w) { close_(w, "}"); }
void hs_jw_arr_begin(hs_jw *w, const char *key) { open_(w, key, "["); }
void hs_jw_arr_end(hs_jw *w) { close_(w, "]"); }

void hs_jw_key(hs_jw *w, const char *key) {
    /* The next obj_begin writes the separator; emit key now and suppress it. */
    sep(w, key);
    w->need_comma &= ~((uint64_t)1 << (w->depth & 63));
}

void hs_jw_str(hs_jw *w, const char *key, const char *s) {
    sep(w, key);
    if (s) {
        put_escaped(w, s);
    } else {
        puts_(w, "null");
    }
}

void hs_jw_int(hs_jw *w, const char *key, int64_t v) {
    char tmp[32];
    snprintf(tmp, sizeof tmp, "%lld", (long long)v);
    sep(w, key);
    puts_(w, tmp);
}

void hs_jw_uint(hs_jw *w, const char *key, uint64_t v) {
    char tmp[32];
    snprintf(tmp, sizeof tmp, "%llu", (unsigned long long)v);
    sep(w, key);
    puts_(w, tmp);
}

void hs_jw_bool(hs_jw *w, const char *key, int v) {
    sep(w, key);
    puts_(w, v ? "true" : "false");
}

const char *hs_jw_line(hs_jw *w, size_t *len) {
    put(w, "\n", 1);
    if (w->oom) return NULL;
    if (len) *len = w->len;
    return w->buf;
}
