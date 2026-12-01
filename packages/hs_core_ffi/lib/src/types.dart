import 'bindings.g.dart';

/// Status codes returned by the C core (mirrors `hs_status`).
enum HsStatus {
  ok(hs_status.HS_OK),
  invalidArguments(hs_status.HS_ERR_ARGS),
  initFailed(hs_status.HS_ERR_INIT),
  signaturesUnavailable(hs_status.HS_ERR_DB),
  io(hs_status.HS_ERR_IO),
  cancelled(hs_status.HS_ERR_CANCELLED),
  outOfMemory(hs_status.HS_ERR_NOMEM),
  alreadyExists(hs_status.HS_ERR_EXISTS),
  notFound(hs_status.HS_ERR_NOT_FOUND),
  verifyFailed(hs_status.HS_ERR_VERIFY),
  unsupported(hs_status.HS_ERR_UNSUPPORTED),
  unknown(-1);

  const HsStatus(this.code);
  final int code;

  static HsStatus fromCode(int code) => values.firstWhere((s) => s.code == code, orElse: () => unknown);

  /// A sentence suitable for showing to a user.
  String get message => switch (this) {
    ok => 'OK',
    invalidArguments => 'Invalid arguments were passed to the scanner.',
    initFailed => 'The scanner engine could not be started.',
    signaturesUnavailable => 'Virus signatures are missing or could not be loaded.',
    io => 'A file could not be read or written.',
    cancelled => 'The operation was cancelled.',
    outOfMemory => 'The scanner ran out of memory.',
    alreadyExists => 'A file already exists at the destination.',
    notFound => 'The file or folder was not found.',
    verifyFailed => 'The copied file did not match the original.',
    unsupported => 'This is not supported on this operating system.',
    unknown => 'An unknown scanner error occurred.',
  };
}

/// Thrown when a call into the C core fails.
class HsException implements Exception {
  HsException(this.status, [this.context]);

  final HsStatus status;
  final String? context;

  String get message => status.message;

  @override
  String toString() => context == null ? 'HsException: $message' : 'HsException($context): $message';
}

/// Why a file was not scanned (mirrors `hs_skip_reason`).
enum HsSkipReason { symlink, special, cloudPlaceholder, excluded, tooLarge, loop, unknown }

/// Options for one scan request. Sent between isolates, so plain data only.
class HsScanOptions {
  const HsScanOptions({
    this.recursive = true,
    this.followSymlinks = false,
    this.skipCloudPlaceholders = true,
    this.maxFileSize = 0,
    this.exclusions = const [],
    this.threads = 0,
    this.lowPriority = false,
  });

  final bool recursive;
  final bool followSymlinks;
  final bool skipCloudPlaceholders;

  /// Bytes; 0 uses the engine default.
  final int maxFileSize;

  /// Path prefixes that are skipped.
  final List<String> exclusions;

  /// Scan threads; 0 picks one per CPU core (up to 8).
  final int threads;

  /// Background CPU and disk priority for the scan threads.
  final bool lowPriority;
}

/// Facts about the loaded signature database.
class HsEngineInfo {
  const HsEngineInfo({
    required this.dbVersion,
    required this.dbTime,
    required this.signatureCount,
    required this.coreVersion,
  });

  final String dbVersion;

  /// Build time of the newest signature file, or null if unknown.
  final DateTime? dbTime;
  final int signatureCount;
  final String coreVersion;
}

/// Running totals carried by every progress and done event.
class HsCounters {
  const HsCounters({
    this.filesScanned = 0,
    this.bytesScanned = 0,
    this.threatsFound = 0,
    this.filesSkipped = 0,
    this.errors = 0,
    this.filesCached = 0,
  });

  final int filesScanned;
  final int bytesScanned;
  final int threatsFound;
  final int filesSkipped;
  final int errors;

  /// Of [filesScanned]: skipped because the scan cache knew them clean.
  final int filesCached;

  HsCounters operator +(HsCounters o) => HsCounters(
    filesScanned: filesScanned + o.filesScanned,
    bytesScanned: bytesScanned + o.bytesScanned,
    threatsFound: threatsFound + o.threatsFound,
    filesSkipped: filesSkipped + o.filesSkipped,
    errors: errors + o.errors,
    filesCached: filesCached + o.filesCached,
  );
}

/// Events streamed from the scan worker. Clean files and skips are only
/// reflected in the counters to keep message traffic low.
sealed class HsEvent {
  const HsEvent();
}

/// Throttled (~10/s) progress update.
class HsProgress extends HsEvent {
  const HsProgress(this.counters, this.currentPath);
  final HsCounters counters;
  final String? currentPath;
}

/// Which detection layer reported a finding (mirrors `hs_detection_source`).
enum HsDetectionSource {
  clamav,
  yara,
  hashList,
  behavior;

  static HsDetectionSource fromCode(int code) => code >= 0 && code < values.length ? values[code] : clamav;
}

/// [threat]: known malware. [suspicious]: needs the user's judgment.
enum HsSeverity {
  threat,
  suspicious;

  static HsSeverity fromCode(int code) => code == 1 ? suspicious : threat;
}

class HsThreat extends HsEvent {
  const HsThreat(
    this.path,
    this.threatName, {
    this.source = HsDetectionSource.clamav,
    this.severity = HsSeverity.threat,
  });
  final String path;
  final String threatName;
  final HsDetectionSource source;
  final HsSeverity severity;
}

class HsFileError extends HsEvent {
  const HsFileError(this.path, this.message, this.code);
  final String path;
  final String message;

  /// errno-style code (13 = permission denied on macOS / mapped on Windows).
  final int code;
}

/// Always the last event of a scan.
class HsDone extends HsEvent {
  const HsDone(this.counters, this.status, [this.errorMessage]);
  final HsCounters counters;

  /// [HsStatus.ok], [HsStatus.cancelled], or the error that stopped the scan.
  final HsStatus status;
  final String? errorMessage;
}

/// A file moved into the quarantine vault.
class HsVaultEntry {
  const HsVaultEntry(this.name, this.sha256);

  /// Random UUID file name inside the vault folder.
  final String name;

  /// SHA-256 (lowercase hex) of the original file.
  final String sha256;
}

/// Options for real-time protection (mirrors `hs_watch_opts`).
class HsWatchOptions {
  const HsWatchOptions({
    this.settle = const Duration(seconds: 2),
    this.threads = 2,
    this.maxFileSize = 0,
    this.exclusions = const [],
    this.quarantineDir,
    this.reportClean = true,
    this.behavior = true,
    this.behaviorThreshold = 0,
    this.behaviorWindow = Duration.zero,
  });

  /// A file is scanned once it stopped changing for this long.
  final Duration settle;
  final int threads;

  /// Bytes; 0 uses the engine default.
  final int maxFileSize;
  final List<String> exclusions;

  /// When set, threats are moved into this vault right away (in C).
  final String? quarantineDir;

  /// Emit [HsWatchClean] for files that were scanned and found clean.
  final bool reportClean;

  /// Ransomware behavior detection ([HsWatchBehavior]).
  final bool behavior;

  /// Encrypted-looking files that trigger an alert; 0 = core default (20).
  final int behaviorThreshold;

  /// ... within this long; zero = core default (30 s).
  final Duration behaviorWindow;
}

/// Events from a running [HsWatcher].
sealed class HsWatchEvent {
  const HsWatchEvent(this.path, this.size);
  final String path;
  final int size;
}

class HsWatchClean extends HsWatchEvent {
  const HsWatchClean(super.path, super.size);
}

class HsWatchThreat extends HsWatchEvent {
  const HsWatchThreat(
    super.path,
    super.size, {
    required this.threatName,
    this.vaultEntry,
    this.quarantineStatus,
    this.quarantineError,
    this.source = HsDetectionSource.clamav,
    this.severity = HsSeverity.threat,
  });

  final String threatName;
  final HsDetectionSource source;

  /// Suspicious files are never quarantined automatically.
  final HsSeverity severity;

  /// Set when auto-quarantine moved the file into the vault.
  final HsVaultEntry? vaultEntry;

  /// Result of the auto-quarantine attempt; null if it was off.
  final HsStatus? quarantineStatus;
  final String? quarantineError;
}

/// Many files under [path] (a folder) were just rewritten with
/// encrypted-looking content: possible ransomware. Nothing was moved.
class HsWatchBehavior extends HsWatchEvent {
  const HsWatchBehavior(String path, {required this.threatName, required this.files, this.notes = 0})
    : super(path, 0);
  final String threatName;
  final int files;

  /// Ransom notes seen alongside.
  final int notes;
}

class HsWatchError extends HsWatchEvent {
  const HsWatchError(super.path, super.size, this.message, this.code);
  final String message;
  final int code;
}

/// Result of loading YARA rule folders into the engine.
class HsYaraLoad {
  const HsYaraLoad({required this.rules, this.badFiles = 0, this.firstError});

  /// Rules now active.
  final int rules;

  /// Rule files that did not compile and were skipped.
  final int badFiles;

  /// "file(line): message" of the first skipped file.
  final String? firstError;
}

/// What starts an item (mirrors `hs_startup_kind`).
enum HsStartupKind {
  launchAgent(1),
  launchDaemon(2),
  loginItem(3),
  runKey(4),
  runOnceKey(5),
  startupFolder(6),
  scheduledTask(7),
  unknown(0);

  const HsStartupKind(this.code);
  final int code;

  static HsStartupKind fromCode(int code) => values.firstWhere((k) => k.code == code, orElse: () => unknown);
}

/// Code signature verdict (mirrors `hs_signature_status`).
enum HsSignatureStatus {
  unknown,
  unsigned,
  adhoc,
  invalid,
  signed,

  /// Signed by Apple / Microsoft Windows.
  system;

  static HsSignatureStatus fromCode(int code) => code >= 0 && code < values.length ? values[code] : unknown;
}

/// Why an item may be worth a look (mirrors `hs_startup_flag`).
enum HsStartupFlag {
  unsigned(1),
  adhoc(2),
  badSignature(4),
  userFolder(8),
  tempFolder(16),
  hidden(32),
  missing(64),
  interpreter(128),
  encoded(256);

  const HsStartupFlag(this.bit);
  final int bit;

  static Set<HsStartupFlag> fromBits(int bits) => {
    for (final f in values)
      if (bits & f.bit != 0) f,
  };
}

/// Something that starts with the computer. Plain data, sendable between isolates.
class HsStartupItem {
  const HsStartupItem({
    required this.kind,
    required this.name,
    required this.location,
    this.systemWide = false,
    this.enabled = true,
    this.program,
    this.command,
    this.programExists = false,
    this.signature = HsSignatureStatus.unknown,
    this.signer,
    this.flags = const {},
    this.suspicious = false,
  });

  final HsStartupKind kind;
  final String name;

  /// Plist file, registry key, shortcut file or task path.
  final String location;

  /// Applies to all users; changing it needs administrator rights.
  final bool systemWide;
  final bool enabled;
  final String? program;
  final String? command;
  final bool programExists;
  final HsSignatureStatus signature;
  final String? signer;
  final Set<HsStartupFlag> flags;
  final bool suspicious;
}
