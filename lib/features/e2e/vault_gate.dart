import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/vault/vault_keeper.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

/// Gets the key of this device's files, asking with a screen of its own when
/// the system's keyring does not give it. Returns once the stores may open.
Future<void> openVault(String base, List<String> ownDirs) async {
  final keeper = VaultKeeper.instance;
  if (await keeper.start(base)) return;
  final open = Completer<void>();
  runApp(VaultGate(
      keeper: keeper, base: base, ownDirs: ownDirs, onOpen: open.complete));
  await open.future;
}

/// Shown instead of the app while the notes here cannot be decrypted.
class VaultGate extends StatelessWidget {
  const VaultGate({
    super.key,
    required this.keeper,
    required this.base,
    required this.ownDirs,
    required this.onOpen,
  });

  final VaultKeeper keeper;
  final String base;
  final List<String> ownDirs;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final variant = resolveThemeVariant(ThemeMode.system, null,
        MediaQuery.platformBrightnessOf(context));
    return MaterialApp(
      title: 'AbelNotes',
      debugShowCheckedModeBanner: false,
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
        child: AnnotatedRegion(
          value: systemBarsFor(hwPaletteFor(variant)),
          child: _GateBody(this),
        ),
      ),
    );
  }
}

class _GateBody extends StatefulWidget {
  const _GateBody(this.gate);
  final VaultGate gate;
  @override
  State<_GateBody> createState() => _GateBodyState();
}

class _GateBodyState extends State<_GateBody> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  bool _recovery = false, _working = false;
  String? _error;

  VaultKeeper get _keeper => widget.gate.keeper;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Runs [work]; the app goes on when it says the files can be opened.
  Future<void> _try(Future<bool> Function() work) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _working = true;
      _error = null;
    });
    String? error;
    try {
      if (await work()) return widget.gate.onOpen();
      error = l10n.vaultStillLocked;
    } on E2eKeyException catch (e) {
      error = e.wrongSecret ? l10n.e2eWrongSecret : l10n.e2eFailed(e.message);
    } catch (e) {
      error = l10n.e2eFailed('$e');
    }
    if (mounted) {
      setState(() {
        _working = false;
        _error = error;
      });
      _text.selection =
          TextSelection(baseOffset: 0, extentOffset: _text.text.length);
      // Disabled while working, so it lost the focus.
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _focus.requestFocus());
    }
  }

  void _unlock() => _try(() async {
        await _keeper.unlock(_text.text, recovery: _recovery);
        return true;
      });

  Future<void> _setAside() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.vaultSetAside),
        content: Text(l10n.vaultSetAsideBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(l10n.setCancel)),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(l10n.vaultSetAside)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _try(() async {
      await _keeper.setAside(widget.gate.ownDirs);
      return true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = HwThemeScope.of(context);
    final ask = _keeper.canUnlock;
    return Scaffold(
      backgroundColor: p.paper0,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HwIcon('lock', size: 28, color: p.ink1),
                  const SizedBox(height: 16),
                  Text(l10n.vaultLockedTitle,
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: p.ink0)),
                  const SizedBox(height: 8),
                  Text(ask ? l10n.vaultLockedBody : l10n.vaultLockedNoCard,
                      style:
                          TextStyle(fontSize: 14, color: p.ink1, height: 1.5)),
                  if (ask) ...[
                    const SizedBox(height: 20),
                    TextField(
                      controller: _text,
                      focusNode: _focus,
                      obscureText: !_recovery,
                      enabled: !_working,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                          labelText: _recovery
                              ? l10n.e2eRecoveryKey
                              : l10n.e2ePassphrase),
                      onSubmitted: (_) => _working ? null : _unlock(),
                    ),
                    TextButton(
                      onPressed: _working
                          ? null
                          : () => setState(() {
                                _recovery = !_recovery;
                                _text.clear();
                                _error = null;
                              }),
                      child: Text(_recovery
                          ? l10n.e2eUsePassphrase
                          : l10n.e2eUseRecovery),
                    ),
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(_error!,
                          style: const TextStyle(
                              fontSize: 13, color: HwTheme.syncConflict)),
                    ),
                  const SizedBox(height: 12),
                  if (_working) const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    if (ask)
                      FilledButton(
                          onPressed: _working ? null : _unlock,
                          child: Text(l10n.e2eUnlock)),
                    OutlinedButton(
                        onPressed: _working
                            ? null
                            : () => _try(() => _keeper.start(widget.gate.base)),
                        child: Text(l10n.vaultRetry)),
                    TextButton(
                        onPressed: _working ? null : _setAside,
                        child: Text(l10n.vaultSetAside)),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
