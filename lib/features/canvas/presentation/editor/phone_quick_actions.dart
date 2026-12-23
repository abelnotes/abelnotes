// The row on top of the phone's More sheet: what the phone's top bar leaves
// out. Redo and the finger switch keep the sheet open, so they can be tapped
// again; the others close it.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_top_bar.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_glass.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

class PhoneQuickActions extends ConsumerWidget {
  const PhoneQuickActions({
    super.key,
    required this.onFind,
    required this.onPickTool,
  });

  final VoidCallback onFind;
  final ValueChanged<CanvasTool> onPickTool;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(canvasProvider.notifier);
    final canRedo = ref.watch(canvasProvider.select((s) =>
        s != null &&
        s.document.pages.isNotEmpty &&
        s.redoStack.any((e) => e.pageFileName == s.currentPageFileName)));
    // On Hand a finger pans whatever the setting says.
    final onHand = ref.watch(
        canvasProvider.select((s) => s?.shownTool == CanvasTool.pan));
    final fingerWrites =
        !onHand && !ref.watch(appSettingsProvider.select((s) => s.fingerPans));
    void close() => Navigator.of(context).pop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _QuickAction(
            icon: 'redo',
            label: l10n.chromeRedo,
            onTap: canRedo ? notifier.redo : null,
          ),
          _QuickAction(
            icon: 'plus',
            label: l10n.chromePageShort,
            semanticLabel: l10n.chromeAddPage,
            onTap: () {
              close();
              notifier.addPage();
            },
          ),
          _QuickAction(
            icon: 'search',
            label: l10n.findShort,
            onTap: () {
              close();
              onFind();
            },
          ),
          _QuickAction(
            icon: 'pen',
            label: l10n.csFingerWrites,
            selected: fingerWrites,
            onTap: () => setFingerWrites(ref, !fingerWrites,
                onHand: onHand, onPickTool: onPickTool),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.semanticLabel,
    this.selected,
  });

  final String icon;
  final String label;

  /// Read aloud instead of a shortened [label].
  final String? semanticLabel;
  final VoidCallback? onTap;

  /// Non-null for a switch.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final on = selected ?? false;
    final color = onTap == null ? p.ink3 : (on ? p.accentDeep : p.ink1);
    return Expanded(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        toggled: selected,
        label: semanticLabel ?? label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: HwPressable(
            pressedScale: 0.95,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                children: [
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: on ? p.accentSoft : p.paper2,
                      borderRadius: BorderRadius.circular(HwTheme.rMd),
                    ),
                    child: Center(child: HwIcon(icon, size: 20, color: color)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, height: 1.2, color: color),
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
