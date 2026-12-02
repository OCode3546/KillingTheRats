// Dutch translation: every main screen, the formatters, threat explanations
// and text built outside the widget tree.
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/app/format.dart';
import 'package:killingtherats/app/routes.dart';
import 'package:killingtherats/features/threat/threat_info.dart';
import 'package:killingtherats/l10n/generated/app_localizations.dart';
import 'package:killingtherats/l10n/labels.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';

import 'helpers.dart';

void main() {
  tearDown(() => formatLanguage = 'en');

  // (route, Dutch text that must show, English text that must not)
  const screens = [
    (Routes.dashboard, 'Je bent beschermd', "You're protected"),
    (Routes.scan, 'Snelle scan starten', 'Start Quick Scan'),
    (Routes.scanProgress, 'Er loopt geen scan', 'No scan running'),
    (Routes.scanResults, 'Nog geen resultaten', 'No results yet'),
    (Routes.protection, 'Bewaakte mappen', 'Watched folders'),
    (Routes.startup, 'Opstartonderdelen', 'Startup Items'),
    (Routes.quarantine, 'De quarantaine is leeg', 'Quarantine is empty'),
    (Routes.history, 'Exporteren…', 'Export…'),
    (Routes.settings, 'Geplande scans', 'Scheduled scans'),
    (Routes.threat, 'Niets geselecteerd', 'Nothing selected'),
  ];
  for (final (route, dutch, english) in screens) {
    testWidgets('$route is shown in Dutch', (tester) async {
      final deps = TestDeps(settings: const AppSettings(onboardingDone: true, localeCode: 'nl'));
      await pumpApp(tester, deps: deps, initialLocation: route);
      await settleDb(tester);
      expect(find.text(dutch), findsWidgets);
      expect(find.text(english), findsNothing);
    });
  }

  testWidgets('onboarding is shown in Dutch', (tester) async {
    final deps = TestDeps(settings: const AppSettings(localeCode: 'nl'));
    await pumpApp(tester, deps: deps, initialLocation: Routes.welcome);
    await settleDb(tester);
    expect(find.text('Welkom bij KillingTheRats'), findsOneWidget);
    expect(find.text('Stap 1 van 5'), findsOneWidget);
    expect(find.text('Doorgaan'), findsOneWidget);
  });

  testWidgets('the app sets the formatter language from its locale', (tester) async {
    final deps = TestDeps(settings: const AppSettings(onboardingDone: true, localeCode: 'nl'));
    await pumpApp(tester, deps: deps);
    await settleDb(tester);
    expect(formatLanguage, 'nl');
    expect(currentL10n().quickScanButton, 'Snelle scan');
  });

  test('formatters follow the language', () {
    final now = DateTime(2026, 3, 10, 12);
    expect(formatRelative(now.subtract(const Duration(minutes: 5)), now), '5 minutes ago');
    expect(formatCount(1234567), '1,234,567');
    formatLanguage = 'nl';
    expect(formatRelative(now.subtract(const Duration(minutes: 5)), now), '5 minuten geleden');
    expect(formatRelative(now.subtract(const Duration(minutes: 1)), now), '1 minuut geleden');
    expect(formatRelative(now.subtract(const Duration(days: 1)), now), 'gisteren');
    expect(formatDate(DateTime(2026, 3, 10)), '10 mrt 2026');
    expect(formatCount(1234567), '1.234.567');
    expect(formatBytes(1536), '1,5 KB');
  });

  test('threat explanations are translated', () {
    final nl = lookupAppLocalizations(const Locale('nl'));
    final t = ThreatInfo.parse('Win.Trojan.Agent-1234567-0', nl);
    expect(t.platform, 'Windows-programma’s');
    expect(t.summary, startsWith('Een trojan voor Windows-programma’s: iets dat'));
    expect(ThreatInfo.parse('Win.Test.EICAR_HDB-1', nl).category, 'Testbestand');
    expect(ThreatInfo.parse('YARA.ktr_shell_dropper', nl).summary, contains('YARA-regel ‘ktr_shell_dropper’'));
    // English stays the default for callers without a locale.
    expect(ThreatInfo.parse('Win.Trojan.Agent-1234567-0').summary, contains('trojan for Windows programs'));
  });

  test('enum labels and plurals', () {
    final nl = lookupAppLocalizations(const Locale('nl'));
    expect(ScanType.full.localized(nl), 'Volledige scan');
    expect(DetectionSource.yara.localized(nl), 'YARA-regel');
    expect(nl.threatsCount(1), '1 bedreiging');
    expect(nl.threatsCount(3), '3 bedreigingen');
    expect(nl.notifScanThreats('Snelle scan', 2), 'Snelle scan: 2 bedreigingen gevonden');
  });
}
