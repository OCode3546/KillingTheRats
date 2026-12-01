import 'dart:async';

import 'package:hs_core_ffi/hs_core_ffi.dart';

import '../models/scan_models.dart';
import 'ffi_scanner_service.dart';
import 'scanner_service.dart';

class ProtectionConfig {
  const ProtectionConfig({
    required this.folders,
    this.exclusions = const [],
    this.maxFileSize = 0,
    this.quarantineDir,
    this.settle = const Duration(seconds: 2),
    this.ransomwareGuard = true,
  });

  final List<String> folders;
  final List<String> exclusions;
  final int maxFileSize;

  /// Set to quarantine threats automatically (done in the core).
  final String? quarantineDir;
  final Duration settle;

  /// Ransomware behavior detection (Phase 11).
  final bool ransomwareGuard;
}

sealed class ProtectionEvent {
  const ProtectionEvent(this.path);
  final String path;
}

class ProtectionScanned extends ProtectionEvent {
  const ProtectionScanned(super.path, this.size);
  final int size;
}

class ProtectionThreat extends ProtectionEvent {
  const ProtectionThreat(
    super.path,
    this.threatName, {
    this.size = 0,
    this.vaultEntry,
    this.quarantineError,
    this.source = DetectionSource.clamav,
    this.severity = Severity.threat,
  });
  final String threatName;
  final int size;
  final DetectionSource source;

  /// Suspicious files are reported but never quarantined automatically.
  final Severity severity;

  /// Set when the file was quarantined automatically.
  final VaultEntry? vaultEntry;
  final String? quarantineError;
}

/// Possible ransomware: [files] files under [path] (a folder) were just
/// rewritten with encrypted-looking content. Nothing was moved.
class ProtectionBehavior extends ProtectionEvent {
  const ProtectionBehavior(super.path, this.threatName, {required this.files, this.notes = 0});
  final String threatName;
  final int files;

  /// Ransom notes seen alongside.
  final int notes;
}

class ProtectionError extends ProtectionEvent {
  const ProtectionError(super.path, this.message);
  final String message;
}

/// Real-time protection: watches folders and scans files as they change.
abstract class ProtectionService {
  /// Starts (or restarts with a new config). Throws [ScannerException].
  Future<void> start(ProtectionConfig config);
  Future<void> stop();
  bool get isRunning;
  Stream<ProtectionEvent> get events;
}

/// Uses the C watcher on the engine owned by [FfiScannerService].
class FfiProtectionService implements ProtectionService {
  FfiProtectionService(this._scanner);

  final FfiScannerService _scanner;
  final _events = StreamController<ProtectionEvent>.broadcast();
  HsWatcher? _watcher;
  StreamSubscription<HsWatchEvent>? _sub;

  @override
  bool get isRunning => _watcher != null;

  @override
  Stream<ProtectionEvent> get events => _events.stream;

  @override
  Future<void> start(ProtectionConfig config) async {
    await stop();
    final worker = _scanner.worker;
    if (worker == null) {
      throw const ScannerException(ScannerErrorKind.engineUnavailable, 'The scanner is not initialised.');
    }
    try {
      final w = worker.watch(
        config.folders,
        options: HsWatchOptions(
          settle: config.settle,
          maxFileSize: config.maxFileSize,
          exclusions: config.exclusions,
          quarantineDir: config.quarantineDir,
          behavior: config.ransomwareGuard,
        ),
      );
      _watcher = w;
      _sub = w.events.listen((e) => _events.add(_convert(e)));
    } on HsException catch (e) {
      throw ScannerException(
        e.status == HsStatus.unsupported ? ScannerErrorKind.other : ScannerErrorKind.engineUnavailable,
        e.status == HsStatus.notFound ? 'A watched folder does not exist: ${e.context}' : e.message,
      );
    }
  }

  static ProtectionEvent _convert(HsWatchEvent e) => switch (e) {
    HsWatchClean(:final path, :final size) => ProtectionScanned(path, size),
    HsWatchThreat(
      :final path,
      :final size,
      :final threatName,
      :final vaultEntry,
      :final quarantineError,
      :final source,
      :final severity,
    ) =>
      ProtectionThreat(
        path,
        threatName,
        size: size,
        vaultEntry: vaultEntry == null ? null : VaultEntry(name: vaultEntry.name, sha256: vaultEntry.sha256),
        quarantineError: vaultEntry == null ? quarantineError : null,
        source: FfiScannerService.convertSource(source),
        severity: severity == HsSeverity.suspicious ? Severity.suspicious : Severity.threat,
      ),
    HsWatchBehavior(:final path, :final threatName, :final files, :final notes) => ProtectionBehavior(
      path,
      threatName,
      files: files,
      notes: notes,
    ),
    HsWatchError(:final path, :final message) => ProtectionError(path, message),
  };

  @override
  Future<void> stop() async {
    final w = _watcher;
    _watcher = null;
    await _sub?.cancel();
    _sub = null;
    final worker = _scanner.worker;
    if (w != null) await (worker != null ? worker.unwatch(w) : w.stop());
  }
}

/// Scripted protection for tests and `KTR_FAKE_SCANNER` runs.
class FakeProtectionService implements ProtectionService {
  final _events = StreamController<ProtectionEvent>.broadcast();
  ProtectionConfig? config;
  int starts = 0;
  ScannerException? startError;

  @override
  bool get isRunning => config != null;

  @override
  Stream<ProtectionEvent> get events => _events.stream;

  @override
  Future<void> start(ProtectionConfig c) async {
    if (startError != null) throw startError!;
    starts++;
    config = c;
  }

  @override
  Future<void> stop() async => config = null;

  /// Simulates the watcher reporting something.
  void emit(ProtectionEvent e) => _events.add(e);
}
