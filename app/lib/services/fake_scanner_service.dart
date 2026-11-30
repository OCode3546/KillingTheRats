import 'dart:async';

import '../models/scan_models.dart';
import 'scanner_service.dart';

/// Scripted scanner for widget tests and UI work without the native core.
class FakeScannerService implements ScannerService {
  FakeScannerService({
    this.fileCount = 25,
    this.threats = const {},
    this.errors = const {},
    this.suspicious = const {},
    this.step = Duration.zero,
    this.initError,
    SignatureInfo? info,
  }) : info =
           info ??
           SignatureInfo(
             version: '28197',
             date: DateTime.now().toUtc().subtract(const Duration(hours: 3)),
             signatureCount: 3628221,
             engineVersion: 'fake',
           );

  /// Number of files each scan pretends to visit.
  final int fileCount;

  /// file index → threat name
  final Map<int, String> threats;

  /// file index → error message (permission denied)
  final Map<int, String> errors;

  /// file index → name of a YARA rule that reports the file as suspicious
  final Map<int, String> suspicious;

  /// Delay between files; Duration.zero still yields to the event loop.
  final Duration step;

  /// Thrown from [init] when set.
  final ScannerException? initError;

  SignatureInfo info;
  bool initialised = false;
  int scansStarted = 0;
  ScanRequest? lastRequest;
  bool _cancel = false;

  /// While true, scans wait before their next file.
  bool paused = false;

  @override
  Future<void> setPaused(bool value) async => paused = value;

  @override
  Future<void> init({required String dbDir}) async {
    if (initError != null) throw initError!;
    initialised = true;
  }

  @override
  Stream<ScanEvent> scan(ScanRequest request) async* {
    scansStarted++;
    lastRequest = request;
    _cancel = false;
    var files = 0, found = 0, errs = 0;
    ScanCounters counters() =>
        ScanCounters(filesScanned: files, bytesScanned: files * 1024, threatsFound: found, errors: errs);

    for (var i = 0; i < fileCount; i++) {
      await Future<void>.delayed(step);
      while (paused && !_cancel) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      if (_cancel) {
        yield ScanDone(counters(), ScanOutcome.cancelled);
        return;
      }
      final root = request.paths.isEmpty ? '/fake' : request.paths.first;
      final path = '$root/file_$i.bin';
      if (errors.containsKey(i)) {
        errs++;
        yield ScanFileError(path, errors[i]!, isPermissionDenied: true);
        continue;
      }
      files++;
      if (threats.containsKey(i)) {
        found++;
        yield ScanThreat(path, threats[i]!);
      } else if (suspicious.containsKey(i)) {
        found++;
        yield ScanThreat(path, suspicious[i]!, source: DetectionSource.yara, severity: Severity.suspicious);
      }
      yield ScanProgress(counters(), path);
    }
    yield ScanDone(counters(), ScanOutcome.completed);
  }

  @override
  Future<void> cancel() async => _cancel = true;

  @override
  Future<SignatureInfo> signatureInfo() async => info;

  @override
  Future<void> reloadSignatures() async {}

  @override
  Future<void> dispose() async {}
}

/// In-memory vault for tests and `KTR_FAKE_SCANNER` runs.
class FakeVaultService implements VaultService {
  final quarantined = <String>[];
  final deleted = <String>[];
  final restored = <String, String>{}; // vault name → destination
  final vaultDeleted = <String>[];

  /// Paths whose actions fail.
  final failing = <String>{};

  /// Restore destinations that "already exist".
  final occupied = <String>{};

  @override
  Future<VaultEntry> quarantine(String path) async {
    if (failing.contains(path)) throw const ScannerException(ScannerErrorKind.other, 'Permission denied');
    quarantined.add(path);
    final n = quarantined.length;
    return VaultEntry(
      name: '00000000-0000-4000-8000-${n.toString().padLeft(12, '0')}',
      sha256: n.toRadixString(16).padLeft(64, 'a'),
    );
  }

  @override
  Future<void> restore(String vaultName, String destination) async {
    if (occupied.contains(destination)) {
      throw RestoreDestinationException(destination, RestoreConflict.fileExists);
    }
    restored[vaultName] = destination;
  }

  @override
  Future<void> delete(String vaultName) async => vaultDeleted.add(vaultName);

  @override
  Future<void> deleteFile(String path) async {
    if (failing.contains(path)) throw const ScannerException(ScannerErrorKind.other, 'Permission denied');
    deleted.add(path);
  }
}
