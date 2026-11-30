import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import 'bindings.g.dart';
import 'library.dart';
import 'native_util.dart';
import 'types.dart';

/// Stateless helpers around hs_core. File operations run on a short-lived
/// isolate so large files never block the caller.
abstract final class HsCore {
  /// Version string of the native core.
  static String get version => cString(hsBindings.hs_version()) ?? '';

  /// SHA-256 of a file as lowercase hex.
  static Future<String> sha256File(String path) => Isolate.run(() => sha256FileSync(path));

  static String sha256FileSync(String path) {
    final out = calloc<Char>(65);
    try {
      final rc = withCString(path, (p) => hsBindings.hs_sha256_file(p, out));
      _check(rc, path);
      return cString(out)!;
    } finally {
      calloc.free(out);
    }
  }

  /// Encodes [path] into [vaultDir], verifies the copy and deletes the
  /// original. Returns the vault item name and the file's SHA-256.
  static Future<HsVaultEntry> quarantine(String path, String vaultDir) =>
      Isolate.run(() => quarantineSync(path, vaultDir));

  static HsVaultEntry quarantineSync(String path, String vaultDir) {
    final name = calloc<Char>(64);
    final sha = calloc<Char>(65);
    try {
      final rc = withCString(path, (p) => withCString(vaultDir, (v) => hsBindings.hs_quarantine_ex(p, v, name, sha)));
      _check(rc, path);
      return HsVaultEntry(cString(name)!, cString(sha)!);
    } finally {
      calloc.free(name);
      calloc.free(sha);
    }
  }

  /// Decodes a vault item to [destPath], checks its hash and removes it from
  /// the vault. Throws [HsException] with [HsStatus.alreadyExists] if
  /// something is already at [destPath].
  static Future<void> restore(String vaultDir, String vaultName, String destPath) =>
      Isolate.run(() => restoreSync(vaultDir, vaultName, destPath));

  static void restoreSync(String vaultDir, String vaultName, String destPath) {
    final rc = withCString(
      vaultDir,
      (v) => withCString(vaultName, (n) => withCString(destPath, (d) => hsBindings.hs_restore(v, n, d))),
    );
    _check(rc, destPath);
  }

  /// Permanently deletes a vault item.
  static Future<void> vaultDelete(String vaultDir, String vaultName) =>
      Isolate.run(() => vaultDeleteSync(vaultDir, vaultName));

  static void vaultDeleteSync(String vaultDir, String vaultName) {
    final rc = withCString(vaultDir, (v) => withCString(vaultName, (n) => hsBindings.hs_vault_delete(v, n)));
    _check(rc, vaultName);
  }

  /// 1 if another app runs full screen (game, presentation), 0 if not,
  /// -1 if this system can't tell (quiet mode, Phase 10).
  static int fullscreenActive() => hsBindings.hs_fullscreen_active();

  /// Number of CPU cores the core sees.
  static int get cpuCount => hsBindings.hs_cpu_count();

  /// Verifies a rule folder against its MANIFEST.sha256. Returns null when it
  /// matches, otherwise the offending file name; throws [HsException]
  /// ([HsStatus.notFound]) when the folder has no manifest.
  static String? verifyRules(String dir) => using((arena) {
    const cap = 512;
    final bad = arena<Char>(cap);
    final rc = withCString(dir, (d) => hsBindings.hs_rules_verify(d, bad, cap));
    if (rc == hs_status.HS_OK) return null;
    if (rc == hs_status.HS_ERR_VERIFY) return cString(bad) ?? 'unknown file';
    throw HsException(HsStatus.fromCode(rc), dir);
  });

  /// True if the core was built with libyara.
  static bool get yaraAvailable => hsBindings.hs_yara_available() != 0;

  /// What starts with the computer (LaunchAgents/Daemons; Run keys, Startup
  /// folders, scheduled tasks), each with its code signature checked.
  /// Throws [HsException] ([HsStatus.unsupported] on other systems).
  static Future<List<HsStartupItem>> startupItems() => Isolate.run(startupItemsSync);

  static List<HsStartupItem> startupItemsSync() => using((arena) {
    final out = arena<Pointer<hs_startup_item>>();
    final count = arena<Int>();
    final rc = hsBindings.hs_startup_list(out, count);
    _check(rc, 'startup items');
    try {
      return [for (var i = 0; i < count.value; i++) _item(out.value[i])];
    } finally {
      hsBindings.hs_startup_list_free(out.value, count.value);
    }
  });

  /// Checks something the caller found itself (macOS Login Items).
  static Future<HsStartupItem> describeStartupItem({
    required HsStartupKind kind,
    required String name,
    String? location,
    String? program,
    String? command,
    bool systemWide = false,
  }) => Isolate.run(
    () => using((arena) {
      Pointer<Char> s(String? v) => v == null ? nullptr : v.toNativeUtf8(allocator: arena).cast();
      final out = arena<Pointer<hs_startup_item>>();
      final rc = hsBindings.hs_startup_describe(
        kind.code,
        systemWide ? 1 : 0,
        s(name),
        s(location),
        s(program),
        s(command),
        out,
      );
      _check(rc, name);
      try {
        return _item(out.value.ref);
      } finally {
        hsBindings.hs_startup_list_free(out.value, 1);
      }
    }),
  );

  /// Code signature of a program or app bundle, with the signer's name.
  static Future<(HsSignatureStatus, String?)> codeSignature(String path) => Isolate.run(
    () => using((arena) {
      final status = arena<Int>();
      const cap = 512;
      final signer = arena<Char>(cap);
      final rc = withCString(path, (p) => hsBindings.hs_code_signature(p, status, signer, cap));
      _check(rc, path);
      final name = cString(signer);
      return (HsSignatureStatus.fromCode(status.value), name == null || name.isEmpty ? null : name);
    }),
  );

  static HsStartupItem _item(hs_startup_item it) => HsStartupItem(
    kind: HsStartupKind.fromCode(it.kind),
    name: cString(it.name) ?? '',
    location: cString(it.location) ?? '',
    systemWide: it.system_wide != 0,
    enabled: it.enabled != 0,
    program: cString(it.program),
    command: cString(it.command),
    programExists: it.program_exists != 0,
    signature: HsSignatureStatus.fromCode(it.signature),
    signer: cString(it.signer),
    flags: HsStartupFlag.fromBits(it.flags),
    suspicious: it.suspicious != 0,
  );

  static void _check(int rc, String context) {
    if (rc != hs_status.HS_OK) throw HsException(HsStatus.fromCode(rc), context);
  }
}
