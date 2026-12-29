part of '../render_engine.dart';

extension _RenderEngineStrokes on CanvasRenderEngine {
  /// Fill a variable-width ribbon along the given interpolated points.
  /// Extracted from the fountain-pen code so the calligraphy branch can
  /// share the same crisp-edge polygon fill.
  _Ribbon _ribbonOf(List<_InterpolatedPoint> interp, int zoomBucket) {
    final count = interp.length;
    final nxArr = List<double>.filled(count, 0.0);
    final nyArr = List<double>.filled(count, 0.0);
    for (int i = 0; i < count; i++) {
      double dx, dy;
      if (i == 0) {
        dx = interp[1].x - interp[0].x;
        dy = interp[1].y - interp[0].y;
      } else if (i == count - 1) {
        dx = interp[i].x - interp[i - 1].x;
        dy = interp[i].y - interp[i - 1].y;
      } else {
        dx = interp[i + 1].x - interp[i - 1].x;
        dy = interp[i + 1].y - interp[i - 1].y;
      }
      final len = sqrt(dx * dx + dy * dy);
      if (len > 0.0001) {
        nxArr[i] = -dy / len;
        nyArr[i] = dx / len;
      } else if (i > 0) {
        nxArr[i] = nxArr[i - 1];
        nyArr[i] = nyArr[i - 1];
      }
    }
    final path = _newPath();
    final hw0 = (interp[0].w * 0.5).clamp(0.2, 999.0);
    path.moveTo(interp[0].x + nxArr[0] * hw0, interp[0].y + nyArr[0] * hw0);
    for (int i = 1; i < count; i++) {
      final hw = (interp[i].w * 0.5).clamp(0.2, 999.0);
      path.lineTo(interp[i].x + nxArr[i] * hw, interp[i].y + nyArr[i] * hw);
    }
    for (int i = count - 1; i >= 0; i--) {
      final hw = (interp[i].w * 0.5).clamp(0.2, 999.0);
      path.lineTo(interp[i].x - nxArr[i] * hw, interp[i].y - nyArr[i] * hw);
    }
    path.close();
    return (
      zoomBucket: zoomBucket,
      path: path,
      a: Offset(interp.first.x, interp.first.y),
      ra: hw0,
      b: Offset(interp.last.x, interp.last.y),
      rb: (interp.last.w * 0.5).clamp(0.2, 999.0),
    );
  }

  void _drawRibbon(Canvas canvas, _Ribbon r, Color fillColor) {
    final paint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas
      ..drawPath(r.path, paint)
      ..drawCircle(r.a, r.ra, paint)
      ..drawCircle(r.b, r.rb, paint);
  }

  void _drawRuns(Canvas canvas, List<_PathRun> runs, Paint paint, Rect? cull) {
    for (final run in runs) {
      if (cull != null && !run.reaches(cull)) continue;
      paint.strokeWidth = run.width;
      canvas.drawPath(run.path, paint);
    }
  }

  /// One draw call per stroke: the points go to the canvas in a single
  /// array instead of a path built point by point.
  void _paintStrokePreview(Canvas canvas, StrokeData stroke) {
    final pts = stroke.points;
    if (stroke.isHighlighter ||
        pts.length < 2 ||
        isTechnicalTool(stroke.toolType)) {
      _paintStroke(canvas, stroke);
      return;
    }
    final xy = Float32List(pts.length * 2);
    for (var i = 0; i < pts.length; i++) {
      xy[2 * i] = pts[i].x;
      xy[2 * i + 1] = pts[i].y;
    }
    canvas.drawRawPoints(
      ui.PointMode.polygon,
      xy,
      Paint()
        ..color = Color(stroke.color).withValues(alpha: stroke.opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke.toolType == 'brush'
            ? stroke.baseWidth * 1.5
            : stroke.baseWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
  }

  /// [live]: the stroke is being drawn, and comes back longer next frame.
  /// [cull]: ink that does not reach it may be left out.
  void _paintStroke(Canvas canvas, StrokeData stroke,
      {bool live = false, Rect? cull}) {
    if (stroke.points.isEmpty) return;
    // Single-point stroke = Apple Pencil quick tap. Render as a filled
    // circle proportional to baseWidth so dots actually appear (the old
    // `< 2` early-return silently dropped them).
    if (stroke.points.length == 1) {
      final p = stroke.points.first;
      final color = Color(stroke.color);
      final paint = Paint()
        ..color = stroke.isHighlighter
            ? CanvasRenderEngine.highlighterInk(color)
            : color.withValues(alpha: stroke.opacity)
        ..style = PaintingStyle.fill
        ..blendMode =
            stroke.isHighlighter ? BlendMode.darken : BlendMode.srcOver
        ..isAntiAlias = true;
      // Match the per-tool width math: pen ~baseWidth, brush 1.5×, etc.
      // Bumped 0.55 → 0.75 so single-tap dots are actually visible
      // (a tap left a 1.5 px diameter dot at default — sub-pixel on
      // many displays). Now ~2.6 px at default baseWidth, matching
      // GoodNotes/Notability quick-tap visibility.
      double radius = stroke.baseWidth * 0.75;
      if (stroke.toolType == 'brush') radius *= 1.4;
      if (stroke.toolType == 'highlighter') radius = stroke.baseWidth * 0.6;
      // Pressure factor: floor 0.6 + slope 0.4 (was 0.4+0.6) keeps
      // body on the worst-case-light Apple Pencil quick tap.
      final pf = 0.6 + p.pressure * 0.4;
      canvas.drawCircle(Offset(p.x, p.y), (radius * pf).clamp(0.5, 50.0), paint);
      return;
    }

    if (isTechnicalTool(stroke.toolType)) {
      paintTechnicalStroke(canvas, stroke, pixel: _devicePixel);
      return;
    }

    final color = Color(stroke.color);

    if (stroke.isHighlighter) {
      // Highlighter: flat width, see [CanvasRenderEngine.highlighterInk].
      final paint = Paint()
        ..color = CanvasRenderEngine.highlighterInk(color)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = stroke.baseWidth
        ..blendMode = BlendMode.darken
        ..isAntiAlias = true;
      var path = pathFactory == null ? CanvasRenderEngine._highlighterPathCache[stroke] : null;
      if (path == null) {
        path = _newPath()..moveTo(stroke.points[0].x, stroke.points[0].y);
        for (int i = 1; i < stroke.points.length; i++) {
          path.lineTo(stroke.points[i].x, stroke.points[i].y);
        }
        if (pathFactory == null) CanvasRenderEngine._highlighterPathCache[stroke] = path;
      }
      canvas.drawPath(path, paint);
      return;
    }

    // Ballpoint: simple line-by-line with mild pressure
    if (stroke.toolType == 'ballpoint') {
      final paint = Paint()
        ..color = color.withValues(alpha: stroke.opacity)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      final zoomBucketKey = (zoom / 0.5).round();
      final cached = pathFactory == null ? CanvasRenderEngine._strokePathCache[stroke] : null;
      if (cached != null && (_anyDetail || cached.zoomBucket == zoomBucketKey)) {
        _drawRuns(canvas, cached.runs, paint, cull);
        return;
      }
      final runs = _strokeRuns(
          stroke,
          [for (final p in stroke.points) p.pressure],
          [(p) => stroke.baseWidth * ballpointWidthFactor(p)],
          live: live).single;
      if (pathFactory == null) CanvasRenderEngine._strokePathCache[stroke] = _StrokeCacheEntry(zoomBucketKey, runs);
      _drawRuns(canvas, runs, paint, cull);
      return;
    }

    // Brush: wide, soft edges via multiple overlapping strokes
    if (stroke.toolType == 'brush') {
      final zoomBucketKey = (zoom / 0.5).round();
      final cached = pathFactory == null ? CanvasRenderEngine._brushPathCache[stroke] : null;
      if (cached != null && (_anyDetail || cached.zoomBucket == zoomBucketKey)) {
        for (final layer in cached.layers) {
          final paint = Paint()
            ..color = color.withValues(alpha: layer.alpha)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true;
          _drawRuns(canvas, layer.runs, paint, cull);
        }
        return;
      }
      double widthMul(int layer) => 1.0 + layer * 0.6;
      final layerRuns = _strokeRuns(
          stroke,
          [for (final p in stroke.points) p.pressure],
          [
            for (var layer = 0; layer < 3; layer++)
              (p) => stroke.baseWidth * widthMul(layer) * (0.2 + p * 0.8),
          ],
          live: live);
      final layers = <_BrushLayer>[];
      for (int layer = 0; layer < 3; layer++) {
        final alpha = (stroke.opacity * (0.3 - layer * 0.08)).clamp(0.05, 1.0);
        final runs = layerRuns[layer];
        layers.add(_BrushLayer(alpha, runs));
        final paint = Paint()
          ..color = color.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true;
        _drawRuns(canvas, runs, paint, cull);
      }
      if (pathFactory == null) CanvasRenderEngine._brushPathCache[stroke] = _BrushCacheEntry(zoomBucketKey, layers);
      return;
    }

    // ── Calligraphy brush (variable-width, velocity + angle driven) ──
    // Like a dip-pen nib: thick when moving slowly OR along the nib axis
    // (NE→SW by convention), thin on fast movement orthogonal to the nib.
    // Renders as a filled polygon between the two offset edges (same
    // technique as fountain pen below) so edges stay crisp at any zoom.
    if (stroke.toolType == 'calligraphy') {
      final ink = color.withValues(alpha: stroke.opacity);
      final zoomBucketKey = (zoom / 0.5).round();
      final cached = pathFactory == null ? CanvasRenderEngine._ribbonCache[stroke] : null;
      if (cached != null && (_anyDetail || cached.zoomBucket == zoomBucketKey)) {
        _drawRibbon(canvas, cached, ink);
        return;
      }
      final n = stroke.points.length;
      // Nib angle: 45° (NE-SW), traditional italic calligraphy direction.
      // Strokes moving perpendicular to this axis get the full nib width;
      // strokes moving parallel to it get the thin side.
      const nibAngle = -pi / 4;
      final nibDx = cos(nibAngle);
      final nibDy = sin(nibAngle);

      final velocities = List<double>.filled(n, 0.0);
      final angleFactors = List<double>.filled(n, 1.0);
      for (int i = 1; i < n; i++) {
        final dx = stroke.points[i].x - stroke.points[i - 1].x;
        final dy = stroke.points[i].y - stroke.points[i - 1].y;
        final len = sqrt(dx * dx + dy * dy);
        velocities[i] = len;
        if (len > 0.001) {
          // cos of angle between motion direction and nib axis, 0..1.
          // Parallel (cos = 1) → thin side, perpendicular (cos = 0) → fat side.
          final cosTheta = ((dx * nibDx + dy * nibDy) / len).abs();
          // Smooth falloff: thin at 20% base when parallel, 150% when perp.
          angleFactors[i] = 1.5 - 1.3 * cosTheta;
        }
      }
      if (n > 1) {
        velocities[0] = velocities[1];
        angleFactors[0] = angleFactors[1];
      }

      final calligWidths = List<double>.filled(n, stroke.baseWidth);
      for (int i = 0; i < n; i++) {
        // Velocity scales from 2.2× (stationary) down to 0.25× (very fast).
        // The wide range is what makes calligraphy feel "inked": a slow
        // pause on a letter apex deposits a visible blob.
        final vF = (2.2 - (velocities[i] / 10.0).clamp(0.0, 1.95));
        final pF = 0.4 + stroke.points[i].pressure * 0.6;
        calligWidths[i] = stroke.baseWidth * pF * vF * angleFactors[i];
      }
      // Heavy smoothing (4 passes) because angle changes point-to-point
      // would otherwise create sawtooth edges on the rendered ribbon.
      for (int pass = 0; pass < 4; pass++) {
        for (int i = 1; i < n - 1; i++) {
          calligWidths[i] = (calligWidths[i - 1] + calligWidths[i] * 2 + calligWidths[i + 1]) / 4;
        }
      }

      final interp = _catmullRomAdaptiveWithWidth(stroke.points, calligWidths, zoom);
      if (interp.length < 2) return;
      final ribbon = _ribbonOf(interp, zoomBucketKey);
      if (pathFactory == null) CanvasRenderEngine._ribbonCache[stroke] = ribbon;
      _drawRibbon(canvas, ribbon, ink);
      return;
    }

    // ── Fountain pen (default "pen") ──
    // CACHE FAST-PATH FIRST — before any interpolation work. The
    // cache lookup is O(1) on the StrokeData identity (Expando) and a
    // hit means we skip all of velocity sqrt, smoothing passes, and
    // adaptive Catmull-Rom (192k math ops for a 100-stroke page).
    // Mirrors the ballpoint/brush branches above; the pen branch
    // previously checked the cache AFTER all this precompute, wasting
    // the cache's whole purpose on every cache-miss frame.
    final zoomBucketKey = (zoom / 0.5).round();
    final cachedRuns = pathFactory == null ? CanvasRenderEngine._strokePathCache[stroke] : null;
    if (cachedRuns != null && (_anyDetail || cachedRuns.zoomBucket == zoomBucketKey)) {
      final paint = Paint()
        ..color = color.withValues(alpha: stroke.opacity)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      _drawRuns(canvas, cachedRuns.runs, paint, cull);
      return;
    }

    // Cache miss — compute per-original-point width from pressure +
    // velocity, smooth, then interpolate through adaptive Catmull-Rom.
    //
    // Width-modulation curves tuned (0.36.x) to feel closer to GoodNotes:
    //   - pressure: 0.45 → 1.05 (was 0.15 → 1.0). The old lower bound made
    //     the stroke "anorexic" at light touches and especially at the
    //     start/end of a fast scribble where Apple Pencil reports near-zero
    //     pressure. Keeping more body matches the visual weight of a real
    //     fountain pen and the "pen" tool in GoodNotes.
    //   - velocity: clamp thinning at 30% (was 50%). A 50% reduction at
    //     speed turned the middle of fast cursive strokes into hairlines;
    //     30% preserves character without losing all the velocity feedback.
    //   - 3 smoothing passes (was 2). Cheaper than it looks (operates on
    //     N original points, not interpolated) and removes the small
    //     width-step artifacts visible on slow zoomed-in strokes.
    final n = stroke.points.length;

    // Velocity in PAGE-UNITS PER SECOND, normalised across input rates.
    final velocities = List<double>.filled(n, 0.0);
    for (int i = 1; i < n; i++) {
      final dx = stroke.points[i].x - stroke.points[i - 1].x;
      final dy = stroke.points[i].y - stroke.points[i - 1].y;
      final dt = (stroke.points[i].timestamp -
                  stroke.points[i - 1].timestamp);
      final dtMs = dt < 1 ? 1 : dt;
      velocities[i] = sqrt(dx * dx + dy * dy) * 1000.0 / dtMs;
    }
    if (n > 1) velocities[0] = velocities[1];

    // Light velocity smoothing — one 1-2-1 pass kills the worst
    // millisecond-quantisation jitter without flattening the genuine
    // fast→slow envelope of the hand gesture. Three passes (the
    // previous attempt) over-smoothed at medium writing speed and
    // erased the visible width modulation that gives a fountain-pen
    // line its character.
    for (int i = 1; i < n - 1; i++) {
      velocities[i] = (velocities[i - 1] + velocities[i] * 2 + velocities[i + 1]) / 4;
    }

    final rawWidths = List<double>.filled(n, stroke.baseWidth);
    for (int i = 0; i < n; i++) {
      // Velocity factor gated by a "normal writing" threshold:
      //   ≤ 800 px/s ("normal handwriting") → no thinning at all,
      //   linearly up to 15% thinning at ≥ 4000 px/s (very fast).
      // The previous unconditional 40% thinning crushed strokes at
      // moderate speed (the user's "medio-veloce" complaint).
      // Pressure already carries the bulk of the modulation on a
      // stylus — the wrist naturally lightens at speed — so velocity
      // here is just a subtle assist, not the primary signal.
      final excessV = (velocities[i] - 800.0).clamp(0.0, 4000.0);
      final velocityFactor =
          CanvasRenderEngine._speedWidth ? 1.0 - (excessV / 4000.0) * 0.15 : 1.0;
      // Pressure→width. `pressure` is already normalized to 0..1 against the
      // device's real full-scale, but raw tablet pressure is perceptually
      // weak (normal writing sits low on the scale), so a gamma (sqrt) lifts
      // light/medium presses into a usable range, then a WIDE linear map makes
      // pressing clearly thicken the line. Tunable: the 0.35 floor (min width
      // factor) and 1.15 span give 0.35×..1.50× baseWidth.
      rawWidths[i] = stroke.baseWidth *
          penWidthFactor(stroke.points[i].pressure) *
          velocityFactor;
    }
    // Two more smoothing passes on the final widths — pressure was
    // already EMA-smoothed in ActiveStrokeNotifier; combined with the
    // velocity-smoothing above this gives the final width signal a
    // continuous look without lag.
    for (int pass = 0; pass < 2; pass++) {
      for (int i = 1; i < n - 1; i++) {
        rawWidths[i] = (rawWidths[i - 1] + rawWidths[i] * 2 + rawWidths[i + 1]) / 4;
      }
    }

    // ── Render as bucketed Path runs ──
    //
    // The previous implementation issued ONE `canvas.drawLine` per
    // interpolated segment with a per-segment `strokeWidth`. For an
    // 80-point stroke that adaptive Catmull-Rom blew up to ~1.9 k
    // segments → 1.9 k drawLine + 1.9 k strokeWidth state changes.
    // A page with 100 strokes = ~190 k drawLine commands recorded
    // into the Picture, and Skia couldn't batch them because every
    // call had a different paint width. **THIS was why pages with
    // dense ink were ~100× slower than pages with images** even with
    // the Picture cache hitting (the cache stored the bloated command
    // list verbatim).
    //
    // Group consecutive segments whose width quantises to the same
    // 0.5 px bucket and emit ONE `drawPath` per bucket. A typical
    // pen stroke has width range 1.5–3.0 → 3-4 buckets → 3-4 drawPath
    // commands per stroke instead of 1.9 k. The visual is
    // indistinguishable: a 0.5 px width step is invisible at 1× zoom
    // and the round stroke caps blend the bucket boundaries seamlessly
    // (same trick that made the original drawLine implementation work
    // around the polygon-ribbon pinching issue).
    // Cache-miss path: build the bucketed runs and store them. The
    // shared Paint object is created here (not at top of function)
    // because the early-return cache-hit branch above creates its own.
    final paint = Paint()
      ..color = color.withValues(alpha: stroke.opacity)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final runs = _strokeRuns(stroke, rawWidths, [(w) => w], live: live).single;
    if (pathFactory == null) CanvasRenderEngine._strokePathCache[stroke] = _StrokeCacheEntry(zoomBucketKey, runs);
    _drawRuns(canvas, runs, paint, cull);
  }

  /// The curve through [stroke] as runs of one width, one list for each of
  /// [widthOf]; these get [values] (one per sample) as interpolated.
  List<List<_PathRun>> _strokeRuns(StrokeData stroke, List<double> values,
      List<double Function(double)> widthOf, {required bool live}) {
    final points = stroke.points;
    final n = points.length;
    List<_RunBuilder> builders() => [for (final w in widthOf) _RunBuilder(_newPath, w)];

    void take(List<_RunBuilder> into, int from, int to) {
      for (var i = from; i < to; i++) {
        _curve(points, values, zoom, i, into);
      }
    }

    final List<_RunBuilder> last;
    var kept = const <_RunBuilder>[];
    var from = 0;
    if (live && pathFactory == null && n > 2 * _LiveRuns.tail) {
      var l = CanvasRenderEngine._liveRuns;
      if (l == null || !l.fits(stroke, values, zoom)) {
        l = CanvasRenderEngine._liveRuns = _LiveRuns(stroke.toolType,
            stroke.baseWidth, zoom, CanvasRenderEngine._speedWidth, builders());
      }
      from = n - _LiveRuns.tail;
      if (l.taken.length < from) {
        take(l.builders, l.taken.length, from);
        l.values.addAll(values.getRange(l.taken.length, from));
        l.taken.addAll(points.getRange(l.taken.length, from));
      }
      from = l.taken.length;
      kept = l.builders;
      last = [for (final b in kept) _RunBuilder.after(b)];
    } else {
      last = builders();
    }
    take(last, from, n - 1);
    for (final b in last) {
      b.add(points.last.x, points.last.y, points.last.pressure, values.last);
    }
    return [
      for (var i = 0; i < last.length; i++)
        [if (kept.isNotEmpty) ...kept[i].done, ...last[i].finish()],
    ];
  }

  /// Adaptive Catmull-Rom interpolation that carries pre-computed stroke width.
  /// Segments proportional to screen-space distance for smooth rendering at any zoom.
  List<_InterpolatedPoint> _catmullRomAdaptiveWithWidth(
      List<StrokePoint> points, List<double> widths, double zoom) {
    final curve = _CurvePoints();
    final into = [curve];
    for (int i = 0; i < points.length - 1; i++) {
      _curve(points, widths, zoom, i, into);
    }
    final p = points.last;
    curve.add(p.x, p.y, p.pressure, widths.last);
    return curve.points;
  }

  /// The points of the curve from sample [i] up to the next one, that one
  /// left out. Fewer than four samples stay straight lines.
  void _curve(List<StrokePoint> points, List<double> widths, double zoom, int i,
      List<_CurveSink> into) {
    final p1 = points[i];
    if (points.length < 4) {
      for (final sink in into) {
        sink.add(p1.x, p1.y, p1.pressure, widths[i]);
      }
      return;
    }
    final p0 = i > 0 ? points[i - 1] : p1;
    final p2 = points[i + 1];
    final p3 = i + 2 < points.length ? points[i + 2] : p2;
    final w1 = widths[i];
    final w2 = widths[i + 1];
    final dx = p2.x - p1.x;
    final dy = p2.y - p1.y;
    final dist = sqrt(dx * dx + dy * dy);
    // Proportional to screen-space distance: ~1 segment per 3 screen pixels
    final segments = max(2, min(24, (dist * zoom / 3.0).ceil()));
    for (int j = 0; j < segments; j++) {
      final t = j / segments;
      final t2 = t * t;
      final t3 = t2 * t;
      final x = 0.5 * ((2 * p1.x) + (-p0.x + p2.x) * t +
          (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2 +
          (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3);
      final y = 0.5 * ((2 * p1.y) + (-p0.y + p2.y) * t +
          (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2 +
          (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3);
      final pressure = p1.pressure + (p2.pressure - p1.pressure) * t;
      final w = w1 + (w2 - w1) * t;
      for (var k = 0; k < into.length; k++) {
        into[k].add(x, y, pressure, w);
      }
    }
  }
}
