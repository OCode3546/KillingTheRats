import 'dart:io';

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
import '../detection/detection_controller.dart';
import '../detection/virustotal_dialog.dart';
import '../scan/scan_controller.dart';
import '../threat/threat_details_screen.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../l10n/labels.dart';

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key});

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  final _selected = <String>{};
  bool _busy = false;

  ScanController get _controller => ref.read(scanControllerProvider.notifier);

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          final pending = ref.read(scanControllerProvider).detections.where((d) => d.needsAttention).map((d) => d.path);
          _selected.retainAll(pending);
        });
      }
    }
  }

  Future<void> _delete(List<String> paths) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.deleteFilesTitle(paths.length)),
        content: Text(paths.length == 1 ? l.deleteOneBody(p.basename(paths.single)) : l.deleteManyBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.status.danger,
              foregroundColor: context.status.onDanger,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (ok == true) await _run(() => _controller.delete(paths));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(scanControllerProvider);
    final now = ref.watch(clockProvider)();
    final l = AppLocalizations.of(context);

    if (s.phase == ScanPhase.idle || s.isScanning) {
      return PageFrame(
        title: l.resultsTitle,
        child: EmptyState(
          icon: Icons.fact_check_outlined,
          title: s.isScanning ? l.resultsStillRunning : l.resultsNone,
          message: s.isScanning ? l.resultsStillRunningMessage : l.resultsNoneMessage,
          action: FilledButton(
            onPressed: () => context.go(s.isScanning ? Routes.scanProgress : Routes.scan),
            child: Text(s.isScanning ? l.scanViewProgress : l.progressChooseScan),
          ),
        ),
      );
    }

    final type = s.request?.type.localized(l) ?? l.scanTitle;
    final threats = s.detections.length;
    final found = _foundSummary(l, s.detections);
    final title = switch (s.phase) {
      ScanPhase.failed => l.resultsFailed,
      ScanPhase.cancelled => threats == 0 ? l.resultsCancelled : '${l.resultsCancelled} · $found',
      _ => threats == 0 ? l.resultsNoThreats : l.resultsFound(found),
    };
    final vt = ref.watch(virusTotalClientProvider) != null;
    final summary = [
      type,
      l.filesCount(formatCount(s.counters.filesScanned)),
      formatBytes(s.counters.bytesScanned),
      if (s.elapsed(now) != null) formatDuration(s.elapsed(now)!),
      if (s.finishedAt != null) formatDateTime(s.finishedAt!),
    ].join(' · ');

    return PageFrame(
      title: title,
      subtitle: summary,
      actions: [
        OutlinedButton.icon(
          onPressed: () => context.go(Routes.scan),
          icon: const Icon(Icons.radar, size: 18),
          label: Text(l.resultsNewScan),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.phase == ScanPhase.failed) ...[
            InfoBanner(
              icon: Icons.error_outline,
              message: s.failure ?? l.resultsFailedMessage,
              background: context.status.dangerContainer,
              foreground: _onContainer(context, context.status.danger),
            ),
            const SizedBox(height: Space.l),
          ],
          if (s.phase == ScanPhase.cancelled) ...[
            InfoBanner(
              icon: Icons.info_outline,
              message: l.resultsCancelledMessage,
              background: context.status.warningContainer,
              foreground: _onContainer(context, context.status.warning),
            ),
            const SizedBox(height: Space.l),
          ],
          if (s.counters.errors > 0) ...[_ProblemsCard(state: s), const SizedBox(height: Space.l)],
          if (threats == 0 && s.phase == ScanPhase.finished)
            Card(
              child: EmptyState(
                icon: Icons.verified_user,
                color: context.status.safe,
                title: l.resultsClean,
                message: l.resultsCleanMessage(formatCount(s.counters.filesScanned)),
                action: FilledButton(onPressed: () => context.go(Routes.dashboard), child: Text(l.done)),
              ),
            )
          else if (threats > 0)
            _ThreatList(
              detections: s.detections,
              selected: _selected,
              busy: _busy,
              onToggle: (path, v) => setState(() => v ? _selected.add(path) : _selected.remove(path)),
              onToggleAll: (v) => setState(() {
                _selected.clear();
                if (v) _selected.addAll(s.detections.where((d) => d.needsAttention).map((d) => d.path));
              }),
              onQuarantine: (paths) => _run(() => _controller.quarantine(paths)),
              onDelete: _delete,
              onIgnore: (paths) => _run(() => _controller.ignore(paths)),
              onVirusTotal: vt ? (path) => showVirusTotalDialog(context, ref, path) : null,
            ),
        ],
      ),
    );
  }
}

/// "2 threats · 1 suspicious file"
String _foundSummary(AppLocalizations l, List<Detection> ds) {
  final suspicious = ds.where((d) => d.isSuspicious).length;
  final threats = ds.length - suspicious;
  return [if (threats > 0) l.threatsCount(threats), if (suspicious > 0) l.suspiciousFilesCount(suspicious)].join(' · ');
}

Color _onContainer(BuildContext context, Color accent) =>
    context.theme.brightness == Brightness.dark ? accent : context.colors.onSurface;

class _ProblemsCard extends StatelessWidget {
  const _ProblemsCard({required this.state});
  final ScanState state;

  Future<void> _openFullDiskAccess() async {
    await Process.run('open', ['x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles']);
  }

  @override
  Widget build(BuildContext context) {
    final n = state.counters.errors;
    final denied = state.permissionDenied;
    final showFda = Platform.isMacOS && denied > 0;
    final l = AppLocalizations.of(context);
    return Card(
      child: Theme(
        data: context.theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          leading: Icon(Icons.lock_outline, color: context.status.warning),
          title: Text(l.problemsTitle(n, formatCount(n))),
          subtitle: Text(
            showFda
                ? l.problemsFullDiskAccess
                : denied > 0
                ? l.problemsProtected
                : l.problemsSkipped,
          ),
          trailing: showFda ? FilledButton.tonal(onPressed: _openFullDiskAccess, child: Text(l.openSettings)) : null,
          childrenPadding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
          children: [
            for (final pr in state.problems.take(50))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: MiddleEllipsisText(pr.path, style: context.text.bodySmall)),
                    const SizedBox(width: Space.m),
                    Text(pr.message, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                  ],
                ),
              ),
            if (n > 50)
              Padding(
                padding: const EdgeInsets.only(top: Space.s),
                child: Text(l.andMore(formatCount(n - 50)), style: context.text.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}

class _ThreatList extends StatelessWidget {
  const _ThreatList({
    required this.detections,
    required this.selected,
    required this.busy,
    required this.onToggle,
    required this.onToggleAll,
    required this.onQuarantine,
    required this.onDelete,
    required this.onIgnore,
    this.onVirusTotal,
  });

  final List<Detection> detections;
  final Set<String> selected;
  final bool busy;
  final void Function(String path, bool value) onToggle;
  final void Function(bool value) onToggleAll;
  final void Function(List<String> paths) onQuarantine;
  final void Function(List<String> paths) onDelete;
  final void Function(List<String> paths) onIgnore;
  final void Function(String path)? onVirusTotal;

  @override
  Widget build(BuildContext context) {
    final pending = detections.where((d) => d.needsAttention).toList();
    final allSelected = pending.isNotEmpty && pending.every((d) => selected.contains(d.path));
    final someSelected = selected.isNotEmpty;
    final targets = selected.toList();
    final l = AppLocalizations.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.s, Space.s, Space.l, Space.s),
            child: Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(Radii.control),
                  onTap: pending.isEmpty || busy ? null : () => onToggleAll(!allSelected),
                  child: Padding(
                    padding: const EdgeInsets.only(right: Space.m),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: allSelected ? true : (someSelected ? null : false),
                          tristate: true,
                          onChanged: pending.isEmpty || busy ? null : (_) => onToggleAll(!allSelected),
                          semanticLabel: l.selectAllThreats,
                        ),
                        Text(
                          someSelected ? l.selectedCount(selected.length) : l.selectAll,
                          style: context.text.labelLarge,
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (busy) const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: Space.m),
                FilledButton.icon(
                  onPressed: someSelected && !busy ? () => onQuarantine(targets) : null,
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: Text(l.quarantineAction),
                ),
                const SizedBox(width: Space.s),
                OutlinedButton(
                  onPressed: someSelected && !busy ? () => onDelete(targets) : null,
                  child: Text(l.delete),
                ),
                const SizedBox(width: Space.s),
                TextButton(onPressed: someSelected && !busy ? () => onIgnore(targets) : null, child: Text(l.ignore)),
              ],
            ),
          ),
          const Divider(),
          for (var i = 0; i < detections.length; i++) ...[
            if (i > 0) const Divider(indent: Space.l, endIndent: Space.l),
            _ThreatRow(
              detection: detections[i],
              selected: selected.contains(detections[i].path),
              busy: busy,
              onToggle: (v) => onToggle(detections[i].path, v),
              onQuarantine: () => onQuarantine([detections[i].path]),
              onDelete: () => onDelete([detections[i].path]),
              onIgnore: () => onIgnore([detections[i].path]),
              onVirusTotal: onVirusTotal == null ? null : () => onVirusTotal!(detections[i].path),
            ),
          ],
        ],
      ),
    );
  }
}

class _ThreatRow extends StatelessWidget {
  const _ThreatRow({
    required this.detection,
    required this.selected,
    required this.busy,
    required this.onToggle,
    required this.onQuarantine,
    required this.onDelete,
    required this.onIgnore,
    this.onVirusTotal,
  });

  final Detection detection;
  final bool selected;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final VoidCallback onQuarantine;
  final VoidCallback onDelete;
  final VoidCallback onIgnore;
  final VoidCallback? onVirusTotal;

  @override
  Widget build(BuildContext context) {
    final d = detection;
    final name = p.basename(d.path);
    final folder = p.dirname(d.path);
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.s, Space.m, Space.l, Space.m),
      child: Row(
        children: [
          Checkbox(
            value: selected,
            onChanged: d.needsAttention && !busy ? (v) => onToggle(v ?? false) : null,
            semanticLabel: l.selectFile(name),
          ),
          const SizedBox(width: Space.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(name, style: context.text.titleSmall, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: Space.s),
                    _ThreatChip(name: d.threatName, suspicious: d.isSuspicious),
                  ],
                ),
                const SizedBox(height: 2),
                MiddleEllipsisText(
                  folder,
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
                if (d.isSuspicious || d.source != DetectionSource.clamav) ...[
                  const SizedBox(height: 2),
                  Text(
                    d.isSuspicious ? l.suspiciousExplanation(d.source.localized(l)) : l.foundBy(d.source.localized(l)),
                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ],
                if (d.error != null) ...[
                  const SizedBox(height: Space.xs),
                  Text(
                    l.actionFailed('${d.error}'),
                    style: context.text.bodySmall?.copyWith(color: context.status.danger),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: Space.m),
          IconButton(
            tooltip: l.details,
            icon: const Icon(Icons.info_outline),
            onPressed: () => context.push(
              Routes.threat,
              extra: ThreatDetailsArgs(
                path: d.path,
                threatName: d.threatName,
                source: d.source,
                severity: d.severity,
                status: d.needsAttention ? l.statusWaiting : d.status.localized(l),
              ),
            ),
          ),
          if (d.needsAttention) ...[
            Tooltip(
              message: l.quarantineRecommended,
              child: FilledButton.tonal(onPressed: busy ? null : onQuarantine, child: Text(l.quarantineAction)),
            ),
            PopupMenuButton<String>(
              tooltip: l.moreActions,
              enabled: !busy,
              onSelected: (v) => switch (v) {
                'delete' => onDelete(),
                'vt' => onVirusTotal?.call(),
                _ => onIgnore(),
              },
              itemBuilder: (_) => [
                if (onVirusTotal != null) PopupMenuItem(value: 'vt', child: Text(l.checkVirusTotal)),
                PopupMenuItem(value: 'delete', child: Text(l.deletePermanently)),
                PopupMenuItem(value: 'ignore', child: Text(l.ignore)),
              ],
            ),
          ] else
            _StatusChip(status: d.status),
        ],
      ),
    );
  }
}

class _ThreatChip extends StatelessWidget {
  const _ThreatChip({required this.name, this.suspicious = false});
  final String name;
  final bool suspicious;

  @override
  Widget build(BuildContext context) {
    final container = suspicious ? context.status.warningContainer : context.status.dangerContainer;
    final accent = suspicious ? context.status.warning : context.status.danger;
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 2),
        decoration: BoxDecoration(
          color: container.withValues(alpha: context.theme.brightness == Brightness.dark ? 0.5 : 1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          suspicious ? '${AppLocalizations.of(context).suspicious} · $name' : name,
          style: context.text.labelSmall?.copyWith(color: _onContainer(context, accent), fontWeight: FontWeight.w600),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final DetectionStatus status;

  @override
  Widget build(BuildContext context) {
    final label = status.localized(AppLocalizations.of(context));
    final (icon, color) = switch (status) {
      DetectionStatus.quarantined => (Icons.inventory_2, context.status.safe),
      DetectionStatus.deleted => (Icons.delete_outline, context.status.safe),
      DetectionStatus.ignored => (Icons.visibility_off_outlined, context.colors.onSurfaceVariant),
      DetectionStatus.pending => (Icons.help_outline, context.status.warning),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: Space.xs + 2),
          Text(label, style: context.text.labelLarge?.copyWith(color: color)),
        ],
      ),
    );
  }
}
