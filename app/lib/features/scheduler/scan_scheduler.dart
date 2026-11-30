import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../models/scan_models.dart';
import '../../models/settings.dart';
import '../scan/scan_controller.dart';
import '../scan/scan_guard.dart';
import '../settings/settings_controller.dart';

/// First scheduled time strictly after [after], in local time.
DateTime nextScheduledRun(ScanSchedule s, DateTime after) {
  final local = after.toLocal();
  var day = DateTime(local.year, local.month, local.day);
  if (s.frequency == ScheduleFrequency.weekly) {
    day = DateTime(day.year, day.month, day.day + (s.weekday - day.weekday) % 7);
  }
  var candidate = DateTime(day.year, day.month, day.day, s.hour, s.minute);
  final step = s.frequency == ScheduleFrequency.weekly ? 7 : 1;
  while (!candidate.isAfter(local)) {
    // Calendar arithmetic, so DST changes keep the wall-clock time.
    candidate = DateTime(candidate.year, candidate.month, candidate.day + step, s.hour, s.minute);
  }
  return candidate;
}

class SchedulerState {
  const SchedulerState({this.anchor, this.lastRun, this.lastSkippedOnBattery = false});

  /// When the current schedule was set; the first run is the next slot after it.
  final DateTime? anchor;
  final DateTime? lastRun;
  final bool lastSkippedOnBattery;

  DateTime? nextRun(ScanSchedule s) {
    if (!s.isEnabled) return null;
    final base = lastRun ?? anchor;
    return base == null ? null : nextScheduledRun(s, base);
  }

  Map<String, Object?> toJson() => {
    'anchor': anchor?.millisecondsSinceEpoch,
    'lastRun': lastRun?.millisecondsSinceEpoch,
    'skipped': lastSkippedOnBattery,
  };

  factory SchedulerState.fromJson(Map<String, Object?> m) {
    DateTime? t(Object? v) => v is int ? DateTime.fromMillisecondsSinceEpoch(v, isUtc: true) : null;
    return SchedulerState(anchor: t(m['anchor']), lastRun: t(m['lastRun']), lastSkippedOnBattery: m['skipped'] == true);
  }
}

final scanSchedulerProvider = NotifierProvider<ScanScheduler, SchedulerState>(ScanScheduler.new);

/// Runs the scheduled Quick Scan. Checks once a minute while the app runs;
/// a slot missed while the computer slept runs on the next check.
class ScanScheduler extends Notifier<SchedulerState> {
  static const _stateKey = 'scan_schedule';
  Timer? _timer;
  late Future<void> _loaded;
  bool _ticking = false;

  @override
  SchedulerState build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(settingsProvider.select((s) => s.schedule), (prev, next) {
      if (prev != next) unawaited(_resetAnchor());
    });
    _loaded = _load();
    return const SchedulerState();
  }

  DateTime _now() => ref.read(clockProvider)();

  Future<void> _load() async {
    try {
      final stored = SchedulerState.fromJson(await ref.read(settingsRepositoryProvider).readState(_stateKey));
      if (!ref.mounted) return;
      state = SchedulerState(
        anchor: stored.anchor ?? _now(),
        lastRun: stored.lastRun,
        lastSkippedOnBattery: stored.lastSkippedOnBattery,
      );
      if (stored.anchor == null) await _persist();
    } catch (_) {
      state = SchedulerState(anchor: _now());
    }
  }

  /// A changed schedule starts counting from now (no instant catch-up run).
  Future<void> _resetAnchor() async {
    await _loaded;
    state = SchedulerState(anchor: _now());
    await _persist();
  }

  Future<void> _persist() async {
    if (!ref.mounted) return;
    try {
      await ref.read(settingsRepositoryProvider).writeState(_stateKey, state.toJson());
    } catch (_) {}
  }

  void start({Duration every = const Duration(minutes: 1)}) {
    _timer ??= Timer.periodic(every, (_) => tick());
    unawaited(tick());
  }

  /// Starts the scheduled scan if it is due. Returns true if a scan started.
  Future<bool> tick() async {
    await _loaded;
    if (_ticking) return false;
    _ticking = true;
    try {
      final schedule = ref.read(settingsProvider).schedule;
      final due = state.nextRun(schedule);
      final now = _now();
      if (due == null || now.isBefore(due)) return false;
      if (ref.read(scanControllerProvider).isScanning) return false; // try again next minute
      // Quiet mode: wait until the full-screen app is gone (Phase 10).
      if (ref.read(settingsProvider).quietMode && await ref.read(displayServiceProvider).fullscreenActive()) {
        return false;
      }
      if (!ref.mounted) return false;

      final onBattery = schedule.skipOnBattery && await ref.read(powerServiceProvider).isOnBattery();
      if (!ref.mounted) return false;
      if (onBattery) {
        state = SchedulerState(anchor: state.anchor, lastRun: now, lastSkippedOnBattery: true);
        await _persist();
        return false;
      }
      state = SchedulerState(anchor: state.anchor, lastRun: now);
      await _persist();
      final request = ref.read(scanTargetsProvider).request(ScanType.scheduled);
      return await ref.read(scanControllerProvider.notifier).start(request);
    } finally {
      _ticking = false;
    }
  }
}
