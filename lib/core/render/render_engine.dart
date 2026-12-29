import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb, listEquals, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:abelnotes/core/render/element_geometry.dart' show getElementBounds, strokeBox;
import 'package:abelnotes/core/render/pdf_tiles.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/core/render/math_rasterizer.dart';
import 'package:abelnotes/core/render/pdf_vector_canvas.dart';
import 'package:abelnotes/core/render/zoom_snapshot.dart';
import 'package:abelnotes/core/render/text_paragraph_factory.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

part 'render_engine_parts/bitmaps.dart';
part 'render_engine_parts/background.dart';
part 'render_engine_parts/strokes.dart';
part 'render_engine_parts/elements.dart';
part 'render_engine_parts/overlays.dart';

/// Canonical outline of a `circle` shape: the ellipse inscribed in the
/// shape's bounding box.
///
/// Every consumer — committed painter, drag preview, selection glow,
/// eraser hit-test, tap hit-test, symbol thumbnail — MUST read the
/// geometry from here. They used to disagree: the painter drew a circle
/// of radius `(x2-x1)/2` while the eraser and tap hit-tests probed a
/// circle of radius `hypot(x2-x1, y2-y1)/2` (≈ 1.41× bigger on the square
/// bbox that shape recognition produces). The hit outline therefore sat
/// ~40 % outside the ink, so a circle could not be erased or selected by
/// touching what was drawn.
Rect shapeEllipseRect(ShapeData sh) =>
    Rect.fromPoints(Offset(sh.x1, sh.y1), Offset(sh.x2, sh.y2));

/// Bounding box the shape tool stores for a `circle` dragged from [start] to
/// [end]: the square centred on the drag, sized off its WIDTH.
///
/// The tool draws circles, not ellipses — a drag that happens not to be
/// square still commits a circle, as it always did. Squaring here rather
/// than at paint time keeps [shapeEllipseRect] the single source of truth:
/// an ellipse inscribed in a square IS the circle, so painter, eraser and
/// hit-tests stay in agreement for free. Shape RECOGNITION already emits a
/// square bbox, so recognized circles pass through unchanged.
Rect circleDragBox(Offset start, Offset end) {
  final rect = Rect.fromPoints(start, end);
  return Rect.fromCircle(center: rect.center, radius: rect.width / 2);
}

/// Bounding box for a recognized `circle` the user is resizing: centred on
/// [center], radius = the cursor's distance from it, so the cursor rides the
/// outline and the shape can only grow or shrink AS A CIRCLE.
///
/// Both resize paths (drag straight out of hold-to-recognize, and the later
/// adjust drag) go through this. They used to compute their own geometry and
/// one of them sized half-width and half-height independently, which turned
/// the recognized circle into the oval the recogniser had just rejected.
Rect circleResizeBox(Offset center, Offset cursor, {double minRadius = 5}) {
  final r = max((cursor - center).distance, minRadius);
  return Rect.fromCircle(center: center, radius: r);
}

/// Bounding box for a recognized triangle/rhombus being resized: [base]
/// scaled about its centre by how far [cursor] is from it relative to
/// [grip], the pen position at recognition. The pen then rests on a vertex,
/// which for these shapes lies on a bbox edge, so sizing an axis straight
/// from the cursor collapsed that axis on the first move.
Rect scaledShapeResizeBox(Rect base, Offset grip, Offset cursor,
    {double minHalf = 5}) {
  final c = base.center;
  final gripDist = (grip - c).distance;
  final k = gripDist < 1 ? 1.0 : (cursor - c).distance / gripDist;
  return Rect.fromCenter(
    center: c,
    width: max(base.width * k, 2 * minHalf),
    height: max(base.height * k, 2 * minHalf),
  );
}

/// The three corners of a `triangle` exactly as the painter draws them, in
/// page coordinates (explicit vertices, cardinal apex direction, or the
/// apex-up triangle rotated about its bbox centre).
List<Offset> triangleCorners(ShapeData sh) {
  if (sh.vertices.length == 6) {
    final v = sh.vertices;
    return [Offset(v[0], v[1]), Offset(v[2], v[3]), Offset(v[4], v[5])];
  }
  final l = min(sh.x1, sh.x2), r = max(sh.x1, sh.x2);
  final t = min(sh.y1, sh.y2), b = max(sh.y1, sh.y2);
  final cx = (l + r) / 2, cy = (t + b) / 2;
  final rem = sh.rotation % (pi / 2);
  if (rem.abs() < 1e-3 || (rem - pi / 2).abs() < 1e-3) {
    switch ((sh.rotation / (pi / 2)).round() % 4) {
      case 1:
      case -3:
        return [Offset(r, cy), Offset(l, t), Offset(l, b)];
      case 2:
      case -2:
        return [Offset(cx, b), Offset(r, t), Offset(l, t)];
      case 3:
      case -1:
        return [Offset(l, cy), Offset(r, b), Offset(r, t)];
      default:
        return [Offset(cx, t), Offset(l, b), Offset(r, b)];
    }
  }
  final c = Offset(cx, cy);
  final ca = cos(sh.rotation), sa = sin(sh.rotation);
  Offset rot(Offset p) {
    final d = p - c;
    return Offset(cx + d.dx * ca - d.dy * sa, cy + d.dx * sa + d.dy * ca);
  }

  return [rot(Offset(cx, t)), rot(Offset(l, b)), rot(Offset(r, b))];
}

/// True if [p] falls inside the body of [sh] (rotation-aware).
///
/// Meaningful for shapes carrying a `fillColor`: their interior is visible
/// ink, so both the eraser and the tap hit-test must treat it as part of the
/// element instead of probing the outline alone — a filled circle was
/// otherwise un-erasable and un-selectable unless you grazed its edge.
bool shapeBodyContains(ShapeData sh, Offset p) {
  if (sh.shapeType == 'triangle') return _pointInConvex(p, triangleCorners(sh));
  var q = p;
  if (sh.rotation != 0) {
    final cx = (sh.x1 + sh.x2) / 2, cy = (sh.y1 + sh.y2) / 2;
    final ca = cos(-sh.rotation), sa = sin(-sh.rotation);
    final dx = p.dx - cx, dy = p.dy - cy;
    q = Offset(cx + dx * ca - dy * sa, cy + dx * sa + dy * ca);
  }
  final rect = Rect.fromPoints(Offset(sh.x1, sh.y1), Offset(sh.x2, sh.y2));
  switch (sh.shapeType) {
    case 'line':
    case 'arrow':
      return false; // no body to fill
    case 'circle':
      final rx = rect.width / 2, ry = rect.height / 2;
      if (rx == 0 || ry == 0) return false;
      final vx = q.dx - rect.center.dx, vy = q.dy - rect.center.dy;
      return (vx * vx) / (rx * rx) + (vy * vy) / (ry * ry) <= 1.0;
    case 'triangle':
      return _pointInConvex(q, [
        Offset(rect.center.dx, rect.top),
        Offset(rect.left, rect.bottom),
        Offset(rect.right, rect.bottom),
      ]);
    case 'rhombus':
      return _pointInConvex(q, [
        Offset(rect.center.dx, rect.top),
        Offset(rect.right, rect.center.dy),
        Offset(rect.center.dx, rect.bottom),
        Offset(rect.left, rect.center.dy),
      ]);
    default:
      return rect.contains(q);
  }
}

/// A shape's outline as a page-space polyline (closed for closed shapes),
/// as the painter draws it; null for shapes with no outline to trace (arrows).
List<Offset>? shapeOutline(ShapeData sh) {
  final rect = Rect.fromPoints(Offset(sh.x1, sh.y1), Offset(sh.x2, sh.y2));
  final List<Offset> pts;
  switch (sh.shapeType) {
    case 'line':
      pts = [Offset(sh.x1, sh.y1), Offset(sh.x2, sh.y2)];
    case 'circle':
      pts = [
        for (var k = 0; k <= 48; k++)
          rect.center +
              Offset(rect.width / 2 * cos(2 * pi * k / 48),
                  rect.height / 2 * sin(2 * pi * k / 48)),
      ];
    case 'triangle':
      // Corners already in page space, rotation included.
      final c = triangleCorners(sh);
      return [...c, c.first];
    case 'rhombus':
      pts = [
        Offset(rect.center.dx, rect.top),
        Offset(rect.right, rect.center.dy),
        Offset(rect.center.dx, rect.bottom),
        Offset(rect.left, rect.center.dy),
        Offset(rect.center.dx, rect.top),
      ];
    case 'rectangle':
      pts = [
        rect.topLeft,
        rect.topRight,
        rect.bottomRight,
        rect.bottomLeft,
        rect.topLeft,
      ];
    default:
      return null;
  }
  if (sh.rotation == 0) return pts;
  final c = rect.center, ca = cos(sh.rotation), sa = sin(sh.rotation);
  return [
    for (final p in pts)
      Offset(c.dx + (p.dx - c.dx) * ca - (p.dy - c.dy) * sa,
          c.dy + (p.dx - c.dx) * sa + (p.dy - c.dy) * ca),
  ];
}

/// Even-odd containment for a small convex vertex list.
bool _pointInConvex(Offset p, List<Offset> poly) {
  var inside = false;
  var j = poly.length - 1;
  for (var i = 0; i < poly.length; i++) {
    final a = poly[i], b = poly[j];
    if ((a.dy > p.dy) != (b.dy > p.dy) &&
        p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx) {
      inside = !inside;
    }
    j = i;
  }
  return inside;
}

/// How wide a pen stroke is drawn at [pressure], as a multiple of its base
/// width: 0.35x..1.5x. Shapes made from a stroke use it to match the ink.
double penWidthFactor(double pressure) =>
    0.35 + sqrt(pressure.clamp(0.0, 1.0)) * 1.15;

/// The same for ballpoint, which is flatter: 0.6x..1x.
double ballpointWidthFactor(double pressure) =>
    0.6 + pressure.clamp(0.0, 1.0) * 0.4;

final _technicalPaths = Expando<Path>();

/// A technical stroke (see [kTechnicalTool]): the polyline as stored, at
/// constant width with sharp corners, filled solid for the fill variant.
/// [pixel] is one device pixel in page units: zoomed out, wires keep at
/// least that and outlines twice it, as a PDF viewer keeps hairlines.
void paintTechnicalStroke(Canvas canvas, StrokeData stroke, {double pixel = 0}) {
  final pts = stroke.points;
  if (pts.length < 2) return;
  final path = _technicalPaths[stroke] ??= () {
    // Corners only: a thin line through many collinear joints beads on the GPU.
    final p = Path()..moveTo(pts.first.x, pts.first.y);
    var last = pts.first;
    for (var i = 1; i < pts.length; i++) {
      final cur = pts[i];
      if (i + 1 < pts.length) {
        final next = pts[i + 1];
        final cross = (cur.x - last.x) * (next.y - cur.y) -
            (cur.y - last.y) * (next.x - cur.x);
        final dot = (cur.x - last.x) * (next.x - cur.x) +
            (cur.y - last.y) * (next.y - cur.y);
        if (cross.abs() < 1e-6 && dot > 0) continue;
      }
      p.lineTo(cur.x, cur.y);
      last = cur;
    }
    final gap = Offset(pts.last.x - pts.first.x, pts.last.y - pts.first.y);
    if (gap.distance < 1e-6) p.close();
    return p;
  }();
  final color = Color(stroke.color).withValues(alpha: stroke.opacity);
  if (stroke.toolType == kTechnicalFillTool) {
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true);
  }
  // Outlines end flat as in TikZ; wires end square so joints show no seam.
  // Past 60 degrees (zigzag peaks) the miter falls back to a bevel.
  final body = stroke.toolType == kTechnicalBodyTool;
  canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(stroke.baseWidth, body ? 2 * pixel : pixel)
        ..strokeCap = body ? StrokeCap.butt : StrokeCap.square
        ..strokeJoin = StrokeJoin.miter
        ..strokeMiterLimit = 2
        ..isAntiAlias = true);
}

/// High-performance canvas render engine.
/// Handles all rendering including zoom/pan transform internally.
class CanvasRenderEngine extends CustomPainter {
  /// Builds every path the painters draw; set by vector PDF export to get
  /// paths it can read back. Also bypasses the static path caches, which
  /// hold native paths.
  final Path Function()? pathFactory;
  Path _newPath() => pathFactory?.call() ?? Path();

  /// Effective page-units→pixels factor of the current paint pass (zoom ×
  /// fit scale). Set at the top of [paint]/[paintPage]; lets the background
  /// pattern painters skip sub-pixel patterns (thumbnail moiré + cost).
  double _bgPatternScale = 1.0;
  // paint() (the screen) vs paintPage() (export, OCR).
  bool _onScreen = false;

  /// Small enough that strokes made ready for any zoom will do.
  bool _anyDetail = false;

  /// One device pixel in page units, for the current paint.
  double _devicePixel = 0;

  final PageData pageData;
  final List<StrokePoint>? activeStroke;
  /// Optional dynamic provider for the active stroke. When non-null,
  /// paint() calls it on every frame to fetch the CURRENT live points
  /// (typically from a ChangeNotifier) instead of using the snapshot
  /// captured in [activeStroke] at widget build time. This is the
  /// same fix pattern as [liveLassoTransform]: avoids the painter
  /// rendering a stale empty/old buffer when the live notifier has
  /// already moved on to a new stroke and the wrapper widget hasn't
  /// rebuilt yet (the bug where a fresh stroke appeared to start at
  /// the previous stroke's end-point and "stretch" to where the user
  /// actually wrote).
  final List<StrokePoint>? Function()? activeStrokeGetter;
  final String? activeToolType;
  final int? activeColor;
  final double? activeWidth;
  final LassoSelection? lassoSelection;
  /// Optional live override for the lasso transform (drag/rotate/scale).
  /// The callback returns the current values each frame, or `null` when
  /// no gesture is in flight — that way the painter never needs the
  /// widget tree to rebuild between "active" and "inactive" states; it
  /// just re-asks the callback. Used together with a repaintNotifier
  /// that ticks on the same source so the painter is invalidated at
  /// pointer rate.
  final ({Offset dragOffset, double rotation, double scale})? Function()?
      liveLassoTransform;
  /// Optional live override for a single non-lasso element being
  /// dragged / rotated / resized. Same callback contract as
  /// liveLassoTransform — returns null when no gesture is in flight.
  final ({
    String elementId,
    Offset dragOffset,
    double rotationDelta,
    double scaleW,
    double scaleH,
  })? Function()? liveElementTransform;
  final List<Offset>? lassoPath;
  final List<Offset> Function()? lassoPathGetter;
  /// Laser-pointer trail — list of (x, y, t-millis) tuples. The painter
  /// computes per-point opacity from `now − t` so the trail visually
  /// fades. Never written to disk; presentation only.
  final List<({double x, double y, int t, bool start})> Function()? laserTrailGetter;
  final (Offset, Offset, String)? shapePreview;
  final ShapeData? recognizedShapePreview;
  final double zoom;
  final Offset panOffset;
  /// Free-sketch (infinite canvas) mode. Uses a fixed 1:1 base scale (no
  /// fit-to-page shrink) and no fit-centering, and suppresses the A4 page
  /// shadow + border so the big sheet reads as an edgeless whiteboard. MUST
  /// mirror [CanvasScreen]'s `_getRenderScale`/`_getCenterOffset`.
  final bool infiniteCanvas;
  /// Small previews: each stroke as one plain polyline of its points, no
  /// variable width or curve fitting, which a preview cannot show anyway.
  /// Such paints never use or fill the shared picture cache.
  final bool previewStrokes;
  /// Raster stand-in used while the zoom is moving (web only, see [ZoomSnapshot]).
  final ZoomSnapshot? zoomSnapshot;
  /// Device pixels per logical pixel, sizes the zoom snapshot.
  final double devicePixelRatio;
  final Map<String, ui.Image> imageCache;
  /// Live-read access to the imageCache for callers that own a long-lived
  /// painter whose enclosing widget does NOT rebuild on cache updates (the
  /// main canvas Consumer intentionally doesn't `ref.watch` `s.imageCache`
  /// for perf — the page-manager grid does). Without this getter, when an
  /// asset finishes decoding the [repaintNotifier] fires `paint()` but the
  /// painter's `imageCache` field is still the snapshot captured at the last
  /// widget build, so the freshly decoded image is invisible until the user
  /// pans/zooms (forcing a widget rebuild). When non-null, `paint()` reads
  /// the live map from this getter on every frame.
  final Map<String, ui.Image> Function()? liveImageCacheGetter;
  /// Asset ids the provider has flagged as corrupt (decode failed or
  /// bytes missing on server). For picture-cache purposes treat these
  /// as "decoded": their placeholder will paint, no live update is
  /// expected, so the cached picture is stable. Without this set the
  /// _allImageAssetsDecoded() check would return false forever for any
  /// page with a single corrupt asset → cache never stored → every
  /// frame rebuilds the static layers (50-100× CPU regression).
  final Set<String> corruptAssetIds;

  // ── Typeset-math raster cache (mirrors the imageCache pair) ──
  /// LaTeX equations rasterized to ui.Images, keyed by [mathCacheKey].
  /// Built-time snapshot; [liveMathCacheGetter] gives the fresh view.
  final Map<String, MathRaster> mathCache;
  /// Live-read access to [mathCache] for the long-lived main painter — same
  /// rationale as [liveImageCacheGetter]: when a rasterize finishes the
  /// repaintNotifier fires but this field is the stale build-time snapshot.
  final Map<String, MathRaster> Function()? liveMathCacheGetter;
  /// Called from paint() on a math cache MISS so the owner can kick off an
  /// async rasterize that, when done, populates the cache and bumps the
  /// repaint notifier. Null for offscreen renders (export/thumbnail), which
  /// pre-rasterize into [mathCache] instead and draw the placeholder on miss.
  final void Function(MathData data)? onMathCacheMiss;
  /// Device-pixels-per-logical-pixel to rasterize math at this frame
  /// (devicePixelRatio × zoom, bucketed). Keeps equations crisp on zoom.
  final double mathPixelRatio;
  /// Cache keys whose rasterize permanently failed (no implicit view /
  /// pipeline error). Treated as "ready" for picture-cache purposes — same
  /// role as [corruptAssetIds] — so one bad equation can't block the static
  /// cache forever (every-frame re-record = sustained-core CPU on idle).
  final Set<String> failedMathKeys;

  /// Sharper tiles of PDF-backed images, painted over their PNG; read live
  /// each frame (see pdf_tiles.dart). Null for offscreen renders.
  final List<PdfTile> Function(String assetPath)? pdfTilesFor;

  /// Changes whenever tiles land, so the page picture is re-recorded.
  final int Function()? pdfTileVersion;

  /// Live imageCache the painter should use this frame — either the
  /// getter's current view (preferred when provided) or the build-time
  /// snapshot. Cheap: one nullable function call + map ref.
  Map<String, ui.Image> get _liveImageCache =>
      liveImageCacheGetter?.call() ?? imageCache;

  Map<String, MathRaster> get _liveMathCache =>
      liveMathCacheGetter?.call() ?? mathCache;

  CanvasRenderEngine({
    required this.pageData,
    this.activeStroke,
    this.activeStrokeGetter,
    this.activeToolType,
    this.activeColor,
    this.activeWidth,
    this.lassoSelection,
    this.liveLassoTransform,
    this.liveElementTransform,
    this.lassoPath,
    this.lassoPathGetter,
    this.laserTrailGetter,
    this.shapePreview,
    this.recognizedShapePreview,
    this.zoom = 1.0,
    this.panOffset = Offset.zero,
    this.infiniteCanvas = false,
    this.previewStrokes = false,
    this.zoomSnapshot,
    this.devicePixelRatio = 2.0,
    this.imageCache = const {},
    this.liveImageCacheGetter,
    this.corruptAssetIds = const <String>{},
    this.mathCache = const {},
    this.liveMathCacheGetter,
    this.onMathCacheMiss,
    this.mathPixelRatio = 3.0,
    this.failedMathKeys = const <String>{},
    this.pdfTilesFor,
    this.pdfTileVersion,
    this.pathFactory,
    Listenable? repaintNotifier,
  }) : super(repaint: repaintNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    // Scratch: fixed 1:1 scale, no fit-centering (panOffset positions the
    // big page). A4: fit the page and centre it. Keep this identical to
    // CanvasScreen._getRenderScale / _getCenterOffset.
    final scaleX = size.width / pageData.width;
    final scaleY = size.height / pageData.height;
    final baseScale = infiniteCanvas ? 1.0 : min(scaleX, scaleY);

    // Center the page in the canvas area
    final scaledW = pageData.width * baseScale;
    final scaledH = pageData.height * baseScale;
    final centerOffsetX = infiniteCanvas ? 0.0 : (size.width - scaledW) / 2;
    final centerOffsetY = infiniteCanvas ? 0.0 : (size.height - scaledH) / 2;

    canvas.save();

    // Apply pan + centering + zoom + base scale
    canvas.translate(
      panOffset.dx + centerOffsetX * zoom,
      panOffset.dy + centerOffsetY * zoom,
    );
    canvas.scale(zoom * baseScale);
    _bgPatternScale = zoom * baseScale;
    _onScreen = true;
    _devicePixel = 1 /
        (zoom *
            baseScale *
            (ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ??
                1));

    final lassoSel = lassoSelection;
    // selectedIdsSet is only consumed by the cache-rebuild / live-
    // transform paths (_paintStaticLayers needs it for selection
    // highlighting + transform target). On cache-hit we skip the
    // O(N) HashSet allocation entirely.
    Set<String>? lazySelectedIds;
    Set<String> selectedIdsSet() {
      if (lassoSel == null) return const <String>{};
      return lazySelectedIds ??= lassoSel.selectedIds.toSet();
    }
    // Resolve live transform override if present — bypasses Riverpod for
    // per-frame drag/rotate/scale updates.
    final liveTr = liveLassoTransform?.call();
    final selDragOffset = liveTr?.dragOffset ?? lassoSel?.dragOffset ?? Offset.zero;
    final selRotation = liveTr?.rotation ?? lassoSel?.rotation ?? 0.0;
    final selScale = liveTr?.scale ?? lassoSel?.scale ?? 1.0;
    final selCenter = lassoSel?.bounds.center ?? Offset.zero;
    final hasTransform = selDragOffset != Offset.zero ||
        selRotation != 0.0 ||
        selScale != 1.0;

    // Live override for a single (non-lasso) element being dragged or
    // rotated. When present, also bypass the picture cache because the
    // element moves every frame.
    final liveEl = liveElementTransform?.call();
    final hasLiveEl = liveEl != null &&
        (liveEl.dragOffset != Offset.zero ||
            liveEl.rotationDelta != 0.0 ||
            liveEl.scaleW != 1.0 ||
            liveEl.scaleH != 1.0);

    // While the lasso is being dragged/rotated/scaled OR a single
    // element is being live-transformed, bypass the cache and draw
    // inline so the moving element follows pointer at vsync.
    // What moves this frame: a lasso selection or one element on its handles.
    // Text being resized reflows every frame, so it keeps the inline path.
    ContentElement? liveTarget;
    if (hasLiveEl && !hasTransform) {
      for (final e in pageData.layers.content) {
        if (e.id == liveEl.elementId) {
          liveTarget = e;
          break;
        }
      }
      if (liveTarget is TextElement && liveEl.scaleW != 1.0) liveTarget = null;
    }
    // The page without what moves goes through the same bitmaps as a page at
    // rest: only where the moving ink was is drawn again. That ink is recorded
    // once and replayed, moved.
    final live = hasTransform || hasLiveEl;
    if (live && !previewStrokes && !(hasTransform && hasLiveEl)) {
      final sel = hasTransform ? lassoSel?.selectedIds ?? const <String>[] : [liveEl!.elementId];
      final parts = _MovingParts.of(pageData, zoom, sel, (ids) {
        final rec = ui.PictureRecorder();
        _paintContent(Canvas(rec), ids, Offset.zero, 0, 1, selCenter, false,
            null, _Part.selection);
        return rec.endRecording();
      });
      _without(parts.rest)._paintStill(canvas, size, baseScale, centerOffsetX, centerOffsetY);
      if (hasLiveEl && liveTarget == null) {
        // Text being resized: laid out again every frame.
        _paintContent(canvas, parts.ids, Offset.zero, 0, 1, selCenter, false,
            liveEl, _Part.selection);
      } else {
        canvas.save();
        if (hasLiveEl) {
          final el = liveTarget!, tr = liveEl;
          canvas.translate(tr.dragOffset.dx, tr.dragOffset.dy);
          if (tr.rotationDelta != 0.0) {
            final c = _elementCenter(el);
            canvas.translate(c.dx, c.dy);
            canvas.rotate(tr.rotationDelta);
            canvas.translate(-c.dx, -c.dy);
          }
          if ((tr.scaleW != 1.0 || tr.scaleH != 1.0) && el is! TextElement) {
            final tl = _elementTopLeft(el);
            canvas.translate(tl.dx, tl.dy);
            canvas.scale(tr.scaleW, tr.scaleH);
            canvas.translate(-tl.dx, -tl.dy);
          }
        } else {
          canvas.translate(selDragOffset.dx + selCenter.dx, selDragOffset.dy + selCenter.dy);
          if (selScale != 1.0) canvas.scale(selScale);
          if (selRotation != 0.0) canvas.rotate(selRotation);
          canvas.translate(-selCenter.dx, -selCenter.dy);
        }
        canvas.drawPicture(parts.moving);
        canvas.restore();
      }
    } else if (live) {
      _MovingParts.clear();
      if (infiniteCanvas) _paintInfiniteBackground(canvas, size);
      _paintStaticLayers(
        canvas,
        selectedIdsSet(),
        selDragOffset,
        selRotation,
        selScale,
        selCenter,
        hasTransform,
        liveEl: liveEl,
      );
    } else {
      _MovingParts.clear();
      _paintStill(canvas, size, baseScale, centerOffsetX, centerOffsetY);
    }

    // 4. Active stroke being drawn — fetch live from the getter when
    // present so the painter never renders a snapshot the wrapper
    // widget captured at build time (the cause of the phantom-line
    // bug where a fresh stroke appeared to start at the previous
    // stroke's end-point).
    final liveActive = activeStrokeGetter?.call() ?? activeStroke;
    // isNotEmpty (was length >= 2): the first sample of every stroke
    // now previews immediately as a dot via _paintStroke's single-
    // point branch — no more 16-32 ms dead time on PointerDown, and
    // a tap-to-dot is visible during the gesture instead of only
    // appearing at lift.
    if (liveActive != null && liveActive.isNotEmpty) {
      _paintStroke(canvas, StrokeData(
        points: liveActive,
        toolType: activeToolType ?? 'pen',
        isHighlighter: activeToolType == 'highlighter',
        color: activeColor ?? 0xFF000000,
        baseWidth: activeWidth ?? AppConfig.defaultStrokeWidth,
      ), live: true);
    }

    // 5. Shape preview
    if (shapePreview != null) {
      _paintShapePreview(canvas, shapePreview!);
    }

    // 5b. Recognized shape preview (interactive adjustment)
    if (recognizedShapePreview != null) {
      _paintRecognizedShapePreview(canvas, recognizedShapePreview!);
    }

    // 6. Lasso path — read live from getter if available
    final currentLassoPath = lassoPathGetter?.call() ?? lassoPath;
    if (currentLassoPath != null && currentLassoPath.length >= 2) {
      _paintLassoPathFromPoints(canvas, currentLassoPath);
    }

    // 6b. Laser pointer trail — fades over LaserStrokeNotifier.trailMs.
    final laserPts = laserTrailGetter?.call();
    if (laserPts != null && laserPts.isNotEmpty) {
      _paintLaserTrail(canvas, laserPts);
    }

    // 7. Lasso selection bounds — pass through the resolved live
    // transform so the dashed marquee follows the moving content
    // during drag/rotate/scale instead of staying pinned at start.
    if (lassoSelection != null) {
      _paintSelectionBounds(
        canvas,
        liveDragOffset: selDragOffset,
        liveRotation: selRotation,
        liveScale: selScale,
      );
    }

    canvas.restore();
  }

  /// The page at rest: from its bitmaps, else from its recording.
  void _paintStill(Canvas canvas, Size size, double baseScale, double cx, double cy) {
    // ── Static-content Picture cache ──
    //
    // Layers 0-3 (shadow, background, border, content) are *static* per
    // page — they never depend on activeStroke / lassoPath / preview /
    // selection drag, so the same drawing commands run identically on
    // every frame the user is at rest. With 200 strokes × ~80 points ×
    // adaptive Catmull-Rom interpolation (up to 24 segments), that's
    // ~400k drawLine calls per paint. Even a single repaint per second
    // saturates a CPU core.
    //
    // Cache the layered draw commands into a `ui.Picture` keyed on
    // (pageData identity, zoom-bucket, imageCache identity-set)
    // and replay it. PictureRecorder builds
    // an opaque GPU command stream that drawPicture re-issues in
    // microseconds. Cache miss only happens when the page or zoom
    // changes meaningfully (zoom bucketed to 0.1 because the
    // adaptive-interpolation segment count is zoom-dependent —
    // recording at 1× and replaying at 4× would look polygonal).
    // Images are in the picture too, at their zIndex: on top of it they hid the
    // ink written on a PDF page. Not cached while one is still decoding, or
    // its placeholder would stay.
    final allImagesReady = _allImageAssetsDecoded();
    final imageSig = allImagesReady
        ? 0x1fffffff &
            ((_imageSigOfPage ?? _pageImageSignature()) + 0x9E3779B1 * (pdfTileVersion?.call() ?? 0))
        : 0;
    final cached = allImagesReady && !previewStrokes
        ? _staticPictureCache.lookup(
            pageData: pageData, zoom: zoom, imageSig: imageSig)
        : null;
    final snap = zoomSnapshot;
    final zoomingNow = snap != null &&
        allImagesReady &&
        // Elsewhere a light page stays vector, so sharp, while it zooms.
        (kIsWeb || _pageWeight(pageData) >= _kLiveMinWeight) &&
        snap.track(zoom, pageData);
    if (zoomingNow && _paintZoomSnapshot(canvas, size, snap, cached, imageSig, baseScale, cx, cy)) {
      return;
    }
    if (snap != null &&
        allImagesReady &&
        _paintLiveBitmap(canvas, size, snap, cached, imageSig, baseScale, cx, cy,
            (activeStrokeGetter?.call() ?? activeStroke)?.isNotEmpty == true)) {
      return;
    }
    // Endless paper has no edge to record: drawn for what is on screen.
    if (infiniteCanvas) _paintInfiniteBackground(canvas, size);
    if (cached != null) {
      canvas.drawPicture(cached);
      return;
    }
    final recorder = ui.PictureRecorder();
    _paintStaticLayers(Canvas(recorder), const {}, Offset.zero, 0, 1, Offset.zero, false);
    final pic = recorder.endRecording();
    canvas.drawPicture(pic);
    if (allImagesReady && !previewStrokes) {
      _staticPictureCache.store(
          pageData: pageData, zoom: zoom, imageSig: imageSig, picture: pic, infinite: infiniteCanvas);
    } else {
      // Recorded again next frame, so freshly decoded images appear.
      pic.dispose();
    }
  }

  /// This painter for [rest], the page without what is being moved. Images
  /// count as on the whole page: lifting one must not drop every bitmap.
  CanvasRenderEngine _without(PageData rest) => CanvasRenderEngine(
        pageData: rest,
        activeStroke: activeStroke,
        activeStrokeGetter: activeStrokeGetter,
        zoom: zoom,
        panOffset: panOffset,
        infiniteCanvas: infiniteCanvas,
        zoomSnapshot: zoomSnapshot,
        devicePixelRatio: devicePixelRatio,
        imageCache: imageCache,
        liveImageCacheGetter: liveImageCacheGetter,
        corruptAssetIds: corruptAssetIds,
        mathCache: mathCache,
        liveMathCacheGetter: liveMathCacheGetter,
        onMathCacheMiss: onMathCacheMiss,
        mathPixelRatio: mathPixelRatio,
        failedMathKeys: failedMathKeys,
        pdfTilesFor: pdfTilesFor,
        pdfTileVersion: pdfTileVersion,
        pathFactory: pathFactory,
      )
        .._bgPatternScale = _bgPatternScale
        .._devicePixel = _devicePixel
        .._onScreen = _onScreen
        .._imageSigOfPage = _pageImageSignature();

  int? _imageSigOfPage;

  static const double _kSnapshotMaxPx = 2048;
  /// Stale spots a tile keeps apart; more are joined, each costs a clip a frame.
  static const int _kMaxStaleSpots = 3;

  /// A stale tile the eraser left this long ago is merged while it still
  /// moves elsewhere, one tile a frame: what it leaves behind costs nothing.
  static const int _kStaleSettleMs = 120;

  /// A tile with more patches is remade with them in it.
  static int get _kMaxPatches => tilesInPieces ? 64 : 32;

  /// On the web more patches than this are fused where they lie close; not
  /// later, as each of them is uploaded again for it.
  static const int _kFusePatches = 12;

  static const int _kTile = 512;
  static const int _kTileStride = 4096;
  // About two screens of tiles; off-screen ones go first.
  static const int _kMaxTiles = 48;
  static const int _kLiveOverlayMax = 8;

  /// Tiles that something shows meanwhile are made a quarter at a time: on the
  /// web a whole one takes longer than a frame.
  @visibleForTesting
  static bool tilesInPieces = kIsWeb;
  // Ink points on a page before replaying it costs more than building the bitmap.
  static const int _kLiveMinWeight = 1500;

  static final Expando<int> _weights = Expando();

  static int _pageWeight(PageData page) {
    final known = _weights[page];
    if (known != null) return known;
    var n = 0;
    for (final e in page.layers.content) {
      n += e is StrokeElement ? e.data.points.length : 60;
    }
    return _weights[page] = n;
  }

  /// Paint the page content without zoom/pan transform.
  /// Used for export (PNG/PDF).
  void paintPage(Canvas canvas, Size size, double scale, Offset offset) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
    _bgPatternScale = scale;
    _devicePixel = 1 / scale;
    _onScreen = false;

    // Background
    _paintBackground(canvas, pageData.layers.background);

    // Content
    final sortedContent = List<ContentElement>.from(pageData.layers.content)
      ..sort((a, b) {
        final aZ = a.zIndex;
        final bZ = b.zIndex;
        return aZ.compareTo(bZ);
      });

    for (final element in sortedContent) {
      element.map(unknown: (u) => u,
        stroke: (e) => _paintStroke(canvas, e.data),
        text: (e) => _paintText(canvas, e.data),
        image: (e) => _paintImage(canvas, e.data),
        shape: (e) => _paintShape(canvas, e.data),
        math: (e) => _paintMath(canvas, e.data),
      );
    }

    canvas.restore();
  }

  /// The page as [paint] shows it at rest, [scale] pixels per unit, without
  /// the ink that does not reach [area] (page units); the caller clips.
  /// [sheet]: with its shadow and border.
  void paintArea(Canvas canvas, Rect area, double scale, {bool sheet = true}) {
    _bgPatternScale = scale;
    _devicePixel = 1 / scale;
    _onScreen = false;
    _anyDetail = true;
    sheet ? _paintSheet(canvas) : _paintBackground(canvas, pageData.layers.background);
    _paintContent(canvas, const {}, Offset.zero, 0, 1, Offset.zero, false, null,
        _Part.all, cull: area);
  }

  /// Opaque grey at 60 % of the colour's luma: light greys vanish on e-ink.
  static Color einkLineColor(Color c) {
    final luma = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
    final v = (luma * 0.6 * 255).round().clamp(0, 255);
    return Color.fromARGB(255, v, v, v);
  }

  /// Positions of a pattern's rows or columns across [extent], centred so
  /// the gaps at both edges match, each between half and one [spacing].
  /// Starting one spacing in and stopping wherever the page ran out left a
  /// full gap on one side and a sliver on the other.
  static List<double> _centredMarks(double extent, double spacing) {
    final count = (extent / spacing).ceil() - 1;
    if (count < 1) return const [];
    final start = (extent - (count - 1) * spacing) / 2;
    return [for (int i = 0; i < count; i++) start + i * spacing];
  }

  /// Highlighter ink: the 35% tint premixed on white, drawn with darken so
  /// crossing strokes of one colour read as a single mark (#37).
  static Color highlighterInk(Color c) =>
      Color.alphaBlend(c.withValues(alpha: 0.35), const Color(0xFFFFFFFF));

  /// Five-point moving average, narrower at the ends so the tip stays under
  /// the pen while the lasso is still being drawn.
  static List<Offset> _smoothLasso(List<Offset> pts) {
    final n = pts.length;
    if (n < 3) return pts;
    return [
      for (var i = 0; i < n; i++) _mean(pts, max(0, i - 2), min(n - 1, i + 2)),
    ];
  }

  static Offset _mean(List<Offset> pts, int a, int b) {
    var x = 0.0, y = 0.0;
    for (var j = a; j <= b; j++) {
      x += pts[j].dx;
      y += pts[j].dy;
    }
    return Offset(x / (b - a + 1), y / (b - a + 1));
  }

  // Cached sort to avoid O(n log n) per paint frame
  static List<ContentElement>? _cachedSortedContent;

  /// Writing speed thins the pen stroke (Settings → Speed → thickness).
  /// Read at paint time, so flipping it re-renders strokes already on the
  /// page: the per-stroke and page caches are dropped and [_widthStyle]
  /// moves on, which makes every painter built after the change repaint.
  static bool _speedWidth = true;
  static int _widthStyleCounter = 0;

  /// E-ink display: darker paper lines, laser trail without a fade.
  static bool _einkContrast = false;
  static bool get einkContrast => _einkContrast;
  static set einkContrast(bool v) {
    if (v == _einkContrast) return;
    _einkContrast = v;
    fontsChanged();
  }

  static bool get speedWidth => _speedWidth;

  static set speedWidth(bool v) {
    if (v == _speedWidth) return;
    _speedWidth = v;
    _widthStyleCounter++;
    _strokePathCache = Expando();
    _staticPictureCache.clearAll();
    _MovingParts.clear();
  }

  /// Web fallback fonts arrive after the first paint: drop pages recorded with
  /// missing glyphs so the next painter redraws them.
  static void fontsChanged() {
    _widthStyleCounter++;
    _staticPictureCache.clearAll();
    _MovingParts.clear();
  }

  static set japaneseTypography(bool value) {
    if (value == preferJapaneseTypography) return;
    preferJapaneseTypography = value;
    fontsChanged();
  }

  /// [_widthStyleCounter] when this painter was built.
  final int _widthStyle = _widthStyleCounter;
  static List<ContentElement>? _cachedSourceContent;

  /// Drop every cached picture and the static sort cache. Call this
  /// from notebook close so the static `_staticPictureCache` doesn't
  /// keep the closed notebook's PageData refs (and ~5-10 MB of Skia
  /// picture buffers) alive across notebook switches.
  static void disposeStaticCache() {
    _staticPictureCache.clearAll();
    _MovingParts.clear();
    _cachedSortedContent = null;
    _cachedSourceContent = null;
  }

  static int _zIndexOf(ContentElement e) {
    if (e is StrokeElement) return e.zIndex;
    if (e is TextElement) return e.zIndex;
    if (e is ImageElement) return e.zIndex;
    if (e is ShapeElement) return e.zIndex;
    return e.zIndex;
  }

  static List<ContentElement> _getSortedContent(List<ContentElement> content) {
    if (identical(content, _cachedSourceContent) && _cachedSortedContent != null) {
      return _cachedSortedContent!;
    }
    _cachedSourceContent = content;
    // Nearly always in order already, and asked for at every eraser frame.
    var inOrder = true;
    for (var i = 1, last = content.isEmpty ? 0 : _zIndexOf(content[0]); i < content.length; i++) {
      final z = _zIndexOf(content[i]);
      if (z < last) {
        inOrder = false;
        break;
      }
      last = z;
    }
    if (inOrder) return _cachedSortedContent = content;
    // Use is-checks (zero-alloc) instead of `.map(stroke:..., text:...,
    // image:..., shape:...)` — that allocated 8 closures per A/B
    // comparison × O(n log n) compares. For 200 elements that's
    // ~12 000 closure allocations per sort.
    _cachedSortedContent = List<ContentElement>.from(content)
      ..sort((a, b) => _zIndexOf(a).compareTo(_zIndexOf(b)));
    return _cachedSortedContent!;
  }

  @override
  bool shouldRepaint(covariant CanvasRenderEngine oldDelegate) {
    // Repaint when data changes; the repaintNotifier handles active stroke changes
    //
    // imageCache is a Map<String, ui.Image>; in Dart the default `!=`
    // is identity, so every state.copyWith(imageCache: Map.from(...))
    // produced a fresh reference and forced a repaint of the entire
    // 100-stroke page even when the contents were functionally
    // identical. Compare the map by length + per-key identity of the
    // ui.Image instances instead — same-content maps no longer
    // false-trigger repaints (~70% of idle CPU on a 215-page notebook
    // came from this).
    // !identical instead of != throughout — every comparison field is
    // either an immutable freezed object (PageData, LassoSelection,
    // ShapeData) or a List/Map. With `!=`, freezed runs deep equality
    // on PageData, walking all 200 stroke points × 80 points per
    // shouldRepaint call. With `!identical`, page mutation always
    // produces a new ref so identity is sufficient AND ~1000× faster.
    return !identical(pageData, oldDelegate.pageData) ||
        !identical(activeStroke, oldDelegate.activeStroke) ||
        !identical(lassoSelection, oldDelegate.lassoSelection) ||
        !identical(lassoPath, oldDelegate.lassoPath) ||
        shapePreview != oldDelegate.shapePreview ||
        !identical(recognizedShapePreview, oldDelegate.recognizedShapePreview) ||
        zoom != oldDelegate.zoom ||
        panOffset != oldDelegate.panOffset ||
        infiniteCanvas != oldDelegate.infiniteCanvas ||
        _widthStyle != oldDelegate._widthStyle ||
        !identical(corruptAssetIds, oldDelegate.corruptAssetIds) ||
        !_imageCacheEqual(imageCache, oldDelegate.imageCache);
  }

  static bool _imageCacheEqual(
      Map<String, ui.Image> a, Map<String, ui.Image> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!identical(b[entry.key], entry.value)) return false;
    }
    return true;
  }

  /// Process-wide picture cache for the static page-content layer.
  /// Bounded LRU so memory doesn't grow unboundedly as the user flips
  /// through pages.
  static final _staticPictureCache = _StaticPictureCache();

  /// The canvas's recording of [page] if it has one, so a cover thumbnail
  /// can replay it instead of stroking every path again. Pictures scale
  /// cleanly down, so the zoom it was made at does not matter.
  static ui.Picture? recordedPage(PageData page) =>
      _staticPictureCache.plainPage(page);

  /// Per-StrokeData cache of bucketed Path runs. Skips the expensive
  /// Catmull-Rom interpolation + width bucketing on every Picture
  /// rebuild — the interpolation result depends only on the stroke
  /// points + zoom-bucket, neither of which change as the user erases
  /// other strokes on the same page. Entries are GC'd along with their
  /// owning StrokeData (Expando = weak-keyed map).
  static Expando<_StrokeCacheEntry> _strokePathCache = Expando();

  /// Brush has 3 overlapping layers per stroke, each with its own
  /// width multiplier and alpha — needs a separate cache shape.
  static final Expando<_BrushCacheEntry> _brushPathCache = Expando();

  /// The filled outline of a calligraphy stroke, with the round ends.
  static final Expando<_Ribbon> _ribbonCache = Expando();
  static final Expando<Path> _highlighterPathCache = Expando();

  /// The stroke under the pen: see [_LiveRuns].
  static _LiveRuns? _liveRuns;

  /// Cached "does this page have any image element?" answer. Page
  /// mutations produce new PageData refs so the cache lifetime is
  /// naturally bounded; missing entries lazy-fill on first read.
  static final Expando<bool> _hasImageCache = Expando();
}

class _PathRun {
  final Path path;
  final double width;

  /// Box of the line, without its width.
  final Rect box;
  const _PathRun(this.path, this.width, this.box);

  bool reaches(Rect area) {
    final w = width; // round caps and joins stay within half of it
    return box.left - w < area.right && box.right + w > area.left &&
        box.top - w < area.bottom && box.bottom + w > area.top;
  }
}

/// Takes the points of a stroke's curve one by one.
abstract class _CurveSink {
  void add(double x, double y, double pressure, double w);
}

class _CurvePoints extends _CurveSink {
  final List<_InterpolatedPoint> points = [];

  @override
  void add(double x, double y, double pressure, double w) =>
      points.add(_InterpolatedPoint(x, y, pressure, w));
}

/// Builds [_PathRun]s: consecutive segments whose width falls in the same
/// 0.25 px step share one path (at 0.5 px the steps showed).
class _RunBuilder extends _CurveSink {
  _RunBuilder(this.newPath, this.widthOf);

  /// Goes on where [from] stands, and leaves it as it is.
  _RunBuilder.after(_RunBuilder from)
      : newPath = from.newPath,
        widthOf = from.widthOf,
        _open = from._open == null ? null : Path.from(from._open!),
        _x0 = from._x0,
        _x1 = from._x1,
        _y0 = from._y0,
        _y1 = from._y1,
        _bucket = from._bucket,
        _started = from._started,
        _x = from._x,
        _y = from._y,
        _w = from._w;

  final Path Function() newPath;

  /// Width of a segment from the mean of the values at its two ends.
  final double Function(double mean) widthOf;

  static const _quantum = 0.25;
  final List<_PathRun> done = [];
  Path? _open;
  double _bucket = double.nan;
  bool _started = false;
  double _x = 0, _y = 0, _w = 0;
  double _x0 = 0, _x1 = 0, _y0 = 0, _y1 = 0;

  void _close() {
    if (_open != null) {
      done.add(_PathRun(_open!, _bucket, Rect.fromLTRB(_x0, _y0, _x1, _y1)));
    }
    _open = null;
  }

  @override
  void add(double x, double y, double pressure, double w) {
    if (_started) {
      final width = widthOf((_w + w) / 2).clamp(0.4, 999.0);
      final bucket = (width / _quantum).round() * _quantum;
      if (bucket != _bucket) {
        _close();
        _open = newPath()..moveTo(_x, _y);
        _x0 = _x1 = _x;
        _y0 = _y1 = _y;
        _bucket = bucket;
      }
      _open!.lineTo(x, y);
      if (x < _x0) _x0 = x;
      if (x > _x1) _x1 = x;
      if (y < _y0) _y0 = y;
      if (y > _y1) _y1 = y;
    }
    _started = true;
    _x = x;
    _y = y;
    _w = w;
  }

  List<_PathRun> finish() {
    _close();
    return done;
  }
}

/// Runs of the stroke being drawn that new samples can no longer change, so
/// that a frame builds the last few samples and not the whole stroke again.
class _LiveRuns {
  _LiveRuns(this.tool, this.baseWidth, this.zoom, this.speedWidth, this.builders);

  final String tool;
  final double baseWidth, zoom;
  final bool speedWidth;
  final List<_RunBuilder> builders;

  /// A sample reaches at most this far back: 6 samples by the smoothing of
  /// whole-pixel input, 3 by that of the widths, 2 by the curve.
  static const tail = 24;

  /// The samples [builders] have taken in, to know this stroke again.
  final List<StrokePoint> taken = [];
  final List<double> values = [];

  bool fits(StrokeData s, List<double> v, double zoom) {
    if (tool != s.toolType ||
        baseWidth != s.baseWidth ||
        this.zoom != zoom ||
        speedWidth != CanvasRenderEngine._speedWidth ||
        s.points.length < taken.length + 2) {
      return false;
    }
    for (var i = 0; i < taken.length; i++) {
      if (!identical(taken[i], s.points[i]) || values[i] != v[i]) return false;
    }
    return true;
  }
}

class _StrokeCacheEntry {
  final int zoomBucket;
  final List<_PathRun> runs;
  const _StrokeCacheEntry(this.zoomBucket, this.runs);
}

typedef _Ribbon = ({int zoomBucket, Path path, Offset a, double ra, Offset b, double rb});

class _BrushLayer {
  final double alpha;
  final List<_PathRun> runs;
  const _BrushLayer(this.alpha, this.runs);
}

class _BrushCacheEntry {
  final int zoomBucket;
  final List<_BrushLayer> layers;
  const _BrushCacheEntry(this.zoomBucket, this.layers);
}

/// Lightweight struct for Catmull-Rom interpolated points with pre-computed width.
class _InterpolatedPoint {
  final double x, y, pressure, w;
  const _InterpolatedPoint(this.x, this.y, this.pressure, this.w);
}

/// LRU cache of the static-content `ui.Picture` keyed by page identity +
/// quantised zoom (and the asset-cache+selection state, since both can
/// affect the rendered output). Bounded so a notebook with hundreds of
/// pages doesn't pile up retained pictures across page flips.
///
/// Cache miss conditions (any one of these triggers a rebuild):
///   - Different `pageData` reference (page edited or different page)
///   - Different `imageCache` key/value identity set
///   - Zoom moved beyond the quantisation bucket — needed because
///     adaptive Catmull-Rom interpolates more densely at higher zoom,
///     and replaying a low-zoom picture at high zoom looks polygonal.
class _StaticPictureCache {
  // Must stay above the page-manager grid's 6-9 on-screen thumbnails, or one
  // screenful evicts every entry — including the canvas's own page. Preview
  // pictures are simplified (see simplifyForPreview), so slots are cheap.
  static const int _maxEntries = 16;
  // Was 0.1 → mouse-wheel zoom (which moves zoom by ~10% per tick) crossed a
  // bucket on every event and invalidated the Picture cache continuously.
  // 0.5 means strokes interpolated for zoom 1.0 are reused up to ~1.49 and
  // again for 1.5–1.99 etc. — a few buckets in the typical 0.3–5.0 range
  // instead of dozens. The Catmull-Rom segment density at record time is
  // sufficient that replaying within a 50 % zoom window stays visually
  // smooth.
  static const double _zoomQuantum = 0.5;

  final List<_StaticPictureEntry> _entries = [];

  ui.Picture? lookup({
    required PageData pageData,
    required double zoom,
    required int imageSig,
  }) {
    final zoomBucket = (zoom / _zoomQuantum).round();
    for (var i = _entries.length - 1; i >= 0; i--) {
      final e = _entries[i];
      if (identical(e.pageData, pageData) &&
          e.zoomBucket == zoomBucket &&
          e.imageSig == imageSig) {
        // Move to MRU end
        _entries.removeAt(i);
        _entries.add(e);
        return e.picture;
      }
    }
    return null;
  }

  void store({
    required PageData pageData,
    required double zoom,
    required int imageSig,
    required ui.Picture picture,
    bool infinite = false,
  }) {
    final zoomBucket = (zoom / _zoomQuantum).round();
    _entries.add(_StaticPictureEntry(
      pageData: pageData,
      zoomBucket: zoomBucket,
      imageSig: imageSig,
      infinite: infinite,
      picture: picture,
    ));
    while (_entries.length > _maxEntries) {
      // Dispose the LRU picture to release GPU/native memory.
      final evicted = _entries.removeAt(0);
      evicted.picture.dispose();
    }
  }

  /// Any recording of [pageData] as a plain page (not the infinite canvas), whatever zoom it was made at.
  ui.Picture? plainPage(PageData pageData) {
    for (var i = _entries.length - 1; i >= 0; i--) {
      final e = _entries[i];
      if (identical(e.pageData, pageData) && !e.infinite) {
        return e.picture;
      }
    }
    return null;
  }

  /// Drop every entry and dispose the underlying ui.Pictures. Called on
  /// notebook close so closed notebooks' PageData refs and Skia native
  /// buffers don't linger as zombie memory across notebook switches.
  void clearAll() {
    for (final e in _entries) {
      try { e.picture.dispose(); } catch (_) {}
    }
    _entries.clear();
  }

}

class _StaticPictureEntry {
  final PageData pageData;
  final int zoomBucket;
  final int imageSig;
  final bool infinite;
  final ui.Picture picture;

  _StaticPictureEntry({
    required this.pageData,
    required this.zoomBucket,
    required this.imageSig,
    required this.infinite,
    required this.picture,
  });
}


/// Which elements [_paintContent] draws: all, or the moving ones alone.
enum _Part { all, selection }

/// What a drag moves, recorded, and the page without it: kept while the page
/// and the moving elements stay the same.
class _MovingParts {
  static PageData? _page;
  static List<String> _sel = const [];
  static Set<String> _ids = const {};
  static PageData? _rest;
  static ui.Picture? _moving;
  static double _zoom = 0;

  static ({PageData rest, Set<String> ids, ui.Picture moving}) of(PageData page,
      double zoom, List<String> sel, ui.Picture Function(Set<String> ids) record) {
    if (!identical(page, _page) || !(identical(sel, _sel) || listEquals(sel, _sel))) {
      clear();
      _page = page;
      _ids = sel.toSet();
      _rest = page.copyWith(
          layers: page.layers.copyWith(content: [
        for (final e in page.layers.content)
          if (!_ids.contains(e.id)) e,
      ]));
    }
    _sel = sel;
    if (_moving == null || (zoom - _zoom).abs() >= 0.05) {
      _moving?.dispose();
      _moving = record(_ids);
      _zoom = zoom;
    }
    return (rest: _rest!, ids: _ids, moving: _moving!);
  }

  static void clear() {
    if (_page == null) return;
    _moving?.dispose();
    _moving = null;
    _page = _rest = null;
    _sel = const [];
    _ids = const {};
  }
}
