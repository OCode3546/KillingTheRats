import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/history_models.dart';
import '../../models/scan_models.dart';
import '../history/history_providers.dart';
import '../protection/protection_controller.dart';
import '../scan/scan_controller.dart';
import '../scan/start_scan.dart';
import '../updates/update_controller.dart';
import 'dashboard_status.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(dashboardStatusProvider);
    final scan = ref.watch(scanControllerProvider);
    final lastScan = ref.watch(lastScanProvider).value;
    final stats = ref.watch(monthlyStatsProvider).value;
    final update = ref.watch(updateControllerProvider);
    final now = ref.watch(clockProvider)();

    final l = AppLocalizations.of(context);
    return PageFrame(
      title: l.dashboardTitle,
      subtitle: l.dashboardSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatusCard(status: status, scanning: scan.isScanning),
          if (update.lastError != null && !update.running && status.kind != DashboardStatusKind.signaturesMissing) ...[
            const SizedBox(height: Space.l),
            InfoBanner(
              icon: Icons.sync_problem,
              message: 'Signature update failed: ${update.lastError}',
              background: context.status.warningContainer,
              foreground: context.theme.brightness == Brightness.dark
                  ? context.status.warning
                  : context.colors.onSurface,
              action: TextButton(
                onPressed: () => ref.read(updateControllerProvider.notifier).check(manual: true),
                child: const Text('Retry'),
              ),
            ),
          ],
          if (status.kind == DashboardStatusKind.signaturesMissing) ...[
            const SizedBox(height: Space.l),
            _SignaturesHelp(dbDir: ref.watch(appPathsProvider).signatures),
          ],
          const SizedBox(height: Space.l),
          LayoutBuilder(
            builder: (context, c) {
              final cards = [
                _InfoCard(
                  icon: Icons.schedule,
                  label: l.cardLastScan,
                  value: lastScan?.finishedAt != null ? formatRelative(lastScan!.finishedAt!, now) : l.never,
                  detail: _lastScanDetail(lastScan),
                ),
                _InfoCard(
                  icon: Icons.verified_user_outlined,
                  label: l.cardSignatures,
                  value: status.signatures == null ? '—' : 'Version ${status.signatures!.version}',
                  detail: _signatureDetail(status.signatures, update, now),
                ),
                _InfoCard(
                  icon: Icons.insights_outlined,
                  label: l.cardThisMonth,
                  value: stats == null ? '—' : l.filesScanned(formatCount(stats.filesScanned)),
                  detail: stats == null ? '' : '${l.threatsBlocked(stats.blocked)} · ${l.scansCount(stats.scans)}',
                ),
                _InfoCard(
                  icon: Icons.memory,
                  label: l.cardEngine,
                  value: status.signatures == null
                      ? '—'
                      : '${formatCount(status.signatures!.signatureCount)} signatures',
                  detail: 'ClamAV via hs_core ${status.signatures?.engineVersion ?? ''}'.trim(),
                ),
              ];
              if (c.maxWidth < 900) {
                // Two columns, then one on narrow windows.
                if (c.maxWidth >= 560) {
                  return Column(
                    children: [
                      for (var i = 0; i < cards.length; i += 2) ...[
                        if (i > 0) const SizedBox(height: Space.l),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: cards[i]),
                              const SizedBox(width: Space.l),
                              Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox.shrink()),
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                }
                return Column(
                  children: [
                    for (final card in cards) ...[card, const SizedBox(height: Space.m)],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(width: Space.l),
                      Expanded(child: cards[i]),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: Space.l),
          const _ProtectionCard(),
        ],
      ),
    );
  }

  static String _signatureDetail(SignatureInfo? info, UpdateState update, DateTime now) {
    if (update.running) return 'Checking for updates…';
    final parts = [
      if (info?.date != null) 'Updated ${formatRelative(info!.date!, now)}' else 'Date unknown',
      if (update.lastSuccess != null) 'checked ${formatRelative(update.lastSuccess!, now)}',
    ];
    return parts.join(' · ');
  }

  static String _lastScanDetail(ScanRecord? s) {
    if (s == null) return 'Run a Quick Scan to check the usual hiding places.';
    final type = s.type.label;
    final threats = s.counters.threatsFound;
    return switch (s.status) {
      ScanRecordStatus.cancelled => '$type cancelled · ${formatCount(s.counters.filesScanned)} files',
      ScanRecordStatus.failed => '$type failed',
      _ => threats == 0 ? '$type · no threats' : '$type · $threats threat${threats == 1 ? '' : 's'}',
    };
  }
}

class _StatusCard extends ConsumerWidget {
  const _StatusCard({required this.status, required this.scanning});

  final DashboardStatus status;
  final bool scanning;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.status;
    final (IconData icon, Color fg, Color bg, String title, String body) = switch (status.kind) {
      DashboardStatusKind.loading => (
        Icons.hourglass_top,
        context.colors.primary,
        context.colors.primaryContainer,
        'Starting the scanner…',
        'Loading virus signatures. This takes a few seconds.',
      ),
      DashboardStatusKind.protected => (
        Icons.verified_user,
        s.safe,
        s.safeContainer,
        "You're protected",
        'Virus signatures are up to date and no threats are waiting for you.',
      ),
      DashboardStatusKind.outOfDate => (
        Icons.update,
        s.warning,
        s.warningContainer,
        'Signatures out of date',
        'Your virus signatures are more than a week old, so new threats may be missed.',
      ),
      DashboardStatusKind.threats => (
        Icons.gpp_maybe,
        s.danger,
        s.dangerContainer,
        'Threats need attention',
        '${status.pendingThreats} threat${status.pendingThreats == 1 ? '' : 's'} '
            'found ${status.pendingRealtime == 0 ? 'in your last scan ' : ''}'
            'still need${status.pendingThreats == 1 ? 's' : ''} a decision.',
      ),
      DashboardStatusKind.signaturesMissing => (
        Icons.cloud_off,
        s.danger,
        s.dangerContainer,
        'Virus signatures missing',
        'KillingTheRats can’t scan until virus signatures are downloaded.',
      ),
      DashboardStatusKind.engineError => (
        Icons.error_outline,
        s.danger,
        s.dangerContainer,
        'Scanner unavailable',
        status.message ?? 'The scanning engine could not be started.',
      ),
    };

    final dark = context.theme.brightness == Brightness.dark;
    final Widget action = switch (status.kind) {
      DashboardStatusKind.threats => FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: s.danger, foregroundColor: s.onDanger),
        onPressed: () =>
            context.go(status.pendingRealtime == status.pendingThreats ? Routes.protection : Routes.scanResults),
        icon: const Icon(Icons.arrow_forward),
        label: const Text('Review threats'),
      ),
      DashboardStatusKind.signaturesMissing => _DownloadButton(),
      DashboardStatusKind.engineError => OutlinedButton.icon(
        onPressed: () => ref.invalidate(signatureInfoProvider),
        icon: const Icon(Icons.refresh),
        label: const Text('Try again'),
      ),
      DashboardStatusKind.loading => const SizedBox.shrink(),
      _ => FilledButton.icon(
        onPressed: () => startScan(context, ref, ScanType.quick),
        icon: Icon(scanning ? Icons.radar : Icons.bolt),
        label: Text(scanning ? 'View running scan' : 'Quick Scan'),
      ),
    };

    return Semantics(
      container: true,
      label: '$title. $body',
      child: Container(
        padding: const EdgeInsets.all(Space.xl + Space.xs),
        decoration: BoxDecoration(
          color: dark ? bg.withValues(alpha: 0.35) : bg,
          borderRadius: BorderRadius.circular(Radii.card + 4),
          border: Border.all(color: fg.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
              child: Icon(icon, size: 38, color: dark ? Colors.black87 : Colors.white),
            ),
            const SizedBox(width: Space.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.headlineMedium?.copyWith(color: dark ? fg : null)),
                  const SizedBox(height: Space.xs),
                  Text(body, style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: Space.l),
            action,
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.label, required this.value, required this.detail});

  final IconData icon;
  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.l + Space.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: context.colors.primary),
                const SizedBox(width: Space.s),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.m),
            Text(value, style: context.text.titleLarge),
            const SizedBox(height: Space.xs),
            Text(detail, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _DownloadButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(updateControllerProvider.select((u) => u.running));
    return FilledButton.icon(
      onPressed: running ? null : () => ref.read(updateControllerProvider.notifier).check(manual: true),
      icon: running
          ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.download),
      label: Text(running ? 'Downloading…' : 'Download now'),
    );
  }
}

class _SignaturesHelp extends ConsumerWidget {
  const _SignaturesHelp({required this.dbDir});

  final String dbDir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(updateControllerProvider);
    final command = 'freshclam --datadir="$dbDir"';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Download virus definitions', style: context.text.titleMedium),
            const SizedBox(height: Space.s),
            Text(
              update.running
                  ? 'Downloading the ClamAV signature database (about 250 MB). This can take a few minutes.'
                  : 'KillingTheRats downloads ClamAV’s signature database (about 250 MB) and keeps it up to date '
                        'by itself. Press “Download now” to start.',
              style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
            ),
            if (update.running) ...[
              const SizedBox(height: Space.m),
              const LinearProgressIndicator(),
              if (update.progress != null) ...[
                const SizedBox(height: Space.s),
                MiddleEllipsisText(update.progress!, style: context.text.bodySmall),
              ],
            ],
            if (update.lastError != null && !update.running) ...[
              const SizedBox(height: Space.m),
              Text(
                'The last attempt failed: ${update.lastError}',
                style: context.text.bodyMedium?.copyWith(color: context.status.danger),
              ),
              const SizedBox(height: Space.m),
              Text(
                'You can also download them yourself in a terminal, then press “Try again”:',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
              const SizedBox(height: Space.s),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.m),
                decoration: BoxDecoration(
                  color: context.colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(command, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
                    ),
                    IconButton(
                      tooltip: 'Copy command',
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: command));
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Command copied')));
                      },
                    ),
                    TextButton(onPressed: () => ref.invalidate(signatureInfoProvider), child: const Text('Try again')),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProtectionCard extends ConsumerWidget {
  const _ProtectionCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prot = ref.watch(protectionControllerProvider);
    final recent = ref.watch(recentRealtimeDetectionsProvider).value ?? const <DetectionRecord>[];
    final now = ref.watch(clockProvider)();
    final (IconData icon, Color color, String title, String detail) = switch (prot.phase) {
      ProtectionPhase.on => (
        Icons.shield,
        context.status.safe,
        'Real-time protection is on',
        'Watching ${prot.folders.length} folder${prot.folders.length == 1 ? '' : 's'} · '
            '${formatCount(prot.counters.filesScanned)} new file${prot.counters.filesScanned == 1 ? '' : 's'} checked',
      ),
      ProtectionPhase.paused => (
        Icons.pause_circle_outline,
        context.status.warning,
        'Real-time protection is paused',
        'New files are not checked until you resume.',
      ),
      ProtectionPhase.off => (
        Icons.shield_outlined,
        context.status.warning,
        'Real-time protection is off',
        'Turn it on to check new downloads automatically.',
      ),
      ProtectionPhase.error => (
        Icons.error_outline,
        context.status.danger,
        'Real-time protection stopped',
        prot.message ?? 'Something went wrong.',
      ),
      _ => (
        Icons.hourglass_top,
        context.colors.onSurfaceVariant,
        'Real-time protection is starting',
        prot.message ?? 'Waiting for the scanner.',
      ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.l + Space.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.text.titleMedium),
                      Text(detail, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                    ],
                  ),
                ),
                TextButton(onPressed: () => context.go(Routes.protection), child: const Text('Manage')),
              ],
            ),
            if (recent.isNotEmpty) ...[
              const SizedBox(height: Space.m),
              const Divider(),
              const SizedBox(height: Space.s),
              Text(
                'Recent real-time detections',
                style: context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
              ),
              for (final d in recent) RealtimeDetectionRow(detection: d, now: now),
            ],
          ],
        ),
      ),
    );
  }
}

/// One real-time finding with Quarantine / Ignore while undecided.
class RealtimeDetectionRow extends ConsumerStatefulWidget {
  const RealtimeDetectionRow({super.key, required this.detection, required this.now});

  final DetectionRecord detection;
  final DateTime now;

  @override
  ConsumerState<RealtimeDetectionRow> createState() => _RealtimeDetectionRowState();
}

class _RealtimeDetectionRowState extends ConsumerState<RealtimeDetectionRow> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.detection;
    final ctrl = ref.read(protectionControllerProvider.notifier);
    final (String label, Color color) = switch (d.action) {
      DetectionAction.quarantined => ('Quarantined', context.status.safe),
      DetectionAction.deleted => ('Deleted', context.status.safe),
      DetectionAction.ignored => ('Ignored', context.colors.onSurfaceVariant),
      DetectionAction.restored => ('Restored', context.colors.onSurfaceVariant),
      DetectionAction.none => ('Needs attention', context.status.danger),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs + 2),
      child: Row(
        children: [
          Icon(Icons.gpp_maybe_outlined, size: 18, color: color),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.isBehavior
                      ? 'Possible ransomware activity in ${p.basename(d.path)}'
                      : '${p.basename(d.path)} · ${d.label}',
                  style: context.text.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${formatRelative(d.detectedAt, widget.now)} · '
                  '${d.isBehavior ? d.path : p.dirname(d.path)}',
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
                if (_error != null)
                  Text(_error!, style: context.text.bodySmall?.copyWith(color: context.status.danger)),
              ],
            ),
          ),
          if (d.action == DetectionAction.none) ...[
            if (_busy) const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            if (!d.isBehavior)
              TextButton(
                onPressed: _busy ? null : () => _run(() => ctrl.quarantine(d)),
                child: const Text('Quarantine'),
              ),
            TextButton(onPressed: _busy ? null : () => _run(() => ctrl.ignore(d)), child: const Text('Ignore')),
          ] else
            Text(label, style: context.text.labelMedium?.copyWith(color: color)),
        ],
      ),
    );
  }
}
