import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Size;

import 'package:abelnotes/core/pdf/pdf_export.dart';
import 'package:abelnotes/core/render/math_rasterizer.dart';
import 'package:abelnotes/core/render/pdf_vector_canvas.dart';
import 'package:abelnotes/core/render/render_engine.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Records [page] as PDF drawing ops, scaled by [sx]/[sy], with [origin]
/// (page units) at the top left. Throws [VectorUnsupported] for anything it
/// can't draw.
Future<List<PdfVecOp>> recordPageVector(
  PageData page, {
  Map<String, ui.Image> images = const {},
  Map<String, MathRaster> maths = const {},
  Map<ui.Image, Uint8List>? knownBytes,
  double sx = 1,
  double sy = 1,
  Offset origin = Offset.zero,
}) {
  final canvas = VectorCanvas(knownBytes: knownBytes ?? Map.identity(), sx: sx, sy: sy)
    ..translate(-origin.dx, -origin.dy);
  CanvasRenderEngine(
    pageData: page,
    zoom: 3.0, // curve interpolation density: smooth when zoomed in
    panOffset: Offset.zero,
    imageCache: images,
    mathCache: maths,
    mathPixelRatio: VectorCanvas.rasterScale,
    pathFactory: VectorPath.new,
  ).paintPage(canvas, Size(page.width, page.height), 1.0, Offset.zero);
  return canvas.finish();
}
