import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:abelnotes/features/canvas/data/pdf_tiles.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/features/canvas/data/math_rasterizer.dart';
import 'package:abelnotes/features/canvas/data/pdf_vector_canvas.dart';
import 'package:abelnotes/features/canvas/data/zoom_snapshot.dart';
import 'package:abelnotes/features/canvas/data/text_paragraph_factory.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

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

    // Infinite/scratch: fill the WHOLE visible viewport with the paper +
    // texture every frame (uncached, pan-dependent) so there is no page
    // edge to pan into — it reads as a truly boundless whiteboard. Drawn
    // before the cached content picture (which, in infinite mode, carries
    // no background of its own).
    if (infiniteCanvas) {
      _paintInfiniteBackground(canvas, size);
    }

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
    // (pageData identity, zoom-bucket, imageCache identity-set,
    // lassoSelection identity) and replay it. PictureRecorder builds
    // an opaque GPU command stream that drawPicture re-issues in
    // microseconds. Cache miss only happens when the page or zoom
    // changes meaningfully (zoom bucketed to 0.1 because the
    // adaptive-interpolation segment count is zoom-dependent —
    // recording at 1× and replaying at 4× would look polygonal).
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
    if (hasTransform || hasLiveEl) {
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
      // Idle / non-drag path: cache or rebuild the FULL static layers
      // (strokes + images + shapes + text in zIndex order) into the
      // Picture. Previously we split images out and painted them via
      // _paintImagesOnly AFTER the cached picture — that always put
      // images on top of strokes, ignoring zIndex (so a stroke drawn
      // ON a PDF page rendered UNDER it). Including images in the
      // cache restores correct layering. To avoid baking placeholders
      // when assets are still decoding, we DON'T cache while any
      // referenced image lacks bytes — once decoded, the next frame
      // builds the cache and subsequent frames replay it.
      final allImagesReady = _allImageAssetsDecoded();
      final imageSig = allImagesReady
          ? 0x1fffffff &
              (_pageImageSignature() + 0x9E3779B1 * (pdfTileVersion?.call() ?? 0))
          : 0;
      final cached = allImagesReady && !previewStrokes
          ? _staticPictureCache.lookup(
              pageData: pageData,
              zoom: zoom,
              lassoSelection: lassoSel,
              imageSig: imageSig,
            )
          : null;
      final snap = zoomSnapshot;
      final zoomingNow = snap != null &&
          !infiniteCanvas &&
          allImagesReady &&
          // Elsewhere a light page stays vector, so sharp, while it zooms.
          (kIsWeb || _pageWeight(pageData) >= _kLiveMinWeight) &&
          snap.track(zoom, pageData);
      if (zoomingNow && _paintZoomSnapshot(canvas, snap, cached, lassoSel, imageSig, selectedIdsSet, selDragOffset, selRotation, selScale, selCenter, baseScale)) {
        // snapshot drawn
      } else if (snap != null &&
          !infiniteCanvas &&
          allImagesReady &&
          _paintLiveBitmap(canvas, size, snap, cached, lassoSel, imageSig, selectedIdsSet, baseScale, centerOffsetX,
              centerOffsetY, (activeStrokeGetter?.call() ?? activeStroke)?.isNotEmpty == true)) {
        // bitmap of the finished page instead of re-stroking every path
      } else if (cached != null) {
        canvas.drawPicture(cached);
      } else {
        final recorder = ui.PictureRecorder();
        final pictureCanvas = Canvas(recorder);
        _paintStaticLayers(
          pictureCanvas,
          selectedIdsSet(),
          selDragOffset,
          selRotation,
          selScale,
          selCenter,
          hasTransform,
        );
        final pic = recorder.endRecording();
        canvas.drawPicture(pic);
        if (allImagesReady && !previewStrokes) {
          _staticPictureCache.store(
            pageData: pageData,
            zoom: zoom,
            lassoSelection: lassoSel,
            imageSig: imageSig,
            picture: pic,
            infinite: infiniteCanvas,
          );
        } else {
          // Discard immediately — re-record next frame so freshly
          // decoded images appear without waiting for an unrelated
          // pageData identity change.
          pic.dispose();
        }
      }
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
        color: activeColor ?? 0xFF000000,
        baseWidth: activeWidth ?? AppConfig.defaultStrokeWidth,
      ));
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
          _staticPictureCache.store(
              pageData: pageData,
              zoom: zoom,
              lassoSelection: lassoSel,
              imageSig: imageSig,
              picture: pic);
        }
        // Page plus the drop shadow; pixel density follows the screen, capped.
        region = Rect.fromLTWH(-4, -4, pageData.width + 14, pageData.height + 14);
        final want = zoom * baseScale * devicePixelRatio;
        final px = min(want, _kSnapshotMaxPx / max(region.width, region.height));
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

  static const double _kSnapshotMaxPx = 2048;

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
    final heavy = _pageWeight(pageData) >= _kLiveMinWeight;
    if (snap.liveTiles.isEmpty && !heavy) return false;
    final dpr = devicePixelRatio;
    final s = zoom * baseScale;
    final k = s * dpr; // device px per page unit
    // Page plus its drop shadow, as in the zoom snapshot.
    final region =
        Rect.fromLTWH(-4, -4, pageData.width + 14, pageData.height + 14);
    final pw = (region.width * k).ceil(), ph = (region.height * k).ceil();
    final cols = (pw / _kTile).ceil(), rows = (ph / _kTile).ceil();
    if (cols <= 0 || rows <= 0 || cols >= _kTileStride || rows >= _kTileStride) {
      return false;
    }
    final tx = panOffset.dx + cx * zoom, ty = panOffset.dy + cy * zoom;
    // Whole device pixels, so neighbouring tiles meet without seams.
    final ox = ((tx + region.left * s) * dpr).roundToDouble();
    final oy = ((ty + region.top * s) * dpr).roundToDouble();
    final c0 = max(0, (-ox / _kTile).floor());
    final c1 = min(cols - 1, ((size.width * dpr - ox) / _kTile).ceil() - 1);
    final r0 = max(0, (-oy / _kTile).floor());
    final r1 = min(rows - 1, ((size.height * dpr - oy) / _kTile).ceil() - 1);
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
      if (overlay == null) snap.clearLive();
    }
    var missing = [
      for (var r = r0; r <= r1; r++)
        for (var c = c0; c <= c1; c++)
          if (!snap.liveTiles.containsKey(r * _kTileStride + c))
            r * _kTileStride + c,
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
      final c = id % _kTileStride, r = id ~/ _kTileStride;
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec)
        ..translate(-c * _kTile.toDouble(), -r * _kTile.toDouble())
        ..scale(k)
        ..translate(-region.left, -region.top);
      paint(canvas);
      final pic = rec.endRecording();
      try {
        return pic.toImageSync(
            min(_kTile, pw - c * _kTile), min(_kTile, ph - r * _kTile));
      } finally {
        pic.dispose();
      }
    }

    try {
      // Merge pending strokes first: every tile must show the same page state.
      if (overlay != null &&
          overlay.isNotEmpty &&
          (overlay.length > _kLiveOverlayMax ||
              (!penDown && snap.bakeDue) ||
              missing.isNotEmpty)) {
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
              ..translate((id % _kTileStride) * _kTile.toDouble(),
                  (id ~/ _kTileStride) * _kTile.toDouble())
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
          _staticPictureCache.store(
              pageData: pageData,
              zoom: zoom,
              lassoSelection: lassoSel,
              imageSig: imageSig,
              picture: pic);
        }
        final whole = pic;
        // Shown by a pan: a few a frame, over the zoom bitmap until they are in.
        if (missing.length > _kTilesPerFrame &&
            snap.liveTiles.isNotEmpty &&
            snap.lookup(pageData, _StaticPictureCache._lassoKey(lassoSel), imageSig) != null) {
          missing = missing.sublist(0, _kTilesPerFrame);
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
    } catch (_) {
      snap.markBroken();
      snap.clearLive();
      return false;
    }
    if (snap.liveTiles.length > _kMaxTiles) {
      snap.liveTiles.removeWhere((id, img) {
        final c = id % _kTileStride, r = id ~/ _kTileStride;
        final keep = c >= c0 && c <= c1 && r >= r0 && r <= r1;
        if (!keep) img.dispose();
        return !keep;
      });
    }
    final shown = overlay ?? const <StrokeElement>[];
    if (penDown) {
      snap.cancelBake();
    } else if (shown.isNotEmpty) {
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
        final img = snap.liveTiles[r * _kTileStride + c];
        if (img != null) {
          canvas.drawImage(
              img, Offset(ox + c * _kTile, oy + r * _kTile), paint);
        }
      }
    }
    canvas.restore();
    for (final e in shown) {
      _paintStroke(canvas, e.data);
    }
    return true;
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
    final ca = max(0, ((x0 - pad - region.left) * k / _kTile).floor());
    final cb = min(cols - 1, ((x1 + pad - region.left) * k / _kTile).floor());
    final ra = max(0, ((y0 - pad - region.top) * k / _kTile).floor());
    final rb = min(rows - 1, ((y1 + pad - region.top) * k / _kTile).floor());
    for (var r = ra; r <= rb; r++) {
      for (var c = ca; c <= cb; c++) {
        yield r * _kTileStride + c;
      }
    }
  }

  static const int _kTile = 512;
  static const int _kTileStride = 4096;
  // About two screens of tiles; off-screen ones go first.
  static const int _kMaxTiles = 48;
  static const int _kTilesPerFrame = 1;
  static const int _kLiveOverlayMax = 8;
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
  /// and replayed by subsequent paint calls — see [_staticPictureCache].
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
    // 0. Page shadow — three flat offset rects of decreasing alpha.
    // Replaces a `MaskFilter.blur(sigma:8)` Gaussian which Skia
    // re-rasterises every layer invalidation (60 Hz during eraser =
    // ~525 k pixel × kernel ops/frame). Three flat fills look almost
    // identical at normal zoom but cost ~100× less per frame.
    // Skipped in infinite/scratch mode — an edgeless whiteboard has no
    // sheet to cast a shadow or draw a border around. E-ink: border only.
    if (!infiniteCanvas && !_einkContrast) {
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

    // 3. Content elements (cached sort to avoid O(n log n) per frame)
    final sortedContent = _getSortedContent(pageData.layers.content);

    for (final element in sortedContent) {
      // Written by a newer build: kept on save, never painted.
      if (element is UnknownElement) continue;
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

  void _paintPageBorder(Canvas canvas) {
    final borderPaint = Paint()
      ..color = _line(0xFFD0D0D0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRect(Rect.fromLTWH(0, 0, pageData.width, pageData.height), borderPaint);
  }

  /// A paper line's colour; darker grey on an e-ink screen (not in exports).
  Color _line(int argb) =>
      _onScreen && _einkContrast ? einkLineColor(Color(argb)) : Color(argb);

  /// Opaque grey at 60 % of the colour's luma: light greys vanish on e-ink.
  static Color einkLineColor(Color c) {
    final luma = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
    final v = (luma * 0.6 * 255).round().clamp(0, 255);
    return Color.fromARGB(255, v, v, v);
  }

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
    final bg = pageData.layers.background;
    if (zoom <= 0) return;
    // Transform in infinite mode is: screen = panOffset + P * zoom
    // (baseScale 1, no centering). Invert the four screen corners to get
    // the visible page-space rectangle.
    final visible = Rect.fromLTRB(
      -panOffset.dx / zoom,
      -panOffset.dy / zoom,
      (size.width - panOffset.dx) / zoom,
      (size.height - panOffset.dy) / zoom,
    );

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

  void _paintGridBackground(Canvas canvas, double spacing, Paint paint) {
    for (final y in _centredMarks(pageData.height, spacing)) {
      canvas.drawLine(Offset(0, y), Offset(pageData.width, y), paint);
    }
    for (final x in _centredMarks(pageData.width, spacing)) {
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
    final xs = _centredMarks(pageData.width, spacing);
    final offsets = <Offset>[
      for (final y in _centredMarks(pageData.height, spacing))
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

  /// Fill a variable-width ribbon along the given interpolated points.
  /// Extracted from the fountain-pen code so the calligraphy branch can
  /// share the same crisp-edge polygon fill.
  void _paintVariableWidthRibbon(
      Canvas canvas, List<_InterpolatedPoint> interp, Color fillColor) {
    final count = interp.length;
    if (count < 2) return;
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
    final paint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(path, paint);
    canvas.drawCircle(Offset(interp.first.x, interp.first.y), hw0, paint);
    final lastHw = (interp.last.w * 0.5).clamp(0.2, 999.0);
    canvas.drawCircle(Offset(interp.last.x, interp.last.y), lastHw, paint);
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

  /// Highlighter ink: the 35% tint premixed on white, drawn with darken so
  /// crossing strokes of one colour read as a single mark (#37).
  static Color highlighterInk(Color c) =>
      Color.alphaBlend(c.withValues(alpha: 0.35), const Color(0xFFFFFFFF));

  void _paintStroke(Canvas canvas, StrokeData stroke) {
    if (stroke.points.isEmpty) return;
    // Single-point stroke = Apple Pencil quick tap. Render as a filled
    // circle proportional to baseWidth so dots actually appear (the old
    // `< 2` early-return silently dropped them).
    if (stroke.points.length == 1) {
      final p = stroke.points.first;
      final color = Color(stroke.color);
      final paint = Paint()
        ..color = stroke.isHighlighter
            ? highlighterInk(color)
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
      // Highlighter: flat width, see [highlighterInk].
      final paint = Paint()
        ..color = highlighterInk(color)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = stroke.baseWidth
        ..blendMode = BlendMode.darken
        ..isAntiAlias = true;
      final path = _newPath()..moveTo(stroke.points[0].x, stroke.points[0].y);
      for (int i = 1; i < stroke.points.length; i++) {
        path.lineTo(stroke.points[i].x, stroke.points[i].y);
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
      final cached = pathFactory == null ? _strokePathCache[stroke] : null;
      if (cached != null && cached.zoomBucket == zoomBucketKey) {
        for (final run in cached.runs) {
          paint.strokeWidth = run.width;
          canvas.drawPath(run.path, paint);
        }
        return;
      }
      final interpolated = _catmullRomInterpolate(stroke.points, zoom);
      final runs = _bucketSegmentsToPaths(
          interpolated,
          (p0, p1) => stroke.baseWidth *
              ballpointWidthFactor((p0.pressure + p1.pressure) / 2));
      if (pathFactory == null) _strokePathCache[stroke] = _StrokeCacheEntry(zoomBucketKey, runs);
      for (final run in runs) {
        paint.strokeWidth = run.width;
        canvas.drawPath(run.path, paint);
      }
      return;
    }

    // Brush: wide, soft edges via multiple overlapping strokes
    if (stroke.toolType == 'brush') {
      final zoomBucketKey = (zoom / 0.5).round();
      final cached = pathFactory == null ? _brushPathCache[stroke] : null;
      if (cached != null && cached.zoomBucket == zoomBucketKey) {
        for (final layer in cached.layers) {
          final paint = Paint()
            ..color = color.withValues(alpha: layer.alpha)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true;
          for (final run in layer.runs) {
            paint.strokeWidth = run.width;
            canvas.drawPath(run.path, paint);
          }
        }
        return;
      }
      final interpolated = _catmullRomInterpolate(stroke.points, zoom);
      final layers = <_BrushLayer>[];
      for (int layer = 0; layer < 3; layer++) {
        final alpha = (stroke.opacity * (0.3 - layer * 0.08)).clamp(0.05, 1.0);
        final widthMul = 1.0 + layer * 0.6;
        final runs = _bucketSegmentsToPaths(
            interpolated,
            (p0, p1) => stroke.baseWidth *
                widthMul *
                (0.2 + ((p0.pressure + p1.pressure) / 2) * 0.8));
        layers.add(_BrushLayer(alpha, runs));
        final paint = Paint()
          ..color = color.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true;
        for (final run in runs) {
          paint.strokeWidth = run.width;
          canvas.drawPath(run.path, paint);
        }
      }
      if (pathFactory == null) _brushPathCache[stroke] = _BrushCacheEntry(zoomBucketKey, layers);
      return;
    }

    // ── Calligraphy brush (variable-width, velocity + angle driven) ──
    // Like a dip-pen nib: thick when moving slowly OR along the nib axis
    // (NE→SW by convention), thin on fast movement orthogonal to the nib.
    // Renders as a filled polygon between the two offset edges (same
    // technique as fountain pen below) so edges stay crisp at any zoom.
    if (stroke.toolType == 'calligraphy') {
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
      _paintVariableWidthRibbon(canvas, interp, color.withValues(alpha: stroke.opacity));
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
    final cachedRuns = pathFactory == null ? _strokePathCache[stroke] : null;
    if (cachedRuns != null && cachedRuns.zoomBucket == zoomBucketKey) {
      final paint = Paint()
        ..color = color.withValues(alpha: stroke.opacity)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      for (final run in cachedRuns.runs) {
        paint.strokeWidth = run.width;
        canvas.drawPath(run.path, paint);
      }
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
          _speedWidth ? 1.0 - (excessV / 4000.0) * 0.15 : 1.0;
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

    final interpolated = _catmullRomAdaptiveWithWidth(stroke.points, rawWidths, zoom);
    if (interpolated.length < 2) return;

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

    final count = interpolated.length;
    if (count < 2) return;
    // 0.25 px (was 0.5): on a default 2-3 px pen the 0.5 px buckets were
    // only 3-4 discrete widths across a whole letter — the user saw the
    // steps ("più spessa e meno spessa, non smoothato"). Halving the
    // quantum doubles the bucket count (typ. 6-8 drawPath per stroke,
    // still ~250× fewer commands than per-segment drawLine) and brings
    // the steps under the round-cap blend threshold.
    const widthQuantum = 0.25;
    final runs = <_PathRun>[];
    Path? currentPath;
    double currentBucket = double.nan;
    for (int i = 0; i < count - 1; i++) {
      final p0 = interpolated[i];
      final p1 = interpolated[i + 1];
      final w = ((p0.w + p1.w) * 0.5).clamp(0.4, 999.0);
      final bucket = (w / widthQuantum).round() * widthQuantum;
      if (bucket != currentBucket) {
        if (currentPath != null) {
          runs.add(_PathRun(currentPath, currentBucket));
        }
        currentPath = _newPath()..moveTo(p0.x, p0.y);
        currentBucket = bucket;
      }
      currentPath!.lineTo(p1.x, p1.y);
    }
    if (currentPath != null) {
      runs.add(_PathRun(currentPath, currentBucket));
    }
    if (pathFactory == null) _strokePathCache[stroke] = _StrokeCacheEntry(zoomBucketKey, runs);
    for (final run in runs) {
      paint.strokeWidth = run.width;
      canvas.drawPath(run.path, paint);
    }
  }

  /// Build a list of (Path, width) bucketed runs from a sequence of
  /// `StrokePoint`s + a width function. Returns runs the caller can
  /// either draw directly or stash in [_strokePathCache] for reuse.
  List<_PathRun> _bucketSegmentsToPaths(
    List<StrokePoint> pts,
    double Function(StrokePoint p0, StrokePoint p1) widthFn,
  ) {
    final n = pts.length;
    final runs = <_PathRun>[];
    if (n < 2) return runs;
    const widthQuantum = 0.25; // see pen branch — 0.5 showed visible steps
    Path? currentPath;
    double currentBucket = double.nan;
    for (int i = 0; i < n - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final w = widthFn(p0, p1).clamp(0.4, 999.0);
      final bucket = (w / widthQuantum).round() * widthQuantum;
      if (bucket != currentBucket) {
        if (currentPath != null) {
          runs.add(_PathRun(currentPath, currentBucket));
        }
        currentPath = _newPath()..moveTo(p0.x, p0.y);
        currentBucket = bucket;
      }
      currentPath!.lineTo(p1.x, p1.y);
    }
    if (currentPath != null) {
      runs.add(_PathRun(currentPath, currentBucket));
    }
    return runs;
  }

  List<StrokePoint> _catmullRomInterpolate(List<StrokePoint> points, double zoom) {
    if (points.length < 4) return points;
    final result = <StrokePoint>[];

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = i > 0 ? points[i - 1] : points[i];
      final p1 = points[i];
      final p2 = points[i + 1];
      final p3 = i + 2 < points.length ? points[i + 2] : points[i + 1];

      final dx = p2.x - p1.x;
      final dy = p2.y - p1.y;
      final dist = sqrt(dx * dx + dy * dy);
      // Proportional to screen-space distance: ~1 segment per 3 screen pixels
      final segments = max(2, min(24, (dist * zoom / 3.0).ceil()));

      for (int j = 0; j < segments; j++) {
        final t = j / segments;
        final t2 = t * t;
        final t3 = t2 * t;

        final x = 0.5 * ((2 * p1.x) + (-p0.x + p2.x) * t + (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2 + (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3);
        final y = 0.5 * ((2 * p1.y) + (-p0.y + p2.y) * t + (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2 + (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3);
        final pressure = p1.pressure + (p2.pressure - p1.pressure) * t;

        result.add(StrokePoint(x: x, y: y, pressure: pressure));
      }
    }
    result.add(points.last);
    return result;
  }

  /// Adaptive Catmull-Rom interpolation that carries pre-computed stroke width.
  /// Segments proportional to screen-space distance for smooth rendering at any zoom.
  List<_InterpolatedPoint> _catmullRomAdaptiveWithWidth(
      List<StrokePoint> points, List<double> widths, double zoom) {
    if (points.length < 4) {
      return List.generate(points.length, (i) =>
          _InterpolatedPoint(points[i].x, points[i].y, points[i].pressure, widths[i]));
    }
    final result = <_InterpolatedPoint>[];

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = i > 0 ? points[i - 1] : points[i];
      final p1 = points[i];
      final p2 = points[i + 1];
      final p3 = i + 2 < points.length ? points[i + 2] : points[i + 1];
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

        result.add(_InterpolatedPoint(x, y, pressure, w));
      }
    }
    result.add(_InterpolatedPoint(
        points.last.x, points.last.y, points.last.pressure, widths.last));
    return result;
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
          ? highlighterInk(Color(shape.strokeColor))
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
    final points = _smoothLasso(raw);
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
    if (_einkContrast) {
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
    final hasAsync = _hasImageCache[pageData];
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
    _hasImageCache[pageData] ??= sawAny;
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
    if (_hasImageCache[pageData] == false) return 0;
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
  }

  /// Web fallback fonts arrive after the first paint: drop pages recorded with
  /// missing glyphs so the next painter redraws them.
  static void fontsChanged() {
    _widthStyleCounter++;
    _staticPictureCache.clearAll();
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

  /// Cached "does this page have any image element?" answer. Page
  /// mutations produce new PageData refs so the cache lifetime is
  /// naturally bounded; missing entries lazy-fill on first read.
  static final Expando<bool> _hasImageCache = Expando();
}

class _PathRun {
  final Path path;
  final double width;
  const _PathRun(this.path, this.width);
}

class _StrokeCacheEntry {
  final int zoomBucket;
  final List<_PathRun> runs;
  const _StrokeCacheEntry(this.zoomBucket, this.runs);
}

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
///   - Different lasso-selection (which IDs are highlighted shifts the
///     drawing because selected ids may be transformed)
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
    required LassoSelection? lassoSelection,
    required int imageSig,
  }) {
    final zoomBucket = (zoom / _zoomQuantum).round();
    final lassoKey = _lassoKey(lassoSelection);
    for (var i = _entries.length - 1; i >= 0; i--) {
      final e = _entries[i];
      if (identical(e.pageData, pageData) &&
          e.zoomBucket == zoomBucket &&
          e.lassoKey == lassoKey &&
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
    required LassoSelection? lassoSelection,
    required int imageSig,
    required ui.Picture picture,
    bool infinite = false,
  }) {
    final zoomBucket = (zoom / _zoomQuantum).round();
    final lassoKey = _lassoKey(lassoSelection);
    _entries.add(_StaticPictureEntry(
      pageData: pageData,
      zoomBucket: zoomBucket,
      lassoKey: lassoKey,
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

  /// Any recording of [pageData] as a plain page (no selection, not the
  /// infinite canvas), whatever zoom it was made at.
  ui.Picture? plainPage(PageData pageData) {
    for (var i = _entries.length - 1; i >= 0; i--) {
      final e = _entries[i];
      if (identical(e.pageData, pageData) && e.lassoKey.isEmpty && !e.infinite) {
        return e.picture;
      }
    }
    return null;
  }

  /// Memoised cache-key per LassoSelection identity. Without this the
  /// O(N) toList+sort+join ran on every paint, even on cache HITS where
  /// the selection hadn't actually changed.
  static final Expando<String> _lassoKeyExpando = Expando();

  static String _lassoKey(LassoSelection? sel) {
    if (sel == null) return '';
    final cached = _lassoKeyExpando[sel];
    if (cached != null) return cached;
    final ids = sel.selectedIds.toList()..sort();
    final key = ids.join(',');
    _lassoKeyExpando[sel] = key;
    return key;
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
  final String lassoKey;
  final int imageSig;
  final bool infinite;
  final ui.Picture picture;

  _StaticPictureEntry({
    required this.pageData,
    required this.zoomBucket,
    required this.lassoKey,
    required this.imageSig,
    required this.infinite,
    required this.picture,
  });
}
