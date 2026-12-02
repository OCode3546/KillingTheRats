import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../models/history_models.dart';
import '../../models/scan_models.dart';
import '../settings/settings_controller.dart';
import '../../l10n/labels.dart';

/// idle → scanning → finished | cancelled | failed → (new scan) scanning …
enum ScanPhase { idle, scanning, finished, cancelled, failed }

class ScanFileProblem {
  const ScanFileProblem(this.path, this.message);
  final String path;
  final String message;
}

class ScanState {
  const ScanState({
    this.phase = ScanPhase.idle,
    this.request,
    this.startedAt,
    this.finishedAt,
    this.counters = ScanCounters.zero,
    this.currentPath,
    this.detections = const [],
    this.problems = const [],
    this.permissionDenied = 0,
    this.failure,
    this.cancelRequested = false,
    this.scanId,
  });

  /// Only the first problems are kept for display; counters hold the total.
  static const maxProblems = 200;

  final ScanPhase phase;
  final ScanRequest? request;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final ScanCounters counters;
  final String? currentPath;
  final List<Detection> detections;
  final List<ScanFileProblem> problems;
  final int permissionDenied;
  final String? failure;
  final bool cancelRequested;

  /// Row id in the `scans` table.
  final int? scanId;

  bool get isScanning => phase == ScanPhase.scanning;
  bool get hasResult => phase == ScanPhase.finished || phase == ScanPhase.cancelled || phase == ScanPhase.failed;
  int get pendingThreats => detections.where((d) => d.needsAttention).length;

  Duration? elapsed(DateTime now) {
    if (startedAt == null) return null;
    return (finishedAt ?? now).difference(startedAt!);
  }

  ScanState copyWith({
    ScanPhase? phase,
    DateTime? finishedAt,
    ScanCounters? counters,
    String? currentPath,
    List<Detection>? detections,
    List<ScanFileProblem>? problems,
    int? permissionDenied,
    String? failure,
    bool? cancelRequested,
    int? scanId,
  }) => ScanState(
    phase: phase ?? this.phase,
    request: request,
    startedAt: startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
    counters: counters ?? this.counters,
    currentPath: currentPath ?? this.currentPath,
    detections: detections ?? this.detections,
    problems: problems ?? this.problems,
    permissionDenied: permissionDenied ?? this.permissionDenied,
    failure: failure ?? this.failure,
    cancelRequested: cancelRequested ?? this.cancelRequested,
    scanId: scanId ?? this.scanId,
  );
}

final scanControllerProvider = NotifierProvider<ScanController, ScanState>(ScanController.new);

class ScanController extends Notifier<ScanState> {
  StreamSubscription<ScanEvent>? _sub;

  /// Detection row ids, by path, for the current scan (inserted in the background).
  final _detectionIds = <String, Future<int?>>{};
  Future<int?>? _scanRow;

  @override
  ScanState build() {
    ref.onDispose(() => _sub?.cancel());
    return const ScanState();
  }

  DateTime _now() => ref.read(clockProvider)();

  /// Starts a scan unless one is already running. Returns false if ignored.
  /// The user's exclusions and size limit from Settings are added.
  Future<bool> start(ScanRequest request) async {
    if (state.isScanning) return false;
    final settings = ref.read(settingsProvider);
    request = request.withSettings(exclusions: settings.exclusions, maxFileSize: settings.maxFileSizeBytes);
    state = ScanState(phase: ScanPhase.scanning, request: request, startedAt: _now());
    _detectionIds.clear();
    final startedAt = state.startedAt!;
    _scanRow = _persist(() => ref.read(historyRepositoryProvider).startScan(request, startedAt));

    if (request.paths.isEmpty) {
      _finish(ScanPhase.failed, failure: currentL10n().scanNothingToScan);
      return true;
    }

    try {
      await ref.read(signatureInfoProvider.future);
    } catch (e) {
      _finish(ScanPhase.failed, failure: e.toString());
      return true;
    }
    if (!state.isScanning) return true; // cancelled while the engine was loading

    final scanner = ref.read(scannerServiceProvider);
    final Stream<ScanEvent> stream;
    try {
      stream = scanner.scan(request);
    } catch (e) {
      _finish(ScanPhase.failed, failure: e.toString());
      return true;
    }
    _sub = stream.listen(
      _onEvent,
      onError: (Object e) => _finish(ScanPhase.failed, failure: e.toString()),
      onDone: () {
        if (state.isScanning) _finish(ScanPhase.failed, failure: currentL10n().scanStoppedUnexpectedly);
      },
    );
    return true;
  }

  /// Database writes never break a scan; a failure just leaves no record.
  Future<T?> _persist<T>(Future<T> Function() write) async {
    try {
      return await write();
    } catch (_) {
      return null;
    }
  }

  void _onEvent(ScanEvent e) {
    switch (e) {
      case ScanProgress(:final counters, :final currentPath):
        state = state.copyWith(counters: counters, currentPath: currentPath);
      case ScanThreat(:final path, :final threatName, :final source, :final severity):
        state = state.copyWith(
          detections: [
            ...state.detections,
            Detection(path: path, threatName: threatName, source: source, severity: severity),
          ],
        );
        final at = _now();
        final history = ref.read(historyRepositoryProvider);
        _detectionIds[path] = _scanRow!.then(
          (scanId) => _persist(
            () => history.addDetection(
              scanId: scanId,
              path: path,
              threatName: threatName,
              at: at,
              source: source,
              severity: severity,
            ),
          ),
        );
      case ScanFileError(:final path, :final message, :final isPermissionDenied):
        state = state.copyWith(
          problems: state.problems.length < ScanState.maxProblems
              ? [...state.problems, ScanFileProblem(path, message)]
              : null,
          permissionDenied: state.permissionDenied + (isPermissionDenied ? 1 : 0),
        );
      case ScanDone(:final counters, :final outcome, :final errorMessage):
        state = state.copyWith(counters: counters);
        _finish(switch (outcome) {
          ScanOutcome.completed => ScanPhase.finished,
          ScanOutcome.cancelled => ScanPhase.cancelled,
          ScanOutcome.failed => ScanPhase.failed,
        }, failure: errorMessage);
    }
  }

  void _finish(ScanPhase phase, {String? failure}) {
    _sub?.cancel();
    _sub = null;
    state = state.copyWith(phase: phase, finishedAt: _now(), failure: failure);
    final s = state;
    final dbVersion = ref.read(signatureInfoProvider).value?.version;
    final history = ref.read(historyRepositoryProvider);
    final row = _scanRow;
    if (row != null) {
      unawaited(
        row.then((id) async {
          if (id == null) return;
          if (ref.mounted && state.scanId == null && identical(state.request, s.request)) {
            state = state.copyWith(scanId: id);
          }
          await _persist(
            () => history.finishScan(
              id,
              status: switch (phase) {
                ScanPhase.cancelled => ScanRecordStatus.cancelled,
                ScanPhase.failed => ScanRecordStatus.failed,
                _ => ScanRecordStatus.done,
              },
              counters: s.counters,
              at: s.finishedAt!,
              dbVersion: dbVersion,
            ),
          );
        }),
      );
    }
  }

  Future<void> cancel() async {
    if (!state.isScanning) return;
    state = state.copyWith(cancelRequested: true);
    if (_sub == null) {
      _finish(ScanPhase.cancelled); // still loading the engine
      return;
    }
    await ref.read(scannerServiceProvider).cancel();
  }

  /// Back to idle (keeps nothing). Ignored while scanning.
  void reset() {
    if (!state.isScanning) state = const ScanState();
  }

  // --- actions on results --------------------------------------------------

  Future<int?> _idOf(String path) => _detectionIds[path] ?? Future.value();

  Future<void> quarantine(Iterable<String> paths) => _act(paths, (d) async {
    final item = await ref
        .read(quarantineServiceProvider)
        .quarantine(path: d.path, threatName: d.threatName, detectionId: await _idOf(d.path));
    return d.copyWith(status: DetectionStatus.quarantined, vaultName: item.vaultName, clearError: true);
  });

  Future<void> delete(Iterable<String> paths) => _act(paths, (d) async {
    await ref.read(quarantineServiceProvider).deleteFile(d.path, detectionId: await _idOf(d.path));
    return d.copyWith(status: DetectionStatus.deleted, clearError: true);
  });

  Future<void> ignore(Iterable<String> paths) => _act(paths, (d) async {
    final id = await _idOf(d.path);
    if (id != null) {
      await _persist(() => ref.read(historyRepositoryProvider).setDetectionAction(id, DetectionAction.ignored));
    }
    return d.copyWith(status: DetectionStatus.ignored, clearError: true);
  });

  Future<void> _act(Iterable<String> paths, Future<Detection> Function(Detection d) action) async {
    final targets = paths.toSet();
    for (final path in targets) {
      final i = state.detections.indexWhere((d) => d.path == path && d.needsAttention);
      if (i < 0) continue;
      Detection updated;
      try {
        updated = await action(state.detections[i]);
      } catch (e) {
        updated = state.detections[i].copyWith(error: e.toString());
      }
      final list = [...state.detections];
      final j = list.indexWhere((d) => d.path == path);
      if (j >= 0) list[j] = updated;
      state = state.copyWith(detections: list);
    }
  }
}
