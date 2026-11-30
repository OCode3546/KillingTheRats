/* hash.c — streaming SHA-256 of a file with OpenSSL EVP. */
#include <openssl/evp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"
#include "platform/platform.h"

#define HS_HASH_CHUNK (256 * 1024)

hs_status hs_sha256_file(const char *path, char out_hex[65]) {
    if (!path || !out_hex) return HS_ERR_ARGS;
    out_hex[0] = '\0';

    FILE *f = hs_plat_fopen(path, "rb");
    if (!f) return HS_ERR_IO;

    unsigned char *buf = (unsigned char *)malloc(HS_HASH_CHUNK);
    EVP_MD_CTX *ctx = EVP_MD_CTX_new();
    hs_status st = HS_OK;
    if (!buf || !ctx) {
        st = HS_ERR_NOMEM;
        goto out;
    }
    if (EVP_DigestInit_ex(ctx, EVP_sha256(), NULL) != 1) {
        st = HS_ERR_INIT;
        goto out;
    }

    size_t n;
    while ((n = fread(buf, 1, HS_HASH_CHUNK, f)) > 0) {
        if (EVP_DigestUpdate(ctx, buf, n) != 1) {
            st = HS_ERR_INIT;
            goto out;
        }
    }
    if (ferror(f)) {
        st = HS_ERR_IO;
        goto out;
    }

    unsigned char md[EVP_MAX_MD_SIZE];
    unsigned int mdlen = 0;
    if (EVP_DigestFinal_ex(ctx, md, &mdlen) != 1 || mdlen != 32) {
        st = HS_ERR_INIT;
        goto out;
    }
    hs_hex32(md, out_hex);

out:
    EVP_MD_CTX_free(ctx);
    free(buf);
    fclose(f);
    return st;
}

void hs_hex32(const unsigned char md[32], char out[65]) {
    static const char hex[] = "0123456789abcdef";
    for (unsigned int i = 0; i < 32; i++) {
        out[i * 2] = hex[md[i] >> 4];
        out[i * 2 + 1] = hex[md[i] & 0xf];
    }
    out[64] = '\0';
}

void *hs_sha256_begin(void) {
    EVP_MD_CTX *ctx = EVP_MD_CTX_new();
    if (!ctx) return NULL;
    if (EVP_DigestInit_ex(ctx, EVP_sha256(), NULL) != 1) {
        EVP_MD_CTX_free(ctx);
        return NULL;
    }
    return ctx;
}

int hs_sha256_update(void *ctx, const void *data, size_t n) {
    return EVP_DigestUpdate((EVP_MD_CTX *)ctx, data, n) == 1 ? 0 : -1;
}

int hs_sha256_end(void *ctx, unsigned char out[32]) {
    unsigned char md[EVP_MAX_MD_SIZE];
    unsigned int len = 0;
    int ok = EVP_DigestFinal_ex((EVP_MD_CTX *)ctx, md, &len) == 1 && len == 32;
    EVP_MD_CTX_free((EVP_MD_CTX *)ctx);
    if (!ok) return -1;
    memcpy(out, md, 32);
    return 0;
}

void hs_sha256_abort(void *ctx) { EVP_MD_CTX_free((EVP_MD_CTX *)ctx); }

int hs_sha256_fd(int fd, unsigned char out[32]) {
    enum { CHUNK = 256 * 1024 };
    unsigned char *buf = (unsigned char *)malloc(CHUNK);
    void *ctx = hs_sha256_begin();
    if (!buf || !ctx) {
        free(buf);
        if (ctx) hs_sha256_abort(ctx);
        return -1;
    }
    uint64_t off = 0;
    for (;;) {
        long long n = hs_plat_pread(fd, buf, CHUNK, off);
        if (n < 0) {
            hs_sha256_abort(ctx);
            free(buf);
            return -1;
        }
        if (n == 0) break;
        hs_sha256_update(ctx, buf, (size_t)n);
        off += (uint64_t)n;
    }
    free(buf);
    return hs_sha256_end(ctx, out);
}
