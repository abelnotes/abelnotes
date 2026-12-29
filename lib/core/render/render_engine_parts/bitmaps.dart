part of '../render_engine.dart';

extension _RenderEngineBitmaps on CanvasRenderEngine {
  /// What tiles and cells are cut from: the page plus its drop shadow, and the
  /// ink beyond its edge. An endless sketch gets a fixed stretch around it.
  Rect get _bitmapRegion => infiniteCanvas
      ? Rect.fromLTWH(-2 * pageData.width, -2 * pageData.height,
          5 * pageData.width, 5 * pageData.height)
      : _regions[pageData] ??= _reachingOut(_plainRegion, pageData.layers.content);

  /// [_bitmapRegion] for tiles of [k] pixels per page unit: whole tiles from
  /// the page's own, so ink over the edge adds tiles and moves none.
  Rect _regionAt(double k) {
    final all = _bitmapRegion, base = _plainRegion;
    if (all == base) return base;
    final t = CanvasRenderEngine._kTile / k;
    double whole(double over) => (over / t).ceilToDouble() * t;
    return Rect.fromLTRB(
        base.left - whole(base.left - all.left),
        base.top - whole(base.top - all.top),
        base.right + whole(all.right - base.right),
        base.bottom + whole(all.bottom - base.bottom));
  }

  /// The region the live tiles of [k] belong to, now that the page changed;
  /// tiles, patches and spots made for a smaller one get their new place.
  Rect _alignTiles(ZoomSnapshot snap, double k) {
    final region = _regionAt(k), old = snap.liveRegion;
    snap.liveRegion = region;
    if (old == null || old == region || snap.liveTiles.isEmpty) return region;
    const T = CanvasRenderEngine._kTile, stride = CanvasRenderEngine._kTileStride;
    final dc = ((old.left - region.left) * k / T).round(), dr = ((old.top - region.top) * k / T).round();
    final by = Offset(dc * T.toDouble(), dr * T.toDouble());
    // The last column and row were cut short at the old edge.
    final whole = {
      for (final e in snap.liveTiles.entries)
        if (e.value.width == T && e.value.height == T) e.key,
    };
    int moved(int id) => id + dr * stride + dc;
    Map<int, V> move<V>(Map<int, V> all, V Function(V) shift) =>
        {for (final e in all.entries) if (whole.contains(e.key)) moved(e.key): shift(e.value)};
    void refill<V>(Map<int, V> all, V Function(V) shift) {
      final next = move(all, shift);
      all
        ..clear()
        ..addAll(next);
    }

    for (final id in snap.liveTiles.keys.toList()) {
      if (whole.contains(id)) continue;
      snap.liveTiles[id]!.dispose();
      ZoomSnapshot.dropPatchesOf(snap.patches, id);
    }
    refill(snap.liveTiles, (v) => v);
    refill(snap.patches, (v) => [
          for (final p in v) (area: p.area.shift(by), from: p.from, image: p.image)
        ]);
    refill(snap.staleSpots, (v) => [for (final r in v) r.shift(by)]);
    refill(snap.staleSince, (v) => v);
    return region;
  }

  Rect get _plainRegion =>
      Rect.fromLTWH(-4, -4, pageData.width + 14, pageData.height + 14);

  static final _regions = Expando<Rect>();

  /// The region of a page changed from [prev]: only what is new can widen it,
  /// and it never shrinks, so the tiles keep their place.
  void _regionFrom(PageData? prev) {
    if (infiniteCanvas || prev == null || _regions[pageData] != null) return;
    final known = _regions[prev];
    if (known == null ||
        prev.pageId != pageData.pageId ||
        prev.width != pageData.width ||
        prev.height != pageData.height) {
      return;
    }
    _regions[pageData] =
        _reachingOut(known, _differing(prev.layers.content, pageData.layers.content).fresh);
  }

  /// [region] grown over the ink of [elements] that leaves the page, at most
  /// four pages far.
  Rect _reachingOut(Rect region, Iterable<ContentElement> elements) {
    final page = Rect.fromLTWH(0, 0, pageData.width, pageData.height);
    var out = region;
    for (final e in elements) {
      final r = _elementReach(e);
      if (r == null || !r.isFinite || r.isEmpty) continue;
      // The reach has room to spare: ink near the edge is not over it.
      final ink = e is StrokeElement ? r.deflate(e.data.baseWidth * 2.5 + 8) : r;
      if (page.expandToInclude(ink) == page) continue;
      out = out.expandToInclude(r);
    }
    final page4 = Rect.fromLTRB(-4 * page.width, -4 * page.height, 5 * page.width, 5 * page.height);
    return out == region ? region : out.intersect(page4);
  }

  /// Where [e] can leave ink; null = unknown.
  Rect? _elementReach(ContentElement e) {
    if (e is StrokeElement) return _strokeReach(e.data);
    if (e is UnknownElement) return Rect.zero;
    final box = getElementBounds(e);
    if (box == null) return null;
    if (e is TextElement) {
      // Its box may be older than its text.
      final h = buildTextParagraph(e.data).height;
      return Rect.fromLTWH(box.left, box.top, box.width, max(box.height, h)).inflate(8);
    }
    // An arrow's head stands out of the box.
    return box.inflate(e is ShapeElement ? e.data.strokeWidth * 2 + 18 : 4);
  }

  /// The part of the page on screen, in page units.
  Rect _shownPart(Size size, double s, double tx, double ty) =>
      Rect.fromLTRB(-tx / s, -ty / s, (size.width - tx) / s, (size.height - ty) / s)
          .intersect(_bitmapRegion);

  /// Cell [id] of the moving view's grid, in page units.
  Rect _cellRect(int id) {
    final region = _bitmapRegion;
    const n = ZoomSnapshot.grid;
    final w = region.width / n, h = region.height / n;
    return Rect.fromLTWH(region.left + (id % n) * w, region.top + (id ~/ n) * h, w, h);
  }

  /// Whether the tiles kept from before the zoom hide all of [area].
  bool _backCovers(ZoomSnapshot snap, Rect area) {
    if (snap.back.isEmpty) return false;
    final region = snap.backRegion ?? _regionAt(snap.backK);
    final t = CanvasRenderEngine._kTile / snap.backK;
    const e = 1e-6; // an area ending on a tile's edge does not need the next
    for (var r = ((area.top - region.top) / t + e).floor(); r <= ((area.bottom - region.top) / t - e).floor(); r++) {
      for (var c = ((area.left - region.left) / t + e).floor(); c <= ((area.right - region.left) / t - e).floor(); c++) {
        if (!snap.back.containsKey(r * CanvasRenderEngine._kTileStride + c)) return false;
      }
    }
    return true;
  }

  /// Cells of [area] that neither a tile from before the zoom nor a bitmap
  /// shows yet.
  List<int> _cellsMissing(ZoomSnapshot snap, Rect area) => [
        for (var id = 0; id < ZoomSnapshot.grid * ZoomSnapshot.grid; id++)
          if (!snap.cells.containsKey(id) && _cellRect(id).overlaps(area) &&
              !_backCovers(snap, _cellRect(id).intersect(area)))
            id,
      ];

  /// Draws what is known of the page at any scale: cells, then the tiles from
  /// before the zoom. In [bare] cells, where there is neither, [recorded] or
  /// just the paper.
  void _paintBackdrop(Canvas canvas, ZoomSnapshot snap, Rect area,
      List<int> bare, ui.Picture? recorded) {
    // Not antialiased: neighbours share their edge without a seam.
    final paint = Paint()
      ..filterQuality = FilterQuality.low
      ..isAntiAlias = false;
    for (final id in bare) {
      canvas
        ..save()
        ..clipRect(_cellRect(id), doAntiAlias: false)
        ..drawPicture(recorded ?? _sheetPicture(snap))
        ..restore();
    }
    for (final e in snap.cells.entries) {
      final at = _cellRect(e.key);
      if (!at.overlaps(area) || _backCovers(snap, at.intersect(area))) continue;
      canvas.drawImageRect(e.value,
          Rect.fromLTWH(0, 0, e.value.width.toDouble(), e.value.height.toDouble()), at, paint);
    }
    final region = snap.backRegion ?? _regionAt(snap.backK);
    for (final e in snap.back.entries) {
      final img = e.value;
      final to = _backRect(snap, e.key);
      if (!to.overlaps(area)) continue;
      canvas.drawImageRect(
          img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), to, paint);
      final patches = snap.backPatches[e.key];
      if (patches == null) continue;
      canvas
        ..save()
        ..translate(region.left, region.top)
        ..scale(1 / snap.backK);
      for (final patch in patches) {
        _drawPatch(canvas, patch, paint);
      }
      canvas.restore();
    }
  }

  ui.Picture _sheetPicture(ZoomSnapshot snap) => snap.sheet(
          (pageData.layers.background, pageData.width, pageData.height, zoom), () {
        final rec = ui.PictureRecorder();
        _paintSheet(Canvas(rec));
        return rec.endRecording();
      });

  /// Draws the page while the zoom moves, from bitmaps. False = could not,
  /// caller paints the vector path.
  bool _paintZoomSnapshot(
    Canvas canvas,
    Size size,
    ZoomSnapshot snap,
    ui.Picture? cached,
    int imageSig,
    double baseScale,
    double cx,
    double cy,
  ) {
    _regionFrom(snap.livePage as PageData?);
    final Object content =
        (imageSig, CanvasRenderEngine._widthStyleCounter);
    final s = zoom * baseScale;
    final area = _shownPart(size, s, panOffset.dx + cx * zoom, panOffset.dy + cy * zoom);
    if (area.isEmpty) return true;
    try {
      snap.keepOnly(pageData, content);
      if (snap.liveTiles.isNotEmpty) {
        if (snap.liveKey?.$1 == content &&
            (snap.liveWhole || snap.back.isEmpty) &&
            _settleTiles(snap)) {
          snap.liveToBack();
        } else {
          snap.clearLive();
        }
      }
      if (infiniteCanvas) return _paintOpenZoom(canvas, snap, area, cached);
      var missing = _cellsMissing(snap, area);
      // The page as recorded at another zoom does for a few frames.
      final recorded = cached ??
          (infiniteCanvas ? null : CanvasRenderEngine.recordedPage(pageData));
      // Nothing to show meanwhile: all of them now.
      final bare = snap.back.isEmpty && snap.cells.isEmpty && recorded == null;
      if (missing.isNotEmpty) {
        final region = _bitmapRegion;
        if (snap.cells.isEmpty) {
          snap.cellPx = min(s * devicePixelRatio,
              CanvasRenderEngine._kSnapshotMaxPx / max(region.width, region.height));
        }
        final spent = Stopwatch()..start();
        var built = 0;
        for (final id in missing) {
          if (!bare && built > 0 && !_mayBuildMore(spent, built)) break;
          final at = _cellRect(id);
          final w = (at.width * snap.cellPx).ceil(), h = (at.height * snap.cellPx).ceil();
          final rec = ui.PictureRecorder();
          final c = Canvas(rec)
            ..scale(w / at.width, h / at.height)
            ..translate(-at.left, -at.top);
          _paintPart(c, snap, at, cached);
          final pic = rec.endRecording();
          try {
            snap.storeCell(id, pic.toImageSync(w, h), pageData, content);
          } finally {
            pic.dispose();
          }
          built++;
        }
        missing = missing.sublist(built);
        if (missing.isNotEmpty) snap.nudge();
      }
      _paintBackdrop(canvas, snap, area, missing, recorded);
      return true;
    } catch (_) {
      snap.markBroken();
      snap.clear();
      return false;
    }
  }

  /// An endless sketch while the zoom moves: its tiles, and around them, where
  /// zooming out shows more, the ink itself.
  bool _paintOpenZoom(Canvas canvas, ZoomSnapshot snap, Rect area, ui.Picture? cached) {
    if (snap.back.isEmpty) return false;
    if (!_backCovers(snap, area)) {
      canvas.save();
      for (final id in snap.back.keys) {
        canvas.clipRect(_backRect(snap, id), clipOp: ui.ClipOp.difference, doAntiAlias: false);
      }
      _paintPart(canvas, snap, area, cached);
      canvas.restore();
    }
    _paintBackdrop(canvas, snap, area, const [], null);
    return true;
  }

  /// Where tile [id] from before the zoom lies, in page units.
  Rect _backRect(ZoomSnapshot snap, int id) {
    final img = snap.back[id]!;
    return _tileRect(id).topLeft / snap.backK + (snap.backRegion ?? _regionAt(snap.backK)).topLeft &
        Size(img.width / snap.backK, img.height / snap.backK);
  }

  /// Bitmaps built in one frame stay within a slice of it. The GPU work of a
  /// native build is not in the time measured here, so their number counts too.
  static bool _mayBuildMore(Stopwatch spent, int built) =>
      built < 4 && spent.elapsedMicroseconds < 4000;

  /// The empty sheet within [area]. Endless paper is only as big as asked, with
  /// room for the marks that stand half inside.
  void _paintPaperUnder(Canvas canvas, ZoomSnapshot snap, Rect area) =>
      infiniteCanvas
          ? _paintInfinitePaper(canvas, area.inflate(4))
          : canvas.drawPicture(_sheetPicture(snap));

  /// The page within [area], which the caller clips or cuts to.
  void _paintPart(Canvas canvas, ZoomSnapshot snap, Rect area, ui.Picture? cached) {
    if (cached != null) {
      if (infiniteCanvas) _paintPaperUnder(canvas, snap, area);
      canvas.drawPicture(cached);
      return;
    }
    _paintPaperUnder(canvas, snap, area);
    _paintContent(canvas, const {}, Offset.zero, 0, 1, Offset.zero, false, null,
        _Part.all, cull: area);
  }

  /// One step of making tile [id]: a quarter of it, or the four put together.
  /// True once the tile is in.
  bool _growTile(ZoomSnapshot snap, int id, Rect region, double k, int pw, int ph,
      ui.Picture? cached) {
    const half = CanvasRenderEngine._kTile ~/ 2;
    final all = snap.piecesOf(pageData, id);
    final at = _tileRect(id).topLeft;
    Offset corner(int i) => Offset((i % 2) * half.toDouble(), (i ~/ 2) * half.toDouble());
    if (all.length < 4) {
      final px = at + corner(all.length);
      final w = min(half, pw - px.dx.toInt()), h = min(half, ph - px.dy.toInt());
      if (w <= 0 || h <= 0) {
        all.add(null);
        return false;
      }
      final part = region.topLeft + px / k & Size(w / k, h / k);
      final rec = ui.PictureRecorder();
      _paintPart(
          Canvas(rec)
            ..translate(-px.dx, -px.dy)
            ..scale(k)
            ..translate(-region.left, -region.top),
          snap, part, cached);
      final pic = rec.endRecording();
      try {
        all.add(pic.toImageSync(w, h));
      } finally {
        pic.dispose();
      }
      return false;
    }
    snap.liveTiles[id] = _makeTile(id, region, k, pw, ph, (c) {
      c
        ..translate(region.left, region.top)
        ..scale(1 / k);
      for (final (i, img) in all.indexed) {
        if (img != null) c.drawImage(img, at + corner(i), Paint());
      }
    });
    snap.dropPieces(id);
    return true;
  }

  /// Brings the live tiles to the page as it is now. False when they cannot.
  bool _settleTiles(ZoomSnapshot snap) {
    final k = snap.liveKey?.$2;
    if (k == null) return false;
    final region = _alignTiles(snap, k);
    final pw = (region.width * k).ceil(), ph = (region.height * k).ceil();
    if (!identical(snap.livePage, pageData)) {
      final added = _appendedStrokes(snap.livePage as PageData?, pageData);
      final spots = added != null
          ? _spotsOf([for (final e in added) e.data], region, k, pw, ph)
          : _changedSpots(snap, region, k, pw, ph);
      if (spots == null) return false;
      _markStale(snap, spots, added: added);
    }
    _patchStale(snap, region, k);
    // Left: spots over the page's edge.
    for (final id in snap.staleSpots.keys.toList()) {
      _mergeTile(snap, id, region, k, pw, ph);
    }
    return true;
  }

  /// Tile [id] of the page bitmap of [pw] x [ph] pixels at [k] per page unit.
  ui.Image _makeTile(int id, Rect region, double k, int pw, int ph,
      void Function(Canvas) paint) {
    const T = CanvasRenderEngine._kTile;
    final c = id % CanvasRenderEngine._kTileStride, r = id ~/ CanvasRenderEngine._kTileStride;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)
      ..translate(-c * T.toDouble(), -r * T.toDouble())
      ..scale(k)
      ..translate(-region.left, -region.top);
    paint(canvas);
    final pic = rec.endRecording();
    try {
      return pic.toImageSync(min(T, pw - c * T), min(T, ph - r * T));
    } finally {
      pic.dispose();
    }
  }

  void _paintAdded(Canvas canvas, List<StrokeElement> strokes) {
    for (final e in strokes) {
      _paintStroke(canvas, e.data);
    }
  }

  /// Puts the patches and stale spots of tile [id] into its bitmap.
  void _mergeTile(ZoomSnapshot snap, int id, Rect region, double k, int pw,
      int ph) {
    final old = snap.liveTiles[id];
    if (old == null) return;
    final at = _tileRect(id);
    snap.liveTiles[id] = _makeTile(id, region, k, pw, ph, (c) {
      c
        ..save()
        ..translate(region.left, region.top)
        ..scale(1 / k)
        ..drawImage(old, at.topLeft, Paint());
      for (final patch in snap.patches[id] ?? const <TilePatch>[]) {
        _drawPatch(c, patch, Paint());
      }
      c.restore();
      final added = snap.staleAdded;
      for (final spot in snap.staleSpots[id] ?? const <Rect>[]) {
        c
          ..save()
          ..translate(region.left, region.top)
          ..scale(1 / k)
          ..clipRect(spot, doAntiAlias: false);
        if (added == null) c.drawRect(at, Paint()..blendMode = BlendMode.clear);
        c
          ..scale(k)
          ..translate(-region.left, -region.top);
        added == null
            ? _paintSpot(c, snap, spot, region, k)
            : _paintAdded(c, added);
        c.restore();
      }
    });
    old.dispose();
    ZoomSnapshot.dropPatchesOf(snap.patches, id);
    if (snap.patches.isEmpty) snap.patchPixels = 0;
    snap.staleSpots.remove(id);
    snap.staleSince.remove(id);
  }

  /// Whether tile [id] is remade once the pen rests: a few patches cost less
  /// than that.
  static bool _toMerge(ZoomSnapshot snap, int id) =>
      snap.staleSpots.containsKey(id) ||
      (snap.patches[id]?.length ?? 0) > (snap.patchPixels > _kRestPatchPixels ? 0 : 8);

  /// Each patch keeps its whole bitmap alive: past 16 MB none stay at rest.
  static const int _kRestPatchPixels = 4 << 20;

  static bool _anyToMerge(ZoomSnapshot snap) =>
      snap.staleSpots.isNotEmpty || snap.patches.keys.any((id) => _toMerge(snap, id));

  /// In the pixels of the tile bitmap, which has whole ones under every patch.
  static void _drawPatch(Canvas canvas, TilePatch p, Paint paint) =>
      canvas.drawImageRect(p.image, p.from & p.area.size, p.area, paint);

  static List<Rect> _cut(Rect r, int side) => [
        for (var y = r.top; y < r.bottom; y += side)
          for (var x = r.left; x < r.right; x += side)
            Rect.fromLTRB(x, y, min(x + side, r.right), min(y + side, r.bottom)),
      ];

  /// Cuts the stale spots larger than [side] pixels, so each fits a bitmap.
  static void _cutSpots(ZoomSnapshot snap, int side) {
    for (final e in snap.staleSpots.entries) {
      if (!e.value.any((r) => r.width > side || r.height > side)) continue;
      final cut = [for (final r in e.value) ..._cut(r, side)];
      e.value
        ..clear()
        ..addAll(cut);
    }
  }

  /// Turns the stale spots into patches when they fit in one bitmap, which has
  /// one of two sizes: a web build pays for each bitmap and each change of
  /// size. Not those over the page's edge: its shadow is see-through, so a
  /// patch would not hide what is under it.
  /// True when it made one.
  bool _patchStale(ZoomSnapshot snap, Rect region, double k) {
    final sheet = Rect.fromLTRB(-region.left * k, -region.top * k,
        (pageData.width - region.left) * k, (pageData.height - region.top) * k);
    bool inside(Rect px) =>
        infiniteCanvas ||
        px.left >= sheet.left && px.top >= sheet.top &&
        px.right <= sheet.right && px.bottom <= sheet.bottom;
    // Strokes on top need only the pixels under them, not the ink again. Spots
    // left out here are then painted whole: no stroke goes in twice.
    var side = CanvasRenderEngine._kTile ~/ 2;
    final added = snap.staleSpots.isEmpty ? snap.staleAdded = null : snap.staleAdded;
    var spots = [
      for (final e in snap.staleSpots.entries)
        if (snap.liveTiles.containsKey(e.key))
          for (final px in e.value)
            if (inside(px)) (id: e.key, px: px),
    ];
    if (spots.isEmpty) return false;
    // A larger bitmap takes a web frame by itself: pieces, one a frame. Ink to
    // draw again is worth that only for few of them.
    final few = added != null ||
        CanvasRenderEngine.tilesInPieces &&
            spots.fold(0.0, (sum, s) => sum + s.px.width * s.px.height) < 3 * side * side;
    if (few && spots.any((s) => s.px.width > side || s.px.height > side)) {
      _cutSpots(snap, side);
      spots = [
        for (final s in spots)
          for (final px in _cut(s.px, side)) (id: s.id, px: px),
      ];
    }
    spots.sort((a, b) => b.px.height.compareTo(a.px.height));
    var places = _pack([for (final s in spots) s.px.size], side);
    if (places == null && few) {
      // Those left over are drawn over their tile meanwhile.
      var n = spots.length;
      while ((places = _pack([for (final s in spots.take(n)) s.px.size], side)) == null) {
        n = min(n - 1, (n * .8).floor());
      }
      spots = spots.sublist(0, n);
      snap.nudge();
    }
    if (places == null) {
      side *= 2;
      places = _pack([for (final s in spots) s.px.size], side);
    }
    if (places == null) return false;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (final (i, (:id, :px)) in spots.indexed) {
      c
        ..save()
        ..clipRect(places[i] & px.size, doAntiAlias: false)
        ..translate(places[i].dx - px.left, places[i].dy - px.top);
      final tile = added == null ? null : snap.liveTiles[id];
      if (tile != null) {
        c.drawImage(tile, _tileRect(id).topLeft, Paint());
        for (final patch in snap.patches[id] ?? const <TilePatch>[]) {
          _drawPatch(c, patch, Paint());
        }
      }
      c
        ..scale(k)
        ..translate(-region.left, -region.top);
      if (tile == null) {
        _paintSpot(c, snap, px, region, k);
      } else {
        for (final e in added!) {
          _paintStroke(c, e.data);
        }
      }
      c.restore();
    }
    final pic = rec.endRecording();
    final ui.Image img;
    try {
      img = pic.toImageSync(side, side);
    } finally {
      pic.dispose();
    }
    for (final (i, (:id, :px)) in spots.indexed) {
      final over = snap.patches[id] ??= [];
      over.removeWhere((p) {
        final hidden = px.expandToInclude(p.area) == px;
        if (hidden) p.image.dispose();
        return hidden;
      });
      over.add((area: px, from: places[i], image: img.clone()));
      final left = snap.staleSpots[id]!..remove(px);
      if (left.isEmpty) {
        snap.staleSpots.remove(id);
        snap.staleSince.remove(id);
      }
    }
    snap.patchPixels += side * side;
    img.dispose();
    return true;
  }

  /// A tile with too many patches gets one that hides most of them, a quarter
  /// of the bitmap the whole tile would take. False when there is none to win.
  bool _fusePatches(ZoomSnapshot snap, Rect region, double k) {
    const side = CanvasRenderEngine._kTile ~/ 2;
    for (final MapEntry(key: id, value: all) in snap.patches.entries) {
      final tile = snap.liveTiles[id];
      if (all.length <= CanvasRenderEngine._kFusePatches || tile == null) continue;
      final at = _tileRect(id);
      // Not over the page's edge, see [_patchStale].
      final room = at.intersect(infiniteCanvas
          ? at
          : Rect.fromLTRB(
              (-region.left * k).ceilToDouble(),
              (-region.top * k).ceilToDouble(),
              ((pageData.width - region.left) * k).floorToDouble(),
              ((pageData.height - region.top) * k).floorToDouble()));
      if (room.width < 1 || room.height < 1) continue;
      final w0 = min(side, room.width.toInt()), h0 = min(side, room.height.toInt());
      bool within(Rect r, Rect w) =>
          r.left >= w.left && r.top >= w.top && r.right <= w.right && r.bottom <= w.bottom;
      var most = 0;
      var win = Rect.zero;
      for (final a in all) {
        final w = Rect.fromLTWH(
            min(a.area.left, room.right - w0), min(a.area.top, room.bottom - h0),
            w0.toDouble(), h0.toDouble());
        if (!within(w, room)) continue;
        var n = 0;
        for (final p in all) {
          if (within(p.area, w)) n++;
        }
        if (n > most) (most, win) = (n, w);
      }
      if (most < 4) continue;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec)
        ..translate(-win.left, -win.top)
        ..drawImage(tile, at.topLeft, Paint());
      for (final p in all) {
        _drawPatch(c, p, Paint());
      }
      final pic = rec.endRecording();
      final ui.Image img;
      try {
        img = pic.toImageSync(w0, h0);
      } finally {
        pic.dispose();
      }
      all.removeWhere((p) {
        final hidden = within(p.area, win);
        if (hidden) p.image.dispose();
        return hidden;
      });
      all.add((area: win, from: Offset.zero, image: img));
      snap.patchPixels += side * side;
      return true;
    }
    return false;
  }

  /// Rows of [sizes], tallest first, in a square of [side]; null = no room.
  static List<Offset>? _pack(List<Size> sizes, int side) {
    final out = <Offset>[];
    var x = 0.0, y = 0.0, row = 0.0;
    for (final s in sizes) {
      if (x > 0 && x + s.width > side) {
        x = 0;
        y += row + 1;
        row = 0;
      }
      if (s.width > side || y + s.height > side) return null;
      out.add(Offset(x, y));
      x += s.width + 1;
      row = max(row, s.height);
    }
    return out;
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
    int imageSig,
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
    _regionFrom(snap.livePage as PageData?);
    var region = _regionAt(k);
    final pw = (region.width * k).ceil(), ph = (region.height * k).ceil();
    final cols = (pw / CanvasRenderEngine._kTile).ceil(), rows = (ph / CanvasRenderEngine._kTile).ceil();
    if (cols <= 0 || rows <= 0 || cols >= CanvasRenderEngine._kTileStride || rows >= CanvasRenderEngine._kTileStride) {
      return false;
    }
    final tx = panOffset.dx + cx * zoom, ty = panOffset.dy + cy * zoom;
    // Panned beyond the stretch that has tiles.
    if (infiniteCanvas &&
        (-tx / s < region.left || -ty / s < region.top ||
            (size.width - tx) / s > region.right || (size.height - ty) / s > region.bottom)) {
      return false;
    }
    // Whole device pixels, so neighbouring tiles meet without seams.
    final ox = ((tx + region.left * s) * dpr).roundToDouble();
    final oy = ((ty + region.top * s) * dpr).roundToDouble();
    final c0 = max(0, (-ox / CanvasRenderEngine._kTile).floor());
    final c1 = min(cols - 1, ((size.width * dpr - ox) / CanvasRenderEngine._kTile).ceil() - 1);
    final r0 = max(0, (-oy / CanvasRenderEngine._kTile).floor());
    final r1 = min(rows - 1, ((size.height * dpr - oy) / CanvasRenderEngine._kTile).ceil() - 1);
    // Same 16 Mpx ceiling as the single screen bitmap this replaced.
    if (c0 > c1 || r0 > r1 || (c1 - c0 + 1) * (r1 - r0 + 1) > 64) return false;
    final Object content =
        (imageSig, CanvasRenderEngine._widthStyleCounter);
    final key = (content, k);
    // Only drop real tiles: clearing also cancels the pending warm-up.
    if (snap.liveKey != null && snap.liveKey != key) snap.clearLive();
    region = _alignTiles(snap, k);
    List<StrokeElement>? overlay;
    if (snap.livePage != null) {
      overlay = identical(snap.livePage, pageData)
          ? const []
          : _appendedStrokes(snap.livePage as PageData?, pageData);
      // Strokes erased or split: only the spots they covered are repainted.
      if (overlay == null && snap.liveKey == key) {
        final spots = _changedSpots(snap, region, k, pw, ph);
        if (spots != null) {
          _markStale(snap, spots);
          overlay = const [];
        }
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
      snap.keepOnly(pageData, content);
      // A busy page also gets tiles once the view rests, so dock and popup
      // animations over it stop replaying every stroke. After a zoom the
      // bitmaps it moved with stay until the tiles are in.
      if ((snap.back.isEmpty && snap.cells.isEmpty) && snap.liveTiles.isEmpty && !penDown && !snap.warmReady(key)) {
        snap.warm(key);
        return false;
      }
    }
    final shownPart = _shownPart(size, s, tx, ty);
    var underlay = false;
    try {
      // Every tile must show the same page state: strokes drawn over them
      // so far join the spots to bring up to date, all in one frame.
      final rested = !penDown && snap.bakeDue;
      final pending = overlay ?? const <StrokeElement>[];
      if (pending.isNotEmpty &&
          (pending.length > CanvasRenderEngine._kLiveOverlayMax ||
              rested ||
              missing.isNotEmpty ||
              // Stale spots paint the page as it is: no stroke twice. Unless
              // they lack only strokes: newer ones wait above them.
              (snap.staleSpots.isNotEmpty && snap.staleAdded == null))) {
        _markStale(snap, _spotsOf([for (final e in pending) e.data], region, k, pw, ph),
            added: pending);
        overlay = const [];
      }
      // Little to redo becomes patches at once; the rest is drawn as vectors
      // until its tiles are merged, a few a frame.
      final spent = Stopwatch()..start();
      // On the web one bitmap is what a frame has room for.
      final full = CanvasRenderEngine.tilesInPieces &&
              _fusePatches(snap, region, k) ||
          _patchStale(snap, region, k) && CanvasRenderEngine.tilesInPieces;
      final now = snap.clock.elapsedMilliseconds;
      var merged = 0;
      for (final id in {...snap.staleSpots.keys, ...snap.patches.keys}) {
        final since = snap.staleSince[id];
        // Too many patches are fused first thing next frame.
        if (full && (snap.patches[id]?.length ?? 0) <= CanvasRenderEngine._kMaxPatches) continue;
        if ((rested && _toMerge(snap, id)) ||
            (since != null && now - since >= CanvasRenderEngine._kStaleSettleMs) ||
            (snap.patches[id]?.length ?? 0) > CanvasRenderEngine._kMaxPatches) {
          if (merged > 0 && (!rested || !_mayBuildMore(spent, merged))) break;
          _mergeTile(snap, id, region, k, pw, ph);
          merged++;
        }
      }
      if (rested && _anyToMerge(snap)) snap.nudge();
      if (missing.isNotEmpty) {
        // A few a frame while something shows the page under them.
        final cells = !infiniteCanvas && _cellsMissing(snap, shownPart).isEmpty;
        final covered = infiniteCanvas || cached != null || cells;
        var built = merged;
        var steps = full ? max(merged, 1) : merged;
        for (final id in missing) {
          if (covered && steps > 0 && (penDown || !_mayBuildMore(spent, steps))) break;
          final at = _tileRect(id);
          final part = Rect.fromLTRB(at.left / k + region.left, at.top / k + region.top,
              at.right / k + region.left, at.bottom / k + region.top);
          if (CanvasRenderEngine.tilesInPieces &&
              // Under them bitmaps, not ink drawn again each frame.
              (cells || _backCovers(snap, part))) {
            var whole = false;
            do {
              whole = _growTile(snap, id, region, k, pw, ph, cached);
              steps++;
            } while (!whole && !penDown && _mayBuildMore(spent, steps));
            if (!whole) break;
            built++;
            continue;
          }
          steps++;
          snap.liveTiles[id] = _makeTile(id, region, k, pw, ph,
              (c) => _paintPart(c, snap, part, cached));
          built++;
        }
        missing = missing.sublist(built - merged);
        if (missing.isNotEmpty) {
          underlay = true;
          snap.nudge();
        }
        snap.livePage = pageData;
        snap.liveKey = key;
        overlay = const [];
      }
      snap.liveWhole = missing.isEmpty;
      if (missing.isEmpty) snap.clearBack();
      if (missing.isEmpty && !penDown) _readyReach(snap);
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
      for (final id in snap.patches.keys.toList()) {
        if (!snap.liveTiles.containsKey(id)) ZoomSnapshot.dropPatchesOf(snap.patches, id);
      }
      snap.staleSpots.removeWhere((id, _) => !snap.liveTiles.containsKey(id));
      snap.staleSince.removeWhere((id, _) => !snap.liveTiles.containsKey(id));
    }
    final shown = overlay ?? const <StrokeElement>[];
    if (penDown) {
      snap.cancelBake();
    } else if (shown.isNotEmpty || _anyToMerge(snap)) {
      snap.scheduleBake();
    } else {
      snap.bakeDue = false;
    }
    if (underlay) {
      canvas.save();
      // Whole device pixels: the tiles that are in join what is under the rest.
      final at = Offset(ox / dpr - tx, oy / dpr - ty) / s;
      for (var r = r0; r <= r1; r++) {
        for (var c = c0; c <= c1; c++) {
          final id = r * CanvasRenderEngine._kTileStride + c;
          if (!snap.liveTiles.containsKey(id)) continue;
          final t = _tileRect(id);
          canvas.clipRect(at + t.topLeft / k & t.size / k,
              clipOp: ui.ClipOp.difference, doAntiAlias: false);
        }
      }
      if (infiniteCanvas) {
        for (final id in missing) {
          final t = _tileRect(id);
          final part = region.topLeft + t.topLeft / k & t.size / k;
          if (_backCovers(snap, part)) continue;
          canvas
            ..save()
            ..clipRect(at + t.topLeft / k & t.size / k, doAntiAlias: false);
          _paintPart(canvas, snap, part, cached);
          canvas.restore();
        }
        _paintBackdrop(canvas, snap, shownPart, const [], null);
      } else if (_cellsMissing(snap, shownPart).isEmpty) {
        _paintBackdrop(canvas, snap, shownPart, const [], null);
      } else if (cached != null) {
        canvas.drawPicture(cached);
      }
      canvas.restore();
    }
    canvas
      ..save()
      ..scale(1 / s)
      ..translate(-tx, -ty)
      ..scale(1 / dpr)
      ..translate(ox, oy);
    final paint = Paint()..filterQuality = FilterQuality.none;
    for (var r = r0; r <= r1; r++) {
      for (var c = c0; c <= c1; c++) {
        final id = r * CanvasRenderEngine._kTileStride + c;
        final img = snap.liveTiles[id];
        if (img == null) continue;
        final at = _tileRect(id).topLeft;
        final spots = snap.staleSpots[id];
        final patches = snap.patches[id] ?? const <TilePatch>[];
        final added = snap.staleAdded;
        if (spots == null || added != null) {
          canvas.drawImage(img, at, paint);
          for (final patch in patches) {
            _drawPatch(canvas, patch, paint);
          }
          for (final spot in spots ?? const <Rect>[]) {
            canvas
              ..save()
              ..clipRect(spot, doAntiAlias: false)
              ..scale(k)
              ..translate(-region.left, -region.top);
            _paintAdded(canvas, added!);
            canvas.restore();
          }
          continue;
        }
        canvas.save();
        for (final spot in spots) {
          canvas.clipRect(spot, clipOp: ui.ClipOp.difference, doAntiAlias: false);
        }
        canvas.drawImage(img, at, paint);
        for (final patch in patches) {
          _drawPatch(canvas, patch, paint);
        }
        canvas.restore();
        for (final spot in spots) {
          canvas
            ..save()
            ..clipRect(spot, doAntiAlias: false)
            ..scale(k)
            ..translate(-region.left, -region.top);
          _paintSpot(canvas, snap, spot, region, k);
          canvas.restore();
        }
      }
    }
    canvas.restore();
    for (final e in shown) {
      _paintStroke(canvas, e.data);
    }
    return true;
  }

  /// Where a stroke can leave ink, cached per stroke.
  static final _reach = Expando<Rect>();
  Rect _strokeReach(StrokeData d) => _reach[d] ??= () {
        final box = strokeBox(d);
        return box == null ? Rect.zero : box.inflate(d.baseWidth * 3 + 8);
      }();

  /// Works out [_strokeReach] a little at a time while the pen is up: the
  /// first touch of the eraser needs it for every stroke.
  void _readyReach(ZoomSnapshot snap) {
    final content = pageData.layers.content;
    if (identical(snap.reachOf, content)) return;
    final spent = Stopwatch()..start();
    for (final e in content) {
      if (e is! StrokeElement || _reach[e.data] != null) continue;
      _strokeReach(e.data);
      if (spent.elapsedMicroseconds > 1500) return snap.nudge();
    }
    snap.reachOf = content;
  }

  /// Where tile [id] sits in the bitmap, in device pixels.
  static Rect _tileRect(int id) {
    const T = CanvasRenderEngine._kTile;
    return Rect.fromLTWH(
        (id % CanvasRenderEngine._kTileStride) * T.toDouble(),
        (id ~/ CanvasRenderEngine._kTileStride) * T.toDouble(),
        T.toDouble(),
        T.toDouble());
  }

  static (List<ContentElement>, List<ContentElement>,
      ({List<ContentElement> gone, List<ContentElement> fresh}))? _lastDiff;

  /// What [b] no longer has of [a], and what is new in it, by identity.
  static ({List<ContentElement> gone, List<ContentElement> fresh}) _differing(
      List<ContentElement> a, List<ContentElement> b) {
    // Asked twice a frame for the same two pages.
    final known = _lastDiff;
    if (known != null && identical(known.$1, a) && identical(known.$2, b)) return known.$3;
    final diff = _diffOf(a, b);
    _lastDiff = (a, b, diff);
    return diff;
  }

  static ({List<ContentElement> gone, List<ContentElement> fresh}) _diffOf(
      List<ContentElement> a, List<ContentElement> b) {
    // Most of the list is the same objects in the same place.
    var i0 = 0, endA = a.length, endB = b.length;
    while (i0 < endA && i0 < endB && identical(a[i0], b[i0])) {
      i0++;
    }
    while (endA > i0 && endB > i0 && identical(a[endA - 1], b[endB - 1])) {
      endA--;
      endB--;
    }
    final inA = Set<ContentElement>.identity()..addAll(a.getRange(i0, endA));
    final inB = Set<ContentElement>.identity()..addAll(b.getRange(i0, endB));
    return (
      gone: [for (var i = i0; i < endA; i++) if (!inB.contains(a[i])) a[i]],
      fresh: [for (var i = i0; i < endB; i++) if (!inA.contains(b[i])) b[i]],
    );
  }

  /// The spots, by tile and in bitmap pixels, where elements removed or added
  /// since the tiles were made show. Null when anything else changed.
  Map<int, List<Rect>>? _changedSpots(
      ZoomSnapshot snap, Rect region, double k, int pw, int ph) {
    final prev = snap.livePage as PageData?;
    if (prev == null ||
        prev.pageId != pageData.pageId ||
        prev.width != pageData.width ||
        prev.height != pageData.height ||
        prev.layers.background != pageData.layers.background) {
      return null;
    }
    final (:gone, :fresh) = _differing(prev.layers.content, pageData.layers.content);
    final changed = <StrokeData>[];
    final pieces = Set<ContentElement>.identity();
    // By their first sample: a page holds thousands of strokes.
    final byStart = Map<StrokePoint, List<StrokeElement>>.identity();
    if (gone.isNotEmpty) {
      for (final e in fresh) {
        if (e is StrokeElement && e.data.points.isNotEmpty) (byStart[e.data.points.first] ??= []).add(e);
      }
    }
    // Pictures, text and shapes count with their whole box.
    final boxes = <Rect>[];
    for (final e in gone) {
      if (e is StrokeElement) {
        changed.addAll(_cutParts(e, byStart, pieces) ?? [e.data]);
        continue;
      }
      final box = _elementReach(e);
      if (box == null) return null;
      boxes.add(box);
    }
    for (final e in fresh) {
      if (e is StrokeElement) {
        if (!pieces.contains(e)) changed.add(e.data);
        continue;
      }
      final box = _elementReach(e);
      if (box == null) return null;
      boxes.add(box);
    }
    return _spotsOf(changed, region, k, pw, ph, boxes: boxes);
  }

  /// [added]: all that changed is these strokes, on top of the page.
  void _markStale(ZoomSnapshot snap, Map<int, List<Rect>> spots,
      {List<StrokeElement>? added}) {
    snap.staleAdded = snap.staleSpots.isEmpty ? added : null;
    final now = snap.clock.elapsedMilliseconds;
    spots.forEach((id, rects) {
      if (!snap.liveTiles.containsKey(id)) return;
      final all = snap.staleSpots[id] ??= [];
      for (final r in rects) {
        _addSpot(all, r);
      }
      snap.staleSince[id] = now;
    });
    snap.livePage = pageData;
    // Merged into the tiles once the pen rests.
    snap.cancelBake();
  }

  /// Where [strokes] can leave ink, tile by tile: close around the line, not
  /// the box around all of it.
  Map<int, List<Rect>> _spotsOf(
      Iterable<StrokeData> strokes, Rect region, double k, int pw, int ph,
      {List<Rect> boxes = const []}) {
    const T = CanvasRenderEngine._kTile, stride = CanvasRenderEngine._kTileStride;
    final out = <int, List<Rect>>{};
    void markIn(Map<int, Rect> near, Rect r) {
      // Whole pixels, so a spot's edge falls on no half-covered one.
      final px = Rect.fromLTRB(
          max(0.0, ((r.left - region.left) * k).floorToDouble()),
          max(0.0, ((r.top - region.top) * k).floorToDouble()),
          min(pw.toDouble(), ((r.right - region.left) * k).ceilToDouble()),
          min(ph.toDouble(), ((r.bottom - region.top) * k).ceilToDouble()));
      if (px.isEmpty) return;
      for (var y = px.top ~/ T; y * T < px.bottom; y++) {
        for (var x = px.left ~/ T; x * T < px.right; x++) {
          final id = y * stride + x;
          final part = px.intersect(_tileRect(id));
          near[id] = near[id]?.expandToInclude(part) ?? part;
        }
      }
    }

    for (final box in boxes) {
      final near = <int, Rect>{};
      markIn(near, box);
      near.forEach((id, r) => _addSpot(out[id] ??= [], r));
    }
    for (final d in strokes) {
      final p = d.points;
      final near = <int, Rect>{};
      void mark(Rect r) => markIn(near, r);
      // Filled: the ink is not only along the line.
      if (d.toolType == kTechnicalFillTool) mark(_strokeReach(d));
      for (var i = 0; i < p.length; i++) {
        final q = p[i + 1 < p.length ? i + 1 : i];
        final a = Offset(p[i].x, p[i].y), b = Offset(q.x, q.y);
        // Room for the widest pen, and for the curve to swing out.
        mark(Rect.fromPoints(a, b)
            .inflate(d.baseWidth * 3 + 8 + (b - a).distance * .2));
      }
      near.forEach((id, r) => _addSpot(out[id] ??= [], r));
    }
    return out;
  }

  /// The parts of [stroke] that look different once the eraser left only its
  /// pieces, looked up in [byStart] by their first sample and added to [pieces]:
  /// around the cuts, not all along it. Null when not known: the whole stroke has to count.
  List<StrokeData>? _cutParts(StrokeElement whole,
      Map<StrokePoint, List<StrokeElement>> byStart, Set<ContentElement> pieces) {
    final stroke = whole.data;
    // Ink that shows its own overlaps, or a pattern along the line, changes
    // far from the cut too.
    if ((stroke.toolType != 'pen' && stroke.toolType != 'ballpoint') ||
        stroke.isHighlighter ||
        stroke.opacity < 1 ||
        stroke.color >>> 24 != 0xFF) {
      return null;
    }
    final points = stroke.points, n = points.length;
    final same = Uint8List(n); // samples whose ink stays as it was
    final mine = <ContentElement>[];
    for (var from = 0; from < n; from++) {
      for (final e in byStart[points[from]] ?? const <StrokeElement>[]) {
        final d = e.data;
        if (e.zIndex != whole.zIndex ||
            d.toolType != stroke.toolType ||
            d.isHighlighter ||
            d.opacity != stroke.opacity ||
            d.color != stroke.color ||
            d.baseWidth != stroke.baseWidth) {
          continue;
        }
        // Pieces hold the very samples of the stroke.
        final to = from + d.points.length - 1;
        if (to >= n || !identical(points[to], d.points.last)) continue;
        mine.add(e);
        // Smoothing and curve carry a cut a few samples along the line.
        const reach = 8;
        final a = from == 0 ? 0 : from + reach;
        final b = to == n - 1 ? n : to + 1 - reach;
        if (a < b) same.fillRange(a, b, 1);
      }
    }
    if (mine.isEmpty) return null;
    pieces.addAll(mine);
    final parts = <StrokeData>[];
    for (var i = 0; i < n; i++) {
      if (same[i] == 1) continue;
      var j = i;
      while (j + 1 < n && same[j + 1] == 0) {
        j++;
      }
      parts.add(stroke.copyWith(points: points.sublist(max(0, i - 1), min(n, j + 2))));
      i = j;
    }
    return parts;
  }

  /// Adds [spot], joined with those it overlaps; past [_kMaxStaleSpots] it
  /// joins the one that grows least.
  static void _addSpot(List<Rect> spots, Rect spot) {
    var s = spot;
    for (var i = 0; i < spots.length;) {
      if (!spots[i].overlaps(s)) {
        i++;
        continue;
      }
      s = s.expandToInclude(spots.removeAt(i));
      i = 0;
    }
    if (spots.length >= CanvasRenderEngine._kMaxStaleSpots) {
      double area(Rect r) => r.width * r.height;
      var best = 0;
      var least = double.infinity;
      for (var i = 0; i < spots.length; i++) {
        final grown = area(spots[i].expandToInclude(s)) - area(spots[i]);
        if (grown < least) {
          least = grown;
          best = i;
        }
      }
      return _addSpot(spots, s.expandToInclude(spots.removeAt(best)));
    }
    spots.add(s);
  }

  /// Sheet and the strokes reaching [spot]; the caller clips to it.
  void _paintSpot(Canvas canvas, ZoomSnapshot snap, Rect spot, Rect region,
      double k) {
    final area = Rect.fromLTRB(
        region.left + spot.left / k,
        region.top + spot.top / k,
        region.left + spot.right / k,
        region.top + spot.bottom / k);
    _paintPaperUnder(canvas, snap, area);
    _paintContent(canvas, const {}, Offset.zero, 0, 1, Offset.zero, false, null,
        _Part.all, cull: area);
  }

  /// Strokes [next] adds on top of [prev], or null if anything else changed.
  List<StrokeElement>? _appendedStrokes(PageData? prev, PageData next) {
    if (prev == null ||
        prev.pageId != next.pageId ||
        prev.width != next.width ||
        prev.height != next.height ||
        prev.layers.background != next.layers.background) {
      return null;
    }
    final a = prev.layers.content, b = next.layers.content;
    if (b.length <= a.length) return null;
    // Not a shift: on the web -1 << 31 is +2147483648.
    var top = -0x7fffffff;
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
  /// into a `ui.Picture` once per (pageData, zoom-bucket)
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
  }) {
    _paintSheet(canvas);
    _paintContent(canvas, selectedIdsSet, selDragOffset, selRotation, selScale,
        selCenter, hasTransform, liveEl, _Part.all);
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
            : _paintStroke(canvas, e.data, cull: cull),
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
