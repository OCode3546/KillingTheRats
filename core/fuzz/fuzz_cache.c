/* Loads arbitrary bytes as a scan cache file. */
#include <stdint.h>
#include <stdlib.h>

#include "internal.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    hs_scan_cache *c = hs_cache_new_empty();
    if (!c) return 0;
    if (hs_cache_load_buffer(c, data, size) != 0 && hs_cache_count(c) != 0) abort();
    unsigned char sha[32];
    hs_cache_lookup(c, "/x", 1, 2, 3, sha);
    hs_cache_close(c);
    return 0;
}
