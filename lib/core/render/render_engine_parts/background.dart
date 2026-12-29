part of '../render_engine.dart';

extension _RenderEngineBackground on CanvasRenderEngine {
  void _paintPageBorder(Canvas canvas) {
    final borderPaint = Paint()
      ..color = _line(0xFFD0D0D0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRect(Rect.fromLTWH(0, 0, pageData.width, pageData.height), borderPaint);
  }

  /// A paper line's colour; darker grey on an e-ink screen (not in exports).
  Color _line(int argb) =>
      _onScreen && CanvasRenderEngine._einkContrast ? CanvasRenderEngine.einkLineColor(Color(argb)) : Color(argb);

  void _paintBackground(Canvas canvas, BackgroundLayer bg) {
    // Infinite canvas draws its background separately, tiled across the
    // live viewport (see [_paintInfiniteBackground]). Skip the bounded
    // A4-rect fill so no page edge is ever recorded into the cache.
    if (infiniteCanvas) return;

    final bgPaint = Paint()..color = Color(bg.color);
    canvas.drawRect(Rect.fromLTWH(0, 0, pageData.width, pageData.height), bgPaint);

    // At tiny render scales (page-manager thumbnails of big scratch pages)
    // the pattern collapses below pixel size into blurry moiré mush and
    // costs tens of thousands of draw ops per thumbnail (a 6000×6000
    // dotted sheet is ~58k dots) — plain paper reads better and paints
    // instantly.
    final patternSpacing = bg.lineSpacing > 0 ? bg.lineSpacing : 25.0;
    if (patternSpacing * _bgPatternScale < 3.0) return;

    final linePaint = Paint()
      ..color = _line(bg.lineColor)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    switch (bg.type) {
      case 'lined':
      case 'lined_wide':
        _paintLinedBackground(canvas, bg.lineSpacing > 0 ? bg.lineSpacing : 35.0, linePaint, showMargin: true);
        break;
      case 'lined_narrow':
        _paintLinedBackground(canvas, bg.lineSpacing > 0 ? bg.lineSpacing : 20.0, linePaint, showMargin: false);
        break;
      case 'grid':
        _paintGridBackground(canvas, bg.lineSpacing > 0 ? bg.lineSpacing : 25.0, linePaint);
        break;
      case 'dotted':
        _paintDottedBackground(canvas, bg.lineSpacing > 0 ? bg.lineSpacing : 25.0, linePaint);
        break;
      case 'cornell':
        _paintCornellBackground(canvas, bg.lineSpacing > 0 ? bg.lineSpacing : 25.0, linePaint);
        break;
      case 'isometric':
        _paintIsometricBackground(
            canvas, Rect.fromLTWH(0, 0, pageData.width, pageData.height),
            bg.lineSpacing > 0 ? bg.lineSpacing : 30.0, linePaint);
        break;
      case 'music':
        _paintMusicBackground(canvas, bg.lineSpacing > 0 ? bg.lineSpacing : 8.0, linePaint);
        break;
    }
  }

  /// Infinite/scratch background: paper fill + optional texture tiled across
  /// the currently-visible page region only. Called every frame with the live
  /// pan/zoom so the sheet has no edge — panning anywhere always shows more
  /// paper. Cheap: only the visible ~viewport of dots/lines is emitted, in a
  /// single batched draw where possible. Runs on the transformed canvas
  /// (page space), so `spacing` and stroke widths scale with zoom just like
  /// the A4 textures.
  void _paintInfiniteBackground(Canvas canvas, Size size) {
    if (zoom <= 0) return;
    // Transform in infinite mode is: screen = panOffset + P * zoom
    // (baseScale 1, no centering). Invert the four screen corners to get
    // the visible page-space rectangle.
    _paintInfinitePaper(canvas, Rect.fromLTRB(
      -panOffset.dx / zoom,
      -panOffset.dy / zoom,
      (size.width - panOffset.dx) / zoom,
      (size.height - panOffset.dy) / zoom,
    ));
  }

  /// The endless paper within [visible], in page units.
  void _paintInfinitePaper(Canvas canvas, Rect visible) {
    final bg = pageData.layers.background;

    // Paper fill — inflate slightly so a sub-pixel seam never shows.
    canvas.drawRect(visible.inflate(2), Paint()..color = Color(bg.color));

    final spacing = bg.lineSpacing > 0 ? bg.lineSpacing : 25.0;
    final linePaint = Paint()
      ..color = _line(bg.lineColor)
      // Same anti-alias clamp as the dots: never let a grid/ruled line go
      // below ~0.6 physical px or it flickers with the pixel grid.
      ..strokeWidth = max(0.8, 0.6 / zoom)
      ..style = PaintingStyle.stroke;

    switch (bg.type) {
      case 'grid':
        for (double x = _snapDown(visible.left, spacing);
            x <= visible.right; x += spacing) {
          canvas.drawLine(
              Offset(x, visible.top), Offset(x, visible.bottom), linePaint);
        }
        for (double y = _snapDown(visible.top, spacing);
            y <= visible.bottom; y += spacing) {
          canvas.drawLine(
              Offset(visible.left, y), Offset(visible.right, y), linePaint);
        }
        break;
      case 'dotted':
        // Keep the dot at least ~1.4 physical px once zoom shrinks it
        // below that: a sub-pixel round point aliases in and out of
        // existence depending on where it lands on the pixel grid (dots
        // "disappearing at some zoom percentages"). Clamp in page units.
        final dotWidth = max(3.0, 1.4 / zoom);
        // Zoomed out so far that dots would blur into solid gray (and the
        // visible rect would need millions of points): plain paper.
        if (spacing * zoom < 2.5) break;
        final dotPaint = Paint()
          ..color = _line(bg.lineColor)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = dotWidth;
        final pts = <Offset>[];
        for (double y = _snapDown(visible.top, spacing);
            y <= visible.bottom; y += spacing) {
          for (double x = _snapDown(visible.left, spacing);
              x <= visible.right; x += spacing) {
            pts.add(Offset(x, y));
          }
        }
        if (pts.isNotEmpty) {
          canvas.drawPoints(ui.PointMode.points, pts, dotPaint);
        }
        break;
      case 'lined':
      case 'lined_wide':
      case 'lined_narrow':
        for (double y = _snapDown(visible.top, spacing);
            y <= visible.bottom; y += spacing) {
          canvas.drawLine(
              Offset(visible.left, y), Offset(visible.right, y), linePaint);
        }
        break;
      case 'isometric':
        _paintIsometricBackground(
            canvas, visible, bg.lineSpacing > 0 ? bg.lineSpacing : 30.0,
            linePaint);
        break;
      // Cornell and music staff are paged templates. Legacy sketches that
      // contain them retain their data and show plain paper.
      // 'blank' (and anything unmapped) → just the paper fill.
    }
  }

  /// Equilateral triangles in page space: horizontal rows and two families
  /// of diagonals at +/-60 degrees. All three meet at the same lattice
  /// vertices. Use the page bounds for notebooks and the visible viewport
  /// for sketches. The phase is anchored at the page origin, including
  /// negative coordinates, and the pattern is clipped to those bounds.
  void _paintIsometricBackground(
      Canvas canvas, Rect visible, double spacing, Paint paint) {
    if (!spacing.isFinite ||
        spacing <= 0 ||
        !_bgPatternScale.isFinite ||
        spacing * _bgPatternScale < 3.0 ||
        !visible.isFinite ||
        visible.isEmpty) {
      return;
    }
    final slope = sqrt(3.0);
    final row = spacing * slope / 2;
    final path = _newPath();
    final firstRow = _snapDown(visible.top, row);
    final rowCount = ((visible.bottom - firstRow) / row).ceil();
    for (var i = 0; i <= rowCount; i++) {
      final y = firstRow + i * row;
      if (y < visible.top || y > visible.bottom) continue;
      path.moveTo(visible.left, y);
      path.lineTo(visible.right, y);
    }

    // y - m*x = k * 2*row, for each slope m. Use intercepts at the
    // left edge so endpoints never depend on the nominal page dimensions.
    for (final m in [slope, -slope]) {
      final dy = m * visible.width;
      final minY = visible.top - max(0.0, dy);
      final maxY = visible.bottom - min(0.0, dy);
      final phase = m * visible.left;
      final step = 2 * row;
      final first = _snapDown(minY - phase, step) + phase;
      final count = ((maxY - first) / step).ceil();
      for (var i = 0; i <= count; i++) {
        final y = first + i * step;
        // Clip the segment in parameter space. VectorCanvas supports
        // paths, but not canvas clipping operations.
        final tTop = (visible.top - y) / dy;
        final tBottom = (visible.bottom - y) / dy;
        final t0 = max(0.0, min(tTop, tBottom));
        final t1 = min(1.0, max(tTop, tBottom));
        if (t0 >= t1) continue;
        path.moveTo(
          visible.left + t0 * visible.width,
          (y + t0 * dy).clamp(visible.top, visible.bottom).toDouble(),
        );
        path.lineTo(
          visible.left + t1 * visible.width,
          (y + t1 * dy).clamp(visible.top, visible.bottom).toDouble(),
        );
      }
    }
    // Native painting also clips the stroke's antialiased edge. The
    // vector export uses its own path factory and the bounded segments.
    if (pathFactory == null) {
      canvas.save();
      canvas.clipRect(visible);
      canvas.drawPath(path, paint);
      canvas.restore();
    } else {
      canvas.drawPath(path, paint);
    }
  }

  /// Largest multiple of [step] that is <= [v] — snaps a tiling loop's start
  /// to the grid so lines/dots stay put as the viewport pans.
  double _snapDown(double v, double step) => (v / step).floorToDouble() * step;

  void _paintLinedBackground(Canvas canvas, double spacing, Paint paint, {required bool showMargin}) {
    if (showMargin) {
      final marginPaint = Paint()
        ..color = _line(0xFFE8B4B8)
        ..strokeWidth = 0.8
        ..style = PaintingStyle.stroke;
      canvas.drawLine(const Offset(60, 0), Offset(60, pageData.height), marginPaint);
    }
    for (double y = spacing; y < pageData.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(pageData.width, y), paint);
    }
  }

  void _paintGridBackground(Canvas canvas, double spacing, Paint paint) {
    for (final y in CanvasRenderEngine._centredMarks(pageData.height, spacing)) {
      canvas.drawLine(Offset(0, y), Offset(pageData.width, y), paint);
    }
    for (final x in CanvasRenderEngine._centredMarks(pageData.width, spacing)) {
      canvas.drawLine(Offset(x, 0), Offset(x, pageData.height), paint);
    }
  }

  void _paintDottedBackground(Canvas canvas, double spacing, Paint paint) {
    // Use drawPoints(points) instead of per-dot drawCircle(). On an A4
    // portrait page with spacing=25 this issues ~2500 draw calls per
    // paint frame; drawPoints batches them into a single Skia op.
    // Visual match: a round-capped stroke of width=diameter produces
    // the same dot as a filled circle of radius=diameter/2.
    final dotPaint = Paint()
      ..color = _line(pageData.layers.background.lineColor)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0; // matches previous radius 1.5
    final xs = CanvasRenderEngine._centredMarks(pageData.width, spacing);
    final offsets = <Offset>[
      for (final y in CanvasRenderEngine._centredMarks(pageData.height, spacing))
        for (final x in xs) Offset(x, y),
    ];
    if (offsets.isNotEmpty) {
      canvas.drawPoints(ui.PointMode.points, offsets, dotPaint);
    }
  }

  void _paintCornellBackground(Canvas canvas, double spacing, Paint paint) {
    // Cornell notes: horizontal lines + left margin (cue column) + bottom summary area
    final w = pageData.width;
    final h = pageData.height;
    const cueWidth = 120.0;
    const summaryHeight = 140.0;

    // Horizontal lines in note-taking area
    for (double y = spacing + 50; y < h - summaryHeight; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(w, y), paint);
    }

    // Vertical cue column line
    final cuePaint = Paint()
      ..color = _line(0xFFE8B4B8)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(cueWidth, 0), Offset(cueWidth, h - summaryHeight), cuePaint);

    // Horizontal summary separator
    canvas.drawLine(Offset(0, h - summaryHeight), Offset(w, h - summaryHeight), cuePaint);

    // Title area separator at top
    final titlePaint = Paint()
      ..color = _line(0xFFB0B0B0)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(0, 50), Offset(w, 50), titlePaint);
  }

  void _paintMusicBackground(Canvas canvas, double spacing, Paint paint) {
    // Music staff: groups of 5 lines with larger gaps between staves
    final w = pageData.width;
    final h = pageData.height;
    const staffLines = 5;
    final staffGap = spacing * 4; // gap between staves
    double y = 60; // top margin

    while (y + staffLines * spacing < h - 40) {
      // Draw 5 lines (one staff)
      for (int i = 0; i < staffLines; i++) {
        canvas.drawLine(Offset(30, y + i * spacing), Offset(w - 30, y + i * spacing), paint);
      }
      y += staffLines * spacing + staffGap;
    }
  }
}
