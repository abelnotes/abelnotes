import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:abelnotes/core/platform/io.dart' as io;
import 'package:abelnotes/features/app_update/update_card.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

/// A small card on the home screen when Flatpak has a newer AbelNotes. See
/// README.md here.
class FlatpakUpdateNotice extends StatefulWidget {
  const FlatpakUpdateNotice({super.key, this.enabled, required this.child});

  /// Defaults to Linux; the runner stays silent outside Flatpak.
  final bool? enabled;
  final Widget child;

  static const channel = MethodChannel('abelnotes/flatpak_update');

  @override
  State<FlatpakUpdateNotice> createState() => _FlatpakUpdateNoticeState();
}

class _FlatpakUpdateNoticeState extends State<FlatpakUpdateNotice> {
  static const _channel = FlatpakUpdateNotice.channel;
  late final bool _enabled =
      widget.enabled ?? (!kIsWeb && io.Platform.isLinux);

  String? _state;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    if (!_enabled) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'state' || !mounted) return;
      final state = call.arguments as String;
      // The portal repeats "available" at every check.
      if (state == 'available' && _state != null) return;
      setState(() => _state = state);
    });
    unawaited(_call('watch'));
  }

  Future<void> _call(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // Widget tests and runners without the channel.
    }
  }

  @override
  void dispose() {
    if (_enabled) _channel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _dismissed ? null : _state;
    final l10n = AppLocalizations.of(context);
    void dismiss() => setState(() => _dismissed = true);
    final ok = UpdateAction(
        MaterialLocalizations.of(context).okButtonLabel, dismiss);
    return UpdateCardHost(
      card: switch (state) {
        null => null,
        'available' => UpdateCard(
            text: l10n.updateNoticeReady,
            secondary: UpdateAction(l10n.updateNoticeLater, dismiss),
            primary: UpdateAction(
                l10n.updateGateButton, () => unawaited(_call('install'))),
          ),
        'running' => UpdateCard(text: l10n.updateNoticeRunning, writing: true),
        'installed' =>
          UpdateCard(text: l10n.flatpakUpdateInstalled, secondary: ok),
        _ => UpdateCard(
            text: l10n.flatpakUpdateFailed, line: false, secondary: ok),
      },
      child: widget.child,
    );
  }
}
