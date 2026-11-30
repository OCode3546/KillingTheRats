import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../models/history_models.dart';

final scanHistoryProvider = StreamProvider<List<ScanRecord>>(
  (ref) => ref.watch(historyRepositoryProvider).watchScans(),
);

/// The newest finished manual or scheduled scan (survives restarts).
final lastScanProvider = StreamProvider<ScanRecord?>((ref) => ref.watch(historyRepositoryProvider).watchLastScan());

final scanRecordProvider = StreamProvider.family<ScanRecord?, int>(
  (ref, id) => ref.watch(historyRepositoryProvider).watchScan(id),
);

final scanDetectionsProvider = StreamProvider.family<List<DetectionRecord>, int>(
  (ref, id) => ref.watch(historyRepositoryProvider).watchDetections(id),
);

final quarantineItemsProvider = StreamProvider<List<QuarantineItem>>(
  (ref) => ref.watch(quarantineServiceProvider).watchItems(),
);

/// Totals for the current calendar month (Dashboard statistics, Phase 10).
final monthlyStatsProvider = StreamProvider<UsageStats>((ref) {
  final now = ref.watch(clockProvider)().toLocal();
  return ref.watch(historyRepositoryProvider).watchStatsSince(DateTime(now.year, now.month));
});

final detectionProvider = StreamProvider.family<DetectionRecord?, int>(
  (ref, id) => ref.watch(historyRepositoryProvider).watchDetection(id),
);
