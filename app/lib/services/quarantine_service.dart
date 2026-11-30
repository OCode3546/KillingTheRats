import 'dart:io';

import 'package:path/path.dart' as p;

import '../data/history_repository.dart';
import '../data/quarantine_repository.dart';
import '../models/history_models.dart';
import 'scanner_service.dart';

/// Quarantine with its database index: moves files into the vault, restores
/// and deletes them, and keeps `quarantine` and `detections.action` in sync.
class QuarantineService {
  QuarantineService({
    required this._vault,
    required QuarantineRepository repository,
    required this._history,
    required this._clock,
    bool Function(String folder)? folderExists,
    int Function(String path)? fileSize,
  }) : _repo = repository,
       _folderExists = folderExists ?? ((d) => Directory(d).existsSync()),
       _fileSize = fileSize ?? _sizeOrZero;

  final VaultService _vault;
  final QuarantineRepository _repo;
  final HistoryRepository _history;
  final DateTime Function() _clock;
  final bool Function(String) _folderExists;
  final int Function(String) _fileSize;

  static int _sizeOrZero(String path) {
    try {
      return File(path).lengthSync();
    } on FileSystemException {
      return 0;
    }
  }

  Stream<List<QuarantineItem>> watchItems() => _repo.watchActive();

  /// Moves [path] into the vault and records it. Throws [ScannerException].
  Future<QuarantineItem> quarantine({required String path, required String threatName, int? detectionId}) async {
    final size = _fileSize(path);
    final entry = await _vault.quarantine(path);
    return record(entry, path: path, threatName: threatName, size: size, detectionId: detectionId);
  }

  /// Records an item that is already in the vault (auto-quarantine in C).
  Future<QuarantineItem> record(
    VaultEntry entry, {
    required String path,
    required String threatName,
    required int size,
    int? detectionId,
  }) async {
    final item = await _repo.add(
      vaultName: entry.name,
      originalPath: path,
      sha256: entry.sha256,
      threatName: threatName,
      size: size,
      at: _clock(),
      detectionId: detectionId,
    );
    if (detectionId != null) {
      await _history.setDetectionAction(detectionId, DetectionAction.quarantined, sha256: entry.sha256);
    }
    return item;
  }

  /// Puts the file back at its original place, or at [destination].
  /// Throws [RestoreDestinationException] when the user has to choose
  /// another place (a file is in the way, or the folder is gone).
  Future<void> restore(QuarantineItem item, {String? destination}) async {
    final dest = destination ?? item.originalPath;
    if (!_folderExists(p.dirname(dest))) {
      throw RestoreDestinationException(dest, RestoreConflict.folderMissing);
    }
    await _vault.restore(item.vaultName, dest);
    await _repo.markRestored(item.id, _clock());
    if (item.detectionId != null) await _history.setDetectionAction(item.detectionId!, DetectionAction.restored);
  }

  Future<void> deletePermanently(QuarantineItem item) async {
    await _vault.delete(item.vaultName);
    await _repo.markDeleted(item.id, _clock());
  }

  /// Deletes a detected file in place (no vault).
  Future<void> deleteFile(String path, {int? detectionId}) async {
    await _vault.deleteFile(path);
    if (detectionId != null) await _history.setDetectionAction(detectionId, DetectionAction.deleted);
  }
}
