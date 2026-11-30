import 'dart:io';

import 'package:hs_core_ffi/hs_core_ffi.dart';
import 'package:path/path.dart' as p;

import '../models/scan_models.dart';
import 'ffi_scanner_service.dart';

/// Outcome of loading YARA rule folders.
class YaraStatus {
  const YaraStatus({required this.rules, this.badFiles = 0, this.error});

  final int rules;

  /// Rule files that did not compile and were skipped.
  final int badFiles;

  /// First compile error ("file(line): message").
  final String? error;
}

/// Extra detection layers on the shared engine (Phase 7): YARA rules and
/// known-malware hash lists. Both run after ClamAV, in scans and in
/// real-time protection.
abstract class DetectionLayersService {
  /// False when the core was built without libyara.
  bool get yaraAvailable;

  /// Loads every rule file under [dirs]; an empty list turns YARA off.
  /// Throws [ScannerException].
  Future<YaraStatus> setYaraRules(List<String> dirs);

  /// Loads SHA-256 lists; an empty list turns them off. Returns the number
  /// of distinct hashes. Throws [ScannerException].
  Future<int> setHashLists(List<String> files);
}

/// Uses the engine owned by [FfiScannerService].
class FfiDetectionLayers implements DetectionLayersService {
  FfiDetectionLayers(this._scanner);

  final FfiScannerService _scanner;

  ScanWorker get _worker {
    final w = _scanner.worker;
    if (w == null) throw const ScannerException(ScannerErrorKind.engineUnavailable, 'The scanner is not initialised.');
    return w;
  }

  @override
  bool get yaraAvailable {
    try {
      return HsCore.yaraAvailable;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<YaraStatus> setYaraRules(List<String> dirs) async {
    try {
      final r = await _worker.setYaraRules(dirs);
      return YaraStatus(rules: r.rules, badFiles: r.badFiles, error: r.firstError);
    } on HsException catch (e) {
      throw ScannerException(ScannerErrorKind.other, e.message);
    }
  }

  @override
  Future<int> setHashLists(List<String> files) async {
    try {
      return await _worker.setHashLists(files);
    } on HsException catch (e) {
      throw ScannerException(ScannerErrorKind.other, e.message);
    }
  }
}

/// Records what was loaded; for tests and `KTR_FAKE_SCANNER` runs.
class FakeDetectionLayers implements DetectionLayersService {
  FakeDetectionLayers({this.yaraAvailable = true, this.rulesPerDir = 4, this.hashesPerFile = 1000});

  @override
  final bool yaraAvailable;
  final int rulesPerDir;
  final int hashesPerFile;
  List<String>? yaraDirs;
  List<String>? hashFiles;
  YaraStatus? nextYara;
  int yaraLoads = 0;
  int hashLoads = 0;

  @override
  Future<YaraStatus> setYaraRules(List<String> dirs) async {
    yaraLoads++;
    yaraDirs = dirs;
    return nextYara ?? YaraStatus(rules: dirs.length * rulesPerDir);
  }

  @override
  Future<int> setHashLists(List<String> files) async {
    hashLoads++;
    hashFiles = files;
    return files.length * hashesPerFile;
  }
}

/// Finds the YARA rules shipped with the app:
///   KTR_RULES_DIR, then next to the executable (macOS: Contents/Resources,
///   Windows: next to the .exe), then a `rules/yara` folder above the
///   current directory (development runs from the repo).
String? locateBundledRules({Map<String, String>? environment, String? executable, String? currentDir}) {
  final env = environment ?? Platform.environment;
  final exeDir = p.dirname(executable ?? Platform.resolvedExecutable);
  bool hasRules(String dir) => File(p.join(dir, 'ktr_test.yar')).existsSync();

  final candidates = [
    ?env['KTR_RULES_DIR'],
    p.join(exeDir, '..', 'Resources', 'rules', 'yara'),
    p.join(exeDir, 'rules', 'yara'),
    p.join(exeDir, 'data', 'rules', 'yara'),
  ];
  for (final c in candidates) {
    if (hasRules(c)) return p.normalize(c);
  }
  var dir = Directory(currentDir ?? Directory.current.path).absolute;
  for (var i = 0; i < 6; i++) {
    final c = p.join(dir.path, 'rules', 'yara');
    if (hasRules(c)) return p.normalize(c);
    if (dir.parent.path == dir.path) break;
    dir = dir.parent;
  }
  return null;
}
