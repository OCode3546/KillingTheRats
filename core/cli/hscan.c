/* hscan — command-line front end for hs_core.
 *
 *   hscan [options] <path>...
 *     --db DIR           signature directory (default: $HS_DB_DIR or ClamAV's default)
 *     --quarantine DIR   move threats into this vault folder
 *     --exclude PREFIX   skip a path prefix (repeatable)
 *     --max-size BYTES   skip files larger than this
 *     --no-recursive     only scan the top level of each folder
 *     --follow-symlinks  follow symbolic links
 *     --include-cloud    also scan cloud placeholders (downloads them!)
 *     --watch            real-time mode: watch the folders and scan files as
 *                        they change, until Ctrl+C (--quarantine applies)
 *     --yara DIR         also run the YARA rules in DIR (repeatable)
 *     --hashes FILE      also check this SHA-256 list (repeatable)
 *     -v, --verbose      print every file and skipped item
 *
 *   hscan --startup      list startup items with their signature status
 *
 * Exit code: 0 clean, 1 threats found, 2 error.
 */
#include <clamav.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "hs_core.h"

#ifdef _WIN32
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>
#else
#  include <unistd.h>
#endif

#define MAX_EXCLUDES 64
#define MAX_LAYERS   16

static hs_engine *g_engine;
static int g_verbose;
static const char *g_vault;
static unsigned long long g_quarantined;
static struct {
    unsigned long long files, bytes, threats, skipped, errors;
} g_total; /* hs_scan_path counters restart per call; summed from DONE events */

static volatile sig_atomic_t g_stop;

static void on_sigint(int sig) {
    (void)sig;
    g_stop = 1;
    if (g_engine) hs_scan_cancel(g_engine); /* only sets an atomic flag */
}

static const char *found_word(int severity) { return severity == HS_SEVERITY_SUSPICIOUS ? "SUSPICIOUS" : "FOUND"; }

static void on_watch_event(hs_watch_event *ev, void *user) {
    (void)user;
    switch (ev->type) {
    case HS_WATCH_THREAT:
        printf("%s: %s %s%s%s\n", ev->path, ev->threat_name, found_word(ev->severity),
               ev->vault_name ? " -> quarantined as " : "", ev->vault_name ? ev->vault_name : "");
        if (!ev->vault_name && ev->error_message) printf("  -> quarantine failed: %s\n", ev->error_message);
        break;
    case HS_WATCH_ERROR:
        fprintf(stderr, "%s: ERROR %s\n", ev->path, ev->error_message ? ev->error_message : "unknown");
        break;
    default:
        if (g_verbose) printf("%s: OK\n", ev->path);
        break;
    }
    fflush(stdout);
    hs_watch_event_free(ev);
}

static const char *skip_reason(int code) {
    switch (code) {
    case HS_SKIP_SYMLINK: return "symlink";
    case HS_SKIP_SPECIAL: return "special file";
    case HS_SKIP_CLOUD_PLACEHOLDER: return "cloud placeholder";
    case HS_SKIP_EXCLUDED: return "excluded";
    case HS_SKIP_TOO_LARGE: return "too large";
    case HS_SKIP_LOOP: return "directory loop";
    }
    return "skipped";
}

static void on_event(const hs_event *ev, void *user) {
    (void)user;
    switch (ev->type) {
    case HS_EVT_THREAT:
        printf("%s: %s %s\n", ev->path, ev->threat_name, found_word(ev->severity));
        if (g_vault && ev->severity == HS_SEVERITY_THREAT) {
            char name[64];
            hs_status st = hs_quarantine(ev->path, g_vault, name);
            if (st == HS_OK) {
                g_quarantined++;
                printf("  -> quarantined as %s\n", name);
            } else {
                printf("  -> quarantine failed: %s\n", hs_status_str(st));
            }
        }
        break;
    case HS_EVT_FILE_ERROR:
        fprintf(stderr, "%s: ERROR %s\n", ev->path ? ev->path : "?",
                ev->error_message ? ev->error_message : "unknown");
        break;
    case HS_EVT_FILE_CLEAN:
        if (g_verbose) printf("%s: OK\n", ev->path);
        break;
    case HS_EVT_FILE_SKIPPED:
        if (g_verbose) printf("%s: SKIPPED (%s)\n", ev->path, skip_reason(ev->error_code));
        break;
    case HS_EVT_DONE:
        g_total.files += ev->files_scanned;
        g_total.bytes += ev->bytes_scanned;
        g_total.threats += ev->threats_found;
        g_total.skipped += ev->files_skipped;
        g_total.errors += ev->errors;
        break;
    default:
        break;
    }
    fflush(stdout);
}

static void usage(void) {
    fprintf(stderr,
            "usage: hscan [--db DIR] [--quarantine DIR] [--exclude PREFIX]... [--max-size BYTES]\n"
            "             [--no-recursive] [--follow-symlinks] [--include-cloud] [--watch]\n"
            "             [--yara DIR]... [--hashes FILE]... [-v] <path>...\n"
            "       hscan --startup\n");
}

static const char *kind_name(int k) {
    switch (k) {
    case HS_STARTUP_LAUNCH_AGENT: return "LaunchAgent";
    case HS_STARTUP_LAUNCH_DAEMON: return "LaunchDaemon";
    case HS_STARTUP_LOGIN_ITEM: return "Login Item";
    case HS_STARTUP_RUN_KEY: return "Run key";
    case HS_STARTUP_RUNONCE_KEY: return "RunOnce key";
    case HS_STARTUP_FOLDER: return "Startup folder";
    case HS_STARTUP_SCHEDULED_TASK: return "Scheduled task";
    }
    return "?";
}

static const char *sig_name(int s) {
    switch (s) {
    case HS_SIG_UNSIGNED: return "unsigned";
    case HS_SIG_ADHOC: return "ad-hoc signed";
    case HS_SIG_INVALID: return "INVALID signature";
    case HS_SIG_SIGNED: return "signed";
    case HS_SIG_SYSTEM: return "system";
    }
    return "unknown";
}

static int list_startup(void) {
    hs_startup_item *items = NULL;
    int n = 0;
    hs_status st = hs_startup_list(&items, &n);
    if (st != HS_OK) {
        fprintf(stderr, "hscan: cannot list startup items: %s\n", hs_status_str(st));
        return 2;
    }
    int suspicious = 0;
    for (int i = 0; i < n; i++) {
        const hs_startup_item *it = &items[i];
        suspicious += it->suspicious;
        printf("%s%s [%s%s%s] %s\n", it->suspicious ? "SUSPICIOUS " : "", it->name ? it->name : "?",
               kind_name(it->kind), it->system_wide ? ", all users" : "", it->enabled ? "" : ", disabled",
               it->location ? it->location : "");
        printf("    runs: %s%s\n", it->command ? it->command : (it->program ? it->program : "?"),
               (it->flags & HS_FLAG_MISSING) ? "  (missing)" : "");
        printf("    signature: %s%s%s%s\n", sig_name(it->signature), it->signer ? " by " : "", it->signer ? it->signer : "",
               (it->flags & (HS_FLAG_USER_FOLDER | HS_FLAG_TEMP_FOLDER | HS_FLAG_HIDDEN)) ? "  (odd location)" : "");
    }
    printf("\n%d startup item(s), %d suspicious\n", n, suspicious);
    hs_startup_list_free(items, n);
    return suspicious ? 1 : 0;
}

int main(int argc, char **argv) {
    const char *db = getenv("HS_DB_DIR");
    const char *excludes[MAX_EXCLUDES + 1] = { 0 };
    int nexcl = 0;
    int watch = 0;
    const char *yara_dirs[MAX_LAYERS];
    const char *hash_files[MAX_LAYERS];
    int nyara = 0, nhashes = 0;
    hs_scan_opts opts;
    hs_scan_opts_init(&opts);

    int first_path = argc;
    for (int i = 1; i < argc; i++) {
        const char *a = argv[i];
        if (strcmp(a, "--db") == 0 && i + 1 < argc) db = argv[++i];
        else if (strcmp(a, "--quarantine") == 0 && i + 1 < argc) g_vault = argv[++i];
        else if (strcmp(a, "--exclude") == 0 && i + 1 < argc) {
            if (nexcl < MAX_EXCLUDES) excludes[nexcl++] = argv[++i];
            else i++;
        } else if (strcmp(a, "--max-size") == 0 && i + 1 < argc) opts.max_file_size = strtoull(argv[++i], NULL, 10);
        else if (strcmp(a, "--no-recursive") == 0) opts.recursive = 0;
        else if (strcmp(a, "--follow-symlinks") == 0) opts.follow_symlinks = 1;
        else if (strcmp(a, "--include-cloud") == 0) opts.skip_cloud_placeholders = 0;
        else if (strcmp(a, "--watch") == 0) watch = 1;
        else if (strcmp(a, "--yara") == 0 && i + 1 < argc) {
            if (nyara < MAX_LAYERS) yara_dirs[nyara++] = argv[++i];
            else i++;
        } else if (strcmp(a, "--hashes") == 0 && i + 1 < argc) {
            if (nhashes < MAX_LAYERS) hash_files[nhashes++] = argv[++i];
            else i++;
        } else if (strcmp(a, "--startup") == 0) return list_startup();
        else if (strcmp(a, "-v") == 0 || strcmp(a, "--verbose") == 0) g_verbose = 1;
        else if (strcmp(a, "-h") == 0 || strcmp(a, "--help") == 0) { usage(); return 0; }
        else if (strcmp(a, "--") == 0) { first_path = i + 1; break; }
        else if (a[0] == '-') { usage(); return 2; }
        else { first_path = i; break; }
    }
    if (first_path >= argc) {
        usage();
        return 2;
    }
    if (nexcl) opts.exclusions = excludes;
    if (!db || !*db) db = cl_retdbdir();

    printf("hs_core %s, loading signatures from %s ...\n", hs_version(), db);
    fflush(stdout);
    hs_status st = hs_engine_create(db, &g_engine);
    if (st != HS_OK) {
        fprintf(stderr, "hscan: %s (%s)\n", hs_status_str(st), db);
        if (st == HS_ERR_DB) fprintf(stderr, "hint: run freshclam, or pass --db DIR\n");
        return 2;
    }
    printf("loaded %llu signatures, database version %s\n",
           (unsigned long long)hs_engine_signature_count(g_engine), hs_engine_db_version(g_engine));
    if (nyara) {
        uint32_t rules = 0, bad = 0;
        char err[512];
        st = hs_engine_set_yara_rules(g_engine, yara_dirs, nyara, &rules, &bad, err, sizeof err);
        if (st != HS_OK) fprintf(stderr, "hscan: YARA: %s %s\n", hs_status_str(st), err);
        else printf("loaded %u YARA rule(s)%s%s\n", rules, bad ? "; skipped a file: " : "", bad ? err : "");
    }
    if (nhashes) {
        uint64_t count = 0;
        st = hs_engine_set_hash_lists(g_engine, hash_files, nhashes, &count);
        if (st != HS_OK) fprintf(stderr, "hscan: hash lists: %s\n", hs_status_str(st));
        else printf("loaded %llu known-malware hashes\n", (unsigned long long)count);
    }

    signal(SIGINT, on_sigint);

    if (watch) {
        hs_watch_opts wo;
        hs_watch_opts_init(&wo);
        wo.max_file_size = opts.max_file_size;
        wo.exclusions = opts.exclusions;
        wo.quarantine_dir = g_vault;
        hs_watcher *w = NULL;
        st = hs_watch_start(g_engine, (const char **)(argv + first_path), argc - first_path, &wo, on_watch_event, NULL, &w);
        if (st != HS_OK) {
            fprintf(stderr, "hscan: cannot watch: %s\n", hs_status_str(st));
            hs_engine_destroy(g_engine);
            return 2;
        }
        printf("watching %d folder(s); press Ctrl+C to stop\n", argc - first_path);
        fflush(stdout);
        while (!g_stop) {
#ifdef _WIN32
            Sleep(200);
#else
            usleep(200 * 1000);
#endif
        }
        hs_watch_stop(w);
        hs_engine_destroy(g_engine);
        return 0;
    }

    int failed = 0, cancelled = 0;
    for (int i = first_path; i < argc && !cancelled; i++) {
        st = hs_scan_path(g_engine, argv[i], &opts, on_event, NULL);
        if (st == HS_ERR_CANCELLED) cancelled = 1;
        else if (st != HS_OK) {
            fprintf(stderr, "hscan: %s: %s\n", argv[i], hs_status_str(st));
            failed = 1;
        }
    }

    printf("\n----------- SCAN SUMMARY -----------\n");
    printf("Scanned files: %llu\n", g_total.files);
    printf("Data scanned:  %.2f MB\n", (double)g_total.bytes / (1024.0 * 1024.0));
    printf("Threats found: %llu\n", g_total.threats);
    if (g_vault) printf("Quarantined:   %llu\n", g_quarantined);
    printf("Skipped:       %llu\n", g_total.skipped);
    printf("Errors:        %llu\n", g_total.errors);
    if (cancelled) printf("Scan cancelled.\n");

    hs_engine_destroy(g_engine);
    if (failed) return 2;
    return g_total.threats ? 1 : 0;
}
