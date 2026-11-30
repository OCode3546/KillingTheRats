import '../models/scan_models.dart';

/// The only way the UI talks to the scanning engine (layer rule: L2 → L3).
///
/// Implementations: [FfiScannerService] (real, via hs_core_ffi) and
/// [FakeScannerService] (tests and `--dart-define=KTR_FAKE_SCANNER=true`).
/// Phase 8 adds an AgentScannerService without changing any screen.
abstract class ScannerService {
  /// Loads signatures from [dbDir]. Safe to call again after a failure.
  /// Throws [ScannerException].
  Future<void> init({required String dbDir});

  /// Progress, threats, errors, and finally one [ScanDone].
  Stream<ScanEvent> scan(ScanRequest request);

  /// Stops the running scan after the current file.
  Future<void> cancel();

  /// Holds running scans between files (Phase 10: battery, quiet mode).
  /// Cancel still works while paused.
  Future<void> setPaused(bool paused);

  /// Version and date of the loaded signatures. Requires [init].
  Future<SignatureInfo> signatureInfo();

  /// Reloads signatures after an update (Phase 4).
  Future<void> reloadSignatures();

  Future<void> dispose();
}

/// A file stored in the quarantine vault.
class VaultEntry {
  const VaultEntry({required this.name, required this.sha256});

  /// Random vault file name (UUID).
  final String name;

  /// SHA-256 of the original file.
  final String sha256;
}

/// Why a restore needs the user to pick another place.
enum RestoreConflict { fileExists, folderMissing }

class RestoreDestinationException implements Exception {
  const RestoreDestinationException(this.path, this.conflict);
  final String path;
  final RestoreConflict conflict;

  @override
  String toString() => conflict == RestoreConflict.fileExists
      ? 'A file already exists at $path.'
      : 'The original folder of $path no longer exists.';
}

/// Raw vault operations (L3 adapter): [FfiVaultService] uses the C core,
/// [FakeVaultService] is for tests. The database index lives one level up in
/// [QuarantineService].
abstract class VaultService {
  /// Encodes [path] into the vault and deletes the original.
  /// Throws [ScannerException].
  Future<VaultEntry> quarantine(String path);

  /// Decodes a vault item to [destination]. Throws
  /// [RestoreDestinationException] if something is already there.
  Future<void> restore(String vaultName, String destination);

  /// Deletes a vault item for good. Missing items are not an error.
  Future<void> delete(String vaultName);

  /// Deletes [path] from disk (the "Delete" action on a threat).
  Future<void> deleteFile(String path);
}
