import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'app_paths.dart';

class UpdateOutcome {
  const UpdateOutcome.success({required this.updated}) : error = null;
  const UpdateOutcome.failure(String this.error) : updated = false;

  /// New signatures were downloaded (false: already up to date).
  final bool updated;
  final String? error;

  bool get ok => error == null;
}

/// Downloads signature updates into the app's `db/` folder.
abstract class SignatureUpdater {
  Future<UpdateOutcome> run({void Function(String line)? onOutput});
}

/// Runs ClamAV's `freshclam` with a config file the app writes itself.
///
/// The binary is looked up next to the app executable first (bundled
/// builds), then in the usual Homebrew / install locations and on PATH.
/// `KTR_FRESHCLAM` overrides the lookup.
class FreshclamUpdater implements SignatureUpdater {
  FreshclamUpdater(this.paths, {this._executable, Map<String, String>? environment})
    : _env = environment ?? Platform.environment;

  final AppPaths paths;
  final String? _executable;
  final Map<String, String> _env;

  String get configFile => p.join(paths.root, 'freshclam.conf');

  /// The config freshclam gets. No `Example` line; the official mirror;
  /// signatures go into the app's own folder.
  String configText() => [
    '# Written by KillingTheRats. Changes are overwritten on every update.',
    'DatabaseDirectory ${paths.signatures}',
    'DatabaseMirror database.clamav.net',
    'UpdateLogFile ${p.join(paths.logs, 'freshclam.log')}',
    'LogTime yes',
    'LogFileMaxSize 2M',
    'Bytecode yes',
    'ConnectTimeout 30',
    'ReceiveTimeout 0',
    '',
  ].join('\n');

  /// Candidate locations, most specific first.
  List<String> candidates() {
    final exeDir = p.dirname(Platform.resolvedExecutable);
    final name = Platform.isWindows ? 'freshclam.exe' : 'freshclam';
    return [
      ?_env['KTR_FRESHCLAM'],
      p.join(exeDir, name), // Windows: next to the exe; macOS: Contents/MacOS
      p.join(exeDir, '..', 'Resources', 'clamav', name),
      if (Platform.isMacOS) ...['/opt/homebrew/bin/freshclam', '/usr/local/bin/freshclam'],
      if (Platform.isWindows) ...[r'C:\Program Files\ClamAV\freshclam.exe'],
      if (Platform.isLinux) ...['/usr/bin/freshclam', '/usr/local/bin/freshclam'],
      for (final dir in (_env['PATH'] ?? '').split(Platform.isWindows ? ';' : ':'))
        if (dir.isNotEmpty) p.join(dir, name),
    ];
  }

  /// ClamAV's certs folder shipped with the app (database signature root CA),
  /// passed to freshclam ≥ 1.5 as `CVD_CERTS_DIR`. Null: freshclam's default.
  String? certsDir() {
    final exeDir = p.dirname(Platform.resolvedExecutable);
    for (final c in [
      ?_env['HS_CLAMAV_CERTS'],
      p.join(exeDir, 'certs'), // Windows
      p.join(exeDir, '..', 'Resources', 'certs'), // macOS bundle
    ]) {
      if (Directory(c).existsSync()) return p.normalize(c);
    }
    return null;
  }

  String? locate() {
    if (_executable != null) return _executable;
    for (final c in candidates()) {
      if (File(c).existsSync()) return p.normalize(c);
    }
    return null;
  }

  @override
  Future<UpdateOutcome> run({void Function(String line)? onOutput}) async {
    final exe = locate();
    if (exe == null) {
      return const UpdateOutcome.failure('ClamAV’s freshclam was not found. Reinstall KillingTheRats.');
    }
    await Directory(paths.signatures).create(recursive: true);
    await Directory(paths.logs).create(recursive: true);
    await File(configFile).writeAsString(configText());

    final Process proc;
    try {
      final certs = certsDir();
      proc = await Process.start(
        exe,
        ['--config-file=$configFile', '--datadir=${paths.signatures}', '--stdout'],
        environment: {'CVD_CERTS_DIR': ?certs},
      );
    } on ProcessException catch (e) {
      return UpdateOutcome.failure('Could not start freshclam: ${e.message}');
    }

    final errors = <String>[];
    final tail = <String>[];
    void onLine(String raw) {
      // Progress bars redraw with \r; keep the latest state of the line.
      final line = raw.split('\r').where((s) => s.trim().isNotEmpty).lastOrNull?.trim();
      if (line == null) return;
      if (line.startsWith('ERROR:')) errors.add(line.substring(6).trim());
      tail.add(line);
      if (tail.length > 20) tail.removeAt(0);
      onOutput?.call(line);
    }

    Future<void> drain(Stream<List<int>> s) =>
        s.transform(utf8.decoder).transform(const LineSplitter()).forEach(onLine).catchError((Object _) {});
    final output = Future.wait([drain(proc.stdout), drain(proc.stderr)]);
    final code = await proc.exitCode;
    await output;

    switch (code) {
      case 0:
        return const UpdateOutcome.success(updated: true);
      case 1:
        return const UpdateOutcome.success(updated: false); // already up to date
      default:
        return UpdateOutcome.failure(
          errors.isNotEmpty ? errors.last : (tail.isNotEmpty ? tail.last : describeExitCode(code)),
        );
    }
  }

  /// freshclam's documented exit codes.
  static String describeExitCode(int code) => switch (code) {
    40 => 'freshclam was given an unknown option.',
    50 => 'freshclam could not open the signature folder.',
    51 => 'freshclam could not check the signature version (DNS).',
    52 => 'Could not connect to the ClamAV update server. Check your internet connection.',
    53 => 'freshclam could not read the existing signatures.',
    54 => 'The update server answered with an error. It may be rate limiting; try again later.',
    55 => 'freshclam ran out of memory.',
    56 => 'The downloaded signatures were invalid.',
    57 => 'freshclam could not write the signatures to disk.',
    58 => 'freshclam could not read its configuration.',
    59 => 'freshclam could not determine the current user.',
    62 => 'freshclam could not open its log file.',
    _ => 'freshclam failed (exit code $code).',
  };
}

/// Stands in when no updater is configured (tests, fake mode).
class UnavailableUpdater implements SignatureUpdater {
  const UnavailableUpdater();

  @override
  Future<UpdateOutcome> run({void Function(String line)? onOutput}) async =>
      const UpdateOutcome.failure('Signature updates are not available in this build.');
}
