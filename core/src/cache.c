/* cache.c — the scan cache (Phase 10): files known to be clean.
 *
 * An open-addressing hash table keyed by path. Each entry records the size,
 * modification time, SHA-256 and engine fingerprint at the time of a clean
 * scan; scan.c skips a file only when all of them still match.
 *
 * File format (little endian):
 *   0  magic "KTRCACH1"
 *   8  u32   entry count
 *  12  entries: u16 path length, path bytes (UTF-8, no NUL),
 *               u64 size, u64 mtime_ns, u64 fingerprint, 32 B SHA-256
 * The file is rewritten through a temporary file and a rename. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"
#include "platform/platform.h"

#define CACHE_MAGIC "KTRCACH1"
#define CACHE_MAX_ENTRIES (2u * 1024 * 1024)
#define CACHE_MAX_PATH 4096u
#define CACHE_MAX_FILE (512u * 1024 * 1024)

typedef struct {
    char         *path; /* NULL = empty slot */
    uint64_t      hash;
    uint64_t      size;
    uint64_t      mtime;
    uint64_t      fp;
    unsigned char sha[32];
} centry;

struct hs_scan_cache {
    hs_mutex m;
    char    *file;
    centry  *slots;
    size_t   cap;   /* power of two */
    size_t   count;
    int      dirty;
};

static uint64_t fnv1a64(const char *s, size_t n) {
    uint64_t h = 1469598103934665603ull;
    for (size_t i = 0; i < n; i++) {
        h ^= (unsigned char)s[i];
        h *= 1099511628211ull;
    }
    return h;
}

static void clear_slots(hs_scan_cache *c) {
    for (size_t i = 0; i < c->cap; i++) free(c->slots[i].path);
    free(c->slots);
    c->slots = NULL;
    c->cap = 0;
    c->count = 0;
}

/* Finds the slot for `path` (existing or the empty one where it belongs). */
static centry *slot_for(hs_scan_cache *c, const char *path, size_t n, uint64_t h) {
    size_t mask = c->cap - 1;
    for (size_t i = (size_t)h & mask;; i = (i + 1) & mask) {
        centry *e = &c->slots[i];
        if (!e->path || (e->hash == h && strlen(e->path) == n && memcmp(e->path, path, n) == 0)) return e;
    }
}

static int grow(hs_scan_cache *c) {
    size_t ncap = c->cap ? c->cap * 2 : 1024;
    centry *fresh = (centry *)calloc(ncap, sizeof *fresh);
    if (!fresh) return -1;
    centry *old = c->slots;
    size_t ocap = c->cap;
    c->slots = fresh;
    c->cap = ncap;
    for (size_t i = 0; i < ocap; i++) {
        if (!old[i].path) continue;
        centry *e = slot_for(c, old[i].path, strlen(old[i].path), old[i].hash);
        *e = old[i];
    }
    free(old);
    return 0;
}

/* Caller holds c->m. Takes ownership of nothing; copies `path`. */
static int put_locked(hs_scan_cache *c, const char *path, size_t n, uint64_t size, uint64_t mtime, uint64_t fp,
                      const unsigned char sha[32]) {
    if (n == 0 || n > CACHE_MAX_PATH) return -1;
    if (c->count >= CACHE_MAX_ENTRIES) clear_slots(c); /* crude, but bounded */
    if ((c->count + 1) * 4 >= c->cap * 3 && grow(c) != 0) return -1;
    uint64_t h = fnv1a64(path, n);
    centry *e = slot_for(c, path, n, h);
    if (!e->path) {
        e->path = (char *)malloc(n + 1);
        if (!e->path) return -1;
        memcpy(e->path, path, n);
        e->path[n] = '\0';
        e->hash = h;
        c->count++;
    }
    e->size = size;
    e->mtime = mtime;
    e->fp = fp;
    memcpy(e->sha, sha, 32);
    return 0;
}

hs_scan_cache *hs_cache_new_empty(void) {
    hs_scan_cache *c = (hs_scan_cache *)calloc(1, sizeof *c);
    if (c) hs_mutex_init(&c->m);
    return c;
}

static uint64_t rd64(const unsigned char *p) {
    uint64_t v = 0;
    for (int i = 7; i >= 0; i--) v = (v << 8) | p[i];
    return v;
}

static void wr64(unsigned char *p, uint64_t v) {
    for (int i = 0; i < 8; i++) p[i] = (unsigned char)(v >> (8 * i));
}

int hs_cache_load_buffer(hs_scan_cache *c, const unsigned char *buf, size_t n) {
    hs_mutex_lock(&c->m);
    clear_slots(c);
    int rc = -1;
    if (n < 12 || memcmp(buf, CACHE_MAGIC, 8) != 0) goto out;
    uint32_t count = (uint32_t)buf[8] | (uint32_t)buf[9] << 8 | (uint32_t)buf[10] << 16 | (uint32_t)buf[11] << 24;
    if (count > CACHE_MAX_ENTRIES) goto out;
    size_t off = 12;
    for (uint32_t i = 0; i < count; i++) {
        if (n - off < 2) goto bad;
        size_t len = (size_t)buf[off] | (size_t)buf[off + 1] << 8;
        off += 2;
        if (len == 0 || len > CACHE_MAX_PATH || n - off < len + 56) goto bad;
        const char *path = (const char *)buf + off;
        if (memchr(path, '\0', len)) goto bad;
        off += len;
        if (put_locked(c, path, len, rd64(buf + off), rd64(buf + off + 8), rd64(buf + off + 16), buf + off + 24) != 0)
            goto bad;
        off += 56;
    }
    if (off != n) goto bad;
    rc = 0;
    goto out;
bad:
    clear_slots(c);
out:
    c->dirty = 0;
    hs_mutex_unlock(&c->m);
    return rc;
}

hs_status hs_cache_open(const char *path, hs_scan_cache **out) {
    if (!out) return HS_ERR_ARGS;
    *out = NULL;
    if (!path || !*path) return HS_ERR_ARGS;
    hs_scan_cache *c = hs_cache_new_empty();
    if (!c) return HS_ERR_NOMEM;
    c->file = hs_strdup(path);
    if (!c->file) {
        hs_cache_close(c);
        return HS_ERR_NOMEM;
    }
    hs_plat_stat st;
    if (hs_plat_stat_path(path, &st) == 0 && st.is_regular && st.size <= CACHE_MAX_FILE) {
        FILE *f = hs_plat_fopen(path, "rb");
        unsigned char *buf = f ? (unsigned char *)malloc((size_t)st.size + 1) : NULL;
        if (buf) {
            size_t got = fread(buf, 1, (size_t)st.size, f);
            hs_cache_load_buffer(c, buf, got); /* damaged → empty */
        }
        free(buf);
        if (f) fclose(f);
    }
    *out = c;
    return HS_OK;
}

hs_status hs_cache_save(hs_scan_cache *c) {
    if (!c || !c->file) return HS_ERR_ARGS;
    hs_mutex_lock(&c->m);
    if (!c->dirty) {
        hs_mutex_unlock(&c->m);
        return HS_OK;
    }
    size_t n = strlen(c->file);
    char *tmp = (char *)malloc(n + 5);
    hs_status st = HS_ERR_NOMEM;
    if (!tmp) goto out;
    memcpy(tmp, c->file, n);
    memcpy(tmp + n, ".tmp", 5);
    FILE *f = hs_plat_fopen(tmp, "wb");
    st = HS_ERR_IO;
    if (!f) goto out;
    hs_plat_make_private_noexec(tmp);
    unsigned char hdr[12];
    memcpy(hdr, CACHE_MAGIC, 8);
    uint32_t count = (uint32_t)c->count;
    for (int i = 0; i < 4; i++) hdr[8 + i] = (unsigned char)(count >> (8 * i));
    int ok = fwrite(hdr, 1, sizeof hdr, f) == sizeof hdr;
    for (size_t i = 0; ok && i < c->cap; i++) {
        const centry *e = &c->slots[i];
        if (!e->path) continue;
        size_t len = strlen(e->path);
        unsigned char rec[2 + 56];
        rec[0] = (unsigned char)len;
        rec[1] = (unsigned char)(len >> 8);
        ok = fwrite(rec, 1, 2, f) == 2 && fwrite(e->path, 1, len, f) == len;
        wr64(rec + 2, e->size);
        wr64(rec + 10, e->mtime);
        wr64(rec + 18, e->fp);
        memcpy(rec + 26, e->sha, 32);
        ok = ok && fwrite(rec + 2, 1, 56, f) == 56;
    }
    ok = (fclose(f) == 0) && ok;
    if (ok) {
#ifdef _WIN32
        hs_plat_unlink(c->file);
#endif
        ok = rename(tmp, c->file) == 0;
    }
    if (ok) {
        c->dirty = 0;
        st = HS_OK;
    } else {
        hs_plat_unlink(tmp);
    }
out:
    free(tmp);
    hs_mutex_unlock(&c->m);
    return st;
}

void hs_cache_clear(hs_scan_cache *c) {
    if (!c) return;
    hs_mutex_lock(&c->m);
    clear_slots(c);
    c->dirty = 1;
    hs_mutex_unlock(&c->m);
}

uint64_t hs_cache_count(const hs_scan_cache *c) {
    if (!c) return 0;
    hs_mutex_lock((hs_mutex *)&c->m);
    uint64_t n = c->count;
    hs_mutex_unlock((hs_mutex *)&c->m);
    return n;
}

void hs_cache_close(hs_scan_cache *c) {
    if (!c) return;
    clear_slots(c);
    hs_mutex_destroy(&c->m);
    free(c->file);
    free(c);
}

int hs_cache_lookup(hs_scan_cache *c, const char *path, uint64_t size, uint64_t mtime, uint64_t fp,
                    unsigned char sha_out[32]) {
    size_t n = strlen(path);
    if (n == 0 || n > CACHE_MAX_PATH) return 0;
    hs_mutex_lock(&c->m);
    int hit = 0;
    if (c->cap) {
        centry *e = slot_for(c, path, n, fnv1a64(path, n));
        if (e->path && e->size == size && e->mtime == mtime && e->fp == fp) {
            memcpy(sha_out, e->sha, 32);
            hit = 1;
        }
    }
    hs_mutex_unlock(&c->m);
    return hit;
}

void hs_cache_put(hs_scan_cache *c, const char *path, uint64_t size, uint64_t mtime, uint64_t fp,
                  const unsigned char sha[32]) {
    hs_mutex_lock(&c->m);
    if (put_locked(c, path, strlen(path), size, mtime, fp, sha) == 0) c->dirty = 1;
    hs_mutex_unlock(&c->m);
}
