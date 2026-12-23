part of '../canvas_provider.dart';

extension CanvasEditOps on CanvasNotifier {
  /// Mirror the current selection around its horizontal center axis (flip X).
  void flipSelectionHorizontal() => _selection.flipSelection(horizontal: true);

  /// Mirror the current selection around its vertical center axis (flip Y).
  void flipSelectionVertical() => _selection.flipSelection(horizontal: false);

  void deleteSelection() => _selection.deleteSelection();

  /// Selected ink as (element id, stroke): freehand strokes plus shapes
  /// traced as their outline, as circuits use them.
  List<(String, StrokeData)> selectedInk() => _selection.selectedInk();

  /// Selected ink for formula recognition: pen strokes plus line shapes
  /// (fraction bars, minus signs). Highlighter is left out.
  List<(String, StrokeData)> selectedMathInk() => _selection.selectedMathInk();

  /// Swaps the ink [removedIds] on page [fileName] for a formula typeset from
  /// [latex], fitted to that ink's box and centred on it, in one undo step.
  Future<void> replaceInkWithMath(
          String fileName, Set<String> removedIds, String latex) =>
      replaceInkWithRead(
          fileName, [(ids: removedIds, text: null, latex: latex)]);

  /// Swaps the ink of each of [parts] on page [fileName] for what it says, as
  /// large as it was written and in its place, all in one undo step.
  Future<void> replaceInkWithRead(String fileName, List<ReadInk> parts) async {
    bool inkOf(ReadInk p, ContentElement e) =>
        (e is StrokeElement || e is ShapeElement) && p.ids.contains(e.id);
    final made = <(ReadInk, ContentElement Function(int z))>[];
    for (final part in parts) {
      final said = (part.latex ?? part.text ?? '').trim();
      final ink = _core.state?.pages[fileName]?.layers.content
              .where((e) => inkOf(part, e))
              .toList() ??
          const <ContentElement>[];
      if (said.isEmpty || ink.isEmpty) continue;
      var bounds = elementBounds(ink.first);
      for (final e in ink.skip(1)) {
        bounds = bounds.expandToInclude(elementBounds(e));
      }
      // The colour of the ink it replaces, not of the pen held now.
      final first = ink.first;
      final color = first is StrokeElement
          ? first.data.color
          : (first as ShapeElement).data.strokeColor;
      made.add((
        part,
        part.latex != null
            ? await _mathOver(bounds, said, color)
            : _textOver(bounds, said, color)
      ));
    }
    if (_disposed) return;
    final s = _core.state;
    final page = s?.pages[fileName];
    if (s == null || page == null) return;
    // A recogniser runs for a while: ink gone meanwhile is not replaced.
    made.removeWhere((m) => !page.layers.content.any((e) => inkOf(m.$1, e)));
    if (made.isEmpty) return;
    final z = nextZIndex(page);
    final added = [for (final (i, m) in made.indexed) m.$2(z + i)];
    final updatedPage = pageWithContent(page, [
      ...page.layers.content.where((e) => !made.any((m) => inkOf(m.$1, e))),
      ...added,
    ]);
    commitPageEdit(s, fileName, updatedPage,
        undoOf: page,
        alsoState: (n) => n.copyWith(
            lassoPath: [],
            clearLasso: true,
            selectedElementId: added.length == 1 ? added.single.id : null));
  }

  /// A formula as large as [bounds] allows, centred on it.
  Future<ContentElement Function(int z)> _mathOver(
      Rect bounds, String latex, int color) async {
    const probe = 24.0;
    var fontSize = probe;
    var size = await measureMath(latex,
        colorArgb: color, fontSize: probe, displayMode: false);
    if (size != null && size.width > 0 && size.height > 0) {
      final scale = min(bounds.height / size.height, bounds.width / size.width);
      fontSize = (probe * scale).clamp(10.0, 96.0).toDouble();
      size = await measureMath(latex,
          colorArgb: color, fontSize: fontSize, displayMode: false);
    }
    final width = size?.width ?? bounds.width;
    final height = size?.height ?? bounds.height;
    return (z) => ContentElement.math(
          id: const Uuid().v4(),
          zIndex: z,
          data: MathData(
            x: bounds.center.dx - width / 2,
            y: bounds.center.dy - height / 2,
            width: width,
            height: height,
            latex: latex,
            displayMode: false,
            color: color,
            fontSize: fontSize,
          ),
        );
  }

  /// A text box as wide as the writing was, no taller than its lines.
  ContentElement Function(int z) _textOver(
      Rect bounds, String text, int color) {
    const probe = 20.0, unbroken = 1e5;
    final lines = '\n'.allMatches(text).length + 1;
    final wide = measureTextWidth(text, const [], probe, unbroken);
    final fontSize = min(probe * bounds.width / wide, bounds.height / lines)
        .clamp(10.0, 72.0)
        .toDouble();
    final width = measureTextWidth(text, const [], fontSize, unbroken);
    final height = measureTextHeight(text, const [], fontSize, width);
    return (z) => ContentElement.text(
          id: const Uuid().v4(),
          zIndex: z,
          data: TextData(
            x: bounds.left,
            y: bounds.center.dy - height / 2,
            width: width,
            height: height,
            content: text,
            fontSize: fontSize,
            color: color,
          ),
        );
  }

  /// Swaps the elements [removedIds] on page [fileName] for [added], over
  /// [image] (a new picture, PNG) and [pictures] (printed parts of a photo)
  /// if any, in one undo step. A recogniser runs for a while: if the page no
  /// longer holds any of them, nothing changes.
  void replaceStrokesWithDrawing(
      String fileName, Set<String> removedIds, List<StrokeData> added,
      {({Uint8List png, ImageData data})? image,
      List<({Uint8List png, ImageData data})> pictures = const []}) {
    final s = _core.state;
    final page = s?.pages[fileName];
    if (s == null || page == null) return;
    bool replaced(ContentElement e) =>
        (e is StrokeElement || e is ShapeElement || e is ImageElement) &&
        removedIds.contains(e.id);
    if (!page.layers.content.any(replaced)) return;
    var z = nextZIndex(page);
    final images = [
      if (image != null) (image, '_circuit_rest.png'),
      for (final p in pictures) (p, '_print.png'),
    ];
    var assetBytes = s.assetBytes;
    final placed = <ContentElement>[];
    final refs = <String>[];
    for (final (im, suffix) in images) {
      final dupId = findIdenticalAsset(im.png, assetBytes);
      final assetId = dupId ?? '${const Uuid().v4()}$suffix';
      placed.add(ContentElement.image(
          id: const Uuid().v4(),
          zIndex: z++,
          data: im.data.copyWith(assetPath: assetId)));
      refs.add(assetId);
      if (dupId == null) {
        assetBytes = {...assetBytes, assetId: im.png};
        (_assetsByLength[im.png.length] ??= []).add(assetId);
        _assets.decodeAndCache(assetId, im.png);
        markAssetDirty(assetId);
      }
    }
    final updatedPage = pageWithContent(page, [
      ...page.layers.content.where((e) => !replaced(e)),
      ...placed,
      for (final data in added)
        ContentElement.stroke(id: const Uuid().v4(), zIndex: z++, data: data),
    ], assetReferences: [
      ...page.assetReferences,
      ...refs
    ]);
    commitPageEdit(s, fileName, updatedPage,
        undoOf: page,
        alsoState: (n) => n.copyWith(
            assetBytes: assetBytes, lassoPath: [], clearLasso: true));
  }

  void clearSelection() => _selection.clearSelection();

  /// Change the color of all selected strokes/shapes/text.
  void changeSelectionColor(int newColor) =>
      _selection.changeSelectionColor(newColor);

  /// Sets the stroke/shape width of the selection; a slider drag pushes one
  /// undo entry, closed by [endSelectionWidthEdit].
  void changeSelectionStrokeWidth(double newWidth) =>
      _selection.changeSelectionStrokeWidth(newWidth);

  /// Ends the width-adjustment gesture so the next drag starts a new undo entry.
  void endSelectionWidthEdit() => _selection.endSelectionWidthEdit();

  /// Dismiss the lasso before a history step so its stale ids/bounds can't
  /// outlive the page swap. Returns false when an uncommitted move/resize
  /// is pending and [commitPending] is false (redo must not discard it).
  bool _settleSelectionForHistory({required bool commitPending}) {
    final sel = _core.state!.lassoSelection;
    if (sel == null) return true;
    final pending = sel.rotation != 0.0 ||
        sel.dragOffset != Offset.zero ||
        sel.scale != 1.0;
    if (pending && !commitPending) return false;
    if (pending) applySelectionTransform();
    _core.state = _core.state!.copyWith(clearLasso: true, lassoPath: []);
    return true;
  }

  void _settleSelection() {
    if (_core.state != null) _settleSelectionForHistory(commitPending: true);
  }

  void undo() {
    _diagStrokeId = null;
    if (_core.state == null || _core.state!.document.pages.isEmpty) return;
    final fileName = _core.state!.currentPageFileName;
    final sel = _core.state!.lassoSelection;
    final hasPending = sel != null &&
        (sel.rotation != 0.0 ||
            sel.dragOffset != Offset.zero ||
            sel.scale != 1.0);
    if (!hasPending && CanvasNotifier._lastEntryFor(_core.state!.undoStack, fileName) < 0) return;
    _settleSelectionForHistory(commitPending: true);
    final s = _core.state!;
    final idx = CanvasNotifier._lastEntryFor(s.undoStack, fileName);
    if (idx < 0) return;
    sealHistory(s.undoStack, s.pages);
    final h = CanvasNotifier._stepHistory(s, s.undoStack, s.redoStack, idx);
    _core.state = s.copyWith(
        pages: h.pages,
        document: CanvasNotifier._withEntrySize(s.document, fileName, h.pages[fileName]!),
        undoStack: h.from,
        redoStack: h.to,
        isDirty: true);
  }

  void redo() {
    if (_core.state == null || _core.state!.document.pages.isEmpty) return;
    final fileName = _core.state!.currentPageFileName;
    if (CanvasNotifier._lastEntryFor(_core.state!.redoStack, fileName) < 0) return;
    if (!_settleSelectionForHistory(commitPending: false)) return;
    final s = _core.state!;
    final idx = CanvasNotifier._lastEntryFor(s.redoStack, fileName);
    if (idx < 0) return;
    sealHistory(s.undoStack, s.pages);
    final h = CanvasNotifier._stepHistory(s, s.redoStack, s.undoStack, idx);
    _core.state = s.copyWith(
        pages: h.pages,
        document: CanvasNotifier._withEntrySize(s.document, fileName, h.pages[fileName]!),
        undoStack: h.to,
        redoStack: h.from,
        isDirty: true);
  }

  Future<void> setActiveChapter(String? chapterId) =>
      _pages.setActiveChapter(chapterId);

  /// Navigate to [index]. By default the user's zoom/pan is preserved so
  /// arrow-button and grid taps don't rip the viewport out from under them.
  /// Pass [resetViewport]=true for gestures where a fresh view is wanted
  /// (e.g. swipe-to-turn-page).
  Future<void> goToPage(int index, {bool resetViewport = false}) =>
      _pages.goToPage(index, resetViewport: resetViewport);

  void nextPage({bool resetViewport = false}) =>
      _pages.nextPage(resetViewport: resetViewport);

  void prevPage({bool resetViewport = false}) =>
      _pages.prevPage(resetViewport: resetViewport);

  void addPage({String? afterFileName}) =>
      _pages.addPage(afterFileName: afterFileName);

  /// Insert a new blank page at a specific position (0-based index).
  void insertPageAt(int index) => _pages.insertPageAt(index);

  /// Pastes [pages] into this notebook at [slot] (default: end of the last
  /// chapter) and returns the new page ids. Fresh ids and file names; the
  /// chapter is the slot's, never invented. [assets] are materialized here so
  /// the pasted pages do not point at ids that exist only in the source.
  List<String> pastePages({
    required List<PageData> pages,
    required List<PageEntry> entries,
    Map<String, Uint8List> assets = const {},
    PasteSlot? slot,
    List<String>? pageIds,
  }) =>
      _pages.pastePages(
          pages: pages,
          entries: entries,
          assets: assets,
          slot: slot,
          pageIds: pageIds);

  /// Deletes the pages with these ids (those not here are ignored).
  void deletePagesById(Set<String> pageIds) => _pages.deletePagesById(pageIds);

  /// Moves pages inside this notebook to [slot] (see [planMoveWithin]); the
  /// editor stays on the page it was showing.
  void movePagesToSlot(Set<String> pageIds, PasteSlot slot) =>
      _pages.movePagesToSlot(pageIds, slot);

  /// Page order and chapters back to [before] (Undo of [movePagesToSlot]).
  void restorePageOrder(List<PageEntry> before) =>
      _pages.restorePageOrder(before);

  void addChapter(String title) => _pages.addChapter(title);

  void renameChapter(String chapterId, String title) =>
      _pages.renameChapter(chapterId, title);

  void reorderChapters(int oldIndex, int newIndex) =>
      _pages.reorderChapters(oldIndex, newIndex);

  void deleteChapter(String chapterId) => _pages.deleteChapter(chapterId);

  void assignPageToChapter(int pageIndex, String? chapterId) =>
      _pages.assignPageToChapter(pageIndex, chapterId);

  /// Mark "user is currently dragging/zooming". The pull tick consults
  /// [_isInteractingRecent] and skips its network round-trip until the
  /// user stops moving — keeps response-handling microtasks out of the
  /// pan event loop.
  void _bumpInteract() {
    _lastInteractAt = DateTime.now();
    _wakePullFromIdle();
  }

  void setPanOffset(Offset offset) {
    if (_core.state == null) return;
    _bumpInteract();
    _core.state = _core.state!.copyWith(panOffset: offset);
  }

  /// Set zoom and pan in a single state update to avoid intermediate render frames.
  void setZoomAndPan(double zoom, Offset pan) {
    if (_core.state == null) return;
    _bumpInteract();
    _core.state = _core.state!.copyWith(zoom: zoom.clamp(0.25, 5.0), panOffset: pan);
  }

  /// Bounding box (page units) of everything on the current page, or null
  /// when the page is empty. Drives the scratch "torna al contenuto" pill.
  Rect? currentPageContentBounds() {
    final page = _core.state?.currentPage;
    if (page == null || page.layers.content.isEmpty) return null;
    if (identical(page, _contentBoundsPage)) return _contentBoundsCache;
    Rect? acc;
    for (final el in page.layers.content) {
      final b = elementBounds(el);
      if (b == Rect.zero) continue;
      acc = acc == null ? b : acc.expandToInclude(b);
    }
    _contentBoundsPage = page;
    _contentBoundsCache = acc;
    return acc;
  }

  /// Re-frame the viewport on the page content (scratch mode): zoom to fit
  /// the content bounding box with a margin, centred. Empty page → back to
  /// the sheet centre at 1:1. No-op before the first layout.
  void fitToContent({double marginPx = 60}) {
    final s = _core.state;
    final vp = _viewportSize;
    if (s == null || vp == null || !s.isScratch) return;
    final bbox = currentPageContentBounds();
    if (bbox == null) {
      _bumpInteract();
      _core.state = s.copyWith(zoom: 1.0, panOffset: _scratchCenterPan(1.0));
      return;
    }
    // Scratch transform: screen = panOffset + P × zoom (base scale 1).
    final zoomX = (vp.width - marginPx * 2) / max(bbox.width, 1.0);
    final zoomY = (vp.height - marginPx * 2) / max(bbox.height, 1.0);
    // Cap at 1.25× so a tiny doodle doesn't blow up to poster size.
    final zoom = min(zoomX, zoomY).clamp(0.25, 1.25).toDouble();
    final pan = Offset(
      vp.width / 2 - bbox.center.dx * zoom,
      vp.height / 2 - bbox.center.dy * zoom,
    );
    _bumpInteract();
    _core.state = s.copyWith(zoom: zoom, panOffset: pan);
  }
}
