// End-to-end on a real desktop build (Phase 2 DoD):
//   flutter test integration_test -d macos      (or -d windows)
//
// Uses a temporary one-signature database, so no freshclam download is needed.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:killingtherats/app/app.dart';
import 'package:killingtherats/app/providers.dart';
import 'package:killingtherats/data/database.dart';
import 'package:killingtherats/features/settings/settings_controller.dart';
import 'package:killingtherats/features/scan/scan_controller.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/services/app_paths.dart';
import 'package:killingtherats/services/ffi_scanner_service.dart';
import 'package:killingtherats/services/protection_service.dart';
import 'package:window_manager/window_manager.dart';

String eicar() =>
    r'X5O!P%@AP[4\PZX54(P^)7CC)7}$EI'
    r'CAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // The native window starts hidden and main() shows it (start at login with
  // --hidden). This test doesn't run main(); a hidden window gets no frames,
  // so every pump() would wait forever.
  setUpAll(() async {
    await windowManager.ensureInitialized();
    await windowManager.show();
  });

  testWidgets('scan a temp folder with generated EICAR through FFI and quarantine it', (tester) async {
    final tmp = await Directory.systemTemp.createTemp('ktr_it');
    addTearDown(() => tmp.delete(recursive: true));
    final paths = AppPaths(tmp.path);
    await Directory(paths.signatures).create(recursive: true);
    await File('${paths.signatures}/ktr_test.hdb')
        .writeAsString('44d88612fea8a8f36de82e1278abb02f:68:KTR.Test.EICAR\n');
    final target = await Directory('${tmp.path}/target').create();
    final bad = File('${target.path}/eicar.com')..writeAsStringSync(eicar());
    // Real-time protection starts with the app. Its defaults are ~/Downloads and
    // ~/Desktop, which macOS guards with a privacy prompt nobody answers on CI.
    final watched = await Directory('${tmp.path}/watched').create();

    final scanner = FfiScannerService();
    addTearDown(scanner.dispose);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        appPathsProvider.overrideWithValue(paths),
        databaseProvider.overrideWithValue(db),
        scannerServiceProvider.overrideWithValue(scanner),
        vaultServiceProvider.overrideWithValue(FfiVaultService(paths.quarantine)),
        protectionServiceProvider.overrideWithValue(FfiProtectionService(scanner)),
        watchedFoldersProvider.overrideWithValue([watched.path]),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KtrApp()));
    for (var i = 0; i < 300 && find.text("You're protected").evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text("You're protected"), findsOneWidget);

    // Start a custom scan programmatically (the folder picker is a native dialog).
    final request = container.read(scanTargetsProvider).request(ScanType.custom, customPaths: [target.path]);
    await container.read(scanControllerProvider.notifier).start(request);

    for (var i = 0; i < 300 && container.read(scanControllerProvider).isScanning; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final state = container.read(scanControllerProvider);
    expect(state.detections, hasLength(1));
    expect(state.detections.single.path, bad.path);

    await container.read(scanControllerProvider.notifier).quarantine([bad.path]);
    expect(bad.existsSync(), isFalse);
    final items = await container.read(quarantineRepositoryProvider).active();
    expect(items.single.originalPath, bad.path);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
