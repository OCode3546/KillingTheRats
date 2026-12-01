/* proto.h — hs-agent wire protocol: request parsing, validation and the
 * persisted agent state. Kept free of sockets and threads so it can be unit
 * tested and fuzzed on its own.
 *
 * Every message is one JSON object on one line (UTF-8, '\n' terminated).
 *
 *   client → agent   {"id":7,"cmd":"scan","paths":["/Users/me/Downloads"],...}
 *   agent  → client  {"id":7,"ok":true,...}            reply to request 7
 *                    {"id":7,"ok":false,"status":8,"error":"not found"}
 *                    {"evt":"scan","scan":7,"type":"threat",...}   events
 *
 * The first request on a connection must be {"cmd":"hello","token":"…"} with
 * the token from agent.json; anything else closes the connection. */
#ifndef HS_AGENT_PROTO_H
#define HS_AGENT_PROTO_H

#include <stdint.h>

#include "json.h"

#define HS_AGENT_PROTOCOL   1
#define HS_AGENT_MAX_LINE   (1u << 20) /* 1 MiB per message */
#define HS_AGENT_MAX_PATHS  1024
#define HS_AGENT_MAX_PATH   4096
#define HS_AGENT_TOKEN_HEX  64

typedef enum {
    HS_REQ_HELLO = 1,
    HS_REQ_PING,
    HS_REQ_INIT,        /* load signatures if not loaded yet; replies with info */
    HS_REQ_INFO,
    HS_REQ_RELOAD,
    HS_REQ_SCAN,        /* paths, exclusions, max_file_size, recursive, low_priority, use_cache */
    HS_REQ_CANCEL,      /* cancels every scan requested so far */
    HS_REQ_PAUSE,       /* paused: true/false — running scans wait between files */
    HS_REQ_WATCH_START, /* paths (folders), exclusions, max_file_size, settle_ms, auto_quarantine, behavior */
    HS_REQ_WATCH_STOP,
    HS_REQ_SET_YARA,    /* paths (rule folders) */
    HS_REQ_SET_HASHES,  /* paths (list files) */
    HS_REQ_QUARANTINE,  /* path */
    HS_REQ_RESTORE,     /* name, path (destination) */
    HS_REQ_VAULT_DELETE,/* name */
    HS_REQ_SHA256,      /* path */
    HS_REQ_CACHE_CLEAR,
    HS_REQ_SHUTDOWN
} hs_req_cmd;

typedef struct {
    hs_json_doc  *doc;          /* strings below point into it */
    int64_t       id;
    int           cmd;          /* hs_req_cmd */
    const char   *token;
    const char  **paths;        /* NULL-terminated; malloc'd array */
    int           npaths;
    const char  **exclusions;   /* NULL-terminated; malloc'd array */
    int           nexclusions;
    uint64_t      max_file_size;
    int           recursive;    /* default 1 */
    int           low_priority; /* default 0 */
    int           use_cache;    /* default 1 */
    int           threads;      /* 0 = automatic */
    uint32_t      settle_ms;    /* 0 = core default */
    int           auto_quarantine;
    int           behavior;     /* ransomware behavior detection; default 1 */
    int           paused;
    const char   *path;
    const char   *name;
} hs_agent_req;

/* 1 if `p` is an acceptable absolute path: valid UTF-8 (checked by the JSON
 * reader), no control characters, no "." or ".." components, at most
 * HS_AGENT_MAX_PATH bytes. POSIX: starts with '/'. Windows: "C:\..." or a
 * UNC path "\\server\share\...". */
int hs_agent_valid_path(const char *p);

/* Parses and validates one request line. Returns 0, or -1 with a static
 * message in *err (out->id is still set when it could be read). */
int  hs_agent_parse_request(const char *line, size_t n, hs_agent_req *out, const char **err);
void hs_agent_req_free(hs_agent_req *r);

/* What the agent restores after a restart (agent-state.json). */
typedef struct {
    int       watching;
    char    **folders;
    int       nfolders;
    char    **exclusions;
    int       nexclusions;
    uint64_t  max_file_size;
    uint32_t  settle_ms;
    int       auto_quarantine;
    int       behavior;   /* default 1 */
    int       yara_set;   /* yara_dirs is meaningful (an empty list means "off") */
    char    **yara_dirs;
    int       nyara;
    int       hashes_set;
    char    **hash_files;
    int       nhashes;
} hs_agent_state;

void  hs_agent_state_init(hs_agent_state *s);
void  hs_agent_state_free(hs_agent_state *s);
/* Parses agent-state.json; invalid paths are dropped. 0 ok, -1 on error. */
int   hs_agent_state_parse(const char *text, size_t n, hs_agent_state *out);
/* malloc'd JSON text (one line), NULL if out of memory. */
char *hs_agent_state_encode(const hs_agent_state *s);
/* Replaces a list (deep copy). 0 ok, -1 out of memory. */
int   hs_agent_strv_set(char ***dst, int *ndst, const char *const *src, int n);

/* Constant-time comparison of two NUL-terminated tokens. */
int hs_agent_token_equal(const char *a, const char *b);

#endif
