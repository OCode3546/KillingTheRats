import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../models/scan_models.dart';
import '../../models/settings.dart';
import '../../services/desktop_services.dart';
import '../settings/settings_controller.dart';
import 'scan_controller.dart';

/// Is another app full screen? main() installs the native check.
final displayServiceProvider = Provider<DisplayService>((ref) => FixedDisplayService());

/// Why a running scan is on hold.
enum ScanPauseReason {
  battery('Paused while running on battery.'),
  lowBattery('Paused: the battery is low.'),
  quietMode('Paused while a full-screen app is running.');

  const ScanPauseReason(this.message);
  final String message;
}

class ScanGuardState {
  const ScanGuardState({this.reason, this.overridden = false, this.quiet = false});

  /// Set while a rule says the running scan should wait.
  final ScanPauseReason? reason;

  /// The user chose "Resume anyway" for this scan.
  final bool overridden;

  /// Quiet mode is active: a full-screen app runs and the setting is on.
  final bool quiet;

  bool get paused => reason != null && !overridden;
}

final scanGuardProvider = NotifierProvider<ScanGuard, ScanGuardState>(ScanGuard.new);

/// Phase 10: holds running scans on battery or low battery, and keeps quiet
/// while another app is full screen (scheduled scans wait, notifications are
/// held back and delivered afterwards). Checks every 30 seconds while the app
/// runs and right away when a scan starts or a setting changes.
class ScanGuard extends Notifier<ScanGuardState> {
  Timer? _timer;
  bool _paused = false;
  bool _checking = false;

  @override
  ScanGuardState build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(scanControllerProvider.select((s) => s.isScanning), (was, now) {
      if (now) {
        unawaited(check());
      } else {
        _onScanEnded();
      }
    });
    ref.listen(
      settingsProvider.select((s) => (s.quietMode, s.pauseScansOnBattery, s.pauseScansOnLowBattery)),
      (_, _) => unawaited(check()),
    );
    return const ScanGuardState();
  }

  void start({Duration every = const Duration(seconds: 30)}) {
    _timer ??= Timer.periodic(every, (_) => unawaited(check()));
    unawaited(check());
  }

  /// Decides whether the running scan should wait. Public for tests.
  Future<void> check() async {
    if (_checking) return;
    _checking = true;
    try {
      final settings = ref.read(settingsProvider);
      final quiet = settings.quietMode && await ref.read(displayServiceProvider).fullscreenActive();
      if (!ref.mounted) return;
      final scan = ref.read(scanControllerProvider);
      ScanPauseReason? reason;
      if (scan.isScanning) {
        final power = await ref.read(powerServiceProvider).read();
        if (!ref.mounted) return;
        reason = pauseReason(settings, power, quiet: quiet, type: scan.request?.type);
      }
      final wasQuiet = state.quiet;
      state = ScanGuardState(reason: reason, overridden: reason != null && state.overridden, quiet: quiet);
      await _apply();
      if (wasQuiet && !quiet) ref.read(userNotifierProvider).release();
    } finally {
      _checking = false;
    }
  }

  /// The rule, separate so it can be tested on its own.
  static ScanPauseReason? pauseReason(AppSettings s, PowerState power, {required bool quiet, ScanType? type}) {
    if (power.onBattery && s.pauseScansOnBattery) return ScanPauseReason.battery;
    final pct = power.percent;
    if (power.onBattery && s.pauseScansOnLowBattery && pct != null && pct <= AppSettings.lowBatteryPercent) {
      return ScanPauseReason.lowBattery;
    }
    if (quiet && type == ScanType.scheduled) return ScanPauseReason.quietMode;
    return null;
  }

  /// "Resume anyway" for the current scan.
  Future<void> resumeAnyway() async {
    state = ScanGuardState(reason: state.reason, overridden: true, quiet: state.quiet);
    await _apply();
  }

  void _onScanEnded() {
    state = ScanGuardState(quiet: state.quiet);
    unawaited(_apply());
  }

  Future<void> _apply() async {
    final want = state.paused;
    if (want == _paused) return;
    _paused = want;
    await ref.read(scannerServiceProvider).setPaused(want);
  }
}
