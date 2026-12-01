/*
 * hs_core.h — public C API of the KillingTheRats scanner core.
 *
 * All strings are UTF-8. All functions are safe to call from any thread
 * unless noted. The event callback of hs_scan_path() is called synchronously
 * on the thread that called hs_scan_path(); pointers inside an hs_event are
 * only valid for the duration of the callback.
 *
 * The names in this header are frozen: packages/hs_core_ffi generates its
 * Dart bindings from it (ffigen). Add new items at the end of enums/structs.
 */
#ifndef HS_CORE_H
#define HS_CORE_H

#include <stdint.h>

#if defined(_WIN32)
#  if defined(HS_CORE_BUILDING_SHARED)
#    define HS_API __declspec(dllexport)
#  elif defined(HS_CORE_USING_SHARED)
#    define HS_API __declspec(dllimport)
#  else
#    define HS_API
#  endif
#else
#  define HS_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

typedef struct hs_engine hs_engine;

typedef enum {
    HS_OK = 0,
    HS_ERR_ARGS,
    HS_ERR_INIT,
    HS_ERR_DB,
    HS_ERR_IO,
    HS_ERR_CANCELLED,
    HS_ERR_NOMEM,
    HS_ERR_EXISTS,     /* destination already exists (restore) */
    HS_ERR_NOT_FOUND,  /* path or vault item does not exist */
    HS_ERR_VERIFY,     /* copy verification failed (quarantine) */
    HS_ERR_UNSUPPORTED /* not available on this platform (folder watching) */
} hs_status;

typedef enum {
    HS_EVT_FILE_START,
    HS_EVT_FILE_CLEAN,
    HS_EVT_THREAT,
    HS_EVT_FILE_ERROR,
    HS_EVT_PROGRESS,
    HS_EVT_DONE,
    HS_EVT_FILE_SKIPPED
} hs_event_type;

/* Reasons carried in hs_event.error_code for HS_EVT_FILE_SKIPPED. */
typedef enum {
    HS_SKIP_SYMLINK = 1,
    HS_SKIP_SPECIAL,          /* device, socket, pipe */
    HS_SKIP_CLOUD_PLACEHOLDER,
    HS_SKIP_EXCLUDED,
    HS_SKIP_TOO_LARGE,
    HS_SKIP_LOOP
} hs_skip_reason;

typedef struct {
    hs_event_type type;
    const char   *path;          /* UTF-8; current file (PROGRESS: last file started) */
    const char   *threat_name;   /* only for HS_EVT_THREAT */
    const char   *error_message; /* only for HS_EVT_FILE_ERROR / HS_EVT_DONE on failure */
    uint64_t      files_scanned;
    uint64_t      bytes_scanned;
    uint64_t      threats_found;
    uint64_t      files_skipped;
    uint64_t      errors;
    int           error_code;    /* OS errno-style code, hs_skip_reason, or hs_status for DONE */
    int           source;        /* HS_EVT_THREAT: hs_detection_source */
    int           severity;      /* HS_EVT_THREAT: hs_severity */
    uint64_t      files_cached;  /* of files_scanned: skipped because the scan cache knew them clean */
} hs_event;

/* Which detection layer reported a finding (Phase 7). */
typedef enum {
    HS_SOURCE_CLAMAV = 0,
    HS_SOURCE_YARA,
    HS_SOURCE_HASHLIST,
    HS_SOURCE_BEHAVIOR   /* real-time protection saw ransomware-like activity (Phase 11) */
} hs_detection_source;

/* THREAT: known malware. SUSPICIOUS: needs the user's judgment (YARA rules
 * with meta `severity = "suspicious"`). */
typedef enum {
    HS_SEVERITY_THREAT = 0,
    HS_SEVERITY_SUSPICIOUS
} hs_severity;

typedef void (*hs_event_cb)(const hs_event *evt, void *user);

typedef struct hs_scan_cache hs_scan_cache;

typedef struct {
    int           recursive;               /* default 1 */
    int           follow_symlinks;         /* default 0 */
    int           skip_cloud_placeholders; /* default 1: don't trigger iCloud/OneDrive downloads */
    uint64_t      max_file_size;           /* 0 = engine default */
    const char  **exclusions;              /* NULL-terminated list of path prefixes, may be NULL */
    /* Phase 10 */
    uint32_t      threads;                 /* scan threads; 0 = automatic (CPU count), 1 = calling thread only */
    int           low_priority;            /* background CPU and disk priority for the scan threads */
    hs_scan_cache *cache;                  /* skip files unchanged since a clean scan; may be NULL */
} hs_scan_opts;

/* --- library ----------------------------------------------------------- */
HS_API const char *hs_version(void);
HS_API const char *hs_status_str(hs_status s);
HS_API void        hs_scan_opts_init(hs_scan_opts *opts);

/* --- engine ------------------------------------------------------------ */
HS_API hs_status   hs_engine_create(const char *db_dir, hs_engine **out);
/* Builds a fresh engine from db_dir, then swaps it in. Thread-safe: running
 * scans and watchers keep using the old engine for the file they are on and
 * pick up the new one for the next file. Keeps the old engine on failure. */
HS_API hs_status   hs_engine_reload(hs_engine *e);
HS_API const char *hs_engine_db_version(const hs_engine *e);
HS_API uint64_t    hs_engine_db_time(const hs_engine *e);      /* unix seconds, 0 if unknown */
HS_API uint64_t    hs_engine_signature_count(const hs_engine *e);
HS_API void        hs_engine_destroy(hs_engine *e);

/* --- scanning ---------------------------------------------------------- */
/* opts may be NULL (defaults). Returns HS_OK, HS_ERR_CANCELLED, or an error
 * if the root path itself could not be scanned. Per-file problems are
 * reported as HS_EVT_FILE_ERROR events and do not stop the scan. */
HS_API hs_status   hs_scan_path(hs_engine *e, const char *path,
                                const hs_scan_opts *opts, hs_event_cb cb, void *user);
/* Thread-safe. Stops the running scan after the current file. */
HS_API void        hs_scan_cancel(hs_engine *e);
/* Thread-safe. While paused, scans on this engine wait before their next
 * file (cancel still works). Real-time protection is not paused. */
HS_API void        hs_scan_pause(hs_engine *e, int paused);

/* --- utilities --------------------------------------------------------- */
HS_API hs_status   hs_sha256_file(const char *path, char out_hex[65]);

/* Quarantine vault. Files are stored XOR-encoded under a random UUID name
 * with a header holding the original size, permissions and SHA-256, so they
 * can't run and other scanners don't pick them up. */
HS_API hs_status   hs_quarantine(const char *path, const char *vault_dir,
                                 char out_vault_name[64]);
/* Like hs_quarantine; also returns the SHA-256 (hex) of the original file.
 * out_sha256 may be NULL. Refuses symlinks and non-regular files (HS_ERR_ARGS). */
HS_API hs_status   hs_quarantine_ex(const char *path, const char *vault_dir,
                                    char out_vault_name[64], char out_sha256[65]);
/* Decodes a vault item to dest_path (which must not exist: HS_ERR_EXISTS),
 * verifies its SHA-256 (HS_ERR_VERIFY) and removes it from the vault.
 * Restores the original permissions on POSIX. */
HS_API hs_status   hs_restore(const char *vault_dir, const char *vault_name,
                              const char *dest_path);
HS_API hs_status   hs_vault_delete(const char *vault_dir, const char *vault_name);

/* --- real-time protection (folder watching) ---------------------------- */
typedef struct hs_watcher hs_watcher;

typedef enum {
    HS_WATCH_CLEAN = 0,  /* scanned, nothing found (only with report_clean) */
    HS_WATCH_THREAT,
    HS_WATCH_ERROR,      /* the file could not be scanned */
    HS_WATCH_BEHAVIOR    /* many files in `path` (a folder) were just rewritten
                          * with encrypted-looking content: possible ransomware */
} hs_watch_event_type;

/* Heap-allocated; the receiver owns it and must call hs_watch_event_free(). */
typedef struct {
    int       type;              /* hs_watch_event_type */
    char     *path;              /* UTF-8 */
    char     *threat_name;       /* THREAT */
    char     *vault_name;        /* THREAT, when auto-quarantine succeeded */
    char     *sha256;            /* THREAT, when auto-quarantine succeeded */
    char     *error_message;     /* ERROR, or THREAT when auto-quarantine failed */
    int       error_code;        /* ERROR: errno-style or libclamav code */
    int       quarantine_status; /* hs_status of auto-quarantine, -1 if not attempted */
    uint64_t  size;
    int       source;            /* THREAT: hs_detection_source */
    int       severity;          /* THREAT: hs_severity; suspicious files are never auto-quarantined */
    uint32_t  file_count;        /* BEHAVIOR: encrypted-looking files in the window */
    uint32_t  note_count;        /* BEHAVIOR: ransom notes in the window */
} hs_watch_event;

/* Called from a watcher thread. Must not block for long and must not call
 * hs_watch_stop(). */
typedef void (*hs_watch_cb)(hs_watch_event *evt, void *user);

typedef struct {
    uint32_t      settle_ms;      /* scan once the file stopped changing this long; default 2000 */
    uint32_t      threads;        /* scan threads; default 2, max 16 */
    uint64_t      max_file_size;  /* 0 = engine default */
    const char  **exclusions;     /* NULL-terminated path prefixes, may be NULL */
    const char   *quarantine_dir; /* non-NULL: quarantine threats right away */
    int           report_clean;   /* default 1: emit HS_WATCH_CLEAN events */
    int           behavior;       /* default 1: ransomware behavior detection (HS_WATCH_BEHAVIOR) */
    uint32_t      behavior_threshold; /* encrypted-looking files that trigger it; default 20, min 3 */
    uint32_t      behavior_window_ms; /* ... within this long; default 30000 */
} hs_watch_opts;

HS_API void        hs_watch_opts_init(hs_watch_opts *opts);
/* Watches `paths` (existing folders, recursively) and scans new or changed
 * files after they settle. Temporary download files (.crdownload, .part,
 * .download, ...) are ignored until renamed. npaths may be 0 (only
 * hs_watch_notify). With opts->behavior, settled files are also checked for
 * ransomware-like changes (encrypted-looking content, ransomware extensions,
 * ransom notes) and one HS_WATCH_BEHAVIOR event is raised when too many show
 * up within the window; the files themselves are not touched. Returns HS_ERR_UNSUPPORTED where the OS has no watcher
 * implementation and HS_ERR_NOT_FOUND if a folder doesn't exist. */
HS_API hs_status   hs_watch_start(hs_engine *e, const char **paths, int npaths,
                                  const hs_watch_opts *opts, hs_watch_cb cb, void *user,
                                  hs_watcher **out);
/* Treats `path` as changed, as if the OS had reported it. */
HS_API hs_status   hs_watch_notify(hs_watcher *w, const char *path);
/* Stops watching and waits for in-flight scans. No callbacks after it returns.
 * Must be called before hs_engine_destroy(). */
HS_API void        hs_watch_stop(hs_watcher *w);
HS_API void        hs_watch_event_free(hs_watch_event *evt);

/* --- extra detection layers (Phase 7) ---------------------------------- */
/* Files that ClamAV finds clean are also checked against SHA-256 hash lists
 * and YARA rules, in that order, by hs_scan_path() and the watcher. Both are
 * kept across hs_engine_reload(). Swapping them waits for files being
 * scanned right now, like a reload. */

/* 1 if this build links libyara. */
HS_API int         hs_yara_available(void);

/* Compiles every *.yar / *.yara file under `dirs` (recursively; missing
 * folders are ignored) and uses the rules from the next file on. ndirs == 0
 * removes all rules. A file that doesn't compile is skipped: *out_bad_files
 * counts them and `err` gets the first message ("file(line): message").
 * Rule meta `severity = "suspicious"` reports matches as suspicious.
 * HS_ERR_UNSUPPORTED without libyara. out_* and err may be NULL. */
HS_API hs_status   hs_engine_set_yara_rules(hs_engine *e, const char **dirs, int ndirs,
                                            uint32_t *out_rules, uint32_t *out_bad_files,
                                            char *err, uint32_t err_cap);
HS_API uint32_t    hs_engine_yara_rule_count(const hs_engine *e);

/* Loads SHA-256 lists: text files with one hash per line ('#' comments; the
 * first 64-hex-digit run on a line counts, so CSV exports work too). A match
 * is reported as "HashList.<file name without extension>". nfiles == 0
 * removes the lists. Missing files are ignored. */
HS_API hs_status   hs_engine_set_hash_lists(hs_engine *e, const char **files, int nfiles,
                                            uint64_t *out_count);
HS_API uint64_t    hs_engine_hash_count(const hs_engine *e);

/* --- startup items and code signatures (Phase 7) ----------------------- */
typedef enum {
    HS_STARTUP_LAUNCH_AGENT = 1, /* macOS ~/Library or /Library/LaunchAgents */
    HS_STARTUP_LAUNCH_DAEMON,    /* macOS /Library/LaunchDaemons */
    HS_STARTUP_LOGIN_ITEM,       /* macOS Login Items (described by the caller) */
    HS_STARTUP_RUN_KEY,          /* Windows ...\CurrentVersion\Run */
    HS_STARTUP_RUNONCE_KEY,      /* Windows ...\CurrentVersion\RunOnce */
    HS_STARTUP_FOLDER,           /* Windows Startup folder */
    HS_STARTUP_SCHEDULED_TASK    /* Windows Task Scheduler */
} hs_startup_kind;

typedef enum {
    HS_SIG_UNKNOWN = 0, /* not checked: program missing or not a file */
    HS_SIG_UNSIGNED,
    HS_SIG_ADHOC,       /* macOS ad-hoc signature: no identity behind it */
    HS_SIG_INVALID,     /* signed, but the signature doesn't verify */
    HS_SIG_SIGNED,      /* valid signature from a third-party developer */
    HS_SIG_SYSTEM       /* signed by Apple / Microsoft Windows */
} hs_signature_status;

/* Reasons in hs_startup_item.flags. */
typedef enum {
    HS_FLAG_UNSIGNED      = 1 << 0,
    HS_FLAG_ADHOC         = 1 << 1,
    HS_FLAG_BAD_SIGNATURE = 1 << 2,
    HS_FLAG_USER_FOLDER   = 1 << 3, /* program lives in a user-writable folder (home, %APPDATA%) */
    HS_FLAG_TEMP_FOLDER   = 1 << 4, /* ... in a temporary folder */
    HS_FLAG_HIDDEN        = 1 << 5, /* ... in a hidden file or folder */
    HS_FLAG_MISSING       = 1 << 6, /* the program doesn't exist */
    HS_FLAG_INTERPRETER   = 1 << 7, /* runs a shell, script host or LOLBin */
    HS_FLAG_ENCODED       = 1 << 8  /* encoded/obfuscated command line (-enc, base64 -d) */
} hs_startup_flag;

typedef struct {
    int       kind;           /* hs_startup_kind */
    int       system_wide;    /* 1: applies to all users (changing it needs admin) */
    int       enabled;        /* 0 if marked disabled (plist Disabled, StartupApproved, task off) */
    char     *name;           /* label, value name, file name or task name */
    char     *location;       /* plist file, registry key, shortcut file or task path */
    char     *program;        /* resolved executable; NULL if unknown */
    char     *command;        /* full command line; may be NULL */
    int       program_exists;
    int       signature;      /* hs_signature_status of `program` */
    char     *signer;         /* team ID / certificate name; NULL if none */
    uint32_t  flags;          /* hs_startup_flag bits */
    int       suspicious;     /* 1: worth a look (see hs_startup_list) */
} hs_startup_item;

/* Lists what starts with the computer. macOS: LaunchAgents (user and
 * /Library) and LaunchDaemons (/Library; /System is Apple's and skipped).
 * Windows: Run/RunOnce keys (HKCU, HKLM, WOW6432Node), Startup folders and
 * scheduled tasks (outside \Microsoft\Windows\). An item is suspicious when
 * its signature is broken, it runs from a temporary folder, it is unsigned
 * or ad-hoc signed in a user-writable or hidden folder, or it runs an
 * interpreter on such a path or with an encoded command. Free with
 * hs_startup_list_free(). HS_ERR_UNSUPPORTED on other systems. */
HS_API hs_status   hs_startup_list(hs_startup_item **out, int *count);
/* Builds one item for something the caller found itself (macOS Login
 * Items): `program` may be NULL to take it from `command`. Free with
 * hs_startup_list_free(item, 1). */
HS_API hs_status   hs_startup_describe(int kind, int system_wide, const char *name, const char *location,
                                       const char *program, const char *command, hs_startup_item **out);
HS_API void        hs_startup_list_free(hs_startup_item *items, int count);

/* Code signature of a program or app bundle (macOS: Security framework;
 * Windows: Authenticode with catalog fallback). `signer` may be NULL. */
HS_API hs_status   hs_code_signature(const char *path, int *out_status, char *signer, uint32_t signer_cap);

/* --- rule integrity (Phase 8) ------------------------------------------ */
/* Checks `dir`/MANIFEST.sha256 ("<sha256>  <relative/path>" per line):
 * every listed file must match and every *.yar / *.yara file under `dir`
 * must be listed. HS_ERR_NOT_FOUND if there is no manifest, HS_ERR_VERIFY
 * with the offending file name in `bad` otherwise. hs_engine_set_yara_rules
 * skips a folder whose manifest doesn't verify. */
HS_API hs_status   hs_rules_verify(const char *dir, char *bad, uint32_t bad_cap);

/* --- scan cache (Phase 10) ---------------------------------------------- */
/* Remembers files that scanned clean: path, size, modification time,
 * SHA-256 and a fingerprint of the signatures and rules in use. A later scan
 * with the cache skips a file when all of these still match (it re-hashes
 * the file to be sure). Thread-safe. A missing or damaged file starts empty. */
HS_API hs_status   hs_cache_open(const char *path, hs_scan_cache **out);
HS_API hs_status   hs_cache_save(hs_scan_cache *c);     /* no-op when unchanged */
HS_API void        hs_cache_clear(hs_scan_cache *c);
HS_API uint64_t    hs_cache_count(const hs_scan_cache *c);
HS_API void        hs_cache_close(hs_scan_cache *c);      /* does not save */

/* --- system (Phase 10) --------------------------------------------------- */
HS_API int         hs_cpu_count(void);
/* 1 if another app is running full screen (a game, a presentation), 0 if
 * not, -1 if unknown on this system. */
HS_API int         hs_fullscreen_active(void);

#ifdef __cplusplus
}
#endif

#endif /* HS_CORE_H */
