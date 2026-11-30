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

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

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

    return PageFrame(
      title: 'Settings',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsSection(
            title: 'General',
            children: [
              SwitchListTile(
                title: const Text('Start at login'),
                subtitle: Text(
                  loginSupported
                      ? 'Opens hidden in the ${_trayName()} when you sign in.'
                      : 'Opens hidden in the ${_trayName()} when you sign in (applies to installed builds).',
                ),
                value: s.startAtLogin,
                onChanged: (v) => ctrl.update((s) => s.copyWith(startAtLogin: v)),
              ),
              SwitchListTile(
                title: const Text('Keep running when the window is closed'),
                subtitle: Text('Closing the window hides KillingTheRats in the ${_trayName()}.'),
                value: s.closeToTray,
                onChanged: (v) => ctrl.update((s) => s.copyWith(closeToTray: v)),
              ),
              SwitchListTile(
                title: const Text('Notifications'),
                subtitle: const Text('Threats found, finished scans and signature updates.'),
                value: s.notifications,
                onChanged: (v) => ctrl.update((s) => s.copyWith(notifications: v)),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: 'Scheduled scans',
            children: [
              ListTile(
                title: const Text('Quick Scan'),
                subtitle: Text(_scheduleSummary(s.schedule, scheduler, now)),
                trailing: SegmentedButton<ScheduleFrequency>(
                  segments: const [
                    ButtonSegment(value: ScheduleFrequency.off, label: Text('Off')),
                    ButtonSegment(value: ScheduleFrequency.daily, label: Text('Daily')),
                    ButtonSegment(value: ScheduleFrequency.weekly, label: Text('Weekly')),
                  ],
                  selected: {s.schedule.frequency},
                  onSelectionChanged: (v) =>
                      ctrl.update((s) => s.copyWith(schedule: s.schedule.copyWith(frequency: v.first))),
                ),
              ),
              if (s.schedule.isEnabled) ...[
                if (s.schedule.frequency == ScheduleFrequency.weekly)
                  ListTile(
                    title: const Text('Day'),
                    trailing: DropdownButton<int>(
                      value: s.schedule.weekday,
                      underline: const SizedBox.shrink(),
                      items: [for (var d = 1; d <= 7; d++) DropdownMenuItem(value: d, child: Text(_weekdays[d - 1]))],
                      onChanged: (v) =>
                          v == null ? null : ctrl.update((s) => s.copyWith(schedule: s.schedule.copyWith(weekday: v))),
                    ),
                  ),
                ListTile(
                  title: const Text('Time'),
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
                  title: const Text('Skip when running on battery'),
                  value: s.schedule.skipOnBattery,
                  onChanged: (v) => ctrl.update((s) => s.copyWith(schedule: s.schedule.copyWith(skipOnBattery: v))),
                ),
              ],
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: 'Scanning',
            children: [
              ListTile(
                title: const Text('Maximum file size'),
                subtitle: const Text('Larger files are skipped by scans and real-time protection.'),
                trailing: DropdownButton<int>(
                  value: AppSettings.maxFileSizes.contains(s.maxFileSizeMb) ? s.maxFileSizeMb : 0,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final mb in AppSettings.maxFileSizes)
                      DropdownMenuItem(
                        value: mb,
                        child: Text(mb == 0 ? 'Default (100 MB)' : formatBytes(mb * 1024 * 1024)),
                      ),
                  ],
                  onChanged: (v) => v == null ? null : ctrl.update((s) => s.copyWith(maxFileSizeMb: v)),
                ),
              ),
              ListTile(
                title: const Text('Exclusions'),
                subtitle: Text(
                  s.exclusions.isEmpty
                      ? 'No folders are excluded.'
                      : '${s.exclusions.length} folder${s.exclusions.length == 1 ? '' : 's'} skipped by every scan.',
                ),
                trailing: TextButton.icon(
                  onPressed: () async {
                    final dir = await ref.read(folderPickerProvider)('Exclude this folder');
                    if (dir != null && !s.exclusions.contains(dir)) {
                      await ctrl.update((s) => s.copyWith(exclusions: [...s.exclusions, dir]));
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add folder…'),
                ),
              ),
              for (final ex in s.exclusions)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.folder_off_outlined, size: 20),
                  title: MiddleEllipsisText(ex, style: context.text.bodyMedium),
                  trailing: IconButton(
                    tooltip: 'Remove $ex',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => ctrl.update((s) => s.copyWith(exclusions: [...s.exclusions]..remove(ex))),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: 'Performance',
            children: [
              SwitchListTile(
                title: const Text('Quiet mode'),
                subtitle: const Text(
                  'While a game or another app runs full screen, scheduled scans wait and notifications are '
                  'held back until you are done.',
                ),
                value: s.quietMode,
                onChanged: (v) => ctrl.update((s) => s.copyWith(quietMode: v)),
              ),
              SwitchListTile(
                title: const Text('Pause scans on battery'),
                subtitle: const Text('Running scans wait until the computer is plugged in.'),
                value: s.pauseScansOnBattery,
                onChanged: (v) => ctrl.update((s) => s.copyWith(pauseScansOnBattery: v)),
              ),
              SwitchListTile(
                title: const Text('Pause scans when the battery is low'),
                subtitle: Text('At ${AppSettings.lowBatteryPercent} % or less, running scans wait for a charger.'),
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
            title: 'Signature updates',
            children: [
              ListTile(
                title: const Text('Check for updates'),
                subtitle: const Text('ClamAV asks clients to check at most once an hour.'),
                trailing: DropdownButton<int>(
                  value: AppSettings.updateIntervals.contains(s.updateIntervalHours) ? s.updateIntervalHours : 4,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final h in AppSettings.updateIntervals)
                      DropdownMenuItem(value: h, child: Text(h == 24 ? 'Once a day' : 'Every $h hours')),
                  ],
                  onChanged: (v) => v == null ? null : ctrl.update((s) => s.copyWith(updateIntervalHours: v)),
                ),
              ),
              ListTile(
                title: Text(
                  update.running
                      ? 'Checking…'
                      : update.lastSuccess == null
                      ? 'Never checked'
                      : 'Last checked ${formatRelative(update.lastSuccess!, now)}',
                ),
                subtitle: update.running
                    ? Text(update.progress ?? 'Contacting the ClamAV mirror…')
                    : update.lastError == null
                    ? null
                    : Text('Last attempt failed: ${update.lastError}', style: TextStyle(color: context.status.danger)),
                trailing: OutlinedButton(
                  onPressed: update.running || !ref.read(updateControllerProvider.notifier).canCheckNow(now)
                      ? null
                      : () => ref.read(updateControllerProvider.notifier).check(manual: true),
                  child: const Text('Check now'),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: 'Appearance',
            children: [
              ListTile(
                title: const Text('Theme'),
                trailing: SegmentedButton<ThemePreference>(
                  segments: const [
                    ButtonSegment(
                      value: ThemePreference.system,
                      label: Text('System'),
                      icon: Icon(Icons.brightness_auto),
                    ),
                    ButtonSegment(value: ThemePreference.light, label: Text('Light'), icon: Icon(Icons.light_mode)),
                    ButtonSegment(value: ThemePreference.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode)),
                  ],
                  selected: {s.theme},
                  onSelectionChanged: (v) => ctrl.update((s) => s.copyWith(theme: v.first)),
                ),
              ),
              ListTile(
                title: Text(AppLocalizations.of(context).languageTitle),
                subtitle: Text(AppLocalizations.of(context).languageSubtitle),
                trailing: DropdownButton<String>(
                  value: s.localeCode ?? '',
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(value: '', child: Text(AppLocalizations.of(context).languageSystem)),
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
            title: 'About',
            children: [
              InfoRow(label: 'App version', value: ref.watch(appVersionProvider)),
              InfoRow(
                label: 'Scanner core',
                value: sig.maybeWhen(data: (i) => 'hs_core ${i.engineVersion}', orElse: () => '—'),
              ),
              InfoRow(
                label: 'Signatures',
                value: sig.when(
                  data: (i) =>
                      '${i.version} · ${formatCount(i.signatureCount)} signatures'
                      '${i.date == null ? '' : ' · ${formatDate(i.date!)}'}',
                  loading: () => 'Loading…',
                  error: (e, _) => 'Not loaded',
                ),
              ),
              InfoRow(label: 'Data folder', value: paths.root, selectable: true),
            ],
          ),
        ],
      ),
    );
  }
}

/// "menu bar" is the macOS term, "system tray" the Windows one.
String _trayName() => defaultTargetPlatform == TargetPlatform.macOS ? 'menu bar' : 'system tray';

String _hhmm(int h, int m) => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

String _scheduleSummary(ScanSchedule s, SchedulerState st, DateTime now) {
  if (!s.isEnabled) return 'Not scheduled';
  final when = s.frequency == ScheduleFrequency.daily
      ? 'Every day at ${_hhmm(s.hour, s.minute)}'
      : 'Every ${_weekdays[s.weekday - 1]} at ${_hhmm(s.hour, s.minute)}';
  final next = st.nextRun(s) ?? nextScheduledRun(s, now);
  final last = st.lastRun == null
      ? ''
      : ' · last ${st.lastSkippedOnBattery ? 'skipped (on battery)' : 'ran'} ${formatRelative(st.lastRun!, now)}';
  return '$when · next ${formatDateTime(next)}$last';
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

    final yaraSubtitle = !d.yaraAvailable
        ? 'Not available in this build (libyara missing).'
        : !s.yaraEnabled
        ? 'Off. Only ClamAV signatures are used.'
        : '${formatCount(d.yaraRules)} rule${d.yaraRules == 1 ? '' : 's'} active (bundled and your own). '
              'Runs after ClamAV on every file.';
    final hashSubtitle = !s.hashListEnabled
        ? 'Off.'
        : d.hashUpdating
        ? 'Downloading the latest MalwareBazaar hashes…'
        : '${formatCount(d.hashCount)} known-malware hashes'
              '${d.hashLastSuccess == null ? ' · never downloaded' : ' · updated ${formatRelative(d.hashLastSuccess!, now)}'}';

    return SettingsSection(
      title: 'Detection',
      children: [
        SwitchListTile(
          title: const Text('YARA rules'),
          subtitle: Text(yaraSubtitle),
          value: s.yaraEnabled && d.yaraAvailable,
          onChanged: d.yaraAvailable ? (v) => ctrl.update((s) => s.copyWith(yaraEnabled: v)) : null,
        ),
        if (s.yaraEnabled && d.yaraAvailable) ...[
          ListTile(
            title: const Text('Your rules folder'),
            subtitle: d.yaraBadFiles > 0 || d.yaraError != null
                ? Text(
                    '${d.yaraBadFiles} rule file${d.yaraBadFiles == 1 ? '' : 's'} skipped: ${d.yaraError ?? 'error'}',
                    style: danger,
                  )
                : MiddleEllipsisText(paths.userRules, style: context.text.bodySmall),
            trailing: Wrap(
              spacing: Space.s,
              children: [
                TextButton(onPressed: () => ref.read(openFolderProvider)(paths.userRules), child: const Text('Open')),
                TextButton(onPressed: detection.resync, child: const Text('Reload rules')),
                OutlinedButton(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    String text;
                    try {
                      final hit = await detection.selfTest();
                      text = hit == null
                          ? 'The YARA self-test file was not detected. Are the bundled rules installed?'
                          : 'YARA works: the test file was detected as $hit.';
                    } catch (e) {
                      text = 'The YARA test could not run: $e';
                    }
                    messenger.showSnackBar(SnackBar(content: Text(text)));
                  },
                  child: const Text('Test'),
                ),
              ],
            ),
          ),
        ],
        SwitchListTile(
          title: const Text('Known-malware hash list'),
          subtitle: Text(hashSubtitle),
          value: s.hashListEnabled,
          onChanged: (v) => ctrl.update((s) => s.copyWith(hashListEnabled: v)),
        ),
        if (s.hashListEnabled)
          ListTile(
            title: const Text('MalwareBazaar (abuse.ch)'),
            subtitle: s.abuseChAuthKey.isEmpty
                ? Text(
                    'Needs a free abuse.ch Auth-Key (${HashListUpdater.authPortal}). Lists you add as .txt files '
                    'are used either way.',
                    style: danger,
                  )
                : d.hashError != null
                ? Text('Last download failed: ${d.hashError}', style: danger)
                : const Text('Recent malware hashes, checked every 12 hours. Add your own lists as .txt files.'),
            trailing: Wrap(
              spacing: Space.s,
              children: [
                TextButton(onPressed: () => ref.read(openFolderProvider)(paths.hashLists), child: const Text('Open')),
                TextButton(
                  onPressed: () => _editSecret(
                    context,
                    title: 'abuse.ch Auth-Key',
                    help:
                        'MalwareBazaar downloads need a free Auth-Key from ${HashListUpdater.authPortal}. It is '
                        'stored on this computer and only sent to abuse.ch.',
                    initial: s.abuseChAuthKey,
                    onSave: (v) => ctrl.update((s) => s.copyWith(abuseChAuthKey: v)),
                  ),
                  child: Text(s.abuseChAuthKey.isEmpty ? 'Add Auth-Key…' : 'Auth-Key ✓'),
                ),
                OutlinedButton(
                  onPressed: detection.canUpdateNow(now) && s.abuseChAuthKey.isNotEmpty
                      ? detection.updateHashList
                      : null,
                  child: const Text('Update now'),
                ),
              ],
            ),
          ),
        SwitchListTile(
          title: const Text('VirusTotal lookups'),
          subtitle: const Text(
            'Adds “Check on VirusTotal” to results and startup items. Only the file’s SHA-256 is sent, never '
            'the file. Uses your own free API key (4 lookups a minute).',
          ),
          value: s.virusTotalEnabled,
          onChanged: (v) => ctrl.update((s) => s.copyWith(virusTotalEnabled: v)),
        ),
        if (s.virusTotalEnabled)
          ListTile(
            title: const Text('VirusTotal API key'),
            subtitle: Text(
              s.virusTotalApiKey.isEmpty ? 'Not set: lookups are off until you add one.' : _mask(s.virusTotalApiKey),
              style: s.virusTotalApiKey.isEmpty ? danger : null,
            ),
            trailing: TextButton(
              onPressed: () => _editSecret(
                context,
                title: 'VirusTotal API key',
                help: 'Find it on virustotal.com under your profile → API key. It is stored on this computer only.',
                initial: s.virusTotalApiKey,
                onSave: (v) => ctrl.update((s) => s.copyWith(virusTotalApiKey: v)),
              ),
              child: Text(s.virusTotalApiKey.isEmpty ? 'Add key…' : 'Change…'),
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
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, _controller.text), child: const Text('Save')),
      ],
    );
  }
}
