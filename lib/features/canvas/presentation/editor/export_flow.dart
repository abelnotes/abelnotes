// Export (PDF, PNG, .abelnote) and share-link flow of the editor, taking the
// context, ref and a few callbacks explicitly.

import 'dart:async';
import 'package:abelnotes/core/platform/zip_entry.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/platform/io.dart' as io;
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/services/nextcloud_share_service.dart'
    show ShareLink;
import 'dart:ui' as ui;
import 'dart:convert' show utf8;
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/shared/utils/chapter_title.dart';
import 'package:abelnotes/core/providers/auth_provider.dart'
    show nextcloudShareServiceProvider;
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart'
    show fileServiceProvider;
import 'package:abelnotes/core/services/sync_service.dart' as sync_svc;
import 'package:abelnotes/core/render/render_engine.dart';
import 'package:abelnotes/core/render/math_rasterizer.dart';
import 'package:abelnotes/core/pdf/pdf_export.dart';
import 'package:abelnotes/core/config/japanese_font.dart';
import 'package:abelnotes/core/render/page_vector.dart';
import 'package:abelnotes/core/render/pdf_vector_canvas.dart';
import 'package:abelnotes/features/latex/app_readers.dart';
import 'package:abelnotes/features/latex/latex_document.dart';
import 'package:abelnotes/features/latex/markdown_document.dart';
import 'package:abelnotes/features/latex/page_reader.dart';
import 'package:abelnotes/features/latex/read_review.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:share_plus/share_plus.dart';
import 'package:abelnotes/ui/services/file_export.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

enum ExportScope { currentPage, currentChapter, entireNotebook }

/// Full export selection — scope + scope-specific options.
class ExportSelection {
  final ExportScope scope;
  // currentChapter only: 1-based inclusive range within the chapter's pages
  final int? rangeStart;
  final int? rangeEnd;
  // entireNotebook only: insert a divider page before each chapter
  final bool chapterSeparators;

  const ExportSelection({
    required this.scope,
    this.rangeStart,
    this.rangeEnd,
    this.chapterSeparators = false,
  });
}

/// Resolve the chapter the user means by "capitolo corrente". Prefers
/// the navigator filter ([CanvasState.activeChapterId]) but falls back
/// to the chapterId of the page currently under the viewport so the
/// "all pages" view still exports a meaningful chapter.
Chapter? resolveActiveChapter(CanvasState state) {
  String? chId = state.activeChapterId;
  if (chId == null) {
    final idx = state.currentPageIndex;
    if (idx >= 0 && idx < state.document.pages.length) {
      chId = state.document.pages[idx].chapterId;
    }
  }
  if (chId == null) return null;
  return state.metadata.chapters
      .cast<Chapter?>()
      .firstWhere((c) => c?.id == chId, orElse: () => null);
}

/// Return every [PageEntry] that belongs to [chapter], using the same
/// OR rule as the collector (PageEntry.chapterId match OR pageIds
/// membership) so the count shown in the dialog and the pages exported
/// stay in sync even after a heal pass truncated one side.
List<PageEntry> chapterPageEntries(CanvasState state, Chapter chapter) {
  final pageIds = chapter.pageIds.toSet();
  return state.document.pages
      .where((e) => e.chapterId == chapter.id || pageIds.contains(e.pageId))
      .toList();
}

/// The file names [selection] covers, in export order — the page-residency
/// twin of the in-memory collection done by the export flow. Names may point
/// at pages that are on disk but not in memory: readers stream them through
/// [CanvasNotifier.forEachPage].
List<String> selectionPageFileNames(
    CanvasState state, ExportSelection selection) {
  switch (selection.scope) {
    case ExportScope.currentPage:
      return state.currentPage != null ? [state.currentPageFileName] : [];
    case ExportScope.currentChapter:
      final chapter = resolveActiveChapter(state);
      if (chapter == null) {
        return state.currentPage != null ? [state.currentPageFileName] : [];
      }
      final entries = chapterPageEntries(state, chapter);
      if (entries.isEmpty) return [];
      // 1-based inclusive range within the chapter's pages, same clamping
      // as the flag-off collection.
      final start = (selection.rangeStart ?? 1).clamp(1, entries.length);
      final end =
          (selection.rangeEnd ?? entries.length).clamp(start, entries.length);
      return entries.sublist(start - 1, end).map((e) => e.fileName).toList();
    case ExportScope.entireNotebook:
      return state.document.pages.map((e) => e.fileName).toList();
  }
}

/// Every page of the notebook grouped by chapter in document order — the
/// page-residency twin of `_groupPagesByChapter` over file names (chapter
/// grouping and order identical; pages stream in from disk instead of being
/// read out of state).
List<({String? chapterTitle, List<String> fileNames})> chapterGroupFileNames(
    CanvasState state) {
  final chaptersById = {
    for (final c in state.metadata.chapters) c.id: c,
  };
  final groups = <({String? chapterTitle, List<String> fileNames})>[];
  String? currentTitle;
  List<String> bucket = [];
  void flush() {
    if (bucket.isNotEmpty) {
      groups.add((chapterTitle: currentTitle, fileNames: bucket));
    }
  }

  for (final entry in state.document.pages) {
    final chTitle = chaptersById[entry.chapterId]?.title;
    if (chTitle != currentTitle) {
      flush();
      bucket = [];
      currentTitle = chTitle;
    }
    bucket.add(entry.fileName);
  }
  flush();
  return groups;
}

/// The `.abelnote` package bytes for export. Flag off: built from in-memory
/// state, exactly as the editor always did. Flag on (page residency): the
/// pending local writes are flushed and the package is read back from the
/// loose store ([FileService.readNotebookFile]), so the whole notebook is
/// never held in memory to export it.
Future<Uint8List> exportNotebookBytes(
    CanvasState state, CanvasNotifier notifier) async {
  if (CanvasNotifier.pageResidency) {
    await notifier.flushLocal();
    final bytes = await notifier.ref
        .read(fileServiceProvider)
        .readNotebookFile(state.metadata.id);
    if (bytes == null) {
      throw StateError('local notebook store unavailable for export');
    }
    return bytes;
  }
  return sync_svc.SyncService.buildPackageBytes(
    metadata: state.metadata,
    document: state.document,
    pages: state.pages,
    assets: state.assetBytes.isNotEmpty ? state.assetBytes : null,
    symbolLibraries: state.symbolLibraries.isNotEmpty
        ? state.symbolLibraries.map((l) => l.toJson()).toList()
        : null,
  );
}

class ExportFlow {
  ExportFlow({
    required this.context,
    required this.ref,
    required this.currentChapterLabel,
  });

  final BuildContext context;
  final WidgetRef ref;
  final String Function(CanvasState state) currentChapterLabel;

  // ── Export ──

  /// One page for the PDF writer: vector paths when the page can be drawn
  /// that way, else the imported PDF raster itself plus a transparent
  /// annotation overlay when possible (no second rasterisation), otherwise a
  /// flat render; PDF text stays as an invisible layer.
  Future<PdfExportPage?> _pdfExportPage(
      PageData page, Map<String, ui.Image> imageCache) async {
    final runs = pdfExportRuns(page);
    final size = pdfExportPageSize(page);
    try {
      final ops = await _renderPageToVector(page, imageCache,
          sx: size.width / page.width, sy: size.height / page.height);
      return PdfExportPage(
          width: size.width, height: size.height, vector: ops, runs: runs);
    } on VectorUnsupported catch (e) {
      debugPrint('PDF export: raster fallback for page ${page.pageId}: $e');
    }
    final scale = exportScaleFor(page.width, page.height);
    final split = splitPdfBackground(page);
    final base = split == null
        ? null
        : ref.read(canvasProvider)?.assetBytes[split.assetPath];
    if (split != null && base != null) {
      Uint8List? overlay;
      if (split.overlayPage != null) {
        overlay = await _renderPageToPng(split.overlayPage!, imageCache,
            scale: scale, transparent: true);
      }
      return PdfExportPage(
          width: size.width,
          height: size.height,
          baseImage: base,
          overlayPng: overlay,
          runs: runs);
    }
    final flat = await _renderPageToPng(page, imageCache, scale: scale);
    if (flat == null) return null;
    return PdfExportPage(
        width: size.width, height: size.height, flatPng: flat, runs: runs);
  }

  /// [_pdfExportPage] for a page whose assets may be on disk but not in
  /// memory (page residency): decodes them through
  /// [CanvasNotifier.imagesForPage] and merges them into the cache used for
  /// the render, disposing the temporary images afterwards.
  Future<PdfExportPage?> _pdfExportPageWithImages(PageData page) async {
    final res = await ref.read(canvasProvider.notifier).imagesForPage(page);
    try {
      return await _pdfExportPage(page, _mergedCache(res.images));
    } finally {
      for (final img in res.temporary) {
        img.dispose();
      }
    }
  }

  /// [_renderPageToPng] with on-disk assets decoded for the render
  /// (page residency). See [_pdfExportPageWithImages].
  Future<Uint8List?> _renderPageToPngWithImages(PageData page) async {
    final res = await ref.read(canvasProvider.notifier).imagesForPage(page);
    try {
      return await _renderPageToPng(page, _mergedCache(res.images));
    } finally {
      for (final img in res.temporary) {
        img.dispose();
      }
    }
  }

  Map<String, ui.Image> _mergedCache(Map<String, ui.Image> decoded) {
    final cache = ref.read(canvasProvider)?.imageCache ?? const {};
    return decoded.isEmpty ? cache : {...cache, ...decoded};
  }

  /// Records a page as PDF drawing ops, mapped by [sx]/[sy] to the PDF
  /// page size, with [origin] at its top left. Throws [VectorUnsupported] for anything it can't draw.
  Future<List<PdfVecOp>> _renderPageToVector(
      PageData page, Map<String, ui.Image> imageCache,
      {double sx = 1, double sy = 1, Offset origin = Offset.zero}) {
    final assetBytes =
        ref.read(canvasProvider)?.assetBytes ?? const <String, Uint8List>{};
    return _withExportCaches(page, imageCache, VectorCanvas.rasterScale,
        (images, maths) {
      final known = Map<ui.Image, Uint8List>.identity();
      images.forEach((path, img) {
        final b = assetBytes[path];
        if (b != null) known[img] = b;
      });
      return recordPageVector(page,
          images: images, maths: maths, knownBytes: known, sx: sx, sy: sy, origin: origin);
    });
  }

  /// Render a single page to a PNG [Uint8List] at the given [scale].
  Future<Uint8List?> _renderPageToPng(
      PageData page, Map<String, ui.Image> imageCache,
      {double scale = 2.0, bool transparent = false}) async {
    final w = page.width;
    final h = page.height;
    final renderW = (w * scale).round();
    final renderH = (h * scale).round();
    if (renderW <= 0 || renderH <= 0) return null;
    final mathPr = scale.clamp(1.0, 4.0).toDouble();
    return _withExportCaches(page, imageCache, mathPr, (images, maths) async {
      final recorder = ui.PictureRecorder();
      final canvas =
          Canvas(recorder, Rect.fromLTWH(0, 0, w * scale, h * scale));
      canvas.scale(scale);
      if (!transparent) {
        canvas.drawRect(
            Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);
      }

      final engine = CanvasRenderEngine(
        pageData: page,
        zoom: 1.0,
        panOffset: Offset.zero,
        imageCache: images,
        mathCache: maths,
        mathPixelRatio: mathPr,
      );
      engine.paintPage(canvas, Size(w, h), 1.0, Offset.zero);

      final picture = recorder.endRecording();
      final img = await picture.toImage(renderW, renderH);
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      picture.dispose();
      return byteData?.buffer.asUint8List();
    });
  }

  /// Runs [paint] with every image of [page] decoded and every equation
  /// rasterised at [mathPr], disposing what was made here afterwards.
  Future<T> _withExportCaches<T>(
      PageData page,
      Map<String, ui.Image> imageCache,
      double mathPr,
      Future<T> Function(
              Map<String, ui.Image> images, Map<String, MathRaster> math)
          paint) async {
    // The live imageCache only holds textures for pages near the current
    // one (windowed decode + LRU eviction). Pages outside the window
    // would export with grey placeholders — decode their assets here
    // into a temporary per-page cache, disposed right after the render.
    final temp = <String, ui.Image>{};
    final assetBytes =
        ref.read(canvasProvider)?.assetBytes ?? const <String, Uint8List>{};
    for (final el in page.layers.content) {
      if (el is! ImageElement) continue;
      final path = el.data.assetPath;
      if (path.isEmpty ||
          imageCache.containsKey(path) ||
          temp.containsKey(path)) {
        continue;
      }
      final bytes = assetBytes[path];
      if (bytes == null) continue;
      try {
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        temp[path] = frame.image;
      } catch (_) {
        // Corrupt asset — the engine paints its placeholder as on-canvas.
      }
    }
    final effectiveCache = temp.isEmpty ? imageCache : {...imageCache, ...temp};

    // Offscreen export runs paint() synchronously with a cold cache, so it
    // can't kick the async math raster + wait for a repaint. Pre-rasterize
    // every math element here (await) and inject a warm math cache, mirroring
    // the image pre-decode above. Without this, equations would export as
    // the placeholder box.
    final mathTemp = <String, MathRaster>{};
    for (final el in page.layers.content) {
      if (el is! MathElement) continue;
      final d = el.data;
      final key =
          mathCacheKey(d.latex, d.color, d.fontSize, d.displayMode, mathPr);
      if (mathTemp.containsKey(key)) continue;
      final r = await MathRasterizer.rasterize(
        latex: d.latex,
        color: Color(d.color),
        fontSize: d.fontSize,
        displayMode: d.displayMode,
        pixelRatio: mathPr,
      );
      if (r != null) mathTemp[key] = r;
    }

    try {
      return await paint(effectiveCache, mathTemp);
    } finally {
      for (final img in temp.values) {
        img.dispose();
      }
      for (final m in mathTemp.values) {
        m.image.dispose();
      }
    }
  }

  String _sanitiseForFilename(String raw) => sanitiseForFilename(raw);

  /// Build the suggested export filename. For chapter scope we append
  /// ` - <chapter title>` so exports from different chapters don't
  /// collide in the user's downloads folder.
  String _exportFilename(
      CanvasState state, ExportScope scope, String extension) {
    final base = _sanitiseForFilename(state.metadata.title);
    switch (scope) {
      case ExportScope.currentPage:
        return '$base - ${AppLocalizations.of(context).csPageNumber(state.currentPageIndex + 1)}.$extension';
      case ExportScope.currentChapter:
        final ch = resolveActiveChapter(state);
        if (ch != null && ch.title.trim().isNotEmpty) {
          final chTitle = _sanitiseForFilename(ch.title);
          return '$base - $chTitle.$extension';
        }
        return '$base.$extension';
      case ExportScope.entireNotebook:
        return '$base.$extension';
    }
  }

  /// Message after an export: [all] when every page made it, else how many.
  void _reportExport(int done, int total, String all) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
          content: Text(done == total
              ? all
              : AppLocalizations.of(context).csExportIncomplete(done, total))));
  }

  void _clearProgress() {
    if (context.mounted) ScaffoldMessenger.of(context).clearSnackBars();
  }

  /// Builds the PDF page payload for [selection]: pages that are on disk but
  /// not in memory are read a batch at a time through
  /// [CanvasNotifier.forEachPage], turned into [PdfExportPage]s inside the
  /// visit and never merged into state. `done` counts the pages that made it
  /// out of `total` (separators not counted). Null when there is nothing to
  /// export or the notebook closed meanwhile.
  Future<({List<PdfExportPage> payload, int done, int total})?> _pdfPayload(
      CanvasState state, ExportSelection selection) async {
    const scale = 2.0;
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(canvasProvider.notifier);
    final payload = <PdfExportPage>[];

    if (selection.scope == ExportScope.entireNotebook &&
        selection.chapterSeparators) {
      final groups = chapterGroupFileNames(state);
      final pageCount = groups.fold(0, (sum, g) => sum + g.fileNames.length);
      var done = 0;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.csGeneratingPdf(pageCount))),
        );
      }
      for (final group in groups) {
        // Use the FIRST page of the group as the size template — load it
        // once so the separator renders at the notebook's page size.
        double w = 595.0;
        double h = 842.0;
        if (group.fileNames.isNotEmpty) {
          final first = await notifier.ensurePage(group.fileNames.first);
          if (first != null) {
            w = first.width;
            h = first.height;
          }
        }
        if (group.chapterTitle != null) {
          final sepPng = await _renderChapterSeparatorPng(
              group.chapterTitle!, w, h, scale);
          if (sepPng != null) {
            payload.add(PdfExportPage(width: w, height: h, flatPng: sepPng));
          }
        }
        final whole = await notifier.forEachPage(group.fileNames, (fn, page) async {
          final exported = await _pdfExportPageWithImages(page);
          if (exported == null) return;
          payload.add(exported);
          done++;
        });
        if (!whole) return null;
      }
      if (done == 0) return null;
      return (payload: payload, done: done, total: pageCount);
    }

    final fileNames = selectionPageFileNames(state, selection);
    if (fileNames.isEmpty) return null;
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.csGeneratingPdf(fileNames.length))),
      );
    }
    final whole = await notifier.forEachPage(fileNames, (fn, page) async {
      final exported = await _pdfExportPageWithImages(page);
      if (exported == null) return;
      payload.add(exported);
    });
    if (!whole || payload.isEmpty) return null;
    return (payload: payload, done: payload.length, total: fileNames.length);
  }

  /// Writes the pages of [selection] as PNG files, streamed through
  /// [CanvasNotifier.forEachPage].
  Future<void> _exportPng(CanvasState state, ExportSelection selection) async {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(canvasProvider.notifier);
    final fileNames = selectionPageFileNames(state, selection);
    if (fileNames.isEmpty) return;
    final base = _sanitiseForFilename(state.metadata.title);
    final total = fileNames.length;

    io.Directory? dir;
    try {
      var done = 0;
      if (total == 1) {
        Uint8List? bytes;
        await notifier.forEachPage(fileNames, (fn, page) async {
          bytes = await _renderPageToPngWithImages(page);
        });
        final png = bytes;
        if (png != null) {
          if (!await _saveOrShare(
              '${base}_p${state.currentPageIndex + 1}.png', png, 'image/png')) {
            return;
          }
          done = 1;
        }
      } else {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.csExportingPages(total))),
        );
        final files = <XFile>[];
        // XFile on the web reads browser URLs, not our virtual file-system
        // paths: there each page is downloaded directly.
        final temp = kIsWeb
            ? null
            : dir = await io.Directory.systemTemp.createTemp('abelnotes_export');
        final whole = await notifier.forEachPage(fileNames, (fn, page) async {
          final bytes = await _renderPageToPngWithImages(page);
          if (bytes == null || !context.mounted) return;
          final name = '${base}_p${fileNames.indexOf(fn) + 1}.png';
          if (temp == null) {
            await _saveOrShare(name, bytes, 'image/png');
          } else {
            final f = io.File('${temp.path}/$name');
            await f.writeAsBytes(bytes, flush: true);
            files.add(XFile(f.path, mimeType: 'image/png'));
          }
          done++;
        });
        if (!whole) return;
        if (files.isNotEmpty && !await _handOverImages(files, state)) {
          _clearProgress();
          return;
        }
      }
      _reportExport(done, total, l10n.csPngExported(done));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.csExportError(e.toString()))));
      }
    } finally {
      // The share sheet may still be reading its files; elsewhere they were
      // copied and must not stay readable in the shared temp folder.
      if (dir != null && !(io.Platform.isIOS || io.Platform.isMacOS)) {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  /// Shares [files] (Apple) or copies them to a folder the user picks.
  /// False when cancelled.
  Future<bool> _handOverImages(List<XFile> files, CanvasState state) async {
    if (!context.mounted) return false;
    if (io.Platform.isIOS || io.Platform.isMacOS) {
      final r = await SharePlus.instance.share(
        ShareParams(
          files: files,
          subject: state.metadata.title,
          sharePositionOrigin: _shareOriginRect(),
        ),
      );
      return r.status != ShareResultStatus.dismissed;
    }
    final savePath = await FilePicker.platform.getDirectoryPath(
      dialogTitle:
          AppLocalizations.of(context).csChooseFolderForImages(files.length),
    );
    if (savePath == null) return false;
    for (final xf in files) {
      final name = xf.path.split('/').last.split('\\').last;
      await io.File('$savePath/$name').writeAsBytes(await xf.readAsBytes());
    }
    return true;
  }

  /// Anchor rect for the iPad share-sheet popover. SharePlus rejects a
  /// zero rect with "sharePositionOrigin must be non-zero and within
  /// coordinates of source view". Use a small box at the screen centre.
  Rect _shareOriginRect() {
    final size = MediaQuery.of(context).size;
    final cx = size.width / 2;
    final cy = size.height / 2;
    return Rect.fromCenter(center: Offset(cx, cy), width: 40, height: 40);
  }

  /// Save or share a file cross-platform.
  /// On iOS/macOS, uses the system share sheet (FilePicker.saveFile is broken).
  /// On other platforms, uses FilePicker.saveFile. False when cancelled.
  Future<bool> _saveOrShare(String fileName, Uint8List data, String mimeType) =>
      saveOrShareFile(context,
          fileName: fileName, data: data, mimeType: mimeType);

  /// Show the export scope picker, then export as PNG (single page) or
  /// a series of PNGs (multi-page → share sheet with multiple files).
  Future<void> exportAsPng() async {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final l10n = AppLocalizations.of(context);

    final selection = await _showExportScopeDialog(
      singlePageLabel: l10n.csExportCurrentPagePng,
      chapterLabel: l10n.csExportCurrentChapter,
      notebookLabel: l10n.csExportEntireNotebook,
    );
    if (selection == null) return;

    await _exportPng(state, selection);
  }

  Future<void> exportAsPdf() async {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final l10n = AppLocalizations.of(context);

    final selection = await _showExportScopeDialog(
      singlePageLabel: l10n.csExportCurrentPage,
      chapterLabel: l10n.csExportCurrentChapter,
      notebookLabel: l10n.csExportEntireNotebook,
    );
    if (selection == null) return;

    try {
      final built = await _pdfPayload(state, selection);
      if (built == null) {
        _clearProgress();
        return;
      }
      final pdfBytes = await buildPdfDocument(built.payload);
      final fileName = _exportFilename(state, selection.scope, 'pdf');
      if (!context.mounted) return;
      if (!await _saveOrShare(fileName, pdfBytes, 'application/pdf')) {
        _clearProgress();
        return;
      }
      _reportExport(built.done, built.total, l10n.csPdfExported(built.done));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.csPdfExportError(e.toString()))));
      }
    }
  }

  /// Reads the chosen pages and saves them as LaTeX: one .tex, or a .zip with
  /// its pictures when some of the ink stays a drawing.
  Future<void> exportAsLatex() => _exportRead(
        title: 'LaTeX',
        done: (l10n) => l10n.csLatexExported,
        extension: 'tex',
        mimeType: 'application/x-tex',
        nameInZip: (_) => 'main.tex',
        pictured: (b) => b is PictureBlock,
        pictureName: (_, page, n) => 'images/page$page-$n',
        vectorPictures: true,
        write: (pages, title) => latexDocument([
          for (final p in pages)
            (
              blocks: p.blocks,
              pictures: {for (final MapEntry(:key, :value) in p.pictures.entries) if (key is PictureBlock) key: value},
              width: p.width,
            ),
        ], title: title),
      );

  /// Reads the chosen pages and saves them as a Markdown note, with circuits
  /// and drawings as pictures beside it in a .zip.
  Future<void> exportAsMarkdown() => _exportRead(
        title: 'Markdown',
        done: (l10n) => l10n.csMarkdownExported,
        extension: 'md',
        mimeType: 'text/markdown',
        nameInZip: (base) => '$base.md',
        pictured: (b) => b is PictureBlock || b is CircuitBlock,
        // Named after the note: a vault finds pictures by name, in any folder.
        pictureName: (base, page, n) => 'images/$base $page-$n',
        write: (pages, _) => markdownDocument([for (final p in pages) (blocks: p.blocks, pictures: p.pictures)]),
      );

  Future<void> _exportRead({
    required String title,
    required String Function(AppLocalizations l10n) done,
    required String extension,
    required String mimeType,
    required String Function(String base) nameInZip,
    required bool Function(PageBlock block) pictured,
    required String Function(String base, int page, int n) pictureName, // no extension
    bool vectorPictures = false,
    required String Function(
            List<({List<PageBlock> blocks, Map<PageBlock, String> pictures, double width})> pages, String title)
        write,
  }) async {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final l10n = AppLocalizations.of(context);
    final selection = await _showExportScopeDialog(
      singlePageLabel: l10n.csExportCurrentPage,
      chapterLabel: l10n.csExportCurrentChapter,
      notebookLabel: l10n.csExportEntireNotebook,
    );
    if (selection == null || !context.mounted) return;
    final names = selectionPageFileNames(state, selection);
    if (names.isEmpty) return;
    final base = _exportFilename(state, selection.scope, '').replaceFirst(RegExp(r'\.$'), '');
    final notifier = ref.read(canvasProvider.notifier);
    // The last page a picture was asked for: the next is mostly of it too.
    ({String fileName, PageData page})? last;
    Future<T?> onPage<T>(ReadPage p, Future<T?> Function(PageData page, Map<String, ui.Image> images) draw) async {
      if (last?.fileName != p.fileName) {
        await notifier.forEachPage([p.fileName], (fn, page) async => last = (fileName: fn, page: page));
      }
      final page = last?.fileName == p.fileName ? last!.page : null;
      if (page == null) return null;
      // Pages read from disk have their pictures there too.
      final res = await notifier.imagesForPage(page);
      try {
        return await draw(page, _mergedCache(res.images));
      } finally {
        for (final img in res.temporary) {
          img.dispose();
        }
      }
    }

    Future<Uint8List?> picture(ReadPage p, PageBlock b, double scale) =>
        onPage(p, (page, images) => _renderElements(page, b.box, b.ids, images, scale: scale));

    Future<bool> read(void Function(ReadPage) add, bool Function() stopped) async {
      try {
        final order = {for (final (i, e) in state.document.pages.indexed) e.fileName: i + 1};
        final whole = await withPageReaders(
            ref,
            (readers) => notifier.forEachPage(names, (fn, page) async {
                  if (stopped()) return;
                  final blocks = await readPage(page, readers);
                  add(ReadPage(fn, order[fn] ?? 1, page.width, blocks));
                }));
        return whole;
      } catch (e, st) {
        _readFailed(extension, e, st);
        return false;
      }
    }

    Future<bool> save(List<ReadPage> pages) async {
      try {
        final pictures = <String, Uint8List>{};
        final out = <({List<PageBlock> blocks, Map<PageBlock, String> pictures, double width})>[];
        for (final p in pages) {
          final named = <PageBlock, String>{};
          for (final b in p.blocks.where(pictured)) {
            final pdf = vectorPictures
                ? await onPage(p, (page, images) => _elementsPdf(page, b.box, b.ids, images))
                : null;
            final bytes = pdf ?? await picture(p, b, 3);
            if (bytes == null) continue;
            final name = '${pictureName(base, out.length + 1, named.length + 1)}.${pdf == null ? 'png' : 'pdf'}';
            pictures[name] = bytes;
            named[b] = name;
          }
          out.add((blocks: p.blocks, pictures: named, width: p.width));
        }
        if (!context.mounted) return false;
        final text = Uint8List.fromList(utf8.encode(write(out, state.metadata.title)));
        if (pictures.isEmpty) return await _saveOrShare('$base.$extension', text, mimeType);
        final zip = Archive()..addFile(ArchiveFile(nameInZip(base), text.length, text));
        pictures.forEach((name, bytes) => zip.addFile(ArchiveFile(name, bytes.length, bytes)));
        return await _saveOrShare('$base.zip', await packedArchive(zip), 'application/zip');
      } catch (e, st) {
        _readFailed(extension, e, st);
        return false;
      }
    }

    var kept = 0;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ReadReview(
        title: title,
        total: names.length,
        circuitsAsPictures: extension == 'md',
        read: read,
        ink: (p, b) => picture(p, b, 2),
        save: (pages) {
          kept = pages.length;
          return save(pages);
        },
      ),
    ));
    if (saved == true && context.mounted) _reportExport(kept, names.length, done(l10n));
  }

  void _readFailed(String extension, Object e, StackTrace st) {
    CrashLogger.append('[export] $extension failed: $e\n$st');
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).csExportError('$e'))));
  }

  /// [page] with only the elements [ids], on blank paper.
  PageData _onlyElements(PageData page, Set<String> ids) {
    final bg = page.layers.background;
    return page.copyWith(
      layers: page.layers.copyWith(
        background: bg.pdfAsset != null ? bg : const BackgroundLayer(type: 'blank'),
        content: [for (final e in page.layers.content) if (ids.contains(e.id)) e],
      ),
    );
  }

  /// The elements [ids] as a one-page PDF of the size of [box], ink as paths.
  /// Null when something in it can only be drawn as pixels.
  Future<Uint8List?> _elementsPdf(
      PageData page, Rect box, Set<String> ids, Map<String, ui.Image> imageCache) async {
    if (box.isEmpty) return null;
    try {
      final ops = await _renderPageToVector(_onlyElements(page, ids), imageCache, origin: box.topLeft);
      return await buildPdfDocument([PdfExportPage(width: box.width, height: box.height, vector: ops)]);
    } on VectorUnsupported catch (e) {
      debugPrint('LaTeX export: raster drawing on page ${page.pageId}: $e');
      return null;
    }
  }

  /// Only the elements [ids], on blank paper, cropped to [box].
  Future<Uint8List?> _renderElements(
      PageData page, Rect box, Set<String> ids, Map<String, ui.Image> imageCache, {double scale = 3}) {
    final only = _onlyElements(page, ids);
    final w = (box.width * scale).ceil(), h = (box.height * scale).ceil();
    if (w <= 0 || h <= 0) return Future.value();
    return _withExportCaches(only, imageCache, scale, (images, maths) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..drawColor(Colors.white, BlendMode.src)
        ..scale(scale)
        ..translate(-box.left, -box.top);
      CanvasRenderEngine(
        pageData: only,
        zoom: 1.0,
        panOffset: Offset.zero,
        imageCache: images,
        mathCache: maths,
        mathPixelRatio: scale,
      ).paintPage(canvas, Size(page.width, page.height), 1.0, Offset.zero);
      final picture = recorder.endRecording();
      final img = await picture.toImage(w, h);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      picture.dispose();
      return data?.buffer.asUint8List();
    });
  }

  /// Builds PDF bytes for the ENTIRE notebook, no export/share dialog, for
  /// the "share as public link" flow. Null if there are no renderable pages;
  /// throws when some can't be read: a public link must not miss pages
  /// silently.
  Future<Uint8List?> _buildNotebookPdfBytes(CanvasState state) async {
    final l10n = AppLocalizations.of(context);
    final payload = <PdfExportPage>[];
    final names = [for (final e in state.document.pages) e.fileName];
    final whole = await ref.read(canvasProvider.notifier).forEachPage(names,
        (fn, page) async {
      final exported = await _pdfExportPageWithImages(page);
      if (exported != null) payload.add(exported);
    });
    if (!whole || payload.isEmpty) return null;
    if (payload.length < names.length) {
      throw _IncompleteExport(
          l10n.csExportIncomplete(payload.length, names.length));
    }
    return buildPdfDocument(payload);
  }

  /// Uploads a PDF render of the notebook to the user's Nextcloud and shows
  /// the resulting public link (copy / share). See NextcloudShareService for
  /// why this reuses the sync backend instead of our own server.
  Future<void> shareNotebookLink(CanvasState state) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final share = ref.read(nextcloudShareServiceProvider);
    if (share == null) return; // not connected — UI is gated on this anyway

    final safeName = _sanitiseForFilename(state.metadata.title);
    try {
      // Already shared? Show the existing link instantly — no re-upload, no
      // duplicate link. Reopening the share sheet is then free.
      final existing = await share.existingLink(safeName);
      if (existing != null) {
        if (!context.mounted) return;
        await _showShareLinkDialog(existing, alreadyShared: true);
        return;
      }

      messenger.showSnackBar(SnackBar(
          content: Text(l10n.csShareLinkInProgress),
          duration: const Duration(seconds: 60)));
      final pdfBytes = await _buildNotebookPdfBytes(state);
      if (pdfBytes == null) {
        messenger.hideCurrentSnackBar();
        return;
      }
      final link = await share.sharePdf(safeName: safeName, pdfBytes: pdfBytes);
      messenger.hideCurrentSnackBar();
      if (!context.mounted) return;
      await _showShareLinkDialog(link, alreadyShared: false);
    } catch (e) {
      messenger.hideCurrentSnackBar();
      if (!context.mounted) return;
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.csShareLinkFailed(e.toString()))));
    }
  }

  Future<void> _showShareLinkDialog(ShareLink link,
      {required bool alreadyShared}) async {
    final l10n = AppLocalizations.of(context);
    final p = HwThemeScope.of(context);
    await showDialog<void>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(l10n.csShareLinkTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.csShareLinkBody,
                style: TextStyle(fontSize: 13, color: p.ink2)),
            if (_encrypted) ...[
              const SizedBox(height: 8),
              Text(l10n.e2eShareNote,
                  style: TextStyle(fontSize: 13, color: p.ink1)),
            ],
            const SizedBox(height: 12),
            SelectableText(link.url,
                style: TextStyle(
                    fontSize: 13, fontFamily: HwTheme.fontMono, color: p.ink0)),
            const SizedBox(height: 8),
            // When the link predates recent edits, let the user push a fresh
            // PDF to the SAME link (sharePdf reuses the existing share).
            if (alreadyShared)
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(l10n.csShareLinkUpdate),
                onPressed: () async {
                  Navigator.pop(dCtx);
                  await _updateSharedPdf();
                },
              ),
            // Revoke lives inside the dialog (not a footer action) so it reads
            // as the destructive, deliberate choice it is — the primary
            // actions stay copy/share.
            TextButton.icon(
              style: TextButton.styleFrom(
                  foregroundColor: HwTheme.syncConflict,
                  padding: EdgeInsets.zero),
              icon: const Icon(Icons.link_off_rounded, size: 18),
              label: Text(l10n.csRevokeLink),
              onPressed: () async {
                Navigator.pop(dCtx);
                await _revokeShareLink(link.id);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: Text(l10n.csClose),
          ),
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: link.url));
              Navigator.pop(dCtx);
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.csShareLinkCopied)));
            },
            child: Text(l10n.csCopyLink),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dCtx);
              SharePlus.instance.share(ShareParams(text: link.url));
            },
            child: Text(l10n.csShare),
          ),
        ],
      ),
    );
  }

  /// Re-uploads a fresh PDF to the already-shared notebook, keeping the same
  /// public link (sharePdf reuses the existing share for the path).
  Future<void> _updateSharedPdf() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final state = ref.read(canvasProvider);
    final share = ref.read(nextcloudShareServiceProvider);
    if (state == null || share == null) return;
    messenger.showSnackBar(SnackBar(
        content: Text(l10n.csShareLinkInProgress),
        duration: const Duration(seconds: 60)));
    try {
      final pdfBytes = await _buildNotebookPdfBytes(state);
      if (pdfBytes == null) {
        messenger.hideCurrentSnackBar();
        return;
      }
      final safeName = _sanitiseForFilename(state.metadata.title);
      final link = await share.sharePdf(safeName: safeName, pdfBytes: pdfBytes);
      messenger.hideCurrentSnackBar();
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.csShareLinkUpdated)));
      await _showShareLinkDialog(link, alreadyShared: true);
    } catch (e) {
      messenger.hideCurrentSnackBar();
      if (!context.mounted) return;
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.csShareLinkFailed(e.toString()))));
    }
  }

  bool get _encrypted =>
      ref.read(e2eControllerProvider).value.mode == E2eMode.unlocked;

  Future<void> _revokeShareLink(String shareId) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final share = ref.read(nextcloudShareServiceProvider);
    if (share == null) return;
    try {
      final title = ref.read(canvasProvider)?.metadata.title;
      if (_encrypted && title != null) {
        await share.revokeAndDelete(shareId, _sanitiseForFilename(title));
      } else {
        await share.revokeShare(shareId);
      }
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.csRevokeLinkDone)));
    } catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.csShareLinkFailed(e.toString()))));
    }
  }

  /// Render a "Capitolo: TITOLO" cover page for a chapter group.
  Future<Uint8List?> _renderChapterSeparatorPng(String chapterTitle,
      double pageWidth, double pageHeight, double scale) async {
    try {
      final japanese = Localizations.localeOf(context).languageCode == 'ja';
      final eyebrowText =
          AppLocalizations.of(context).csChapterSeparatorEyebrow;
      if (japanese || containsKana(chapterTitle)) await ensureJapaneseFont();
      final renderW = (pageWidth * scale).round();
      final renderH = (pageHeight * scale).round();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder,
          Rect.fromLTWH(0, 0, renderW.toDouble(), renderH.toDouble()));
      // Soft warm-paper background
      canvas.drawRect(
        Rect.fromLTWH(0, 0, renderW.toDouble(), renderH.toDouble()),
        Paint()..color = const Color(0xFFFAF7F1),
      );
      // Top accent bar
      canvas.drawRect(
        Rect.fromLTWH(0, 0, renderW.toDouble(), 8 * scale),
        Paint()..color = const Color(0xFFB66744),
      );
      // "CAPITOLO" eyebrow
      final eyebrow = TextPainter(
        text: TextSpan(
          text: eyebrowText,
          style: TextStyle(
            color: const Color(0xFF6B6358),
            fontSize: 18 * scale,
            fontWeight: FontWeight.w600,
            letterSpacing: 4 * scale,
            fontFamilyFallback: japanese ? japaneseFontFallback : null,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      eyebrow.paint(
        canvas,
        Offset(
          (renderW - eyebrow.width) / 2,
          renderH * 0.42,
        ),
      );
      // Chapter title
      final title = TextPainter(
        text: TextSpan(
          text: chapterTitle,
          style: TextStyle(
            color: const Color(0xFF1C1916),
            fontSize: 56 * scale,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            height: 1.15,
            fontFamilyFallback: japanese || containsKana(chapterTitle)
                ? japaneseFontFallback
                : null,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 3,
      )..layout(maxWidth: renderW * 0.8);
      title.paint(
        canvas,
        Offset(
          (renderW - title.width) / 2,
          renderH * 0.46,
        ),
      );
      // Decorative underline
      final underlineY = renderH * 0.46 + title.height + 24 * scale;
      final underlineW = 80 * scale;
      canvas.drawRect(
        Rect.fromLTWH(
            (renderW - underlineW) / 2, underlineY, underlineW, 3 * scale),
        Paint()..color = const Color(0xFFB66744),
      );

      final picture = recorder.endRecording();
      final image = await picture.toImage(renderW, renderH);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('[Export] Failed to render chapter separator: $e');
      return null;
    }
  }

  /// Show a dialog for choosing export scope.
  Future<ExportSelection?> _showExportScopeDialog({
    required String singlePageLabel,
    required String chapterLabel,
    required String notebookLabel,
  }) async {
    final state = ref.read(canvasProvider);
    final hasChapters = state != null && state.metadata.chapters.length > 1;
    final hasMultiplePages = state != null && state.document.pages.length > 1;
    final l10n = AppLocalizations.of(context);

    // If only 1 page, skip dialog
    if (!hasMultiplePages) {
      return const ExportSelection(scope: ExportScope.currentPage);
    }

    final scope = await showDialog<ExportScope>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.csExport),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, ExportScope.currentPage),
            child: ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(singlePageLabel),
              subtitle: Text(l10n.csPageNumber(state.currentPageIndex + 1)),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          if (hasChapters)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, ExportScope.currentChapter),
              child: ListTile(
                leading: const Icon(Icons.bookmark_outline),
                title: Text(chapterLabel),
                subtitle: Text(currentChapterLabel(state)),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, ExportScope.entireNotebook),
            child: ListTile(
              leading: const Icon(Icons.menu_book_rounded),
              title: Text(notebookLabel),
              subtitle: Text(l10n.csPagesCount(state.document.pages.length)),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
    if (scope == null) return null;

    // Scope-specific extra prompts
    switch (scope) {
      case ExportScope.currentPage:
        return const ExportSelection(scope: ExportScope.currentPage);

      case ExportScope.currentChapter:
        // Ask range start/end if the chapter has more than 1 page
        final chapter = resolveActiveChapter(state);
        final chPagesCount =
            chapter == null ? 1 : chapterPageEntries(state, chapter).length;
        if (chPagesCount <= 1) {
          return const ExportSelection(scope: ExportScope.currentChapter);
        }
        if (!context.mounted) return null;
        final range = await _promptPageRange(
          title: l10n.csExportChapterTitle,
          subtitle: chapter == null
              ? l10n.csExportCurrentChapter
              : chapterDisplayTitle(l10n, chapter.title),
          totalPages: chPagesCount,
        );
        if (range == null) return null;
        return ExportSelection(
          scope: ExportScope.currentChapter,
          rangeStart: range.$1,
          rangeEnd: range.$2,
        );

      case ExportScope.entireNotebook:
        // If the notebook actually has chapters, offer the separator toggle
        if (!hasChapters) {
          return const ExportSelection(scope: ExportScope.entireNotebook);
        }
        if (!context.mounted) return null;
        final addSep = await _promptYesNo(
          title: l10n.csExportNotebookTitle,
          message: l10n.csChapterSeparatorQuestion,
          yesLabel: l10n.csYesWithSeparators,
          noLabel: l10n.csNoPagesOnly,
          initialValue: true,
        );
        if (addSep == null) return null;
        return ExportSelection(
          scope: ExportScope.entireNotebook,
          chapterSeparators: addSep,
        );
    }
  }

  /// Page-range picker dialog: returns (start, end) inclusive 1-based or null.
  Future<(int, int)?> _promptPageRange({
    required String title,
    String? subtitle,
    required int totalPages,
  }) async {
    int start = 1;
    int end = totalPages;
    final l10n = AppLocalizations.of(context);
    return showDialog<(int, int)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          return AlertDialog(
            title: Text(title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (subtitle != null) ...[
                  Text(subtitle, style: Theme.of(ctx).textTheme.bodyMedium),
                  const SizedBox(height: 8),
                ],
                Text(l10n.csTotalPages(totalPages),
                    style: Theme.of(ctx).textTheme.bodySmall),
                const SizedBox(height: 16),
                Text(l10n.csFromPage(start),
                    style: Theme.of(ctx).textTheme.bodyMedium),
                Slider(
                  value: start.toDouble(),
                  min: 1,
                  max: totalPages.toDouble(),
                  divisions: totalPages - 1,
                  label: '$start',
                  onChanged: (v) => setSt(() {
                    start = v.round();
                    if (start > end) end = start;
                  }),
                ),
                Text(l10n.csToPage(end),
                    style: Theme.of(ctx).textTheme.bodyMedium),
                Slider(
                  value: end.toDouble(),
                  min: 1,
                  max: totalPages.toDouble(),
                  divisions: totalPages - 1,
                  label: '$end',
                  onChanged: (v) => setSt(() {
                    end = v.round();
                    if (end < start) start = end;
                  }),
                ),
                const SizedBox(height: 8),
                Text(l10n.csWillExportPages(end - start + 1, start, end),
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        )),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.csCancel)),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, (start, end)),
                child: Text(l10n.csExport),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Yes/No picker — returns true/false or null on cancel.
  Future<bool?> _promptYesNo({
    required String title,
    required String message,
    required String yesLabel,
    required String noLabel,
    bool initialValue = true,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(ctx).csCancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(noLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yesLabel),
          ),
        ],
      ),
    );
  }

  /// Export bottom sheet with PDF / PNG choices.
  void showExportSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: HwThemeScope.of(context).paper0,
      shape: hwEinkShape(
          context,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          )),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
            child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text(l10n.csExport, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: Text(l10n.csExportAsPdf),
              onTap: () {
                Navigator.of(ctx).pop();
                exportAsPdf();
              },
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(l10n.csExportAsPng),
              onTap: () {
                Navigator.of(ctx).pop();
                exportAsPng();
              },
            ),
            ListTile(
              leading: const Icon(Icons.functions_rounded),
              title: Text(l10n.csExportAsLatex),
              subtitle: Text(l10n.csExportLatexSubtitle),
              onTap: () {
                Navigator.of(ctx).pop();
                exportAsLatex();
              },
            ),
            ListTile(
              leading: const Icon(Icons.notes_rounded),
              title: Text(l10n.csExportAsMarkdown),
              subtitle: Text(l10n.csExportMarkdownSubtitle),
              onTap: () {
                Navigator.of(ctx).pop();
                exportAsMarkdown();
              },
            ),
            const Divider(height: 8),
            ListTile(
              leading: const Icon(Icons.archive_outlined),
              title: Text(l10n.csExportAsNotebook),
              subtitle: Text(l10n.csExportNotebookSubtitle),
              onTap: () {
                Navigator.of(ctx).pop();
                _exportAsNotebook();
              },
            ),
          ],
        )),
      ),
    );
  }

  /// Native export: rebuild the .abelnote ZIP from current state and save it.
  /// Lossless — preserves vector strokes, text, shapes, images, symbols
  /// exactly as they're stored in memory.
  Future<void> _exportAsNotebook() async {
    final state = ref.read(canvasProvider);
    if (state == null) return;
    final l10n = AppLocalizations.of(context);
    try {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.csGeneratingNotebook)),
        );
      }
      // Flag off: built from in-memory state, exactly as before. Flag on
      // (page residency): flushed to the loose store and read back from
      // disk, so the whole notebook is never held in memory to export.
      final bytes =
          await exportNotebookBytes(state, ref.read(canvasProvider.notifier));
      final fileName =
          '${_sanitiseForFilename(state.metadata.title)}${AppConfig.fileExtension}';
      if (!await _saveOrShare(fileName, bytes, 'application/zip')) {
        _clearProgress();
        return;
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n
                .csNotebookExported((bytes.length / 1024).toStringAsFixed(1))),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.csNotebookExportError(e.toString()))));
      }
    }
  }
}

/// Some pages could not be read; shown to the user as it is.
class _IncompleteExport implements Exception {
  const _IncompleteExport(this.message);
  final String message;
  @override
  String toString() => message;
}
