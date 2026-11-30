/* walk_posix.c — recursive directory walk with fts(3) (macOS, Linux). */
#if !defined(_WIN32)

#include "platform.h"
#include "hs_core.h"

#include <errno.h>
#include <fts.h>
#include <string.h>
#include <sys/stat.h>

#if defined(__APPLE__) && !defined(SF_DATALESS)
#  define SF_DATALESS 0x40000000 /* iCloud "dataless" placeholder */
#endif

static int is_cloud_placeholder(const struct stat *sb) {
#if defined(__APPLE__)
    return (sb->st_flags & SF_DATALESS) != 0;
#else
    (void)sb;
    return 0;
#endif
}

int hs_plat_walk(const char *root, const hs_walk_opts *opts, hs_walk_cb cb, void *user) {
    /* fts wants a mutable argv. */
    char *argv[2] = { (char *)root, NULL };
    int fts_opts = FTS_NOCHDIR | (opts->follow_symlinks ? FTS_LOGICAL : FTS_PHYSICAL | FTS_COMFOLLOW);

    errno = 0;
    FTS *fts = fts_open(argv, fts_opts, NULL);
    if (!fts) return errno ? errno : EIO;

    int root_err = 0;
    FTSENT *ent;
    while ((ent = fts_read(fts)) != NULL) {
        hs_walk_entry we;
        memset(&we, 0, sizeof we);
        we.path = ent->fts_path;
        we.depth = (int)ent->fts_level;
        hs_walk_action act = HS_WALK_CONTINUE;

        switch (ent->fts_info) {
        case FTS_D:
            if (!opts->recursive && ent->fts_level > 0) {
                fts_set(fts, ent, FTS_SKIP);
                continue;
            }
            we.kind = HS_WALK_DIR;
            act = cb(&we, user);
            if (act == HS_WALK_SKIP) fts_set(fts, ent, FTS_SKIP);
            break;

        case FTS_DP: /* post-order directory: nothing to do */
            continue;

        case FTS_F:
            if (opts->skip_cloud_placeholders && ent->fts_statp && is_cloud_placeholder(ent->fts_statp)) {
                we.kind = HS_WALK_SKIPPED;
                we.code = HS_SKIP_CLOUD_PLACEHOLDER;
            } else {
                we.kind = HS_WALK_FILE;
                we.size = ent->fts_statp ? (uint64_t)ent->fts_statp->st_size : 0;
            }
            act = cb(&we, user);
            break;

        case FTS_SL:
        case FTS_SLNONE:
            we.kind = HS_WALK_SKIPPED;
            we.code = HS_SKIP_SYMLINK;
            act = cb(&we, user);
            break;

        case FTS_DC:
            we.kind = HS_WALK_SKIPPED;
            we.code = HS_SKIP_LOOP;
            act = cb(&we, user);
            break;

        case FTS_DEFAULT:
            we.kind = HS_WALK_SKIPPED;
            we.code = HS_SKIP_SPECIAL;
            act = cb(&we, user);
            break;

        case FTS_DNR:
        case FTS_ERR:
        case FTS_NS:
            if (ent->fts_level == 0 && ent->fts_info != FTS_DNR) {
                root_err = ent->fts_errno ? ent->fts_errno : EIO;
                act = HS_WALK_STOP;
                break;
            }
            we.kind = HS_WALK_ERROR;
            we.code = ent->fts_errno ? ent->fts_errno : EIO;
            act = cb(&we, user);
            break;

        default:
            continue;
        }

        if (act == HS_WALK_STOP) break;
    }

    fts_close(fts);
    return root_err;
}

#endif /* !_WIN32 */
