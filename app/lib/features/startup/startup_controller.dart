import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../models/scan_models.dart';
import '../../models/startup_models.dart';
import '../../services/startup_service.dart';
import '../scan/scan_controller.dart';

class StartupState {
  const StartupState({
    this.items = const [],
    this.loginItems = const [],
    this.loading = false,
    this.loaded = false,
    this.error,
    this.loginItemsLoaded = false,
    this.loginItemsLoading = false,
    this.loginError,
    this.busy = const {},
    this.actionError,
  });

  final List<StartupItem> items;
  final List<StartupItem> loginItems;
  final bool loading;
  final bool loaded;
  final String? error;
  final bool loginItemsLoaded;
  final bool loginItemsLoading;
  final String? loginError;

  /// Keys of items with an action in progress.
  final Set<String> busy;
  final String? actionError;

  /// Everything, suspicious first, then by name.
  List<StartupItem> get all {
    final list = [...items, ...loginItems];
    list.sort((a, b) {
      if (a.suspicious != b.suspicious) return a.suspicious ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  int get suspiciousCount => all.where((i) => i.suspicious).length;

  StartupState copyWith({
    List<StartupItem>? items,
    List<StartupItem>? loginItems,
    bool? loading,
    bool? loaded,
    String? error,
    bool clearError = false,
    bool? loginItemsLoaded,
    bool? loginItemsLoading,
    String? loginError,
    bool clearLoginError = false,
    Set<String>? busy,
    String? actionError,
    bool clearActionError = false,
  }) => StartupState(
    items: items ?? this.items,
    loginItems: loginItems ?? this.loginItems,
    loading: loading ?? this.loading,
    loaded: loaded ?? this.loaded,
    error: clearError ? null : (error ?? this.error),
    loginItemsLoaded: loginItemsLoaded ?? this.loginItemsLoaded,
    loginItemsLoading: loginItemsLoading ?? this.loginItemsLoading,
    loginError: clearLoginError ? null : (loginError ?? this.loginError),
    busy: busy ?? this.busy,
    actionError: clearActionError ? null : (actionError ?? this.actionError),
  );
}

final startupControllerProvider = NotifierProvider.autoDispose<StartupController, StartupState>(StartupController.new);

class StartupController extends Notifier<StartupState> {
  @override
  StartupState build() {
    Future.microtask(refresh);
    return const StartupState(loading: true);
  }

  StartupService get _service => ref.read(startupServiceProvider);

  Future<void> refresh() async {
    if (!ref.mounted) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final items = await _service.list();
      if (!ref.mounted) return;
      state = state.copyWith(items: items, loading: false, loaded: true);
      if (state.loginItemsLoaded) await loadLoginItems();
    } on StartupException catch (e) {
      if (ref.mounted) state = state.copyWith(loading: false, loaded: true, error: e.message);
    } catch (e) {
      if (ref.mounted) state = state.copyWith(loading: false, loaded: true, error: e.toString());
    }
  }

  /// macOS Login Items (asks System Events; macOS may show a permission prompt).
  Future<void> loadLoginItems() async {
    state = state.copyWith(loginItemsLoading: true, clearLoginError: true);
    try {
      final items = await _service.loginItems();
      if (ref.mounted) state = state.copyWith(loginItems: items, loginItemsLoaded: true, loginItemsLoading: false);
    } on StartupException catch (e) {
      if (ref.mounted) state = state.copyWith(loginItemsLoading: false, loginError: e.message);
    }
  }

  bool canToggle(StartupItem item) => _service.canToggle(item);

  Future<void> setEnabled(StartupItem item, bool enabled) async {
    state = state.copyWith(busy: {...state.busy, item.key}, clearActionError: true);
    try {
      await _service.setEnabled(item, enabled);
    } on StartupException catch (e) {
      if (ref.mounted) state = state.copyWith(actionError: '${item.name}: ${e.message}');
    } catch (e) {
      if (ref.mounted) state = state.copyWith(actionError: '${item.name}: $e');
    }
    if (!ref.mounted) return;
    state = state.copyWith(busy: {...state.busy}..remove(item.key));
    await refresh();
  }

  /// Starts a custom scan of the item's program. Returns false if a scan is
  /// already running or there is no program file.
  Future<bool> scan(StartupItem item) async {
    final program = item.program;
    if (program == null || !item.programExists) return false;
    return ref.read(scanControllerProvider.notifier).start(ScanRequest(type: ScanType.custom, paths: [program]));
  }
}
