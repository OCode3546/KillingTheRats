import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../models/history_models.dart';
import '../../models/scan_models.dart';
import '../../app/providers.dart';
import '../../services/history_report.dart';
import '../settings/maintenance_section.dart' show saveLocationProvider;
import 'history_providers.dart';

enum _ReportFormat { csv, pdf }

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  static Future<void> _export(BuildContext context, WidgetRef ref, _ReportFormat format) async {
    final now = ref.read(clockProvider)();
    final ext = format.name;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final path = await ref.read(saveLocationProvider)(
      HistoryReport.suggestedName(now, ext),
      format == _ReportFormat.csv ? 'CSV' : 'PDF',
      ext,
    );
    if (path == null) return;
    try {
      final rows = await ref.read(historyRepositoryProvider).reportRows();
      final file = File(path);
      if (format == _ReportFormat.csv) {
        await file.writeAsString(HistoryReport.csv(rows));
      } else {
        await file.writeAsBytes(
          await HistoryReport.pdf(rows, generated: now, appVersion: ref.read(appVersionProvider)),
        );
      }
      messenger?.showSnackBar(SnackBar(content: Text('History exported to ${file.uri.pathSegments.last}.')));
    } on Object catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text('Could not export: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scans = ref.watch(scanHistoryProvider);

    return PageFrame(
      title: 'History',
      subtitle: 'Every scan, including scheduled scans and real-time protection sessions',
      actions: [
        MenuAnchor(
          builder: (context, controller, _) => OutlinedButton.icon(
            onPressed: () => controller.isOpen ? controller.close() : controller.open(),
            icon: const Icon(Icons.ios_share, size: 18),
            label: const Text('Export…'),
          ),
          menuChildren: [
            MenuItemButton(
              leadingIcon: const Icon(Icons.table_chart_outlined),
              onPressed: () => _export(context, ref, _ReportFormat.csv),
              child: const Text('Spreadsheet (CSV)'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => _export(context, ref, _ReportFormat.pdf),
              child: const Text('Report (PDF)'),
            ),
          ],
        ),
      ],
      child: scans.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Card(
          child: EmptyState(icon: Icons.error_outline, title: 'Couldn’t read the history', message: '$e'),
        ),
        data: (list) => list.isEmpty
            ? Card(
                child: EmptyState(
                  icon: Icons.history,
                  title: 'No scans yet',
                  message: 'Scans you run will be listed here.',
                  action: OutlinedButton(onPressed: () => context.go(Routes.scan), child: const Text('Run a scan')),
                ),
              )
            : Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0) const Divider(indent: Space.l, endIndent: Space.l),
                      ScanRecordTile(record: list[i]),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

String statusLabel(ScanRecordStatus s) => switch (s) {
  ScanRecordStatus.running => 'running',
  ScanRecordStatus.done => 'completed',
  ScanRecordStatus.cancelled => 'cancelled',
  ScanRecordStatus.failed => 'failed',
};

class ScanRecordTile extends StatelessWidget {
  const ScanRecordTile({super.key, required this.record});
  final ScanRecord record;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final threats = r.counters.threatsFound;
    final (IconData icon, Color color) = switch ((r.status, threats)) {
      (_, > 0) => (Icons.gpp_maybe, context.status.danger),
      (ScanRecordStatus.failed, _) => (Icons.error_outline, context.status.warning),
      (ScanRecordStatus.cancelled, _) => (Icons.stop_circle_outlined, context.colors.onSurfaceVariant),
      _ when r.type == ScanType.realtime => (Icons.shield, context.status.safe),
      _ => (Icons.verified_user, context.status.safe),
    };
    final duration = r.duration;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.xs),
      leading: Icon(icon, color: color),
      title: Text('${r.type.label} · ${formatDateTime(r.startedAt)}'),
      subtitle: Text(
        [
          '${formatCount(r.counters.filesScanned)} files',
          '$threats threat${threats == 1 ? '' : 's'}',
          if (duration != null) formatDuration(duration),
          statusLabel(r.status),
        ].join(' · '),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.go(Routes.historyDetail(r.id)),
    );
  }
}
