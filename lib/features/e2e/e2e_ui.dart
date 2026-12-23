import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/vault/vault_keeper.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

/// Settings › Sync block: state of end-to-end encryption and its actions.
/// Design: lib/core/e2e/README.md.
class E2eSettingsBlock extends ConsumerWidget {
  const E2eSettingsBlock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(backendStoreProvider) == null) return const SizedBox.shrink();
    final c = ref.watch(e2eControllerProvider);
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final st = c.value;

    return ValueListenableBuilder<(int, int, double)?>(
      valueListenable: c.progress,
      builder: (context, prog, _) {
        final String desc;
        final actions = <Widget>[];
        switch (st.mode) {
          case _ when prog != null && st.mode != E2eMode.unlocked:
            // Enable confirmed, key file not written yet.
            desc = l10n.e2ePendingDesc;
          case E2eMode.checking:
            desc = l10n.e2eCheckingDesc;
          case E2eMode.off:
            desc = l10n.e2eOffDesc;
            actions.add(HwButton(
                label: l10n.e2eTurnOn,
                style: HwButtonStyle.primary,
                onPressed: () => showE2eEnableFlow(context, ref)));
          case E2eMode.locked when st.missing:
            desc = l10n.e2eMissingDesc;
            actions.add(HwButton(
                label: l10n.e2eMissingGo,
                style: HwButtonStyle.ghost,
                color: HwTheme.syncConflict,
                onPressed: () => _acceptMissing(context, ref)));
          case E2eMode.locked:
            desc = switch (st.state) {
              E2eState.migrating => l10n.e2eElsewhereMigratingDesc,
              E2eState.disabling => l10n.e2eElsewhereDisablingDesc,
              _ => l10n.e2eLockedDesc,
            };
            actions.add(HwButton(
                label: l10n.e2eUnlock,
                style: HwButtonStyle.primary,
                onPressed: () => showE2eUnlockDialog(context, ref)));
          case E2eMode.unlocked:
            if (prog != null && prog.$2 == 0) {
              desc = st.state == E2eState.on || st.state == E2eState.disabling
                  ? l10n.e2eDisablingPendingDesc
                  : l10n.e2ePendingDesc;
            } else if (prog != null) {
              desc = st.state == E2eState.disabling
                  ? l10n.e2eDisablingDesc(prog.$1, prog.$2)
                  : l10n.e2eMigratingDesc(prog.$1, prog.$2);
            } else if (st.state != E2eState.on) {
              desc = l10n.e2ePassWaiting;
            } else {
              desc = l10n.e2eOnDesc;
            }
            if (prog == null && st.state == E2eState.on) {
              actions
                ..add(HwButton(
                    label: l10n.e2eChangePassphrase,
                    style: HwButtonStyle.solid,
                    onPressed: () => _changePassphrase(context, ref)))
                ..add(HwButton(
                    label: l10n.e2eNewRecovery,
                    style: HwButtonStyle.solid,
                    onPressed: () => _newRecovery(context, ref)))
                ..add(HwButton(
                    label: l10n.e2eForget,
                    style: HwButtonStyle.ghost,
                    onPressed: () => _forget(context, ref)))
                ..add(HwButton(
                    label: l10n.e2eTurnOff,
                    style: HwButtonStyle.ghost,
                    color: HwTheme.syncConflict,
                    onPressed: () => _turnOff(context, ref)));
            }
        }
        return Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.paper0,
            border: Border.all(color: p.paper3),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                HwIcon('lock', size: 16, color: p.ink1),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(l10n.e2eTitle,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.ink0)),
                ),
              ]),
              const SizedBox(height: 6),
              Text(desc,
                  style: TextStyle(fontSize: 12, color: p.ink2, height: 1.5)),
              if (prog != null) ...[
                const SizedBox(height: 10),
                _PassBar(prog),
                const SizedBox(height: 8),
                Text(l10n.e2ePassHint,
                    style: TextStyle(fontSize: 12, color: p.ink2, height: 1.5)),
              ],
              if (st.mode == E2eMode.unlocked && st.state == E2eState.on)
                const _VaultLine(),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: actions),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _changePassphrase(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final pass = await _askNewPassphrase(context, l10n.e2eNewPassphraseTitle);
    if (pass == null || !context.mounted) return;
    await _busy(context,
        () => ref.read(e2eControllerProvider).changePassphrase(pass));
  }

  Future<void> _newRecovery(BuildContext context, WidgetRef ref) async {
    String? recovery;
    await _busy(context, () async {
      recovery = await ref.read(e2eControllerProvider).newRecoveryKey();
    });
    if (recovery == null || !context.mounted) return;
    await _showRecovery(context, recovery!, confirm: false);
  }

  Future<void> _forget(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final c = ref.read(e2eControllerProvider);
    if (!await _confirm(context, l10n.e2eForgetTitle, l10n.e2eForgetBody,
        l10n.e2eForget)) {
      return;
    }
    await c.forgetKeyOnThisDevice();
  }

  Future<void> _turnOff(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    if (!await _confirm(context, l10n.e2eTurnOffTitle, l10n.e2eTurnOffBody,
        l10n.e2eTurnOff)) {
      return;
    }
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(e2eControllerProvider).disable();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.e2eFailed('$e'))));
    }
  }
}

Future<void> _acceptMissing(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final library = ref.read(notebookListProvider.notifier);
  if (await _confirm(context, l10n.e2eMissingGo, l10n.e2eMissingBody,
      l10n.e2eMissingGo)) {
    await library.syncWithoutEncryption();
  }
}

/// Whether the notes kept on this device are encrypted too.
class _VaultLine extends StatelessWidget {
  const _VaultLine();

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<VaultStatus>(
      valueListenable: VaultKeeper.instance,
      builder: (context, s, _) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
            switch (s.mode) {
              _ when kIsWeb => l10n.vaultWeb,
              VaultMode.sealed => l10n.vaultOn,
              VaultMode.working when s.total > 0 =>
                l10n.vaultWorking(s.done, s.total),
              VaultMode.working => l10n.vaultPending,
              _ => l10n.vaultNoKeyring,
            },
            style: TextStyle(fontSize: 12, color: p.ink2, height: 1.5)),
      ),
    );
  }
}

/// How far a pass is, by bytes; still looking at the library when total is 0.
class _PassBar extends StatelessWidget {
  const _PassBar(this.progress);
  final (int, int, double) progress;

  @override
  Widget build(BuildContext context) {
    final (_, total, share) = progress;
    final p = HwThemeScope.of(context);
    return Row(children: [
      Expanded(
          child: LinearProgressIndicator(value: total == 0 ? null : share)),
      if (total > 0) ...[
        const SizedBox(width: 10),
        // Rounded down: 100% only when it is.
        Text(
            NumberFormat.percentPattern(AppLocalizations.of(context).localeName)
                .format((share * 100).floor() / 100),
            style: TextStyle(fontSize: 12, color: p.ink2)),
      ],
    ]);
  }
}

/// Library banner while this device has no key for an encrypted library,
/// or while this or another device rewrites it (sync paused).
class E2eLockedNotice extends ConsumerWidget {
  const E2eLockedNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(backendStoreProvider) == null) return const SizedBox.shrink();
    final c = ref.watch(e2eControllerProvider);
    final mode = c.value.mode;
    final state = c.value.state;
    if (mode != E2eMode.locked &&
        !(mode == E2eMode.unlocked && state != E2eState.on)) {
      return const _TrashNote();
    }
    final l10n = AppLocalizations.of(context);
    final missing = c.value.missing;
    final paused = switch (state) {
      _ when missing => l10n.e2eMissingDesc,
      E2eState.migrating => l10n.e2eElsewhereMigratingDesc,
      E2eState.disabling => l10n.e2eElsewhereDisablingDesc,
      _ => null,
    };
    final p = HwThemeScope.of(context);
    if (mode == E2eMode.locked) {
      return _banner(context, ref, p, l10n, paused, missing);
    }
    // Unlocked: the pass runs here.
    return ValueListenableBuilder<(int, int, double)?>(
      valueListenable: c.progress,
      builder: (context, prog, _) => Container(
        width: double.infinity,
        color: p.paper2,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            HwIcon('lock', size: 14, color: p.ink2),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  switch (prog) {
                    null => l10n.e2ePassWaiting,
                    (_, 0, _) => state == E2eState.disabling
                        ? l10n.e2eDisablingPendingDesc
                        : l10n.e2ePendingDesc,
                    (final done, final total, _) => state == E2eState.disabling
                        ? l10n.e2eDisablingDesc(done, total)
                        : l10n.e2eMigratingDesc(done, total),
                  },
                  style: TextStyle(fontSize: 13, color: p.ink1)),
            ),
          ]),
          if (prog != null) ...[
            const SizedBox(height: 8),
            _PassBar(prog),
            const SizedBox(height: 6),
            Text(l10n.e2ePassHint,
                style: TextStyle(fontSize: 12, color: p.ink2, height: 1.4)),
          ],
        ]),
      ),
    );
  }

  Widget _banner(BuildContext context, WidgetRef ref, HwPalette p,
      AppLocalizations l10n, String? paused, bool missing) {
    return Container(
      width: double.infinity,
      color: p.paper2,
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
      child: Row(children: [
        HwIcon('lock', size: 14, color: p.ink2),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(paused ?? l10n.e2eLockedBanner,
                  style: TextStyle(fontSize: 13, color: p.ink1)),
              // Long text and a long label: side by side they don't fit a phone.
              if (missing) ...[
                const SizedBox(height: 8),
                HwButton(
                    label: l10n.e2eMissingGo,
                    style: HwButtonStyle.solid,
                    dense: true,
                    onPressed: () => _acceptMissing(context, ref)),
              ],
            ],
          ),
        ),
        if (paused == null) ...[
          const SizedBox(width: 8),
          HwButton(
              label: l10n.e2eUnlock,
              style: HwButtonStyle.primary,
              dense: true,
              onPressed: () => showE2eUnlockDialog(context, ref)),
        ],
      ]),
    );
  }
}

/// The last step is the user's: the server's trash still holds the readable
/// originals.
class _TrashNote extends ConsumerWidget {
  const _TrashNote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(e2eControllerProvider);
    final l10n = AppLocalizations.of(context);
    final p = HwThemeScope.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: c.trashNote,
      builder: (context, on, _) => !on
          ? const SizedBox.shrink()
          : Container(
              width: double.infinity,
              color: p.paper2,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    HwIcon('lock', size: 14, color: p.ink2),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(l10n.e2eTrashTitle,
                          style: TextStyle(fontSize: 13, color: p.ink1)),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Text(l10n.e2eTrashBody,
                      style:
                          TextStyle(fontSize: 12, color: p.ink2, height: 1.4)),
                  const SizedBox(height: 8),
                  HwButton(
                      label: l10n.e2eTrashDone,
                      style: HwButtonStyle.solid,
                      dense: true,
                      onPressed: c.dismissTrashNote),
                ],
              ),
            ),
    );
  }
}

/// Intro, passphrase, recovery key (typed back), then the first pass.
Future<void> showE2eEnableFlow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  if (!await _confirm(
      context, l10n.e2eIntroTitle, l10n.e2eIntroBody, l10n.e2eContinue)) {
    return;
  }
  if (!context.mounted) return;
  final pass = await _askNewPassphrase(context, l10n.e2ePassphraseTitle);
  if (pass == null || !context.mounted) return;
  final c = ref.read(e2eControllerProvider);
  final list = ref.read(notebookListProvider.notifier);
  E2ePrepared? made;
  await _busy(context, () async => made = await c.prepare(pass));
  if (made == null || !context.mounted) return;
  if (!await _showRecovery(context, made!.recovery, confirm: true)) return;
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await c.commitEnable(made!);
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.e2eFailed('$e'))));
    return;
  }
  try {
    final r = await c.migrate();
    if (r.complete) list.syncNow();
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.e2eFailed('$e'))));
  }
}

/// Passphrase, or recovery key, for a library encrypted elsewhere.
Future<void> showE2eUnlockDialog(BuildContext context, WidgetRef ref) async {
  final list = ref.read(notebookListProvider.notifier);
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => const _UnlockDialog(),
  );
  if (ok == true) list.syncNow();
}

class _UnlockDialog extends ConsumerStatefulWidget {
  const _UnlockDialog();
  @override
  ConsumerState<_UnlockDialog> createState() => _UnlockDialogState();
}

class _UnlockDialogState extends ConsumerState<_UnlockDialog> {
  final _text = TextEditingController();
  bool _recovery = false;
  bool _working = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _working = true;
      _error = null;
    });
    final c = ref.read(e2eControllerProvider);
    try {
      if (_recovery) {
        await c.unlockWithRecovery(_text.text);
      } else {
        await c.unlockWithPassphrase(_text.text);
      }
      if (mounted) Navigator.pop(context, true);
    } on E2eKeyException catch (e) {
      if (mounted) setState(() => _error = e.wrongSecret ? l10n.e2eWrongSecret : l10n.e2eFailed(e.message));
    } catch (e) {
      if (mounted) setState(() => _error = l10n.e2eFailed('$e'));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.e2eUnlockTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.e2eUnlockBody),
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              autofocus: true,
              obscureText: !_recovery,
              enabled: !_working,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText:
                    _recovery ? l10n.e2eRecoveryKey : l10n.e2ePassphrase,
                errorText: _error,
                errorMaxLines: 3,
              ),
              onSubmitted: (_) => _working ? null : _submit(),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _working
                  ? null
                  : () => setState(() {
                        _recovery = !_recovery;
                        _text.clear();
                        _error = null;
                      }),
              child: Text(
                  _recovery ? l10n.e2eUsePassphrase : l10n.e2eUseRecovery),
            ),
            if (_working) const LinearProgressIndicator(),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _working ? null : () => Navigator.pop(context, false),
            child: Text(l10n.setCancel)),
        TextButton(
            onPressed: _working ? null : _submit, child: Text(l10n.e2eUnlock)),
      ],
    );
  }
}

Future<String?> _askNewPassphrase(BuildContext context, String title) =>
    showDialog<String>(
        context: context, builder: (_) => _NewPassphraseDialog(title));

class _NewPassphraseDialog extends StatefulWidget {
  const _NewPassphraseDialog(this.title);
  final String title;
  @override
  State<_NewPassphraseDialog> createState() => _NewPassphraseDialogState();
}

class _NewPassphraseDialogState extends State<_NewPassphraseDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final a = _a.text.trim();
    if (a.runes.length < E2eKeyFile.minPassphraseLength) {
      setState(() => _error = l10n.e2ePassphraseShort);
    } else if (a != _b.text.trim()) {
      setState(() => _error = l10n.e2ePassphraseMismatch);
    } else {
      Navigator.pop(context, a);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.e2ePassphraseHint),
            const SizedBox(height: 16),
            TextField(
              controller: _a,
              autofocus: true,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: l10n.e2ePassphrase),
            ),
            TextField(
              controller: _b,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                  labelText: l10n.e2ePassphraseRepeat,
                  errorText: _error,
                  errorMaxLines: 2),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.setCancel)),
        TextButton(onPressed: _submit, child: Text(l10n.e2eContinue)),
      ],
    );
  }
}

/// Shows [recovery]; with [confirm] the user types its last 4 characters.
Future<bool> _showRecovery(BuildContext context, String recovery,
        {required bool confirm}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RecoveryDialog(recovery, confirm: confirm),
    ) ==
    true;

class _RecoveryDialog extends StatefulWidget {
  const _RecoveryDialog(this.recovery, {required this.confirm});
  final String recovery;
  final bool confirm;
  @override
  State<_RecoveryDialog> createState() => _RecoveryDialogState();
}

class _RecoveryDialogState extends State<_RecoveryDialog> {
  final _check = TextEditingController();
  bool _copied = false;
  String? _error;

  @override
  void dispose() {
    _check.dispose();
    super.dispose();
  }

  void _submit() {
    if (!widget.confirm) {
      Navigator.pop(context, true);
      return;
    }
    final tail = widget.recovery.replaceAll('-', '');
    final typed = _check.text.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');
    if (typed == tail.substring(tail.length - 4)) {
      Navigator.pop(context, true);
    } else {
      setState(
          () => _error = AppLocalizations.of(context).e2eRecoveryWrong);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = HwThemeScope.of(context);
    return AlertDialog(
      title: Text(l10n.e2eRecoveryTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.e2eRecoveryBody),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.paper2,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(widget.recovery,
                  style: TextStyle(
                      fontFamily: HwTheme.fontMono,
                      fontSize: 15,
                      height: 1.5,
                      color: p.ink0)),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              icon: Icon(_copied ? Icons.check : Icons.copy, size: 16),
              label: Text(_copied ? l10n.e2eCopied : l10n.e2eCopy),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: widget.recovery));
                if (mounted) setState(() => _copied = true);
              },
            ),
            if (widget.confirm) ...[
              const SizedBox(height: 8),
              // Above the field: as its label it is cut on a phone.
              Text(l10n.e2eRecoveryConfirm),
              const SizedBox(height: 8),
              TextField(
                controller: _check,
                autocorrect: false,
                enableSuggestions: false,
                maxLength: 4,
                decoration: InputDecoration(
                    errorText: _error,
                    errorMaxLines: 2),
                onSubmitted: (_) => _submit(),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (widget.confirm)
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.setCancel)),
        TextButton(
            onPressed: _submit,
            child: Text(widget.confirm ? l10n.e2eStart : l10n.e2eDone)),
      ],
    );
  }
}

Future<bool> _confirm(
        BuildContext context, String title, String body, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(AppLocalizations.of(dCtx).setCancel)),
          TextButton(
              onPressed: () => Navigator.pop(dCtx, true), child: Text(yes)),
        ],
      ),
    ) ==
    true;

/// Runs [work] behind a modal spinner (key derivation takes seconds).
Future<void> _busy(BuildContext context, Future<void> Function() work) async {
  final nav = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  try {
    await work();
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.e2eFailed('$e'))));
  } finally {
    nav.pop();
  }
}
