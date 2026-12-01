import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../models/history_models.dart';
import '../../models/settings.dart';
import '../dashboard/dashboard_screen.dart' show RealtimeDetectionRow;
import '../settings/settings_controller.dart';
import '../settings/settings_screen.dart' show SettingsSection, folderPickerProvider;
import 'protection_controller.dart';

class ProtectionScreen extends ConsumerWidget {
  const ProtectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final prot = ref.watch(protectionControllerProvider);
    final folders = ref.watch(watchedFoldersProvider);
    final recent = ref.watch(recentRealtimeDetectionsProvider).value ?? const <DetectionRecord>[];
    final now = ref.watch(clockProvider)();

    final (String status, Color color) = switch (prot.phase) {
      ProtectionPhase.on => (
        'On · ${formatCount(prot.counters.filesScanned)} new files checked, '
            '${prot.counters.threatsFound} threat${prot.counters.threatsFound == 1 ? '' : 's'} found',
        context.status.safe,
      ),
      ProtectionPhase.starting => ('Starting…', context.colors.onSurfaceVariant),
      ProtectionPhase.waiting => (prot.message ?? 'Waiting for the scanner to start…', context.colors.onSurfaceVariant),
      ProtectionPhase.paused => ('Paused from the ${_tray()} until you resume it.', context.status.warning),
      ProtectionPhase.off => ('Off. New files are only checked when you run a scan.', context.status.warning),
      ProtectionPhase.error => (prot.message ?? 'Stopped because of an error.', context.status.danger),
    };

    return PageFrame(
      title: 'Real-time protection',
      subtitle: 'New and changed files in watched folders are scanned within seconds.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s),
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: Icon(prot.isActive ? Icons.shield : Icons.shield_outlined, color: color),
                    title: Text('Real-time protection', style: context.text.titleMedium),
                    subtitle: Text(status, style: context.text.bodyMedium?.copyWith(color: color)),
                    value: s.protectionEnabled,
                    onChanged: (v) {
                      if (v) ref.read(protectionControllerProvider.notifier).setPaused(false);
                      ctrl.update((s) => s.copyWith(protectionEnabled: v));
                    },
                  ),
                  if (prot.phase == ProtectionPhase.paused)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.s),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonal(
                          onPressed: () => ref.read(protectionControllerProvider.notifier).setPaused(false),
                          child: const Text('Resume'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: 'Watched folders',
            children: [
              for (final f in folders)
                ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: MiddleEllipsisText(f, style: context.text.bodyMedium),
                  trailing: IconButton(
                    tooltip: 'Stop watching $f',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => ctrl.update((s) => s.copyWith(watchedFolders: [...folders]..remove(f))),
                  ),
                ),
              if (folders.isEmpty)
                const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('No folders are watched. Add Downloads or another folder where new files arrive.'),
                ),
              ListTile(
                trailing: TextButton.icon(
                  onPressed: () async {
                    final dir = await ref.read(folderPickerProvider)('Watch this folder');
                    if (dir != null && !folders.contains(dir)) {
                      await ctrl.update((s) => s.copyWith(watchedFolders: [...folders, dir]));
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add folder…'),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: 'When a threat is found',
            children: [
              RadioGroup<ProtectionAction>(
                groupValue: s.protectionAction,
                onChanged: (v) => v == null ? null : ctrl.update((s) => s.copyWith(protectionAction: v)),
                child: const Column(
                  children: [
                    RadioListTile(
                      value: ProtectionAction.notify,
                      title: Text('Notify me'),
                      subtitle: Text('Show a notification and let me decide what to do.'),
                    ),
                    RadioListTile(
                      value: ProtectionAction.quarantine,
                      title: Text('Quarantine automatically'),
                      subtitle: Text('Move the file into quarantine right away. You can restore it later.'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: 'Ransomware',
            children: [
              SwitchListTile(
                value: s.ransomwareGuard,
                onChanged: (v) => ctrl.update((s) => s.copyWith(ransomwareGuard: v)),
                secondary: const Icon(Icons.lock_clock_outlined),
                title: const Text('Warn about ransomware-like activity'),
                subtitle: const Text(
                  'Alert me right away when many files in the watched folders are suddenly rewritten with '
                  'encrypted-looking content or a ransom note appears. Files are left where they are.',
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: 'Recent detections',
            children: [
              if (recent.isEmpty)
                const ListTile(leading: Icon(Icons.verified_user_outlined), title: Text('Nothing found so far.'))
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.s),
                  child: Column(
                    children: [for (final d in recent) RealtimeDetectionRow(detection: d, now: now)],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _tray() => defaultTargetPlatform == TargetPlatform.macOS ? 'menu bar' : 'system tray';
}
