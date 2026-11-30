import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../models/history_models.dart';
import '../../models/scan_models.dart';
import '../protection/protection_controller.dart';
import '../scan/scan_controller.dart';

enum DashboardStatusKind { loading, protected, outOfDate, threats, signaturesMissing, engineError }

class DashboardStatus {
  const DashboardStatus(this.kind, {this.signatures, this.message, this.pendingThreats = 0, this.pendingRealtime = 0});

  final DashboardStatusKind kind;
  final SignatureInfo? signatures;
  final String? message;

  /// Threats from the last scan plus real-time findings that still need a decision.
  final int pendingThreats;

  /// The part of [pendingThreats] that came from real-time protection.
  final int pendingRealtime;
}

/// Combines engine state, signature age and the last scan into one headline.
/// Priority: engine problems > threats waiting > old signatures > protected.
final dashboardStatusProvider = Provider<DashboardStatus>((ref) {
  final sig = ref.watch(signatureInfoProvider);
  final scan = ref.watch(scanControllerProvider);
  final now = ref.watch(clockProvider)();
  final realtime = ref.watch(recentRealtimeDetectionsProvider).value ?? const [];
  final pendingRealtime = realtime.where((d) => d.action == DetectionAction.none).length;
  final pending = scan.pendingThreats + pendingRealtime;

  return sig.when(
    loading: () => const DashboardStatus(DashboardStatusKind.loading),
    error: (e, _) {
      final missing = e is ScannerException && e.kind == ScannerErrorKind.signaturesMissing;
      return DashboardStatus(
        missing ? DashboardStatusKind.signaturesMissing : DashboardStatusKind.engineError,
        message: e.toString(),
      );
    },
    data: (info) {
      if (pending > 0) {
        return DashboardStatus(
          DashboardStatusKind.threats,
          signatures: info,
          pendingThreats: pending,
          pendingRealtime: pendingRealtime,
        );
      }
      if (info.isOutOfDate(now)) return DashboardStatus(DashboardStatusKind.outOfDate, signatures: info);
      return DashboardStatus(DashboardStatusKind.protected, signatures: info);
    },
  );
});
