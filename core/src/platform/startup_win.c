/* startup_win.c — startup items and Authenticode checks on Windows.
 *
 *   Run / RunOnce   HKCU, HKLM and HKLM\...\WOW6432Node; disabled state from
 *                   Explorer\StartupApproved (what Task Manager toggles)
 *   Startup folders the user's and the common one; shortcuts are resolved
 *   Scheduled tasks every folder of Task Scheduler, exec actions only
 *
 * Signatures: WinVerifyTrust on the file; files without an embedded
 * signature (most of Windows itself) are looked up in the system catalogs. */
#if defined(_WIN32)

#define COBJMACROS
/* winsock2.h before windows.h: the full windows.h pulls in the old winsock.h,
 * which clashes with the winsock2.h that clamav.h (via internal.h) includes. */
#include <winsock2.h>
#include <windows.h>
#include <objbase.h>
#include <oleauto.h>
#include <initguid.h>
#include <knownfolders.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <bcrypt.h>
#include <taskschd.h>
#include <wincrypt.h>
#include <wintrust.h>
#include <softpub.h>
#include <mscat.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

#include "../internal.h"
#include "platform.h"
#include "win_util.h"

#define RUN_KEY      L"Software\\Microsoft\\Windows\\CurrentVersion\\Run"
#define RUNONCE_KEY  L"Software\\Microsoft\\Windows\\CurrentVersion\\RunOnce"
#define RUN_KEY32    L"Software\\WOW6432Node\\Microsoft\\Windows\\CurrentVersion\\Run"
#define RUNONCE_KEY32 L"Software\\WOW6432Node\\Microsoft\\Windows\\CurrentVersion\\RunOnce"
#define APPROVED     L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\"

/* ------------------------------------------------------------ helpers ---- */

static wchar_t *expand(const wchar_t *s) {
    DWORD n = ExpandEnvironmentStringsW(s, NULL, 0);
    if (n == 0) return _wcsdup(s);
    wchar_t *out = (wchar_t *)malloc(n * sizeof(wchar_t));
    if (out && ExpandEnvironmentStringsW(s, out, n) == 0) {
        free(out);
        return _wcsdup(s);
    }
    return out;
}

static char *env_utf8(const wchar_t *name) {
    wchar_t buf[MAX_PATH * 2];
    DWORD n = GetEnvironmentVariableW(name, buf, (DWORD)(sizeof buf / sizeof buf[0]));
    if (n == 0 || n >= sizeof buf / sizeof buf[0]) return NULL;
    return hs_win_narrow(buf);
}

static int is_file_w(const wchar_t *p) {
    DWORD a = GetFileAttributesW(p);
    return a != INVALID_FILE_ATTRIBUTES && !(a & FILE_ATTRIBUTE_DIRECTORY);
}

static int has_sep_w(const wchar_t *s) { return wcschr(s, L'\\') != NULL || wcschr(s, L'/') != NULL; }

static char *resolve_program_w(wchar_t *prog) {
    if (!has_sep_w(prog)) {
        wchar_t found[MAX_PATH];
        DWORD n = SearchPathW(NULL, prog, L".exe", MAX_PATH, found, NULL);
        if (n > 0 && n < MAX_PATH) return hs_win_narrow(found);
    }
    return hs_win_narrow(prog);
}

char *hs_plat_command_program(const char *command) {
    if (!command || !*command) return NULL;
    wchar_t *raw = hs_win_widen(command);
    if (!raw) return NULL;
    wchar_t *w = expand(raw);
    free(raw);
    if (!w) return NULL;
    wchar_t *s = w;
    while (*s == L' ' || *s == L'\t') s++;
    char *out = NULL;
    if (*s == L'"') {
        wchar_t *end = wcschr(s + 1, L'"');
        if (end) *end = L'\0';
        out = resolve_program_w(s + 1);
    } else {
        /* Unquoted paths with spaces: take the shortest prefix that names a
         * file ("C:\Program Files\X\x.exe -a" -> "C:\Program Files\X\x.exe"). */
        size_t len = wcslen(s);
        for (size_t i = 1; i <= len && !out; i++) {
            if (s[i] != L' ' && s[i] != L'\0') continue;
            wchar_t saved = s[i];
            s[i] = L'\0';
            if (is_file_w(s)) out = hs_win_narrow(s);
            s[i] = saved;
        }
        if (!out) {
            wchar_t *sp = wcschr(s, L' ');
            if (sp) *sp = L'\0';
            out = resolve_program_w(s);
        }
    }
    free(w);
    return out;
}

uint32_t hs_plat_location_flags(const char *path) {
    uint32_t f = 0;
    if (!path || !*path) return 0;
    static const wchar_t *const user_vars[] = { L"USERPROFILE", L"PUBLIC" };
    static const wchar_t *const temp_vars[] = { L"TEMP", L"TMP" };
    for (size_t i = 0; i < sizeof user_vars / sizeof user_vars[0]; i++) {
        char *d = env_utf8(user_vars[i]);
        if (d && hs_plat_path_has_prefix(path, d)) f |= HS_FLAG_USER_FOLDER;
        free(d);
    }
    for (size_t i = 0; i < sizeof temp_vars / sizeof temp_vars[0]; i++) {
        char *d = env_utf8(temp_vars[i]);
        if (d && hs_plat_path_has_prefix(path, d)) f |= HS_FLAG_TEMP_FOLDER;
        free(d);
    }
    char *root = env_utf8(L"SystemRoot");
    if (root) {
        size_t n = strlen(root) + 8;
        char *t = (char *)malloc(n);
        if (t) {
            snprintf(t, n, "%s\\Temp", root);
            if (hs_plat_path_has_prefix(path, t)) f |= HS_FLAG_TEMP_FOLDER;
            free(t);
        }
        free(root);
    }
    /* Hidden: a dot-folder, or the hidden attribute on the file or its folder. */
    for (const char *p = path; *p; p++) {
        if ((p == path || p[-1] == '\\' || p[-1] == '/') && p[0] == '.' && p[1] && p[1] != '.' && p[1] != '\\') {
            f |= HS_FLAG_HIDDEN;
        }
    }
    wchar_t *w = hs_win_widen(path);
    if (w) {
        DWORD a = GetFileAttributesW(w);
        if (a != INVALID_FILE_ATTRIBUTES && (a & FILE_ATTRIBUTE_HIDDEN)) f |= HS_FLAG_HIDDEN;
        wchar_t *slash = wcsrchr(w, L'\\');
        if (slash && slash > w + 3) {
            *slash = L'\0';
            a = GetFileAttributesW(w);
            if (a != INVALID_FILE_ATTRIBUTES && (a & FILE_ATTRIBUTE_HIDDEN)) f |= HS_FLAG_HIDDEN;
        }
        free(w);
    }
    return f;
}

int hs_plat_is_interpreter(const char *program) {
    static const char *const names[] = { "cmd.exe",     "powershell.exe", "pwsh.exe",     "wscript.exe",
                                         "cscript.exe", "mshta.exe",      "rundll32.exe", "regsvr32.exe",
                                         "bitsadmin.exe", "certutil.exe", "python.exe",   "pythonw.exe",
                                         "node.exe",    "conhost.exe",    "forfiles.exe", "msbuild.exe" };
    if (!program) return 0;
    const char *base = program;
    for (const char *p = program; *p; p++) {
        if (*p == '\\' || *p == '/') base = p + 1;
    }
    for (size_t i = 0; i < sizeof names / sizeof names[0]; i++) {
        if (_stricmp(base, names[i]) == 0) return 1;
    }
    return 0;
}

/* ------------------------------------------------------------ signatures - */

static void signer_from_state(HANDLE state, char *signer, uint32_t cap) {
    CRYPT_PROVIDER_DATA *pd = WTHelperProvDataFromStateData(state);
    CRYPT_PROVIDER_SGNR *sg = pd ? WTHelperGetProvSignerFromChain(pd, 0, FALSE, 0) : NULL;
    if (!sg || sg->csCertChain == 0 || !sg->pasCertChain || !sg->pasCertChain[0].pCert) return;
    wchar_t name[256];
    if (CertGetNameStringW(sg->pasCertChain[0].pCert, CERT_NAME_SIMPLE_DISPLAY_TYPE, 0, NULL, name, 256) > 1) {
        char *u = hs_win_narrow(name);
        if (u) snprintf(signer, cap, "%s", u);
        free(u);
    }
}

/* Runs WinVerifyTrust; fills `signer` on success. */
static LONG verify(WINTRUST_DATA *wd, char *signer, uint32_t cap) {
    GUID action = WINTRUST_ACTION_GENERIC_VERIFY_V2;
    wd->cbStruct = sizeof *wd;
    wd->dwUIChoice = WTD_UI_NONE;
    wd->fdwRevocationChecks = WTD_REVOKE_NONE;
    wd->dwStateAction = WTD_STATEACTION_VERIFY;
    wd->dwProvFlags = WTD_CACHE_ONLY_URL_RETRIEVAL;
    LONG st = WinVerifyTrust((HWND)INVALID_HANDLE_VALUE, &action, wd);
    if (st == ERROR_SUCCESS && signer && cap) signer_from_state(wd->hWVTStateData, signer, cap);
    wd->dwStateAction = WTD_STATEACTION_CLOSE;
    WinVerifyTrust((HWND)INVALID_HANDLE_VALUE, &action, wd);
    return st;
}

/* Looks the file up in the system catalogs by one hash algorithm. 1 if it
 * is in a catalog (and *status holds the verification result). */
static int verify_catalog_alg(HANDLE f, const wchar_t *path, const wchar_t *alg, char *signer, uint32_t cap,
                              LONG *status) {
    int found = 0;
    HCATADMIN admin = NULL;
    if (!CryptCATAdminAcquireContext2(&admin, NULL, alg, NULL, 0)) return 0;
    LARGE_INTEGER zero;
    zero.QuadPart = 0;
    SetFilePointerEx(f, zero, NULL, FILE_BEGIN); /* the previous attempt read through the handle */
    DWORD len = 0;
    CryptCATAdminCalcHashFromFileHandle2(admin, f, &len, NULL, 0);
    BYTE *hash = len ? (BYTE *)malloc(len) : NULL;
    if (hash && CryptCATAdminCalcHashFromFileHandle2(admin, f, &len, hash, 0)) {
        HCATINFO cat = CryptCATAdminEnumCatalogFromHash(admin, hash, len, 0, NULL);
        if (cat) {
            CATALOG_INFO ci;
            memset(&ci, 0, sizeof ci);
            ci.cbStruct = sizeof ci;
            if (CryptCATCatalogInfoFromContext(cat, &ci, 0)) {
                wchar_t tag[2 * 64 + 1];
                DWORD n = len > 64 ? 64 : len;
                for (DWORD i = 0; i < n; i++) swprintf(tag + 2 * i, 3, L"%02X", hash[i]);
                tag[2 * n] = L'\0';
                WINTRUST_CATALOG_INFO wc;
                memset(&wc, 0, sizeof wc);
                wc.cbStruct = sizeof wc;
                wc.pcwszCatalogFilePath = ci.wszCatalogFile;
                wc.pcwszMemberFilePath = path;
                wc.pcwszMemberTag = tag;
                wc.pbCalculatedFileHash = hash;
                wc.cbCalculatedFileHash = len;
                wc.hMemberFile = f;
                /* Without it WinVerifyTrust re-hashes the member with SHA-1
                 * and a SHA-256 catalog entry never matches. */
                wc.hCatAdmin = admin;
                WINTRUST_DATA wd;
                memset(&wd, 0, sizeof wd);
                wd.dwUnionChoice = WTD_CHOICE_CATALOG;
                wd.pCatalog = &wc;
                *status = verify(&wd, signer, cap);
                found = 1;
            }
            CryptCATAdminReleaseCatalogContext(admin, cat, 0);
        }
    }
    free(hash);
    CryptCATAdminReleaseContext(admin, 0);
    return found;
}

/* Catalog-signed files (most of Windows): 1 if verified, 0 if not in a catalog.
 * Catalogs index files by SHA-256 or, still for many system files, SHA-1
 * (NULL algorithm), so both are tried, like sigcheck does. */
static int verify_catalog(const wchar_t *path, char *signer, uint32_t cap, LONG *status) {
    HANDLE f = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL,
                           OPEN_EXISTING, 0, NULL);
    if (f == INVALID_HANDLE_VALUE) return 0;
    int found = verify_catalog_alg(f, path, BCRYPT_SHA256_ALGORITHM, signer, cap, status);
    if (!found || *status != ERROR_SUCCESS) {
        LONG sha1_status = 0;
        if (verify_catalog_alg(f, path, NULL, signer, cap, &sha1_status)) {
            found = 1;
            *status = sha1_status;
        }
    }
    CloseHandle(f);
    return found;
}

static int is_microsoft_windows(const char *signer) {
    return _strnicmp(signer, "Microsoft Windows", 17) == 0;
}

hs_status hs_plat_code_signature(const char *path, int *out_status, char *signer, uint32_t signer_cap) {
    *out_status = HS_SIG_UNKNOWN;
    char local[256] = { 0 };
    wchar_t *w = hs_win_widen(path);
    if (!w) return HS_ERR_NOMEM;

    WINTRUST_FILE_INFO fi;
    memset(&fi, 0, sizeof fi);
    fi.cbStruct = sizeof fi;
    fi.pcwszFilePath = w;
    WINTRUST_DATA wd;
    memset(&wd, 0, sizeof wd);
    wd.dwUnionChoice = WTD_CHOICE_FILE;
    wd.pFile = &fi;
    LONG st = verify(&wd, local, sizeof local);

    if (st == TRUST_E_NOSIGNATURE || st == TRUST_E_SUBJECT_FORM_UNKNOWN || st == TRUST_E_PROVIDER_UNKNOWN) {
        LONG cst = 0;
        if (verify_catalog(w, local, sizeof local, &cst)) st = cst;
    }
    free(w);

    if (st == ERROR_SUCCESS) {
        *out_status = local[0] && is_microsoft_windows(local) ? HS_SIG_SYSTEM : HS_SIG_SIGNED;
    } else if (st == TRUST_E_NOSIGNATURE || st == TRUST_E_SUBJECT_FORM_UNKNOWN || st == TRUST_E_PROVIDER_UNKNOWN) {
        *out_status = HS_SIG_UNSIGNED;
    } else {
        *out_status = HS_SIG_INVALID; /* bad digest, distrusted or revoked certificate, ... */
    }
    if (signer && signer_cap) snprintf(signer, signer_cap, "%s", *out_status >= HS_SIG_SIGNED ? local : "");
    return HS_OK;
}

/* ------------------------------------------------------------ registry --- */

/* StartupApproved values: first byte even = enabled, odd = disabled. */
static int approved_enabled(HKEY root, const wchar_t *sub, const wchar_t *value) {
    if (!sub) return 1;
    wchar_t key[256];
    swprintf(key, 256, L"%ls%ls", APPROVED, sub);
    BYTE data[16];
    DWORD size = sizeof data;
    if (RegGetValueW(root, key, value, RRF_RT_REG_BINARY, NULL, data, &size) != ERROR_SUCCESS || size < 1) return 1;
    return (data[0] & 1) == 0;
}

static void scan_run_key(hs_startup_vec *v, HKEY root, const char *root_name, const wchar_t *subkey, int kind,
                         const wchar_t *approved_sub) {
    HKEY h;
    if (RegOpenKeyExW(root, subkey, 0, KEY_READ | KEY_WOW64_64KEY, &h) != ERROR_SUCCESS) return;
    DWORD max_name = 0, max_data = 0;
    RegQueryInfoKeyW(h, NULL, NULL, NULL, NULL, NULL, NULL, NULL, &max_name, &max_data, NULL, NULL);
    wchar_t *name = (wchar_t *)malloc((max_name + 2) * sizeof(wchar_t));
    BYTE *data = (BYTE *)malloc(max_data + 4);
    char *key_utf8 = hs_win_narrow(subkey);
    if (!name || !data || !key_utf8) v->oom = 1;
    for (DWORD i = 0; name && data && key_utf8; i++) {
        DWORD nlen = max_name + 1, dlen = max_data, type = 0;
        LONG rc = RegEnumValueW(h, i, name, &nlen, NULL, &type, data, &dlen);
        if (rc == ERROR_NO_MORE_ITEMS) break;
        if (rc != ERROR_SUCCESS || (type != REG_SZ && type != REG_EXPAND_SZ)) continue;
        data[dlen] = 0;
        data[dlen + 1] = 0;
        wchar_t *cmd = expand((const wchar_t *)data);

        hs_startup_item it;
        memset(&it, 0, sizeof it);
        it.kind = kind;
        it.system_wide = root == HKEY_LOCAL_MACHINE;
        it.enabled = approved_enabled(root, approved_sub, name);
        it.name = hs_win_narrow(name);
        size_t ln = strlen(root_name) + strlen(key_utf8) + 2;
        it.location = (char *)malloc(ln);
        if (it.location) snprintf(it.location, ln, "%s\\%s", root_name, key_utf8);
        it.command = cmd ? hs_win_narrow(cmd) : NULL;
        free(cmd);
        hs_startup_add(v, &it);
    }
    free(name);
    free(data);
    free(key_utf8);
    RegCloseKey(h);
}

/* ------------------------------------------------------------ folders ---- */

static int resolve_shortcut(const wchar_t *lnk, wchar_t *target, wchar_t *args) {
    IShellLinkW *link = NULL;
    IPersistFile *pf = NULL;
    int ok = 0;
    target[0] = args[0] = L'\0';
    if (FAILED(CoCreateInstance(&CLSID_ShellLink, NULL, CLSCTX_INPROC_SERVER, &IID_IShellLinkW, (void **)&link))) return 0;
    if (SUCCEEDED(IShellLinkW_QueryInterface(link, &IID_IPersistFile, (void **)&pf)) &&
        SUCCEEDED(IPersistFile_Load(pf, lnk, STGM_READ)) &&
        SUCCEEDED(IShellLinkW_GetPath(link, target, MAX_PATH, NULL, SLGP_RAWPATH))) {
        IShellLinkW_GetArguments(link, args, 1024);
        ok = target[0] != L'\0';
    }
    if (pf) IPersistFile_Release(pf);
    IShellLinkW_Release(link);
    return ok;
}

static void scan_startup_folder(hs_startup_vec *v, REFKNOWNFOLDERID id, int system_wide) {
    PWSTR dir = NULL;
    if (FAILED(SHGetKnownFolderPath(id, 0, NULL, &dir)) || !dir) return;
    wchar_t pattern[MAX_PATH + 4];
    swprintf(pattern, MAX_PATH + 4, L"%ls\\*", dir);
    WIN32_FIND_DATAW fd;
    HANDLE f = FindFirstFileW(pattern, &fd);
    if (f != INVALID_HANDLE_VALUE) {
        do {
            if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) continue;
            if (_wcsicmp(fd.cFileName, L"desktop.ini") == 0) continue;
            wchar_t full[MAX_PATH * 2];
            swprintf(full, MAX_PATH * 2, L"%ls\\%ls", dir, fd.cFileName);

            hs_startup_item it;
            memset(&it, 0, sizeof it);
            it.kind = HS_STARTUP_FOLDER;
            it.system_wide = system_wide;
            it.enabled = approved_enabled(system_wide ? HKEY_LOCAL_MACHINE : HKEY_CURRENT_USER, L"StartupFolder",
                                          fd.cFileName);
            it.location = hs_win_narrow(full);
            wchar_t name[MAX_PATH];
            wcsncpy(name, fd.cFileName, MAX_PATH - 1);
            name[MAX_PATH - 1] = L'\0';
            size_t n = wcslen(name);
            if (n > 4 && _wcsicmp(name + n - 4, L".lnk") == 0) {
                name[n - 4] = L'\0';
                wchar_t target[MAX_PATH], args[1024];
                if (resolve_shortcut(full, target, args)) {
                    wchar_t *t = expand(target);
                    if (t) {
                        it.program = hs_win_narrow(t);
                        size_t cl = wcslen(t) + wcslen(args) + 4;
                        wchar_t *cmd = (wchar_t *)malloc(cl * sizeof(wchar_t));
                        if (cmd) {
                            swprintf(cmd, cl, args[0] ? L"\"%ls\" %ls" : L"\"%ls\"%ls", t, args);
                            it.command = hs_win_narrow(cmd);
                            free(cmd);
                        }
                        free(t);
                    }
                }
            } else {
                it.program = hs_win_narrow(full);
                it.command = hs_win_narrow(full);
            }
            it.name = hs_win_narrow(name);
            hs_startup_add(v, &it);
        } while (FindNextFileW(f, &fd));
        FindClose(f);
    }
    CoTaskMemFree(dir);
}

/* ------------------------------------------------------------ tasks ------ */

static void add_task(hs_startup_vec *v, IRegisteredTask *task) {
    BSTR name = NULL, path = NULL;
    VARIANT_BOOL enabled = VARIANT_TRUE;
    ITaskDefinition *def = NULL;
    IActionCollection *acts = NULL;
    IRegisteredTask_get_Name(task, &name);
    IRegisteredTask_get_Path(task, &path);
    IRegisteredTask_get_Enabled(task, &enabled);
    if (SUCCEEDED(IRegisteredTask_get_Definition(task, &def)) && def &&
        SUCCEEDED(ITaskDefinition_get_Actions(def, &acts)) && acts) {
        LONG n = 0;
        IActionCollection_get_Count(acts, &n);
        for (LONG i = 1; i <= n; i++) {
            IAction *a = NULL;
            TASK_ACTION_TYPE type;
            if (FAILED(IActionCollection_get_Item(acts, i, &a)) || !a) continue;
            IExecAction *ex = NULL;
            if (SUCCEEDED(IAction_get_Type(a, &type)) && type == TASK_ACTION_EXEC &&
                SUCCEEDED(IAction_QueryInterface(a, &IID_IExecAction, (void **)&ex)) && ex) {
                BSTR exe = NULL, args = NULL;
                IExecAction_get_Path(ex, &exe);
                IExecAction_get_Arguments(ex, &args);
                if (exe && exe[0]) {
                    wchar_t *prog = expand(exe[0] == L'"' ? exe + 1 : exe);
                    if (prog) {
                        size_t pl = wcslen(prog);
                        if (pl && prog[pl - 1] == L'"') prog[pl - 1] = L'\0';
                    }
                    wchar_t *xargs = args ? expand(args) : NULL;
                    hs_startup_item it;
                    memset(&it, 0, sizeof it);
                    it.kind = HS_STARTUP_SCHEDULED_TASK;
                    it.system_wide = 1;
                    it.enabled = enabled == VARIANT_TRUE;
                    it.name = name ? hs_win_narrow(name) : NULL;
                    it.location = path ? hs_win_narrow(path) : NULL;
                    if (prog) {
                        char *p = hs_win_narrow(prog);
                        if (p && !strchr(p, '\\') && !strchr(p, '/')) {
                            char *resolved = hs_plat_command_program(p);
                            free(p);
                            p = resolved;
                        }
                        it.program = p;
                        size_t cl = wcslen(prog) + (xargs ? wcslen(xargs) : 0) + 4;
                        wchar_t *cmd = (wchar_t *)malloc(cl * sizeof(wchar_t));
                        if (cmd) {
                            swprintf(cmd, cl, L"\"%ls\"%ls%ls", prog, xargs && xargs[0] ? L" " : L"", xargs ? xargs : L"");
                            it.command = hs_win_narrow(cmd);
                            free(cmd);
                        }
                    }
                    free(prog);
                    free(xargs);
                    hs_startup_add(v, &it);
                }
                if (exe) SysFreeString(exe);
                if (args) SysFreeString(args);
                IExecAction_Release(ex);
            }
            IAction_Release(a);
        }
        IActionCollection_Release(acts);
    }
    if (def) ITaskDefinition_Release(def);
    if (name) SysFreeString(name);
    if (path) SysFreeString(path);
}

static void scan_task_folder(hs_startup_vec *v, ITaskFolder *folder, int depth) {
    if (depth > 16) return;
    IRegisteredTaskCollection *tasks = NULL;
    if (SUCCEEDED(ITaskFolder_GetTasks(folder, TASK_ENUM_HIDDEN, &tasks)) && tasks) {
        LONG n = 0;
        IRegisteredTaskCollection_get_Count(tasks, &n);
        for (LONG i = 1; i <= n; i++) {
            VARIANT idx;
            VariantInit(&idx);
            idx.vt = VT_I4;
            idx.lVal = i;
            IRegisteredTask *t = NULL;
            if (SUCCEEDED(IRegisteredTaskCollection_get_Item(tasks, idx, &t)) && t) {
                add_task(v, t);
                IRegisteredTask_Release(t);
            }
        }
        IRegisteredTaskCollection_Release(tasks);
    }
    ITaskFolderCollection *subs = NULL;
    if (SUCCEEDED(ITaskFolder_GetFolders(folder, 0, &subs)) && subs) {
        LONG n = 0;
        ITaskFolderCollection_get_Count(subs, &n);
        for (LONG i = 1; i <= n; i++) {
            VARIANT idx;
            VariantInit(&idx);
            idx.vt = VT_I4;
            idx.lVal = i;
            ITaskFolder *sub = NULL;
            if (SUCCEEDED(ITaskFolderCollection_get_Item(subs, idx, &sub)) && sub) {
                BSTR p = NULL;
                ITaskFolder_get_Path(sub, &p);
                /* Windows' own maintenance tasks: hundreds of them, all Microsoft. */
                int skip = p && _wcsnicmp(p, L"\\Microsoft\\Windows", 18) == 0;
                if (p) SysFreeString(p);
                if (!skip) scan_task_folder(v, sub, depth + 1);
                ITaskFolder_Release(sub);
            }
        }
        ITaskFolderCollection_Release(subs);
    }
}

static void scan_tasks(hs_startup_vec *v) {
    ITaskService *svc = NULL;
    if (FAILED(CoCreateInstance(&CLSID_TaskScheduler, NULL, CLSCTX_INPROC_SERVER, &IID_ITaskService, (void **)&svc)) || !svc) {
        return;
    }
    VARIANT empty;
    VariantInit(&empty);
    if (SUCCEEDED(ITaskService_Connect(svc, empty, empty, empty, empty))) {
        BSTR root = SysAllocString(L"\\");
        ITaskFolder *folder = NULL;
        if (root && SUCCEEDED(ITaskService_GetFolder(svc, root, &folder)) && folder) {
            scan_task_folder(v, folder, 0);
            ITaskFolder_Release(folder);
        }
        if (root) SysFreeString(root);
    }
    ITaskService_Release(svc);
}

/* ------------------------------------------------------------ public ----- */

hs_status hs_plat_startup_collect(hs_startup_vec *v) {
    HRESULT hr = CoInitializeEx(NULL, COINIT_MULTITHREADED);
    int uninit = hr == S_OK || hr == S_FALSE; /* RPC_E_CHANGED_MODE: already set up by the host */

    scan_run_key(v, HKEY_CURRENT_USER, "HKCU", RUN_KEY, HS_STARTUP_RUN_KEY, L"Run");
    scan_run_key(v, HKEY_CURRENT_USER, "HKCU", RUNONCE_KEY, HS_STARTUP_RUNONCE_KEY, NULL);
    scan_run_key(v, HKEY_LOCAL_MACHINE, "HKLM", RUN_KEY, HS_STARTUP_RUN_KEY, L"Run");
    scan_run_key(v, HKEY_LOCAL_MACHINE, "HKLM", RUNONCE_KEY, HS_STARTUP_RUNONCE_KEY, NULL);
    scan_run_key(v, HKEY_LOCAL_MACHINE, "HKLM", RUN_KEY32, HS_STARTUP_RUN_KEY, L"Run32");
    scan_run_key(v, HKEY_LOCAL_MACHINE, "HKLM", RUNONCE_KEY32, HS_STARTUP_RUNONCE_KEY, NULL);
    scan_startup_folder(v, &FOLDERID_Startup, 0);
    scan_startup_folder(v, &FOLDERID_CommonStartup, 1);
    scan_tasks(v);

    if (uninit) CoUninitialize();
    return HS_OK;
}

#endif /* _WIN32 */
