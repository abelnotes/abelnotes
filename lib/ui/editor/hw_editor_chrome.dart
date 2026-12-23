import 'package:abelnotes/core/platform/io.dart' as io;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/primitives/hw_glass.dart';
import 'package:abelnotes/ui/primitives/hw_motion_widgets.dart';
import 'package:abelnotes/ui/primitives/sync_badge.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

part 'hw_editor_chrome_parts/dock.dart';
part 'hw_editor_chrome_parts/tool_popup.dart';
part 'hw_editor_chrome_parts/page_strip.dart';

/// Top bar for the editor: Library back button, notebook title (with cover
/// chip + sync badge), undo/redo, page indicator, symbols, export, more.
class HwEditorTopBar extends StatelessWidget {
  final String notebookTitle;
  final Color coverColor;
  final int currentPage;
  final int totalPages;
  final bool dirty;
  final bool canUndo;
  final bool canRedo;
  final HwSyncState syncState;

  /// Tap on the sync badge (explains a notebook kept on this device).
  final VoidCallback? onSyncTap;
  final VoidCallback? onBack;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final VoidCallback? onPagesTap;
  final VoidCallback? onAddPage;
  /// Import an image or PDF onto the page (export lives in More).
  final VoidCallback? onImportFileTap;
  final VoidCallback? onMoreTap;
  /// Phone only: paste, file, scan, text, symbols (tablets have Import).
  final VoidCallback? onInsertTap;
  /// Find in notebook; on compact widths it lives in More instead.
  final VoidCallback? onFindTap;
  /// Mouse mode: true = mouse draws like a pen; false = mouse selects.
  /// Desktop/web only — mutually exclusive with [onSetTouchDraws] below.
  final bool mouseDraws;
  final VoidCallback? onToggleMouseMode;
  /// Touch mode on phone/tablet: true = finger draws like a pen; false =
  /// finger pans/navigates (stylus still draws either way). Mutually
  /// exclusive with [onToggleMouseMode] — only one of the two toggles is
  /// ever wired up by the caller, matching the current platform.
  final bool touchDraws;
  final ValueChanged<bool>? onSetTouchDraws;
  /// Show the page-count indicator + "all pages" button. False for the
  /// infinite scratch canvas, which has no A4 pages to navigate.
  final bool showPages;
  /// Tools docked into the bar ([DockPosition.bar]), shown in its middle.
  final Widget? center;

  /// Phone: only back, title, sync, undo, pages and More; the rest is in the
  /// More sheet.
  final bool phone;

  const HwEditorTopBar({
    super.key,
    this.phone = false,
    required this.notebookTitle,
    required this.coverColor,
    required this.currentPage,
    required this.totalPages,
    required this.dirty,
    required this.canUndo,
    required this.canRedo,
    required this.syncState,
    this.onSyncTap,
    this.onBack,
    this.onUndo,
    this.onRedo,
    this.onPagesTap,
    this.onAddPage,
    this.onImportFileTap,
    this.onMoreTap,
    this.onInsertTap,
    this.onFindTap,
    this.showPages = true,
    this.mouseDraws = false,
    this.onToggleMouseMode,
    this.touchDraws = false,
    this.onSetTouchDraws,
    this.center,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    // On iPad the front camera / dynamic island sits centred along the
    // long edge — in landscape that's right above the start of the top
    // bar. Push the back button rightwards by a small amount so it
    // doesn't sit directly under the lens.
    final isIPad = !kIsWeb &&
        io.Platform.isIOS &&
        MediaQuery.of(context).size.shortestSide >= 600;
    return LayoutBuilder(builder: (ctx, c) {
      final isCompact = phone || c.maxWidth < 720;
      // Very narrow phone: the title comes first, so the cover chip, the
      // dividers and Redo (two-finger / three-finger taps still work) go.
      final tiny = phone || (c.maxWidth < 360 && center == null);
      // Docked tools take the room: back becomes an icon.
      final iconBack = isCompact || center != null;
      final leftPad = (isCompact ? 6.0 : 12.0) + (isIPad ? 28.0 : 0.0);
      final title = Text(
        notebookTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: HwType.headline.copyWith(color: p.ink0),
      );
      final status = [
        const SizedBox(width: 6),
        SyncBadge(state: syncState, onTap: onSyncTap),
        // Reserve constant space for the "Non salvato" pill so the
        // toolbar to the right (undo/redo/pages/etc.) doesn't shift
        // every time the dirty flag flips. Visibility.maintainSize
        // keeps the slot in the layout regardless of visibility.
        if (!isCompact) ...[
          const SizedBox(width: 8),
          Visibility(
            visible: dirty,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: HwPill(
              label: l10n.chromeUnsaved,
              background: HwTheme.syncPending.withValues(alpha: 0.20),
              foreground: HwTheme.syncPending,
            ),
          ),
        ],
      ];
      return Container(
        height: 52,
        padding: EdgeInsets.fromLTRB(
            leftPad, 0, isCompact ? 6 : 12, 0),
        decoration: BoxDecoration(
          color: p.paper0,
          border: Border(bottom: BorderSide(color: p.glassLine)),
        ),
        child: Row(
          children: [
            // Back button — icon-only on compact to save space.
            if (iconBack)
              HwButton.icon(
                icon: const HwIcon('chevron-left', size: 18),
                tooltip: l10n.chromeBackToLibraryTooltip,
                onPressed: onBack,
                color: p.accent,
              )
            else
              HwButton(
                leading: const HwIcon('chevron-left', size: 18),
                label: l10n.chromeLibrary,
                onPressed: onBack,
                tooltip: l10n.chromeBackToLibraryTooltip,
                color: p.accent,
              ),
            if (!tiny) ...[
              const SizedBox(width: 4),
              const HwDivider(),
            ],
            const SizedBox(width: 8),
            // Cover chip + title
            if (!tiny)
            Container(
              width: 14,
              height: 18,
              decoration: BoxDecoration(
                color: coverColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(1),
                  bottomLeft: Radius.circular(1),
                  topRight: Radius.circular(3),
                  bottomRight: Radius.circular(3),
                ),
              ),
            ),
            if (!tiny) const SizedBox(width: 8),
            if (center != null) ...[
              // Capped, not flexible: leftover flex space would sit unused
              // at the end of the row instead of going to the tools.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth * 0.18),
                child: title,
              ),
              ...status,
              // Title yields to the docked tools, never the other way round.
              Expanded(child: Center(child: center!)),
            ] else
              // One flexible block: the buttons after it stay at the edge
              // however short the title is.
              Expanded(
                child: Row(children: [Flexible(child: title), ...status]),
              ),
            // Mouse mode toggle: draw like a pen vs select. Tinted accent when
            // the mouse draws, so the current mode is always visible.
            if (onToggleMouseMode != null)
              HwButton.icon(
                icon: HwIcon(mouseDraws ? 'pen' : 'mouse', size: 16,
                    color: mouseDraws ? p.accentDeep : null),
                tooltip: mouseDraws
                    ? l10n.chromeMouseDrawsTooltip
                    : l10n.chromeMouseSelectsTooltip,
                onPressed: onToggleMouseMode,
              ),
            // Touch mode (phone/tablet): what a finger does, as two segments
            // with the current one highlighted: moves the page or writes.
            if (onSetTouchDraws != null && !phone)
              _FingerModeToggle(
                touchDraws: touchDraws,
                compact: c.maxWidth < 480,
                onSelect: onSetTouchDraws!,
                movesTooltip: l10n.chromeFingerMovesTooltip,
                writesTooltip: l10n.chromeFingerWritesTooltip,
              ),
            // Always-visible essentials
            HwButton.icon(
              icon: const HwIcon('undo', size: 16),
              tooltip: l10n.chromeUndo,
              onPressed: canUndo ? onUndo : null,
            ),
            if (!tiny)
              HwButton.icon(
                icon: const HwIcon('redo', size: 16),
                tooltip: l10n.chromeRedo,
                onPressed: canRedo ? onRedo : null,
              ),
            if (!tiny) ...[
              const SizedBox(width: 4),
              const HwDivider(),
              const SizedBox(width: 4),
            ],
            // Page indicator: show with label on wide, icon-only on compact.
            // Hidden for the infinite scratch canvas (single page, no nav).
            if (showPages)
              if (isCompact && !phone)
                HwButton.icon(
                  icon: const HwIcon('pages', size: 16),
                  tooltip: l10n.chromeAllPages,
                  onPressed: onPagesTap,
                )
              else
                HwButton(
                  leading: const HwIcon('pages', size: 16),
                  label: l10n.chromePageIndicator(
                      currentPage
                          .toString()
                          .padLeft(totalPages.toString().length, '0'),
                      totalPages),
                  onPressed: onPagesTap,
                  tooltip: l10n.chromeAllPages,
                ),
            if (onAddPage != null && !phone)
              HwButton.icon(
                icon: const HwIcon('plus', size: 16),
                tooltip: l10n.chromeAddPage,
                onPressed: onAddPage,
              ),
            // Secondary actions: keep visible on wide, fold into the
            // overflow menu on compact.
            if (!isCompact) ...[
              const SizedBox(width: 4),
              const HwDivider(),
              const SizedBox(width: 4),
              if (onFindTap != null)
                HwButton.icon(
                    icon: const HwIcon('search', size: 16),
                    tooltip: l10n.findInNotebook,
                    onPressed: onFindTap),
              HwButton.icon(
                  icon: const HwIcon('image', size: 16),
                  tooltip: l10n.csImportFile,
                  onPressed: onImportFileTap),
            ],
            if (phone && onInsertTap != null)
              HwButton.icon(
                icon: const Icon(Icons.attach_file_rounded, size: 18),
                tooltip: l10n.chromeInsert,
                onPressed: onInsertTap,
              ),
            HwButton.icon(
              icon: const HwIcon('more', size: 16),
              tooltip: l10n.chromeMore,
              // Compact: the More sheet itself lists Export first.
              onPressed: onMoreTap,
            ),
          ],
        ),
      );
    });
  }
}

/// [bar]: the tools sit inside the editor's top bar, nothing over the page.
enum DockPosition { floating, left, right, top, bottom, bar }