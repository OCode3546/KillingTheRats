import 'dart:io';

import 'package:path/path.dart' as p;

/// What "Uninstall KillingTheRats…" removes (Phase 9).
///
/// macOS has no uninstaller for drag-installed apps, so the app does it
/// itself: protection is stopped, both login items are removed, the data
/// folder is deleted (optionally keeping quarantine and history) and the app
/// moves itself to the Trash. On Windows the Inno Setup uninstaller does the
/// same (installer/windows/KillingTheRats.iss); this class backs the
/// "keep quarantine and history" choice there too via `--uninstall-cleanup`.
class UninstallPlan {
  const UninstallPlan({required this.dataDir, required this.keepQuarantineAndHistory});

  final String dataDir;
  final bool keepQuarantineAndHistory;

  /// Entries of the data folder that survive.
  static const kept = {'quarantine', 'killingtherats.sqlite', 'killingtherats.sqlite-wal', 'killingtherats.sqlite-shm'};

  /// Paths to delete, in order.
  List<String> targets() {
    final dir = Directory(dataDir);
    if (!dir.existsSync()) return const [];
    if (!keepQuarantineAndHistory) return [dataDir];
    return [
      for (final e in dir.listSync(followLinks: false))
        if (!kept.contains(p.basename(e.path))) e.path,
    ]..sort();
  }

  /// Deletes [targets]. Returns the paths that could not be removed.
  List<String> run() {
    final failed = <String>[];
    for (final t in targets()) {
      try {
        final type = FileSystemEntity.typeSync(t, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          Directory(t).deleteSync(recursive: true);
        } else if (type != FileSystemEntityType.notFound) {
          File(t).deleteSync();
        }
      } on FileSystemException {
        failed.add(t);
      }
    }
    return failed;
  }
}

/// The app bundle (macOS) or install folder (Windows) of the running app.
String? appBundlePath({String? executable}) {
  final exe = executable ?? Platform.resolvedExecutable;
  final macos = RegExp(r'^(.*?\.app)/Contents/MacOS/[^/]+$').firstMatch(exe);
  if (macos != null) return macos.group(1);
  return Platform.isWindows ? p.dirname(exe) : null;
}

/// Moves the app bundle to the Trash through Finder (so it can be put back).
Future<bool> moveAppToTrash(String bundle) async {
  if (!Platform.isMacOS) return false;
  final escaped = bundle.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  final r = await Process.run('osascript', ['-e', 'tell application "Finder" to delete POSIX file "$escaped"']);
  return r.exitCode == 0;
}
