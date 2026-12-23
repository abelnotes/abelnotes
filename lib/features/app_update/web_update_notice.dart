import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/platform/web_update.dart';
import 'package:abelnotes/core/providers/cross_notebook_clipboard_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/features/app_update/update_card.dart';
import 'package:abelnotes/features/pages_tray/application/pages_tray_provider.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/services/notebook_opener.dart';

/// Moves the web app to its new build at a moment that loses nothing. See
/// README.md here.
class WebUpdateNotice extends ConsumerStatefulWidget {
  const WebUpdateNotice(
      {super.key, this.update, this.appBusy, required this.child});

  /// Both replaced in tests.
  final WebUpdate? update;
  final bool Function()? appBusy;
  final Widget child;

  static const quiet = Duration(seconds: 4);
  static const patience = Duration(minutes: 1);

  @override
  ConsumerState<WebUpdateNotice> createState() => _WebUpdateNoticeState();
}

class _WebUpdateNoticeState extends ConsumerState<WebUpdateNotice> {
  late final WebUpdate? _update = widget.update ?? platformWebUpdate();
  Timer? _timer;
  int _untouched = 0;
  int _waited = 0;
  bool _card = false;
  bool _later = false;
  bool _reloading = false;

  @override
  void initState() {
    super.initState();
    _update?.watch(() {
      if (mounted) {
        _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _home => ModalRoute.of(context)?.isCurrent ?? true;

  /// Work a reload would cut short.
  bool get _working => widget.appBusy?.call() ?? _appBusy();

  bool _appBusy() =>
      notebookInUse ||
      ref.read(notebookListProvider.notifier).isSyncing.value ||
      ref.read(e2eControllerProvider).progress.value != null ||
      ref.read(pagesTrayProvider).busy;

  /// Things held in memory only: the user may reload, the app may not.
  bool get _holding =>
      ref.read(crossNotebookClipboardProvider) != null ||
      ref.read(pagesTrayProvider).tray != null ||
      FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<EditableText>() !=
          null;

  void _tick() {
    final update = _update!;
    _untouched++;
    if (!_home || update.storageFailed) {
      _waited = 0;
      if (_card) setState(() => _card = _reloading = false);
      return;
    }
    _waited++;
    final safe = !_working && update.settledFor(WebUpdateNotice.quiet);
    if (_reloading) {
      if (safe) _reload();
      return;
    }
    if (safe &&
        !_later &&
        !_card &&
        !_holding &&
        update.mayReloadAlone &&
        _untouched >= WebUpdateNotice.quiet.inSeconds) {
      _reload();
    } else if (!_card &&
        !_later &&
        _waited >= WebUpdateNotice.patience.inSeconds) {
      setState(() => _card = true);
    }
  }

  void _reload() {
    _timer?.cancel();
    _update!.reload();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _untouched = 0,
      onPointerSignal: (_) => _untouched = 0,
      child: UpdateCardHost(
        card: !_card
            ? null
            : _reloading
                ? UpdateCard(text: l10n.updateNoticeRunning, writing: true)
                : UpdateCard(
                    text: l10n.updateNoticeReady,
                    secondary: UpdateAction(
                        l10n.updateNoticeLater,
                        () => setState(() {
                              _card = false;
                              _later = true;
                            })),
                    // Waits for what is being saved, then reloads.
                    primary: UpdateAction(l10n.webUpdateReload,
                        () => setState(() => _reloading = true)),
                  ),
        child: widget.child,
      ),
    );
  }
}
