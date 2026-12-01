/// Plain data types shared by services, providers and screens.
library;

enum ScanType {
  quick('Quick scan'),
  full('Full scan'),
  custom('Custom scan'),
  scheduled('Scheduled scan'),
  realtime('Real-time protection');

  const ScanType(this.label);
  final String label;

  static ScanType parse(String s) => values.firstWhere((v) => v.name == s, orElse: () => custom);
}

class ScanRequest {
  const ScanRequest({
    required this.type,
    required this.paths,
    this.exclusions = const [],
    this.maxFileSize = 0,
    bool? lowPriority,
  }) : lowPriority = lowPriority ?? type == ScanType.scheduled;

  final ScanType type;
  final List<String> paths;
  final List<String> exclusions;

  /// Bytes; 0 = engine default.
  final int maxFileSize;

  /// Background CPU/disk priority (Phase 10); scheduled scans use it.
  final bool lowPriority;

  /// Adds the user's exclusions and size limit from Settings.
  ScanRequest withSettings({List<String> exclusions = const [], int maxFileSize = 0}) => ScanRequest(
    type: type,
    paths: paths,
    exclusions: {...this.exclusions, ...exclusions}.toList(),
    maxFileSize: maxFileSize > 0 ? maxFileSize : this.maxFileSize,
    lowPriority: lowPriority,
  );
}

class ScanCounters {
  const ScanCounters({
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

  /// Of [filesScanned]: unchanged since an earlier clean scan (scan cache).
  final int filesCached;

  static const zero = ScanCounters();
}

enum ScanOutcome { completed, cancelled, failed }

/// Events produced by a [ScannerService] scan. Always ends with [ScanDone].
sealed class ScanEvent {
  const ScanEvent();
}

class ScanProgress extends ScanEvent {
  const ScanProgress(this.counters, this.currentPath);
  final ScanCounters counters;
  final String? currentPath;
}

/// Which detection layer reported a finding. [dbName] is the value stored in
/// `detections.source` (ROADMAP §7).
enum DetectionSource {
  clamav('clamav', 'ClamAV'),
  yara('yara', 'YARA rule'),
  hashList('hashlist', 'Hash list'),
  virusTotal('virustotal', 'VirusTotal'),
  heuristic('heuristic', 'Heuristic'),
  behavior('behavior', 'Behavior');

  const DetectionSource(this.dbName, this.label);
  final String dbName;
  final String label;

  static DetectionSource parse(String? s) => values.firstWhere((v) => v.dbName == s, orElse: () => clamav);
}

/// [threat]: known malware. [suspicious]: needs the user's judgment; never
/// quarantined automatically.
enum Severity {
  threat,
  suspicious;

  static Severity parse(String? s) => s == 'suspicious' ? suspicious : threat;
}

class ScanThreat extends ScanEvent {
  const ScanThreat(this.path, this.threatName, {this.source = DetectionSource.clamav, this.severity = Severity.threat});
  final String path;
  final String threatName;
  final DetectionSource source;
  final Severity severity;
}

class ScanFileError extends ScanEvent {
  const ScanFileError(this.path, this.message, {this.isPermissionDenied = false});
  final String path;
  final String message;
  final bool isPermissionDenied;
}

class ScanDone extends ScanEvent {
  const ScanDone(this.counters, this.outcome, [this.errorMessage]);
  final ScanCounters counters;
  final ScanOutcome outcome;
  final String? errorMessage;
}

class SignatureInfo {
  const SignatureInfo({
    required this.version,
    required this.date,
    required this.signatureCount,
    required this.engineVersion,
  });

  final String version;

  /// When the newest signature file was built; null if unknown.
  final DateTime? date;
  final int signatureCount;
  final String engineVersion;

  /// Signatures older than a week are treated as out of date.
  bool isOutOfDate(DateTime now) => date != null && now.difference(date!) > const Duration(days: 7);
}

enum DetectionStatus { pending, quarantined, deleted, ignored }

class Detection {
  const Detection({
    required this.path,
    required this.threatName,
    this.status = DetectionStatus.pending,
    this.error,
    this.vaultName,
    this.id,
    this.source = DetectionSource.clamav,
    this.severity = Severity.threat,
  });

  final String path;
  final String threatName;
  final DetectionStatus status;
  final DetectionSource source;
  final Severity severity;

  /// Last action error, shown on the row.
  final String? error;
  final String? vaultName;

  /// Row id in the `detections` table once stored.
  final int? id;

  bool get needsAttention => status == DetectionStatus.pending;
  bool get isSuspicious => severity == Severity.suspicious;

  Detection copyWith({DetectionStatus? status, String? error, bool clearError = false, String? vaultName, int? id}) =>
      Detection(
        path: path,
        threatName: threatName,
        status: status ?? this.status,
        error: clearError ? null : (error ?? this.error),
        vaultName: vaultName ?? this.vaultName,
        id: id ?? this.id,
        source: source,
        severity: severity,
      );
}

/// Failure categories surfaced by services so the UI can show the right state.
enum ScannerErrorKind { signaturesMissing, engineUnavailable, other }

class ScannerException implements Exception {
  const ScannerException(this.kind, this.message);
  final ScannerErrorKind kind;
  final String message;

  @override
  String toString() => message;
}
