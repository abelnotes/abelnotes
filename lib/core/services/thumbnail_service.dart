import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:abelnotes/core/platform/io.dart';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute, kIsWeb, visibleForTesting;
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:abelnotes/core/platform/app_dirs.dart';
import 'package:abelnotes/core/platform/png_encode.dart';

import 'dart:typed_data';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/core/render/element_geometry.dart' show strokeBox;
import 'package:abelnotes/core/render/render_engine.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/named_folder.dart';

/// Caches small PNG previews of notebook pages on disk.
///
/// Thumbnails are stored under:
///   HandWriter/thumbnails/<notebookId>.png
///
/// Rendering runs on the main isolate via [ui.PictureRecorder] — it is cheap
/// for vector content and is fire-and-forget (failures degrade to gradient
/// placeholder in the library UI).
class ThumbnailService {
  /// Physical pixel size of stored thumbnails.
  static const int thumbWidth = 360;
  static const int thumbHeight = 504; // 5:7 aspect matches A4 portrait

  late String _thumbsDir;

  /// Page (and decoded-image count) behind each notebook's current PNG, so an
  /// unchanged cover is not rendered and encoded again after every save.
  final Map<String, (PageData, int)> _rendered = {};
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    final appDir = await getApplicationDocumentsDirectory();
    _thumbsDir = p.join(appDir.path, AppConfig.appDirName, AppConfig.thumbnailsDir);
    await Directory(_thumbsDir).create(recursive: true);
    _initialized = true;
  }

  String thumbnailPath(String notebookId) =>
      p.join(_thumbsDir, '$notebookId.png');

  Future<bool> hasThumbnail(String notebookId) async {
    if (!_initialized) await init();
    return File(thumbnailPath(notebookId)).exists();
  }

  /// Renders [page] offscreen and writes the PNG to disk.
  /// Returns the written path, or null on failure.
  ///
  /// [imageCache] and [assetBytes]: the canvas render engine looks up image
  /// elements by their `assetPath` inside `imageCache`.  If the caller's
  /// cache doesn't contain a needed image (library-screen lazy-render
  /// path, or thumbnails rendered before the canvas decoded its assets),
  /// we fall back to decoding the raw bytes from [assetBytes] on the fly.
  /// Without this fallback the PNG shows a blank rectangle where every
  /// image element would appear (the "thumbnail immagini blank" bug).
  Future<String?> renderAndCache(
    String notebookId,
    PageData page, {
    Map<String, ui.Image> imageCache = const {},
    Map<String, Uint8List> assetBytes = const {},
    Future<void> Function()? pause,
  }) async {
    if (!_initialized) await init();
    final last = _rendered[notebookId];
    if (last != null && identical(last.$1, page) && last.$2 == imageCache.length) {
      return thumbnailPath(notebookId);
    }
    // Sketch tiles are landscape; notebook pages keep the A4 shape.
    final sketch = page.width >= AppConfig.scratchPageSize;
    final png = await renderPng(page,
        imageCache: imageCache,
        assetBytes: assetBytes,
        pause: pause,
        width: sketch ? thumbHeight : thumbWidth,
        height: sketch ? thumbWidth : thumbHeight);
    if (png == null) return null;
    try {
      final file = File(thumbnailPath(notebookId));
      await file.sealBytes(png, flush: true);
      _rendered[notebookId] = (page, imageCache.length);
      return file.path;
    } catch (e) {
      debugPrint('[ThumbnailService] Write failed for $notebookId: $e');
      return null;
    }
  }

  Future<void> _sketchQueue = Future.value();
  final Map<String, Future<bool>> _sketchJobs = {};
  final Set<String> _sketchFailed = {};

  /// Renders the sketch thumbnail of [notebookId] from its loose store at
  /// [storeDir], for a tile whose thumbnail is missing or the old portrait one.
  /// One at a time; a notebook that fails is not tried again this session.
  Future<bool> renderSketchFromStore(String notebookId, String storeDir) {
    if (_sketchFailed.contains(notebookId)) return Future.value(false);
    return _sketchJobs[notebookId] ??= () async {
      final turn = _sketchQueue;
      final done = Completer<void>();
      _sketchQueue = done.future;
      try {
        await turn;
        final ok = await _renderSketchFromStore(notebookId, storeDir);
        if (!ok) _sketchFailed.add(notebookId);
        // Breathing room so a library full of sketches never janks scrolling.
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return ok;
      } catch (e) {
        _sketchFailed.add(notebookId);
        return false;
      } finally {
        _sketchJobs.remove(notebookId);
        done.complete();
      }
    }();
  }

  Future<bool> _renderSketchFromStore(String id, String dir) async {
    try {
      final doc = DocumentStructure.fromJson(jsonDecode(await File(
                  p.join(dir, AppConfig.documentFile))
              .openString())
          as Map<String, dynamic>);
      if (doc.pages.isEmpty) return false;
      final bytes = await File(
              p.join(dir, AppConfig.pagesDir, doc.pages.first.fileName))
          .openBytes();
      final page = await compute(decodePageBytes, bytes);
      if (page.width < AppConfig.scratchPageSize) return false;
      final assets = <String, Uint8List>{};
      for (final ref in {
        ...page.assetReferences,
        for (final el in page.layers.content)
          if (el is ImageElement && el.data.assetPath.isNotEmpty)
            el.data.assetPath,
      }) {
        final f = NamedFolder(p.join(dir, AppConfig.assetsDir)).file(ref);
        if (await f.exists()) assets[ref] = await f.openBytes();
      }
      return await renderAndCache(id, page, assetBytes: assets) != null;
    } catch (e) {
      debugPrint('[ThumbnailService] Sketch render failed for $id: $e');
      return false;
    }
  }

  /// The part of a sketch its tile shows: the tile's [aspect], at most
  /// [maxWidth] units wide so handwriting stays recognisable, anchored at the
  /// top-left of the content (where writing starts); small content is
  /// centred whole.
  static Rect sketchFrame(Rect content, double aspect,
      {double maxWidth = 900}) {
    final c = content.inflate(30);
    final w = math.min(math.max(c.width, c.height * aspect), maxWidth);
    final h = w / aspect;
    final left = c.width <= w ? c.center.dx - w / 2 : c.left;
    final top = c.height <= h ? c.center.dy - h / 2 : c.top;
    return Rect.fromLTWH(left, top, w, h);
  }

  /// Bounds of everything drawn on [page], or null when it is empty.
  static Rect? contentBounds(PageData page) {
    Rect? acc;
    void add(Rect r) => acc = acc == null ? r : acc!.expandToInclude(r);
    for (final el in page.layers.content) {
      el.map(
        unknown: (_) {},
        stroke: (s) {
          final box = strokeBox(s.data);
          if (box != null) add(box.inflate(s.data.baseWidth));
        },
        shape: (s) => add(Rect.fromPoints(
            Offset(s.data.x1, s.data.y1), Offset(s.data.x2, s.data.y2))),
        text: (t) => add(
            Rect.fromLTWH(t.data.x, t.data.y, t.data.width, t.data.height)),
        math: (m) => add(
            Rect.fromLTWH(m.data.x, m.data.y, m.data.width, m.data.height)),
        image: (i) => add(
            Rect.fromLTWH(i.data.x, i.data.y, i.data.width, i.data.height)),
      );
    }
    return acc;
  }

  /// Renders [page] to PNG bytes at [width] x [height] pixels, or null on
  /// failure. Image elements fall back to decoding [assetBytes].
  /// On the web [pause] is awaited between one strip and the next.
  Future<Uint8List?> renderPng(
    PageData page, {
    Map<String, ui.Image> imageCache = const {},
    Map<String, Uint8List> assetBytes = const {},
    int width = thumbWidth,
    int height = thumbHeight,
    Future<void> Function()? pause,
  }) async {
    try {
      final recorded = kIsWeb ? null : CanvasRenderEngine.recordedPage(page);
      // ── Collect asset paths referenced by the page's image elements ──
      final neededAssets = <String>{};
      for (final el in recorded != null ? const <ContentElement>[] : page.layers.content) {
        el.map(unknown: (_) {},
          stroke: (_) {},
          text: (_) {},
          shape: (_) {},
          math: (_) {},
          image: (img) {
            final path = img.data.assetPath;
            if (path.isNotEmpty) neededAssets.add(path);
          },
        );
      }

      // ── Decode any needed assets that aren't in the provided cache ──
      final combinedCache = Map<String, ui.Image>.from(imageCache);
      for (final ref in neededAssets) {
        if (combinedCache.containsKey(ref)) continue;
        final bytes = assetBytes[ref];
        if (bytes == null) continue;
        try {
          // No picture on a thumbnail is wider than the thumbnail.
          final side = math.max(width, height);
          final codec = await ui.instantiateImageCodecWithSize(
              await ui.ImmutableBuffer.fromUint8List(bytes),
              getTargetSize: (w, h) => math.max(w, h) <= side
                  ? ui.TargetImageSize(width: w, height: h)
                  : (w >= h
                      ? ui.TargetImageSize(width: side)
                      : ui.TargetImageSize(height: side)));
          final frame = await codec.getNextFrame();
          combinedCache[ref] = frame.image;
          codec.dispose();
        } catch (e) {
          debugPrint('[ThumbnailService] Decode failed for asset $ref: $e');
        }
      }

      Uint8List? png;
      if (kIsWeb) {
        final rgba = await rgbaInStrips(
            CanvasRenderEngine(
                pageData: page,
                imageCache: combinedCache),
            width, height, pause: pause);
        png = await encodePngInBrowser(rgba, width, height);
      }
      png ??= await _renderWhole(page, recorded, combinedCache, width, height);
      // Dispose any images we decoded ourselves (not the caller's).
      for (final ref in neededAssets) {
        if (!imageCache.containsKey(ref) && combinedCache.containsKey(ref)) {
          combinedCache[ref]!.dispose();
        }
      }
      return png;
    } catch (e) {
      debugPrint('[ThumbnailService] Render failed: $e');
      return null;
    }
  }

  static Future<Uint8List?> _renderWhole(PageData page, ui.Picture? recorded,
      Map<String, ui.Image> combinedCache, int width, int height) async {
    final recorder = ui.PictureRecorder();
    final size = Size(width.toDouble(), height.toDouble());
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size.width, size.height));

    // Clear to white — thumbnails never show app chrome behind.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    // A sketch is a 6000-unit sheet: framing all of it shrinks the ink to
    // a dot, so frame the start of what is drawn instead.
    final content = page.width >= AppConfig.scratchPageSize
        ? contentBounds(page)
        : null;
    final crop =
        content == null ? null : sketchFrame(content, width / height);
    if (crop != null) {
      final fit = math.min(width / crop.width, height / crop.height);
      canvas
        ..save()
        ..translate((width - crop.width * fit) / 2 - crop.left * fit,
            (height - crop.height * fit) / 2 - crop.top * fit)
        ..scale(fit);
      if (recorded != null) {
        canvas.drawPicture(recorded);
      } else {
        CanvasRenderEngine(pageData: page, imageCache: combinedCache)
            .paintPage(canvas, Size(page.width, page.height), 1, Offset.zero);
      }
      canvas.restore();
    } else if (recorded != null) {
      // Same placement as the engine's fit-to-size paint at zoom 1.
      final fit = math.min(width / page.width, height / page.height);
      canvas
        ..save()
        ..translate((width - page.width * fit) / 2,
            (height - page.height * fit) / 2)
        ..scale(fit)
        ..drawPicture(recorded)
        ..restore();
    } else {
      CanvasRenderEngine(
        pageData: page,
        imageCache: combinedCache,
      ).paint(canvas, size);
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(width, height);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    img.dispose();
    return data?.buffer.asUint8List();
  }

  /// How [page] sits in a thumbnail: [scale] pixels per unit from [at]. A
  /// sketch is a 6000-unit sheet: framing all of it shrinks the ink to a dot,
  /// so the start of what is drawn is framed instead.
  static ({double scale, Offset at}) _placed(PageData page, int width, int height) {
    final content =
        page.width >= AppConfig.scratchPageSize ? contentBounds(page) : null;
    final r = content == null
        ? Rect.fromLTWH(0, 0, page.width, page.height)
        : sketchFrame(content, width / height);
    final fit = math.min(width / r.width, height / r.height);
    return (
      scale: fit,
      at: Offset((width - r.width * fit) / 2 - r.left * fit,
          (height - r.height * fit) / 2 - r.top * fit),
    );
  }

  /// The thumbnail's pixels, a strip at a time: on the web a dense page in one
  /// go holds the only thread for 100 ms and more.
  @visibleForTesting
  static Future<Uint8List> rgbaInStrips(CanvasRenderEngine engine, int width, int height,
      {Future<void> Function()? pause, int strip = 56}) async {
    final (:scale, :at) = _placed(engine.pageData, width, height);
    final out = Uint8List(width * height * 4);
    // Dense parts take thinner strips, to stay within a frame.
    var rows = math.min(8, strip);
    final spent = Stopwatch();
    for (var y = 0, h = 0; y < height; y += h) {
      if (y > 0) {
        final ms = spent.elapsedMilliseconds;
        if (ms > 7) rows = math.max(4, rows ~/ 2);
        if (ms < 3) rows = math.min(strip, rows * 2);
        await (pause?.call() ?? Future<void>.delayed(Duration.zero));
      }
      spent
        ..reset()
        ..start();
      h = math.min(rows, height - y);
      final px = Rect.fromLTWH(0, y.toDouble(), width.toDouble(), h.toDouble());
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec)
        ..clipRect(Offset.zero & px.size)
        ..drawColor(const Color(0xFFFFFFFF), BlendMode.src)
        ..translate(at.dx, at.dy - y)
        ..scale(scale);
      engine.paintArea(canvas,
          Rect.fromLTRB((px.left - at.dx) / scale, (px.top - at.dy) / scale,
              (px.right - at.dx) / scale, (px.bottom - at.dy) / scale),
          scale,
          sheet: engine.pageData.width < AppConfig.scratchPageSize);
      final part = rec.endRecording();
      final img = part.toImageSync(width, h);
      part.dispose();
      final data = await img.toByteData();
      img.dispose();
      out.setRange(y * width * 4, (y + h) * width * 4, data!.buffer.asUint8List());
    }
    return out;
  }

  Future<void> deleteThumbnail(String notebookId) async {
    if (!_initialized) await init();
    _rendered.remove(notebookId);
    final file = File(thumbnailPath(notebookId));
    if (await file.exists()) {
      try { await file.delete(); } catch (_) {}
    }
  }

  Future<void> clearAll() async {
    if (!_initialized) await init();
    _rendered.clear();
    final dir = Directory(_thumbsDir);
    if (!await dir.exists()) return;
    await for (final entry in dir.list()) {
      try { await entry.delete(recursive: true); } catch (_) {}
    }
  }
}
