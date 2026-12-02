import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/settings/settings_controller.dart';
import '../l10n/generated/app_localizations.dart';
import 'format.dart';
import 'routes.dart';
import 'theme.dart';

class KtrApp extends ConsumerWidget {
  const KtrApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'KillingTheRats',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: switch (ref.watch(settingsProvider.select((s) => s.localeCode))) {
        final String code => Locale(code),
        null => null,
      },
      builder: (context, child) {
        // Dates and numbers follow the language the app is shown in.
        formatLanguage = Localizations.localeOf(context).languageCode;
        return child ?? const SizedBox.shrink();
      },
    );
  }
}
