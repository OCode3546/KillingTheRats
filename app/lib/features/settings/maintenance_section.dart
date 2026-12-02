import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../services/agent/agent_supervisor.dart';
import '../../services/app_update_service.dart';
import '../../services/diagnostics.dart';
import '../../services/settings_transfer.dart';
import '../../services/uninstall_service.dart';
import 'settings_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../l10n/labels.dart';
import 'settings_screen.dart' show SettingsSection;

/// "Save as…" dialog; returns the chosen path. Overridden in tests.
final saveLocationProvider = Provider<Future<String?> Function(String suggestedName, String label, String ext)>(
  (ref) => (name, label, ext) async {
    final loc = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: [
        XTypeGroup(label: label, extensions: [ext]),
      ],
    );
    return loc?.path;
  },
);

/// "Open…" dialog for a single file; returns its text. Overridden in tests.
final openTextFileProvider = Provider<Future<String?> Function(String label, String ext)>(
  (ref) => (label, ext) async {
    final f = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: label, extensions: [ext]),
      ],
    );
    return f?.readAsString();
  },
);

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) => NoopAppUpdateService());

/// Called after the uninstaller removed everything; main() quits the app.
final quitAppProvider = Provider<Future<void> Function()>((ref) => () async {});

/// Settings → Maintenance: protection process, updates, settings file,
/// diagnostics and uninstall (Phases 8–10).
class MaintenanceSection extends ConsumerWidget {
  const MaintenanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supervisor = ref.watch(agentSupervisorProvider);
    final status = ref.watch(agentStatusProvider).value;
    final updates = ref.watch(appUpdateServiceProvider);
    final l = AppLocalizations.of(context);

    return SettingsSection(
      title: l.maintTitle,
      children: [
        ListTile(
          leading: const Icon(Icons.memory),
          title: Text(l.maintProcess),
          subtitle: Text(_processSummary(l, supervisor, status)),
          trailing: supervisor == null
              ? null
              : OutlinedButton(onPressed: () => _clearCache(context, ref), child: Text(l.maintClearCache)),
        ),
        ListTile(
          leading: const Icon(Icons.system_update_alt),
          title: Text(l.maintAppUpdates),
          subtitle: Text(updates.isConfigured ? l.maintAppUpdatesBody : l.maintUnavailable),
          trailing: OutlinedButton(
            onPressed: updates.isConfigured ? () => unawaited(updates.checkNow()) : null,
            child: Text(l.maintCheckUpdates),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.import_export),
          title: Text(l.maintSettingsFile),
          subtitle: Text(l.maintSettingsFileBody),
          trailing: Wrap(
            spacing: Space.s,
            children: [
              OutlinedButton(onPressed: () => _export(context, ref), child: Text(l.historyExport)),
              OutlinedButton(onPressed: () => _import(context, ref), child: Text(l.maintImport)),
            ],
          ),
        ),
        ListTile(
          leading: const Icon(Icons.medical_information_outlined),
          title: Text(l.maintDiagnostics),
          subtitle: Text(l.maintDiagnosticsBody),
          trailing: OutlinedButton(
            onPressed: () => _saveDiagnostics(context, ref),
            child: Text(l.maintSaveDiagnostics),
          ),
        ),
        if (appBundlePath() != null && Platform.isMacOS)
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: context.status.danger),
            title: Text(l.maintUninstall),
            subtitle: Text(l.maintUninstallBody),
            trailing: OutlinedButton(onPressed: () => _uninstall(context, ref), child: Text(l.maintUninstallButton)),
          ),
      ],
    );
  }

  static String _processSummary(AppLocalizations l, AgentSupervisor? s, AgentStatus? status) {
    if (s == null) return l.maintInProcess;
    final pid = s.info?['pid'];
    final restarts = status?.restarts ?? 0;
    final state = switch (status?.state) {
      AgentState.ready => pid == null ? l.maintAgentRunning : l.maintAgentRunningPid('$pid'),
      AgentState.restarting => l.maintRestarting,
      AgentState.failed => l.maintNotRunning(status?.message ?? l.unknownError),
      _ => l.protectionStarting,
    };
    final cached = s.info?['cache_entries'];
    return [
      state,
      if (restarts > 0) l.maintRestarts(restarts),
      if (cached is int && cached > 0) l.maintCached(formatCount(cached)),
    ].join(' · ');
  }

  static void _snack(BuildContext context, String text) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  static Future<void> _clearCache(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(agentSupervisorProvider)?.request('cache_clear');
      if (context.mounted) _snack(context, AppLocalizations.of(context).maintCacheCleared);
    } on Object catch (e) {
      if (context.mounted) _snack(context, AppLocalizations.of(context).maintCacheClearFailed('$e'));
    }
  }

  static Future<void> _export(BuildContext context, WidgetRef ref) async {
    final path = await ref.read(saveLocationProvider)(
      'killingtherats-settings.json',
      currentL10n().settingsTitle,
      'json',
    );
    if (path == null) return;
    try {
      await File(path).writeAsString(SettingsTransfer.export(ref.read(settingsProvider)));
      if (context.mounted) _snack(context, AppLocalizations.of(context).maintExported);
    } on FileSystemException catch (e) {
      if (context.mounted) _snack(context, AppLocalizations.of(context).maintSaveFailed(e.message));
    }
  }

  static Future<void> _import(BuildContext context, WidgetRef ref) async {
    final text = await ref.read(openTextFileProvider)(currentL10n().settingsTitle, 'json');
    if (text == null) return;
    try {
      final next = SettingsTransfer.import(text, ref.read(settingsProvider));
      await ref.read(settingsProvider.notifier).update((_) => next);
      if (context.mounted) _snack(context, AppLocalizations.of(context).maintImported);
    } on FormatException catch (e) {
      if (context.mounted) _snack(context, e.message);
    }
  }

  static Future<void> _saveDiagnostics(BuildContext context, WidgetRef ref) async {
    final paths = ref.read(appPathsProvider);
    final bundle = DiagnosticsBundle(dataDir: paths.root, clock: ref.read(clockProvider));
    final path = await ref.read(saveLocationProvider)(bundle.suggestedName(), currentL10n().maintZipArchive, 'zip');
    if (path == null) return;
    final sig = ref.read(signatureInfoProvider).value;
    final supervisor = ref.read(agentSupervisorProvider);
    final bytes = bundle.build(
      summary: {
        'app_version': ref.read(appVersionProvider),
        'scanner': supervisor == null ? 'in-process' : 'hs-agent',
        'agent': supervisor?.info,
        'agent_status': ref.read(agentStatusProvider).value?.toString(),
        'signatures': sig == null
            ? null
            : {'version': sig.version, 'count': sig.signatureCount, 'date': sig.date?.toIso8601String()},
        'settings': DiagnosticsBundle.redact(ref.read(settingsProvider).toMap()),
      },
    );
    try {
      await File(path).writeAsBytes(bytes);
      if (context.mounted) _snack(context, AppLocalizations.of(context).maintDiagnosticsSaved);
    } on FileSystemException catch (e) {
      if (context.mounted) _snack(context, AppLocalizations.of(context).maintSaveFailed(e.message));
    }
  }

  static Future<void> _uninstall(BuildContext context, WidgetRef ref) async {
    var keep = true;
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(l.maintUninstallTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.maintUninstallDialogBody),
              const SizedBox(height: Space.m),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: keep,
                onChanged: (v) => setState(() => keep = v ?? true),
                title: Text(l.maintKeepData),
                subtitle: Text(l.maintKeepDataBody),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: ctx.status.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.maintUninstallConfirm),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await ref.read(protectionServiceProvider).stop();
    await ref.read(agentLoginServiceProvider).setEnabled(false);
    await ref.read(loginItemServiceProvider).setEnabled(false);
    await ref.read(agentSupervisorProvider)?.stop(shutdownAgent: true);
    final paths = ref.read(appPathsProvider);
    UninstallPlan(dataDir: paths.root, keepQuarantineAndHistory: keep).run();
    final bundle = appBundlePath();
    if (bundle != null) await moveAppToTrash(bundle);
    await ref.read(quitAppProvider)();
  }
}
