part of '../canvas_provider.dart';

extension CanvasElementOps on CanvasNotifier {
  /// Adds a text box at [position] (see [ElementEditor.addTextElement]).
  void addTextElement(
    Offset position,
    String content, {
    double fontSize = 16,
    List<TextSpanData> spans = const [],
    int? color,
    String alignment = 'left',
    double width = ElementEditor.textWrapWidth,
  }) =>
      _elements.addTextElement(position, content,
          fontSize: fontSize,
          spans: spans,
          color: color,
          alignment: alignment,
          width: width);

  /// Pastes a parsed Markdown/LaTeX document as a stack of text and math
  /// elements in one undo step, anchored at [anchor] and kept inside the page.
  Future<void> pasteRichBlocks(
    List<PastedBlock> blocks,
    Offset anchor, {
    int? color,
    double maxWidth = 360,
    double pixelRatio = 3.0,
  }) =>
      _clip.pasteRichBlocks(blocks, anchor,
          color: color, maxWidth: maxWidth, pixelRatio: pixelRatio);

  /// Replaces content and style of a text element, re-fitting its box.
  void updateTextElement(
    String elementId, {
    required String content,
    required List<TextSpanData> spans,
    required double fontSize,
    required int color,
    required String alignment,
  }) =>
      _elements.updateTextElement(elementId,
          content: content,
          spans: spans,
          fontSize: fontSize,
          color: color,
          alignment: alignment);

  void selectElement(String elementId) => _selection.selectElement(elementId);

  void selectIds(Set<String> ids) => _selection.selectIds(ids);

  void deselectElement() => _selection.deselectElement();

  void moveElement(String elementId, Offset delta) =>
      _elements.moveElement(elementId, delta);

  /// Call this before starting a drag to push undo state once
  void startDragElement(String elementId) =>
      _elements.startDragElement(elementId);

  /// Smart resize of a text element: side handles pass [width], corner
  /// handles [fontScale] and [width]; [topLeft] moves the box.
  void resizeTextElement(
    String elementId, {
    double? width,
    double? height,
    double? fontScale,
    Offset? topLeft,
  }) =>
      _elements.resizeTextElement(elementId,
          width: width, height: height, fontScale: fontScale, topLeft: topLeft);

  void resizeElement(String elementId, Rect newBounds) =>
      _elements.resizeElement(elementId, newBounds);

  void rotateElement(String elementId, double deltaAngle) =>
      _elements.rotateElement(elementId, deltaAngle);

  void deleteElement(String elementId) => _elements.deleteElement(elementId);

  void bringToFront(String elementId) => _elements.bringToFront(elementId);

  void sendToBack(String elementId) => _elements.sendToBack(elementId);

  void toggleImageLock(String elementId) =>
      _elements.toggleImageLock(elementId);

  /// Toggles horizontal flip on an image element.
  void flipImageElement(String elementId) =>
      _elements.flipImageElement(elementId);

  void setImageComment(String elementId, String? comment) =>
      _elements.setImageComment(elementId, comment);

  /// Returns the asset id the image was stored under (`null` if no current
  /// page). PDF import uses it to tie an extracted text layer to its raster.
  String? addImageElement(Offset position, String fileName, Uint8List bytes,
          double width, double height,
          {bool locked = false, ({double w, double h})? pdfSizePt}) =>
      _elements.addImageElement(position, fileName, bytes, width, height,
          locked: locked, pdfSizePt: pdfSizePt);

  /// Attach an extracted PDF text layer to an EXPLICIT page. Called during
  /// PDF import right after the page's raster image was added, so the layer's
  /// page-logical coordinates line up with that image. The target page is
  /// named, not "the current page": text extraction awaits between the image
  /// insert and this call, and the user can navigate mid-import — attaching
  /// to whatever page happened to be current at completion time clobbered
  /// unrelated pages' layers. The new [PageData] identity makes the page
  /// dirty for the next delta sync / local save.
  void setPageTextLayer(String pageFileName, PdfTextLayer layer) {
    if (_core.state == null) return;
    final s = _core.state!;
    final page = s.pages[pageFileName];
    if (page == null) {
      if (!hasPage(pageFileName)) return;
      // Page residency: load the page from the store, then attach the layer.
      final id = s.metadata.id;
      final gen = _openGeneration;
      unawaited(() async {
        await ensurePage(pageFileName);
        if (_disposed || _core.state == null) return;
        if (_core.state!.metadata.id != id || _openGeneration != gen) return;
        final st = _core.state!;
        final loaded = st.pages[pageFileName];
        if (loaded == null) return;
        commitPageEdit(st, pageFileName, loaded.copyWith(pdfTextLayer: layer),
            history: false);
      }());
      return;
    }
    commitPageEdit(s, pageFileName, page.copyWith(pdfTextLayer: layer),
        history: false);
  }

  /// Resize a page (and its document entry) and make its paper blank. PDF
  /// import calls it so a page takes the source PDF page's shape instead of
  /// letterboxing it on A4 ruling.
  void setPageGeometry(String pageFileName, double width, double height,
      {bool blankPaper = true}) {
    if (_core.state == null) return;
    final s = _core.state!;
    final page = s.pages[pageFileName];
    if (page == null) return;
    final bg = blankPaper
        ? page.layers.background.copyWith(type: 'blank')
        : page.layers.background;
    final entries = [
      for (final e in s.document.pages)
        e.fileName == pageFileName
            ? e.copyWith(width: width, height: height)
            : e,
    ];
    final resized = page.copyWith(
      width: width,
      height: height,
      layers: page.layers.copyWith(background: bg),
    );
    commitPageEdit(s, pageFileName, resized,
        history: false,
        alsoState: (n) => n.copyWith(
              document: DocumentStructure(
                notebookId: s.document.notebookId,
                formatVersion: s.document.formatVersion,
                pages: entries,
              ),
            ));
  }

  /// Crops an image element to a normalized rect (0..1), as a new asset.
  Future<void> cropImageElement(String elementId, Rect normalizedCrop) =>
      _elements.cropImageElement(elementId, normalizedCrop);

  void copySelection() => _clip.copySelection();

  void cutSelection() {
    copySelection();
    deleteSelection();
  }

  /// Copy a single element (e.g. an image / PDF preview) to the clipboard.
  void copyElement(String elementId) => _clip.copyElement(elementId);

  /// Cut a single element: copy to clipboard, then delete.
  void cutElement(String elementId) {
    copyElement(elementId);
    deleteElement(elementId);
  }

  void paste({Offset? at}) => _clip.paste(at: at);

  /// Duplicate the current lasso selection in place and keep the copies
  /// selected, so the lasso handles can drag/scale/rotate them.
  void duplicateSelection() => _clip.duplicateSelection();

  /// Replaces the LaTeX of a math element, kept centred. One undo entry.
  Future<void> updateMathLatex(String elementId, String latex) =>
      _elements.updateMathLatex(elementId, latex);

  void duplicateElement(String elementId) => _clip.duplicateElement(elementId);

  void cancelPendingPaste() => _clip.cancelPendingPaste();

  void createSymbolLibrary(String name) =>
      _symbolsLib.createSymbolLibrary(name);

  void renameSymbolLibrary(String libId, String newName) =>
      _symbolsLib.renameSymbolLibrary(libId, newName);

  void deleteSymbolLibrary(String libId) =>
      _symbolsLib.deleteSymbolLibrary(libId);

  void renameSymbol(String libId, String symbolId, String newName) =>
      _symbolsLib.renameSymbol(libId, symbolId, newName);

  void deleteSymbolFromLibrary(String libId, String symbolId) =>
      _symbolsLib.deleteSymbolFromLibrary(libId, symbolId);

  /// Creates a symbol from the current lasso selection and adds it to the
  /// target library (first library if [targetLibId] is null).
  void createSymbolFromSelection(String name,
          {String? targetLibId, required String defaultLibraryName}) =>
      _symbolsLib.createSymbolFromSelection(name,
          targetLibId: targetLibId, defaultLibraryName: defaultLibraryName);

  void createSymbolFromElement(String elementId, String name,
          {required String defaultLibraryName}) =>
      _symbolsLib.createSymbolFromElement(elementId, name,
          defaultLibraryName: defaultLibraryName);

  void clearPendingSymbol() => _symbolsLib.clearPendingSymbol();

  /// Drops [symbol] on the page centred on [position], as the vector
  /// elements it was saved from (like [paste]), so it stays sharp at any
  /// zoom, resize and export. Left selected for nudging.
  void insertSymbol(ReusableSymbol symbol, Offset position) {
    if (_core.state == null || _preview || _loadingSnapshotId != null) return;
    final s = _core.state!;
    final page = s.currentPage;
    if (page == null) return;
    final fileName = s.currentPageFileName;

    final offset = position - symbol.bounds.center;
    final baseZ = nextZIndex(page);
    final newElements = <ContentElement>[];
    final newRefs = <String>[];
    for (final element in symbol.elements) {
      // A picture inside the symbol only comes along when this notebook has
      // its bytes; otherwise it would be a reference to nothing.
      if (element is ImageElement) {
        final p = element.data.assetPath;
        if (!s.assetBytes.containsKey(p)) continue;
        if (!page.assetReferences.contains(p) && !newRefs.contains(p)) {
          newRefs.add(p);
        }
      }
      final newId = const Uuid().v4();
      final z = baseZ + newElements.length;
      newElements.add(translateElement(element, offset).map(
        unknown: (u) => u.copyWith(id: newId, zIndex: z),
        stroke: (e) =>
            ContentElement.stroke(id: newId, zIndex: z, data: e.data),
        text: (e) => ContentElement.text(id: newId, zIndex: z, data: e.data),
        image: (e) => ContentElement.image(id: newId, zIndex: z, data: e.data),
        shape: (e) => ContentElement.shape(id: newId, zIndex: z, data: e.data),
        math: (e) => ContentElement.math(id: newId, zIndex: z, data: e.data),
      ));
    }
    if (newElements.isEmpty) {
      _core.state = s.copyWith(clearPendingSymbol: true);
      return;
    }

    final updatedPage = pageWithContent(
        page, [...page.layers.content, ...newElements],
        assetReferences: [...page.assetReferences, ...newRefs]);
    // Land in lasso mode on the placed symbol: it is usually dropped roughly
    // right and then nudged or resized, which needs it selected at once.
    commitPageEdit(s, fileName, updatedPage,
        undoOf: page,
        alsoState: (n) => n.copyWith(
              lassoPath: [],
              lassoSelection: LassoSelection(
                selectedIds: [for (final e in newElements) e.id],
                bounds: symbol.bounds.shift(offset),
              ),
              clearPendingSymbol: true,
              currentTool: CanvasTool.lasso,
            ));
    // Pictures are drawn from the decoded cache only; paste decodes too.
    for (final e in newElements) {
      if (e is ImageElement) ensureAssetDecodedForThumbnail(e.data.assetPath);
    }
  }

  /// Replace a PageEntry whose PageData is missing with a fresh blank page.
  ///
  /// Used to recover from server-side corruption: when the delta folder
  /// references page files that were never uploaded (or were deleted), the
  /// notebook is permanently stuck with "Nessuna pagina" on the affected
  /// pages and no amount of re-syncing will restore them.  This method
  /// replaces the missing entry with a blank PageData so the user can at
  /// least continue to use the notebook; subsequent save() re-uploads the
  /// fresh blank page to the server, ending the corruption cycle.
  ///
  /// Caller is expected to trigger save() afterwards (or let auto-save fire).
  ///
  /// Only pages in [goneFromServer] (from [checkMissingPages]) are repaired:
  /// a blank uploaded over a page the server still has destroys it.
  bool repairMissingPageData(int docIndex, Set<String> goneFromServer) {
    if (_core.state == null) return false;
    final s = _core.state!;
    if (docIndex < 0 || docIndex >= s.document.pages.length) return false;
    final entry = s.document.pages[docIndex];
    // Only repair if data is genuinely missing — do not clobber real content.
    // On disk counts too: an evicted page is not missing.
    if (hasPage(entry.fileName)) return false;
    if (!goneFromServer.contains(entry.fileName)) return false;

    final now = DateTime.now();
    // Inherit background from the surrounding page so the visual style of
    // the notebook stays consistent.
    final referencePage = s.pages.isNotEmpty ? s.pages.values.first : null;
    final bgType = referencePage?.layers.background.type ?? 'blank';
    final lineSpacing = referencePage?.layers.background.lineSpacing ?? 30.0;
    final width = referencePage?.width ?? AppConfig.defaultPageWidth;
    final height = referencePage?.height ?? AppConfig.defaultPageHeight;

    final blank = PageData(
      pageId: entry.pageId,
      pageNumber: entry.pageNumber,
      width: width,
      height: height,
      layers: RenderingLayers(
        background: BackgroundLayer(type: bgType, lineSpacing: lineSpacing),
        content: const [],
      ),
      createdAt: now,
      modifiedAt: now,
    );

    final updatedPages = Map<String, PageData>.from(s.pages);
    // `blank` is a brand-new object, so _saveInner's identity diff against
    // _sync.lastSyncedPages already flags it — the next save() pushes the blank
    // page and clears the server-side gap.
    updatedPages[entry.fileName] = blank;

    _core.state = s.copyWith(pages: updatedPages, isDirty: true);
    print('[Canvas] repairMissingPageData: restored ${entry.fileName} '
        'as blank at index $docIndex');
    return true;
  }

  /// Heal every missing page in [goneFromServer]. Returns the number of
  /// pages that were replaced with a blank.
  int repairAllMissingPages(Set<String> goneFromServer) {
    final s = _core.state;
    if (s == null) return 0;
    var repaired = 0;
    for (int i = 0; i < s.document.pages.length; i++) {
      if (!hasPage(s.document.pages[i].fileName)) {
        if (repairMissingPageData(i, goneFromServer)) repaired++;
      }
    }
    return repaired;
  }

  /// Delete multiple pages in a single state update.
  ///
  /// [docIndices] are absolute document indices (not filtered/visible indices).
  /// Must contain at least one index and must not delete ALL pages if only one
  /// page remains.
  void deletePages(List<int> docIndices) => _pages.deletePages(docIndices);

  /// Assign multiple pages to a chapter (or clear their chapter) in a single
  /// state update.
  void assignPagesToChapter(List<int> docIndices, String? chapterId) =>
      _pages.assignPagesToChapter(docIndices, chapterId);

  void duplicatePage(int index) => _pages.duplicatePage(index);

  /// Move a set of pages (possibly non-contiguous) so that the first moved
  /// page lands at final 1-based position [targetPosition]. Complements
  /// drag-and-drop, which is impractical for long-distance moves in big
  /// notebooks.
  void movePagesToPosition(List<int> docIndices, int targetPosition) =>
      _pages.movePagesToPosition(docIndices, targetPosition);

  void clearPage() {
    if (_core.state == null) return;
    final s = _core.state!;
    final page = s.currentPage;
    if (page == null || page.layers.content.isEmpty) return;
    final fileName = s.currentPageFileName;

    final clearedPage = pageWithContent(page, const []);

    commitPageEdit(s, fileName, clearedPage, undoOf: page);
  }

  void selectAll() => _selection.selectAll();
}
