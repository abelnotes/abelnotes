import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:uuid/uuid.dart';

import 'package:abelnotes/features/canvas/data/pdf_import_support.dart';
import 'package:abelnotes/features/canvas/data/pdf_source_renderer.dart';
import 'package:abelnotes/features/canvas/data/pdf_sources.dart';
import 'package:abelnotes/features/import/data/import_models.dart';

/// One rendered PDF background: a white, opaque PNG and the source page's
/// displayed (rotation-applied) size in PDF points.
class SquidPdfPage {
  const SquidPdfPage(
      {required this.png, required this.widthPt, required this.heightPt});

  final Uint8List png;
  final double widthPt, heightPt;
}

/// Renders [page] at [fullW] x [fullH] pixels; the seam behind
/// [SquidPdfBackgrounds.render].
typedef RenderPdfPage = Future<PdfImage?> Function(
    PdfPage page, double fullW, double fullH);

/// The PDF documents of one Squid note, rendered as page backgrounds the way
/// the editor's PDF import renders them, and kept as PDF sources so zooming
/// re-renders them sharp (see lib/features/canvas/data/PDF_SOURCES.md).
///
/// Use: [open] the note's docs, [render] each PDF page and, once its image
/// asset is named, [registerPage] it; then save every entry of [sources]
/// with `PdfSourceStore.save(index, pdf)`; finally [dispose].
class SquidPdfBackgrounds {
  SquidPdfBackgrounds._(
      this._docs, this._onIssue, this._renderPage, this._openFailed);

  final Map<String, PdfDocument> _docs;
  final void Function(ImportIssue)? _onIssue;
  final RenderPdfPage _renderPage;

  /// Documents already reported for a failed render: one issue each.
  final Set<String> _renderFailed = {};

  /// Documents already reported because they could not be opened.
  final Set<String> _openFailed;
  final Map<String, List<(String, int)>> _registered = {};

  /// Opens every PDF of [docs] (documentId -> bytes). A document that cannot
  /// be opened (not a PDF, corrupt, password-protected: no prompt is shown)
  /// is skipped and reported once through [onIssue] as
  /// [ImportIssueCode.squidPdfUnavailable] with the document id as source.
  /// Template documents (zip archives) are not PDFs and are left out silently.
  ///
  /// [renderPage] replaces the PDFium page render, for tests only.
  static Future<SquidPdfBackgrounds> open(Map<String, Uint8List> docs,
      {void Function(ImportIssue)? onIssue,
      @visibleForTesting RenderPdfPage? renderPage}) async {
    final open = <String, PdfDocument>{};
    final failed = <String>{};
    for (final MapEntry(key: id, value: bytes) in docs.entries) {
      if (_isZip(bytes)) continue;
      try {
        open[id] =
            await openPdfForImport(bytes, askPassword: (_) async => null);
      } catch (_) {
        failed.add(id);
        onIssue?.call(
            ImportIssue(source: id, code: ImportIssueCode.squidPdfUnavailable));
      }
    }
    return SquidPdfBackgrounds._(
        open, onIssue, renderPage ?? _whitePage, failed);
  }

  /// True when [documentId] already produced a
  /// [ImportIssueCode.squidPdfUnavailable] through `onIssue`.
  bool hasReported(String documentId) =>
      _openFailed.contains(documentId) || _renderFailed.contains(documentId);

  static Future<PdfImage?> _whitePage(
          PdfPage page, double fullW, double fullH) =>
      page.render(
          fullWidth: fullW, fullHeight: fullH, backgroundColor: 0xFFFFFFFF);

  static bool _isZip(Uint8List b) =>
      b.length >= 2 && b[0] == 0x50 && b[1] == 0x4B;

  /// Renders page [pageIndex] (zero-based) of [documentId] for a notebook
  /// page of [logicalW] x [logicalH] points, at the DPI the PDF import uses
  /// (150, or 120 above 15 pages, or 100 above 40). Null when the document
  /// was not opened, the index is out of range or rendering fails; never
  /// throws. A failed render reports [ImportIssueCode.squidPdfUnavailable]
  /// through `onIssue` once per document. Only this page's pixels are held,
  /// and they are freed before returning.
  Future<SquidPdfPage?> render(String documentId, int pageIndex,
      {required double logicalW, required double logicalH}) async {
    final doc = _docs[documentId];
    if (doc == null || pageIndex < 0 || pageIndex >= doc.pages.length) {
      return null;
    }
    final count = doc.pages.length;
    final dpi = count > 40 ? 100 : (count > 15 ? 120 : 150);
    final fullW = (logicalW * dpi / 72.0).round().clamp(1, 12000);
    final fullH = (logicalH * dpi / 72.0).round().clamp(1, 12000);
    final page = doc.pages[pageIndex];
    Uint8List? png;
    try {
      png = await _png(page, fullW.toDouble(), fullH.toDouble());
    } catch (e) {
      debugPrint('[SquidImport] PDF $documentId page $pageIndex: $e');
    }
    if (png == null) {
      if (_renderFailed.add(documentId)) {
        _onIssue?.call(ImportIssue(
            source: documentId, code: ImportIssueCode.squidPdfUnavailable));
      }
      return null;
    }
    final swap = page.rotation.index.isOdd;
    return SquidPdfPage(
      png: png,
      widthPt: swap ? page.height : page.width,
      heightPt: swap ? page.width : page.height,
    );
  }

  Future<Uint8List?> _png(PdfPage page, double fullW, double fullH) async {
    final img = await _renderPage(page, fullW, fullH);
    if (img == null) return null;
    try {
      return await pdfImageToPng(img);
    } finally {
      img.dispose();
    }
  }

  /// Records that the image asset [assetKey] shows page [pageIndex] of
  /// [documentId]. Ignored for a document that was not opened or an index
  /// out of range, so a page [render] refused never gets a source.
  void registerPage(String documentId, int pageIndex, String assetKey) {
    final doc = _docs[documentId];
    if (doc == null || pageIndex < 0 || pageIndex >= doc.pages.length) return;
    (_registered[documentId] ??= []).add((assetKey, pageIndex));
  }

  /// One PDF source per document with registered pages: [PdfSourceIndex.pages]
  /// maps each asset key to its page in `pdf`, a copy holding only the
  /// registered pages (the whole PDF when all are used), without password.
  /// The index id is a fresh UUID and its file is `<id>.pdf`. Best effort:
  /// a document whose copy fails is left out and its pages keep their PNG.
  Future<List<({PdfSourceIndex index, Uint8List pdf})>> sources() async {
    final out = <({PdfSourceIndex index, Uint8List pdf})>[];
    for (final MapEntry(key: documentId, value: kept) in _registered.entries) {
      final sourcePages = <int>[];
      final pages = <String, int>{};
      for (final (asset, page) in kept) {
        var at = sourcePages.indexOf(page);
        if (at < 0) {
          at = sourcePages.length;
          sourcePages.add(page);
        }
        pages[asset] = at;
      }
      final Uint8List pdf;
      try {
        pdf = await pdfSourceBytes(_docs[documentId]!, sourcePages);
      } catch (e) {
        debugPrint('[SquidImport] keeping PDF $documentId failed: $e');
        continue;
      }
      final id = const Uuid().v4();
      out.add((
        index: PdfSourceIndex(
            id: id,
            pdf: '$id.pdf',
            pages: pages,
            createdMs: DateTime.now().millisecondsSinceEpoch),
        pdf: pdf,
      ));
    }
    return out;
  }

  /// Releases PDFium's parse of every document.
  Future<void> dispose() async {
    final docs = _docs.values.toList();
    _docs.clear();
    _registered.clear();
    for (final d in docs) {
      await d.dispose();
    }
  }
}
