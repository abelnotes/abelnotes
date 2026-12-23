part of '../render_engine.dart';

extension _RenderEngineBitmaps on CanvasRenderEngine {
  /// Draws the zoom snapshot (building it from the vector picture on the
  /// first moving frame). False = could not, caller paints the vector path.
  bool _paintZoomSnapshot(
    Canvas canvas,
    ZoomSnapshot snap,
    ui.Picture? cached,
    LassoSelection? lassoSel,
    int imageSig,
    Set<String> Function() selectedIdsSet,
    Offset selDragOffset,
    double selRotation,
    double selScale,
    Offset selCenter,
    double baseScale,
  ) {
    final lassoKey = _StaticPictureCache._lassoKey(lassoSel);
    var img = snap.lookup(pageData, lassoKey, imageSig);
    var region = snap.region;
    if (img == null) {
      try {
        var pic = cached;
        if (pic == null) {
          final rec = ui.PictureRecorder();
          _paintStaticLayers(Canvas(rec), selectedIdsSet(), selDragOffset,
              selRotation, selScale, selCenter, false);
          pic = rec.endRecording();
          CanvasRenderEngine._staticPictureCache.store(
              pageData: pageData,
              zoom: zoom,
              lassoSelection: lassoSel,
              imageSig: imageSig,
              picture: pic);
        }
        // Page plus the drop shadow; pixel density follows the screen, capped.
        region = Rect.fromLTWH(-4, -4, pageData.width + 14, pageData.height + 14);
        final want = zoom * baseScale * devicePixelRatio;
        final px = min(want, CanvasRenderEngine._kSnapshotMaxPx / max(region.width, region.height));
        final w = (region.width * px).ceil(), h = (region.height * px).ceil();
        final rec = ui.PictureRecorder();
        Canvas(rec)
          ..scale(w / region.width, h / region.height)
          ..translate(-region.left, -region.top)
          ..drawPicture(pic);
        final snapPic = rec.endRecording();
        img = snapPic.toImageSync(w, h);
        snapPic.dispose();
        snap.store(img, pageData, lassoKey, imageSig, region);
      } catch (_) {
        snap.markBroken();
        return false;
      }
    }
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      region,
      Paint()..filterQuality = FilterQuality.low,
    );
    return true;
  }

  /// The finished page as bitmap tiles at screen resolution,
  /// so a frame costs a few blits instead of stroking every path again.
  /// Tiles are anchored to the page, so panning keeps them and only newly
  /// shown ones are built. Strokes drawn since are painted over them and
  /// later merged into just the tiles they touch. False = use vector.
  bool _paintLiveBitmap(
    Canvas canvas,
    Size size,
    ZoomSnapshot snap,
    ui.Picture? cached,
    LassoSelection? lassoSel,
    int imageSig,
    Set<String> Function() selectedIdsSet,
    double baseScale,
    double cx,
    double cy,
    bool penDown,
  ) {
    final heavy = CanvasRenderEngine._pageWeight(pageData) >= CanvasRenderEngine._kLiveMinWeight;
    if (snap.liveTiles.isEmpty && !heavy) return false;
    final dpr = devicePixelRatio;
    final s = zoom * baseScale;
    final k = s * dpr; // device px per page unit
    // Page plus its drop shadow, as in the zoom snapshot.
    final region =
        Rect.fromLTWH(-4, -4, pageData.width + 14, pageData.height + 14);
    final pw = (region.width * k).ceil(), ph = (region.height * k).ceil();
    final cols = (pw / CanvasRenderEngine._kTile).ceil(), rows = (ph / CanvasRenderEngine._kTile).ceil();
    if (cols <= 0 || rows <= 0 || cols >= CanvasRenderEngine._kTileStride || rows >= CanvasRenderEngine._kTileStride) {
      return false;
    }
    final tx = panOffset.dx + cx * zoom, ty = panOffset.dy + cy * zoom;
    // Whole device pixels, so neighbouring tiles meet without seams.
    final ox = ((tx + region.left * s) * dpr).roundToDouble();
    final oy = ((ty + region.top * s) * dpr).roundToDouble();
    final c0 = max(0, (-ox / CanvasRenderEngine._kTile).floor());
    final c1 = min(cols - 1, ((size.width * dpr - ox) / CanvasRenderEngine._kTile).ceil() - 1);
    final r0 = max(0, (-oy / CanvasRenderEngine._kTile).floor());
    final r1 = min(rows - 1, ((size.height * dpr - oy) / CanvasRenderEngine._kTile).ceil() - 1);
    // Same 16 Mpx ceiling as the single screen bitmap this replaced.
    if (c0 > c1 || r0 > r1 || (c1 - c0 + 1) * (r1 - r0 + 1) > 64) return false;
    final key = (_StaticPictureCache._lassoKey(lassoSel), imageSig, k);
    // Only drop real tiles: clearing also cancels the pending warm-up.
    if (snap.liveKey != null && snap.liveKey != key) snap.clearLive();
    List<StrokeElement>? overlay;
    if (snap.livePage != null) {
      overlay = identical(snap.livePage, pageData)
          ? const []
          : _appendedStrokes(snap.livePage as PageData?, pageData);
      // Strokes erased or split: only the tiles they touch are repainted.
      if (overlay == null && snap.liveKey == key &&
          _markChangedTiles(snap, region, k, cols, rows)) {
        overlay = const [];
      }
      if (overlay == null) snap.clearLive();
    }
    var missing = [
      for (var r = r0; r <= r1; r++)
        for (var c = c0; c <= c1; c++)
          if (!snap.liveTiles.containsKey(r * CanvasRenderEngine._kTileStride + c))
            r * CanvasRenderEngine._kTileStride + c,
    ];
    if (missing.isNotEmpty) {
      if (!heavy) {
        if (snap.liveTiles.isNotEmpty) snap.clearLive();
        return false;
      }
      // A busy page also gets tiles once the view rests, so dock and popup
      // animations over it stop replaying every stroke.
      if (snap.liveTiles.isEmpty && !penDown && !snap.warmReady(key)) {
        snap.warm(key);
        return false;
      }
    }
    ui.Image? underlay;
    ui.Image tile(int id, void Function(Canvas) paint) {
      final c = id % CanvasRenderEngine._kTileStride, r = id ~/ CanvasRenderEngine._kTileStride;
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec)
        ..translate(-c * CanvasRenderEngine._kTile.toDouble(), -r * CanvasRenderEngine._kTile.toDouble())
        ..scale(k)
        ..translate(-region.left, -region.top);
      paint(canvas);
      final pic = rec.endRecording();
      try {
        return pic.toImageSync(
            min(CanvasRenderEngine._kTile, pw - c * CanvasRenderEngine._kTile), min(CanvasRenderEngine._kTile, ph - r * CanvasRenderEngine._kTile));
      } finally {
        pic.dispose();
      }
    }

    try {
      // Merge pending strokes first: every tile must show the same page state.
      if (overlay != null &&
          overlay.isNotEmpty &&
          (overlay.length > CanvasRenderEngine._kLiveOverlayMax ||
              (!penDown && snap.bakeDue) ||
              missing.isNotEmpty ||
              // Stale tiles paint the page as it is: no strokes on top twice.
              snap.staleTiles.isNotEmpty)) {
        final strokes = overlay;
        final dirty = <int>{};
        for (final e in strokes) {
          dirty.addAll(_tilesUnder(e.data, region, k, cols, rows));
        }
        for (final id in dirty) {
          final old = snap.liveTiles[id];
          if (old == null) continue;
          snap.liveTiles[id] = tile(id, (c) {
            c
              ..save()
              ..translate(region.left, region.top)
              ..scale(1 / k)
              ..translate((id % CanvasRenderEngine._kTileStride) * CanvasRenderEngine._kTile.toDouble(),
                  (id ~/ CanvasRenderEngine._kTileStride) * CanvasRenderEngine._kTile.toDouble())
              ..drawImage(old, Offset.zero, Paint())
              ..restore();
            for (final e in strokes) {
              _paintStroke(c, e.data);
            }
          });
          old.dispose();
        }
        snap.livePage = pageData;
        overlay = const [];
      }
      if (missing.isNotEmpty) {
        var pic = cached;
        if (pic == null) {
          final rec = ui.PictureRecorder();
          _paintStaticLayers(Canvas(rec), selectedIdsSet(), Offset.zero, 0, 1,
              Offset.zero, false);
          pic = rec.endRecording();
          CanvasRenderEngine._staticPictureCache.store(
              pageData: pageData,
              zoom: zoom,
              lassoSelection: lassoSel,
              imageSig: imageSig,
              picture: pic);
        }
        final whole = pic;
        // Shown by a pan: a few a frame, over the zoom bitmap until they are in.
        if (missing.length > CanvasRenderEngine._kTilesPerFrame &&
            snap.liveTiles.isNotEmpty &&
            snap.lookup(pageData, _StaticPictureCache._lassoKey(lassoSel), imageSig) != null) {
          missing = missing.sublist(0, CanvasRenderEngine._kTilesPerFrame);
          underlay = snap.lookup(pageData, _StaticPictureCache._lassoKey(lassoSel), imageSig);
          snap.nudge();
        }
        for (final id in missing) {
          snap.liveTiles[id] = tile(id, (c) => c.drawPicture(whole));
        }
        snap.livePage = pageData;
        snap.liveKey = key;
        overlay = const [];
      }
      if (snap.staleTiles.isNotEmpty && !penDown && snap.bakeDue &&
          (overlay == null || overlay.isEmpty)) {
        final ids = selectedIdsSet();
        for (final id in snap.staleTiles) {
          final old = snap.liveTiles[id];
          if (old == null) continue;
          final c = id % CanvasRenderEngine._kTileStride, r = id ~/ CanvasRenderEngine._kTileStride;
          final T = CanvasRenderEngine._kTile.toDouble();
          snap.liveTiles[id] = tile(id, (canvas) => _paintArea(canvas,
              Rect.fromLTWH(region.left + c * T / k, region.top + r * T / k, T / k, T / k), ids));
          old.dispose();
        }
        snap.staleTiles.clear();
      }
    } catch (_) {
      snap.markBroken();
      snap.clearLive();
      return false;
    }
    if (snap.liveTiles.length > CanvasRenderEngine._kMaxTiles) {
      snap.liveTiles.removeWhere((id, img) {
        final c = id % CanvasRenderEngine._kTileStride, r = id ~/ CanvasRenderEngine._kTileStride;
        final keep = c >= c0 && c <= c1 && r >= r0 && r <= r1;
        if (!keep) img.dispose();
        return !keep;
      });
    }
    final shown = overlay ?? const <StrokeElement>[];
    if (penDown) {
      snap.cancelBake();
    } else if (shown.isNotEmpty || snap.staleTiles.isNotEmpty) {
      snap.scheduleBake();
    } else {
      snap.bakeDue = false;
    }
    final under = underlay;
    if (under != null) {
      canvas.drawImageRect(
          under,
          Rect.fromLTWH(0, 0, under.width.toDouble(), under.height.toDouble()),
          snap.region,
          Paint()..filterQuality = FilterQuality.low);
    }
    canvas
      ..save()
      ..scale(1 / s)
      ..translate(-tx, -ty)
      ..scale(1 / dpr);
    final paint = Paint()..filterQuality = FilterQuality.none;
    for (var r = r0; r <= r1; r++) {
      for (var c = c0; c <= c1; c++) {
        final id = r * CanvasRenderEngine._kTileStride + c;
        final img = snap.staleTiles.contains(id) ? null : snap.liveTiles[id];
        if (img != null) {
          canvas.drawImage(
              img, Offset(ox + c * CanvasRenderEngine._kTile, oy + r * CanvasRenderEngine._kTile), paint);
        }
      }
    }
    canvas.restore();
    if (snap.staleTiles.isNotEmpty) {
      final ids = selectedIdsSet();
      final T = CanvasRenderEngine._kTile.toDouble();
      for (final id in snap.staleTiles) {
        final c = id % CanvasRenderEngine._kTileStride, r = id ~/ CanvasRenderEngine._kTileStride;
        if (c < c0 || c > c1 || r < r0 || r > r1) continue;
        // Where the tile image would land, back in page units.
        _paintArea(canvas, Rect.fromLTWH(((ox + c * T) / dpr - tx) / s,
            ((oy + r * T) / dpr - ty) / s, T / k, T / k), ids);
      }
    }
    for (final e in shown) {
      _paintStroke(canvas, e.data);
    }
    return true;
  }

  /// Where a stroke can leave ink, cached per stroke.
  static final _reach = Expando<Rect>();
  Rect _strokeReach(StrokeData d) => _reach[d] ??= () {
        if (d.points.isEmpty) return Rect.zero;
        var x0 = d.points.first.x, x1 = x0, y0 = d.points.first.y, y1 = y0;
        for (final p in d.points) {
          if (p.x < x0) x0 = p.x;
          if (p.x > x1) x1 = p.x;
          if (p.y < y0) y0 = p.y;
          if (p.y > y1) y1 = p.y;
        }
        final pad = d.baseWidth * 3 + 8;
        return Rect.fromLTRB(x0 - pad, y0 - pad, x1 + pad, y1 + pad);
      }();

  /// Marks stale the tiles under strokes that [pageData] removed or added
  /// since the tiles were made. False when anything else changed, or too much.
  bool _markChangedTiles(ZoomSnapshot snap, Rect region, double k, int cols,
      int rows) {
    final prev = snap.livePage as PageData?;
    if (prev == null ||
        prev.width != pageData.width ||
        prev.height != pageData.height ||
        prev.layers.background != pageData.layers.background) {
      return false;
    }
    final a = prev.layers.content, b = pageData.layers.content;
    final inA = Set<ContentElement>.identity()..addAll(a);
    final inB = Set<ContentElement>.identity()..addAll(b);
    final dirty = <int>{...snap.staleTiles};
    for (final list in [a, b]) {
      final other = identical(list, a) ? inB : inA;
      for (final e in list) {
        if (other.contains(e)) continue;
        if (e is! StrokeElement) return false;
        dirty.addAll(_tilesUnder(e.data, region, k, cols, rows));
        if (dirty.length > CanvasRenderEngine._kMaxRepaintTiles) return false;
      }
    }
    snap.staleTiles
      ..clear()
      ..addAll(dirty.where(snap.liveTiles.containsKey));
    snap.livePage = pageData;
    // Rebuilt once the eraser rests.
    snap.cancelBake();
    return true;
  }

  /// Sheet and the strokes reaching [area], clipped to it.
  void _paintArea(Canvas canvas, Rect area, Set<String> ids) {
    canvas
      ..save()
      ..clipRect(area);
    _paintSheet(canvas);
    _paintContent(canvas, ids, Offset.zero, 0, 1, Offset.zero, false, null,
        _Part.all, cull: area);
    canvas.restore();
  }

  /// Tiles a stroke can mark, with room for the widest pen and curve overshoot.
  Iterable<int> _tilesUnder(
      StrokeData d, Rect region, double k, int cols, int rows) sync* {
    if (d.points.isEmpty) return;
    var x0 = d.points.first.x, x1 = x0, y0 = d.points.first.y, y1 = y0;
    for (final p in d.points) {
      if (p.x < x0) x0 = p.x;
      if (p.x > x1) x1 = p.x;
      if (p.y < y0) y0 = p.y;
      if (p.y > y1) y1 = p.y;
    }
    final pad = d.baseWidth * 3 + 8;
    final ca = max(0, ((x0 - pad - region.left) * k / CanvasRenderEngine._kTile).floor());
    final cb = min(cols - 1, ((x1 + pad - region.left) * k / CanvasRenderEngine._kTile).floor());
    final ra = max(0, ((y0 - pad - region.top) * k / CanvasRenderEngine._kTile).floor());
    final rb = min(rows - 1, ((y1 + pad - region.top) * k / CanvasRenderEngine._kTile).floor());
    for (var r = ra; r <= rb; r++) {
      for (var c = ca; c <= cb; c++) {
        yield r * CanvasRenderEngine._kTileStride + c;
      }
    }
  }

  /// Strokes [next] adds on top of [prev], or null if anything else changed.
  List<StrokeElement>? _appendedStrokes(PageData? prev, PageData next) {
    if (prev == null ||
        prev.width != next.width ||
        prev.height != next.height ||
        prev.layers.background != next.layers.background) {
      return null;
    }
    final a = prev.layers.content, b = next.layers.content;
    if (b.length <= a.length) return null;
    var top = -1 << 31;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return null;
      final z = a[i].zIndex;
      if (z > top) top = z;
    }
    final added = <StrokeElement>[];
    for (var i = a.length; i < b.length; i++) {
      final e = b[i];
      if (e is! StrokeElement || e.zIndex < top) return null;
      added.add(e);
    }
    return added;
  }

  /// Layers 0-3 of [paint]: shadow, background, border, content. Recorded
  /// into a `ui.Picture` once per (pageData, zoom-bucket, lassoSelection)
  /// and replayed by subsequent paint calls — see [CanvasRenderEngine._staticPictureCache].
  /// Images are baked into the cached picture at their proper zIndex
  /// (no live update path), so the cache lookup is gated on
  /// [_allImageAssetsDecoded] — corrupt assets count as decoded so a
  /// single broken PNG doesn't permanently disable the cache.
  void _paintStaticLayers(
    Canvas canvas,
    Set<String> selectedIdsSet,
    Offset selDragOffset,
    double selRotation,
    double selScale,
    Offset selCenter,
    bool hasTransform, {
    ({
      String elementId,
      Offset dragOffset,
      double rotationDelta,
      double scaleW,
      double scaleH,
    })? liveEl,
    _Part part = _Part.all,
  }) {
    if (part != _Part.selection) {
      _paintSheet(canvas);
    }
    _paintContent(canvas, selectedIdsSet, selDragOffset, selRotation, selScale,
        selCenter, hasTransform, liveEl, part);
  }

  void _paintSheet(Canvas canvas) {
    // 0. Page shadow — three flat offset rects of decreasing alpha.
    // Replaces a `MaskFilter.blur(sigma:8)` Gaussian which Skia
    // re-rasterises every layer invalidation (60 Hz during eraser =
    // ~525 k pixel × kernel ops/frame). Three flat fills look almost
    // identical at normal zoom but cost ~100× less per frame.
    // Skipped in infinite/scratch mode — an edgeless whiteboard has no
    // sheet to cast a shadow or draw a border around. E-ink: border only.
    if (!infiniteCanvas && !CanvasRenderEngine._einkContrast) {
      final shadowOuter = Paint()..color = const Color(0x14000000);
      final shadowMid = Paint()..color = const Color(0x1F000000);
      final shadowInner = Paint()..color = const Color(0x29000000);
      final w = pageData.width, h = pageData.height;
      canvas.drawRect(Rect.fromLTWH(5, 5, w, h), shadowOuter);
      canvas.drawRect(Rect.fromLTWH(3.5, 3.5, w, h), shadowMid);
      canvas.drawRect(Rect.fromLTWH(2, 2, w, h), shadowInner);
    }

    // 1. Page background (white rect)
    _paintBackground(canvas, pageData.layers.background);

    // 2. Page border
    if (!infiniteCanvas) _paintPageBorder(canvas);
  }

  void _paintContent(
    Canvas canvas,
    Set<String> selectedIdsSet,
    Offset selDragOffset,
    double selRotation,
    double selScale,
    Offset selCenter,
    bool hasTransform,
    ({
      String elementId,
      Offset dragOffset,
      double rotationDelta,
      double scaleW,
      double scaleH,
    })? liveEl,
    _Part part, {
    Rect? cull,
  }) {
    // 3. Content elements (cached sort to avoid O(n log n) per frame)
    final sortedContent = CanvasRenderEngine._getSortedContent(pageData.layers.content);

    for (final element in sortedContent) {
      // Written by a newer build: kept on save, never painted.
      if (element is UnknownElement) continue;
      if (cull != null && element is StrokeElement &&
          !_strokeReach(element.data).overlaps(cull)) {
        continue;
      }
      // Type-discriminate via `is` (zero-alloc) instead of `.map(...)`
      // — the freezed-generated `map(stroke:..., text:..., image:..., shape:...)`
      // allocates 4 closure objects per call. With 200 elements × 2
      // closure-quartets per iteration that was 1 600 needless
      // allocations per cache-miss frame, all immediately dead.
      final String id;
      if (element is StrokeElement) {
        id = element.id;
      } else if (element is TextElement) {
        id = element.id;
      } else if (element is ImageElement) {
        id = element.id;
      } else if (element is ShapeElement) {
        id = element.id;
      } else {
        id = element.id;
      }
      final isSelected = selectedIdsSet.contains(id);
      if (part == _Part.rest && isSelected) continue;
      if (part == _Part.selection && !isSelected) continue;

      final isLiveTarget = liveEl != null && liveEl.elementId == id;

      // If this element is being moved/rotated/scaled via lasso, apply transform
      if (isSelected && hasTransform) {
        canvas.save();
        canvas.translate(selDragOffset.dx, selDragOffset.dy);
        canvas.translate(selCenter.dx, selCenter.dy);
        if (selScale != 1.0) {
          canvas.scale(selScale);
        }
        if (selRotation != 0.0) {
          canvas.rotate(selRotation);
        }
        canvas.translate(-selCenter.dx, -selCenter.dy);
      }
      // Single-element live transform (drag/rotate/resize via image handles).
      if (isLiveTarget) {
        canvas.save();
        canvas.translate(liveEl.dragOffset.dx, liveEl.dragOffset.dy);
        // Anchor: rotation pivots around the element's CENTER, but
        // scale must pivot around its TOP-LEFT to match the resize
        // handle's math (newBounds = orig.tl + (sw*W, sh*H), where the
        // handle keeps top-left fixed and the dragOffset captures any
        // top/left edge displacement). Using center as the scale anchor
        // (the prior behaviour) made the image grow symmetrically from
        // the centre while the handle tracked top-left → image visually
        // drifted off the handle frame as the user dragged. Choose the
        // anchor based on which transform is active; for the typical
        // "drag a corner" gesture this is scale-only, so top-left
        // anchor applies and the image sticks to the handles.
        final hasScale = liveEl.scaleW != 1.0 || liveEl.scaleH != 1.0;
        final hasRotation = liveEl.rotationDelta != 0.0;
        if (hasRotation) {
          final c = _elementCenter(element);
          canvas.translate(c.dx, c.dy);
          canvas.rotate(liveEl.rotationDelta);
          canvas.translate(-c.dx, -c.dy);
        }
        // Text is a reflow FRAME, not a bitmap: a canvas.scale here would
        // stretch the glyphs during the drag and then visibly snap back
        // to normal on release (resizeTextElement reflows at the new
        // width instead of scaling). Skip the geometric scale for text
        // and instead re-lay-out the paragraph at the live width below —
        // dragOffset is already applied above, unconditionally.
        if (hasScale && element is! TextElement) {
          final tl = _elementTopLeft(element);
          canvas.translate(tl.dx, tl.dy);
          canvas.scale(liveEl.scaleW, liveEl.scaleH);
          canvas.translate(-tl.dx, -tl.dy);
        }
      }

      element.map(unknown: (u) => u,
        stroke: (e) => previewStrokes
            ? _paintStrokePreview(canvas, e.data)
            : _paintStroke(canvas, e.data),
        text: (e) {
          if (isLiveTarget && liveEl.scaleW != 1.0) {
            _paintText(canvas, e.data, widthOverride: e.data.width * liveEl.scaleW);
          } else {
            _paintText(canvas, e.data);
          }
        },
        image: (e) => _paintImage(canvas, e.data),
        shape: (e) => _paintShape(canvas, e.data),
        math: (e) => _paintMath(canvas, e.data),
      );

      if (isLiveTarget) canvas.restore();
      if (isSelected && hasTransform) {
        canvas.restore();
      }
    }
  }

  /// True iff every ImageElement on this page has a decoded ui.Image in
  /// imageCache OR is flagged as corrupt (placeholder is the final
  /// rendered output, no live update will arrive). Used by the
  /// picture-cache build to decide whether to store the recorded
  /// picture: storing while images are still legitimately decoding
  /// would bake placeholders that only refresh on the next pageData
  /// identity change. Treating corrupt as "decoded" matters because
  /// otherwise a single broken PNG (common after the 1024-byte
  /// truncation incidents) blocks the cache forever and every frame
  /// re-records the full static layers — sustained-core CPU on idle.
  bool _allImageAssetsDecoded() {
    // The Expando memoizes "page has any async-decoded content" — images
    // OR typeset math. A page with neither short-circuits to true.
    final hasAsync = CanvasRenderEngine._hasImageCache[pageData];
    if (hasAsync == false) return true;
    final live = _liveImageCache;
    final liveMath = _liveMathCache;
    var sawAny = false;
    for (final el in pageData.layers.content) {
      if (el is ImageElement) {
        sawAny = true;
        final p = el.data.assetPath;
        if (p.isEmpty) continue;
        if (live[p] == null && !corruptAssetIds.contains(p)) {
          return false;
        }
      } else if (el is MathElement) {
        // Math rasterizes async like an image — until its raster lands
        // (or permanently fails) the placeholder is non-final, so the
        // static picture must NOT be cached yet (would bake the box).
        sawAny = true;
        final d = el.data;
        final key = mathCacheKey(
            d.latex, d.color, d.fontSize, d.displayMode, mathPixelRatio);
        if (liveMath[key] == null && !failedMathKeys.contains(key)) {
          return false;
        }
      }
    }
    // Populate the "page has any async content" Expando on first walk so
    // stroke-only pages can short-circuit on subsequent frames.
    CanvasRenderEngine._hasImageCache[pageData] ??= sawAny;
    return true;
  }

  /// Identity signature of the decoded ui.Images (and math rasters) this
  /// page's elements resolve to RIGHT NOW. Part of the static-picture cache
  /// key: when _evictDistantImages disposes a texture and the asset is
  /// later re-decoded, the new ui.Image has a new identity — without this
  /// in the key, lookup() kept returning the Picture recorded against the
  /// disposed texture (stale pixels forever) while pinning the evicted
  /// texture's GPU memory alive, defeating the eviction entirely. Same for
  /// corrupt→healed asset transitions (placeholder baked into the cached
  /// Picture never refreshed).
  int _pageImageSignature() {
    if (CanvasRenderEngine._hasImageCache[pageData] == false) return 0;
    final live = _liveImageCache;
    final liveMath = _liveMathCache;
    var sig = 0;
    for (final el in pageData.layers.content) {
      if (el is ImageElement) {
        final img = live[el.data.assetPath];
        if (img != null) {
          sig = 0x1fffffff & (sig + identityHashCode(img));
        }
      } else if (el is MathElement) {
        final d = el.data;
        final key = mathCacheKey(
            d.latex, d.color, d.fontSize, d.displayMode, mathPixelRatio);
        final r = liveMath[key];
        if (r != null) {
          sig = 0x1fffffff & (sig + identityHashCode(r.image));
        }
      }
    }
    return sig;
  }
}
