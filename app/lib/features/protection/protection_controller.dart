import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../data/history_repository.dart';
import '../../models/history_models.dart';
import '../../models/scan_models.dart';
import '../../models/settings.dart';
import '../../services/protection_service.dart';
import '../settings/settings_controller.dart';

enum ProtectionPhase {
  /// Turned off in Settings.
  off,

  /// Paused from the tray (until resumed or the app restarts).
  paused,
  starting,
  on,

  /// Waiting for the engine (signatures missing or still loading).
  waiting,
  error,
}

class ProtectionState {
  const ProtectionState({
    this.phase = ProtectionPhase.off,
    this.folders = const [],
    this.message,
    this.counters = ScanCounters.zero,
  });

  final ProtectionPhase phase;
  final List<String> folders;
  final String? message;

  /// Files scanned and threats found since protection started this session.
  final ScanCounters counters;

  bool get isActive => phase == ProtectionPhase.on;

  ProtectionState copyWith({ProtectionPhase? phase, List<String>? folders, String? message, ScanCounters? counters}) =>
      ProtectionState(
        phase: phase ?? this.phase,
        folders: folders ?? this.folders,
        message: message,
        counters: counters ?? this.counters,
      );
}

final protectionControllerProvider = NotifierProvider<ProtectionController, ProtectionState>(ProtectionController.new);

/// Recent real-time findings for the Dashboard and Protection screen.
final recentRealtimeDetectionsProvider = StreamProvider<List<DetectionRecord>>(
  (ref) => ref.watch(historyRepositoryProvider).watchRecentRealtimeDetections(limit: 5),
);

/// Starts and stops real-time protection to match Settings, the tray's
/// pause switch and the engine; records findings and notifies the user.
class ProtectionController extends Notifier<ProtectionState> {
  bool _paused = false;
  StreamSubscription<ProtectionEvent>? _sub;
  String? _runningKey;
  Future<void> _sync = Future.value();
  Future<int?>? _session; // `scans` row of this protection session
  Timer? _flush;
  bool _disposed = false;

  late HistoryRepository _history;
  ScanCounters _counters = ScanCounters.zero; // mirrors state.counters; readable during dispose
  late DateTime Function() _clock;

  @override
  ProtectionState build() {
    final service = ref.read(protectionServiceProvider);
    _history = ref.read(historyRepositoryProvider);
    _clock = ref.read(clockProvider);
    _sub = service.events.listen(_onEvent);
    ref.listen(settingsProvider, (prev, next) {
      if (prev == null || _configKey(prev) != _configKey(next)) resync();
    });
    ref.listen(watchedFoldersProvider, (_, _) => resync());
    ref.listen(signatureInfoProvider, (_, _) => resync());
    ref.onDispose(() {
      _disposed = true;
      _sub?.cancel();
      _flush?.cancel();
      unawaited(service.stop());
      unawaited(_closeSession());
    });
    Future.microtask(resync);
    return const ProtectionState();
  }

  String _configKey(AppSettings s) => [
    s.protectionEnabled,
    s.protectionAction.name,
    s.ransomwareGuard,
    s.maxFileSizeMb,
    ...s.exclusions,
    '|',
    ...?s.watchedFolders,
  ].join('\u0000');

  DateTime _now() => _clock();

  bool get isPaused => _paused;

  void setPaused(bool paused) {
    if (_paused == paused) return;
    _paused = paused;
    resync();
  }

  void togglePause() => setPaused(!_paused);

  /// Re-evaluates whether protection should run. Calls are serialised.
  Future<void> resync() => _sync = _sync.then((_) => _apply()).catchError((Object _) {});

  Future<void> _apply() async {
    if (_disposed || !ref.mounted) return;
    final settings = ref.read(settingsProvider);
    final service = ref.read(protectionServiceProvider);
    final folders = ref.read(watchedFoldersProvider).where(ref.read(folderExistsProvider)).toList();

    if (!settings.protectionEnabled || _paused) {
      await _stop(service);
      state = state.copyWith(phase: settings.protectionEnabled ? ProtectionPhase.paused : ProtectionPhase.off);
      return;
    }
    final engine = ref.read(signatureInfoProvider);
    if (!engine.hasValue || engine.hasError) {
      await _stop(service);
      state = state.copyWith(
        phase: ProtectionPhase.waiting,
        message: engine.hasError ? 'Real-time protection starts once virus signatures are available.' : null,
      );
      return;
    }
    if (folders.isEmpty) {
      await _stop(service);
      state = state.copyWith(phase: ProtectionPhase.error, folders: const [], message: 'No folders to watch.');
      return;
    }

    final paths = ref.read(appPathsProvider);
    final config = ProtectionConfig(
      folders: folders,
      exclusions: settings.exclusions,
      maxFileSize: settings.maxFileSizeBytes,
      quarantineDir: settings.protectionAction == ProtectionAction.quarantine ? paths.quarantine : null,
      ransomwareGuard: settings.ransomwareGuard,
    );
    final key = [
      ...config.folders,
      '|',
      ...config.exclusions,
      config.maxFileSize,
      config.quarantineDir,
      config.ransomwareGuard,
    ].join('\u0000');
    if (service.isRunning && key == _runningKey) return;

    state = state.copyWith(phase: ProtectionPhase.starting, folders: folders);
    try {
      await service.start(config);
      _runningKey = key;
      _session ??= _openSession(folders);
      state = state.copyWith(phase: ProtectionPhase.on, folders: folders);
    } catch (e) {
      _runningKey = null;
      state = state.copyWith(phase: ProtectionPhase.error, folders: folders, message: e.toString());
    }
  }

  Future<void> _stop(ProtectionService service) async {
    _runningKey = null;
    if (service.isRunning) await service.stop();
    await _closeSession();
  }

  Future<int?> _openSession(List<String> folders) async {
    try {
      return await _history.startScan(ScanRequest(type: ScanType.realtime, paths: folders), _now());
    } catch (_) {
      return null;
    }
  }

  Future<void> _closeSession() async {
    final session = _session;
    _session = null;
    _flush?.cancel();
    _flush = null;
    final history = _history;
    final counters = _counters;
    _counters = ScanCounters.zero;
    final at = _now();
    final id = await session;
    if (id == null) return;
    try {
      await history.finishScan(id, status: ScanRecordStatus.done, counters: counters, at: at);
    } catch (_) {}
    if (!_disposed) state = state.copyWith(phase: state.phase, counters: ScanCounters.zero);
  }

  void _count({int files = 0, int bytes = 0, int threats = 0, int errors = 0}) {
    final c = _counters;
    _counters = ScanCounters(
      filesScanned: c.filesScanned + files,
      bytesScanned: c.bytesScanned + bytes,
      threatsFound: c.threatsFound + threats,
      errors: c.errors + errors,
    );
    state = state.copyWith(phase: state.phase, message: state.message, counters: _counters);
    final history = _history;
    _flush ??= Timer(const Duration(seconds: 5), () async {
      _flush = null;
      final id = await _session;
      if (id == null || _disposed) return;
      try {
        await history.updateCounters(id, _counters);
      } catch (_) {}
    });
  }

  Future<void> _onEvent(ProtectionEvent e) async {
    switch (e) {
      case ProtectionScanned(:final size):
        _count(files: 1, bytes: size);
      case ProtectionError():
        _count(errors: 1);
      case ProtectionBehavior(:final path, :final threatName, :final files, :final notes):
        final history = ref.read(historyRepositoryProvider);
        final notifier = ref.read(userNotifierProvider);
        final scanId = await (_session ?? Future.value());
        await history.addDetection(
          scanId: scanId,
          path: path,
          threatName: threatName,
          at: _now(),
          action: DetectionAction.none,
          source: DetectionSource.behavior,
          severity: Severity.suspicious,
        );
        notifier.show(
          'Possible ransomware activity',
          '$files files in ${p.basename(path)} were just rewritten with encrypted-looking content'
              '${notes > 0 ? ' and a ransom note appeared' : ''}. If you did not do this, disconnect from the '
              'network and unplug backup drives now, then open KillingTheRats.',
          tag: 'ransomware',
          urgent: true,
        );
      case ProtectionThreat(
        :final path,
        :final threatName,
        :final size,
        :final vaultEntry,
        :final quarantineError,
        :final source,
        :final severity,
      ):
        _count(files: 1, bytes: size, threats: 1);
        final history = ref.read(historyRepositoryProvider);
        final quarantine = ref.read(quarantineServiceProvider);
        final notifier = ref.read(userNotifierProvider);
        final at = _now();
        final scanId = await (_session ?? Future.value());
        final detectionId = await history.addDetection(
          scanId: scanId,
          path: path,
          threatName: threatName,
          at: at,
          sha256: vaultEntry?.sha256,
          action: vaultEntry == null ? DetectionAction.none : DetectionAction.quarantined,
          source: source,
          severity: severity,
        );
        final name = p.basename(path);
        if (severity == Severity.suspicious) {
          notifier.show(
            'Suspicious file',
            '$name matches $threatName. It was left in place; open KillingTheRats to decide what to do.',
            tag: 'rt',
          );
        } else if (vaultEntry != null) {
          await quarantine.record(vaultEntry, path: path, threatName: threatName, size: size, detectionId: detectionId);
          notifier.show('Threat quarantined', '$name contained $threatName and was moved to quarantine.', tag: 'rt');
        } else {
          notifier.show(
            'Threat found',
            quarantineError == null
                ? '$name contains $threatName. Open KillingTheRats to deal with it.'
                : '$name contains $threatName, but it could not be quarantined: $quarantineError',
            tag: 'rt',
          );
        }
    }
  }

  /// "Quarantine" on a real-time finding the user was only notified about.
  /// Not offered for behavior alerts, whose path is a folder.
  Future<void> quarantine(DetectionRecord d) => ref
      .read(quarantineServiceProvider)
      .quarantine(path: d.path, threatName: d.threatName, detectionId: d.id)
      .then((_) {});

  Future<void> ignore(DetectionRecord d) =>
      ref.read(historyRepositoryProvider).setDetectionAction(d.id, DetectionAction.ignored);
}
