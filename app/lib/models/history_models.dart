/// Stored scans, detections and quarantine items (read side of L6).
library;

import 'scan_models.dart';

enum ScanRecordStatus {
  running,
  done,
  cancelled,
  failed;

  static ScanRecordStatus parse(String s) => values.firstWhere((v) => v.name == s, orElse: () => failed);
}

class ScanRecord {
  const ScanRecord({
    required this.id,
    required this.type,
    required this.targets,
    required this.startedAt,
    required this.status,
    this.finishedAt,
    this.counters = ScanCounters.zero,
    this.dbVersion,
  });

  final int id;
  final ScanType type;
  final List<String> targets;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final ScanRecordStatus status;
  final ScanCounters counters;
  final String? dbVersion;

  Duration? get duration => finishedAt?.difference(startedAt);
}

/// What happened to a detection (ROADMAP §7 `detections.action`).
enum DetectionAction {
  none,
  quarantined,
  deleted,
  ignored,
  restored;

  static DetectionAction parse(String? s) => values.firstWhere((v) => v.name == s, orElse: () => none);
}

class DetectionRecord {
  const DetectionRecord({
    required this.id,
    required this.scanId,
    required this.path,
    required this.threatName,
    required this.detectedAt,
    this.sha256,
    this.action = DetectionAction.none,
    this.source = 'clamav',
    this.severity = 'threat',
  });

  final int id;
  final int? scanId;
  final String path;
  final String threatName;
  final DateTime detectedAt;
  final String? sha256;
  final DetectionAction action;
  final String source;
  final String severity;

  bool get isSuspicious => severity == 'suspicious';

  /// A ransomware behavior alert (Phase 11): [path] is a folder, not a file.
  bool get isBehavior => source == 'behavior';

  /// "Win.Test.EICAR" or "Suspicious · YARA.Rule".
  String get label => isSuspicious ? 'Suspicious · $threatName' : threatName;
}

class QuarantineItem {
  const QuarantineItem({
    required this.id,
    required this.vaultName,
    required this.originalPath,
    required this.sha256,
    required this.threatName,
    required this.size,
    required this.quarantinedAt,
    this.detectionId,
    this.restoredAt,
    this.deletedAt,
  });

  final int id;
  final int? detectionId;
  final String vaultName;
  final String originalPath;
  final String sha256;
  final String threatName;
  final int size;
  final DateTime quarantinedAt;
  final DateTime? restoredAt;
  final DateTime? deletedAt;

  bool get isActive => restoredAt == null && deletedAt == null;
}

/// Totals since a point in time (Phase 10 dashboard statistics).
class UsageStats {
  const UsageStats({this.filesScanned = 0, this.scans = 0, this.threats = 0, this.blocked = 0});

  final int filesScanned;

  /// Manual and scheduled scans (real-time sessions not counted).
  final int scans;

  /// Findings with severity "threat".
  final int threats;

  /// Findings that were quarantined or deleted.
  final int blocked;
}
