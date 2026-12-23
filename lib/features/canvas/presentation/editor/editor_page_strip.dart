// The page chip with its pages panel, and the pages pinned beside the page.
// Nothing for an infinite scratch page.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/features/canvas/presentation/editor/dark_page.dart';

import 'package:abelnotes/core/platform/touch_platform.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/features/canvas/data/render_engine.dart';
import 'package:abelnotes/features/canvas/data/thumbnail_simplify.dart';
import 'package:abelnotes/features/search/notebook_find_bar.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

/// Wide enough to pin the pages beside the page (iPad landscape, desktop).
bool pageRailFits(BuildContext context) =>
    !isPhoneLayout(context) && MediaQuery.sizeOf(context).width >= 900;

/// What the page chip, its panel and the side column are built from.
class _EditorPages {
  const _EditorPages({
    required this.find,
    required this.chapterLabel,
    required this.chapterShortLabel,
    required this.onChapterTap,
    required this.onPageSecondary,
    required this.onAllPagesTap,
  });

  final NotebookFindController find;
  final String Function(CanvasState state) chapterLabel;
  final String? Function(CanvasState state) chapterShortLabel;
  final ValueChanged<Rect> onChapterTap;
  final void Function(int pageNumber, Offset globalPosition) onPageSecondary;
  final VoidCallback onAllPagesTap;

  /// Null for an infinite scratch page or no notebook.
  CanvasState? watch(WidgetRef ref) {
    final isScratch =
        ref.watch(canvasProvider.select((s) => s?.isScratch ?? false));
    // The inputs; the page lists are derived from them below.
    ref.watch(canvasProvider.select((s) => s == null
        ? null
        : (
            s.document,
            s.activeChapterId,
            s.currentPageIndex,
            s.previousPageIndex,
            s.metadata.chapters,
          )));
    final state = ref.read(canvasProvider);
    if (state == null || isScratch) return null;
    return state;
  }

  HwPagesModel model(BuildContext context, WidgetRef ref, CanvasState state) {
    final notifier = ref.read(canvasProvider.notifier);
    final dark = ref.watch(appSettingsProvider.select((s) => s.darkPage));
    final chapters = state.metadata.chapters.length > 1;
    return HwPagesModel(
      markedPages: find.isOpen
          ? {for (final i in find.pagesWithMatches) i + 1}
          : const {},
      // One chapter is no choice to offer; more are added in the Pages grid.
      chapterLabel: chapters ? chapterLabel(state) : null,
      chapterShortLabel: chapters ? chapterShortLabel(state) : null,
      onChapterTap: onChapterTap,
      // Only pages of the active chapter (or all when no filter is active).
      pageNumbers: [for (final i in state.filteredPageIndices) i + 1],
      // Thumbnails look like the pages: dark when the page is.
      pagePreview: (n) => DarkPage(
          on: dark, child: _preview(state, n - 1)),
      currentPage: state.currentPageIndex + 1,
      previousPage: (() {
        final prev = state.previousPageIndex;
        if (prev == null) return null;
        if (prev < 0 || prev >= state.document.pages.length) return null;
        return prev + 1;
      })(),
      onPageTap: (n) => notifier.goToPage(n - 1),
      onPageSecondary: onPageSecondary,
      onAllPagesTap: onAllPagesTap,
      // The tile sits after the last page shown, so that is where it adds.
      onAddPage: notifier.editBlocked
          ? null
          : () {
              final shown = ref.read(canvasProvider)?.filteredPageIndices ??
                  const <int>[];
              if (shown.isEmpty) {
                notifier.addPage();
              } else {
                notifier.insertPageAt(shown.last + 1);
              }
            },
    );
  }
}

Widget _preview(CanvasState state, int i) =>
    i < 0 || i >= state.document.pages.length
        ? const SizedBox.shrink()
        : PageThumb(fileName: state.document.pages[i].fileName);

/// The pages pinned as a column beside the page, on wide screens.
class EditorPageRail extends ConsumerWidget {
  const EditorPageRail({
    super.key,
    required this.palmActive,
    required this.find,
    required this.chapterLabel,
    required this.chapterShortLabel,
    required this.onChapterTap,
    required this.onPageSecondary,
    required this.onAllPagesTap,
  });

  final NotebookFindController find;
  final String Function(CanvasState state) chapterLabel;
  final String? Function(CanvasState state) chapterShortLabel;
  final ValueChanged<Rect> onChapterTap;
  final void Function(int pageNumber, Offset globalPosition) onPageSecondary;
  final VoidCallback onAllPagesTap;

  /// The pen is writing: finger taps on the pages are palms.
  final bool Function() palmActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinned = ref.watch(appSettingsProvider.select((s) => s.pageRail));
    if (!pinned || !pageRailFits(context)) return const SizedBox.shrink();
    final pages = _EditorPages(
        find: find,
        chapterLabel: chapterLabel,
        chapterShortLabel: chapterShortLabel,
        onChapterTap: onChapterTap,
        onPageSecondary: onPageSecondary,
        onAllPagesTap: onAllPagesTap);
    final state = pages.watch(ref);
    if (state == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: find,
      builder: (_, __) => HwPalmShield(
        palmActive: palmActive,
        child: HwPageRail(
          model: pages.model(context, ref, state),
          onUnpin: () =>
              ref.read(appSettingsProvider.notifier).setPageRail(false),
        ),
      ),
    );
  }
}

/// The `‹ 4 / 8 ›` chip over the page's bottom-left corner and the pages
/// panel it opens; nothing while the pages are pinned beside the page.
class EditorPageChip extends ConsumerStatefulWidget {
  const EditorPageChip({
    super.key,
    required this.palmActive,
    required this.find,
    required this.chapterLabel,
    required this.chapterShortLabel,
    required this.onChapterTap,
    required this.onPageSecondary,
    required this.onAllPagesTap,
    required this.bottom,
    required this.panelOpen,
  });

  final NotebookFindController find;
  final String Function(CanvasState state) chapterLabel;
  final String? Function(CanvasState state) chapterShortLabel;
  final ValueChanged<Rect> onChapterTap;
  final void Function(int pageNumber, Offset globalPosition) onPageSecondary;
  final VoidCallback onAllPagesTap;

  /// The pen is writing: finger taps on the chip are palms.
  final bool Function() palmActive;

  /// Gap below the chip, clear of the dock.
  final double bottom;

  /// The pages panel is shown; the screen's Back and Escape close it too.
  final ValueNotifier<bool> panelOpen;

  @override
  ConsumerState<EditorPageChip> createState() => _EditorPageChipState();
}

class _EditorPageChipState extends ConsumerState<EditorPageChip> {
  bool get _open => widget.panelOpen.value;

  void _close() => widget.panelOpen.value = false;

  @override
  Widget build(BuildContext context) {
    final wide = pageRailFits(context);
    final pinned = ref.watch(appSettingsProvider.select((s) => s.pageRail));
    final pages = _EditorPages(
        find: widget.find,
        chapterLabel: widget.chapterLabel,
        chapterShortLabel: widget.chapterShortLabel,
        onChapterTap: widget.onChapterTap,
        onPageSecondary: widget.onPageSecondary,
        onAllPagesTap: widget.onAllPagesTap);
    final state = pages.watch(ref);
    if (state == null || (pinned && wide)) return const SizedBox.shrink();
    final size = MediaQuery.sizeOf(context);
    // Narrow: a grid; a row would show three pages.
    final narrow = isPhoneLayout(context) || size.width < 600;
    return ListenableBuilder(
      listenable: Listenable.merge([widget.find, widget.panelOpen]),
      builder: (_, __) {
        final model = pages.model(context, ref, state);
        // The shield covers the controls only: over the whole area it would
        // sit between the pen and the page.
        Widget shield(Widget child) =>
            HwPalmShield(palmActive: widget.palmActive, child: child);
        return Stack(children: [
          if (_open)
            // A tap beside the panel closes it, as for the tool popups.
            Positioned.fill(
              child: shield(Builder(
                builder: (context) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: HwPalmShield.guard(context, _close),
                ),
              )),
            ),
          if (_open)
            Positioned(
              left: 12,
              bottom: widget.bottom + 52,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: narrow
                      ? math.min(360, size.width - 24)
                      : math.min(820, size.width - 24),
                  maxHeight: math.max(160, size.height * 0.6),
                ),
                child: shield(HwPagePanel(
                  model: model,
                  strip: !narrow,
                  onDone: _close,
                  onPin: wide
                      ? () {
                          _close();
                          ref.read(appSettingsProvider.notifier).setPageRail(true);
                        }
                      : null,
                )),
              ),
            ),
          Positioned(
            left: 12,
            bottom: widget.bottom,
            child: shield(HwPageChip(
              model: model,
              open: _open,
              onOpen: () => widget.panelOpen.value = !_open,
            )),
          ),
        ]);
      },
    );
  }
}

/// A page drawn small, as it is now. Redrawn once the ink on it rests, never
/// at every stroke: the drawing would compete with the pen.
class PageThumb extends ConsumerStatefulWidget {
  const PageThumb({super.key, required this.fileName});
  final String fileName;

  @visibleForTesting
  static const rest = Duration(milliseconds: 600);

  @override
  ConsumerState<PageThumb> createState() => _PageThumbState();
}

class _PageThumbState extends ConsumerState<PageThumb> {
  /// What is drawn; null for a page that is not in memory.
  PageData? _page;
  Map<String, ui.Image>? _images;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _take(ref.read(canvasProvider));
  }

  @override
  void didUpdateWidget(covariant PageThumb old) {
    super.didUpdateWidget(old);
    if (old.fileName != widget.fileName) _take(ref.read(canvasProvider));
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _take(CanvasState? s) {
    _wait?.cancel();
    _wait = null;
    _page = s?.pages[widget.fileName];
    _images = s?.imageCache;
  }

  void _follow(CanvasState? before, CanvasState? s) {
    final page = s?.pages[widget.fileName];
    // By identity: comparing the ink itself would cost more than drawing it.
    if (identical(page, before?.pages[widget.fileName]) &&
        identical(s?.imageCache, before?.imageCache)) {
      return;
    }
    // Into or out of memory: at once, nobody is writing there.
    if (page == null || _page == null) {
      setState(() => _take(s));
      return;
    }
    _wait?.cancel();
    _wait = Timer(PageThumb.rest,
        () => setState(() => _take(ref.read(canvasProvider))));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<CanvasState?>(canvasProvider, _follow);
    final page = _page;
    if (page == null || page.width <= 0 || page.height <= 0) {
      return _diskPreview(context, ref, widget.fileName);
    }
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Center(
      child: AspectRatio(
        aspectRatio: page.width / page.height,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: Colors.white),
          child: LayoutBuilder(builder: (_, c) {
            final fit = c.maxWidth / page.width * dpr;
            return Stack(fit: StackFit.expand, children: [
              CustomPaint(
                painter: CanvasRenderEngine(
                  pageData: simplifyForPreview(page, fit),
                  zoom: 1.0,
                  panOffset: Offset.zero,
                  imageCache: _images ?? const {},
                  previewStrokes: true,
                ),
                size: Size.infinite,
              ),
              // The engine drops patterns this small: redraw them coarser.
              CustomPaint(
                painter: _PaperPatternPainter(
                  type: page.layers.background.type,
                  color: Color(page.layers.background.lineColor),
                  spacing: page.layers.background.lineSpacing > 0
                      ? page.layers.background.lineSpacing
                      : 30.0,
                  pageWidth: page.width,
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  /// A page not in memory (page residency): the raster tile
  /// [DiskPageThumbs] painted once from the store copy, or nothing — the
  /// ruled mini sketch [HwPageTile] draws for a missing page —
  /// with a request for its raster queued after the frame. Flag off:
  /// unchanged, nothing only.
  static Widget _diskPreview(BuildContext context, WidgetRef ref, String fileName) {
    if (!CanvasNotifier.pageResidency) return const SizedBox.shrink();
    final notifier = ref.read(canvasProvider.notifier);
    if (!notifier.hasPage(fileName)) return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: notifier.diskThumbs.version,
      builder: (_, __, ___) {
        final img = notifier.diskThumbs.imageFor(fileName);
        if (img == null) {
          // The widest tile's logical width at the device pixel ratio,
          // capped at 240 (the same cap the grid tiles use).
          final dpr = MediaQuery.devicePixelRatioOf(context);
          final widthPx = (72 * dpr).round().clamp(1, 240);
          // The cache is captured before the frame: the post-frame callback
          // must never touch `ref` — the strip can be rebuilt away (editor
          // closed) before it runs, and `ref.read` would then throw.
          final thumbs = notifier.diskThumbs;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            thumbs.request(fileName, widthPx);
          });
          return const SizedBox.shrink();
        }
        return Center(
          child: AspectRatio(
            aspectRatio: img.width / img.height,
            child: DecoratedBox(
              decoration: const BoxDecoration(color: Colors.white),
              child: RawImage(
                  image: img,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.low),
            ),
          ),
        );
      },
    );
  }
}

/// Faint stand-in for a page's ruling in a thumbnail: lines, grid or dots at
/// a spacing that stays visible at that size.
class _PaperPatternPainter extends CustomPainter {
  _PaperPatternPainter({
    required this.type,
    required this.color,
    required this.spacing,
    required this.pageWidth,
  });

  final String type;
  final Color color;
  final double spacing;
  final double pageWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final step = (spacing * size.width / pageWidth).clamp(4.5, 12.0);
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 0.7;
    switch (type) {
      case 'lined':
      case 'lined_wide':
      case 'lined_narrow':
        for (var y = step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case 'grid':
        for (var y = step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
        for (var x = step; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
      case 'dotted':
        for (var y = step; y < size.height; y += step) {
          for (var x = step; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), 0.6, paint);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_PaperPatternPainter old) =>
      old.type != type || old.color != color || old.spacing != spacing;
}
