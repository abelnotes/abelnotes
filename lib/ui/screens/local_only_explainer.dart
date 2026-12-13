import 'package:flutter/material.dart';

import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/screens/settings_screen.dart';

/// Tap on the "kept on this device" badge: what it means, and with no cloud
/// connected, the way to one.
void explainLocalOnly(BuildContext context, {required bool serverless}) {
  final l10n = AppLocalizations.of(context);
  final navigator = Navigator.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(
          serverless ? l10n.syncLocalOnlyExplain : l10n.syncKeptLocalExplain),
      persist: false,
      duration: const Duration(seconds: 6),
      action: serverless
          ? SnackBarAction(
              label: l10n.setSettingsTitle,
              onPressed: () => navigator.push(MaterialPageRoute(
                  builder: (_) => const SettingsScreenV2())),
            )
          : null,
    ));
}
