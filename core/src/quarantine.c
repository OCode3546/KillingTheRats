/* quarantine.c — the quarantine vault.
 *
 * A vault item is one file named by a random UUID (no extension, mode 0600)
 * in a 0700 folder. Its content is a 64-byte header followed by the original
 * bytes XOR-ed with a fixed key, so the item can't be run or opened by
 * accident and other scanners don't flag the vault:
 *
 *   0  magic    "KTRVLT01"
 *   8  u32 LE   format version (1)
 *  12  u32 LE   POSIX permission bits of the original (0 on Windows)
 *  16  u64 LE   original size
 *  24  32 B     SHA-256 of the original
 *  56  8 B      reserved (0)
 *
 * Quarantine encodes into the vault, re-reads and verifies the item, then
 * deletes the original. Restore decodes to a new file, verifies the hash and
 * then removes the item. Items written by the Phase 1 version (a plain moved
 * file without header) are still restored by moving them back. */
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"
#include "platform/platform.h"

#define HS_UUID_LEN 36
#define HS_COPY_CHUNK (256 * 1024)
#define HS_VAULT_MAGIC "KTRVLT01"
#define HS_VAULT_HEADER 64
#define HS_VAULT_VERSION 1u

static const unsigned char VAULT_KEY[32] = "KillingTheRats-quarantine-vault";

typedef struct {
    uint32_t      version;
    uint32_t      mode;
    uint64_t      size;
    unsigned char sha256[32];
} vault_header;

/* ------------------------------------------------------------ helpers ---- */

static int valid_vault_name(const char *name) {
    if (!name || strlen(name) != HS_UUID_LEN) return 0;
    for (int i = 0; i < HS_UUID_LEN; i++) {
        char ch = name[i];
        int dash = (i == 8 || i == 13 || i == 18 || i == 23);
        if (dash ? ch != '-' : !((ch >= '0' && ch <= '9') || (ch >= 'a' && ch <= 'f'))) return 0;
    }
    return 1;
}

static int make_uuid(char out[HS_UUID_LEN + 1]) {
    unsigned char b[16];
    int rc = hs_plat_random(b, sizeof b);
    if (rc) return rc;
    b[6] = (unsigned char)((b[6] & 0x0f) | 0x40); /* version 4 */
    b[8] = (unsigned char)((b[8] & 0x3f) | 0x80); /* RFC 4122 variant */
    snprintf(out, HS_UUID_LEN + 1,
             "%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x",
             b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
             b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]);
    return 0;
}

static char *join(const char *dir, const char *name) {
    size_t dl = strlen(dir), nl = strlen(name);
    int sep = dl > 0 && dir[dl - 1] != '/' && dir[dl - 1] != '\\';
    char *p = (char *)malloc(dl + nl + 2);
    if (!p) return NULL;
    memcpy(p, dir, dl);
    if (sep) p[dl++] = HS_PATH_SEP;
    memcpy(p + dl, name, nl + 1);
    return p;
}

static void xor_buf(unsigned char *b, size_t n, uint64_t offset) {
    for (size_t i = 0; i < n; i++) b[i] ^= VAULT_KEY[(offset + i) & 31u];
}

static void put32(unsigned char *p, uint32_t v) {
    for (int i = 0; i < 4; i++) p[i] = (unsigned char)(v >> (8 * i));
}

static void put64(unsigned char *p, uint64_t v) {
    for (int i = 0; i < 8; i++) p[i] = (unsigned char)(v >> (8 * i));
}

static uint32_t get32(const unsigned char *p) {
    uint32_t v = 0;
    for (int i = 3; i >= 0; i--) v = (v << 8) | p[i];
    return v;
}

static uint64_t get64(const unsigned char *p) {
    uint64_t v = 0;
    for (int i = 7; i >= 0; i--) v = (v << 8) | p[i];
    return v;
}

static void encode_header(const vault_header *h, unsigned char out[HS_VAULT_HEADER]) {
    memset(out, 0, HS_VAULT_HEADER);
    memcpy(out, HS_VAULT_MAGIC, 8);
    put32(out + 8, h->version);
    put32(out + 12, h->mode);
    put64(out + 16, h->size);
    memcpy(out + 24, h->sha256, 32);
}

/* 1 = valid header, 0 = no magic (legacy item). */
static int decode_header(const unsigned char in[HS_VAULT_HEADER], vault_header *h) {
    if (memcmp(in, HS_VAULT_MAGIC, 8) != 0) return 0;
    h->version = get32(in + 8);
    h->mode = get32(in + 12);
    h->size = get64(in + 16);
    memcpy(h->sha256, in + 24, 32);
    return 1;
}

int hs_vault_header_check(const unsigned char *in, size_t n, uint64_t *size, uint32_t *mode) {
    vault_header h;
    if (!in || n < HS_VAULT_HEADER || !decode_header(in, &h)) return 0;
    if (h.version != HS_VAULT_VERSION) return 0;
    for (int i = 56; i < HS_VAULT_HEADER; i++) {
        if (in[i] != 0) return 0; /* reserved bytes must stay zero */
    }
    if (size) *size = h.size;
    if (mode) *mode = h.mode;
    return 1;
}

static hs_status status_from_errno(int e) {
    switch (e) {
    case 0: return HS_OK;
    case EEXIST: return HS_ERR_EXISTS;
    case ENOENT: return HS_ERR_NOT_FOUND;
    case ENOMEM: return HS_ERR_NOMEM;
    default: return HS_ERR_IO;
    }
}

/* Reads a vault item and checks that the decoded payload matches its header. */
static hs_status verify_item(const char *item, const vault_header *expect) {
    FILE *f = hs_plat_fopen(item, "rb");
    if (!f) return HS_ERR_IO;
    unsigned char hdr[HS_VAULT_HEADER];
    vault_header h;
    hs_status st = HS_OK;
    unsigned char *buf = NULL;
    void *sha = NULL;
    if (fread(hdr, 1, sizeof hdr, f) != sizeof hdr || !decode_header(hdr, &h) || h.size != expect->size ||
        memcmp(h.sha256, expect->sha256, 32) != 0) {
        st = HS_ERR_VERIFY;
        goto out;
    }
    buf = (unsigned char *)malloc(HS_COPY_CHUNK);
    sha = hs_sha256_begin();
    if (!buf || !sha) {
        st = HS_ERR_NOMEM;
        goto out;
    }
    uint64_t off = 0;
    size_t n;
    while ((n = fread(buf, 1, HS_COPY_CHUNK, f)) > 0) {
        xor_buf(buf, n, off);
        off += n;
        hs_sha256_update(sha, buf, n);
    }
    if (ferror(f)) {
        st = HS_ERR_IO;
        goto out;
    }
    unsigned char md[32];
    int rc = hs_sha256_end(sha, md);
    sha = NULL;
    if (rc != 0 || off != expect->size || memcmp(md, expect->sha256, 32) != 0) st = HS_ERR_VERIFY;
out:
    if (sha) hs_sha256_abort(sha);
    free(buf);
    fclose(f);
    return st;
}

/* ------------------------------------------------------------ legacy ----- */

/* Copies `from` to a new file `to` (fails if `to` exists). */
static hs_status copy_new(const char *from, const char *to) {
    FILE *in = hs_plat_fopen(from, "rb");
    if (!in) return HS_ERR_IO;
    FILE *out = hs_plat_fopen(to, "wbx");
    if (!out) {
        int e = hs_plat_last_error();
        fclose(in);
        return e == EEXIST ? HS_ERR_EXISTS : HS_ERR_IO;
    }
    hs_status st = HS_OK;
    char *buf = (char *)malloc(HS_COPY_CHUNK);
    if (!buf) {
        st = HS_ERR_NOMEM;
    } else {
        size_t n;
        while ((n = fread(buf, 1, HS_COPY_CHUNK, in)) > 0) {
            if (fwrite(buf, 1, n, out) != n) {
                st = HS_ERR_IO;
                break;
            }
        }
        if (st == HS_OK && ferror(in)) st = HS_ERR_IO;
    }
    free(buf);
    fclose(in);
    if (fclose(out) != 0 && st == HS_OK) st = HS_ERR_IO;
    if (st != HS_OK) hs_plat_unlink(to);
    return st;
}

/* rename, or copy + verify + delete when crossing volumes. */
static hs_status move_file(const char *from, const char *to) {
    int rc = hs_plat_rename_noreplace(from, to);
    if (rc == 0) return HS_OK;
    if (rc == EEXIST) return HS_ERR_EXISTS;
    if (rc == ENOENT) return HS_ERR_NOT_FOUND;
    if (rc != EXDEV) return HS_ERR_IO;

    char src_hash[65], dst_hash[65];
    hs_status st = hs_sha256_file(from, src_hash);
    if (st != HS_OK) return st;
    st = copy_new(from, to);
    if (st != HS_OK) return st;
    st = hs_sha256_file(to, dst_hash);
    if (st != HS_OK || strcmp(src_hash, dst_hash) != 0) {
        hs_plat_unlink(to);
        return st != HS_OK ? st : HS_ERR_VERIFY;
    }
    if (hs_plat_unlink(from) != 0) {
        hs_plat_unlink(to); /* leave the original in place rather than two copies */
        return HS_ERR_IO;
    }
    return HS_OK;
}

/* ------------------------------------------------------------ public ----- */

/* Encodes `path` into the new vault item `dest`; fills `h`. */
static hs_status encode_into(const char *path, const char *dest, uint32_t mode, vault_header *h) {
    FILE *in = hs_plat_fopen(path, "rb");
    if (!in) return status_from_errno(hs_plat_last_error());
    FILE *out = hs_plat_fopen(dest, "wbx");
    if (!out) {
        int e = hs_plat_last_error();
        fclose(in);
        return status_from_errno(e);
    }

    hs_status st = HS_OK;
    unsigned char hdr[HS_VAULT_HEADER];
    unsigned char *buf = (unsigned char *)malloc(HS_COPY_CHUNK);
    void *sha = hs_sha256_begin();
    memset(h, 0, sizeof *h);
    h->version = HS_VAULT_VERSION;
    h->mode = mode;
    if (!buf || !sha) {
        st = HS_ERR_NOMEM;
        goto out;
    }

    encode_header(h, hdr); /* placeholder; rewritten once the hash is known */
    if (fwrite(hdr, 1, sizeof hdr, out) != sizeof hdr) {
        st = HS_ERR_IO;
        goto out;
    }
    size_t n;
    while ((n = fread(buf, 1, HS_COPY_CHUNK, in)) > 0) {
        hs_sha256_update(sha, buf, n);
        xor_buf(buf, n, h->size);
        h->size += n;
        if (fwrite(buf, 1, n, out) != n) {
            st = HS_ERR_IO;
            goto out;
        }
    }
    if (ferror(in)) {
        st = HS_ERR_IO;
        goto out;
    }
    int rc = hs_sha256_end(sha, h->sha256);
    sha = NULL;
    if (rc != 0) {
        st = HS_ERR_INIT;
        goto out;
    }
    encode_header(h, hdr);
    if (fseek(out, 0, SEEK_SET) != 0 || fwrite(hdr, 1, sizeof hdr, out) != sizeof hdr) st = HS_ERR_IO;

out:
    if (sha) hs_sha256_abort(sha);
    free(buf);
    fclose(in);
    if (fclose(out) != 0 && st == HS_OK) st = HS_ERR_IO;
    if (st != HS_OK) hs_plat_unlink(dest);
    return st;
}

hs_status hs_quarantine_ex(const char *path, const char *vault_dir, char out_vault_name[64], char out_sha256[65]) {
    if (!path || !*path || !vault_dir || !*vault_dir || !out_vault_name) return HS_ERR_ARGS;
    out_vault_name[0] = '\0';
    if (out_sha256) out_sha256[0] = '\0';

    hs_plat_stat st;
    if (hs_plat_lstat_path(path, &st) != 0) return HS_ERR_IO;
    if (!st.exists) return HS_ERR_NOT_FOUND;
    if (!st.is_regular || st.is_link) return HS_ERR_ARGS;

    if (hs_plat_mkdir_private(vault_dir) != 0) return HS_ERR_IO;

    char name[HS_UUID_LEN + 1];
    if (make_uuid(name) != 0) return HS_ERR_INIT;
    char *dest = join(vault_dir, name);
    if (!dest) return HS_ERR_NOMEM;

    vault_header h;
    hs_status rc = encode_into(path, dest, st.mode, &h);
    if (rc == HS_OK) rc = verify_item(dest, &h);
    if (rc == HS_OK && hs_plat_unlink(path) != 0) rc = HS_ERR_IO; /* e.g. no permission to delete */
    if (rc == HS_OK) {
        hs_plat_make_private_noexec(dest);
        memcpy(out_vault_name, name, HS_UUID_LEN + 1);
        if (out_sha256) hs_hex32(h.sha256, out_sha256);
    } else {
        hs_plat_unlink(dest); /* the original stays where it was */
    }
    free(dest);
    return rc;
}

hs_status hs_quarantine(const char *path, const char *vault_dir, char out_vault_name[64]) {
    return hs_quarantine_ex(path, vault_dir, out_vault_name, NULL);
}

/* Decodes the payload of `in` (positioned after the header) into `dest_path`. */
static hs_status decode_to(FILE *in, const vault_header *h, const char *dest_path) {
    FILE *out = hs_plat_fopen(dest_path, "wbx");
    if (!out) {
        int e = hs_plat_last_error();
        return e == EEXIST ? HS_ERR_EXISTS : HS_ERR_IO;
    }
    hs_status st = HS_OK;
    unsigned char *buf = (unsigned char *)malloc(HS_COPY_CHUNK);
    void *sha = hs_sha256_begin();
    uint64_t off = 0;
    if (!buf || !sha) {
        st = HS_ERR_NOMEM;
        goto out;
    }
    size_t n;
    while ((n = fread(buf, 1, HS_COPY_CHUNK, in)) > 0) {
        xor_buf(buf, n, off);
        off += n;
        hs_sha256_update(sha, buf, n);
        if (fwrite(buf, 1, n, out) != n) {
            st = HS_ERR_IO;
            goto out;
        }
    }
    if (ferror(in)) {
        st = HS_ERR_IO;
        goto out;
    }
    unsigned char md[32];
    int rc = hs_sha256_end(sha, md);
    sha = NULL;
    if (rc != 0 || off != h->size || memcmp(md, h->sha256, 32) != 0) st = HS_ERR_VERIFY;
out:
    if (sha) hs_sha256_abort(sha);
    free(buf);
    if (fclose(out) != 0 && st == HS_OK) st = HS_ERR_IO;
    if (st != HS_OK) {
        hs_plat_unlink(dest_path);
    } else if (h->mode) {
        hs_plat_chmod(dest_path, h->mode);
    }
    return st;
}

hs_status hs_restore(const char *vault_dir, const char *vault_name, const char *dest_path) {
    if (!vault_dir || !*vault_dir || !dest_path || !*dest_path) return HS_ERR_ARGS;
    if (!valid_vault_name(vault_name)) return HS_ERR_ARGS;

    char *src = join(vault_dir, vault_name);
    if (!src) return HS_ERR_NOMEM;

    hs_status rc;
    hs_plat_stat st, dst;
    if (hs_plat_stat_path(src, &st) != 0) {
        rc = HS_ERR_IO;
    } else if (!st.exists) {
        rc = HS_ERR_NOT_FOUND;
    } else if (hs_plat_lstat_path(dest_path, &dst) == 0 && dst.exists) {
        rc = HS_ERR_EXISTS;
    } else {
        FILE *in = hs_plat_fopen(src, "rb");
        if (!in) {
            rc = HS_ERR_IO;
        } else {
            unsigned char hdr[HS_VAULT_HEADER];
            vault_header h;
            memset(&h, 0, sizeof h); /* only read when decode_header succeeded; silences MSVC C4701 */
            int encoded = fread(hdr, 1, sizeof hdr, in) == sizeof hdr && decode_header(hdr, &h);
            if (encoded) {
                rc = h.version == HS_VAULT_VERSION ? decode_to(in, &h, dest_path) : HS_ERR_VERIFY;
                fclose(in);
                if (rc == HS_OK) hs_plat_unlink(src);
            } else {
                fclose(in);
                rc = move_file(src, dest_path); /* Phase 1 item: plain file */
            }
        }
    }
    free(src);
    return rc;
}

hs_status hs_vault_delete(const char *vault_dir, const char *vault_name) {
    if (!vault_dir || !*vault_dir) return HS_ERR_ARGS;
    if (!valid_vault_name(vault_name)) return HS_ERR_ARGS;
    char *p = join(vault_dir, vault_name);
    if (!p) return HS_ERR_NOMEM;
    int rc = hs_plat_unlink(p);
    free(p);
    if (rc == 0) return HS_OK;
    return rc == ENOENT ? HS_ERR_NOT_FOUND : HS_ERR_IO;
}
