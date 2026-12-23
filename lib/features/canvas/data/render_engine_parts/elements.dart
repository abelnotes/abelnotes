part of '../render_engine.dart';

extension _RenderEngineElements on CanvasRenderEngine {
  /// Geometric center of an element on the page (used as the rotation /
  /// scale anchor for the single-element live transform). Hot-path:
  /// called every paint frame during a drag/rotate. Use is-checks
  /// (zero-alloc) instead of `.map(...)` (4 closures per call).
  Offset _elementCenter(ContentElement element) {
    if (element is UnknownElement) return Offset.zero;
    if (element is StrokeElement) {
      final pts = element.data.points;
      if (pts.isEmpty) return Offset.zero;
      double minX = pts.first.x, maxX = minX;
      double minY = pts.first.y, maxY = minY;
      for (final p in pts) {
        if (p.x < minX) minX = p.x;
        if (p.x > maxX) maxX = p.x;
        if (p.y < minY) minY = p.y;
        if (p.y > maxY) maxY = p.y;
      }
      return Offset((minX + maxX) / 2, (minY + maxY) / 2);
    } else if (element is TextElement) {
      final t = element.data;
      return Offset(t.x + t.width / 2, t.y + t.height / 2);
    } else if (element is ImageElement) {
      final i = element.data;
      return Offset(i.x + i.width / 2, i.y + i.height / 2);
    } else if (element is MathElement) {
      final m = element.data;
      return Offset(m.x + m.width / 2, m.y + m.height / 2);
    } else {
      final s = (element as ShapeElement).data;
      return Offset((s.x1 + s.x2) / 2, (s.y1 + s.y2) / 2);
    }
  }

  /// Top-left corner of an element on the page. Used as the scale anchor
  /// for live resize so the rendered shape keeps its top-left at
  /// element.tl + dragOffset (matching the resize handle's bbox math).
  Offset _elementTopLeft(ContentElement element) {
    if (element is UnknownElement) return Offset.zero;
    if (element is StrokeElement) {
      final pts = element.data.points;
      if (pts.isEmpty) return Offset.zero;
      double minX = pts.first.x;
      double minY = pts.first.y;
      for (final p in pts) {
        if (p.x < minX) minX = p.x;
        if (p.y < minY) minY = p.y;
      }
      return Offset(minX, minY);
    } else if (element is TextElement) {
      return Offset(element.data.x, element.data.y);
    } else if (element is ImageElement) {
      return Offset(element.data.x, element.data.y);
    } else if (element is MathElement) {
      return Offset(element.data.x, element.data.y);
    } else {
      final s = (element as ShapeElement).data;
      return Offset(min(s.x1, s.x2), min(s.y1, s.y2));
    }
  }

  void _paintText(Canvas canvas, TextData textData, {double? widthOverride}) {
    // Paragraph shaping lives in text_paragraph_factory.dart so that the
    // import paginator measures exactly what this painter draws.
    final paragraph = buildTextParagraph(textData, width: widthOverride);
    final at = Offset(textData.x, textData.y);
    if (canvas is VectorCanvas) return canvas.drawText(textData, paragraph, at);
    canvas.drawParagraph(paragraph, at);
  }

  void _paintImage(Canvas canvas, ImageData imageData) {
    canvas.save();
    if (imageData.rotation != 0) {
      final cx = imageData.x + imageData.width / 2;
      final cy = imageData.y + imageData.height / 2;
      canvas.translate(cx, cy);
      canvas.rotate(imageData.rotation);
      canvas.translate(-cx, -cy);
    }
    // Horizontal mirror around the image's vertical centerline.
    if (imageData.flipHorizontal) {
      final cx = imageData.x + imageData.width / 2;
      final cy = imageData.y + imageData.height / 2;
      canvas.translate(cx, cy);
      canvas.scale(-1, 1);
      canvas.translate(-cx, -cy);
    }

    final rect = Rect.fromLTWH(imageData.x, imageData.y, imageData.width, imageData.height);

    // Try to render from cache (read LIVE — if the parent widget didn't
    // rebuild for the latest decode, this getter still returns the fresh map).
    final cachedImage = _liveImageCache[imageData.assetPath];
    if (cachedImage != null) {
      final srcRect = Rect.fromLTWH(0, 0, cachedImage.width.toDouble(), cachedImage.height.toDouble());
      // Use medium quality (bilinear with mipmaps) so that imported raster
      // content — especially old handwritten notes exported from OneNote —
      // degrades gracefully when zoomed in. `low` (nearest-neighbour) made
      // small strokes look blocky at high zoom.
      final imgPaint = Paint()
        ..filterQuality = FilterQuality.medium
        ..isAntiAlias = true
        ..color = Colors.white.withValues(alpha: imageData.opacity);
      canvas.drawImageRect(cachedImage, srcRect, rect, imgPaint);
      final tiles = pdfTilesFor?.call(imageData.assetPath);
      if (tiles != null && tiles.isNotEmpty) {
        canvas.save();
        canvas.clipRect(rect);
        for (final t in tiles) {
          final src = Rect.fromLTWH(
              0, 0, t.image.width.toDouble(), t.image.height.toDouble());
          canvas.drawImageRect(t.image, src, t.dest.shift(rect.topLeft), imgPaint);
        }
        canvas.restore();
      }
    } else {
      // Placeholder
      final placeholderPaint = Paint()..color = Colors.grey.shade200..style = PaintingStyle.fill;
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), placeholderPaint);

      final borderPaint = Paint()
        ..color = Colors.grey.shade400
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), borderPaint);

      // Image icon in center
      final iconSize = min(imageData.width, imageData.height) * 0.3;
      final iconPaint = Paint()..color = Colors.grey.shade500..style = PaintingStyle.stroke..strokeWidth = 2;
      final center = rect.center;
      canvas.drawCircle(center, iconSize * 0.3, iconPaint);
      // Mountain icon
      final path = _newPath()
        ..moveTo(center.dx - iconSize * 0.4, center.dy + iconSize * 0.3)
        ..lineTo(center.dx - iconSize * 0.1, center.dy - iconSize * 0.1)
        ..lineTo(center.dx + iconSize * 0.1, center.dy + iconSize * 0.15)
        ..lineTo(center.dx + iconSize * 0.3, center.dy - iconSize * 0.2)
        ..lineTo(center.dx + iconSize * 0.5, center.dy + iconSize * 0.3);
      canvas.drawPath(path, iconPaint);

      // File name text
      final nameStyle = ui.TextStyle(color: const Color(0xFF757575), fontSize: 10);
      final nameBuilder = ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: TextAlign.center))
        ..pushStyle(nameStyle)
        ..addText(imageData.assetPath.length > 20 ? '${imageData.assetPath.substring(0, 17)}...' : imageData.assetPath);
      final nameParagraph = nameBuilder.build()..layout(ui.ParagraphConstraints(width: imageData.width - 8));
      canvas.drawParagraph(nameParagraph, Offset(imageData.x + 4, imageData.y + imageData.height - 16));
    }

    canvas.restore();
  }

  /// Draw a typeset LaTeX equation from the math raster cache. Mirrors
  /// [_paintImage]'s sync-lookup-then-placeholder pattern: on a cache hit
  /// the pre-rasterized ui.Image is blitted into the element box; on a miss
  /// a subtle box + the raw LaTeX source is drawn and an async rasterize is
  /// requested (via [onMathCacheMiss]) — when it lands the cache version
  /// notifier bumps, paint() re-runs, and the equation appears next frame.
  void _paintMath(Canvas canvas, MathData m) {
    final key = mathCacheKey(
        m.latex, m.color, m.fontSize, m.displayMode, mathPixelRatio);
    final cached = _liveMathCache[key];
    final rect = Rect.fromLTWH(m.x, m.y, m.width, m.height);
    if (cached != null) {
      final src = Rect.fromLTWH(
          0, 0, cached.image.width.toDouble(), cached.image.height.toDouble());
      canvas.drawImageRect(
        cached.image,
        src,
        rect,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..isAntiAlias = true,
      );
    } else {
      // Miss: lightweight, visually-distinct placeholder (the raw source in
      // a tinted box) so it never looks like a broken/missing image, then
      // kick the async raster.
      final box = Paint()
        ..color = const Color(0x0F1565C0)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(3)), box);
      final tb = ui.ParagraphBuilder(
          ui.ParagraphStyle(textAlign: TextAlign.left, maxLines: 3))
        ..pushStyle(ui.TextStyle(
            color: Color(m.color),
            fontSize: (m.fontSize * 0.6).clamp(8.0, 16.0),
            fontFamily: 'monospace'))
        ..addText(m.latex);
      final para = tb.build()
        ..layout(ui.ParagraphConstraints(width: (m.width - 6).clamp(8.0, 4000.0)));
      canvas.drawParagraph(para, Offset(m.x + 3, m.y + 3));
      onMathCacheMiss?.call(m);
    }
  }

  void _paintShape(Canvas canvas, ShapeData shape) {
    // A highlighter shape uses highlighter ink, so it never covers the ink under it.
    final strokePaint = Paint()
      ..color = shape.isHighlighter
          ? CanvasRenderEngine.highlighterInk(Color(shape.strokeColor))
          : Color(shape.strokeColor)
      ..style = PaintingStyle.stroke
      ..strokeWidth = shape.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true
      ..blendMode = shape.isHighlighter ? BlendMode.darken : BlendMode.srcOver;

    Paint? fillPaint;
    if (shape.fillColor != null) {
      // Multiply: the tint shows on the paper but never veils the ink it frames.
      fillPaint = Paint()
        ..color = Color(shape.fillColor!)
        ..style = PaintingStyle.fill
        ..blendMode = BlendMode.multiply;
    }

    // For triangles with a CARDINAL rotation (multiples of π/2) we
    // bake the apex direction into the path inside the 'triangle' case
    // below — applying canvas.rotate here would double-rotate. For
    // OBLIQUE triangles with explicit vertices stored, the vertices are
    // already in absolute page coords, so canvas.rotate would also
    // double-rotate. Skip the outer rotation in both cases.
    final isCardinalTriangle = shape.shapeType == 'triangle' &&
        ((shape.rotation % (pi / 2)).abs() < 1e-3 ||
         ((shape.rotation % (pi / 2)) - (pi / 2)).abs() < 1e-3);
    final isVertexTriangle = shape.shapeType == 'triangle' &&
        shape.vertices.length == 6;
    canvas.save();
    if (shape.rotation != 0 && !isCardinalTriangle && !isVertexTriangle) {
      final cx = (shape.x1 + shape.x2) / 2;
      final cy = (shape.y1 + shape.y2) / 2;
      canvas.translate(cx, cy);
      canvas.rotate(shape.rotation);
      canvas.translate(-cx, -cy);
    }

    switch (shape.shapeType) {
      case 'rectangle':
        final rect = Rect.fromPoints(Offset(shape.x1, shape.y1), Offset(shape.x2, shape.y2));
        if (fillPaint != null) canvas.drawRect(rect, fillPaint);
        canvas.drawRect(rect, strokePaint);
        break;
      case 'circle':
        final oval = shapeEllipseRect(shape);
        if (fillPaint != null) canvas.drawOval(oval, fillPaint);
        canvas.drawOval(oval, strokePaint);
        break;
      case 'line':
        canvas.drawLine(Offset(shape.x1, shape.y1), Offset(shape.x2, shape.y2), strokePaint);
        break;
      case 'arrow':
        canvas.drawLine(Offset(shape.x1, shape.y1), Offset(shape.x2, shape.y2), strokePaint);
        _paintArrowHead(canvas, shape, strokePaint);
        break;
      case 'triangle': {
        // Highest-priority path: oblique triangles store explicit
        // vertices captured at recognition time. Render them directly —
        // no rotation transform (the outer canvas.rotate guard above
        // already skipped). Resizing remaps these via affine bbox→bbox.
        if (shape.vertices.length == 6) {
          final v = shape.vertices;
          final tPath = _newPath()
            ..moveTo(v[0], v[1])
            ..lineTo(v[2], v[3])
            ..lineTo(v[4], v[5])
            ..close();
          if (fillPaint != null) canvas.drawPath(tPath, fillPaint);
          canvas.drawPath(tPath, strokePaint);
          break;
        }
        final tLeft = min(shape.x1, shape.x2);
        final tRight = max(shape.x1, shape.x2);
        final tTop = min(shape.y1, shape.y2);
        final tBottom = max(shape.y1, shape.y2);
        final tCx = (tLeft + tRight) / 2;
        final tCy = (tTop + tBottom) / 2;
        // For cardinal apex directions (rotation ≈ 0, π/2, π, 3π/2) we
        // pre-compute the apex/base inside the bbox directly. This
        // avoids the previous behaviour where canvas.rotate(π/2) around
        // the bbox center placed the apex at distance H/2 to the right
        // of center — outside the bbox when H > W — and visually
        // distorted the triangle on resize. For non-cardinal rotations
        // (rare; user drew tilted apex outside the snap window) fall
        // back to the rotation transform.
        final isCardinal =
            (shape.rotation % (pi / 2)).abs() < 1e-3 ||
            ((shape.rotation % (pi / 2)) - (pi / 2)).abs() < 1e-3;
        if (isCardinal) {
          // Quadrant: 0=up, 1=right, 2=down, 3=left
          var q = ((shape.rotation / (pi / 2)).round()) % 4;
          if (q < 0) q += 4;
          final tPath = _newPath();
          switch (q) {
            case 0: // apex up
              tPath..moveTo(tCx, tTop)
                   ..lineTo(tLeft, tBottom)
                   ..lineTo(tRight, tBottom)..close();
              break;
            case 1: // apex right
              tPath..moveTo(tRight, tCy)
                   ..lineTo(tLeft, tTop)
                   ..lineTo(tLeft, tBottom)..close();
              break;
            case 2: // apex down
              tPath..moveTo(tCx, tBottom)
                   ..lineTo(tRight, tTop)
                   ..lineTo(tLeft, tTop)..close();
              break;
            case 3: // apex left
              tPath..moveTo(tLeft, tCy)
                   ..lineTo(tRight, tBottom)
                   ..lineTo(tRight, tTop)..close();
              break;
          }
          if (fillPaint != null) canvas.drawPath(tPath, fillPaint);
          canvas.drawPath(tPath, strokePaint);
        } else {
          // Non-cardinal: the outer canvas.rotate handles the apex
          // direction; render the canonical apex-up triangle.
          final tPath = _newPath()
            ..moveTo(tCx, tTop)
            ..lineTo(tLeft, tBottom)
            ..lineTo(tRight, tBottom)
            ..close();
          if (fillPaint != null) canvas.drawPath(tPath, fillPaint);
          canvas.drawPath(tPath, strokePaint);
        }
        break;
      }
      case 'rhombus':
        final rLeft = min(shape.x1, shape.x2);
        final rRight = max(shape.x1, shape.x2);
        final rTop = min(shape.y1, shape.y2);
        final rBottom = max(shape.y1, shape.y2);
        final rCx = (rLeft + rRight) / 2;
        final rCy = (rTop + rBottom) / 2;
        final rPath = _newPath()
          ..moveTo(rCx, rTop)       // top
          ..lineTo(rRight, rCy)     // right
          ..lineTo(rCx, rBottom)    // bottom
          ..lineTo(rLeft, rCy)      // left
          ..close();
        if (fillPaint != null) canvas.drawPath(rPath, fillPaint);
        canvas.drawPath(rPath, strokePaint);
        break;
      case 'xy_plane':
        // XY plane: two arrows from an origin, with optional grid lines
        final ox = shape.x1;
        final oy = shape.y2; // origin at bottom-left
        final ex = shape.x2;
        final ey = shape.y1;
        final w = ex - ox;
        final h = oy - ey;
        final arrowSz = (min(w, h) * 0.06).clamp(6.0, 16.0);
        // X axis
        canvas.drawLine(Offset(ox, oy), Offset(ex, oy), strokePaint);
        _paintArrowHeadPoints(canvas, Offset(ex - arrowSz * 2, oy), Offset(ex, oy), arrowSz, strokePaint);
        // Y axis
        canvas.drawLine(Offset(ox, oy), Offset(ox, ey), strokePaint);
        _paintArrowHeadPoints(canvas, Offset(ox, ey + arrowSz * 2), Offset(ox, ey), arrowSz, strokePaint);
        // Labels using canvas.drawParagraph is complex; draw small tick marks
        final tickPaint = Paint()
          ..color = Color(shape.strokeColor).withValues(alpha: 0.4)
          ..strokeWidth = 0.8
          ..style = PaintingStyle.stroke;
        const numTicks = 5;
        for (int i = 1; i <= numTicks; i++) {
          final tx = ox + i * w / (numTicks + 1);
          canvas.drawLine(Offset(tx, oy - 4), Offset(tx, oy + 4), tickPaint);
          final ty = oy - i * h / (numTicks + 1);
          canvas.drawLine(Offset(ox - 4, ty), Offset(ox + 4, ty), tickPaint);
        }
        break;
    }
    canvas.restore();
  }

  void _paintArrowHead(Canvas canvas, ShapeData shape, Paint paint) {
    final angle = atan2(shape.y2 - shape.y1, shape.x2 - shape.x1);
    const arrowLen = 15.0;
    const arrowAngle = 0.5;
    final path = _newPath()
      ..moveTo(shape.x2, shape.y2)
      ..lineTo(shape.x2 - arrowLen * cos(angle - arrowAngle), shape.y2 - arrowLen * sin(angle - arrowAngle))
      ..moveTo(shape.x2, shape.y2)
      ..lineTo(shape.x2 - arrowLen * cos(angle + arrowAngle), shape.y2 - arrowLen * sin(angle + arrowAngle));
    canvas.drawPath(path, paint);
  }

  void _paintArrowHeadPoints(Canvas canvas, Offset from, Offset to, double size, Paint paint) {
    final angle = atan2(to.dy - from.dy, to.dx - from.dx);
    const spread = 0.5;
    final path = _newPath()
      ..moveTo(to.dx, to.dy)
      ..lineTo(to.dx - size * cos(angle - spread), to.dy - size * sin(angle - spread))
      ..moveTo(to.dx, to.dy)
      ..lineTo(to.dx - size * cos(angle + spread), to.dy - size * sin(angle + spread));
    canvas.drawPath(path, paint);
  }
}
