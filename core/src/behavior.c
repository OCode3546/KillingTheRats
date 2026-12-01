/* behavior.c — ransomware behavior detection (Phase 11).
 *
 * Without kernel hooks we cannot see which process writes a file, but we can
 * see what it writes. The watcher hands every settled file to
 * hs_behavior_classify(); files that look encrypted are recorded here, and
 * when too many distinct files change that way within a short window the
 * watcher raises one HS_WATCH_BEHAVIOR alert for the folder they share.
 *
 *   ENCRYPTED  the first 64 KiB has near-random entropy and no header of a
 *              format that is compressed anyway (zip/docx, jpeg, mp4, ...)
 *   RANSOM_EXT the name ends in an extension ransomware families append
 *   NOTE       a ransom note ("HOW_TO_DECRYPT.txt", "_readme.txt", ...)
 *
 * Alert: ENCRYPTED + RANSOM_EXT files >= threshold within the window, or a
 * ransom note plus a quarter of that. After an alert the detector stays quiet
 * for a cooldown so one attack gives one alert, not hundreds. */
#include <math.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"

#define SAMPLE_BYTES   (64u * 1024u)
#define MIN_SAMPLE     4096u
#define ENTROPY_BITS   7.6
#define RING           512u
#define MIN_COOLDOWN   60000u

/* ------------------------------------------------------------ classify --- */

static int has_ci_suffix(const char *s, const char *suffix) {
    size_t n = strlen(s), m = strlen(suffix);
    if (n < m) return 0;
    for (size_t i = 0; i < m; i++) {
        char a = s[n - m + i];
        if (a >= 'A' && a <= 'Z') a = (char)(a - 'A' + 'a');
        if (a != suffix[i]) return 0;
    }
    return 1;
}

static const char *base_name(const char *path) {
    const char *b = path;
    for (const char *p = path; *p; p++) {
        if (*p == '/' || *p == '\\') b = p + 1;
    }
    return b;
}

/* Extensions appended by well-known ransomware families. Generic ones that
 * legitimate tools use (".enc", ".crypt" by some backup tools) are left out
 * on purpose; the entropy check covers those. */
static const char *const ransom_exts[] = {
    ".locked",  ".encrypted", ".crypted", ".locky",  ".wncry",  ".wnry",   ".wcry",
    ".cerber",  ".cerber3",   ".zepto",   ".odin",   ".thor",   ".aesir",  ".zzzzz",
    ".micro",   ".vvv",       ".ttt",     ".ecc",    ".ezz",    ".exx",    ".crysis",
    ".dharma",  ".wallet",    ".onion",   ".ryk",    ".ryuk",   ".conti",  ".lockbit",
    ".djvu",    ".hive",      ".phobos",  ".makop",  ".darkside", ".babyk", ".blackcat",
    ".play",    ".akira",     ".royal",   ".medusa", ".rhysida",
};

int hs_behavior_is_ransom_ext(const char *path) {
    if (!path) return 0;
    for (size_t i = 0; i < sizeof ransom_exts / sizeof ransom_exts[0]; i++) {
        if (has_ci_suffix(path, ransom_exts[i])) return 1;
    }
    return 0;
}

static int contains_ci(const char *s, const char *needle) {
    size_t m = strlen(needle);
    for (; *s; s++) {
        size_t i = 0;
        for (; i < m; i++) {
            char a = s[i];
            if (!a) return 0;
            if (a >= 'A' && a <= 'Z') a = (char)(a - 'A' + 'a');
            if (a != needle[i]) break;
        }
        if (i == m) return 1;
    }
    return 0;
}

int hs_behavior_is_ransom_note(const char *path) {
    if (!path) return 0;
    const char *b = base_name(path);
    static const char *const note_exts[] = { ".txt", ".html", ".htm", ".hta", ".rtf", ".url" };
    int text = 0;
    for (size_t i = 0; i < sizeof note_exts / sizeof note_exts[0]; i++) text |= has_ci_suffix(b, note_exts[i]);
    if (!text) return 0;
    if (has_ci_suffix(b, "_readme.txt") && strlen(b) == 11) return 1; /* STOP/Djvu */
    static const char *const words[] = { "decrypt", "ransom", "restore_files", "restore-files", "recover_files",
                                         "recover-files", "how_to_recover", "how-to-recover", "how_to_restore",
                                         "unlock_files", "unlock-files", "your_files", "files_encrypted",
                                         "readme_for_decrypt", "help_restore", "help_decrypt" };
    for (size_t i = 0; i < sizeof words / sizeof words[0]; i++) {
        if (contains_ci(b, words[i])) return 1;
    }
    return 0;
}

static int starts(const unsigned char *b, size_t n, size_t off, const char *magic, size_t m) {
    return n >= off + m && memcmp(b + off, magic, m) == 0;
}

/* Formats whose content is high-entropy by design. */
int hs_behavior_known_compressed(const unsigned char *b, size_t n) {
    if (n < 4) return 0;
    if (starts(b, n, 0, "PK\x03\x04", 4) || starts(b, n, 0, "PK\x05\x06", 4) || starts(b, n, 0, "PK\x07\x08", 4))
        return 1;                                          /* zip, docx/xlsx/pptx, jar, apk, epub */
    if (b[0] == 0x1f && b[1] == 0x8b) return 1;           /* gzip */
    if (starts(b, n, 0, "BZh", 3)) return 1;               /* bzip2 */
    if (starts(b, n, 0, "\xfd" "7zXZ\x00", 6)) return 1;   /* xz */
    if (starts(b, n, 0, "\x28\xb5\x2f\xfd", 4)) return 1;  /* zstd */
    if (starts(b, n, 0, "7z\xbc\xaf\x27\x1c", 6)) return 1;/* 7z */
    if (starts(b, n, 0, "Rar!", 4)) return 1;              /* rar */
    if (starts(b, n, 0, "\x04\x22\x4d\x18", 4)) return 1;  /* lz4 */
    if (starts(b, n, 0, "MSCF", 4)) return 1;              /* cab */
    if (starts(b, n, 0, "xar!", 4)) return 1;              /* xar / .pkg */
    if (b[0] == 0x78 && (b[1] == 0x01 || b[1] == 0x5e || b[1] == 0x9c || b[1] == 0xda)) return 1; /* zlib, git objects */
    if (starts(b, n, 0, "PACK", 4)) return 1;              /* git pack */
    if (starts(b, n, 0, "\x89PNG", 4)) return 1;
    if (b[0] == 0xff && b[1] == 0xd8 && b[2] == 0xff) return 1; /* jpeg */
    if (starts(b, n, 0, "GIF8", 4)) return 1;
    if (starts(b, n, 0, "RIFF", 4)) return 1;              /* webp, wav, avi */
    if (starts(b, n, 4, "ftyp", 4)) return 1;              /* mp4, mov, heic, m4a */
    if (starts(b, n, 0, "\x1a\x45\xdf\xa3", 4)) return 1;  /* mkv, webm */
    if (starts(b, n, 0, "ID3", 3)) return 1;               /* mp3 */
    if (b[0] == 0xff && (b[1] & 0xe0) == 0xe0) return 1;   /* mpeg audio frame, aac adts */
    if (starts(b, n, 0, "OggS", 4) || starts(b, n, 0, "fLaC", 4)) return 1;
    if (starts(b, n, 0, "%PDF", 4)) return 1;
    if (starts(b, n, 0, "\x00\x00\x00\x0cjP  ", 8)) return 1; /* jpeg 2000 */
    if (starts(b, n, 0, "II*\x00", 4) || starts(b, n, 0, "MM\x00*", 4)) return 1; /* tiff, raw photos */
    if (starts(b, n, 0, "wOFF", 4) || starts(b, n, 0, "wOF2", 4)) return 1;       /* web fonts */
    if (starts(b, n, 0, "\x03\xd9\xa2\x9a", 4)) return 1;  /* KeePass database */
    if (starts(b, n, 0, "age-encryption.org/", 19)) return 1; /* age: the user encrypted it on purpose */
    if (starts(b, n, 0, "SQLite format 3", 15)) return 1;
    if (starts(b, n, 0, "MZ", 2)) return 1;                /* packed Windows programs */
    return 0;
}

double hs_behavior_entropy(const unsigned char *b, size_t n) {
    if (n == 0) return 0.0;
    size_t count[256];
    memset(count, 0, sizeof count);
    for (size_t i = 0; i < n; i++) count[b[i]]++;
    double h = 0.0;
    for (int i = 0; i < 256; i++) {
        if (!count[i]) continue;
        double p = (double)count[i] / (double)n;
        h -= p * log2(p);
    }
    return h;
}

/* Paths that change a lot with compressed content as a matter of course. */
static int is_noisy(const char *path) {
    return contains_ci(path, "/.git/") || contains_ci(path, "\\.git\\") || contains_ci(path, "/.svn/") ||
           contains_ci(path, "\\.svn\\") || contains_ci(path, "/.hg/") || contains_ci(path, "\\.hg\\");
}

int hs_behavior_classify(const char *path, int fd, uint64_t size) {
    if (!path || is_noisy(path)) return HS_BH_NONE;
    if (hs_behavior_is_ransom_note(path)) return HS_BH_NOTE;
    if (hs_behavior_is_ransom_ext(path)) return HS_BH_RANSOM_EXT;
    if (fd < 0 || size < MIN_SAMPLE) return HS_BH_NONE;

    size_t want = size < SAMPLE_BYTES ? (size_t)size : SAMPLE_BYTES;
    unsigned char *buf = (unsigned char *)malloc(want);
    if (!buf) return HS_BH_NONE;
    long long got = hs_plat_pread(fd, buf, want, 0);
    int kind = HS_BH_NONE;
    if (got >= (long long)MIN_SAMPLE && !hs_behavior_known_compressed(buf, (size_t)got) &&
        hs_behavior_entropy(buf, (size_t)got) >= ENTROPY_BITS) {
        kind = HS_BH_ENCRYPTED;
    }
    free(buf);
    return kind;
}

/* ------------------------------------------------------------ tracker ---- */

typedef struct {
    char    *path;
    uint32_t hash;
    int      kind;
    uint64_t at_ms;
} sighting;

struct hs_behavior {
    uint32_t threshold;
    uint32_t window_ms;
    uint64_t quiet_until;
    sighting ring[RING];
    uint32_t head, len; /* oldest at head */
};

hs_behavior *hs_behavior_new(uint32_t threshold, uint32_t window_ms) {
    hs_behavior *b = (hs_behavior *)calloc(1, sizeof *b);
    if (!b) return NULL;
    b->threshold = threshold < 3 ? 3 : (threshold > RING / 2 ? RING / 2 : threshold);
    b->window_ms = window_ms < 1000 ? 1000 : window_ms;
    return b;
}

static void drop_oldest(hs_behavior *b) {
    free(b->ring[b->head].path);
    b->ring[b->head].path = NULL;
    b->head = (b->head + 1) % RING;
    b->len--;
}

void hs_behavior_free(hs_behavior *b) {
    if (!b) return;
    while (b->len) drop_oldest(b);
    free(b);
}

static uint32_t path_hash(const char *s) {
    uint32_t h = 2166136261u;
    for (; *s; s++) {
        h ^= (unsigned char)*s;
        h *= 16777619u;
    }
    return h;
}

/* Length of the directory part two paths share ("/a/b/c.txt", "/a/b/d/e" → "/a/b"). */
static size_t common_dir(const char *a, size_t alen, const char *b) {
    size_t i = 0, last_sep = 0;
    while (i < alen && b[i] && a[i] == b[i]) {
        if (a[i] == '/' || a[i] == '\\') last_sep = i;
        i++;
    }
    /* a full match up to a separator in both counts as a directory boundary */
    if (i == alen && (b[i] == '/' || b[i] == '\\')) return alen;
    return last_sep;
}

int hs_behavior_record(hs_behavior *b, const char *path, int kind, uint64_t now_ms, char **out_dir,
                       uint32_t *out_count, int *out_notes) {
    if (out_dir) *out_dir = NULL;
    if (!b || !path || kind == HS_BH_NONE) return 0;

    while (b->len && now_ms - b->ring[b->head].at_ms > b->window_ms) drop_oldest(b);

    /* One file counts once per window, however often it is rewritten. */
    uint32_t h = path_hash(path);
    for (uint32_t i = 0; i < b->len; i++) {
        sighting *s = &b->ring[(b->head + i) % RING];
        if (s->hash == h && s->kind == kind && strcmp(s->path, path) == 0) return 0;
    }
    if (b->len == RING) drop_oldest(b);
    char *copy = hs_strdup(path);
    if (!copy) return 0;
    sighting *s = &b->ring[(b->head + b->len) % RING];
    s->path = copy;
    s->hash = h;
    s->kind = kind;
    s->at_ms = now_ms;
    b->len++;

    if (now_ms < b->quiet_until) return 0;

    uint32_t files = 0, notes = 0;
    for (uint32_t i = 0; i < b->len; i++) {
        int k = b->ring[(b->head + i) % RING].kind;
        if (k == HS_BH_NOTE) notes++;
        else files++;
    }
    uint32_t with_note = b->threshold / 4 < 3 ? 3 : b->threshold / 4;
    if (!(files >= b->threshold || (notes > 0 && files >= with_note))) return 0;

    /* Alert. The folder is the deepest one all recorded files share. */
    const char *first = b->ring[b->head].path;
    size_t dl = strlen(first);
    for (uint32_t i = 1; i < b->len; i++) dl = common_dir(first, dl, b->ring[(b->head + i) % RING].path);
    if (dl == 0 && (first[0] == '/' || first[0] == '\\')) dl = 1; /* everything under the root */
    if (out_dir) {
        *out_dir = (char *)malloc(dl + 1);
        if (*out_dir) {
            memcpy(*out_dir, first, dl);
            (*out_dir)[dl] = '\0';
        }
    }
    if (out_count) *out_count = files;
    if (out_notes) *out_notes = (int)notes;
    uint32_t cooldown = b->window_ms * 2 < MIN_COOLDOWN ? MIN_COOLDOWN : b->window_ms * 2;
    b->quiet_until = now_ms + cooldown;
    while (b->len) drop_oldest(b);
    return 1;
}
