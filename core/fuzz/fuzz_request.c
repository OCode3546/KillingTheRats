/* Feeds arbitrary bytes to the agent's request parser and checks its promises. */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "proto.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    hs_agent_req r;
    const char *err = NULL;
    if (hs_agent_parse_request((const char *)data, size, &r, &err) == 0) {
        for (int i = 0; i < r.npaths; i++) {
            if (!hs_agent_valid_path(r.paths[i])) abort();
        }
        for (int i = 0; i < r.nexclusions; i++) {
            if (!hs_agent_valid_path(r.exclusions[i])) abort();
        }
        if (r.path && !hs_agent_valid_path(r.path)) abort();
        if (r.cmd == HS_REQ_HELLO && (!r.token || strlen(r.token) != HS_AGENT_TOKEN_HEX)) abort();
        hs_agent_req_free(&r);
    } else if (!err) {
        abort();
    }
    return 0;
}
