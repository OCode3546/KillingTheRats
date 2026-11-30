import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../features/dashboard/dashboard_status.dart';
import '../features/protection/protection_controller.dart';
import '../features/scan/scan_controller.dart';
import '../features/scan/scan_guard.dart';
import '../features/scheduler/scan_scheduler.dart';
import '../features/settings/settings_controller.dart';
import '../features/updates/update_controller.dart';
import '../models/scan_models.dart';
import '../services/agent/agent_supervisor.dart';
import '../services/tray_service.dart';
import 'providers.dart';
import 'routes.dart';

/// Makes the app behave like a background security app (L7): tray icon and
/// menu, close-to-tray, notifications, start at login, and the timers for
/// scheduled scans and signature updates. Created once by main().
class DesktopIntegration {
  DesktopIntegration(this._container, {required this._tray, required this._onQuit});

  final ProviderContainer _container;
  final TrayService _tray;
  final Future<void> Function() _onQuit;
  final _subs = <ProviderSubscription<Object?>>[];
  StreamSubscription<TrayCommand>? _commands;
  bool _quitting = false;

  T _read<T>(ProviderListenable<T> p) => _container.read(p);

  /// After hs-agent restarts, reload what the screens show about it.
  void _onAgentStatus(AgentStatus? prev, AgentStatus? next) {
    final was = prev?.state, now = next?.state;
    if (now == AgentState.ready && (was == AgentState.restarting || was == AgentState.failed)) {
      _container.invalidate(signatureInfoProvider);
    }
    _updateTray();
  }

  Future<void> start({bool timers = true}) async {
    await _read(notificationServiceProvider).init();
    await _tray.init();
    _commands = _tray.commands.listen(_onTrayCommand);

    _subs
      ..add(_container.listen(dashboardStatusProvider, (_, _) => _updateTray()))
      ..add(_container.listen(protectionControllerProvider, (_, _) => _updateTray()))
      ..add(_container.listen(scanControllerProvider.select((s) => s.isScanning), (_, _) => _updateTray()))
      ..add(
        _container.listen<ScanPhase>(
          scanControllerProvider.select((s) => s.phase),
          (prev, next) => unawaited(_onScanPhase(prev, next)),
        ),
      )
      ..add(
        _container.listen<bool>(
          settingsProvider.select((s) => s.startAtLogin),
          (_, enabled) => unawaited(_read(loginItemServiceProvider).setEnabled(enabled)),
          fireImmediately: true,
        ),
      )
      // Phase 8: hs-agent starts at login when protection should run.
      ..add(
        _container.listen<(bool, bool)>(
          settingsProvider.select((s) => (s.startAtLogin, s.protectionEnabled)),
          (_, v) => unawaited(_read(agentLoginServiceProvider).setEnabled(v.$1 && v.$2)),
          fireImmediately: true,
        ),
      )
      ..add(
        _container.listen<AsyncValue<AgentStatus>>(
          agentStatusProvider,
          (prev, next) => _onAgentStatus(prev?.value, next.value),
        ),
      );
    _updateTray();

    if (timers) {
      _read(updateControllerProvider.notifier).startSchedule();
      _read(scanSchedulerProvider.notifier).start();
      _read(scanGuardProvider.notifier).start();
    }
  }

  /// The window's close button. Returns true when the app should quit.
  Future<bool> onCloseRequested() async {
    if (_read(settingsProvider).closeToTray && !_quitting) {
      await _read(appWindowProvider).hide();
      return false;
    }
    await quit();
    return true;
  }

  Future<void> showWindow() => _read(appWindowProvider).show();

  Future<void> quit() async {
    if (_quitting) return;
    _quitting = true;
    await dispose();
    await _onQuit();
  }

  Future<void> dispose() async {
    for (final s in _subs) {
      s.close();
    }
    _subs.clear();
    await _commands?.cancel();
    await _tray.dispose();
  }

  TrayState trayState() {
    final status = _read(dashboardStatusProvider);
    final prot = _read(protectionControllerProvider);
    final scanning = _read(scanControllerProvider).isScanning;
    final paused = prot.phase == ProtectionPhase.paused;
    final (TrayStatus icon, String text) = switch (status.kind) {
      DashboardStatusKind.threats => (TrayStatus.danger, '${status.pendingThreats} threat(s) need attention'),
      DashboardStatusKind.signaturesMissing => (TrayStatus.danger, 'Virus signatures missing'),
      DashboardStatusKind.engineError => (TrayStatus.danger, 'Scanner unavailable'),
      DashboardStatusKind.outOfDate => (TrayStatus.warning, 'Signatures out of date'),
      DashboardStatusKind.loading => (TrayStatus.warning, 'Starting…'),
      DashboardStatusKind.protected =>
        paused || prot.phase == ProtectionPhase.off
            ? (TrayStatus.paused, paused ? 'Real-time protection paused' : 'Real-time protection off')
            : (TrayStatus.protected, 'You’re protected'),
    };
    return TrayState(
      status: icon,
      tooltip: 'KillingTheRats: $text${scanning ? ' · scanning' : ''}',
      paused: paused,
      scanning: scanning,
    );
  }

  void _updateTray() => _tray.update(trayState());

  Future<void> _onTrayCommand(TrayCommand c) async {
    switch (c) {
      case TrayCommand.open:
        await showWindow();
      case TrayCommand.quickScan:
        final scanning = _read(scanControllerProvider).isScanning;
        if (!scanning) {
          unawaited(_read(scanControllerProvider.notifier).start(_read(scanTargetsProvider).request(ScanType.quick)));
        }
        _read(routerProvider).go(Routes.scanProgress);
        if (scanning) await showWindow();
      case TrayCommand.togglePause:
        _read(protectionControllerProvider.notifier).togglePause();
      case TrayCommand.quit:
        await quit();
    }
  }

  /// "Scan finished" when the user isn't looking at the app (or for scheduled
  /// scans); threats are always worth a notification.
  Future<void> _onScanPhase(ScanPhase? prev, ScanPhase next) async {
    if (prev != ScanPhase.scanning || next == ScanPhase.scanning) return;
    final s = _read(scanControllerProvider);
    final type = s.request?.type ?? ScanType.custom;
    final threats = s.detections.length;
    final active = await _read(appWindowProvider).isActive();
    if (active && type != ScanType.scheduled && threats == 0) return;
    final notifier = _read(userNotifierProvider);
    switch (next) {
      case ScanPhase.finished:
        notifier.show(
          threats == 0 ? '${type.label} finished' : '${type.label}: $threats threat${threats == 1 ? '' : 's'} found',
          threats == 0
              ? 'No threats found in ${s.counters.filesScanned} files.'
              : 'Open KillingTheRats to quarantine or delete ${threats == 1 ? 'it' : 'them'}.',
          tag: 'scan',
        );
      case ScanPhase.failed:
        notifier.show('${type.label} failed', s.failure ?? 'The scan could not be completed.', tag: 'scan');
      case ScanPhase.cancelled:
        if (threats > 0) notifier.show('${type.label} cancelled', '$threats threat(s) were found before it stopped.');
      default:
        break;
    }
  }
}
