import 'dart:math' as math;

import 'package:uuid/uuid.dart';

import 'package:abelnotes/features/canvas/data/pdf_import_support.dart';
import 'package:abelnotes/features/import/data/squid/squid_page.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

const _uuid = Uuid();
const _margin = 36.0;
const _minSide = 40.0;
const _maxSide = 4000.0;

/// Where a Squid page sits in notebook points: page size, plus the
/// transform `pt = cm * kPtPerCm * scale + offset` applied to its ink.
class SquidLayout {
  const SquidLayout({
    required this.width,
    required this.height,
    required this.scale,
    required this.dx,
    required this.dy,
  });

  final double width, height, scale, dx, dy;
}

bool _finitePoint(SquidPoint p) => p.x.isFinite && p.y.isFinite;

/// Computes the page size and ink transform. Non-finite points and sizes
/// are ignored, so the result is always finite.
SquidLayout squidLayout(SquidPage p, {({double w, double h})? pdfSizePt}) {
  final pdf = pdfSizePt;
  if (p.kind == SquidBackgroundKind.pdf &&
      pdf != null &&
      pdf.w > 0 &&
      pdf.h > 0 &&
      pdf.w.isFinite &&
      pdf.h.isFinite) {
    final logical = pdfPageLogicalSize(pdf.w, pdf.h);
    return SquidLayout(
        width: logical.w,
        height: logical.h,
        scale: logical.w / pdf.w,
        dx: 0,
        dy: 0);
  }

  final w = p.widthCm, h = p.heightCm;
  if (w.isFinite && h.isFinite && w > 0 && h > 0) {
    return SquidLayout(
      width: (w * kPtPerCm).clamp(_minSide, _maxSide),
      height: (h * kPtPerCm).clamp(_minSide, _maxSide),
      scale: 1,
      dx: 0,
      dy: 0,
    );
  }

  var minX = double.infinity, minY = double.infinity;
  var maxX = double.negativeInfinity, maxY = double.negativeInfinity;
  void grow(double x, double y) {
    minX = math.min(minX, x);
    minY = math.min(minY, y);
    maxX = math.max(maxX, x);
    maxY = math.max(maxY, y);
  }

  for (final s in p.strokes) {
    for (final pt in s.points) {
      if (_finitePoint(pt)) grow(pt.x, pt.y);
    }
  }
  for (final e in p.ellipses) {
    grow(e.cx - e.rx, e.cy - e.ry);
    grow(e.cx + e.rx, e.cy + e.ry);
  }
  for (final r in [
    for (final t in p.texts) t.rect,
    for (final i in p.images) i.rect,
  ]) {
    grow(r.left, r.top);
    grow(r.right, r.bottom);
  }
  if (minX == double.infinity) {
    return const SquidLayout(
        width: 595, height: 842, scale: 1, dx: _margin, dy: _margin);
  }
  // Ink beyond the page cap is scaled down uniformly so none is lost.
  final extent = math.max((maxX - minX) * kPtPerCm, (maxY - minY) * kPtPerCm);
  final scale =
      extent > 0 ? math.min(1.0, (_maxSide - 2 * _margin) / extent) : 1.0;
  return SquidLayout(
    width:
        ((maxX - minX) * kPtPerCm * scale + 2 * _margin).clamp(595.0, _maxSide),
    height:
        ((maxY - minY) * kPtPerCm * scale + 2 * _margin).clamp(842.0, _maxSide),
    scale: scale,
    dx: _margin - minX * kPtPerCm * scale,
    dy: _margin - minY * kPtPerCm * scale,
  );
}

/// Converts a stroke to a canvas element, or null when no finite point is
/// left. Non-finite points are dropped, a non-finite width becomes 0.5 pt.
ContentElement? squidStrokeElement(SquidStroke s, SquidLayout l,
    {required int zIndex}) {
  final points = [
    for (final p in s.points)
      if (_finitePoint(p))
        StrokePoint(
          x: p.x * kPtPerCm * l.scale + l.dx,
          y: p.y * kPtPerCm * l.scale + l.dy,
          pressure: p.pressure.isFinite ? p.pressure.clamp(0.0, 1.0) : 1.0,
        ),
  ];
  if (points.isEmpty) return null;
  final width = s.widthCm * kPtPerCm * l.scale;
  final alpha = (s.colorArgb >>> 24) & 0xFF;
  // The stroke kind decides; files without it fall back to translucency.
  final highlighter = s.type != null ? s.type == 3 : alpha < 255;
  return ContentElement.stroke(
    id: _uuid.v4(),
    zIndex: zIndex,
    data: StrokeData(
      points: points,
      color: s.colorArgb | 0xFF000000,
      baseWidth: width.isFinite ? width.clamp(0.5, 40.0) : 0.5,
      opacity: alpha / 255,
      isHighlighter: highlighter,
      toolType: highlighter ? 'highlighter' : 'pen',
    ),
  );
}

/// A text box as a canvas element; the box is normalised, so a reversed
/// rectangle still lands on the page.
ContentElement squidTextElement(SquidText t, SquidLayout l,
    {required int zIndex}) {
  final r = _box(t.rect, l);
  return ContentElement.text(
    id: _uuid.v4(),
    zIndex: zIndex,
    data: TextData(
      x: r.x,
      y: r.y,
      width: r.w,
      height: r.h,
      content: t.content,
      fontSize: t.size * l.scale,
      color: t.colorArgb | 0xFF000000,
    ),
  );
}

/// An image as a canvas element drawing the asset [assetPath].
ContentElement squidImageElement(SquidImage i, SquidLayout l,
    {required String assetPath, required int zIndex}) {
  final r = _box(i.rect, l);
  return ContentElement.image(
    id: _uuid.v4(),
    zIndex: zIndex,
    data: ImageData(
      x: r.x,
      y: r.y,
      width: r.w,
      height: r.h,
      assetPath: assetPath,
      flipHorizontal: i.flipX,
    ),
  );
}

({double x, double y, double w, double h}) _box(SquidRect r, SquidLayout l) {
  double px(double cm) => cm * kPtPerCm * l.scale;
  return (
    x: px(math.min(r.left, r.right)) + l.dx,
    y: px(math.min(r.top, r.bottom)) + l.dy,
    w: px((r.right - r.left).abs()),
    h: px((r.bottom - r.top).abs()),
  );
}

/// An ellipse as a canvas shape; an arc, which a shape cannot express, is
/// drawn as a stroke.
ContentElement squidEllipseElement(SquidEllipse e, SquidLayout l,
    {required int zIndex}) {
  double px(double cm) => cm * kPtPerCm * l.scale;
  if (e.sweepDeg.abs() < 359.5) {
    final steps = math.max(8, (e.sweepDeg.abs() / 5).ceil());
    final stroke = SquidStroke(e.colorArgb, e.widthCm, [
      for (var i = 0; i <= steps; i++)
        SquidPoint(
          e.cx +
              e.rx *
                  math.cos(
                      (e.startDeg + e.sweepDeg * i / steps) * math.pi / 180),
          e.cy +
              e.ry *
                  math.sin(
                      (e.startDeg + e.sweepDeg * i / steps) * math.pi / 180),
          1,
        ),
    ]);
    return squidStrokeElement(stroke, l, zIndex: zIndex)!;
  }
  final alpha = (e.colorArgb >>> 24) & 0xFF;
  return ContentElement.shape(
    id: _uuid.v4(),
    zIndex: zIndex,
    data: ShapeData(
      shapeType: 'circle',
      x1: px(e.cx - e.rx) + l.dx,
      y1: px(e.cy - e.ry) + l.dy,
      x2: px(e.cx + e.rx) + l.dx,
      y2: px(e.cy + e.ry) + l.dy,
      strokeColor: e.colorArgb | 0xFF000000,
      strokeWidth: px(e.widthCm).clamp(0.5, 40.0),
      isHighlighter: alpha < 255,
    ),
  );
}
