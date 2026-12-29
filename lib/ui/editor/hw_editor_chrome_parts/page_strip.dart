part of '../hw_editor_chrome.dart';

/// Drops finger taps on the page controls while the pen is writing: a palm
/// resting on the chip or the column must not turn the page.
class HwPalmShield extends StatefulWidget {
  final bool Function() palmActive;
  final Widget child;
  const HwPalmShield({super.key, required this.palmActive, required this.child});

  /// The touch now on the controls is a palm.
  static bool isPalm(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PalmScope>()?.state._palm ?? false;

  /// [onTap], skipped when the touch that led to it was a palm.
  static VoidCallback? guard(BuildContext context, VoidCallback? onTap) {
    if (onTap == null) return null;
    return () {
      if (!isPalm(context)) onTap();
    };
  }

  @override
  State<HwPalmShield> createState() => _HwPalmShieldState();
}

class _HwPalmShieldState extends State<HwPalmShield> {
  bool _palm = false;

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) =>
            _palm = e.kind == PointerDeviceKind.touch && widget.palmActive(),
        child: _PalmScope(state: this, child: widget.child),
      );
}

class _PalmScope extends InheritedWidget {
  final _HwPalmShieldState state;
  const _PalmScope({required this.state, required super.child});
  @override
  bool updateShouldNotify(_PalmScope old) => false;
}

/// What the page chip, its panel and the side column show: the pages of the
/// active chapter, which one is open and how each looks.
class HwPagesModel {
  /// 1-based page numbers shown (the active chapter, or all pages).
  final List<int> pageNumbers;

  /// 1-based number of the open page; may be outside [pageNumbers].
  final int currentPage;

  /// The page visited right before, for a one-tap way back.
  final int? previousPage;

  /// Pages holding find matches.
  final Set<int> markedPages;

  /// The picture of a page (1-based) for its tile.
  final Widget Function(int pageNumber)? pagePreview;

  /// Chapter switcher label when there is more than one chapter.
  final String? chapterLabel;
  final String? chapterShortLabel;
  final ValueChanged<Rect>? onChapterTap;

  final ValueChanged<int> onPageTap;
  final void Function(int pageNumber, Offset globalPosition)? onPageSecondary;
  final VoidCallback onAllPagesTap;

  /// Null where pages cannot be added (view-only).
  final VoidCallback? onAddPage;

  const HwPagesModel({
    required this.pageNumbers,
    required this.currentPage,
    this.previousPage,
    this.markedPages = const {},
    this.pagePreview,
    this.chapterLabel,
    this.chapterShortLabel,
    this.onChapterTap,
    required this.onPageTap,
    this.onPageSecondary,
    required this.onAllPagesTap,
    this.onAddPage,
  });

  /// Position of the open page in [pageNumbers] (1-based), 0 when outside.
  int get position => pageNumbers.indexOf(currentPage) + 1;
}

/// The floating `‹ 4 / 8 ›` pill: steps one page either way, and its number
/// opens the pages panel.
class HwPageChip extends StatelessWidget {
  final HwPagesModel model;
  final bool open;
  final VoidCallback onOpen;

  const HwPageChip(
      {super.key, required this.model, required this.open, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final pages = model.pageNumbers;
    final at = pages.indexOf(model.currentPage);
    final total = pages.length;
    return HwGlass(
      borderRadius: BorderRadius.circular(999),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        HwButton.icon(
          icon: const HwIcon('chevron-left', size: 14),
          tooltip: l10n.chromePrevPage,
          onPressed: HwPalmShield.guard(context,
              at > 0 ? () => model.onPageTap(pages[at - 1]) : null),
        ),
        Semantics(
          button: true,
          label: l10n.chromeAllPages,
          child: Tooltip(
            message: l10n.chromeAllPages,
            waitDuration: const Duration(milliseconds: 400),
            child: Material(
              color: open ? p.accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: HwPalmShield.guard(context, onOpen),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text(
                    l10n.chromePageIndicator(
                        (at < 0 ? '–' : '${at + 1}')
                            .padLeft(total.toString().length, ' '),
                        total),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: open ? p.accent : p.ink1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        HwButton.icon(
          icon: const HwIcon('chevron-right', size: 14),
          tooltip: l10n.chromeNextPage,
          onPressed: HwPalmShield.guard(
              context,
              at >= 0 && at < total - 1
                  ? () => model.onPageTap(pages[at + 1])
                  : null),
        ),
      ]),
    );
  }
}

/// The pages above the chip: a grid on narrow screens, a strip on wide ones,
/// with adding a page, the full pages view and (wide) pinning beside the page.
class HwPagePanel extends StatefulWidget {
  final HwPagesModel model;

  /// A row of pages (tablet, desktop) instead of a grid (phone).
  final bool strip;

  /// Turns the pages into a column beside the page; null where it can't.
  final VoidCallback? onPin;

  /// Closes the panel after a page is chosen.
  final VoidCallback onDone;

  const HwPagePanel({
    super.key,
    required this.model,
    required this.strip,
    this.onPin,
    required this.onDone,
  });

  @override
  State<HwPagePanel> createState() => _HwPagePanelState();
}

class _HwPagePanelState extends State<HwPagePanel> {
  final _ctrl = ScrollController();

  static const double _stripTile = 62;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
  }

  void _scrollToCurrent() {
    if (!_ctrl.hasClients) return;
    final i = widget.model.position - 1;
    if (i < 0) return;
    final pos = _ctrl.position;
    final double target;
    if (widget.strip) {
      const stride = _stripTile + 10;
      target = i * stride - (pos.viewportDimension - _stripTile) / 2;
    } else {
      const perRow = 4;
      final rowH = pos.maxScrollExtent <= 0
          ? 1.0
          : (pos.maxScrollExtent + pos.viewportDimension) /
              ((widget.model.pageNumbers.length + 1 + perRow - 1) ~/ perRow);
      target = (i ~/ perRow) * rowH - pos.viewportDimension / 2 + rowH / 2;
    }
    _ctrl.jumpTo(target.clamp(0.0, pos.maxScrollExtent).toDouble());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _tap(int n) {
    widget.model.onPageTap(n);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final m = widget.model;
    Widget tile(int i, double w) => HwPageTile(
          width: w,
          model: m,
          index: i,
          onTap: () => _tap(m.pageNumbers[i]),
        );
    final add = m.onAddPage == null
        ? null
        : _AddPageTile(
            width: _stripTile,
            onTap: () {
              m.onAddPage!();
              widget.onDone();
            });
    final actions = [
      HwButton.icon(
        icon: const HwIcon('grid', size: 16),
        tooltip: l10n.chromeAllPages,
        onPressed: () {
          widget.onDone();
          m.onAllPagesTap();
        },
      ),
      if (widget.onPin != null)
        HwButton.icon(
          icon: const HwIcon('side-panel', size: 16),
          tooltip: l10n.chromePinPages,
          onPressed: widget.onPin,
        ),
    ];
    final chapter = m.chapterLabel == null || m.chapterLabel!.isEmpty
        ? null
        : _ChapterPullDown(
            label: widget.strip
                ? m.chapterLabel!
                : (m.chapterShortLabel ?? m.chapterLabel!),
            maxWidth: widget.strip ? 220 : 180,
            onTap: m.onChapterTap,
          );
    final empty = m.pageNumbers.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.chromeNoPages,
                style: TextStyle(fontSize: 12, color: p.ink2)))
        : null;
    return HwGlass(
      strong: true,
      borderRadius: BorderRadius.circular(18),
      padding: const EdgeInsets.all(10),
      child: widget.strip
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              if (chapter != null)
                Align(alignment: Alignment.centerLeft, child: chapter),
              if (chapter != null) const SizedBox(height: 8),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: SizedBox(
                    height: _stripTile * 1.3 +
                        4 +
                        MediaQuery.textScalerOf(context).scale(11) * 1.5 +
                        6,
                    child: empty ??
                        ListView.separated(
                          controller: _ctrl,
                          // Fewer unseen pages to build as the panel opens.
                          cacheExtent: _stripTile,
                          shrinkWrap: true,
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.all(3),
                          itemCount: m.pageNumbers.length + (add == null ? 0 : 1),
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (_, i) => i < m.pageNumbers.length
                              ? tile(i, _stripTile)
                              : add!,
                        ),
                  ),
                ),
                Container(
                  width: 1,
                  height: _stripTile * 1.3 - 10,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: p.glassLine,
                ),
                Column(mainAxisSize: MainAxisSize.min, children: actions),
              ]),
            ])
          : Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                if (chapter != null) Flexible(child: chapter),
                const Spacer(),
                ...actions,
              ]),
              const SizedBox(height: 6),
              Flexible(
                child: empty ??
                    LayoutBuilder(builder: (context, c) {
                      // Row height from the tile width and the number under
                      // it, so large text never overflows the cell.
                      final w = (c.maxWidth - 6 - 3 * 10) / 4;
                      final label =
                          MediaQuery.textScalerOf(context).scale(11) * 1.5;
                      return GridView.builder(
                        controller: _ctrl,
                        cacheExtent: _stripTile,
                        shrinkWrap: true,
                        padding: const EdgeInsets.all(3),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          mainAxisExtent: w * 1.3 + 4 + label,
                        ),
                        itemCount:
                            m.pageNumbers.length + (add == null ? 0 : 1),
                        itemBuilder: (_, i) => i < m.pageNumbers.length
                            ? tile(i, w)
                            : Align(
                                alignment: Alignment.topCenter,
                                child: _AddPageTile(width: w, onTap: add!.onTap)),
                      );
                    }),
              ),
            ]),
    );
  }
}

/// The pages as a column beside the page, pinned from the panel.
class HwPageRail extends StatefulWidget {
  final HwPagesModel model;
  final VoidCallback onUnpin;

  const HwPageRail({super.key, required this.model, required this.onUnpin});

  static const double width = 112;

  @override
  State<HwPageRail> createState() => _HwPageRailState();
}

class _HwPageRailState extends State<HwPageRail> {
  final _ctrl = ScrollController();
  static const double _tile = 72;
  // Tile, number under it and gap; set from the text size in build.
  double _stride = _tile * 1.3 + 22 + 12;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
  }

  @override
  void didUpdateWidget(covariant HwPageRail old) {
    super.didUpdateWidget(old);
    if (old.model.currentPage != widget.model.currentPage ||
        old.model.pageNumbers.length != widget.model.pageNumbers.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
    }
  }

  void _scrollToCurrent() {
    if (!_ctrl.hasClients) return;
    final i = widget.model.position - 1;
    if (i < 0) return;
    final pos = _ctrl.position;
    final top = i * _stride, bottom = top + _stride;
    // Only when the open page is out of sight: no jump while browsing.
    if (top >= pos.pixels && bottom <= pos.pixels + pos.viewportDimension) return;
    final target = top - (pos.viewportDimension - _stride) / 2;
    _ctrl.animateTo(target.clamp(0.0, pos.maxScrollExtent).toDouble(),
        duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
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
    final m = widget.model;
    final count = m.pageNumbers.length + (m.onAddPage == null ? 0 : 1);
    _stride =
        _tile * 1.3 + 4 + MediaQuery.textScalerOf(context).scale(11) * 1.5 + 14;
    return Container(
      width: HwPageRail.width,
      decoration: BoxDecoration(
        color: p.paper0,
        border: Border(right: BorderSide(color: p.glassLine)),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            HwButton.icon(
              icon: const HwIcon('grid', size: 16),
              tooltip: l10n.chromeAllPages,
              onPressed: m.onAllPagesTap,
            ),
            HwButton.icon(
              icon: const HwIcon('chevron-left', size: 16),
              tooltip: l10n.chromeUnpinPages,
              onPressed: widget.onUnpin,
            ),
          ]),
        ),
        if (m.chapterLabel != null && m.chapterLabel!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
            child: _ChapterPullDown(
              label: m.chapterShortLabel ?? m.chapterLabel!,
              maxWidth: HwPageRail.width - 12,
              onTap: m.onChapterTap,
            ),
          ),
        Expanded(
          child: m.pageNumbers.isEmpty
              ? Center(
                  child: Text(l10n.chromeNoPages,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: p.ink2)))
              : ListView.builder(
                    controller: _ctrl,
                    padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
                    itemCount: count,
                    itemExtent: _stride,
                    itemBuilder: (_, i) => Align(
                      alignment: Alignment.topCenter,
                      child: i < m.pageNumbers.length
                          ? HwPageTile(
                              width: _tile,
                              model: m,
                              index: i,
                              onTap: () => m.onPageTap(m.pageNumbers[i]))
                          : _AddPageTile(width: _tile, onTap: m.onAddPage!),
                    ),
                  ),
        ),
      ]),
    );
  }
}

/// One page: its picture with a thin accent outline when open, the number
/// (chapter position) underneath.
class HwPageTile extends StatelessWidget {
  final HwPagesModel model;

  /// Position in [HwPagesModel.pageNumbers].
  final int index;
  final double width;
  final VoidCallback onTap;

  const HwPageTile({
    super.key,
    required this.model,
    required this.index,
    required this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final n = model.pageNumbers[index];
    final number = index + 1;
    final selected = n == model.currentPage;
    final previous = !selected && n == model.previousPage;
    final marked = model.markedPages.contains(n);
    final preview = model.pagePreview?.call(n);
    final tooltip = previous
        ? l10n.chromePrevPageTooltip(number)
        : (n != number
            ? l10n.chromePageOfChapterTooltip(number, n)
            : l10n.chromePageTooltip(number));
    final secondary = model.onPageSecondary;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: HwPalmShield.guard(context, onTap),
          onSecondaryTapDown:
              secondary == null ? null : (d) => secondary(n, d.globalPosition),
          onLongPressStart: secondary == null
              ? null
              : (d) {
                  if (!HwPalmShield.isPalm(context)) {
                    secondary(n, d.globalPosition);
                  }
                },
          child: SizedBox(
            width: width,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: width,
                height: width * 1.3,
                decoration: BoxDecoration(
                  color: p.paper0,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: selected
                        ? p.accent
                        : previous
                            ? p.accentDeep.withValues(alpha: 0.6)
                            : p.glassLine,
                    width: selected ? 2 : (previous ? 1.5 : 1),
                  ),
                  boxShadow: selected ? hwShadow1(p) : null,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4.5),
                  child: Stack(fit: StackFit.expand, children: [
                    if (preview != null)
                      Padding(padding: const EdgeInsets.all(1), child: preview)
                    else
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: CustomPaint(
                          painter: _MiniPagePainter(
                            lineColor: p.ink3.withValues(alpha: 0.5),
                            marker: null,
                          ),
                        ),
                      ),
                    if (marked)
                      Positioned(
                        top: 4,
                        left: 4,
                        child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: p.accent, shape: BoxShape.circle)),
                      ),
                    // The quick way back to the page visited before.
                    if (previous)
                      Positioned(
                        top: 3,
                        right: 3,
                        child: Icon(Icons.history_rounded,
                            size: 12, color: p.accentDeep),
                      ),
                  ]),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$number',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.3,
                  color: selected ? p.accent : p.ink2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A dashed empty page: adds one after the last.
class _AddPageTile extends StatelessWidget {
  final double width;
  final VoidCallback onTap;
  const _AddPageTile({required this.width, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return Tooltip(
      message: l10n.chromeAddPage,
      waitDuration: const Duration(milliseconds: 400),
      child: Semantics(
        button: true,
        label: l10n.chromeAddPage,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: HwPalmShield.guard(context, onTap),
            child: CustomPaint(
              painter: _DashedBoxPainter(color: p.ink3.withValues(alpha: 0.6)),
              child: SizedBox(
                width: width,
                height: width * 1.3,
                child: Center(child: HwIcon('plus', size: 18, color: p.ink2)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBoxPainter extends CustomPainter {
  final Color color;
  _DashedBoxPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.7), const Radius.circular(6)));
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBoxPainter old) => old.color != color;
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