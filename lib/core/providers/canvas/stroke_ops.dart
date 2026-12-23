part of '../canvas_provider.dart';

extension CanvasStrokeOps on CanvasNotifier {
  // ── Tool management ──

  void setTool(CanvasTool tool) {
    if (_core.state == null) return;
    // A preview is for reading: no tool that edits.
    if (editBlocked && tool != CanvasTool.pan) return;

    // Bake any pending lasso transformations before switching tools
    if (tool != CanvasTool.lasso && _core.state!.lassoSelection != null) {
      applySelectionTransform();
    }

    final s = _core.state!;
    final fromTool = s.currentTool;

    // Persist the OUTGOING tool's settings so the next visit restores them.
    _toolPrefs.rememberOutgoing(fromTool, s.toolSettings);

    // Remember the eraser sub-mode so the dock button restores it.
    if (tool == CanvasTool.eraserStandard || tool == CanvasTool.eraserStroke) {
      _toolPrefs.lastEraserMode = tool;
    }

    final updatedSettings = _toolPrefs.settingsFor(tool, s.toolSettings);

    _core.state = s.copyWith(
      currentTool: tool,
      clearArmedTool: true,
      toolSettings: updatedSettings,
      clearLasso: tool != CanvasTool.lasso,
      lassoPath: tool != CanvasTool.lasso ? const [] : s.lassoPath,
      showToolOptions: false,
      activeStroke: [],
      clearShapeStart: true,
      clearShapeEnd: true,
      clearEraserCursor: true,
      clearRecognizedShape: true,
      isAdjustingRecognized: false,
    );
    _toolPrefs.persist();
  }

  /// The stylus writes with [ink] while [armed] (Hand) stays the tool shown.
  void setStylusInkTool(CanvasTool ink, CanvasTool armed) {
    setTool(ink);
    if (_core.state != null) _core.state = _core.state!.copyWith(armedTool: armed);
  }

  void setToolSettings(ToolSettings settings) {
    if (_core.state == null) return;
    _core.state = _core.state!.copyWith(toolSettings: settings);
    _toolPrefs.rememberCurrent();
  }

  /// One step thicker or thinner for the current pen or eraser, within its
  /// slider's range. Returns the width now set, null for a tool without one.
  double? stepToolWidth({required bool up}) {
    final s = _core.state;
    if (s == null || !ToolPrefs.hasSettings(s.currentTool)) return null;
    final ts = s.toolSettings;
    final eraser = s.currentTool == CanvasTool.eraserStandard ||
        s.currentTool == CanvasTool.eraserStroke;
    final now = eraser ? ts.eraserRadius * 2 : ts.strokeWidth;
    final steps = eraser ? CanvasNotifier._eraserSteps : CanvasNotifier._widthSteps;
    final next = up
        ? steps.firstWhere((w) => w > now + 0.01, orElse: () => now)
        : steps.lastWhere((w) => w < now - 0.01, orElse: () => now);
    if (next == now) return now;
    if (eraser) {
      setEraserDiameterPt(next);
    } else {
      setToolSettings(ts.copyWith(strokeWidth: next));
    }
    return next;
  }

  /// Apply a saved pen preset: injects the preset's (color, strokeWidth,
  /// opacity) into the currently active tool. Used by the 3-slot preset
  /// rail in the tool popup so the user can flip between favorite
  /// configurations with one tap. Presets live on a per-tool rail (see
  /// AppSettings.presetsFor) — the user is already on the tool this
  /// preset belongs to, so no tool switch is needed here.
  void applyPenPreset(PenPreset preset) {
    if (_core.state == null) return;
    setToolSettings(_core.state!.toolSettings.copyWith(
      color: preset.color,
      strokeWidth: preset.strokeWidth,
      opacity: preset.opacity,
    ));
  }

  /// Cancel the current stroke without committing (e.g. when pinch-to-zoom starts)
  void cancelStroke() {
    if (_core.state == null) return;
    _eraser.cancelGesture();
    _core.state = _core.state!.copyWith(
      activeStroke: [],
      clearShapeStart: true,
      clearShapeEnd: true,
      clearEraserCursor: true,
    );
  }

  /// A second finger turned the touch into a pinch: nothing it did stays.
  void cancelStrokeForPinch() {
    if (_core.state == null) return;
    final s = _core.state!;
    if (s.eraserCursorPos != null) _eraser.rollBack();
    if (s.eraserCursorPos != null ||
        s.activeStroke.isNotEmpty ||
        s.shapeStartPos != null) {
      cancelStroke();
    }
  }

  void setEraserSize(EraserSize size) {
    if (_core.state == null) return;
    final ts = _core.state!.toolSettings;
    if (ts.eraserSize == size && ts.eraserDiameterPt == null) return;
    _core.state = _core.state!.copyWith(
      toolSettings: ts.copyWith(eraserSize: size, clearEraserDiameter: true),
    );
    _toolPrefs.rememberCurrent();
  }

  void setEraserDiameterPt(double? pt) {
    if (_core.state == null) return;
    final ts = _core.state!.toolSettings;
    if (ts.eraserDiameterPt == pt) return;
    _core.state = _core.state!.copyWith(
      toolSettings: pt == null
          ? ts.copyWith(clearEraserDiameter: true)
          : ts.copyWith(eraserDiameterPt: pt),
    );
    _toolPrefs.rememberCurrent();
  }

  // ── Paper type ──

  /// Applies [edit] to every ruled page as one undo step; pages on disk are
  /// loaded first. Pages with no data on this device are skipped.
  Future<void> _editAllRuledPages(PageData? Function(PageData page) edit,
      {CanvasState Function(CanvasState)? alsoState}) async {
    final onDisk = [
      for (final e in _core.state!.document.pages)
        if (_pagesOnDisk.contains(e.fileName)) e.fileName,
    ];
    if (onDisk.isEmpty) {
      _editResidentRuledPages(edit, alsoState);
      return;
    }
    final toLoad = <String>[];
    try {
      final whole = await forEachPage(onDisk, (fn, page) async {
        if (!CanvasNotifier.isRuledPaperPage(page) || edit(page) == null) return;
        // Pinned: the residency tick must not drop it before the edit.
        _residency.pin(fn, 'edit');
        toLoad.add(fn);
      });
      if (!whole) return;
      for (final fn in toLoad) {
        await ensurePage(fn);
      }
      if (_disposed || _core.state == null) return;
      _editResidentRuledPages(edit, alsoState);
    } finally {
      for (final fn in toLoad) {
        _residency.unpin(fn, 'edit');
      }
    }
  }

  void _editResidentRuledPages(PageData? Function(PageData page) edit,
      CanvasState Function(CanvasState)? alsoState) {
    final s = _core.state!;
    final updatedPages = Map<String, PageData>.from(s.pages);
    final group = ++_undoGroupSeq;
    var undo = s.undoStack;
    for (final entry in s.document.pages) {
      final page = s.pages[entry.fileName];
      if (page == null || !CanvasNotifier.isRuledPaperPage(page)) continue;
      final after = edit(page);
      if (after == null) continue;
      sealHistory(undo, {entry.fileName: page});
      updatedPages[entry.fileName] = after;
      undo = [...undo, UndoEntry(entry.fileName, page, group: group)];
    }
    if (identical(undo, s.undoStack) && alsoState == null) return;
    final next = s.copyWith(
        pages: updatedPages,
        undoStack: CanvasNotifier._trimUndo(undo),
        redoStack: [],
        isDirty: true);
    _core.state = alsoState == null ? next : alsoState(next);
  }

  /// Sets the paper type of the current page, or with [allPages] of every
  /// ruled page (PDF and image pages keep theirs).
  Future<void> setPaperType(PaperType type, {bool allPages = false}) async {
    if (_core.state == null || _preview || _loadingSnapshotId != null) return;
    final s = _core.state!;
    final page = s.currentPage;
    if (page == null) return;
    if (!isPaperTypeAvailable(type, isScratch: s.isScratch)) return;
    // For sketches, metadata.paperType marks the infinite canvas, not its
    // visible texture. Only the page background should change in that case.
    final metadataPaperType =
        s.isScratch ? AppConfig.infinitePaperType : paperTypeToString(type);

    if (allPages) {
      await _editAllRuledPages((p) => CanvasNotifier._withPaperType(p, type),
          alsoState: (n) => n.copyWith(
              metadata: n.metadata.copyWith(
                  paperType: metadataPaperType, modifiedAt: stampNow())));
      return;
    }

    final fileName = s.currentPageFileName;
    final updatedPage = CanvasNotifier._withPaperType(page, type);

    // For paged notebooks, keep the library cover swatch and the default
    // for new pages in sync with page 1. Sketches keep their infinite marker.
    final metadata = page.pageNumber == 1
        ? s.metadata
            .copyWith(paperType: metadataPaperType, modifiedAt: stampNow())
        : s.metadata;

    commitPageEdit(s, fileName, updatedPage,
        undoOf: page, alsoState: (n) => n.copyWith(metadata: metadata));
  }

  /// Gap between lines, grid squares or dots in points, on the current page
  /// or with [allPages] every ruled page. New pages copy the page before.
  Future<void> setLineSpacing(double spacing, {bool allPages = false}) async {
    if (_core.state == null || _preview || _loadingSnapshotId != null) return;
    final s = _core.state!;
    final page = s.currentPage;
    if (page == null) return;

    if (allPages) {
      await _editAllRuledPages((p) => p.layers.background.lineSpacing == spacing
          ? null
          : CanvasNotifier._withLineSpacing(p, spacing));
      return;
    }

    if (page.layers.background.lineSpacing == spacing) return;
    commitPageEdit(s, s.currentPageFileName, CanvasNotifier._withLineSpacing(page, spacing),
        undoOf: page);
  }

  /// Resizes the current page. What's drawn keeps its place from the top
  /// left corner; what falls past a new edge stays on the page, outside the
  /// paper, and comes back if the page grows again. One undo step.
  void setPageSize(double width, double height) {
    if (_core.state == null || _preview || _loadingSnapshotId != null) return;
    final s = _core.state!;
    final page = s.currentPage;
    if (page == null) return;
    if (page.width == width && page.height == height) return;

    final fileName = s.currentPageFileName;
    final resized = page.copyWith(
      width: width,
      height: height,
      modifiedAt: stampNow(),
    );
    commitPageEdit(s, fileName, resized,
        undoOf: page,
        alsoState: (n) => n.copyWith(
            document: CanvasNotifier._withEntrySize(s.document, fileName, resized)));
  }

  // ── Drawing ──

  void startStroke(Offset position, double pressure) {
    if (_core.state == null) return;
    final tool = _core.state!.currentTool;

    if (tool == CanvasTool.pan ||
        tool == CanvasTool.text ||
        tool == CanvasTool.image) return;

    if (tool == CanvasTool.lasso) {
      _selection.startLasso(position);
      return;
    }

    if (tool == CanvasTool.eraserStandard || tool == CanvasTool.eraserStroke) {
      _eraser.beginGesture();
      _core.state = _core.state!.copyWith(eraserCursorPos: position);
      _eraser.eraseAt(position);
      return;
    }

    if (tool == CanvasTool.shape) {
      _core.state = _core.state!.copyWith(shapeStartPos: position, shapeEndPos: position);
      return;
    }

    _core.state = _core.state!.copyWith(
      activeStroke: [
        StrokePoint(
            x: position.dx, y: position.dy, pressure: pressure, timestamp: 0),
      ],
    );
  }

  void continueStroke(Offset position, double pressure) {
    if (_core.state == null) return;
    final tool = _core.state!.currentTool;

    if (tool == CanvasTool.lasso) {
      _selection.continueLasso(position);
      return;
    }

    if (tool == CanvasTool.eraserStandard || tool == CanvasTool.eraserStroke) {
      // Note: do NOT call state.copyWith for eraserCursorPos here.
      // continueStroke fires at 60-120 Hz on Apple Pencil / mouse and
      // every state mutation triggers Riverpod fan-out to all
      // listeners (~7 selectors run their compute even if they don't
      // re-fire). eraseAt below updates the cursor position itself
      // alongside its own distance throttle so the cursor moves
      // visibly only when erase work happens.
      _eraser.eraseAt(position);
      return;
    }

    if (tool == CanvasTool.shape) {
      _core.state = _core.state!.copyWith(shapeEndPos: position);
      return;
    }

    // Pen/brush/highlighter: fast notifier handles visual rendering,
    // no need to update Riverpod state on every point (avoids O(n) list copy).
    // Points are committed via commitAndEndStroke on pointer up.
  }

  /// Commit fast-notifier points and finalize the stroke in a single state update,
  /// avoiding the intermediate frame that causes visible line stretching.
  void commitAndEndStroke(List<StrokePoint> points) {
    if (_core.state == null) return;
    if (points.isEmpty) {
      _core.state = _core.state!.copyWith(activeStroke: []);
      return;
    }
    // Single-point taps are valid 'dot' strokes — Apple Pencil quick taps
    // were previously discarded because the jitter-rejection filter trims
    // every nearby sample, leaving only the first point. Now we keep them
    // and the renderer draws a proportional dot for length-1 strokes.
    _core.state = _core.state!.copyWith(activeStroke: List.of(points));
    _addStrokeElement(_core.state!);
  }

  void endStroke() {
    if (_core.state == null) return;
    final tool = _core.state!.currentTool;

    if (tool == CanvasTool.lasso) {
      _selection.endLasso();
      return;
    }
    if (tool == CanvasTool.eraserStandard || tool == CanvasTool.eraserStroke) {
      // Force-commit any throttled erasures so the pointer-up state
      // matches what the user saw on screen during the drag.
      _eraser.endGesture();
      _core.state = _core.state!.copyWith(clearEraserCursor: true);
      return;
    }
    if (tool == CanvasTool.shape) {
      _finalizeShape();
      return;
    }

    if (_core.state!.activeStroke.isEmpty) {
      _core.state = _core.state!.copyWith(activeStroke: []);
      return;
    }

    final s = _core.state!;
    final page = s.currentPage;
    if (page == null) return;

    // Try shape recognition at commit time if enabled
    if (s.toolSettings.shapeRecognition && s.activeStroke.length >= 5) {
      final recognized = _recognizeShape(s.activeStroke);
      if (recognized != null) {
        _commitRecognizedShape(s, recognized);
        return;
      }
    }

    _addStrokeElement(s);
  }

  /// Called from the hold-to-recognize timer: tries shape recognition on the
  /// active stroke while the user is still pressing (GoodNotes-style).
  void recognizeHeldStroke(List<StrokePoint> points) {
    if (_core.state == null) return;
    if (!_core.state!.toolSettings.shapeRecognition) return;
    if (points.length < 5) return;

    final recognized = _recognizeShape(points);
    if (recognized != null) {
      _heldShapeBase = recognized;
      _heldShapeGrip = Offset(points.last.x, points.last.y);
      _core.state = _core.state!.copyWith(
        activeStroke: [],
        recognizedShape: recognized,
      );
    }
  }

  /// Called when user starts adjusting a recognized shape (pointer down while adjusting).
  void startAdjustRecognized(Offset position) {
    // Nothing to do here — we just mark the gesture started
  }

  /// Called when user drags while adjusting a recognized shape to change its endpoint.
  void adjustRecognizedShape(Offset position) {
    if (_core.state == null || _core.state!.recognizedShape == null) return;
    final shape = _core.state!.recognizedShape!;
    // The user drags to adjust the endpoint / size
    ShapeData updated;
    switch (shape.shapeType) {
      case 'line':
      case 'arrow':
        final snapped =
            snapLineEnd(shape.x1, shape.y1, position.dx, position.dy);
        // copyWith preserves isHighlighter (and any other untouched field)
        // — a from-scratch rebuild silently reset it to opaque on every
        // drag, which is why a highlighter-drawn recognized line turned
        // solid the moment the user adjusted it.
        updated = shape.copyWith(x2: snapped[0], y2: snapped[1]);
        break;
      case 'circle' when isRound(shape):
        final box = circleResizeBox(
            Offset((shape.x1 + shape.x2) / 2, (shape.y1 + shape.y2) / 2),
            position);
        updated = shape.copyWith(
          x1: box.left,
          y1: box.top,
          x2: box.right,
          y2: box.bottom,
        );
        break;
      case 'rectangle':
        updated = dragRectCorner(shape, position);
        break;
      default:
        // Drag adjusts the bottom-right corner
        updated = shape.copyWith(x2: position.dx, y2: position.dy);
        break;
    }
    _core.state = _core.state!.copyWith(recognizedShape: updated);
  }

  /// For line shapes: keep x1,y1 fixed and move x2,y2 to [position].
  /// This lets the user adjust angle and length after hold-to-recognize.
  void setRecognizedLineEndpoint(Offset position) {
    if (_core.state == null || _core.state!.recognizedShape == null) return;
    final s = _core.state!.recognizedShape!;
    final snapped = snapLineEnd(s.x1, s.y1, position.dx, position.dy);
    _core.state = _core.state!.copyWith(
      recognizedShape: s.copyWith(x2: snapped[0], y2: snapped[1]),
    );
  }

  /// Fix top-left corner (x1,y1), resize by dragging bottom-right to [position].
  /// For circles: keep center fixed, change radius based on cursor distance.
  void resizeRecognizedShape(Offset position) {
    if (_core.state == null || _core.state!.recognizedShape == null) return;
    final s = _core.state!.recognizedShape!;

    if (s.shapeType == 'circle' && isRound(s)) {
      final box = circleResizeBox(
          Offset((s.x1 + s.x2) / 2, (s.y1 + s.y2) / 2), position);
      _core.state = _core.state!.copyWith(
        recognizedShape: s.copyWith(
          x1: box.left,
          y1: box.top,
          x2: box.right,
          y2: box.bottom,
        ),
      );
      return;
    }

    if (s.shapeType == 'triangle' ||
        s.shapeType == 'rhombus' ||
        s.shapeType == 'circle') {
      final base = _heldShapeBase ?? s;
      final box = scaledShapeResizeBox(
        Rect.fromPoints(Offset(base.x1, base.y1), Offset(base.x2, base.y2)),
        _heldShapeGrip ?? Offset(s.x2, s.y2),
        position,
      );
      // Oblique triangles draw from absolute vertices: scale them with the box.
      final from =
          Rect.fromPoints(Offset(base.x1, base.y1), Offset(base.x2, base.y2));
      final vertices = transformVertices(
          base.vertices,
          (p) => Offset(
                from.width <= 0
                    ? box.left
                    : box.left + (p.dx - from.left) / from.width * box.width,
                from.height <= 0
                    ? box.top
                    : box.top + (p.dy - from.top) / from.height * box.height,
              ));
      _core.state = _core.state!.copyWith(
        recognizedShape: s.copyWith(
          x1: box.left,
          y1: box.top,
          x2: box.right,
          y2: box.bottom,
          vertices: vertices,
        ),
      );
      return;
    }

    // x1,y1 is the anchor (opposite corner from pen at recognition time).
    _core.state = _core.state!.copyWith(
      recognizedShape: s.shapeType == 'rectangle'
          ? dragRectCorner(s, position)
          : s.copyWith(x2: position.dx, y2: position.dy),
    );
  }

  /// Called when user releases while adjusting a recognized shape — commit it.
  void commitRecognizedShape() {
    if (_core.state == null || _core.state!.recognizedShape == null) return;
    _addShapeElement(_core.state!.recognizedShape!);
    _core.state = _core.state!
        .copyWith(clearRecognizedShape: true, isAdjustingRecognized: false);
  }

  /// Called to dismiss the recognized shape without committing.
  void dismissRecognizedShape() {
    if (_core.state == null) return;
    _core.state = _core.state!
        .copyWith(clearRecognizedShape: true, isAdjustingRecognized: false);
  }

  /// Immediately commit a recognized shape (used at endStroke for instant recognition).
  void _commitRecognizedShape(CanvasState s, ShapeData shape) {
    _addShapeElement(shape);
    _core.state = _core.state!.copyWith(activeStroke: []);
  }

  void _addStrokeElement(CanvasState s) {
    strokesCommitted++;
    final page = s.currentPage!;
    final fileName = s.currentPageFileName;

    String toolType;
    bool isHighlighter = false;
    double opacity = s.toolSettings.opacity;

    switch (s.currentTool) {
      case CanvasTool.pen:
        toolType = 'pen';
        break;
      case CanvasTool.ballpoint:
        toolType = 'ballpoint';
        break;
      case CanvasTool.brush:
        toolType = 'brush';
        break;
      case CanvasTool.calligraphy:
        toolType = 'calligraphy';
        break;
      case CanvasTool.highlighter:
        toolType = 'highlighter';
        isHighlighter = true;
        opacity = 0.35;
        break;
      default:
        toolType = 'pen';
    }

    // No commit-time smoothing pass: the ActiveStrokeNotifier already
    // smoothed each point inline (3- or 5-tap FIR depending on input
    // device). Re-applying a 1-2-1 here shifted the committed shape
    // 1-3 px on cusps relative to what was painted live, producing
    // the visible "snap" the user saw when lifting the pen. Keeping
    // the live preview's geometry consistent with the committed
    // stroke also unifies the 80-point threshold edge case where
    // long strokes silently switched smoothing modes.
    final smoothedPoints = s.activeStroke;

    final newElement = ContentElement.stroke(
      id: const Uuid().v4(),
      zIndex: nextZIndex(page),
      data: StrokeData(
        points: smoothedPoints,
        toolType: toolType,
        color: s.toolSettings.color,
        baseWidth: s.toolSettings.strokeWidth,
        isHighlighter: isHighlighter,
        opacity: opacity,
        timestamp: stampNow(),
      ),
    );

    commitPageEdit(s, fileName, pageWithNewElement(page, newElement),
        undoOf: page, alsoState: (n) => n.copyWith(activeStroke: []));
    if (CrashLogger.verboseEnabled) {
      _diagStrokeId = newElement.id;
      _diagStrokePage = fileName;
      CrashLogger.append('[StrokeDbg] COMMIT ${newElement.id} '
          'pts=${smoothedPoints.length} page=$fileName '
          'undo=${_core.state!.undoStack.length}');
    }
  }

  /// The width the ink of [points] is drawn at, on average, so a shape made
  /// from them matches the pen: the slider's width times the stroke's own
  /// width factor (a pen with pressure off is drawn ~1.24x the slider).
  double _inkWidth(List<StrokePoint> points) {
    final width = _core.state!.toolSettings.strokeWidth;
    if (points.isEmpty) return width;
    final factor = switch (_core.state!.currentTool) {
      CanvasTool.pen => penWidthFactor,
      CanvasTool.ballpoint => ballpointWidthFactor,
      _ => null, // highlighter, brush, calligraphy: left at the slider's width
    };
    if (factor == null) return width;
    final mean = points.fold<double>(0, (t, p) => t + factor(p.pressure)) /
        points.length;
    return width * mean;
  }

  ShapeData? _recognizeShape(List<StrokePoint> points) => recognizeShape(
        points,
        color: _core.state!.toolSettings.color,
        strokeWidth: _inkWidth(points),
        isHighlighter: _core.state!.currentTool == CanvasTool.highlighter,
        fill: _ref.read(appSettingsProvider).fillRecognizedShapes,
      );

  void _addShapeElement(ShapeData shapeData) {
    final s = _core.state!;
    final page = s.currentPage!;
    final fileName = s.currentPageFileName;

    final newElement = ContentElement.shape(
      id: const Uuid().v4(),
      zIndex: nextZIndex(page),
      data: shapeData,
    );

    commitPageEdit(s, fileName, pageWithNewElement(page, newElement),
        undoOf: page, alsoState: (n) => n.copyWith(activeStroke: []));
  }

  void _finalizeShape() {
    if (_core.state == null) return;
    final s = _core.state!;
    if (s.shapeStartPos == null || s.shapeEndPos == null) {
      _core.state = s.copyWith(clearShapeStart: true, clearShapeEnd: true);
      return;
    }

    final page = s.currentPage;
    if (page == null) return;
    final fileName = s.currentPageFileName;

    // A circle stays a circle whatever the drag looked like: store the
    // squared box so the inscribed ellipse every consumer reads IS a circle.
    // Every other shape keeps the raw drag endpoints — line and arrow read
    // direction off them, so normalising the corners would flip arrowheads.
    var x1 = s.shapeStartPos!.dx, y1 = s.shapeStartPos!.dy;
    var x2 = s.shapeEndPos!.dx, y2 = s.shapeEndPos!.dy;
    if (s.toolSettings.shapeType == 'circle') {
      final box = circleDragBox(s.shapeStartPos!, s.shapeEndPos!);
      x1 = box.left;
      y1 = box.top;
      x2 = box.right;
      y2 = box.bottom;
    }

    final newElement = ContentElement.shape(
      id: const Uuid().v4(),
      zIndex: nextZIndex(page),
      data: ShapeData(
        shapeType: s.toolSettings.shapeType,
        x1: x1,
        y1: y1,
        x2: x2,
        y2: y2,
        strokeColor: s.toolSettings.color,
        strokeWidth: s.toolSettings.strokeWidth,
      ),
    );

    final updatedPage = pageWithNewElement(page, newElement);
    commitPageEdit(s, fileName, updatedPage,
        undoOf: page,
        alsoState: (n) =>
            n.copyWith(clearShapeStart: true, clearShapeEnd: true));
  }

  // ── Lasso ──

  void clearLassoPath() => _selection.clearLassoPath();

  /// Accept a locally-collected lasso path (from _LassoPathNotifier in the UI)
  /// and run selection, bypassing per-point Riverpod updates.
  void commitLassoPath(List<Offset> path) => _selection.commitLassoPath(path);

  /// Apply the full transform (drag/rotation/scale) atomically: the UI
  /// commits a locally-tracked transform on pointer-up in one state update.
  void commitSelectionTransform({
    required Offset dragOffset,
    required double rotation,
    required double scale,
  }) =>
      _selection.commitSelectionTransform(
          dragOffset: dragOffset, rotation: rotation, scale: scale);

  void applySelectionTransform() => _selection.applySelectionTransform();
}
