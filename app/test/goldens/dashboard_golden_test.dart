// Regenerate with: flutter test --update-goldens test/goldens
@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/app/app.dart';
import 'package:killingtherats/models/settings.dart';

import '../helpers.dart';

void main() {
  for (final mode in [ThemePreference.light, ThemePreference.dark]) {
    testWidgets('Dashboard ${mode.name}', (tester) async {
      await pumpApp(tester, theme: mode);
      await settleDb(tester);
      await tester.pumpAndSettle();
      await expectLater(find.byType(KtrApp), matchesGoldenFile('dashboard_${mode.name}.png'));
    });
  }
}
