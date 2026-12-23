import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/platform/web_tab.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

/// Shown instead of the app while another tab has the library. It runs
/// before the local store opens, so it reads the settings and nothing else.
class WebTabApp extends ConsumerWidget {
  const WebTabApp({super.key, required this.state, required this.onUse});

  final WebTabState state;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final variant = resolveThemeVariant(settings.themeMode,
        settings.themeChoice, MediaQuery.platformBrightnessOf(context));
    return MaterialApp(
      title: 'AbelNotes',
      debugShowCheckedModeBanner: false,
      locale: settings.localeOverride,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildHwThemeData(variant),
      home: HwThemeScope(
        palette: hwPaletteFor(variant),
        variant: variant,
        child: _Notice(state: state, onUse: onUse),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.state, required this.onUse});
  final WebTabState state;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l = AppLocalizations.of(context);
    final asking = state == WebTabState.asking;
    return Scaffold(
      backgroundColor: p.paper0,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.webTabTitle,
                      style: TextStyle(
                          fontSize: 22,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: p.ink0)),
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      switch (state) {
                        WebTabState.elsewhere => l.webTabBody,
                        WebTabState.asking => l.webTabSaving,
                        WebTabState.refused => l.webTabRefused,
                      },
                      style:
                          TextStyle(fontSize: 15, height: 1.45, color: p.ink1),
                    ),
                  ),
                  const SizedBox(height: 22),
                  HwButton(
                    label: l.webTabUse,
                    style: HwButtonStyle.primary,
                    onPressed: asking ? null : onUse,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
