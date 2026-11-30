/* The 64-byte header at the start of every quarantine vault item. */
#include <stdint.h>
#include <stdlib.h>

#include "internal.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    uint64_t n = 0;
    uint32_t mode = 0;
    hs_vault_header_check(data, size, &n, &mode);
    return 0;
}
