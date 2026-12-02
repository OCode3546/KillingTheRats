import 'dart:io';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../models/scan_models.dart';
import '../settings/settings_screen.dart' show InfoRow, SettingsSection, openFolderProvider;
import 'threat_info.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../l10n/labels.dart';

/// What the details page shows; built from a live result or a history row.
class ThreatDetailsArgs {
  const ThreatDetailsArgs({
    required this.path,
    required this.threatName,
    this.source = DetectionSource.clamav,
    this.severity = Severity.threat,
    this.status,
    this.detectedAt,
    this.sha256,
  });

  final String path;
  final String threatName;
  final DetectionSource source;
  final Severity severity;

  /// "Quarantined", "No action", … (null while undecided).
  final String? status;
  final DateTime? detectedAt;
  final String? sha256;
}

/// Opens a web page in the default browser; overridden in tests.
final openUrlProvider = Provider<Future<void> Function(Uri url)>(
  (ref) => (url) async {
    if (Platform.isWindows) {
      await Process.run('rundll32', ['url.dll,FileProtocolHandler', url.toString()]);
    } else {
      await Process.run(Platform.isMacOS ? 'open' : 'xdg-open', [url.toString()]);
    }
  },
);

/// Phase 10: what a detection means, where the file is, its hash, and
/// links to look it up.
class ThreatDetailsScreen extends ConsumerStatefulWidget {
  const ThreatDetailsScreen({super.key, required this.args});
  final ThreatDetailsArgs? args;

  @override
  ConsumerState<ThreatDetailsScreen> createState() => _ThreatDetailsScreenState();
}

class _ThreatDetailsScreenState extends ConsumerState<ThreatDetailsScreen> {
  String? _sha;
  bool _hashing = false;
  bool _exists = false;
  int? _size;

  @override
  void initState() {
    super.initState();
    final a = widget.args;
    if (a == null) return;
    _sha = a.sha256;
    if (a.source == DetectionSource.behavior) {
      // A ransomware behavior alert names a folder; there is no file to hash.
      _exists = Directory(a.path).existsSync();
      return;
    }
    try {
      final f = File(a.path);
      _exists = f.existsSync();
      if (_exists) _size = f.lengthSync();
    } on FileSystemException {
      _exists = false;
    }
    if (_sha == null && _exists) _hash();
  }

  Future<void> _hash() async {
    setState(() => _hashing = true);
    try {
      final sha = await ref.read(fileHasherProvider)(widget.args!.path);
      if (mounted) setState(() => _sha = sha);
    } on Object {
      // Unreadable now (moved, permissions): leave the hash empty.
    } finally {
      if (mounted) setState(() => _hashing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.args;
    final l = AppLocalizations.of(context);
    if (a == null) {
      return PageFrame(
        title: l.threatTitle,
        child: EmptyState(
          icon: Icons.search_off,
          title: l.threatNothingSelected,
          message: l.threatNothingSelectedMessage,
          action: OutlinedButton(onPressed: () => context.go(Routes.history), child: Text(l.threatGoToHistory)),
        ),
      );
    }
    final info = ThreatInfo.parse(a.threatName, l);
    if (a.source == DetectionSource.behavior) return _behavior(context, l, a, info);
    final suspicious = a.severity == Severity.suspicious;
    final openUrl = ref.read(openUrlProvider);
    final color = info.isTest
        ? context.status.safe
        : suspicious
        ? context.status.warning
        : context.status.danger;

    return PageFrame(
      title: a.threatName,
      subtitle: suspicious ? l.threatSuspiciousSubtitle : l.threatKnown,
      actions: [
        OutlinedButton.icon(
          onPressed: () => context.canPop() ? context.pop() : context.go(Routes.history),
          icon: const Icon(Icons.arrow_back, size: 18),
          label: Text(l.back),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(info.isTest ? Icons.science_outlined : Icons.gpp_maybe, color: color, size: 32),
                  const SizedBox(width: Space.l),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.threatWhatThisMeans, style: context.text.titleMedium),
                        const SizedBox(height: Space.s),
                        Text(info.summary, style: context.text.bodyMedium),
                        const SizedBox(height: Space.m),
                        Wrap(
                          spacing: Space.s,
                          runSpacing: Space.s,
                          children: [
                            if (info.category != null) Chip(label: Text(info.category!)),
                            if (info.platform != null) Chip(label: Text(info.platform!)),
                            if (info.family != null) Chip(label: Text(l.threatFamily(info.family!))),
                            Chip(label: Text(l.foundBy(a.source.localized(l)))),
                            if (info.pua) Chip(label: Text(l.threatPua)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.threatFile,
            children: [
              InfoRow(label: l.threatName, value: p.basename(a.path), selectable: true),
              InfoRow(label: l.threatFolder, value: p.dirname(a.path), selectable: true),
              InfoRow(
                label: l.threatOnDisk,
                value: _exists ? '${l.yes}${_size == null ? '' : ' · ${formatBytes(_size!)}'}' : l.threatNotOnDisk,
              ),
              InfoRow(label: 'SHA-256', value: _sha ?? (_hashing ? l.calculating : l.unknown), selectable: true),
              if (a.status != null) InfoRow(label: l.status, value: a.status!),
              if (a.detectedAt != null) InfoRow(label: l.detected, value: formatDateTime(a.detectedAt!)),
            ],
          ),
          const SizedBox(height: Space.l),
          Wrap(
            spacing: Space.m,
            runSpacing: Space.m,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => openUrl(
                  Uri.https('duckduckgo.com', '/', {'q': '"${info.name.replaceAll('.UNOFFICIAL', '')}" malware'}),
                ),
                icon: const Icon(Icons.travel_explore, size: 18),
                label: Text(l.threatSearchOnline),
              ),
              if (_sha != null)
                OutlinedButton.icon(
                  // Opens VirusTotal's page for this hash; nothing is uploaded.
                  onPressed: () => openUrl(Uri.https('www.virustotal.com', '/gui/file/$_sha')),
                  icon: const Icon(Icons.fingerprint, size: 18),
                  label: Text(l.threatLookupVt),
                ),
              if (_sha != null)
                OutlinedButton.icon(
                  onPressed: () => Clipboard.setData(ClipboardData(text: _sha!)),
                  icon: const Icon(Icons.copy, size: 18),
                  label: Text(l.threatCopyHash),
                ),
              if (_exists)
                OutlinedButton.icon(
                  onPressed: () => ref.read(openFolderProvider)(p.dirname(a.path)),
                  icon: const Icon(Icons.folder_open, size: 18),
                  label: Text(Platform.isMacOS ? l.showInFinder : l.showInFolder),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Phase 11 ransomware alert: a folder, what to do now, no file actions.
  Widget _behavior(BuildContext context, AppLocalizations l, ThreatDetailsArgs a, ThreatInfo info) {
    final steps = [l.ransomStep1, l.ransomStep2, l.ransomStep3, l.ransomStep4];
    return PageFrame(
      title: l.ransomTitle,
      subtitle: l.ransomSubtitle,
      actions: [
        OutlinedButton.icon(
          onPressed: () => context.canPop() ? context.pop() : context.go(Routes.history),
          icon: const Icon(Icons.arrow_back, size: 18),
          label: Text(l.back),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_clock_outlined, color: context.status.danger, size: 32),
                  const SizedBox(width: Space.l),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.threatWhatThisMeans, style: context.text.titleMedium),
                        const SizedBox(height: Space.s),
                        Text(info.summary, style: context.text.bodyMedium),
                        const SizedBox(height: Space.m),
                        Wrap(
                          spacing: Space.s,
                          runSpacing: Space.s,
                          children: [
                            if (info.category != null) Chip(label: Text(info.category!)),
                            Chip(label: Text(l.foundBy(a.source.localized(l)))),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.ransomWhatToDo,
            children: [
              for (final (i, s) in steps.indexed)
                ListTile(
                  leading: CircleAvatar(radius: 12, child: Text('${i + 1}', style: context.text.labelSmall)),
                  title: Text(s, style: context.text.bodyMedium),
                ),
            ],
          ),
          const SizedBox(height: Space.l),
          SettingsSection(
            title: l.threatFolder,
            children: [
              InfoRow(label: l.threatFolder, value: a.path, selectable: true),
              InfoRow(label: l.detection, value: a.threatName, selectable: true),
              if (a.status != null) InfoRow(label: l.status, value: a.status!),
              if (a.detectedAt != null) InfoRow(label: l.detected, value: formatDateTime(a.detectedAt!)),
            ],
          ),
          if (_exists) ...[
            const SizedBox(height: Space.l),
            Wrap(
              children: [
                OutlinedButton.icon(
                  onPressed: () => ref.read(openFolderProvider)(a.path),
                  icon: const Icon(Icons.folder_open, size: 18),
                  label: Text(Platform.isMacOS ? l.openInFinder : l.openFolder),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
