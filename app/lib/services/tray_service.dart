import 'dart:async';
import 'dart:io';

import '../l10n/labels.dart';

import 'package:nativeapi/nativeapi.dart' as native;
import 'package:nativeapi_flutter/nativeapi_flutter.dart' show ImageAsset;

/// Colour of the tray / menu bar icon.
enum TrayStatus { protected, warning, danger, paused }

enum TrayCommand { open, quickScan, togglePause, quit }

class TrayState {
  const TrayState({required this.status, required this.tooltip, this.paused = false, this.scanning = false});

  final TrayStatus status;
  final String tooltip;
  final bool paused;
  final bool scanning;

  @override
  bool operator ==(Object other) =>
      other is TrayState &&
      other.status == status &&
      other.tooltip == tooltip &&
      other.paused == paused &&
      other.scanning == scanning;

  @override
  int get hashCode => Object.hash(status, tooltip, paused, scanning);
}

abstract class TrayService {
  Future<void> init();
  void update(TrayState state);
  Stream<TrayCommand> get commands;
  Future<void> dispose();
}

/// System tray (Windows) / menu bar (macOS) icon with a context menu:
/// Open, Quick Scan, Pause/Resume protection, Quit.
class NativeTrayService implements TrayService {
  final _commands = StreamController<TrayCommand>.broadcast();
  native.TrayIcon? _icon;
  native.MenuItem? _scanItem;
  native.MenuItem? _pauseItem;
  final _images = <TrayStatus, native.Image>{};
  TrayState? _state;

  @override
  Stream<TrayCommand> get commands => _commands.stream;

  @override
  Future<void> init() async {
    try {
      if (!native.TrayManager.instance.isSupported()) return;
      final icon = native.TrayIcon.create();
      if (icon == null) return;
      _icon = icon;

      final menu = native.Menu.create()!;
      native.MenuItem item(String label, TrayCommand cmd) {
        final it = native.MenuItem.createWithLabelAndType(label, native.MenuItemType.normal)!;
        it.addListener((e) {
          if (e is native.MenuItemClickedEvent) _commands.add(cmd);
        });
        menu.addItem(it);
        return it;
      }

      final l = currentL10n();
      item(l.trayOpen, TrayCommand.open);
      _scanItem = item(l.quickScanButton, TrayCommand.quickScan);
      _pauseItem = item(l.trayPause, TrayCommand.togglePause);
      menu.addSeparator();
      item(l.trayQuit, TrayCommand.quit);

      icon.setContextMenu(menu);
      // macOS: click opens the menu (menu bar convention). Windows: left click
      // opens the window, right click the menu.
      icon.setContextMenuTrigger(
        Platform.isMacOS ? native.ContextMenuTrigger.clicked : native.ContextMenuTrigger.rightClicked,
      );
      icon.addListener((e) {
        if (!Platform.isMacOS && (e is native.TrayIconClickedEvent || e is native.TrayIconDoubleClickedEvent)) {
          _commands.add(TrayCommand.open);
        }
      });
      icon.iconSize = const native.Size(width: 18, height: 18);
      update(const TrayState(status: TrayStatus.protected, tooltip: 'KillingTheRats'));
      icon.setVisible(true);
    } catch (_) {
      _icon = null; // No tray on this desktop: the window still works.
    }
  }

  native.Image? _image(TrayStatus s) {
    final cached = _images[s];
    if (cached != null) return cached;
    final img = ImageAsset.fromAsset('assets/tray/tray_${s.name}.png');
    if (img != null) _images[s] = img;
    return img ?? _images[TrayStatus.protected];
  }

  @override
  void update(TrayState state) {
    final icon = _icon;
    if (icon == null || state == _state) return;
    _state = state;
    final img = _image(state.status);
    if (img != null) icon.icon = img;
    icon.setTooltip(state.tooltip);
    final l = currentL10n();
    _pauseItem?.label = state.paused ? l.trayResume : l.trayPause;
    _scanItem?.label = state.scanning ? l.viewRunningScan : l.quickScanButton;
  }

  @override
  Future<void> dispose() async {
    _icon?.setVisible(false);
    _icon?.dispose();
    _icon = null;
    for (final img in _images.values) {
      img.dispose();
    }
    _images.clear();
    await _commands.close();
  }
}

class FakeTrayService implements TrayService {
  final controller = StreamController<TrayCommand>.broadcast();
  TrayState? state;

  @override
  Stream<TrayCommand> get commands => controller.stream;

  @override
  Future<void> init() async {}

  @override
  void update(TrayState s) => state = s;

  @override
  Future<void> dispose() => controller.close();
}
