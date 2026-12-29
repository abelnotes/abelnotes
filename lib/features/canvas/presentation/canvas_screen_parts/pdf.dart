part of '../canvas_screen.dart';

extension _CanvasScreenPdf on _CanvasScreenState {
  void _watchPdfSources() {
    _pdfNotebookSub = ref.listenManual<String?>(
      canvasProvider.select((s) => s?.metadata.id),
      (_, id) => _openPdfSharpener(id),
      fireImmediately: true,
    );
    _pdfViewportSub = ref.listenManual<Object?>(
      canvasProvider.select((s) =>
          s == null ? null : (s.zoom, s.panOffset, s.currentPageFileName)),
      (_, __) => _pdfSettler.poke(),
    );
    final notifier = ref.read(canvasProvider.notifier);
    _pdfListenNotifier = notifier;
    notifier.imageCacheVersion.addListener(_pdfSettler.poke);
    notifier.pdfSourcesVersion.addListener(reloadPdfSources);
  }

  Future<void> _openPdfSharpener(String? id) async {
    if (id != null && id == _pdfSharpener?.notebookId) return;
    _pdfSharpener?.version.removeListener(_bumpPdfTiles);
    _pdfSharpener?.dispose();
    _pdfSharpener = null;
    if (id == null) return;
    // A mirror sharpens from the PDFs of the notebook it shows.
    final store = ref.read(canvasProvider.notifier).storeId ?? id;
    final sharpener = PdfSharpener(
      id,
      ref.read(fileServiceProvider).notebookStoreDir(store),
      cacheBytes: pdfTileCacheBytes(defaultTargetPlatform),
    );
    _pdfSharpener = sharpener;
    sharpener.version.addListener(_bumpPdfTiles);
    await reloadPdfSources();
  }

  /// Re-reads the notebook's source PDFs, after an import or a sync.
  Future<void> reloadPdfSources() async {
    final sharpener = _pdfSharpener;
    if (sharpener == null) return;
    await sharpener.reload();
    if (mounted && identical(_pdfSharpener, sharpener)) _pdfSettler.poke();
  }

  void _bumpPdfTiles() => _pdfTileVersion.value++;

  void _showPdfViewport() {
    if (!mounted) return;
    final sharpener = _pdfSharpener;
    final s = ref.read(canvasProvider);
    final size = _ptr.lastCanvasSize;
    if (sharpener == null || s == null || size.isEmpty) return;
    final page = s.currentPage;
    if (page == null) return;
    final a = _ptr.toPageCoords(Offset.zero, s, size);
    final b = _ptr.toPageCoords(Offset(size.width, size.height), s, size);
    sharpener.showViewport(
      page: page,
      visiblePage: Rect.fromPoints(a, b),
      screenDensity: s.zoom *
          _ptr.getRenderScale(s, size) *
          MediaQuery.devicePixelRatioOf(context),
      decoded: s.imageCache,
    );
  }

  /// Returns the selection controller for [state]'s current page, creating or
  /// swapping it when the page's text layer changes, or null if none.
  PdfTextSelectionController? _ensurePdfTextSel(CanvasState state) {
    final layer = state.currentPage?.pdfTextLayer;
    if (layer == null) {
      if (_pdfTextSelController != null) {
        _pdfTextSelController!.dispose();
        _pdfTextSelController = null;
        _pdfTextSelLayer = null;
      }
      return null;
    }
    if (!identical(layer, _pdfTextSelLayer)) {
      _pdfTextSelController?.dispose();
      _pdfTextSelController = PdfTextSelectionController(layer);
      _pdfTextSelLayer = layer;
    }
    return _pdfTextSelController;
  }

  Future<void> _copyPdfTextToClipboard(String text) async {
    if (text.isEmpty) return;
    try {
      final item = DataWriterItem();
      item.add(Formats.plainText(text));
      await SystemClipboard.instance?.write([item]);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(
              content: Text(AppLocalizations.of(context).csPdfTextCopied),
              duration: const Duration(seconds: 1)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(AppLocalizations.of(context).csCopyFailed(e.toString()))));
      }
    }
  }
}
