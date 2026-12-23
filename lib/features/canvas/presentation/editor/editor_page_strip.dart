// The strip of page thumbnails under the page, or its handle when collapsed.
// Nothing for an infinite scratch page.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/features/canvas/presentation/editor/dark_page.dart';

import 'package:abelnotes/core/platform/touch_platform.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/features/canvas/data/render_engine.dart';
import 'package:abelnotes/features/canvas/data/thumbnail_simplify.dart';
import 'package:abelnotes/features/search/notebook_find_bar.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

class EditorPageStrip extends ConsumerWidget {
  const EditorPageStrip({
    super.key,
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isScratch =
        ref.watch(canvasProvider.select((s) => s?.isScratch ?? false));
    final phone = isPhoneLayout(context);
    final show = ref.watch(appSettingsProvider
        .select((s) => phone ? s.showPageStripPhone : s.showPageStrip));
    // The strip's inputs; the page lists are derived from them below.
    ref.watch(canvasProvider.select((s) => s == null
        ? null
        : (
            s.document,
            s.activeChapterId,
            s.currentPageIndex,
            s.previousPageIndex,
            // Thumbnails follow the ink: a commit replaces the page map.
            s.pages,
            s.imageCache,
          )));
    final state = ref.read(canvasProvider);
    // Infinite scratch canvas: no page strip chrome at all.
    if (state == null || isScratch) return const SizedBox.shrink();
    if (!show) {
      return HwPageStripHandle(
        onExpand: () =>
            ref.read(appSettingsProvider.notifier).setShowPageStrip(true, phone: phone),
      );
    }
    final notifier = ref.read(canvasProvider.notifier);
    final dark = ref.watch(appSettingsProvider.select((s) => s.darkPage));
    return ListenableBuilder(
      listenable: find,
      builder: (_, __) => HwBottomPageStrip(
        markedPages: find.isOpen
            ? {for (final i in find.pagesWithMatches) i + 1}
            : const {},
        // One chapter is no choice to offer; more are added in the Pages grid.
        chapterLabel:
            state.metadata.chapters.length > 1 ? chapterLabel(state) : null,
        chapterShortLabel: state.metadata.chapters.length > 1
            ? chapterShortLabel(state)
            : null,
        onChapterTap: onChapterTap,
        // Only pages of the active chapter (or all when no filter is active).
        pageNumbers: [
          for (final i in state.filteredPageIndices) i + 1,
        ],
        // Thumbnails look like the pages: dark when the page is.
        pagePreview: (n) =>
            DarkPage(on: dark, child: _preview(context, ref, state, n - 1)),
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
        onCollapse: () =>
            ref.read(appSettingsProvider.notifier).setShowPageStrip(false, phone: phone),
      ),
    );
  }

  /// The page at document index [i] drawn small, as it is now.
  Widget _preview(BuildContext context, WidgetRef ref, CanvasState state, int i) {
    if (i < 0 || i >= state.document.pages.length) return const SizedBox.shrink();
    final fileName = state.document.pages[i].fileName;
    final page = state.pages[fileName];
    if (page == null || page.width <= 0 || page.height <= 0) {
      return _diskPreview(context, ref, fileName);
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
                  imageCache: state.imageCache,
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
  /// ruled mini sketch [HwBottomPageStrip] draws today for a missing page —
  /// with a request for its raster queued after the frame. Flag off:
  /// unchanged, nothing only.
  Widget _diskPreview(BuildContext context, WidgetRef ref, String fileName) {
    if (!CanvasNotifier.pageResidency) return const SizedBox.shrink();
    final notifier = ref.read(canvasProvider.notifier);
    if (!notifier.hasPage(fileName)) return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: notifier.diskThumbs.version,
      builder: (_, __, ___) {
        final img = notifier.diskThumbs.imageFor(fileName);
        if (img == null) {
          // The strip tile's logical width at the device pixel ratio,
          // capped at 240 (the same cap the grid tiles use).
          final dpr = MediaQuery.devicePixelRatioOf(context);
          final widthPx = (50 * dpr).round().clamp(1, 240);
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
