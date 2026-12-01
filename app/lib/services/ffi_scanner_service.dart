import 'dart:async';
import 'dart:io';

import 'package:hs_core_ffi/hs_core_ffi.dart';

import '../models/scan_models.dart';
import 'scanner_service.dart';

/// errno values for "permission denied" (EPERM, EACCES).
const _permissionCodes = {1, 13};

/// [ScannerService] backed by the C core through a background [ScanWorker].
class FfiScannerService implements ScannerService {
  ScanWorker? _worker;

  /// The engine's worker once [init] succeeded (used by real-time protection).
  ScanWorker? get worker => _worker;
  Future<void>? _initializing;

  @override
  Future<void> init({required String dbDir}) {
    if (_worker != null) return Future.value();
    return _initializing ??= _spawn(dbDir).whenComplete(() => _initializing = null);
  }

  Future<void> _spawn(String dbDir) async {
    try {
      await Directory(dbDir).create(recursive: true);
      _worker = await ScanWorker.spawn(dbDir: dbDir);
    } on HsException catch (e) {
      throw ScannerException(
        e.status == HsStatus.signaturesUnavailable
            ? ScannerErrorKind.signaturesMissing
            : ScannerErrorKind.engineUnavailable,
        e.message,
      );
    } on ArgumentError catch (e) {
      // DynamicLibrary.open failed: the native core isn't bundled.
      throw ScannerException(ScannerErrorKind.engineUnavailable, 'Scanner library not found: ${e.message}');
    } on Object catch (e) {
      throw ScannerException(ScannerErrorKind.engineUnavailable, e.toString());
    }
  }

  ScanWorker get _ready {
    final w = _worker;
    if (w == null) {
      throw const ScannerException(ScannerErrorKind.engineUnavailable, 'The scanner is not initialised.');
    }
    return w;
  }

  @override
  Stream<ScanEvent> scan(ScanRequest request) {
    final events = _ready.scan(
      request.paths,
      options: HsScanOptions(
        exclusions: request.exclusions,
        maxFileSize: request.maxFileSize,
        lowPriority: request.lowPriority,
      ),
    );
    return events.map(_convert);
  }

  static ScanCounters _counters(HsCounters c) => ScanCounters(
    filesScanned: c.filesScanned,
    bytesScanned: c.bytesScanned,
    threatsFound: c.threatsFound,
    filesSkipped: c.filesSkipped,
    errors: c.errors,
    filesCached: c.filesCached,
  );

  static ScanEvent _convert(HsEvent e) => switch (e) {
    HsProgress(:final counters, :final currentPath) => ScanProgress(_counters(counters), currentPath),
    HsThreat(:final path, :final threatName, :final source, :final severity) => ScanThreat(
      path,
      threatName,
      source: convertSource(source),
      severity: severity == HsSeverity.suspicious ? Severity.suspicious : Severity.threat,
    ),
    HsFileError(:final path, :final message, :final code) => ScanFileError(
      path,
      message,
      isPermissionDenied: _permissionCodes.contains(code),
    ),
    HsDone(:final counters, :final status, :final errorMessage) => ScanDone(
      _counters(counters),
      switch (status) {
        HsStatus.ok => ScanOutcome.completed,
        HsStatus.cancelled => ScanOutcome.cancelled,
        _ => ScanOutcome.failed,
      },
      status == HsStatus.ok || status == HsStatus.cancelled
          ? null
          : '${status.message}${errorMessage == null ? '' : ' ($errorMessage)'}',
    ),
  };

  static DetectionSource convertSource(HsDetectionSource s) => switch (s) {
    HsDetectionSource.clamav => DetectionSource.clamav,
    HsDetectionSource.yara => DetectionSource.yara,
    HsDetectionSource.hashList => DetectionSource.hashList,
    HsDetectionSource.behavior => DetectionSource.behavior,
  };

  @override
  Future<void> cancel() async => _worker?.cancel();

  @override
  Future<void> setPaused(bool paused) async => _worker?.pause(paused);

  @override
  Future<SignatureInfo> signatureInfo() async => _info(_ready.info);

  static SignatureInfo _info(HsEngineInfo i) => SignatureInfo(
    version: i.dbVersion,
    date: i.dbTime,
    signatureCount: i.signatureCount,
    engineVersion: i.coreVersion,
  );

  @override
  Future<void> reloadSignatures() async {
    try {
      await _ready.reload();
    } on HsException catch (e) {
      throw ScannerException(ScannerErrorKind.signaturesMissing, e.message);
    }
  }

  @override
  Future<void> dispose() async {
    await _worker?.dispose();
    _worker = null;
  }
}

/// [VaultService] using the C core's vault functions.
class FfiVaultService implements VaultService {
  FfiVaultService(this.vaultDir);

  final String vaultDir;

  @override
  Future<VaultEntry> quarantine(String path) async {
    try {
      final e = await HsCore.quarantine(path, vaultDir);
      return VaultEntry(name: e.name, sha256: e.sha256);
    } on HsException catch (e) {
      throw ScannerException(ScannerErrorKind.other, e.message);
    }
  }

  @override
  Future<void> restore(String vaultName, String destination) async {
    try {
      await HsCore.restore(vaultDir, vaultName, destination);
    } on HsException catch (e) {
      if (e.status == HsStatus.alreadyExists) {
        throw RestoreDestinationException(destination, RestoreConflict.fileExists);
      }
      throw ScannerException(ScannerErrorKind.other, e.message);
    }
  }

  @override
  Future<void> delete(String vaultName) async {
    try {
      await HsCore.vaultDelete(vaultDir, vaultName);
    } on HsException catch (e) {
      if (e.status != HsStatus.notFound) throw ScannerException(ScannerErrorKind.other, e.message);
    }
  }

  @override
  Future<void> deleteFile(String path) => File(path).delete();
}
