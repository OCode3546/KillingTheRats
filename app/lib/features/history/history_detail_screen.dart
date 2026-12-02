import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../models/history_models.dart';
import '../../models/scan_models.dart';
import '../threat/threat_details_screen.dart';
import 'history_providers.dart';
import 'history_screen.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../l10n/labels.dart';

class HistoryDetailScreen extends ConsumerWidget {
  const HistoryDetailScreen({super.key, required this.scanId});

  final int scanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(scanRecordProvider(scanId));
    final detections = ref.watch(scanDetectionsProvider(scanId)).value ?? const <DetectionRecord>[];
    final l = AppLocalizations.of(context);
    final back = TextButton.icon(
      onPressed: () => context.go(Routes.history),
      icon: const Icon(Icons.arrow_back, size: 18),
      label: Text(l.historyTitle),
    );

    final r = record.value;
    if (r == null) {
      return PageFrame(
        title: l.scanTitle,
        actions: [back],
        child: record.isLoading
            ? const Center(child: CircularProgressIndicator())
            : Card(
                child: EmptyState(
                  icon: Icons.search_off,
                  title: l.historyScanNotFound,
                  message: l.historyScanNotFoundMessage,
                ),
              ),
      );
    }

    final duration = r.duration;
    return PageFrame(
      title: '${r.type.localized(l)} · ${formatDateTime(r.startedAt)}',
      subtitle: statusLabel(l, r.status),
      actions: [back],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: Wrap(
                spacing: Space.xxl * 1.5,
                runSpacing: Space.l,
                children: [
                  Metric(label: l.metricFilesScanned, value: formatCount(r.counters.filesScanned)),
                  Metric(label: l.metricDataScanned, value: formatBytes(r.counters.bytesScanned)),
                  Metric(
                    label: l.metricThreatsFound,
                    value: formatCount(r.counters.threatsFound),
                    color: r.counters.threatsFound > 0 ? context.status.danger : null,
                  ),
                  Metric(label: l.metricUnreadable, value: formatCount(r.counters.errors)),
                  Metric(label: l.metricDuration, value: duration == null ? '—' : formatDuration(duration)),
                  Metric(label: l.cardSignatures, value: r.dbVersion ?? '—'),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.l),
          if (r.targets.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(Space.l + Space.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.historyScanned, style: context.text.titleSmall),
                    const SizedBox(height: Space.s),
                    for (final t in r.targets)
                      Text(t, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: Space.l),
          Card(
            child: detections.isEmpty
                ? EmptyState(
                    icon: Icons.verified_user,
                    color: context.status.safe,
                    title: l.historyNoThreats,
                    message: l.historyNoThreatsMessage,
                  )
                : Column(
                    children: [
                      for (var i = 0; i < detections.length; i++) ...[
                        if (i > 0) const Divider(indent: Space.l, endIndent: Space.l),
                        ListTile(
                          leading: Icon(Icons.gpp_maybe_outlined, color: context.status.danger),
                          title: Text(p.basename(detections[i].path)),
                          subtitle: Text(
                            '${detections[i].isSuspicious ? '${l.suspicious} · ${detections[i].threatName}' : detections[i].threatName} · ${p.dirname(detections[i].path)}',
                          ),
                          trailing: Text(
                            _actionLabel(l, detections[i].action),
                            style: context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                          onTap: () => context.push(
                            Routes.threat,
                            extra: ThreatDetailsArgs(
                              path: detections[i].path,
                              threatName: detections[i].threatName,
                              source: DetectionSource.parse(detections[i].source),
                              severity: Severity.parse(detections[i].severity),
                              status: _actionLabel(l, detections[i].action),
                              detectedAt: detections[i].detectedAt,
                              sha256: detections[i].sha256,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  static String _actionLabel(AppLocalizations l, DetectionAction a) => switch (a) {
    DetectionAction.none => l.actionNone,
    DetectionAction.quarantined => l.statusQuarantined,
    DetectionAction.deleted => l.statusDeleted,
    DetectionAction.ignored => l.statusIgnored,
    DetectionAction.restored => l.actionRestored,
  };
}
