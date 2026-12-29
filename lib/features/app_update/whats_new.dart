import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/platform/io.dart';
import 'package:abelnotes/features/app_update/update_card.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

/// The last version with something to tell and what it brought. A release
/// with fixes only leaves both alone. See README.md here.
abstract final class WhatsNew {
  static const version = '0.40.2';

  static List<String> points(AppLocalizations l10n) => [
        l10n.whatsNewLatex(l10n.csExportAsLatex),
        l10n.whatsNewSmooth,
        // Android had its own windows before this version.
        if (!kIsWeb && Platform.isLinux)
          l10n.whatsNewWindows(l10n.winOpenNewWindow),
      ];

  static UpdateCard card(BuildContext context, VoidCallback close,
      {VoidCallback? support}) {
    final l10n = AppLocalizations.of(context);
    return UpdateCard(
      text: l10n.whatsNewTitle(version),
      points: points(l10n),
      primary: UpdateAction(
          MaterialLocalizations.of(context).okButtonLabel, close),
      aside: support == null ? null : UpdateAction(l10n.supportTitle, support),
    );
  }

  /// The same card on request, from Settings.
  static Future<void> show(BuildContext context) => showDialog<void>(
        context: context,
        builder: (context) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: UpdatePaper(
                card(context, () => Navigator.of(context).pop())),
          ),
        ),
      );
}

/// Shows [WhatsNew] once at the bottom of the library after an update, never
/// on a new install.
class WhatsNewNotice extends StatefulWidget {
  const WhatsNewNotice({super.key, this.onSupport, required this.child});

  /// Opens the page about supporting the app; null hides the link.
  final void Function(BuildContext context)? onSupport;
  final Widget child;

  /// The card had that link in this session: nothing else asks.
  static bool askedSupport = false;

  static const seenKey = 'whats_new_seen';

  /// Written by every version since the first: this is not a new install.
  static const _usedKeys = ['local_mode', 'nc_server_url', 'app_settings_v1'];

  @override
  State<WhatsNewNotice> createState() => _WhatsNewNoticeState();
}

class _WhatsNewNoticeState extends State<WhatsNewNotice> {
  bool _open = false;
  bool _marked = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(WhatsNewNotice.seenKey) == WhatsNew.version) return;
    if (!WhatsNewNotice._usedKeys.any(prefs.containsKey)) return _mark();
    if (mounted) setState(() => _open = true);
  }

  Future<void> _mark() async {
    _marked = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(WhatsNewNotice.seenKey, WhatsNew.version);
  }

  @override
  Widget build(BuildContext context) {
    // An update card above goes first; this one waits for it to close.
    final out = _open && !UpdateCardHost.cardAbove(context);
    // Seen only when the library is really in front.
    if (out && !_marked && (ModalRoute.isCurrentOf(context) ?? true)) {
      unawaited(_mark());
    }
    final onSupport = widget.onSupport;
    if (out && onSupport != null) WhatsNewNotice.askedSupport = true;
    return UpdateCardHost(
      card: out
          ? WhatsNew.card(context, () => setState(() => _open = false),
              support: onSupport == null ? null : () => onSupport(context))
          : null,
      child: widget.child,
    );
  }
}
