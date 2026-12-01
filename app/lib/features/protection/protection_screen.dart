import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../l10n/generated/app_localizations.dart';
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
    final l = AppLocalizations.of(context);

    final (String status, Color color) = switch (prot.phase) {
      ProtectionPhase.on => (
        l.protectionStatusOn(formatCount(prot.counters.filesScanned), prot.counters.threatsFound),
        context.status.safe,
      ),
      ProtectionPhase.starting => (l.protectionStarting, context.colors.onSurfaceVariant),
      ProtectionPhase.waiting => (prot.message ?? l.protectionWaiting, context.colors.onSurfaceVariant),
      ProtectionPhase.paused => (
        defaultTargetPlatform == TargetPlatform.macOS ? l.protectionPausedMenuBar : l.protectionPausedTray,
        context.status.warning,
      ),
      ProtectionPhase.off => (l.protectionOff, context.status.warning),
      ProtectionPhase.error => (prot.message ?? l.protectionError, context.status.danger),
    };

    return PageFrame(
      title: l.protectionTitle,
      subtitle: l.protectionSubtitle,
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
                    title: Text(l.protectionTitle, style: context.text.titleMedium),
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
                          child: Text(l.protectionResume),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.protectionWatchedFolders,
            children: [
              for (final f in folders)
                ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: MiddleEllipsisText(f, style: context.text.bodyMedium),
                  trailing: IconButton(
                    tooltip: l.protectionStopWatching(f),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => ctrl.update((s) => s.copyWith(watchedFolders: [...folders]..remove(f))),
                  ),
                ),
              if (folders.isEmpty)
                ListTile(leading: const Icon(Icons.info_outline), title: Text(l.protectionNoFolders)),
              ListTile(
                trailing: TextButton.icon(
                  onPressed: () async {
                    final dir = await ref.read(folderPickerProvider)(l.protectionPickFolder);
                    if (dir != null && !folders.contains(dir)) {
                      await ctrl.update((s) => s.copyWith(watchedFolders: [...folders, dir]));
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l.protectionAddFolder),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.protectionWhenFound,
            children: [
              RadioGroup<ProtectionAction>(
                groupValue: s.protectionAction,
                onChanged: (v) => v == null ? null : ctrl.update((s) => s.copyWith(protectionAction: v)),
                child: Column(
                  children: [
                    RadioListTile(
                      value: ProtectionAction.notify,
                      title: Text(l.protectionNotify),
                      subtitle: Text(l.protectionNotifySubtitle),
                    ),
                    RadioListTile(
                      value: ProtectionAction.quarantine,
                      title: Text(l.protectionAutoQuarantine),
                      subtitle: Text(l.protectionAutoQuarantineSubtitle),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.protectionRansomware,
            children: [
              SwitchListTile(
                value: s.ransomwareGuard,
                onChanged: (v) => ctrl.update((s) => s.copyWith(ransomwareGuard: v)),
                secondary: const Icon(Icons.lock_clock_outlined),
                title: Text(l.protectionRansomwareGuard),
                subtitle: Text(l.protectionRansomwareGuardSubtitle),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.protectionRecent,
            children: [
              if (recent.isEmpty)
                ListTile(leading: const Icon(Icons.verified_user_outlined), title: Text(l.protectionNothingFound))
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
}
