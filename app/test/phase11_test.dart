// Phase 11: ransomware behavior alerts from real-time protection.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killingtherats/app/providers.dart';
import 'package:killingtherats/app/routes.dart';
import 'package:killingtherats/features/protection/protection_controller.dart';
import 'package:killingtherats/features/scan/scan_guard.dart';
import 'package:killingtherats/features/settings/settings_controller.dart';
import 'package:killingtherats/features/threat/threat_details_screen.dart';
import 'package:killingtherats/features/threat/threat_info.dart';
import 'package:killingtherats/models/history_models.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/protection_service.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  Future<ProviderContainer> start(TestDeps deps) async {
    final c = makeContainer(deps);
    c.listen(protectionControllerProvider, (_, _) {});
    c.listen(scanGuardProvider, (_, _) {});
    await c.read(signatureInfoProvider.future).catchError((_) => freshSignatures());
    await c.read(protectionControllerProvider.notifier).resync();
    await settle();
    return c;
  }

  test('the guard is on by default and follows the setting', () async {
    final deps = TestDeps();
    final c = await start(deps);
    expect(deps.protection.config!.ransomwareGuard, isTrue);
    final starts = deps.protection.starts;
    await c.read(settingsProvider.notifier).update((s) => s.copyWith(ransomwareGuard: false));
    await settle();
    expect(deps.protection.config!.ransomwareGuard, isFalse);
    expect(deps.protection.starts, starts + 1); // restarted with the new option

    const s = AppSettings(ransomwareGuard: false);
    expect(AppSettings.fromMap(s.toMap()).ransomwareGuard, isFalse);
    expect(AppSettings.fromMap(const {}).ransomwareGuard, isTrue);
  });

  test('an alert is recorded and notified, even in quiet mode', () async {
    final deps = TestDeps();
    deps.display.fullscreen = true;
    final c = await start(deps);
    await c.read(scanGuardProvider.notifier).check();
    expect(c.read(scanGuardProvider).quiet, isTrue);

    deps.protection.emit(
      const ProtectionBehavior('/Users/test/Documents', 'Behavior.Ransomware.EncryptionWithNote', files: 23, notes: 1),
    );
    await settle();

    final recent = await c.read(historyRepositoryProvider).watchRecentRealtimeDetections().first;
    final d = recent.single;
    expect(d.isBehavior, isTrue);
    expect(d.isSuspicious, isTrue);
    expect(d.path, '/Users/test/Documents');
    expect(d.action, DetectionAction.none);
    final (title, body) = deps.notifications.shown.single;
    expect(title, 'Possible ransomware activity');
    expect(body, allOf(contains('23 files in Documents'), contains('ransom note')));
    // Not counted as a scanned file or a file threat.
    expect(c.read(protectionControllerProvider).counters.filesScanned, 0);
  });

  test('threat info explains behavior names', () {
    final info = ThreatInfo.parse('Behavior.Ransomware.MassEncryption');
    expect(info.category, 'Ransomware behavior');
    expect(info.summary, contains('look encrypted'));
    expect(info.summary, isNot(contains('ransom note')));
    expect(ThreatInfo.parse('Behavior.Ransomware.EncryptionWithNote').summary, contains('ransom note'));
    expect(DetectionSource.parse('behavior'), DetectionSource.behavior);
  });

  testWidgets('the details page shows the folder and what to do', (tester) async {
    final deps = TestDeps();
    await setDesktopSize(tester);
    await pumpApp(tester, deps: deps);
    await settleDb(tester);
    final ctx = tester.element(find.byType(Scaffold).first);
    GoRouter.of(ctx).push(
      Routes.threat,
      extra: ThreatDetailsArgs(
        path: Directory.systemTemp.path,
        threatName: 'Behavior.Ransomware.MassEncryption',
        source: DetectionSource.behavior,
        severity: Severity.suspicious,
      ),
    );
    await settleDb(tester);
    expect(find.text('Possible ransomware activity'), findsOneWidget);
    expect(find.text('What to do now'), findsOneWidget);
    expect(find.textContaining('unplug backup drives'), findsOneWidget);
    expect(find.text(Directory.systemTemp.path), findsOneWidget);
    expect(find.text('Search online'), findsNothing);
    expect(find.textContaining('SHA-256'), findsNothing);
  });

  testWidgets('the Protection screen has the ransomware switch', (tester) async {
    final deps = TestDeps();
    await setDesktopSize(tester);
    await pumpApp(tester, deps: deps);
    await settleDb(tester);
    final ctx = tester.element(find.byType(Scaffold).first);
    GoRouter.of(ctx).go(Routes.protection);
    await settleDb(tester);
    final tile = find.widgetWithText(SwitchListTile, 'Warn about ransomware-like activity');
    await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    await tester.tap(tile);
    await settleDb(tester);
    final container = ProviderScope.containerOf(tester.element(tile));
    expect(container.read(settingsProvider).ransomwareGuard, isFalse);
  });
}
