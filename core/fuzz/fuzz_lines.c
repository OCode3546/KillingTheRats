/* Line parsers: rule MANIFEST.sha256 lines and SHA-256 hash-list lines. */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    unsigned char sha[32];
    const char *name = NULL;
    size_t len = 0;
    int r = hs_manifest_parse_line((const char *)data, size, sha, &name, &len);
    if (r == 1) {
        if (name < (const char *)data || name + len > (const char *)data + size || len == 0) abort();
        if (name[0] == '/' || name[0] == '\\') abort();
    }
    char *line = (char *)malloc(size + 1);
    if (!line) return 0;
    memcpy(line, data, size);
    line[size] = '\0';
    hs_parse_hash_line(line, sha);
    free(line);
    return 0;
}
