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

    return SettingsSection(
      title: 'Maintenance',
      children: [
        ListTile(
          leading: const Icon(Icons.memory),
          title: const Text('Scanner process'),
          subtitle: Text(_processSummary(supervisor, status)),
          trailing: supervisor == null
              ? null
              : OutlinedButton(onPressed: () => _clearCache(context, ref), child: const Text('Clear scan cache')),
        ),
        ListTile(
          leading: const Icon(Icons.system_update_alt),
          title: const Text('App updates'),
          subtitle: Text(
            updates.isConfigured
                ? 'Checked daily. Updates are signed and verified before they install.'
                : 'Not available in this build.',
          ),
          trailing: OutlinedButton(
            onPressed: updates.isConfigured ? () => unawaited(updates.checkNow()) : null,
            child: const Text('Check for updates…'),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.import_export),
          title: const Text('Settings file'),
          subtitle: const Text('Copy your settings to another computer. API keys are not exported.'),
          trailing: Wrap(
            spacing: Space.s,
            children: [
              OutlinedButton(onPressed: () => _export(context, ref), child: const Text('Export…')),
              OutlinedButton(onPressed: () => _import(context, ref), child: const Text('Import…')),
            ],
          ),
        ),
        ListTile(
          leading: const Icon(Icons.medical_information_outlined),
          title: const Text('Diagnostics'),
          subtitle: const Text(
            'Saves logs and version details as a zip you can attach to a bug report. '
            'Nothing is sent anywhere; history, quarantined files and API keys are never included.',
          ),
          trailing: OutlinedButton(
            onPressed: () => _saveDiagnostics(context, ref),
            child: const Text('Save diagnostics…'),
          ),
        ),
        if (appBundlePath() != null && Platform.isMacOS)
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: context.status.danger),
            title: const Text('Uninstall KillingTheRats'),
            subtitle: const Text('Stops protection, removes the login items and moves the app to the Trash.'),
            trailing: OutlinedButton(onPressed: () => _uninstall(context, ref), child: const Text('Uninstall…')),
          ),
      ],
    );
  }

  static String _processSummary(AgentSupervisor? s, AgentStatus? status) {
    if (s == null) return 'Runs inside the app.';
    final pid = s.info?['pid'];
    final restarts = status?.restarts ?? 0;
    final state = switch (status?.state) {
      AgentState.ready => 'Running separately (hs-agent${pid == null ? '' : ', process $pid'})',
      AgentState.restarting => 'Restarting…',
      AgentState.failed => 'Not running: ${status?.message ?? 'unknown error'}',
      _ => 'Starting…',
    };
    final cached = s.info?['cache_entries'];
    return [
      state,
      if (restarts > 0) 'restarted $restarts× since the app started',
      if (cached is int && cached > 0) '${formatCount(cached)} files known clean',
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
      if (context.mounted) _snack(context, 'Scan cache cleared. The next scan checks every file again.');
    } on Object catch (e) {
      if (context.mounted) _snack(context, 'Could not clear the cache: $e');
    }
  }

  static Future<void> _export(BuildContext context, WidgetRef ref) async {
    final path = await ref.read(saveLocationProvider)('killingtherats-settings.json', 'Settings', 'json');
    if (path == null) return;
    try {
      await File(path).writeAsString(SettingsTransfer.export(ref.read(settingsProvider)));
      if (context.mounted) _snack(context, 'Settings exported.');
    } on FileSystemException catch (e) {
      if (context.mounted) _snack(context, 'Could not save: ${e.message}');
    }
  }

  static Future<void> _import(BuildContext context, WidgetRef ref) async {
    final text = await ref.read(openTextFileProvider)('Settings', 'json');
    if (text == null) return;
    try {
      final next = SettingsTransfer.import(text, ref.read(settingsProvider));
      await ref.read(settingsProvider.notifier).update((_) => next);
      if (context.mounted) _snack(context, 'Settings imported.');
    } on FormatException catch (e) {
      if (context.mounted) _snack(context, e.message);
    }
  }

  static Future<void> _saveDiagnostics(BuildContext context, WidgetRef ref) async {
    final paths = ref.read(appPathsProvider);
    final bundle = DiagnosticsBundle(dataDir: paths.root, clock: ref.read(clockProvider));
    final path = await ref.read(saveLocationProvider)(bundle.suggestedName(), 'Zip archive', 'zip');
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
      if (context.mounted) _snack(context, 'Diagnostics saved.');
    } on FileSystemException catch (e) {
      if (context.mounted) _snack(context, 'Could not save: ${e.message}');
    }
  }

  static Future<void> _uninstall(BuildContext context, WidgetRef ref) async {
    var keep = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Uninstall KillingTheRats?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Real-time protection stops and the app moves to the Trash.'),
              const SizedBox(height: Space.m),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: keep,
                onChanged: (v) => setState(() => keep = v ?? true),
                title: const Text('Keep quarantined files and scan history'),
                subtitle: const Text('Useful if you reinstall later.'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: ctx.status.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Uninstall'),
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
