import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../models/settings.dart';
import '../../services/desktop_services.dart';
import '../scan/scan_guard.dart';
import '../../l10n/labels.dart';

/// Settings as loaded at startup (main() overrides it with the stored ones).
final initialSettingsProvider = Provider<AppSettings>((ref) => const AppSettings(onboardingDone: true));

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  Future<void> _saving = Future.value();

  @override
  AppSettings build() => ref.read(initialSettingsProvider);

  /// Applies [change] right away and persists it (saves run one at a time).
  Future<void> update(AppSettings Function(AppSettings s) change) {
    state = change(state);
    final snapshot = state;
    final repo = ref.read(settingsRepositoryProvider);
    final now = ref.read(clockProvider)();
    return _saving = _saving.then((_) => repo.save(snapshot, now: now)).catchError((Object _) {});
  }
}

final themeModeProvider = Provider<ThemeMode>(
  (ref) => switch (ref.watch(settingsProvider.select((s) => s.theme))) {
    ThemePreference.system => ThemeMode.system,
    ThemePreference.light => ThemeMode.light,
    ThemePreference.dark => ThemeMode.dark,
  },
);

/// The folders real-time protection watches (defaults: Downloads, Desktop).
final watchedFoldersProvider = Provider<List<String>>(
  (ref) =>
      ref.watch(settingsProvider.select((s) => s.watchedFolders)) ?? ref.watch(scanTargetsProvider).defaultWatched(),
);

/// Shows a desktop notification unless the user turned them off.
final userNotifierProvider = Provider<UserNotifier>((ref) => UserNotifier(ref));

class UserNotifier {
  UserNotifier(this._ref);
  final Ref _ref;

  /// Held back while quiet mode is active (Phase 10).
  final held = <(String, String, String)>[];
  static const _maxHeld = 20;

  /// [urgent] notifications (possible ransomware) are never held back by
  /// quiet mode: the user has to act while it is happening.
  void show(String title, String body, {String tag = 'ktr', bool urgent = false}) {
    if (!_ref.read(settingsProvider).notifications) return;
    if (!urgent && _ref.read(scanGuardProvider).quiet) {
      if (held.length < _maxHeld) held.add((title, body, tag));
      return;
    }
    final NotificationService n = _ref.read(notificationServiceProvider);
    n.show(title, body, tag: tag);
  }

  /// Quiet mode ended: shows what was held back (the last three, plus a
  /// count of the rest).
  void release() {
    if (held.isEmpty) return;
    final items = List.of(held);
    held.clear();
    final NotificationService n = _ref.read(notificationServiceProvider);
    final shown = items.length > 3 ? items.sublist(items.length - 3) : items;
    if (items.length > 3) {
      n.show(currentL10n().notifWhileBusy, currentL10n().notifEarlier(items.length - 3), tag: 'quiet');
    }
    for (final (title, body, tag) in shown) {
      n.show(title, body, tag: tag);
    }
  }
}
