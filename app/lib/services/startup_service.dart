import 'dart:convert';
import 'dart:io';

import 'package:hs_core_ffi/hs_core_ffi.dart';
import 'package:path/path.dart' as p;

import '../models/startup_models.dart';
import 'app_paths.dart';

class StartupException implements Exception {
  const StartupException(this.message);
  final String message;

  @override
  String toString() => message;
}

typedef ProcessRunner = Future<ProcessResult> Function(String executable, List<String> arguments);

Future<ProcessResult> _runProcess(String exe, List<String> args) => Process.run(exe, args);

/// Lists startup items (C core) and switches the ones the user owns on and off.
abstract class StartupService {
  bool get isSupported;

  /// LaunchAgents/Daemons, or Run keys, Startup folders and scheduled tasks,
  /// plus items this app switched off. Throws [StartupException].
  Future<List<StartupItem>> list();

  /// macOS Login Items. Asks System Events, so macOS may first ask the user
  /// to allow that. Empty elsewhere. Throws [StartupException].
  Future<List<StartupItem>> loginItems();

  /// Whether [setEnabled] can change [item] without administrator rights.
  bool canToggle(StartupItem item);

  /// Throws [StartupException].
  Future<void> setEnabled(StartupItem item, bool enabled);
}

const _approvedBase = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved';

/// Real implementation. Turning off works like the OS's own switches:
///  * macOS user LaunchAgent: `launchctl bootout`, then the plist is moved
///    into the app's data folder (and back, with `launchctl bootstrap`).
///  * Windows Run key / Startup folder (current user): the StartupApproved
///    value Task Manager uses. Scheduled task: `schtasks /Change`.
class NativeStartupService implements StartupService {
  NativeStartupService(this.paths, {ProcessRunner? run, String? operatingSystem})
    : _run = run ?? _runProcess,
      _os = operatingSystem ?? Platform.operatingSystem;

  final AppPaths paths;
  final ProcessRunner _run;
  final String _os;

  bool get _mac => _os == 'macos';
  bool get _win => _os == 'windows';

  String get _manifestFile => p.join(paths.disabledStartup, 'manifest.json');

  @override
  bool get isSupported => _mac || _win;

  @override
  Future<List<StartupItem>> list() async {
    final List<HsStartupItem> raw;
    try {
      raw = await HsCore.startupItems();
    } on HsException catch (e) {
      throw StartupException(e.message);
    }
    return [...raw.map(convert), ...await _disabledByApp()];
  }

  static StartupItem convert(HsStartupItem i) => StartupItem(
    kind: switch (i.kind) {
      HsStartupKind.launchAgent => StartupKind.launchAgent,
      HsStartupKind.launchDaemon => StartupKind.launchDaemon,
      HsStartupKind.loginItem => StartupKind.loginItem,
      HsStartupKind.runKey => StartupKind.runKey,
      HsStartupKind.runOnceKey => StartupKind.runOnceKey,
      HsStartupKind.startupFolder => StartupKind.startupFolder,
      HsStartupKind.scheduledTask => StartupKind.scheduledTask,
      HsStartupKind.unknown => StartupKind.unknown,
    },
    name: i.name,
    location: i.location,
    systemWide: i.systemWide,
    enabled: i.enabled,
    program: i.program,
    command: i.command,
    programExists: i.programExists,
    signature: SignatureState.values[i.signature.index],
    signer: i.signer,
    flags: {for (final f in i.flags) StartupFlag.values[f.index]},
    suspicious: i.suspicious,
  );

  @override
  Future<List<StartupItem>> loginItems() async {
    if (!_mac) return const [];
    const script = '''
set out to ""
tell application "System Events"
  repeat with li in login items
    set out to out & (name of li) & tab & (POSIX path of (path of li as text)) & linefeed
  end repeat
end tell
return out''';
    final r = await _run('osascript', ['-e', script]);
    if (r.exitCode != 0) {
      throw StartupException(
        'macOS didn’t let KillingTheRats read your Login Items. Allow it under System Settings → '
        'Privacy & Security → Automation, then try again.',
      );
    }
    final items = <StartupItem>[];
    for (final line in (r.stdout as String).split('\n')) {
      final parts = line.split('\t');
      if (parts.length < 2 || parts[1].trim().isEmpty) continue;
      final path = parts[1].trim();
      try {
        final d = await HsCore.describeStartupItem(
          kind: HsStartupKind.loginItem,
          name: parts[0].trim(),
          location: 'System Settings → General → Login Items',
          program: path,
        );
        items.add(convert(d));
      } on HsException {
        continue;
      }
    }
    return items;
  }

  @override
  bool canToggle(StartupItem item) {
    if (item.disabledByApp) return true;
    if (_mac) return item.kind == StartupKind.launchAgent && !item.systemWide;
    if (_win) {
      return switch (item.kind) {
        StartupKind.runKey => item.location.toUpperCase().startsWith('HKCU\\'),
        StartupKind.startupFolder => !item.systemWide,
        StartupKind.scheduledTask => true, // works for the user's own tasks; others report access denied
        _ => false,
      };
    }
    return false;
  }

  @override
  Future<void> setEnabled(StartupItem item, bool enabled) async {
    if (!canToggle(item)) throw const StartupException('Changing this item needs administrator rights.');
    if (_mac) return enabled ? _enableMac(item) : _disableMac(item);
    if (_win) return _toggleWindows(item, enabled);
  }

  // --- macOS ----------------------------------------------------------------

  Future<String> _uid() async {
    final r = await _run('id', ['-u']);
    return (r.stdout as String).trim();
  }

  Future<List<Map<String, Object?>>> _manifest() async {
    final f = File(_manifestFile);
    if (!f.existsSync()) return [];
    try {
      final v = jsonDecode(await f.readAsString());
      return v is List ? v.whereType<Map<String, Object?>>().toList() : [];
    } on FormatException {
      return [];
    }
  }

  Future<void> _saveManifest(List<Map<String, Object?>> entries) async {
    await Directory(paths.disabledStartup).create(recursive: true);
    await File(_manifestFile).writeAsString(const JsonEncoder.withIndent('  ').convert(entries));
  }

  Future<List<StartupItem>> _disabledByApp() async => [
    for (final e in await _manifest())
      if (e['original'] is String && e['stored'] is String)
        StartupItem(
          kind: StartupKind.launchAgent,
          name: e['name'] as String? ?? p.basename(e['original']! as String),
          location: e['original']! as String,
          enabled: false,
          program: e['program'] as String?,
          command: e['command'] as String?,
          programExists: e['program'] is String && File(e['program']! as String).existsSync(),
          disabledByApp: true,
        ),
  ];

  Future<void> _disableMac(StartupItem item) async {
    final plist = File(item.location);
    if (!plist.existsSync()) throw StartupException('${item.location} no longer exists.');
    await _run('launchctl', ['bootout', 'gui/${await _uid()}', item.location]); // fails harmlessly if not loaded
    await Directory(paths.disabledStartup).create(recursive: true);
    var stored = p.join(paths.disabledStartup, p.basename(item.location));
    for (var n = 2; File(stored).existsSync(); n++) {
      stored = p.join(paths.disabledStartup, '${p.basenameWithoutExtension(item.location)}-$n.plist');
    }
    try {
      await plist.rename(stored);
    } on FileSystemException {
      await plist.copy(stored);
      await plist.delete();
    }
    final entries = await _manifest();
    entries.add({
      'original': item.location,
      'stored': stored,
      'name': item.name,
      'program': item.program,
      'command': item.command,
    });
    await _saveManifest(entries);
  }

  Future<void> _enableMac(StartupItem item) async {
    final entries = await _manifest();
    final i = entries.indexWhere((e) => e['original'] == item.location);
    if (i < 0) throw StartupException('KillingTheRats has no record of turning off ${item.name}.');
    final stored = File(entries[i]['stored']! as String);
    if (File(item.location).existsSync()) {
      throw StartupException('${p.basename(item.location)} already exists again in LaunchAgents.');
    }
    if (!stored.existsSync()) throw const StartupException('The saved copy of this item is missing.');
    await Directory(p.dirname(item.location)).create(recursive: true);
    try {
      await stored.rename(item.location);
    } on FileSystemException {
      await stored.copy(item.location);
      await stored.delete();
    }
    entries.removeAt(i);
    await _saveManifest(entries);
    await _run('launchctl', ['bootstrap', 'gui/${await _uid()}', item.location]); // otherwise loads at next login
  }

  // --- Windows ----------------------------------------------------------------

  Future<void> _toggleWindows(StartupItem item, bool enabled) async {
    final ProcessResult r;
    if (item.kind == StartupKind.scheduledTask) {
      r = await _run('schtasks', ['/Change', '/TN', item.location, enabled ? '/ENABLE' : '/DISABLE']);
    } else {
      final (key, value) = item.kind == StartupKind.startupFolder
          ? ('$_approvedBase\\StartupFolder', p.windows.basename(item.location))
          : ('$_approvedBase\\Run', item.name);
      // First byte 02 = enabled, 03 = disabled; the rest is a timestamp (zero is fine).
      final data = '${enabled ? '02' : '03'}0000000000000000000000';
      r = await _run('reg', ['add', key, '/v', value, '/t', 'REG_BINARY', '/d', data, '/f']);
    }
    if (r.exitCode != 0) {
      final err = '${r.stderr}'.trim();
      throw StartupException(err.isEmpty ? 'Windows refused the change (exit code ${r.exitCode}).' : err);
    }
  }
}

/// Where the core can't list startup items (tests default, Linux).
class UnsupportedStartupService implements StartupService {
  const UnsupportedStartupService();

  @override
  bool get isSupported => false;

  @override
  Future<List<StartupItem>> list() async => const [];

  @override
  Future<List<StartupItem>> loginItems() async => const [];

  @override
  bool canToggle(StartupItem item) => false;

  @override
  Future<void> setEnabled(StartupItem item, bool enabled) async =>
      throw const StartupException('Not supported on this system.');
}

/// Scripted items for tests and `KTR_FAKE_SCANNER` runs.
class FakeStartupService implements StartupService {
  FakeStartupService({List<StartupItem>? items, this.logins = const []}) : items = items ?? sampleItems();

  List<StartupItem> items;
  final List<StartupItem> logins;
  final toggled = <String, bool>{};
  int listCalls = 0;
  int loginCalls = 0;
  StartupException? error;

  static List<StartupItem> sampleItems() => const [
    StartupItem(
      kind: StartupKind.launchAgent,
      name: 'com.example.updater',
      location: '/Users/test/Library/LaunchAgents/com.example.updater.plist',
      program: '/Applications/Example.app/Contents/MacOS/Updater',
      command: '/Applications/Example.app/Contents/MacOS/Updater --background',
      programExists: true,
      signature: SignatureState.signed,
      signer: 'Developer ID Application: Example Corp (ABCDE12345)',
    ),
    StartupItem(
      kind: StartupKind.launchAgent,
      name: 'com.apple.fake.helper',
      location: '/Library/LaunchAgents/com.apple.fake.helper.plist',
      systemWide: true,
      program: '/usr/libexec/helper',
      command: '/usr/libexec/helper',
      programExists: true,
      signature: SignatureState.system,
      signer: 'Apple',
    ),
    StartupItem(
      kind: StartupKind.launchAgent,
      name: 'com.weird.sync',
      location: '/Users/test/Library/LaunchAgents/com.weird.sync.plist',
      program: '/Users/test/.local/share/.sync/agent',
      command: '/Users/test/.local/share/.sync/agent -d',
      programExists: true,
      signature: SignatureState.unsigned,
      flags: {StartupFlag.unsigned, StartupFlag.userFolder, StartupFlag.hidden},
      suspicious: true,
    ),
  ];

  @override
  bool get isSupported => true;

  @override
  Future<List<StartupItem>> list() async {
    listCalls++;
    if (error != null) throw error!;
    return items;
  }

  @override
  Future<List<StartupItem>> loginItems() async {
    loginCalls++;
    return logins;
  }

  @override
  bool canToggle(StartupItem item) => !item.systemWide;

  @override
  Future<void> setEnabled(StartupItem item, bool enabled) async {
    if (error != null) throw error!;
    toggled[item.key] = enabled;
    items = [for (final i in items) i.key == item.key ? i.copyWith(enabled: enabled, disabledByApp: !enabled) : i];
  }
}
