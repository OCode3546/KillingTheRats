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

class HistoryDetailScreen extends ConsumerWidget {
  const HistoryDetailScreen({super.key, required this.scanId});

  final int scanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(scanRecordProvider(scanId));
    final detections = ref.watch(scanDetectionsProvider(scanId)).value ?? const <DetectionRecord>[];
    final back = TextButton.icon(
      onPressed: () => context.go(Routes.history),
      icon: const Icon(Icons.arrow_back, size: 18),
      label: const Text('History'),
    );

    final r = record.value;
    if (r == null) {
      return PageFrame(
        title: 'Scan',
        actions: [back],
        child: record.isLoading
            ? const Center(child: CircularProgressIndicator())
            : const Card(
                child: EmptyState(
                  icon: Icons.search_off,
                  title: 'Scan not found',
                  message: 'This scan is no longer in the history.',
                ),
              ),
      );
    }

    final duration = r.duration;
    return PageFrame(
      title: '${r.type.label} · ${formatDateTime(r.startedAt)}',
      subtitle: statusLabel(r.status),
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
                  Metric(label: 'Files scanned', value: formatCount(r.counters.filesScanned)),
                  Metric(label: 'Data scanned', value: formatBytes(r.counters.bytesScanned)),
                  Metric(
                    label: 'Threats found',
                    value: formatCount(r.counters.threatsFound),
                    color: r.counters.threatsFound > 0 ? context.status.danger : null,
                  ),
                  Metric(label: 'Unreadable', value: formatCount(r.counters.errors)),
                  Metric(label: 'Duration', value: duration == null ? '—' : formatDuration(duration)),
                  Metric(label: 'Signatures', value: r.dbVersion ?? '—'),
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
                    Text('Scanned', style: context.text.titleSmall),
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
                    title: 'No threats',
                    message: 'Nothing was found in this scan.',
                  )
                : Column(
                    children: [
                      for (var i = 0; i < detections.length; i++) ...[
                        if (i > 0) const Divider(indent: Space.l, endIndent: Space.l),
                        ListTile(
                          leading: Icon(Icons.gpp_maybe_outlined, color: context.status.danger),
                          title: Text(p.basename(detections[i].path)),
                          subtitle: Text('${detections[i].label} · ${p.dirname(detections[i].path)}'),
                          trailing: Text(
                            _actionLabel(detections[i].action),
                            style: context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                          onTap: () => context.push(
                            Routes.threat,
                            extra: ThreatDetailsArgs(
                              path: detections[i].path,
                              threatName: detections[i].threatName,
                              source: DetectionSource.parse(detections[i].source),
                              severity: Severity.parse(detections[i].severity),
                              status: _actionLabel(detections[i].action),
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

  static String _actionLabel(DetectionAction a) => switch (a) {
    DetectionAction.none => 'No action',
    DetectionAction.quarantined => 'Quarantined',
    DetectionAction.deleted => 'Deleted',
    DetectionAction.ignored => 'Ignored',
    DetectionAction.restored => 'Restored',
  };
}
