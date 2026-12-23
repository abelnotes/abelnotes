part of '../render_engine.dart';

extension _RenderEngineOverlays on CanvasRenderEngine {
  void _paintShapePreview(Canvas canvas, (Offset, Offset, String) preview) {
    final (start, end, shapeType) = preview;
    final previewPaint = Paint()
      ..color = const Color(0xFF2196F3).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..isAntiAlias = true;

    switch (shapeType) {
      case 'rectangle':
        canvas.drawRect(Rect.fromPoints(start, end), previewPaint);
        break;
      case 'circle':
        // Exactly the box _finalizeShape will store — the preview used to
        // draw the CIRCUMSCRIBED circle (half-diagonal radius), so the
        // finished shape landed noticeably smaller than the drag.
        canvas.drawOval(circleDragBox(start, end), previewPaint);
        break;
      case 'line':
        canvas.drawLine(start, end, previewPaint);
        break;
      case 'arrow':
        canvas.drawLine(start, end, previewPaint);
        break;
      case 'triangle':
        final tLeft = min(start.dx, end.dx);
        final tRight = max(start.dx, end.dx);
        final tTop = min(start.dy, end.dy);
        final tBottom = max(start.dy, end.dy);
        final tPath = _newPath()
          ..moveTo((tLeft + tRight) / 2, tTop)
          ..lineTo(tLeft, tBottom)
          ..lineTo(tRight, tBottom)
          ..close();
        canvas.drawPath(tPath, previewPaint);
        break;
      case 'rhombus':
        final rLeft = min(start.dx, end.dx);
        final rRight = max(start.dx, end.dx);
        final rTop = min(start.dy, end.dy);
        final rBottom = max(start.dy, end.dy);
        final rCx = (rLeft + rRight) / 2;
        final rCy = (rTop + rBottom) / 2;
        final rPath = _newPath()
          ..moveTo(rCx, rTop)
          ..lineTo(rRight, rCy)
          ..lineTo(rCx, rBottom)
          ..lineTo(rLeft, rCy)
          ..close();
        canvas.drawPath(rPath, previewPaint);
        break;
      case 'xy_plane':
        canvas.drawLine(Offset(start.dx, end.dy), Offset(end.dx, end.dy), previewPaint);
        canvas.drawLine(Offset(start.dx, end.dy), Offset(start.dx, start.dy), previewPaint);
        break;
    }
  }

  void _paintRecognizedShapePreview(Canvas canvas, ShapeData shape) {
    // Render the shape itself
    _paintShape(canvas, shape);

    // Subtle glow border to indicate it's a recognized shape
    final glowPaint = Paint()
      ..color = const Color(0xFF4CAF50).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = shape.strokeWidth + 4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    switch (shape.shapeType) {
      case 'line':
        canvas.drawLine(Offset(shape.x1, shape.y1), Offset(shape.x2, shape.y2), glowPaint);
        break;
      case 'circle':
        final rect = Rect.fromPoints(Offset(shape.x1, shape.y1), Offset(shape.x2, shape.y2));
        canvas.drawOval(rect, glowPaint);
        break;
      default:
        final rect = Rect.fromPoints(Offset(shape.x1, shape.y1), Offset(shape.x2, shape.y2));
        canvas.drawRect(rect, glowPaint);
    }
  }

  void _paintLassoPathFromPoints(Canvas canvas, List<Offset> raw) {
    // Pen tremor makes a ragged outline: draw it through a short moving
    // average (the selection itself still uses the raw points).
    final points = CanvasRenderEngine._smoothLasso(raw);
    // Build the full closed path
    final fullPath = _newPath()..moveTo(points[0].dx, points[0].dy);
    for (int i = 1; i < points.length; i++) {
      fullPath.lineTo(points[i].dx, points[i].dy);
    }
    fullPath.close(); // Always close back to start

    // Fill inside lasso path with translucent blue
    final fillPaint = Paint()
      ..color = const Color(0xFF90CAF9).withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    canvas.drawPath(fullPath, fillPaint);

    // Dashed grey stroke outline (marching ants style), one path: a dash that
    // spans many short segments is a single joined line, not one per segment.
    final dashPaint = Paint()
      ..color = const Color(0xFF616161)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final dashes = Path();
    var inDash = false;

    // Compute total path length and draw dashes
    final allPoints = [...points, points[0]]; // include closing segment
    const dashLen = 6.0;
    const gapLen = 4.0;
    double accumulator = 0;
    bool drawing = true;

    for (int i = 0; i < allPoints.length - 1; i++) {
      final p0 = allPoints[i];
      final p1 = allPoints[i + 1];
      final dx = p1.dx - p0.dx;
      final dy = p1.dy - p0.dy;
      final segLen = sqrt(dx * dx + dy * dy);
      if (segLen == 0) continue;
      final ux = dx / segLen;
      final uy = dy / segLen;
      double traveled = 0;

      while (traveled < segLen) {
        final needed = drawing ? dashLen - accumulator : gapLen - accumulator;
        final available = segLen - traveled;
        final step = min(needed, available);

        if (drawing) {
          if (!inDash) {
            dashes.moveTo(p0.dx + ux * traveled, p0.dy + uy * traveled);
            inDash = true;
          }
          dashes.lineTo(
              p0.dx + ux * (traveled + step), p0.dy + uy * (traveled + step));
        }

        accumulator += step;
        traveled += step;
        if (accumulator >= (drawing ? dashLen : gapLen)) {
          drawing = !drawing;
          inDash = false;
          accumulator = 0;
        }
      }
    }
    canvas.drawPath(dashes, dashPaint);
  }

  /// Render the laser-pointer trail. Strategy:
  /// - Group consecutive points into 4 alpha buckets (0-25%, 25-50%,
  ///   50-75%, 75-100% of fade window). Each bucket renders ONE Path
  ///   with strokeJoin.round and StrokeCap.round — Skia draws a
  ///   continuous fading line instead of N independent drawLine calls,
  ///   which used to expose every vertex as a circular blob ("pallini
  ///   visibili durante il tratto") because each segment-end is an
  ///   independent round cap.
  /// - Reduced intensity: thinner core (2.5 vs 4), softer glow (alpha
  ///   0.18 vs 0.30, width 7 vs 12, sigma 3 vs 6) — the prior version
  ///   was overpowering on white pages.
  /// - Smaller head dot (r=4 vs 7, sigma 2 vs 4).
  void _paintLaserTrail(
      Canvas canvas, List<({double x, double y, int t, bool start})> pts) {
    if (pts.isEmpty) return;
    if (CanvasRenderEngine._einkContrast) {
      _paintLaserTrailSolid(canvas, pts);
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    const fadeMs = 1500;
    const buckets = 4;
    if (pts.length >= 2) {
      // Build one Path per alpha bucket. Each path is a piecewise
      // polyline; Skia's strokeJoin.round eliminates the per-vertex
      // "pallini" the prior implementation had.
      final paths = List<Path?>.filled(buckets, null);
      Path? currentPath;
      int currentBucket = -1;
      for (int i = 1; i < pts.length; i++) {
        final age = now - pts[i].t;
        if (age > fadeMs) {
          currentPath = null;
          currentBucket = -1;
          continue;
        }
        // Stroke-break: the user lifted and started a new laser
        // gesture. Don't bridge from the previous point — moveTo this
        // point and skip the lineTo (no segment from the prior stroke).
        if (pts[i].start) {
          currentPath = null;
          currentBucket = -1;
          continue;
        }
        final alpha01 = 1.0 - (age / fadeMs);
        final bucket = (alpha01 * buckets).floor().clamp(0, buckets - 1);
        if (bucket != currentBucket) {
          paths[bucket] ??= _newPath();
          paths[bucket]!.moveTo(pts[i - 1].x, pts[i - 1].y);
          currentPath = paths[bucket];
          currentBucket = bucket;
        }
        currentPath!.lineTo(pts[i].x, pts[i].y);
      }
      const baseColor = Color(0xFFFF3B30);
      for (int b = 0; b < buckets; b++) {
        final path = paths[b];
        if (path == null) continue;
        final alpha = (b + 0.5) / buckets;
        final glow = Paint()
          ..color = baseColor.withValues(alpha: alpha * 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
        final core = Paint()
          ..color = baseColor.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(path, glow);
        canvas.drawPath(path, core);
      }
    }
    // Bright head dot at the latest point — smaller and softer.
    final last = pts.last;
    final headAge = now - last.t;
    if (headAge < fadeMs) {
      final headAlpha = (1.0 - (headAge / fadeMs)).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(last.x, last.y),
        4,
        Paint()
          ..color = const Color(0xFFFF3B30).withValues(alpha: headAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }
  }

  /// E-ink laser: one solid line, no fade or glow (the notifier clears it).
  void _paintLaserTrailSolid(
      Canvas canvas, List<({double x, double y, int t, bool start})> pts) {
    final path = _newPath();
    for (var i = 0; i < pts.length; i++) {
      if (i == 0 || pts[i].start) {
        path.moveTo(pts[i].x, pts[i].y);
      } else {
        path.lineTo(pts[i].x, pts[i].y);
      }
    }
    final paint = Paint()
      ..color = const Color(0xFFD70015)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
    canvas.drawCircle(Offset(pts.last.x, pts.last.y), 4,
        Paint()..color = const Color(0xFFD70015));
  }

  void _paintSelectionBounds(
    Canvas canvas, {
    Offset? liveDragOffset,
    double? liveRotation,
    double? liveScale,
  }) {
    final sel = lassoSelection!;
    // Use the resolved live values when present (caller passes the
    // already-merged ones from liveLassoTransform). Falls back to the
    // Riverpod state when no gesture is in flight.
    final dragOffset = liveDragOffset ?? sel.dragOffset;
    final rotation = liveRotation ?? sel.rotation;
    final scale = liveScale ?? sel.scale;
    final center = sel.bounds.center;
    final scaledBounds = Rect.fromCenter(
      center: center,
      width: sel.bounds.width * scale,
      height: sel.bounds.height * scale,
    ).translate(dragOffset.dx, dragOffset.dy);
    final selRect = scaledBounds.inflate(4);

    canvas.save();
    if (rotation != 0.0) {
      final transformCenter = scaledBounds.center;
      canvas.translate(transformCenter.dx, transformCenter.dy);
      canvas.rotate(rotation);
      canvas.translate(-transformCenter.dx, -transformCenter.dy);
    }

    // Dashed border
    _paintDashedRect(canvas, selRect, const Color(0xFF2196F3), 1.0);

    canvas.restore();
  }

  void _paintDashedRect(Canvas canvas, Rect rect, Color color, double strokeWidth) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    const double dashLen = 5.0;
    const double gapLen = 3.0;
    for (final edge in [
      [rect.topLeft, rect.topRight],
      [rect.topRight, rect.bottomRight],
      [rect.bottomRight, rect.bottomLeft],
      [rect.bottomLeft, rect.topLeft],
    ]) {
      final start = edge[0];
      final end = edge[1];
      final dx = end.dx - start.dx;
      final dy = end.dy - start.dy;
      final length = (Offset(dx, dy)).distance;
      if (length == 0) continue;
      final ux = dx / length;
      final uy = dy / length;
      double d = 0;
      while (d < length) {
        final segEnd = (d + dashLen).clamp(0.0, length);
        canvas.drawLine(
          Offset(start.dx + ux * d, start.dy + uy * d),
          Offset(start.dx + ux * segEnd, start.dy + uy * segEnd),
          paint,
        );
        d += dashLen + gapLen;
      }
    }
  }
}
