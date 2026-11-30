/* Parses arbitrary bytes as JSON; whatever parses must survive a write/re-read. */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "json.h"

static void rewrite(hs_jw *w, const hs_json *j, const char *key) {
    switch (j->type) {
    case HS_JNULL: hs_jw_str(w, key, NULL); break;
    case HS_JBOOL: hs_jw_bool(w, key, j->v.b); break;
    case HS_JINT: hs_jw_int(w, key, j->v.i); break;
    case HS_JDOUBLE: hs_jw_int(w, key, (int64_t)(j->v.d > 9e18 ? 0 : j->v.d < -9e18 ? 0 : j->v.d)); break;
    case HS_JSTRING: hs_jw_str(w, key, j->v.s); break;
    case HS_JARRAY:
        hs_jw_arr_begin(w, key);
        for (const hs_json *c = j->child; c; c = c->next) rewrite(w, c, NULL);
        hs_jw_arr_end(w);
        break;
    case HS_JOBJECT:
        if (key) hs_jw_key(w, key);
        hs_jw_obj_begin(w);
        for (const hs_json *c = j->child; c; c = c->next) rewrite(w, c, c->key);
        hs_jw_obj_end(w);
        break;
    }
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    hs_json_doc *d = hs_json_parse((const char *)data, size, NULL);
    if (!d) return 0;
    const hs_json *root = hs_json_root(d);
    if (root->type == HS_JOBJECT || root->type == HS_JARRAY) {
        hs_jw w;
        hs_jw_init(&w);
        rewrite(&w, root, NULL);
        size_t n;
        const char *line = hs_jw_line(&w, &n);
        if (line) {
            const char *err = NULL;
            hs_json_doc *again = hs_json_parse(line, n - 1, &err);
            if (!again) abort(); /* the writer produced something the reader rejects */
            hs_json_free(again);
        }
        hs_jw_free(&w);
    }
    hs_json_free(d);
    return 0;
}
