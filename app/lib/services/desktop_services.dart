/// Small OS integration services (L7) behind interfaces so the app logic is
/// testable: notifications, login item, power source and the main window.
library;

import 'dart:async';
import 'dart:io';

import 'package:nativeapi/nativeapi.dart' as native;
import 'package:window_manager/window_manager.dart';

// --------------------------------------------------------------- notifications

abstract class NotificationService {
  Future<void> init();
  void show(String title, String body, {String tag = 'ktr'});
}

/// Notification Center (macOS) / toast notifications (Windows) via nativeapi.
class NativeNotificationService implements NotificationService {
  bool _ready = false;

  @override
  Future<void> init() async {
    try {
      _ready = native.NotificationManager.instance.isSupported() && native.NotificationManager.instance.initialize();
    } catch (_) {
      _ready = false;
    }
  }

  @override
  void show(String title, String body, {String tag = 'ktr'}) {
    if (!_ready) return;
    try {
      native.NotificationManager.instance.show(title, body, tag, '');
    } catch (_) {
      // A notification is never worth crashing over.
    }
  }
}

class SilentNotificationService implements NotificationService {
  final shown = <(String, String)>[];

  @override
  Future<void> init() async {}

  @override
  void show(String title, String body, {String tag = 'ktr'}) => shown.add((title, body));
}

// --------------------------------------------------------------- login item

abstract class LoginItemService {
  bool get isSupported;
  Future<void> setEnabled(bool enabled);
}

/// Start at login, hidden in the tray (`--hidden`). macOS: Login Items;
/// Windows: the Run key.
class NativeLoginItemService implements LoginItemService {
  static const id = 'nl.killingtherats.killingtherats';

  native.LaunchAtLogin? _item;

  native.LaunchAtLogin? get _handle {
    if (_item != null) return _item;
    try {
      if (!native.LaunchAtLogin.isSupported()) return null;
      _item = native.LaunchAtLogin.createWithIdAndDisplayName(id, 'KillingTheRats');
      _item?.setProgram(Platform.resolvedExecutable, const ['--hidden']);
    } catch (_) {
      _item = null;
    }
    return _item;
  }

  @override
  bool get isSupported => _handle != null;

  @override
  Future<void> setEnabled(bool enabled) async {
    final h = _handle;
    if (h == null) return;
    if (h.isEnabled == enabled) return;
    enabled ? h.enable() : h.disable();
  }
}

class NoopLoginItemService implements LoginItemService {
  bool? enabled;

  @override
  bool get isSupported => false;

  @override
  Future<void> setEnabled(bool value) async => enabled = value;
}

// --------------------------------------------------------------- power

/// Power source and charge (Phase 10).
class PowerState {
  const PowerState({required this.onBattery, this.percent});
  final bool onBattery;

  /// 0–100, null when unknown (desktops).
  final int? percent;

  static const mains = PowerState(onBattery: false);
}

abstract class PowerService {
  /// True when the computer runs on battery right now.
  Future<bool> isOnBattery();

  /// Power source and battery level.
  Future<PowerState> read() async => PowerState(onBattery: await isOnBattery());
}

/// "  -InternalBattery-0 (id=…)	85%; discharging; 3:12 remaining" → 85.
int? parsePmsetPercent(String out) {
  final m = RegExp(r'(\d{1,3})%;').firstMatch(out);
  return m == null ? null : int.parse(m.group(1)!).clamp(0, 100);
}

class SystemPowerService implements PowerService {
  @override
  Future<PowerState> read() async {
    try {
      if (Platform.isMacOS) {
        final out = (await Process.run('pmset', ['-g', 'batt'])).stdout as String;
        return PowerState(onBattery: out.contains("'Battery Power'"), percent: parsePmsetPercent(out));
      }
      if (Platform.isWindows) {
        final r = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          r'$b = Get-CimInstance -ClassName Win32_Battery | Select-Object -First 1; "$($b.BatteryStatus) $($b.EstimatedChargeRemaining)"',
        ]);
        final parts = (r.stdout as String).trim().split(' ');
        return PowerState(
          onBattery: parts.isNotEmpty && parts[0] == '1',
          percent: parts.length > 1 ? int.tryParse(parts[1]) : null,
        );
      }
    } on ProcessException {
      // Unknown: assume mains power.
    }
    return PowerState.mains;
  }

  @override
  Future<bool> isOnBattery() async {
    try {
      if (Platform.isMacOS) {
        final r = await Process.run('pmset', ['-g', 'batt']);
        return (r.stdout as String).contains("'Battery Power'");
      }
      if (Platform.isWindows) {
        // BatteryStatus 1 = discharging. Desktops have no Win32_Battery.
        final r = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          '(Get-CimInstance -ClassName Win32_Battery | Select-Object -First 1).BatteryStatus',
        ]);
        return (r.stdout as String).trim() == '1';
      }
    } on ProcessException {
      // Unknown: assume mains power so scheduled scans still run.
    }
    return false;
  }
}

class FixedPowerService implements PowerService {
  FixedPowerService({this.onBattery = false, this.percent});
  bool onBattery;
  int? percent;

  @override
  Future<bool> isOnBattery() async => onBattery;

  @override
  Future<PowerState> read() async => PowerState(onBattery: onBattery, percent: percent);
}

// --------------------------------------------------------------- display

/// Is another app running full screen? (Phase 10 quiet mode)
abstract class DisplayService {
  Future<bool> fullscreenActive();
}

class FixedDisplayService implements DisplayService {
  FixedDisplayService({this.fullscreen = false});
  bool fullscreen;

  @override
  Future<bool> fullscreenActive() async => fullscreen;
}

// --------------------------------------------------------------- window

abstract class AppWindow {
  Future<void> show();
  Future<void> hide();

  /// The user is looking at the app (visible and focused).
  Future<bool> isActive();
}

class DesktopAppWindow implements AppWindow {
  @override
  Future<void> show() async {
    await windowManager.show();
    await windowManager.focus();
  }

  @override
  Future<void> hide() => windowManager.hide();

  @override
  Future<bool> isActive() async => await windowManager.isVisible() && await windowManager.isFocused();
}

class HeadlessAppWindow implements AppWindow {
  bool visible = true;
  bool focused = true;

  @override
  Future<void> show() async => visible = focused = true;

  @override
  Future<void> hide() async => visible = focused = false;

  @override
  Future<bool> isActive() async => visible && focused;
}
