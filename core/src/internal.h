/* internal.h — shared between hs_core translation units, not public. */
#ifndef HS_INTERNAL_H
#define HS_INTERNAL_H

#include <clamav.h>

#include "hs_core.h"
#include "platform/atomic.h"
#include "platform/platform.h"

#define HS_DEFAULT_MAX_FILESIZE  (100ull * 1024 * 1024)   /* ClamAV default */
#define HS_DEFAULT_MAX_SCANSIZE  (400ull * 1024 * 1024)
#define HS_DEFAULT_MAX_RECURSION 17

typedef struct hs_hashlist hs_hashlist;

struct hs_engine {
    hs_rwlock         lock;   /* read: scanning; write: swapping `cl`, `yara` or `hashes` */
    struct cl_engine *cl;
    char             *db_dir;
    unsigned int      signatures;
    uint64_t          db_version_num;
    uint64_t          db_time;
    char              db_version[32];
    hs_atomic_int     cancel;
    hs_atomic_int     paused;
    void             *yara;   /* YR_RULES*, NULL if none (layers.c) */
    uint32_t          yara_rules;
    uint64_t          yara_fp; /* fingerprint of the rule files' contents */
    hs_hashlist      *hashes; /* NULL if none (layers.c) */
    uint64_t          hash_fp;
};

/* Identifies the signatures + rules + hash lists in use (scan cache key). */
uint64_t hs_engine_fingerprint(hs_engine *e);

char *hs_strdup(const char *s);

/* What a scan found. */
typedef struct {
    char name[256];
    int  source;   /* hs_detection_source */
    int  severity; /* hs_severity */
} hs_hit;

/* Scans an open file with the engine under its read lock: ClamAV first, then
 * the hash lists and YARA rules if ClamAV found nothing. On CL_VIRUS `hit` is
 * filled (names are copied: a reload may free the engine's strings once the
 * lock is released). `size` is the file size, used to skip the extra layers
 * for very large files. */
cl_error_t hs_scan_fd(hs_engine *e, int fd, const char *path, uint64_t size, hs_hit *hit);

/* layers.c: runs the hash lists and YARA on a file ClamAV found clean.
 * Caller holds the engine's read lock. Returns 1 and fills `hit` on a match. */
int  hs_layers_scan(hs_engine *e, int fd, uint64_t size, hs_hit *hit);
void hs_layers_free(hs_engine *e);
void hs_layers_global_init(void); /* once per process, from hs_engine_create */

/* Streaming SHA-256 (hash.c). */
void *hs_sha256_begin(void);                                   /* NULL on failure */
int   hs_sha256_update(void *ctx, const void *data, size_t n); /* 0 ok */
int   hs_sha256_end(void *ctx, unsigned char out[32]);         /* 0 ok; frees ctx */
void  hs_sha256_abort(void *ctx);
void  hs_hex32(const unsigned char md[32], char out[65]);
/* SHA-256 of an open file from offset 0 (pread). 0 ok. */
int   hs_sha256_fd(int fd, unsigned char out[32]);

/* --- parsers exposed for tests and fuzzing ------------------------------ */
/* layers.c: first run of exactly 64 hex digits on a hash-list line. */
int  hs_parse_hash_line(const char *line, unsigned char out[32]);
/* quarantine.c: 1 = valid vault header, 0 = no magic (legacy item). */
int  hs_vault_header_check(const unsigned char *in, size_t n, uint64_t *size, uint32_t *mode);
/* layers.c: one MANIFEST.sha256 line → 1 and fields, 0 for blank/comment, -1 malformed.
 * `name` points into `line`; *name_len excludes the line ending. */
int  hs_manifest_parse_line(const char *line, size_t n, unsigned char sha[32], const char **name, size_t *name_len);
/* cache.c: loads a serialised cache into `c` (cleared first). 0 ok, -1 malformed (c left empty). */
int  hs_cache_load_buffer(hs_scan_cache *c, const unsigned char *buf, size_t n);
hs_scan_cache *hs_cache_new_empty(void);
/* cache.c: lookup/store used by scan.c. */
int  hs_cache_lookup(hs_scan_cache *c, const char *path, uint64_t size, uint64_t mtime, uint64_t fp,
                     unsigned char sha_out[32]);
void hs_cache_put(hs_scan_cache *c, const char *path, uint64_t size, uint64_t mtime, uint64_t fp,
                  const unsigned char sha[32]);

/* --- ransomware behavior detection (behavior.c, Phase 11) --------------- */
enum { HS_BH_NONE = 0, HS_BH_ENCRYPTED, HS_BH_RANSOM_EXT, HS_BH_NOTE };
typedef struct hs_behavior hs_behavior;

/* What a changed file looks like. `fd` may be -1 (name checks only). */
int     hs_behavior_classify(const char *path, int fd, uint64_t size);
int     hs_behavior_is_ransom_ext(const char *path);
int     hs_behavior_is_ransom_note(const char *path);
int     hs_behavior_known_compressed(const unsigned char *b, size_t n);
double  hs_behavior_entropy(const unsigned char *b, size_t n); /* bits per byte */

/* Sliding-window tracker; not thread-safe (the watcher holds its lock). */
hs_behavior *hs_behavior_new(uint32_t threshold, uint32_t window_ms);
void    hs_behavior_free(hs_behavior *b);
/* Records one sighting. Returns 1 when an alert is due: *out_dir (malloc'd,
 * may be NULL on OOM) is the folder the files share, *out_count the number of
 * encrypted-looking files, *out_notes the ransom notes seen. */
int     hs_behavior_record(hs_behavior *b, const char *path, int kind, uint64_t now_ms, char **out_dir,
                           uint32_t *out_count, int *out_notes);

/* --- startup items (startup.c + platform/startup_*.c) ------------------- */
#define HS_SIG_CACHE 128

typedef struct {
    hs_startup_item *items;
    int              count;
    int              cap;
    int              oom;
    /* Signature checks by program path, for this listing only (many items
     * share rundll32.exe, /bin/sh, ...). */
    int              ncache;
    char            *cache_path[HS_SIG_CACHE];
    char            *cache_signer[HS_SIG_CACHE];
    int              cache_sig[HS_SIG_CACHE];
} hs_startup_vec;

/* Frees the signature cache (not the items). */
void hs_startup_vec_done(hs_startup_vec *v);

/* Appends an item and takes ownership of its strings (also on failure, when
 * they are freed and v->oom is set). Computes program_exists, signature,
 * flags and suspicious first; `program` is derived from `command` when NULL. */
void hs_startup_add(hs_startup_vec *v, hs_startup_item *it);
void hs_startup_item_clear(hs_startup_item *it);

/* Platform part: appends every startup item it knows. */
hs_status hs_plat_startup_collect(hs_startup_vec *v);
/* Splits a command line into its program (resolved where possible). Returns
 * a malloc'd path or NULL. */
char     *hs_plat_command_program(const char *command);
/* HS_FLAG_USER_FOLDER / HS_FLAG_TEMP_FOLDER / HS_FLAG_HIDDEN for a path. */
uint32_t  hs_plat_location_flags(const char *path);
/* 1 if `program` (any path) is a shell, script host or LOLBin. */
int       hs_plat_is_interpreter(const char *program);
hs_status hs_plat_code_signature(const char *path, int *out_status, char *signer, uint32_t signer_cap);

#if defined(__APPLE__)
/* Lists the *.plist files of one launchd folder (exposed for tests). */
void hs_startup_scan_launchd_dir(hs_startup_vec *v, const char *dir, int kind, int system_wide);
#endif

#endif
