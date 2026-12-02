import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../models/scan_models.dart';
import '../settings/settings_controller.dart';
import '../../l10n/labels.dart';

class UpdateState {
  const UpdateState({this.running = false, this.lastAttempt, this.lastSuccess, this.lastError, this.progress});

  final bool running;
  final DateTime? lastAttempt;
  final DateTime? lastSuccess;

  /// Message of the last failed attempt; cleared by a successful one.
  final String? lastError;

  /// Latest freshclam output line while running.
  final String? progress;

  UpdateState copyWith({
    bool? running,
    DateTime? lastAttempt,
    DateTime? lastSuccess,
    String? lastError,
    bool clearError = false,
    String? progress,
    bool clearProgress = false,
  }) => UpdateState(
    running: running ?? this.running,
    lastAttempt: lastAttempt ?? this.lastAttempt,
    lastSuccess: lastSuccess ?? this.lastSuccess,
    lastError: clearError ? null : (lastError ?? this.lastError),
    progress: clearProgress ? null : (progress ?? this.progress),
  );

  Map<String, Object?> toJson() => {
    'lastAttempt': lastAttempt?.millisecondsSinceEpoch,
    'lastSuccess': lastSuccess?.millisecondsSinceEpoch,
    'lastError': lastError,
  };

  factory UpdateState.fromJson(Map<String, Object?> m) {
    DateTime? t(Object? v) => v is int ? DateTime.fromMillisecondsSinceEpoch(v, isUtc: true) : null;
    return UpdateState(
      lastAttempt: t(m['lastAttempt']),
      lastSuccess: t(m['lastSuccess']),
      lastError: m['lastError'] is String ? m['lastError']! as String : null,
    );
  }
}

final updateControllerProvider = NotifierProvider<UpdateController, UpdateState>(UpdateController.new);

/// Keeps signatures current with freshclam: on first run, every
/// [AppSettings.updateIntervalHours] while the app runs, and on demand.
/// Never contacts the mirrors more than once an hour (ClamAV rate-limits);
/// a manual retry after a failure is allowed after a few seconds (freshclam
/// itself honours the mirrors' cool-down after a rate-limit answer).
class UpdateController extends Notifier<UpdateState> {
  static const minGap = Duration(hours: 1);
  static const retryAfterFailure = Duration(seconds: 10);
  static const _stateKey = 'signature_updates';

  Timer? _timer;
  late Future<void> _loaded;

  @override
  UpdateState build() {
    ref.onDispose(() => _timer?.cancel());
    _loaded = _load();
    return const UpdateState();
  }

  Future<void> _load() async {
    try {
      final stored = UpdateState.fromJson(await ref.read(settingsRepositoryProvider).readState(_stateKey));
      if (!ref.mounted) return;
      state = UpdateState(
        running: state.running,
        lastAttempt: state.lastAttempt ?? stored.lastAttempt,
        lastSuccess: state.lastSuccess ?? stored.lastSuccess,
        lastError: state.lastAttempt == null ? stored.lastError : state.lastError,
        progress: state.progress,
      );
    } catch (_) {
      // No stored status: behaves like a first run.
    }
  }

  DateTime _now() => ref.read(clockProvider)();

  /// Automatic check: the interval has passed and the hourly limit allows it.
  bool isDue(DateTime now) {
    final last = state.lastAttempt;
    if (last != null && now.difference(last) < minGap) return false;
    final ok = state.lastSuccess;
    final interval = Duration(hours: ref.read(settingsProvider).updateIntervalHours);
    return ok == null || now.difference(ok) >= interval;
  }

  /// Whether "Check now" may contact the mirrors.
  bool canCheckNow(DateTime now) {
    final last = state.lastAttempt;
    if (last == null) return true;
    final gap = now.difference(last);
    return gap >= minGap || (state.lastError != null && gap >= retryAfterFailure);
  }

  /// Checks every 10 minutes whether an update is due. Also checks now.
  void startSchedule({Duration every = const Duration(minutes: 10)}) {
    _timer ??= Timer.periodic(every, (_) => checkIfDue());
    unawaited(checkIfDue());
  }

  Future<void> checkIfDue() async {
    await _loaded;
    if (!state.running && isDue(_now())) await check();
  }

  /// Runs freshclam. Returns true when signatures are current afterwards.
  /// [manual] applies the "Check now" rules instead of [isDue].
  Future<bool> check({bool manual = false}) async {
    await _loaded;
    if (state.running) return false;
    if (manual && !canCheckNow(_now())) return state.lastError == null;

    state = state.copyWith(running: true, clearProgress: true);
    final notifier = ref.read(userNotifierProvider);
    final outcome = await ref
        .read(signatureUpdaterProvider)
        .run(onOutput: (line) => ref.mounted ? state = state.copyWith(progress: line) : null);
    if (!ref.mounted) return outcome.ok;
    final now = _now();

    if (outcome.ok) {
      state = state.copyWith(running: false, lastAttempt: now, lastSuccess: now, clearError: true, clearProgress: true);
      await _persist();
      final info = await _applySignatures(reload: outcome.updated);
      if (outcome.updated && info != null) {
        notifier.show(currentL10n().notifSigUpdated, currentL10n().notifSigUpdatedBody(info.version), tag: 'update');
      }
      return true;
    }
    state = state.copyWith(running: false, lastAttempt: now, lastError: outcome.error, clearProgress: true);
    await _persist();
    notifier.show(currentL10n().notifSigFailed, outcome.error ?? currentL10n().unknown, tag: 'update');
    return false;
  }

  Future<void> _persist() async {
    if (!ref.mounted) return;
    try {
      await ref.read(settingsRepositoryProvider).writeState(_stateKey, state.toJson());
    } catch (_) {}
  }

  /// Loads the new signatures: starts the engine if it wasn't running (first
  /// run), otherwise reloads it in place so scans keep going.
  Future<SignatureInfo?> _applySignatures({required bool reload}) async {
    if (!ref.mounted) return null;
    final current = ref.read(signatureInfoProvider);
    try {
      if (current.hasValue && !current.hasError) {
        if (reload) await ref.read(scannerServiceProvider).reloadSignatures();
        if (!reload) return current.value;
      }
      ref.invalidate(signatureInfoProvider);
      return await ref.read(signatureInfoProvider.future);
    } catch (e) {
      state = state.copyWith(lastError: 'Downloaded, but the signatures could not be loaded: $e');
      return null;
    }
  }
}
