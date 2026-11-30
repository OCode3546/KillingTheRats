import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../models/scan_models.dart';
import 'scan_controller.dart';

/// Starts a scan and shows the progress screen (or jumps to the running one).
void startScan(BuildContext context, WidgetRef ref, ScanType type, {List<String> customPaths = const []}) {
  final controller = ref.read(scanControllerProvider.notifier);
  if (!ref.read(scanControllerProvider).isScanning) {
    final request = ref.read(scanTargetsProvider).request(type, customPaths: customPaths);
    controller.start(request);
  }
  context.go(Routes.scanProgress);
}
