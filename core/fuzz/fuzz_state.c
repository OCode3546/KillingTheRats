/* agent-state.json: parse, encode, parse again; the result must be stable. */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "proto.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    hs_agent_state s;
    if (hs_agent_state_parse((const char *)data, size, &s) != 0) return 0;
    char *text = hs_agent_state_encode(&s);
    if (text) {
        hs_agent_state t;
        if (hs_agent_state_parse(text, strlen(text), &t) != 0) abort();
        if (t.nfolders != s.nfolders || t.nyara != s.nyara || t.nhashes != s.nhashes) abort();
        hs_agent_state_free(&t);
        free(text);
    }
    hs_agent_state_free(&s);
    return 0;
}
