import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../l10n/labels.dart';
import 'scan_controller.dart';
import 'scan_guard.dart';
import '../../l10n/generated/app_localizations.dart';

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _syncTicker(ref.read(scanControllerProvider).isScanning);
  }

  /// Re-renders once a second for the elapsed-time label, only while scanning.
  void _syncTicker(bool scanning) {
    if (scanning && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!scanning) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(scanControllerProvider.select((s) => s.phase), (prev, next) {
      _syncTicker(next == ScanPhase.scanning);
      if (prev == ScanPhase.scanning && next != ScanPhase.scanning) {
        context.go(Routes.scanResults);
      }
    });

    final s = ref.watch(scanControllerProvider);
    final now = ref.watch(clockProvider)();
    final l = AppLocalizations.of(context);

    if (s.phase == ScanPhase.idle) {
      return PageFrame(
        title: l.scanTitle,
        child: EmptyState(
          icon: Icons.radar,
          title: l.progressNoScan,
          message: l.progressNoScanMessage,
          action: FilledButton(onPressed: () => context.go(Routes.scan), child: Text(l.progressChooseScan)),
        ),
      );
    }
    if (!s.isScanning) {
      // Small scans can finish before this screen's first frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(Routes.scanResults);
      });
      return const SizedBox.shrink();
    }

    final type = s.request?.type.localized(l) ?? l.scanTitle;
    final threats = s.counters.threatsFound;
    final guard = ref.watch(scanGuardProvider);
    final elapsed = s.elapsed(now) ?? Duration.zero;

    return PageFrame(
      title: l.progressTitle(type),
      subtitle: s.cancelRequested ? l.progressStopping : l.progressKeepWorking,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    label: l.progressScanning,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: const LinearProgressIndicator(minHeight: 8),
                    ),
                  ),
                  const SizedBox(height: Space.l),
                  Text(
                    l.progressScanning,
                    style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: Space.xs),
                  SizedBox(
                    height: 22,
                    child: MiddleEllipsisText(
                      s.currentPath ?? l.progressPreparing,
                      style: context.text.bodyMedium?.copyWith(fontFamily: 'monospace'),
                    ),
                  ),
                  const SizedBox(height: Space.xl),
                  Wrap(
                    spacing: Space.xxl * 1.5,
                    runSpacing: Space.l,
                    children: [
                      Metric(label: l.metricFilesScanned, value: formatCount(s.counters.filesScanned)),
                      Metric(label: l.metricDataScanned, value: formatBytes(s.counters.bytesScanned)),
                      Metric(
                        label: l.metricThreatsFound,
                        value: formatCount(threats),
                        color: threats > 0 ? context.status.danger : null,
                      ),
                      Metric(label: l.metricElapsed, value: formatDuration(elapsed)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.l),
          if (guard.paused) ...[
            InfoBanner(
              icon: Icons.pause_circle_outline,
              message: guard.reason!.localized(l),
              background: context.status.warningContainer,
              foreground: context.colors.onSurface,
              action: TextButton(
                onPressed: () => ref.read(scanGuardProvider.notifier).resumeAnyway(),
                child: Text(l.progressResumeAnyway),
              ),
            ),
            const SizedBox(height: Space.l),
          ],
          if (s.counters.filesCached > 0) ...[
            Text(
              l.progressCached(formatCount(s.counters.filesCached)),
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
            const SizedBox(height: Space.l),
          ],
          if (s.detections.isNotEmpty) ...[
            InfoBanner(
              icon: Icons.gpp_maybe,
              message: l.progressThreatsSoFar(s.detections.length),
              background: context.status.dangerContainer,
              foreground: context.theme.brightness == Brightness.dark
                  ? context.status.danger
                  : context.colors.onSurface,
            ),
            const SizedBox(height: Space.l),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: s.cancelRequested ? null : () => ref.read(scanControllerProvider.notifier).cancel(),
              icon: const Icon(Icons.stop_circle_outlined),
              label: Text(s.cancelRequested ? l.progressCancelling : l.progressCancel),
            ),
          ),
        ],
      ),
    );
  }
}
