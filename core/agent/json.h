/* json.h — a small, strict JSON reader and writer for the agent protocol.
 *
 * The reader builds a tree in one arena allocation per document. It rejects
 * invalid UTF-8, control characters in strings, lone surrogates, trailing
 * garbage, nesting deeper than HS_JSON_MAX_DEPTH and documents with more than
 * HS_JSON_MAX_NODES values, so a hostile peer can't make it allocate much.
 * Numbers are kept as int64 when they are integers, as double otherwise. */
#ifndef HS_JSON_H
#define HS_JSON_H

#include <stddef.h>
#include <stdint.h>

#define HS_JSON_MAX_DEPTH 32
#define HS_JSON_MAX_NODES 100000

typedef enum { HS_JNULL, HS_JBOOL, HS_JINT, HS_JDOUBLE, HS_JSTRING, HS_JARRAY, HS_JOBJECT } hs_json_type;

typedef struct hs_json hs_json;
struct hs_json {
    hs_json_type type;
    const char  *key;   /* member name inside an object, else NULL */
    hs_json     *next;  /* next sibling */
    hs_json     *child; /* first element / member */
    size_t       len;   /* string bytes (strings may contain \0 only if escaped: rejected) or child count */
    union {
        int         b;
        int64_t     i;
        double      d;
        const char *s;
    } v;
};

typedef struct hs_json_doc hs_json_doc;

/* Parses `n` bytes. Returns NULL on error and, if err is non-NULL, a static
 * message. Free with hs_json_free(). */
hs_json_doc   *hs_json_parse(const char *text, size_t n, const char **err);
const hs_json *hs_json_root(const hs_json_doc *doc);
void           hs_json_free(hs_json_doc *doc);

/* Lookups return NULL when the member is missing or has another type. */
const hs_json *hs_json_get(const hs_json *obj, const char *key);
const char    *hs_json_str(const hs_json *obj, const char *key);
/* 1 and *out set if `key` holds an integer (or a double with no fraction in range). */
int            hs_json_int(const hs_json *obj, const char *key, int64_t *out);
/* 1 and *out set if `key` holds true/false. */
int            hs_json_bool(const hs_json *obj, const char *key, int *out);

/* --- writer ------------------------------------------------------------- */
typedef struct {
    char  *buf;
    size_t len;
    size_t cap;
    int    oom;
    uint64_t need_comma; /* bit per depth: the next value needs a comma */
    int    depth;
} hs_jw;

void hs_jw_init(hs_jw *w);
void hs_jw_free(hs_jw *w);
void hs_jw_obj_begin(hs_jw *w);
void hs_jw_obj_end(hs_jw *w);
void hs_jw_arr_begin(hs_jw *w, const char *key);
void hs_jw_arr_end(hs_jw *w);
void hs_jw_key(hs_jw *w, const char *key);           /* for a nested object value */
void hs_jw_str(hs_jw *w, const char *key, const char *s); /* key NULL inside arrays; s NULL writes null */
void hs_jw_int(hs_jw *w, const char *key, int64_t v);
void hs_jw_uint(hs_jw *w, const char *key, uint64_t v);
void hs_jw_bool(hs_jw *w, const char *key, int v);
/* Appends '\n' and returns the text (owned by w), or NULL if out of memory. */
const char *hs_jw_line(hs_jw *w, size_t *len);

/* 1 if s[0..n) is valid UTF-8 without overlongs, surrogates or NULs. */
int hs_utf8_valid(const char *s, size_t n);

#endif
