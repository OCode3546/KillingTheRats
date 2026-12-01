import 'dart:io';

import 'package:path/path.dart' as p;

/// Where KillingTheRats keeps its data.
///   macOS:   ~/Library/Application Support/KillingTheRats/
///   Windows: %LOCALAPPDATA%\KillingTheRats\
class AppPaths {
  const AppPaths(this.root);

  final String root;

  String get signatures => p.join(root, 'db');
  String get quarantine => p.join(root, 'quarantine');
  String get logs => p.join(root, 'logs');

  /// The user's own YARA rules (Phase 7).
  String get userRules => p.join(root, 'rules', 'user');

  /// Known-malware SHA-256 lists; every *.txt here is loaded.
  String get hashLists => p.join(root, 'hashlists');

  /// LaunchAgents the user switched off from the Startup Items screen.
  String get disabledStartup => p.join(root, 'startup-disabled');

  factory AppPaths.forPlatform({Map<String, String>? environment, String? operatingSystem}) {
    final env = environment ?? Platform.environment;
    final os = operatingSystem ?? Platform.operatingSystem;
    switch (os) {
      case 'macos':
        return AppPaths(p.posix.join(env['HOME'] ?? '', 'Library', 'Application Support', 'KillingTheRats'));
      case 'windows':
        final local = env['LOCALAPPDATA'] ?? p.join(env['USERPROFILE'] ?? r'C:\', 'AppData', 'Local');
        return AppPaths(p.windows.join(local, 'KillingTheRats'));
      default:
        final xdg = env['XDG_DATA_HOME'] ?? p.posix.join(env['HOME'] ?? '', '.local', 'share');
        return AppPaths(p.posix.join(xdg, 'KillingTheRats'));
    }
  }

  Future<void> ensureCreated() async {
    for (final d in [root, signatures, logs, userRules, hashLists]) {
      await Directory(d).create(recursive: true);
    }
  }
}
