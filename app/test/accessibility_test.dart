// Phase 10 accessibility: every main screen, light and dark, meets Flutter's
// contrast and labelling guidelines; the sidebar works from the keyboard.
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/app/routes.dart';
import 'package:killingtherats/models/settings.dart';

import 'helpers.dart';

const _screens = {
  'Dashboard': Routes.dashboard,
  'Scan': Routes.scan,
  'Protection': Routes.protection,
  'Startup': Routes.startup,
  'Quarantine': Routes.quarantine,
  'History': Routes.history,
  'Settings': Routes.settings,
};

void main() {
  for (final theme in [ThemePreference.light, ThemePreference.dark]) {
    for (final MapEntry(key: name, value: route) in _screens.entries) {
      testWidgets('$name (${theme.name}) meets contrast and label guidelines', (tester) async {
        final handle = tester.ensureSemantics();
        final deps = TestDeps(settings: AppSettings(onboardingDone: true, theme: theme));
        await pumpApp(tester, deps: deps, initialLocation: route);
        await settleDb(tester);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }
  }

  testWidgets('every sidebar entry is a labelled button', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await settleDb(tester);
    for (final name in _screens.keys) {
      expect(find.bySemanticsLabel(name), findsWidgets, reason: '$name needs a semantics label');
    }
    handle.dispose();
  });

  testWidgets('Ctrl/Cmd + number switches sections', (tester) async {
    await pumpApp(tester);
    await settleDb(tester);
    final modifier = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit6);
    await tester.sendKeyUpEvent(modifier);
    await settleDb(tester);
    expect(find.text('Every scan, including scheduled scans and real-time protection sessions'), findsOneWidget);
  });

  testWidgets('the app speaks Dutch when asked', (tester) async {
    final deps = TestDeps(settings: const AppSettings(onboardingDone: true, localeCode: 'nl'));
    await pumpApp(tester, deps: deps);
    await settleDb(tester);
    expect(find.text('Overzicht'), findsWidgets);
    expect(find.text('Je computer in één oogopslag'), findsOneWidget);
    expect(find.text('Instellingen'), findsOneWidget);
  });

  testWidgets('the Protection screen is translated too', (tester) async {
    final deps = TestDeps(settings: const AppSettings(onboardingDone: true, localeCode: 'nl'));
    await pumpApp(tester, deps: deps, initialLocation: Routes.protection);
    await settleDb(tester);
    expect(find.text('Realtimebeveiliging'), findsWidgets);
    expect(find.text('Bewaakte mappen'), findsOneWidget);
    expect(find.text('Waarschuwen bij ransomware-achtige activiteit'), findsOneWidget);
  });
}
