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

/// Floating tool dock: tools plus three quick pens (colour + width) for
/// the active ink tool.
/// Tap a tool to select; tap again (or popOpen=true) opens the tool popup.
class HwFloatingDock extends StatelessWidget {
  /// Tool the buttons render as active. On desktop this can be the
  /// "what would a mouse click do right now" masquerade (lasso while the
  /// mouse acts as a pure selector) rather than the real tool.
  final CanvasTool currentTool;
  /// The REAL active tool. A tap that did not come from the mouse (stylus,
  /// pen, finger, a11y) is judged against this instead of [currentTool] —
  /// otherwise, after the mouse merely hovered the canvas, the dock thinks
  /// lasso is active and a stylus tap on the already-active pen button is
  /// read as "switch to pen" and never opens the tool popup.
  final CanvasTool? penDeviceTool;
  /// Called with the device that produced the tap so the parent can track
  /// which input is really in the user's hand.
  final void Function(CanvasTool tool, PointerDeviceKind kind) onToolChanged;
  final void Function(PointerDeviceKind kind) onActiveTap;
  final Color activeInkColor;
  final DockPosition position;
  /// Three quick pens of the ink tool the dots apply to.
  final List<PenPreset> quickPens;
  /// Slot matching the current colour + width, if any.
  final int? activeQuickPen;
  final void Function(int slot) onQuickPenTap;
  /// Long press or right click on a quick pen: save / reset menu.
  final void Function(int slot, Offset globalPosition) onQuickPenSecondary;
  /// Last eraser sub-mode the user picked (per-stroke vs per-area). The
  /// dock's eraser button activates THIS instead of always defaulting
  /// to `eraserStroke`, so going pen → eraser → pen → eraser keeps the
  /// area mode the user just chose.
  final CanvasTool lastEraserMode;
  /// Drag-to-reposition callbacks. When [onDragUpdate] is non-null a grip
  /// handle appears at the leading edge of the dock (top when vertical,
  /// left when horizontal); dragging it lets the user park the toolbar on
  /// any screen edge. Deltas are reported in global logical pixels — the
  /// parent decides where the dock lands and re-docks it.
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;
  /// True while the user is actively dragging the dock — tints the grip
  /// so it reads as "live".
  final bool dragging;

  /// When true, a laser pointer button is shown right after the
  /// highlighter. Controlled by the `laserInDock` setting.
  final bool showLaser;

  const HwFloatingDock({
    super.key,
    required this.currentTool,
    this.penDeviceTool,
    required this.onToolChanged,
    required this.onActiveTap,
    required this.activeInkColor,
    required this.quickPens,
    this.activeQuickPen,
    required this.onQuickPenTap,
    required this.onQuickPenSecondary,
    this.lastEraserMode = CanvasTool.eraserStroke,
    this.position = DockPosition.floating,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.dragging = false,
    this.showLaser = false,
  });

  /// Natural (unshrunk) geometry. Seven 40px buttons, three 34px quick-pen
  /// slots and the rules add up to ~400px along the bar, wider than the
  /// usable width of a 360dp phone, so [metricsFor] scales the whole pill
  /// down to fit instead of letting the Flex overflow its edge.
  static const double _btnBase = 40;
  static const double _dotSlotBase = 34;
  static const int _dotCount = 3;
  static const double _iconBase = 18;
  static const double _padBase = 6;
  static const double _ruleBase = 20;
  static const double _rulePadBase = 4;
  static const double _borderBase = 1;
  static const int _btnCount = 6;
  /// Buttons stop shrinking here; narrower than that the bar scrolls.
  static const double _minScale = 0.8;

  /// Geometry for a dock rendered into [avail] logical pixels along its
  /// main axis. Also used by the editor to place the tool popup next to
  /// the bar, which needs the bar's real thickness.
  static DockMetrics metricsFor(double avail,
      {bool hasGrip = true, int extraButtons = 0}) {
    final gaps = hasGrip ? 2 : 1;
    // The 1px separator rules and the pill's 1px border keep their size;
    // only the rest scales.
    final fixed = _borderBase * 2 + gaps;
    final scalable = _padBase * 2 +
        _btnBase * (_btnCount + extraButtons + (hasGrip ? 1 : 0)) +
        _dotSlotBase * _dotCount +
        _rulePadBase * 2 * gaps;
    var scale = 1.0;
    if (avail.isFinite && avail > 0 && fixed + scalable > avail) {
      scale = math.max(_minScale, (avail - fixed) / scalable);
    }
    return DockMetrics._(scale, fixed + scalable * scale);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVert =
        position == DockPosition.left || position == DockPosition.right;
    final hasGrip = onDragUpdate != null;
    return LayoutBuilder(builder: (ctx, c) {
      final avail = isVert ? c.maxHeight : c.maxWidth;
      final m = metricsFor(avail,
          hasGrip: hasGrip, extraButtons: showLaser ? 1 : 0);
      final indicatorAt = _indicatorOffset(m, hasGrip);
      final p = HwThemeScope.of(context);
      final flex = Flex(
        direction: isVert ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasGrip) ...[
            _dragHandle(context, isVert, m),
            _gap(isVert, context, m),
          ],
          _toolBtn(context, CanvasTool.pen, 'pen', l10n.chromeToolPen, m),
          _toolBtn(context, CanvasTool.highlighter, 'highlighter',
              l10n.chromeToolHighlighter, m),
          if (showLaser)
            _toolBtn(context, CanvasTool.laser, 'laser',
                l10n.chromeToolLaser, m),
          for (var i = 0; i < _dotCount && i < quickPens.length; i++)
            _quickPenBtn(context, i, m),
          _gap(isVert, context, m),
          // Eraser button restores whichever sub-mode (per-stroke or
          // per-area) the user picked last. `lastEraserMode` is the
          // memory; flipping it happens in CanvasNotifier.setTool
          // whenever the user explicitly chooses one variant via the
          // popup. Tapping this dock button when eraser is NOT active
          // restores that memory; tapping it when active opens the
          // popup so the user can flip.
          _toolBtn(context, lastEraserMode, 'eraser', l10n.chromeToolEraser, m),
          _toolBtn(context, CanvasTool.lasso, 'lasso', l10n.chromeToolLasso, m),
          _toolBtn(context, CanvasTool.text, 'text', l10n.chromeToolText, m),
          _toolBtn(context, CanvasTool.pan, 'hand', l10n.chromeToolPan, m),
        ],
      );
      // The active-tool pill slides between buttons instead of cutting.
      final bar = Stack(children: [
        if (indicatorAt != null)
          HwSpringOffset(
            offset: isVert ? Offset(0, indicatorAt) : Offset(indicatorAt, 0),
            child: Container(
              width: m.btn,
              height: m.btn,
              decoration: BoxDecoration(
                color: p.accentSoft,
                shape: BoxShape.circle,
              ),
            ),
          ),
        flex,
      ]);
      if (position == DockPosition.bar) {
        // Inside the top bar: flat, no pill of its own.
        return m.extent > avail
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: bar,
              )
            : bar;
      }
      return HwGlass(
        // Dark glass over a white page turns grey: keep the dock dark there.
        strong: p.brightness == Brightness.dark,
        borderRadius: BorderRadius.circular(m.btn / 2 + m.pad + 1),
        padding: EdgeInsets.all(m.pad),
        // Too narrow even at the smallest button size (small phone, or a
        // vertical dock in landscape): scroll the bar rather than let it
        // overflow into a render error.
        child: m.extent > avail
            ? SingleChildScrollView(
                scrollDirection: isVert ? Axis.vertical : Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: bar,
              )
            : bar,
      );
    });
  }

  /// Main-axis offset of the active tool's button inside the bar, mirroring
  /// the child order in [build]. Null when no dock button is active.
  double? _indicatorOffset(DockMetrics m, bool hasGrip) {
    final gap = m.rulePad * 2 + 1;
    var off = hasGrip ? m.btn + gap : 0.0;
    final order = <List<CanvasTool>?>[
      [CanvasTool.pen],
      [CanvasTool.highlighter],
      if (showLaser) [CanvasTool.laser],
      null, // quick pens
      [],
      [CanvasTool.eraserStroke, CanvasTool.eraserStandard],
      [CanvasTool.lasso],
      [CanvasTool.text],
      [CanvasTool.pan],
    ];
    for (final slot in order) {
      if (slot == null) {
        off += m.dotSlot * _dotCount;
        continue;
      }
      if (slot.isEmpty) {
        off += gap;
        continue;
      }
      if (slot.contains(currentTool)) return off;
      off += m.btn;
    }
    return null;
  }

  /// Grip the user drags to move + re-dock the toolbar. Shows the
  /// 6-dot grip when the dock is horizontal (handle on the left) and
  /// the horizontal-bars grip when vertical (handle on top), so the
  /// affordance always points "along" the bar. onPan* forwards raw
  /// drag details to the parent, which owns the positioning maths.
  Widget _dragHandle(BuildContext context, bool isVert, DockMetrics m) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.chromeDragToMoveBar,
      child: MouseRegion(
        cursor: SystemMouseCursors.move,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _GripRecognizer:
                GestureRecognizerFactoryWithHandlers<_GripRecognizer>(
              _GripRecognizer.new,
              (r) => r
                ..onStart = onDragStart
                ..onUpdate = onDragUpdate
                ..onEnd = onDragEnd,
            ),
          },
          child: Tooltip(
            message: l10n.chromeDragToMoveBar,
            waitDuration: const Duration(milliseconds: 500),
            child: SizedBox(
              width: m.btn,
              height: m.btn,
              child: Center(
                child: Icon(
                  isVert ? Icons.drag_handle : Icons.drag_indicator,
                  size: m.icon,
                  color: dragging ? p.accentDeep : p.ink3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _gap(bool isVert, BuildContext context, DockMetrics m) {
    final p = HwThemeScope.of(context);
    return Padding(
      padding: isVert
          ? EdgeInsets.symmetric(vertical: m.rulePad)
          : EdgeInsets.symmetric(horizontal: m.rulePad),
      child: Container(
        width: isVert ? m.rule : 1,
        height: isVert ? 1 : m.rule,
        color: p.paper3,
      ),
    );
  }

  static const Set<CanvasTool> _inkTools = {
    CanvasTool.pen,
    CanvasTool.ballpoint,
    CanvasTool.brush,
    CanvasTool.calligraphy,
    CanvasTool.highlighter,
  };

  Widget _toolBtn(BuildContext context, CanvasTool tool, String icon,
      String tooltip, DockMetrics m) {
    // The eraser dock button represents both per-stroke and per-area
    // erasers — the user picks the mode in the popup. Highlight the
    // single button whichever variant is active.
    final isEraserBtn = tool == CanvasTool.eraserStroke ||
        tool == CanvasTool.eraserStandard;
    bool isActiveFor(CanvasTool t) => isEraserBtn
        ? (t == CanvasTool.eraserStroke || t == CanvasTool.eraserStandard)
        : t == tool;
    final active = isActiveFor(currentTool);
    final p = HwThemeScope.of(context);
    final isInkTool = _inkTools.contains(tool);

    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // onTapUp (not onTap) so the tap carries the device kind. The
          // semantics/screen-reader path still fires it, with kind
          // `unknown` — which correctly takes the non-mouse branch.
          onTapUp: (d) {
            final judgeAgainst = d.kind == PointerDeviceKind.mouse
                ? currentTool
                : (penDeviceTool ?? currentTool);
            if (isActiveFor(judgeAgainst)) {
              onActiveTap(d.kind);
            } else {
              onToolChanged(tool, d.kind);
            }
          },
          child: HwPressable(
            pressedScale: 0.9,
            child: SizedBox(
            width: m.btn,
            height: m.btn,
            child: Stack(
              alignment: Alignment.center,
              children: [
                HwIcon(icon,
                    size: m.icon, color: active ? p.accentDeep : p.ink1),
                // Color stripe under active ink tool
                if (active && isInkTool)
                  Positioned(
                    bottom: 6 * m.scale,
                    child: Container(
                      width: 14 * m.scale,
                      height: 3,
                      decoration: BoxDecoration(
                        color: activeInkColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ),
        ),
      ),
    ),
    );
  }

  /// A quick pen is drawn as a short ink sample in its real colour and
  /// width, not a flat colour dot: fine and thick pens read apart.
  Widget _quickPenBtn(BuildContext context, int slot, DockMetrics m) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final pen = quickPens[slot];
    final active = activeQuickPen == slot;
    final isVert =
        position == DockPosition.left || position == DockPosition.right;
    final isHl = pen.tool == CanvasTool.highlighter;
    final sampleW = (isHl ? 7.0 : pen.strokeWidth.clamp(1.2, 6.0) * 1.3) *
        m.scale;
    return Semantics(
      button: true,
      selected: active,
      label: l10n.chromeQuickPen(slot + 1),
      child: Tooltip(
        message: l10n.chromeHoldForOptions,
        waitDuration: const Duration(milliseconds: 600),
        triggerMode: TooltipTriggerMode.manual,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onQuickPenTap(slot),
            onSecondaryTapDown: (d) =>
                onQuickPenSecondary(slot, d.globalPosition),
            onLongPressStart: (d) =>
                onQuickPenSecondary(slot, d.globalPosition),
            child: SizedBox(
              width: isVert ? m.btn : m.dotSlot,
              height: isVert ? m.dotSlot : m.btn,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  width: isVert ? m.btn - 6 * m.scale : m.dotSlot - 4 * m.scale,
                  height: isVert ? m.dotSlot - 4 * m.scale : m.btn - 6 * m.scale,
                  decoration: BoxDecoration(
                    color: active ? p.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(10 * m.scale),
                  ),
                  child: CustomPaint(
                    painter: _InkSamplePainter(
                      color: Color(pen.color),
                      width: sampleW,
                      isHighlighter: isHl,
                      vertical: isVert,
                      // Black ink on a dark dock (or white on a light one).
                      // Never under a highlighter: its wash would show it through.
                      halo: !isHl && _lowContrast(Color(pen.color), p.paper0)
                          ? p.ink2
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// WCAG contrast below 1.6: the sample would vanish into the dock.
bool _lowContrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05) < 1.6;
}

/// Short S-curve of ink used by the dock's quick pens.
class _InkSamplePainter extends CustomPainter {
  final Color color;
  final double width;
  final bool isHighlighter;
  final bool vertical;
  /// Outline drawn under the ink when it is too close to the background.
  final Color? halo;
  _InkSamplePainter({
    required this.color,
    required this.width,
    required this.isHighlighter,
    required this.vertical,
    this.halo,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (vertical) {
      canvas.translate(size.width, 0);
      canvas.rotate(math.pi / 2);
      size = Size(size.height, size.width);
    }
    final w = size.width, h = size.height;
    final paint = Paint()
      ..color = isHighlighter ? color.withValues(alpha: 0.55) : color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = isHighlighter ? StrokeCap.butt : StrokeCap.round;
    final path = Path()
      ..moveTo(w * 0.22, h * 0.62)
      ..cubicTo(w * 0.40, h * 0.20, w * 0.60, h * 0.80, w * 0.78, h * 0.38);
    if (halo != null) {
      canvas.drawPath(
          path,
          Paint()
            ..color = halo!
            ..style = PaintingStyle.stroke
            ..strokeWidth = width + 2.5
            ..strokeCap = paint.strokeCap);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_InkSamplePainter old) =>
      old.color != color ||
      old.width != width ||
      old.isHighlighter != isHighlighter ||
      old.vertical != vertical ||
      old.halo != halo;
}

/// Sizes for one rendering of [HwFloatingDock]. Everything derives from a
/// single scale, so a shrunken bar keeps the pill's proportions.
class DockMetrics {
  final double scale;
  /// Extent along the main axis, outer padding included.
  final double extent;
  const DockMetrics._(this.scale, this.extent);

  double get btn => HwFloatingDock._btnBase * scale;
  double get dotSlot => HwFloatingDock._dotSlotBase * scale;
  double get icon => HwFloatingDock._iconBase * scale;
  double get pad => HwFloatingDock._padBase * scale;
  double get rule => HwFloatingDock._ruleBase * scale;
  double get rulePad => HwFloatingDock._rulePadBase * scale;
  /// Thickness across the bar: button, padding and border on both sides.
  double get thickness =>
      btn + (pad + HwFloatingDock._borderBase) * 2;
}

/// Popup with color preset + thickness slider + per-tool extras.
class HwToolPopup extends StatelessWidget {
  static const _chipsPerRow = 6;
  final CanvasTool tool;
  final Color color;
  final ValueChanged<Color> onColorChanged;
  /// Long-press a preset color chip to replace it with a freshly-picked
  /// color (index = slot in [presetColors]). Lets the user change the
  /// default palette directly from the pen panel. Null disables editing.
  final void Function(int index, Color color)? onPresetColorEdited;
  final double thickness;
  final ValueChanged<double> onThicknessChanged;
  final List<Color> presetColors;
  final EraserSize? eraserSize;
  final ValueChanged<EraserSize>? onEraserSizeChanged;
  final double? eraserDiameterPt;
  final ValueChanged<double?>? onEraserDiameterChanged;
  final bool? eraserPerStroke;
  final ValueChanged<bool>? onEraserPerStrokeChanged;
  final VoidCallback onClose;
  /// Auto-shape switch, shown for ink tools when [onShapeGuessChanged] is set.
  final bool shapeGuess;
  final ValueChanged<bool>? onShapeGuessChanged;

  /// "Finger writes" switch, shown for ink tools when [onFingerWritesChanged]
  /// is set.
  final bool fingerWrites;
  final ValueChanged<bool>? onFingerWritesChanged;

  const HwToolPopup({
    super.key,
    required this.tool,
    required this.color,
    required this.onColorChanged,
    this.onPresetColorEdited,
    required this.thickness,
    required this.onThicknessChanged,
    required this.presetColors,
    required this.onClose,
    this.eraserSize,
    this.onEraserSizeChanged,
    this.eraserDiameterPt,
    this.onEraserDiameterChanged,
    this.eraserPerStroke,
    this.onEraserPerStrokeChanged,
    this.shapeGuess = false,
    this.onShapeGuessChanged,
    this.fingerWrites = true,
    this.onFingerWritesChanged,
  });

  bool get _showShapeGuess =>
      onShapeGuessChanged != null && HwFloatingDock._inkTools.contains(tool);

  bool get _showColor => !{
        CanvasTool.eraserStandard,
        CanvasTool.eraserStroke,
        CanvasTool.lasso,
        CanvasTool.pan,
        CanvasTool.laser,
      }.contains(tool);

  bool get _showThickness => !{
        CanvasTool.eraserStandard,
        CanvasTool.eraserStroke,
        CanvasTool.lasso,
        CanvasTool.pan,
        CanvasTool.text,
        CanvasTool.laser,
      }.contains(tool);

  bool get _isEraser =>
      tool == CanvasTool.eraserStandard || tool == CanvasTool.eraserStroke;

  String _label(AppLocalizations l10n) {
    switch (tool) {
      case CanvasTool.pen:
        return l10n.chromeLabelPen;
      case CanvasTool.ballpoint:
        return l10n.chromeLabelBallpoint;
      case CanvasTool.brush:
        return l10n.chromeLabelBrush;
      case CanvasTool.calligraphy:
        return l10n.chromeLabelCalligraphy;
      case CanvasTool.highlighter:
        return l10n.chromeLabelHighlighter;
      case CanvasTool.eraserStandard:
      case CanvasTool.eraserStroke:
        return l10n.chromeLabelEraser;
      case CanvasTool.lasso:
        return l10n.chromeLabelLasso;
      case CanvasTool.text:
        return l10n.chromeLabelText;
      case CanvasTool.shape:
        return l10n.chromeLabelShape;
      case CanvasTool.image:
        return l10n.chromeLabelImage;
      case CanvasTool.pan:
        return l10n.chromeLabelPan;
      case CanvasTool.laser:
        return l10n.chromeLabelLaser;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    // Heavier glass than the dock: never light glass stacked on light glass.
    return SizedBox(
      width: math.min(300, MediaQuery.of(context).size.width - 32),
      child: HwGlass(
      strong: true,
      borderRadius: BorderRadius.circular(HwTheme.rXl - 2),
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
            children: [
              Expanded(
                child: Text(_label(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: p.ink0)),
              ),
              HwButton.icon(
                  icon: const HwIcon('x', size: 14), onPressed: onClose),
            ],
          ),
          ),
          const SizedBox(height: 8),
          // The header stays; the rest scrolls where the window is short.
          Flexible(
            child: SingleChildScrollView(
              // Inside the clip, so the chosen colour's ring stays whole.
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
          if (_showColor) ...[
            _section(l10n.chromeColorSection, p),
            const SizedBox(height: 6),
            // Fixed rows, so the custom chip always closes the first one.
            for (int r = 0; r * _chipsPerRow < presetColors.length; r++) ...[
              if (r > 0) const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (int i = r * _chipsPerRow;
                      i < presetColors.length && i < (r + 1) * _chipsPerRow;
                      i++)
                    _colorChip(presetColors[i], i, p, context),
                  if (r == 0) _customColorChip(context, p),
                ],
              ),
            ],
            const SizedBox(height: 6),
            if (onPresetColorEdited != null)
              Text(
                l10n.chromeColorEditHint,
                style: TextStyle(fontSize: 10, color: p.ink3),
              ),
            const SizedBox(height: 14),
          ],
          if (_showThickness) ...[
            Row(
              children: [
                Flexible(child: _section(l10n.chromeThicknessSection, p)),
                const SizedBox(width: 8),
                Text(l10n.chromeThicknessPx(
                    thickness.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '')),
                    style: TextStyle(
                      fontSize: 12,
                      color: p.ink1,
                      fontFamily: HwTheme.fontMono,
                    )),
              ],
            ),
            const SizedBox(height: 6),
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 8, elevation: 1),
                activeTrackColor: p.ink0,
                inactiveTrackColor: p.paper3,
                thumbColor: p.ink0,
              ),
              child: Slider(
                min: 0.5,
                max: 20.0,
                // Quarter-pixel steps, so fine pens like 0.75 can be picked.
                divisions: 78,
                value: thickness.clamp(0.5, 20.0),
                onChanged: onThicknessChanged,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: p.paper2)),
              ),
              // The 160px preview and the label together overflow the
              // 300px panel once the system font scale goes up, so both
              // give ground: the label ellipsizes, the stroke preview
              // shrinks to whatever width is left.
              child: Row(
                children: [
                  Expanded(
                    child: Text(l10n.chromePreview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.ink2)),
                  ),
                  const SizedBox(width: 8),
                  CustomPaint(
                    size: const Size(160, 20),
                    painter: _StrokePreviewPainter(
                        color: color,
                        width: thickness,
                        isHighlighter: tool == CanvasTool.highlighter),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (_showShapeGuess)
            _switchRow(p, l10n.chromeAutoShape, shapeGuess, onShapeGuessChanged),
          if (onFingerWritesChanged != null &&
              HwFloatingDock._inkTools.contains(tool)) ...[
            const SizedBox(height: 6),
            _switchRow(
                p, l10n.csFingerWrites, fingerWrites, onFingerWritesChanged),
          ],
          if (_isEraser) ...[
            _section(l10n.chromeModeSection, p),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _modeBtn(
                      p,
                      l10n.chromeEraserPerArea,
                      !(eraserPerStroke ?? false),
                      () => onEraserPerStrokeChanged?.call(false)),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _modeBtn(p, l10n.chromeEraserPerStroke,
                      eraserPerStroke ?? false,
                      () => onEraserPerStrokeChanged?.call(true)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _section(l10n.chromeSizeSection, p),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final s in EraserSize.values) ...[
                  Expanded(
                    child: _modeBtn(
                        p,
                        switch (s) {
                          EraserSize.small => 'S',
                          EraserSize.medium => 'M',
                          EraserSize.large => 'L',
                        },
                        eraserSize == s,
                        () => onEraserSizeChanged?.call(s)),
                  ),
                  if (s != EraserSize.large) const SizedBox(width: 6),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Builder(builder: (context) {
              final presetDia =
                  eraserSizeToRadius(eraserSize ?? EraserSize.medium) * 2;
              final dia = eraserDiameterPt ?? presetDia;
              final custom = eraserDiameterPt != null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.chromeThicknessPx(dia.toStringAsFixed(1)),
                          style: TextStyle(
                            fontSize: 12,
                            color: p.ink1,
                            fontFamily: HwTheme.fontMono,
                            fontWeight:
                                custom ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (custom)
                        GestureDetector(
                          onTap: () => onEraserDiameterChanged?.call(null),
                          child: Icon(Icons.restart_alt,
                              size: 16, color: p.ink2),
                        ),
                    ],
                  ),
                  // Same look as the pen thickness slider.
                  SliderTheme(
                    data: SliderThemeData(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 8, elevation: 1),
                      activeTrackColor: p.ink0,
                      inactiveTrackColor: p.paper3,
                      thumbColor: p.ink0,
                    ),
                    child: Slider(
                      value: dia.clamp(1.0, 40.0).toDouble(),
                      min: 1.0,
                      max: 40.0,
                      divisions: 78,
                      onChanged: (v) => onEraserDiameterChanged?.call(v),
                    ),
                  ),
                ],
              );
            }),
          ],
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _section(String label, HwPalette p) => Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          color: p.ink2,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      );

  Widget _colorChip(Color c, int index, HwPalette p, BuildContext context) {
    final selected = c.toARGB32() == color.toARGB32();
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onColorChanged(c),
        onLongPress: onPresetColorEdited == null
            ? null
            : () async {
                final picked = await showHwColorPicker(context, c);
                if (picked != null) onPresetColorEdited!(index, picked);
              },
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: selected
                ? Border.all(color: p.paper0, width: 2)
                : Border.all(color: const Color(0x1A000000), width: 1),
            boxShadow: selected
                ? [
                    BoxShadow(
                        color: c, blurRadius: 0, spreadRadius: 2),
                  ]
                : null,
          ),
        ),
      ),
    );
  }

  Widget _customColorChip(BuildContext context, HwPalette p) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          final picked = await showHwColorPicker(context, color);
          if (picked != null) onColorChanged(picked);
        },
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: p.paper3),
            gradient: const SweepGradient(colors: [
              Colors.red,
              Colors.yellow,
              Colors.green,
              Colors.cyan,
              Colors.blue,
              Colors.purple,
              Colors.red,
            ]),
          ),
        ),
      ),
    );
  }

  /// Same row pattern as the stroke preview.
  Widget _switchRow(
          HwPalette p, String label, bool value, ValueChanged<bool>? onChanged) =>
      Container(
        padding: const EdgeInsets.only(top: 6),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.paper2)),
        ),
        child: MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: p.ink2)),
              ),
              SizedBox(
                height: 28,
                child: FittedBox(
                  child: Switch(value: value, onChanged: onChanged),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _modeBtn(HwPalette p, String label, bool active, VoidCallback onTap) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? p.ink0 : p.paper2,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Text(label,
                style: TextStyle(
                    color: active ? p.paper0 : p.ink0,
                    fontSize: 13,
                    fontWeight: FontWeight.w500)),
          ),
        ),
      ),
    );
  }
}

class _StrokePreviewPainter extends CustomPainter {
  final Color color;
  final double width;
  final bool isHighlighter;
  _StrokePreviewPainter(
      {required this.color, required this.width, this.isHighlighter = false});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isHighlighter ? color.withValues(alpha: 0.35) : color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width.clamp(0.5, size.height)
      ..strokeCap = StrokeCap.round
      ..blendMode = isHighlighter ? BlendMode.multiply : BlendMode.srcOver;
    final path = Path()
      ..moveTo(0, size.height / 2)
      ..quadraticBezierTo(
          size.width * 0.25, 4, size.width * 0.5, size.height / 2)
      ..quadraticBezierTo(size.width * 0.75, size.height - 4, size.width,
          size.height / 2);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_StrokePreviewPainter old) =>
      old.color != color ||
      old.width != width ||
      old.isHighlighter != isHighlighter;
}

/// Bottom strip with chapter label + horizontally scrolling page thumbnails.
///
/// Shows the pages whose 1-based numbers are in [pageNumbers] (typically
/// just the active chapter's pages). Auto-scrolls to keep the current page
/// roughly centered. Each thumbnail shows [pagePreview] (the page as it is
/// now), or a mini sketch of 4 ruled lines when none is given.
class HwBottomPageStrip extends StatefulWidget {
  final String? chapterLabel;

  /// The chapter title alone, for phone widths where [chapterLabel] with its
  /// page count doesn't fit.
  final String? chapterShortLabel;

  /// Opens the chapter menu, anchored on the chapter button (global rect).
  final ValueChanged<Rect>? onChapterTap;

  /// 1-based page numbers to show. The strip mirrors the active chapter
  /// filter — when no filter is active this should be 1..totalPages.
  final List<int> pageNumbers;

  /// 1-based page number of the currently open page. May or may not be
  /// present in [pageNumbers] (if the user is on a page outside the
  /// filter, no thumbnail is highlighted).
  final int currentPage;

  /// 1-based page number of the page visited immediately before
  /// [currentPage]. The strip highlights it with a dashed/dotted outline
  /// so the user can flip between two pages with a single tap. `null`
  /// when there's no prior page (fresh notebook open).
  final int? previousPage;

  /// Tapping a thumbnail emits the underlying 1-based page number.
  final ValueChanged<int> onPageTap;
  /// Right-click / long-press on a thumbnail — opens a contextual menu.
  /// Receives the 1-based page number and the global tap position so the
  /// caller can position a popup menu correctly.
  final void Function(int pageNumber, Offset globalPosition)? onPageSecondary;
  final VoidCallback onAllPagesTap;
  /// Collapses the strip down to a thin handle (see [HwPageStripHandle]),
  /// reclaiming its height for the canvas. Null hides the affordance.
  final VoidCallback? onCollapse;

  /// 1-based pages holding find matches: they show a marker swipe.
  final Set<int> markedPages;

  /// The picture of a page (1-based number) for its thumbnail.
  final Widget Function(int pageNumber)? pagePreview;

  const HwBottomPageStrip({
    super.key,
    this.chapterLabel,
    this.chapterShortLabel,
    this.onChapterTap,
    required this.pageNumbers,
    required this.currentPage,
    this.previousPage,
    required this.onPageTap,
    this.onPageSecondary,
    required this.onAllPagesTap,
    this.onCollapse,
    this.markedPages = const {},
    this.pagePreview,
  });

  @override
  State<HwBottomPageStrip> createState() => _HwBottomPageStripState();
}

class _HwBottomPageStripState extends State<HwBottomPageStrip> {
  static const double _itemWidth = 50;
  static const double _itemSpacing = 8;
  static const double _stride = _itemWidth + _itemSpacing;

  final ScrollController _ctrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
  }

  @override
  void didUpdateWidget(covariant HwBottomPageStrip old) {
    super.didUpdateWidget(old);
    final pagesChanged = old.pageNumbers.length != widget.pageNumbers.length;
    if (old.currentPage != widget.currentPage || pagesChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
    }
  }

  void _scrollToCurrent() {
    if (!_ctrl.hasClients) return;
    final viewport = _ctrl.position.viewportDimension;
    if (viewport <= 0) return;
    final pos = widget.pageNumbers.indexOf(widget.currentPage);
    if (pos < 0) return; // current page is outside the filter — no scroll
    final desired = pos * _stride - (viewport - _itemWidth) / 2;
    final clamped =
        desired.clamp(0.0, _ctrl.position.maxScrollExtent).toDouble();
    _ctrl.animateTo(
      clamped,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(builder: (ctx, c) {
    // Phone width: the chapter label (160px) plus a labelled "all pages"
    // button leaves the thumbnails nothing and overflows the row, so the
    // label goes and the button turns icon-only.
    final isCompact = c.maxWidth < 600;
    return Container(
      height: 84,
      decoration: BoxDecoration(
        color: p.paper0,
        border: Border(top: BorderSide(color: p.glassLine)),
      ),
      padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 10 : 20, vertical: 10),
      child: Row(
        children: [
          if (widget.chapterLabel != null &&
              widget.chapterLabel!.isNotEmpty) ...[
            // A pull-down, not a caption: it is where chapters are switched.
            _ChapterPullDown(
              label: isCompact
                  ? (widget.chapterShortLabel ?? widget.chapterLabel!)
                  : widget.chapterLabel!,
              maxWidth: isCompact ? 120 : 220,
              onTap: widget.onChapterTap,
            ),
            SizedBox(width: isCompact ? 6 : 12),
          ],
          Expanded(
            child: widget.pageNumbers.isEmpty
                ? Center(
                    child: Text(l10n.chromeNoPages,
                        style:
                            TextStyle(fontSize: 12, color: p.ink2)))
                : Listener(
                    // Mouse-wheel translates vertical wheel ticks into
                    // horizontal scroll on the strip, so a desktop user
                    // can flick through pages with the wheel without
                    // touching the trackpad.
                    onPointerSignal: (signal) {
                      if (signal is PointerScrollEvent &&
                          _ctrl.hasClients) {
                        final dy = signal.scrollDelta.dy;
                        final dx = signal.scrollDelta.dx;
                        final delta = dy.abs() > dx.abs() ? dy : dx;
                        final next = (_ctrl.offset + delta).clamp(
                          0.0,
                          _ctrl.position.maxScrollExtent,
                        );
                        _ctrl.jumpTo(next);
                      }
                    },
                    child: ListView.separated(
                    controller: _ctrl,
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.pageNumbers.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: _itemSpacing),
                    itemBuilder: (_, i) {
                      // n = global 1-based page number (used for navigation
                      // and right-click menu); displayLabel = position
                      // within the chapter (1..N). Showing the chapter
                      // position avoids confusing "gaps" in the displayed
                      // numbers when a chapter's pages are not contiguous
                      // in the overall notebook (e.g. simulations 185–207
                      // followed by 212+ when 208–211 belong elsewhere).
                      final n = widget.pageNumbers[i];
                      final selected = n == widget.currentPage;
                      final isPrevious = !selected &&
                          widget.previousPage != null &&
                          n == widget.previousPage;
                      final displayLabel = i + 1;
                      return _PageThumb(
                        number: displayLabel,
                        selected: selected,
                        previous: isPrevious,
                        marked: widget.markedPages.contains(n),
                        preview: widget.pagePreview?.call(n),
                        globalPageNumber: n,
                        onTap: () => widget.onPageTap(n),
                        onSecondary: widget.onPageSecondary == null
                            ? null
                            : (pos) => widget.onPageSecondary!(n, pos),
                      );
                    },
                  ),
                  ),
          ),
          SizedBox(width: isCompact ? 6 : 12),
          if (isCompact)
            Tooltip(
              message: l10n.chromeAllPages,
              waitDuration: const Duration(milliseconds: 400),
              child: HwButton.icon(
                icon: const HwIcon('grid', size: 14),
                onPressed: widget.onAllPagesTap,
              ),
            )
          else
            HwButton(
              leading: const HwIcon('grid', size: 14),
              label: l10n.chromeAllPages,
              onPressed: widget.onAllPagesTap,
            ),
          if (widget.onCollapse != null) ...[
            const SizedBox(width: 6),
            Tooltip(
              message: l10n.chromeHidePageBar,
              waitDuration: const Duration(milliseconds: 400),
              child: HwButton.icon(
                icon: const HwIcon('chevron-down', size: 14),
                onPressed: widget.onCollapse,
              ),
            ),
          ],
        ],
      ),
    );
    });
  }
}

class _ChapterPullDown extends StatelessWidget {
  final String label;
  final double maxWidth;
  final ValueChanged<Rect>? onTap;
  const _ChapterPullDown(
      {required this.label, required this.maxWidth, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return Builder(builder: (ctx) {
      void open() {
        final box = ctx.findRenderObject() as RenderBox?;
        if (box == null || !box.hasSize || onTap == null) return;
        onTap!(box.localToGlobal(Offset.zero) & box.size);
      }

      return ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Material(
          color: p.paper2,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: onTap == null ? null : open,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.ink1)),
                  ),
                  const SizedBox(width: 4),
                  HwIcon('chevron-down', size: 12, color: p.ink2),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Thin collapsed placeholder shown in place of [HwBottomPageStrip] once
/// the user hides it — a one-tap handle to bring it back, so hiding the
/// strip never costs more than a tap to undo.
class HwPageStripHandle extends StatelessWidget {
  final VoidCallback onExpand;
  const HwPageStripHandle({super.key, required this.onExpand});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.chromeShowPageBar,
      child: Tooltip(
        message: l10n.chromeShowPageBar,
        waitDuration: const Duration(milliseconds: 400),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onExpand,
            child: Container(
              height: 16,
              width: double.infinity,
              decoration: BoxDecoration(
                color: p.paper0,
                border: Border(top: BorderSide(color: p.paper3)),
              ),
              child: Center(
                child: HwIcon('chevron-up', size: 12, color: p.ink2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Single thumbnail in the bottom strip — renders a mini ruled "page" so the
/// strip reads as content rather than empty boxes.
class _PageThumb extends StatelessWidget {
  /// Label shown inside the thumbnail (chapter-local position, 1..N).
  final int number;
  /// Real notebook page number (1-based) — used only for the tooltip
  /// so the user can still find the page in the global numbering.
  final int? globalPageNumber;
  final bool selected;
  /// Highlights the page the user was on right before the current one,
  /// so they can flip back with a single tap.
  final bool previous;
  /// Holds a find match.
  final bool marked;

  /// The page's picture; the mini ruled sketch when null.
  final Widget? preview;
  final VoidCallback onTap;
  /// Right-click / long-press → contextual menu. Receives the global
  /// pointer position so the caller can anchor the menu correctly.
  final void Function(Offset globalPosition)? onSecondary;
  const _PageThumb({
    required this.number,
    required this.selected,
    required this.onTap,
    this.previous = false,
    this.marked = false,
    this.preview,
    this.globalPageNumber,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final tooltip = previous
        ? l10n.chromePrevPageTooltip(number)
        : (globalPageNumber != null && globalPageNumber != number
            ? l10n.chromePageOfChapterTooltip(number, globalPageNumber!)
            : l10n.chromePageTooltip(number));
    final Color borderColor;
    final double borderWidth;
    if (selected) {
      borderColor = p.accent;
      borderWidth = 1.8;
    } else if (previous) {
      borderColor = p.accentDeep;
      borderWidth = 1.6;
    } else {
      borderColor = p.paper3;
      borderWidth = 1;
    }
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        onSecondaryTapDown: onSecondary == null
            ? null
            : (d) => onSecondary!(d.globalPosition),
        onLongPressStart: onSecondary == null
            ? null
            : (d) => onSecondary!(d.globalPosition),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 50,
          decoration: BoxDecoration(
            color: previous && !selected ? p.accentSoft : p.paper0,
            border: Border.all(
              color: borderColor,
              width: borderWidth,
            ),
            borderRadius: BorderRadius.circular(3),
            boxShadow: selected ? hwShadow1(p) : null,
          ),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: preview != null
                          ? const EdgeInsets.fromLTRB(2, 2, 2, 1)
                          : const EdgeInsets.fromLTRB(5, 5, 5, 2),
                      child: preview == null
                          ? CustomPaint(
                              painter: _MiniPagePainter(
                                lineColor: p.ink3.withValues(alpha: 0.5),
                                marker: marked
                                    ? p.accent.withValues(alpha: 0.55)
                                    : null,
                              ),
                            )
                          : Stack(fit: StackFit.expand, children: [
                              preview!,
                              if (marked)
                                Align(
                                  alignment: Alignment.topLeft,
                                  child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                          color: p.accent,
                                          shape: BoxShape.circle)),
                                ),
                            ]),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    alignment: Alignment.center,
                    color: selected
                        ? p.accent
                        : previous
                            ? p.accentDeep
                            : Colors.transparent,
                    child: Text(
                      number.toString(),
                      style: TextStyle(
                        fontSize: 9,
                        color: selected || previous ? p.paper0 : p.ink3,
                        fontFamily: HwTheme.fontMono,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              // "↺" badge on the previously visited page — visual cue that
              // this thumbnail is the quick way back.
              if (previous && !selected)
                Positioned(
                  top: 2,
                  right: 2,
                  child: Container(
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(
                      color: p.accentDeep,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.history_rounded,
                      size: 9,
                      color: p.paper0,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _MiniPagePainter extends CustomPainter {
  final Color lineColor;
  /// Marker swipe across the second line (a page with find matches).
  final Color? marker;
  _MiniPagePainter({required this.lineColor, this.marker});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    // 4 short ruled lines of decreasing length — mimics a written page.
    final lengths = [size.width * 0.95, size.width * 0.8, size.width * 0.6, size.width * 0.4];
    final ySpacing = size.height / (lengths.length + 1);
    for (int i = 0; i < lengths.length; i++) {
      final y = ySpacing * (i + 1);
      canvas.drawLine(Offset(0, y), Offset(lengths[i], y), paint);
    }
    final m = marker;
    if (m != null) {
      final y = ySpacing * 2;
      canvas.drawLine(
          Offset(size.width * 0.1, y),
          Offset(size.width * 0.7, y),
          Paint()
            ..color = m
            ..strokeWidth = ySpacing * 0.8
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_MiniPagePainter old) =>
      old.lineColor != lineColor || old.marker != marker;
}

// ═══════════════════════════════════════════════════════════════
//  CUSTOM COLOR PICKER DIALOG (color wheel)
// ═══════════════════════════════════════════════════════════════

/// Color picker triggered by the sweep-gradient chip in the tool popup.
/// Uses a classic color-wheel layout — a hue ring around a square that
/// drives saturation (X) and value (Y) — plus a value slider for fine
/// brightness control. Replaces an earlier 3-slider variant the user
/// found unwieldy.
Future<Color?> showHwColorPicker(BuildContext context, Color initial) {
  return showDialog<Color>(
    context: context,
    builder: (ctx) => _HwColorPickerDialog(initial: initial),
  );
}

class _HwColorPickerDialog extends StatefulWidget {
  final Color initial;
  const _HwColorPickerDialog({required this.initial});

  @override
  State<_HwColorPickerDialog> createState() => _HwColorPickerDialogState();
}

class _HwColorPickerDialogState extends State<_HwColorPickerDialog> {
  late HSVColor _hsv;
  late TextEditingController _hexCtrl;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initial);
    _hexCtrl = TextEditingController(text: _toHex(widget.initial));
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  String _toHex(Color c) {
    final argb = c.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  void _syncHexFromHsv() {
    _hexCtrl.text = _toHex(_hsv.toColor());
  }

  void _tryParseHex(String text) {
    final clean = text.trim().replaceAll('#', '');
    if (clean.length != 6) return;
    final v = int.tryParse(clean, radix: 16);
    if (v == null) return;
    setState(() {
      _hsv = HSVColor.fromColor(Color(0xFF000000 | v));
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final current = _hsv.toColor();
    final screenWidth = MediaQuery.of(context).size.width;
    final dialogWidth = math.min(300.0, screenWidth - 48);
    final wheelSize = math.min(260.0, dialogWidth - 40);
    return AlertDialog(
      backgroundColor: p.paper0,
      contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      content: SizedBox(
        width: dialogWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // ── Color wheel: hue ring + SV square at center ──
            _ColorWheel(
              size: wheelSize,
              hsv: _hsv,
              palette: p,
              onChanged: (h) => setState(() {
                _hsv = h;
                _syncHexFromHsv();
              }),
            ),
            const SizedBox(height: 12),
            // ── Value (brightness) slider — separate so users can dim
            // a saturated hue without losing position on the SV square.
            _ValueSlider(
              hsv: _hsv,
              palette: p,
              onChanged: (v) => setState(() {
                _hsv = _hsv.withValue(v);
                _syncHexFromHsv();
              }),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: current,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.paperEdge),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _hexCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.chromeHexLabel,
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: _tryParseHex,
                    onChanged: (v) {
                      if (v.replaceAll('#', '').length == 6) _tryParseHex(v);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.chromeCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(current),
          child: Text(l10n.chromeApply),
        ),
      ],
    );
  }
}

/// Color wheel: hue ring on the outside, saturation/value square in the
/// middle. Dragging on the ring sets hue; dragging inside the square
/// sets (saturation, value). Both gestures live in one widget so the
/// pointer naturally hands off when the user slides from one to the
/// other.
class _ColorWheel extends StatelessWidget {
  final double size;
  final HSVColor hsv;
  final HwPalette palette;
  final ValueChanged<HSVColor> onChanged;
  const _ColorWheel({
    required this.size,
    required this.hsv,
    required this.palette,
    required this.onChanged,
  });

  static const double _ringThickness = 28;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) => _handlePointer(d.localPosition),
        onPanUpdate: (d) => _handlePointer(d.localPosition),
        onTapDown: (d) => _handlePointer(d.localPosition),
        child: CustomPaint(
          painter: _ColorWheelPainter(
            hsv: hsv,
            ringThickness: _ringThickness,
            indicatorFill: palette.paper0,
            indicatorOutline: palette.ink0,
            neutralStroke: palette.ink2,
          ),
        ),
      ),
    );
  }

  void _handlePointer(Offset local) {
    final center = Offset(size / 2, size / 2);
    final outerR = size / 2;
    final innerR = outerR - _ringThickness;
    final v = local - center;
    final dist = v.distance;

    if (dist >= innerR - 4) {
      // On (or near) the hue ring — set hue from polar angle.
      final angle = math.atan2(v.dy, v.dx); // -pi..pi, 0 = +x axis
      // Map so 0° = red at the right (standard wheel orientation).
      final degRaw = angle * 180.0 / math.pi;
      final deg = (degRaw + 360) % 360;
      onChanged(hsv.withHue(deg));
      return;
    }

    // Otherwise we're in the SV square inscribed in the inner circle.
    final squareHalf = innerR / math.sqrt2; // largest square inside circle
    final sx = (local.dx - (center.dx - squareHalf)) / (squareHalf * 2);
    final sy = (local.dy - (center.dy - squareHalf)) / (squareHalf * 2);
    final s = sx.clamp(0.0, 1.0);
    final val = (1.0 - sy).clamp(0.0, 1.0);
    onChanged(hsv.withSaturation(s).withValue(val));
  }
}

class _ColorWheelPainter extends CustomPainter {
  final HSVColor hsv;
  final double ringThickness;
  /// Indicator-dot fill ring (paper0) + its thin outline (ink0) — keeps the
  /// hue/SV markers visible against any wheel colour in either theme.
  final Color indicatorFill;
  final Color indicatorOutline;
  /// Neutral stroke used where a low-contrast hairline reads better than a
  /// pure black/white edge.
  final Color neutralStroke;
  _ColorWheelPainter({
    required this.hsv,
    required this.ringThickness,
    required this.indicatorFill,
    required this.indicatorOutline,
    required this.neutralStroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = math.min(size.width, size.height) / 2;
    final innerR = outerR - ringThickness;

    // ── Hue ring ──
    final ringRect = Rect.fromCircle(
      center: center,
      radius: outerR - ringThickness / 2,
    );
    final hueGradient = const SweepGradient(
      colors: [
        Color(0xFFFF0000),
        Color(0xFFFFFF00),
        Color(0xFF00FF00),
        Color(0xFF00FFFF),
        Color(0xFF0000FF),
        Color(0xFFFF00FF),
        Color(0xFFFF0000),
      ],
    );
    final ringPaint = Paint()
      ..shader = hueGradient.createShader(
        Rect.fromCircle(center: center, radius: outerR),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringThickness;
    canvas.drawArc(ringRect, 0, 2 * math.pi, false, ringPaint);

    // ── Hue indicator dot on the ring ──
    final hueRad = hsv.hue * math.pi / 180;
    final hueR = outerR - ringThickness / 2;
    final hueDot = center + Offset(math.cos(hueRad), math.sin(hueRad)) * hueR;
    canvas.drawCircle(
      hueDot,
      ringThickness / 2 - 2,
      Paint()
        ..color = indicatorFill
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(
      hueDot,
      ringThickness / 2 - 2,
      Paint()
        ..color = indicatorOutline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // ── SV square inscribed in the inner circle ──
    final half = innerR / math.sqrt2;
    final square = Rect.fromCenter(
      center: center,
      width: half * 2,
      height: half * 2,
    );
    // Base color = pure hue (S=1, V=1).
    final pureHue = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    // Horizontal: white → pure hue (saturation).
    final satShader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [Colors.white, pureHue],
    ).createShader(square);
    canvas.drawRect(square, Paint()..shader = satShader);
    // Vertical: transparent → black (value).
    final valShader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Colors.transparent, Colors.black],
    ).createShader(square);
    canvas.drawRect(square, Paint()..shader = valShader);

    // SV indicator inside the square.
    final sx = square.left + hsv.saturation * square.width;
    final sy = square.top + (1.0 - hsv.value) * square.height;
    canvas.drawCircle(
      Offset(sx, sy),
      7,
      Paint()
        ..color = indicatorFill
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    canvas.drawCircle(
      Offset(sx, sy),
      7,
      Paint()
        ..color = indicatorOutline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_ColorWheelPainter old) =>
      old.hsv != hsv ||
      old.ringThickness != ringThickness ||
      old.indicatorFill != indicatorFill ||
      old.indicatorOutline != indicatorOutline ||
      old.neutralStroke != neutralStroke;
}

/// Brightness slider — pure hue at S=current on the right, fades to
/// black on the left. Separate from the SV square so dragging value
/// doesn't lose the saturation position.
class _ValueSlider extends StatelessWidget {
  final HSVColor hsv;
  final HwPalette palette;
  final ValueChanged<double> onChanged;
  const _ValueSlider(
      {required this.hsv, required this.palette, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final width = constraints.maxWidth;
        void onTouch(Offset local) {
          final v = (local.dx / width).clamp(0.0, 1.0);
          onChanged(v);
        }

        final fullColor = hsv.withValue(1).toColor();
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) => onTouch(d.localPosition),
          onPanUpdate: (d) => onTouch(d.localPosition),
          onTapDown: (d) => onTouch(d.localPosition),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 18,
                decoration: BoxDecoration(
                  // Left endpoint stays black: it is the value=0 anchor of
                  // the brightness gradient, not decorative chrome.
                  gradient: LinearGradient(colors: [Colors.black, fullColor]),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: palette.ink2),
                ),
              ),
              Positioned(
                left: (hsv.value.clamp(0.0, 1.0) * width) - 8,
                child: IgnorePointer(
                  child: Container(
                    width: 16,
                    height: 22,
                    decoration: BoxDecoration(
                      color: palette.paper0,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: palette.ink0, width: 1),
                      boxShadow: hwShadow1(palette),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}



/// Two-segment switch for what a finger does on a touch screen: moves the
/// page (hand) or writes (pen). The current segment is filled; tapping the
/// other reports whether the finger should now write.
class _FingerModeToggle extends StatelessWidget {
  const _FingerModeToggle({
    required this.touchDraws,
    required this.compact,
    required this.onSelect,
    required this.movesTooltip,
    required this.writesTooltip,
  });

  final bool touchDraws;

  /// Narrow bar: only the current state, as one button that flips it.
  final bool compact;
  final ValueChanged<bool> onSelect;
  final String movesTooltip;
  final String writesTooltip;

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    Widget segment(String icon, bool writes, String tip) {
      final active = touchDraws == writes;
      return Tooltip(
          message: tip,
          waitDuration: const Duration(milliseconds: 400),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: active ? null : () => onSelect(writes),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: active ? p.accentSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(HwTheme.rSm),
              ),
              child: Center(
                child: HwIcon(icon,
                    size: 16, color: active ? p.accentDeep : p.ink2),
              ),
            ),
          ),
        );
    }

    if (compact) {
      return Tooltip(
        message: touchDraws ? writesTooltip : movesTooltip,
        waitDuration: const Duration(milliseconds: 400),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(!touchDraws),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(HwTheme.rSm + 1),
            ),
            child: Center(
              child: HwIcon(touchDraws ? 'pen' : 'hand',
                  size: 16, color: p.accentDeep),
            ),
          ),
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: p.paper2,
        borderRadius: BorderRadius.circular(HwTheme.rSm + 2),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        segment('hand', false, movesTooltip),
        segment('pen', true, writesTooltip),
      ]),
    );
  }
}

/// Pan that starts before a scroll view's drag would: on a small phone the
/// tools scroll inside the dock, and the grip must still move it.
class _GripRecognizer extends PanGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
          PointerDeviceKind pointerDeviceKind, double? deviceTouchSlop) =>
      globalDistanceMoved.abs() > 4;
}
