import 'dart:async';
import 'dart:io';

import '../../models/scan_models.dart';
import '../detection_layers.dart';
import '../protection_service.dart';
import '../scanner_service.dart';
import 'agent_connection.dart';
import 'agent_supervisor.dart';
import '../../l10n/labels.dart';

/// errno values for "permission denied" (EPERM, EACCES).
const _permissionCodes = {1, 13};

int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);
String? _str(Object? v) => v is String ? v : null;

DetectionSource _source(Object? v) => switch (_int(v)) {
  1 => DetectionSource.yara,
  2 => DetectionSource.hashList,
  3 => DetectionSource.behavior,
  _ => DetectionSource.clamav,
};

Severity _severity(Object? v) => _int(v) == 1 ? Severity.suspicious : Severity.threat;

ScannerException _scannerError(Object e) {
  if (e is AgentRequestException) {
    return ScannerException(
      e.status == AgentRequestException.db ? ScannerErrorKind.signaturesMissing : ScannerErrorKind.other,
      e.message,
    );
  }
  if (e is AgentDisconnectedException) return ScannerException(ScannerErrorKind.engineUnavailable, e.message);
  return ScannerException(ScannerErrorKind.engineUnavailable, '$e');
}

/// [ScannerService] that runs everything in `hs-agent` (Phase 8). Screens
/// don't change: this is the same interface as [FfiScannerService].
class AgentScannerService implements ScannerService {
  AgentScannerService(this.supervisor);

  final AgentSupervisor supervisor;
  Map<String, Object?>? _info;

  @override
  Future<void> init({required String dbDir}) async {
    await Directory(dbDir).create(recursive: true);
    try {
      _info = await supervisor.request('init');
    } on Object catch (e) {
      throw _scannerError(e);
    }
  }

  @override
  Stream<ScanEvent> scan(ScanRequest request) {
    final out = StreamController<ScanEvent>();
    StreamSubscription<Map<String, Object?>>? events;
    StreamSubscription<AgentStatus>? statuses;
    var id = -1;
    var last = ScanCounters.zero;
    String? lastPath;
    var finished = false;

    Future<void> finish(ScanEvent done) async {
      if (finished) return;
      finished = true;
      out.add(done);
      await events?.cancel();
      await statuses?.cancel();
      await out.close();
    }

    ScanCounters counters(Map<String, Object?> m) => ScanCounters(
      filesScanned: _int(m['files']),
      bytesScanned: _int(m['bytes']),
      threatsFound: _int(m['threats']),
      filesSkipped: _int(m['skipped']),
      errors: _int(m['errors']),
      filesCached: _int(m['cached']),
    );

    void onEvent(Map<String, Object?> m) {
      if (m['evt'] != 'scan' || m['scan'] != id || finished) return;
      switch (m['type']) {
        case 'progress':
          last = counters(m);
          lastPath = _str(m['path']) ?? lastPath;
          out.add(ScanProgress(last, _str(m['path'])));
        case 'threat':
          out.add(
            ScanThreat(
              _str(m['path']) ?? '',
              _str(m['threat']) ?? 'Unknown',
              source: _source(m['source']),
              severity: _severity(m['severity']),
            ),
          );
        case 'error':
          out.add(
            ScanFileError(
              _str(m['path']) ?? '',
              _str(m['message']) ?? 'error',
              isPermissionDenied: _permissionCodes.contains(_int(m['code'])),
            ),
          );
        case 'done':
          final status = _int(m['status']);
          final outcome = switch (status) {
            0 => ScanOutcome.completed,
            AgentRequestException.cancelled => ScanOutcome.cancelled,
            _ => ScanOutcome.failed,
          };
          final message = _str(m['message']);
          unawaited(
            finish(
              ScanDone(
                counters(m),
                outcome,
                outcome == ScanOutcome.failed
                    ? (message == null ? currentL10n().scanCouldNotRun : currentL10n().scanCouldNotRunReason(message))
                    : null,
              ),
            ),
          );
      }
    }

    out.onListen = () async {
      final AgentConnection conn;
      try {
        conn = await supervisor.connection(timeout: const Duration(seconds: 20));
      } on Object catch (e) {
        await finish(ScanDone(ScanCounters.zero, ScanOutcome.failed, _scannerError(e).message));
        return;
      }
      // Subscribe before sending so no event can slip past.
      events = supervisor.events.listen(onEvent);
      statuses = supervisor.statuses.listen((s) {
        if (s.state != AgentState.ready) {
          unawaited(
            finish(
              ScanDone(
                last,
                ScanOutcome.failed,
                lastPath == null ? currentL10n().scanStoppedUnexpectedly : currentL10n().scanStoppedWhile('$lastPath'),
              ),
            ),
          );
        }
      });
      id = conn.send('scan', {
        'paths': request.paths,
        'exclusions': request.exclusions,
        'max_file_size': request.maxFileSize,
        'low_priority': request.lowPriority,
      }, onError: (e) => unawaited(finish(ScanDone(ScanCounters.zero, ScanOutcome.failed, _scannerError(e).message))));
    };
    out.onCancel = () async {
      await events?.cancel();
      await statuses?.cancel();
    };
    return out.stream;
  }

  @override
  Future<void> cancel() async {
    try {
      await supervisor.request('cancel', const {}, const Duration(seconds: 2));
    } on Object {
      // Nothing to cancel if the agent is gone.
    }
  }

  @override
  Future<void> setPaused(bool paused) async {
    try {
      await supervisor.request('pause', {'paused': paused}, const Duration(seconds: 2));
    } on Object {
      // Best effort.
    }
  }

  @override
  Future<SignatureInfo> signatureInfo() async {
    final Map<String, Object?> i;
    try {
      i = await supervisor.request('info');
    } on Object catch (e) {
      throw _scannerError(e);
    }
    _info = i;
    if (i['engine'] != 'ready') {
      throw const ScannerException(ScannerErrorKind.engineUnavailable, 'The scanner is not initialised.');
    }
    final t = _int(i['db_time']);
    return SignatureInfo(
      version: _str(i['db_version']) ?? '',
      date: t == 0 ? null : DateTime.fromMillisecondsSinceEpoch(t * 1000, isUtc: true),
      signatureCount: _int(i['signatures']),
      engineVersion: _str(i['core_version']) ?? '',
    );
  }

  @override
  Future<void> reloadSignatures() async {
    try {
      await supervisor.request('reload', const {}, const Duration(minutes: 2));
    } on Object catch (e) {
      throw ScannerException(ScannerErrorKind.signaturesMissing, _scannerError(e).message);
    }
  }

  /// Last `info` the agent reported (yara availability, counts).
  Map<String, Object?>? get lastInfo => _info ?? supervisor.info;

  @override
  Future<void> dispose() async {}
}

/// Vault operations in the agent. The vault folder is fixed by the agent
/// (data/quarantine), so the UI only sends paths and item names.
class AgentVaultService implements VaultService {
  AgentVaultService(this.supervisor);
  final AgentSupervisor supervisor;

  @override
  Future<VaultEntry> quarantine(String path) async {
    try {
      final r = await supervisor.request('quarantine', {'path': path});
      return VaultEntry(name: _str(r['name']) ?? '', sha256: _str(r['sha256']) ?? '');
    } on Object catch (e) {
      throw ScannerException(ScannerErrorKind.other, _scannerError(e).message);
    }
  }

  @override
  Future<void> restore(String vaultName, String destination) async {
    try {
      await supervisor.request('restore', {'name': vaultName, 'path': destination});
    } on AgentRequestException catch (e) {
      if (e.status == AgentRequestException.exists) {
        throw RestoreDestinationException(destination, RestoreConflict.fileExists);
      }
      throw ScannerException(ScannerErrorKind.other, e.message);
    } on Object catch (e) {
      throw _scannerError(e);
    }
  }

  @override
  Future<void> delete(String vaultName) async {
    try {
      await supervisor.request('vault_delete', {'name': vaultName});
    } on AgentRequestException catch (e) {
      if (e.status != AgentRequestException.notFound) throw ScannerException(ScannerErrorKind.other, e.message);
    } on Object catch (e) {
      throw _scannerError(e);
    }
  }

  @override
  Future<void> deleteFile(String path) => File(path).delete();
}

/// Real-time protection in the agent. The agent keeps watching after the UI
/// quits and restores the watcher after a restart; events that arrived while
/// the UI was closed are replayed on connect.
class AgentProtectionService implements ProtectionService {
  AgentProtectionService(this.supervisor) {
    _sub = supervisor.events.listen(_onEvent);
    _events = StreamController<ProtectionEvent>.broadcast(onListen: _flush);
  }

  final AgentSupervisor supervisor;
  late final StreamController<ProtectionEvent> _events;
  late final StreamSubscription<Map<String, Object?>> _sub;
  final _backlog = <ProtectionEvent>[];
  bool _running = false;

  @override
  bool get isRunning => _running;

  @override
  Stream<ProtectionEvent> get events => _events.stream;

  void _flush() {
    final pending = List.of(_backlog);
    _backlog.clear();
    pending.forEach(_events.add);
  }

  void _onEvent(Map<String, Object?> m) {
    if (m['evt'] != 'watch') return;
    final path = _str(m['path']) ?? '';
    final size = _int(m['size']);
    final ProtectionEvent e = switch (m['type']) {
      'threat' => ProtectionThreat(
        path,
        _str(m['threat']) ?? 'Unknown',
        size: size,
        vaultEntry: _str(m['vault']) == null
            ? null
            : VaultEntry(name: _str(m['vault'])!, sha256: _str(m['sha256']) ?? ''),
        quarantineError: _str(m['vault']) == null ? _str(m['error']) : null,
        source: _source(m['source']),
        severity: _severity(m['severity']),
      ),
      'behavior' => ProtectionBehavior(
        path,
        _str(m['threat']) ?? 'Behavior.Ransomware',
        files: _int(m['files']),
        notes: _int(m['notes']),
      ),
      'error' => ProtectionError(path, _str(m['error']) ?? 'error'),
      _ => ProtectionScanned(path, size),
    };
    // Keep threats that arrive before anyone listens (replayed at start-up).
    if (_events.hasListener) {
      _events.add(e);
    } else if (e is! ProtectionScanned && _backlog.length < 500) {
      _backlog.add(e);
    }
  }

  @override
  Future<void> start(ProtectionConfig config) async {
    try {
      await supervisor.request('watch_start', {
        'paths': config.folders,
        'exclusions': config.exclusions,
        'max_file_size': config.maxFileSize,
        'settle_ms': config.settle.inMilliseconds,
        'auto_quarantine': config.quarantineDir != null,
        'behavior': config.ransomwareGuard,
      });
      _running = true;
    } on AgentRequestException catch (e) {
      throw ScannerException(
        e.status == AgentRequestException.unsupported ? ScannerErrorKind.other : ScannerErrorKind.engineUnavailable,
        e.status == AgentRequestException.notFound ? 'A watched folder does not exist.' : e.message,
      );
    } on Object catch (e) {
      throw _scannerError(e);
    }
  }

  @override
  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    try {
      await supervisor.request('watch_stop', const {}, const Duration(seconds: 5));
    } on Object {
      // The agent is gone; nothing is being watched.
    }
  }

  Future<void> dispose() async {
    await _sub.cancel();
    await _events.close();
  }
}

/// YARA rules and hash lists, loaded into the agent's engine.
class AgentDetectionLayers implements DetectionLayersService {
  AgentDetectionLayers(this.supervisor);
  final AgentSupervisor supervisor;

  @override
  bool get yaraAvailable => supervisor.info?['yara_available'] == true;

  @override
  Future<YaraStatus> setYaraRules(List<String> dirs) async {
    try {
      final r = await supervisor.request('set_yara', {'paths': dirs}, const Duration(minutes: 1));
      return YaraStatus(rules: _int(r['rules']), badFiles: _int(r['bad_files']), error: _str(r['first_error']));
    } on Object catch (e) {
      throw ScannerException(ScannerErrorKind.other, _scannerError(e).message);
    }
  }

  @override
  Future<int> setHashLists(List<String> files) async {
    try {
      final r = await supervisor.request('set_hashes', {'paths': files}, const Duration(minutes: 1));
      return _int(r['count']);
    } on Object catch (e) {
      throw ScannerException(ScannerErrorKind.other, _scannerError(e).message);
    }
  }
}
