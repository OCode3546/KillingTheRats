/* startup_none.c — systems without a startup-item scanner yet (Linux:
 * systemd user units and XDG autostart are a stretch goal). */
#if !defined(__APPLE__) && !defined(_WIN32)

#include <string.h>

#include "../internal.h"
#include "platform.h"

hs_status hs_plat_startup_collect(hs_startup_vec *v) {
    (void)v;
    return HS_ERR_UNSUPPORTED;
}

char *hs_plat_command_program(const char *command) {
    if (!command || !*command) return NULL;
    const char *sp = strchr(command, ' ');
    size_t n = sp ? (size_t)(sp - command) : strlen(command);
    char *p = hs_strdup(command);
    if (p) p[n] = '\0';
    return p;
}

uint32_t hs_plat_location_flags(const char *path) {
    uint32_t f = 0;
    if (!path) return 0;
    if (strncmp(path, "/tmp/", 5) == 0 || strncmp(path, "/var/tmp/", 9) == 0) f |= HS_FLAG_TEMP_FOLDER;
    if (strncmp(path, "/home/", 6) == 0) f |= HS_FLAG_USER_FOLDER;
    if (strstr(path, "/.")) f |= HS_FLAG_HIDDEN;
    return f;
}

int hs_plat_is_interpreter(const char *program) {
    (void)program;
    return 0;
}

hs_status hs_plat_code_signature(const char *path, int *out_status, char *signer, uint32_t signer_cap) {
    (void)path;
    (void)signer;
    (void)signer_cap;
    *out_status = HS_SIG_UNKNOWN;
    return HS_ERR_UNSUPPORTED;
}

#endif
