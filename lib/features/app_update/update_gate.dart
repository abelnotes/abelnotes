import 'dart:async';

import 'package:flutter/material.dart';

import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/features/app_update/ink_line.dart';
import 'package:abelnotes/features/app_update/update_source.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

/// Covers the home screen with "Update to continue" while a critical update
/// is waiting. See README.md here.
class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, this.source, required this.child});

  /// Replaces [UpdateSource.app] in tests.
  final UpdateSource? source;
  final Widget child;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  static const _checkTimeout = Duration(seconds: 10);

  late final UpdateSource? _source = widget.source ?? UpdateSource.app;
  bool _blocked = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_source == null) return;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) unawaited(_check());
  }

  /// No answer (offline, no Play Store, slow) always means open.
  Future<void> _check() async {
    var blocked = false;
    try {
      blocked =
          await _source!.criticalUpdateReady().timeout(_checkTimeout);
    } catch (e) {
      unawaited(CrashLogger.append('[Update] check failed: $e'));
    }
    if (mounted && blocked != _blocked) setState(() => _blocked = blocked);
  }

  Future<void> _update() async {
    setState(() => _busy = true);
    try {
      await _source!.update();
    } catch (e) {
      unawaited(CrashLogger.append('[Update] update failed: $e'));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    // The child stays mounted, so saves and sync in progress still finish.
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: _blocked,
          child: ExcludeFocus(
            excluding: _blocked,
            child: AbsorbPointer(absorbing: _blocked, child: widget.child),
          ),
        ),
        if (_blocked) _UpdateScreen(onUpdate: _busy ? null : _update),
      ],
    );
  }
}

class _UpdateScreen extends StatelessWidget {
  const _UpdateScreen({required this.onUpdate});

  final VoidCallback? onUpdate;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return Material(
      color: p.paper0,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/branding/logo.png', width: 72, height: 72),
                  const SizedBox(height: 28),
                  Text(
                    l10n.updateGateTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: p.ink0),
                  ),
                  const SizedBox(height: 4),
                  const InkLine(width: 200),
                  const SizedBox(height: 14),
                  Text(
                    l10n.updateGateBody,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, height: 1.45, color: p.ink1),
                  ),
                  const SizedBox(height: 28),
                  HwButton(
                    label: l10n.updateGateButton,
                    style: HwButtonStyle.primary,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 28, vertical: 14),
                    onPressed: onUpdate,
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
