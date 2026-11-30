/// Friendly Dart API over the KillingTheRats C scanner core.
///
/// * [ScanWorker] — background isolate that owns the ClamAV engine and runs scans.
/// * [HsCore] — quarantine, restore, delete and hashing helpers.
/// * [HsWatcher] — real-time protection: watches folders and scans changed files.
/// * Phase 7: [ScanWorker.setYaraRules], [ScanWorker.setHashLists] and
///   [HsCore.startupItems] (startup items with code-signature checks).
library;

export 'src/hs_core.dart' show HsCore;
export 'src/scan_worker.dart' show ScanWorker;
export 'src/types.dart';
export 'src/watcher.dart' show HsWatcher;
