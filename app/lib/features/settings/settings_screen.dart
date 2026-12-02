import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/settings.dart';
import '../../services/hash_list_updater.dart';
import '../detection/detection_controller.dart';
import '../scheduler/scan_scheduler.dart';
import '../updates/update_controller.dart';
import 'maintenance_section.dart';
import 'settings_controller.dart';

/// Native "choose folder" dialog; overridden in tests.
final folderPickerProvider = Provider<Future<String?> Function(String confirmText)>(
  (ref) =>
      (confirm) => getDirectoryPath(confirmButtonText: confirm),
);

/// Opens a folder in Finder / Explorer (creating it first); overridden in tests.
final openFolderProvider = Provider<Future<void> Function(String path)>(
  (ref) => (path) async {
    await Directory(path).create(recursive: true);
    await Process.run(Platform.isWindows ? 'explorer' : 'open', [path]);
  },
);

String _weekday(AppLocalizations l, int d) =>
    [l.monday, l.tuesday, l.wednesday, l.thursday, l.friday, l.saturday, l.sunday][d - 1];

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final paths = ref.watch(appPathsProvider);
    final sig = ref.watch(signatureInfoProvider);
    final update = ref.watch(updateControllerProvider);
    final scheduler = ref.watch(scanSchedulerProvider);
    final now = ref.watch(clockProvider)();
    final loginSupported = ref.watch(loginItemServiceProvider).isSupported;
    final l = AppLocalizations.of(context);
    final tray = _trayName(l);

    return PageFrame(
      title: l.settingsTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsSection(
            title: l.setGeneral,
            children: [
              SwitchListTile(
                title: Text(l.setStartAtLogin),
                subtitle: Text(loginSupported ? l.setStartAtLoginBody(tray) : l.setStartAtLoginBodyDev(tray)),
                value: s.startAtLogin,
                onChanged: (v) => ctrl.update((s) => s.copyWith(startAtLogin: v)),
              ),
              SwitchListTile(
                title: Text(l.setCloseToTray),
                subtitle: Text(l.setCloseToTrayBody(tray)),
                value: s.closeToTray,
                onChanged: (v) => ctrl.update((s) => s.copyWith(closeToTray: v)),
              ),
              SwitchListTile(
                title: Text(l.setNotifications),
                subtitle: Text(l.setNotificationsBody),
                value: s.notifications,
                onChanged: (v) => ctrl.update((s) => s.copyWith(notifications: v)),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.setScheduled,
            children: [
              ListTile(
                title: Text(l.quickScanButton),
                subtitle: Text(_scheduleSummary(l, s.schedule, scheduler, now)),
                trailing: SegmentedButton<ScheduleFrequency>(
                  segments: [
                    ButtonSegment(value: ScheduleFrequency.off, label: Text(l.off)),
                    ButtonSegment(value: ScheduleFrequency.daily, label: Text(l.setDaily)),
                    ButtonSegment(value: ScheduleFrequency.weekly, label: Text(l.setWeekly)),
                  ],
                  selected: {s.schedule.frequency},
                  onSelectionChanged: (v) =>
                      ctrl.update((s) => s.copyWith(schedule: s.schedule.copyWith(frequency: v.first))),
                ),
              ),
              if (s.schedule.isEnabled) ...[
                if (s.schedule.frequency == ScheduleFrequency.weekly)
                  ListTile(
                    title: Text(l.setDay),
                    trailing: DropdownButton<int>(
                      value: s.schedule.weekday,
                      underline: const SizedBox.shrink(),
                      items: [for (var d = 1; d <= 7; d++) DropdownMenuItem(value: d, child: Text(_weekday(l, d)))],
                      onChanged: (v) =>
                          v == null ? null : ctrl.update((s) => s.copyWith(schedule: s.schedule.copyWith(weekday: v))),
                    ),
                  ),
                ListTile(
                  title: Text(l.setTime),
                  trailing: OutlinedButton(
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(hour: s.schedule.hour, minute: s.schedule.minute),
                      );
                      if (t != null) {
                        await ctrl.update(
                          (s) => s.copyWith(
                            schedule: s.schedule.copyWith(hour: t.hour, minute: t.minute),
                          ),
                        );
                      }
                    },
                    child: Text(_hhmm(s.schedule.hour, s.schedule.minute)),
                  ),
                ),
                SwitchListTile(
                  title: Text(l.setSkipOnBattery),
                  value: s.schedule.skipOnBattery,
                  onChanged: (v) => ctrl.update((s) => s.copyWith(schedule: s.schedule.copyWith(skipOnBattery: v))),
                ),
              ],
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.setScanning,
            children: [
              ListTile(
                title: Text(l.setMaxFileSize),
                subtitle: Text(l.setMaxFileSizeBody),
                trailing: DropdownButton<int>(
                  value: AppSettings.maxFileSizes.contains(s.maxFileSizeMb) ? s.maxFileSizeMb : 0,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final mb in AppSettings.maxFileSizes)
                      DropdownMenuItem(
                        value: mb,
                        child: Text(mb == 0 ? l.setDefaultSize : formatBytes(mb * 1024 * 1024)),
                      ),
                  ],
                  onChanged: (v) => v == null ? null : ctrl.update((s) => s.copyWith(maxFileSizeMb: v)),
                ),
              ),
              ListTile(
                title: Text(l.setExclusions),
                subtitle: Text(s.exclusions.isEmpty ? l.setNoExclusions : l.setExclusionsCount(s.exclusions.length)),
                trailing: TextButton.icon(
                  onPressed: () async {
                    final dir = await ref.read(folderPickerProvider)(l.setExcludeFolder);
                    if (dir != null && !s.exclusions.contains(dir)) {
                      await ctrl.update((s) => s.copyWith(exclusions: [...s.exclusions, dir]));
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l.protectionAddFolder),
                ),
              ),
              for (final ex in s.exclusions)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.folder_off_outlined, size: 20),
                  title: MiddleEllipsisText(ex, style: context.text.bodyMedium),
                  trailing: IconButton(
                    tooltip: l.scanRemovePath(ex),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => ctrl.update((s) => s.copyWith(exclusions: [...s.exclusions]..remove(ex))),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.setPerformance,
            children: [
              SwitchListTile(
                title: Text(l.setQuietMode),
                subtitle: Text(l.setQuietModeBody),
                value: s.quietMode,
                onChanged: (v) => ctrl.update((s) => s.copyWith(quietMode: v)),
              ),
              SwitchListTile(
                title: Text(l.setPauseOnBattery),
                subtitle: Text(l.setPauseOnBatteryBody),
                value: s.pauseScansOnBattery,
                onChanged: (v) => ctrl.update((s) => s.copyWith(pauseScansOnBattery: v)),
              ),
              SwitchListTile(
                title: Text(l.setPauseLowBattery),
                subtitle: Text(l.setPauseLowBatteryBody(AppSettings.lowBatteryPercent)),
                value: s.pauseScansOnLowBattery,
                onChanged: s.pauseScansOnBattery
                    ? null
                    : (v) => ctrl.update((s) => s.copyWith(pauseScansOnLowBattery: v)),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          const _DetectionSection(),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.setSignatureUpdates,
            children: [
              ListTile(
                title: Text(l.setCheckForUpdates),
                subtitle: Text(l.setCheckForUpdatesBody),
                trailing: DropdownButton<int>(
                  value: AppSettings.updateIntervals.contains(s.updateIntervalHours) ? s.updateIntervalHours : 4,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final h in AppSettings.updateIntervals)
                      DropdownMenuItem(value: h, child: Text(h == 24 ? l.setOnceADay : l.setEveryHours(h))),
                  ],
                  onChanged: (v) => v == null ? null : ctrl.update((s) => s.copyWith(updateIntervalHours: v)),
                ),
              ),
              ListTile(
                title: Text(
                  update.running
                      ? l.setChecking
                      : update.lastSuccess == null
                      ? l.setNeverChecked
                      : l.setLastChecked(formatRelative(update.lastSuccess!, now)),
                ),
                subtitle: update.running
                    ? Text(update.progress ?? l.onbContactingMirror)
                    : update.lastError == null
                    ? null
                    : Text(
                        l.setLastAttemptFailed('${update.lastError}'),
                        style: TextStyle(color: context.status.danger),
                      ),
                trailing: OutlinedButton(
                  onPressed: update.running || !ref.read(updateControllerProvider.notifier).canCheckNow(now)
                      ? null
                      : () => ref.read(updateControllerProvider.notifier).check(manual: true),
                  child: Text(l.setCheckNow),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.setAppearance,
            children: [
              ListTile(
                title: Text(l.setTheme),
                trailing: SegmentedButton<ThemePreference>(
                  segments: [
                    ButtonSegment(
                      value: ThemePreference.system,
                      label: Text(l.languageSystem),
                      icon: const Icon(Icons.brightness_auto),
                    ),
                    ButtonSegment(
                      value: ThemePreference.light,
                      label: Text(l.setLight),
                      icon: const Icon(Icons.light_mode),
                    ),
                    ButtonSegment(
                      value: ThemePreference.dark,
                      label: Text(l.setDark),
                      icon: const Icon(Icons.dark_mode),
                    ),
                  ],
                  selected: {s.theme},
                  onSelectionChanged: (v) => ctrl.update((s) => s.copyWith(theme: v.first)),
                ),
              ),
              ListTile(
                title: Text(l.languageTitle),
                trailing: DropdownButton<String>(
                  value: s.localeCode ?? '',
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(value: '', child: Text(l.languageSystem)),
                    const DropdownMenuItem(value: 'en', child: Text('English')),
                    const DropdownMenuItem(value: 'nl', child: Text('Nederlands')),
                  ],
                  onChanged: (v) => ctrl.update(
                    (s) => v == null || v.isEmpty ? s.copyWith(clearLocale: true) : s.copyWith(localeCode: v),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          const MaintenanceSection(),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.setAbout,
            children: [
              InfoRow(label: l.setAppVersion, value: ref.watch(appVersionProvider)),
              InfoRow(
                label: l.setScannerCore,
                value: sig.maybeWhen(data: (i) => 'hs_core ${i.engineVersion}', orElse: () => '—'),
              ),
              InfoRow(
                label: l.cardSignatures,
                value: sig.when(
                  data: (i) =>
                      '${i.version} · ${l.dashSignatureCount(formatCount(i.signatureCount))}'
                      '${i.date == null ? '' : ' · ${formatDate(i.date!)}'}',
                  loading: () => l.loading,
                  error: (e, _) => l.notLoaded,
                ),
              ),
              InfoRow(label: l.setDataFolder, value: paths.root, selectable: true),
            ],
          ),
        ],
      ),
    );
  }
}

/// "menu bar" is the macOS term, "system tray" the Windows one.
String _trayName(AppLocalizations l) => defaultTargetPlatform == TargetPlatform.macOS ? l.menuBar : l.systemTray;

String _hhmm(int h, int m) => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

String _scheduleSummary(AppLocalizations l, ScanSchedule s, SchedulerState st, DateTime now) {
  if (!s.isEnabled) return l.setNotScheduled;
  final when = s.frequency == ScheduleFrequency.daily
      ? l.setEveryDayAt(_hhmm(s.hour, s.minute))
      : l.setEveryWeekdayAt(_weekday(l, s.weekday), _hhmm(s.hour, s.minute));
  final next = st.nextRun(s) ?? nextScheduledRun(s, now);
  final last = st.lastRun == null
      ? ''
      : ' · ${st.lastSkippedOnBattery ? l.setLastSkipped(formatRelative(st.lastRun!, now)) : l.setLastRan(formatRelative(st.lastRun!, now))}';
  return '$when · ${l.setNext(formatDateTime(next))}$last';
}

class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: Space.xs, bottom: Space.s),
          child: Text(title, style: context.text.titleSmall?.copyWith(color: context.colors.primary)),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.selectable = false});
  final String label;
  final String value;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final style = context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant);
    return ListTile(
      title: Text(label),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: selectable
            ? SelectableText(value, style: style, textAlign: TextAlign.right)
            : Text(value, style: style, textAlign: TextAlign.right),
      ),
    );
  }
}

/// Phase 7: YARA rules, hash lists and VirusTotal.
class _DetectionSection extends ConsumerWidget {
  const _DetectionSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final d = ref.watch(detectionControllerProvider);
    final detection = ref.read(detectionControllerProvider.notifier);
    final paths = ref.watch(appPathsProvider);
    final now = ref.watch(clockProvider)();
    final danger = TextStyle(color: context.status.danger);
    final l = AppLocalizations.of(context);

    final yaraSubtitle = !d.yaraAvailable
        ? l.detYaraUnavailable
        : !s.yaraEnabled
        ? l.detYaraOff
        : l.detYaraActive(d.yaraRules, formatCount(d.yaraRules));
    final hashSubtitle = !s.hashListEnabled
        ? l.detOff
        : d.hashUpdating
        ? l.detHashDownloading
        : '${l.detHashCount(formatCount(d.hashCount))} · '
              '${d.hashLastSuccess == null ? l.detNeverDownloaded : l.detUpdated(formatRelative(d.hashLastSuccess!, now))}';

    return SettingsSection(
      title: l.setDetection,
      children: [
        SwitchListTile(
          title: Text(l.detYaraRules),
          subtitle: Text(yaraSubtitle),
          value: s.yaraEnabled && d.yaraAvailable,
          onChanged: d.yaraAvailable ? (v) => ctrl.update((s) => s.copyWith(yaraEnabled: v)) : null,
        ),
        if (s.yaraEnabled && d.yaraAvailable) ...[
          ListTile(
            title: Text(l.detYourRules),
            subtitle: d.yaraBadFiles > 0 || d.yaraError != null
                ? Text(l.detRuleFilesSkipped(d.yaraBadFiles, d.yaraError ?? l.error), style: danger)
                : MiddleEllipsisText(paths.userRules, style: context.text.bodySmall),
            trailing: Wrap(
              spacing: Space.s,
              children: [
                TextButton(onPressed: () => ref.read(openFolderProvider)(paths.userRules), child: Text(l.open)),
                TextButton(onPressed: detection.resync, child: Text(l.detReloadRules)),
                OutlinedButton(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    String text;
                    try {
                      final hit = await detection.selfTest();
                      text = hit == null ? l.detSelfTestMissed : l.detSelfTestOk(hit);
                    } catch (e) {
                      text = l.detSelfTestFailed('$e');
                    }
                    messenger.showSnackBar(SnackBar(content: Text(text)));
                  },
                  child: Text(l.detTest),
                ),
              ],
            ),
          ),
        ],
        SwitchListTile(
          title: Text(l.detHashList),
          subtitle: Text(hashSubtitle),
          value: s.hashListEnabled,
          onChanged: (v) => ctrl.update((s) => s.copyWith(hashListEnabled: v)),
        ),
        if (s.hashListEnabled)
          ListTile(
            title: const Text('MalwareBazaar (abuse.ch)'),
            subtitle: s.abuseChAuthKey.isEmpty
                ? Text(l.detNeedsAuthKey(HashListUpdater.authPortal), style: danger)
                : d.hashError != null
                ? Text(l.detLastDownloadFailed('${d.hashError}'), style: danger)
                : Text(l.detHashListBody),
            trailing: Wrap(
              spacing: Space.s,
              children: [
                TextButton(onPressed: () => ref.read(openFolderProvider)(paths.hashLists), child: Text(l.open)),
                TextButton(
                  onPressed: () => _editSecret(
                    context,
                    title: 'abuse.ch Auth-Key',
                    help: l.detAuthKeyHelp(HashListUpdater.authPortal),
                    initial: s.abuseChAuthKey,
                    onSave: (v) => ctrl.update((s) => s.copyWith(abuseChAuthKey: v)),
                  ),
                  child: Text(s.abuseChAuthKey.isEmpty ? l.detAddAuthKey : 'Auth-Key ✓'),
                ),
                OutlinedButton(
                  onPressed: detection.canUpdateNow(now) && s.abuseChAuthKey.isNotEmpty
                      ? detection.updateHashList
                      : null,
                  child: Text(l.detUpdateNow),
                ),
              ],
            ),
          ),
        SwitchListTile(
          title: Text(l.detVtLookups),
          subtitle: Text(l.detVtLookupsBody),
          value: s.virusTotalEnabled,
          onChanged: (v) => ctrl.update((s) => s.copyWith(virusTotalEnabled: v)),
        ),
        if (s.virusTotalEnabled)
          ListTile(
            title: Text(l.detVtKey),
            subtitle: Text(
              s.virusTotalApiKey.isEmpty ? l.detVtKeyMissing : _mask(s.virusTotalApiKey),
              style: s.virusTotalApiKey.isEmpty ? danger : null,
            ),
            trailing: TextButton(
              onPressed: () => _editSecret(
                context,
                title: l.detVtKey,
                help: l.detVtKeyHelp,
                initial: s.virusTotalApiKey,
                onSave: (v) => ctrl.update((s) => s.copyWith(virusTotalApiKey: v)),
              ),
              child: Text(s.virusTotalApiKey.isEmpty ? l.detAddKey : l.change),
            ),
          ),
      ],
    );
  }

  static String _mask(String key) => key.length <= 6 ? '••••••' : '••••••••${key.substring(key.length - 4)}';

  static Future<void> _editSecret(
    BuildContext context, {
    required String title,
    required String help,
    required String initial,
    required Future<void> Function(String value) onSave,
  }) async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => _SecretDialog(title: title, help: help, initial: initial),
    );
    if (value != null) await onSave(value.trim());
  }
}

/// Asks for an API key; owns its text controller so it outlives the close animation.
class _SecretDialog extends StatefulWidget {
  const _SecretDialog({required this.title, required this.help, required this.initial});
  final String title;
  final String help;
  final String initial;

  @override
  State<_SecretDialog> createState() => _SecretDialogState();
}

class _SecretDialogState extends State<_SecretDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.help),
            const SizedBox(height: Space.l),
            TextField(
              controller: _controller,
              autofocus: true,
              obscureText: true,
              decoration: InputDecoration(labelText: widget.title, border: const OutlineInputBorder()),
              onSubmitted: (v) => Navigator.pop(context, v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(AppLocalizations.of(context).cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(AppLocalizations.of(context).save),
        ),
      ],
    );
  }
}
