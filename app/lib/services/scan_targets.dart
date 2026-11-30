import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/scan_models.dart';

/// Builds the folder lists for Quick and Full scans on each OS.
class ScanTargets {
  ScanTargets({Map<String, String>? environment, String? operatingSystem, bool Function(String path)? exists})
    : _env = environment ?? Platform.environment,
      _os = operatingSystem ?? Platform.operatingSystem,
      _exists = exists ?? ((path) => FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound);

  final Map<String, String> _env;
  final String _os;
  final bool Function(String) _exists;

  bool get _isWindows => _os == 'windows';
  p.Context get _p => _isWindows ? p.windows : p.posix;

  /// The places malware most often lands or hides.
  List<String> quick() {
    final List<String> candidates;
    if (_isWindows) {
      final home = _env['USERPROFILE'] ?? r'C:\Users\Default';
      final appData = _env['APPDATA'] ?? _p.join(home, 'AppData', 'Roaming');
      final programData = _env['ProgramData'] ?? _env['PROGRAMDATA'] ?? r'C:\ProgramData';
      candidates = [
        _p.join(home, 'Downloads'),
        _p.join(home, 'Desktop'),
        _p.join(home, 'Documents'),
        appData,
        _env['TEMP'] ?? _p.join(home, 'AppData', 'Local', 'Temp'),
        _p.join(appData, 'Microsoft', 'Windows', 'Start Menu', 'Programs', 'Startup'),
        _p.join(programData, 'Microsoft', 'Windows', 'Start Menu', 'Programs', 'StartUp'),
      ];
    } else {
      final home = _env['HOME'] ?? '/';
      candidates = [
        _p.join(home, 'Downloads'),
        _p.join(home, 'Desktop'),
        _p.join(home, 'Documents'),
        _p.join(home, 'Library', 'LaunchAgents'),
        '/Library/LaunchAgents',
        '/Library/LaunchDaemons',
        '/Applications',
      ];
    }
    return _dedupe(candidates.where(_exists).toList());
  }

  /// Default folders for real-time protection: where new files arrive.
  List<String> defaultWatched() {
    final home = _isWindows ? (_env['USERPROFILE'] ?? r'C:\Users\Default') : (_env['HOME'] ?? '/');
    return [_p.join(home, 'Downloads'), _p.join(home, 'Desktop')].where(_exists).toList();
  }

  /// Every local drive (Windows) or the whole disk (macOS).
  List<String> full() {
    if (_isWindows) {
      final drives = <String>[];
      for (var c = 'A'.codeUnitAt(0); c <= 'Z'.codeUnitAt(0); c++) {
        final root = '${String.fromCharCode(c)}:\\';
        if (_exists(root)) drives.add(root);
      }
      return drives;
    }
    return ['/'];
  }

  /// Folders a Full scan should not enter. On macOS the sealed system volume
  /// is read-only and signed, /System/Volumes/Data would scan every user
  /// file a second time (firmlinks), and /Volumes holds external and network
  /// drives.
  List<String> fullScanExclusions() {
    if (_isWindows) return const [];
    return const ['/System', '/dev', '/Volumes', '/private/var/vm', '/private/var/folders'];
  }

  ScanRequest request(ScanType type, {List<String> customPaths = const []}) => switch (type) {
    ScanType.quick => ScanRequest(type: type, paths: quick()),
    ScanType.full => ScanRequest(type: type, paths: full(), exclusions: fullScanExclusions()),
    ScanType.custom => ScanRequest(type: type, paths: _dedupe(customPaths)),
    ScanType.scheduled => ScanRequest(type: type, paths: quick()),
    ScanType.realtime => ScanRequest(type: type, paths: _dedupe(customPaths)),
  };

  /// Removes paths that are inside another path in the list.
  List<String> _dedupe(List<String> paths) {
    String norm(String s) => _isWindows ? s.toLowerCase() : s;
    final out = <String>[];
    for (final path in paths) {
      final inside = paths.any((other) => other != path && (_p.isWithin(norm(other), norm(path))));
      if (!inside && !out.any((o) => norm(o) == norm(path))) out.add(path);
    }
    return out;
  }
}
