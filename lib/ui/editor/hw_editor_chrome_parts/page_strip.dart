part of '../hw_editor_chrome.dart';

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