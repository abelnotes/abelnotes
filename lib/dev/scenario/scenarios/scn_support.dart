// Helpers shared by the scenarios: the provider-level half of the card-tap
// open path, page-residency waits, synthetic pen strokes, percentiles.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/canvas/store_open.dart';
import 'package:abelnotes/features/canvas/presentation/editor/canvas_paint_layer.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';

/// Loads and opens a notebook on the canvas the way the library card does
/// (loose store first, legacy file as fallback), minus the UI parts.
Future<void> scnOpenOnCanvas(ProviderContainer c, NotebookEntry entry) async {
  final canvas = c.read(canvasProvider.notifier);
  final fs = c.read(fileServiceProvider);
  final sync = c.read(syncServiceProvider)!;
  final id = entry.metadata.id;
  // Page residency: the card opens only the pages around the start.
  if (CanvasNotifier.pageResidency &&
      await fs.ensureLooseStore(id) &&
      await openStoreWindowed(canvas, sync, fs, id,
          remotePath: entry.remotePath,
          timing: (phase, ms) => print('[SCNT] $phase $ms'))) {
    return;
  }
  var data = await sync.loadLooseStoreFromDisk(fs.notebookStoreDir(id));
  if (data == null || (data.pages.isEmpty && data.document.pages.isNotEmpty)) {
    final bytes = await fs.readNotebookFile(id);
    if (bytes != null) data = sync.parsePackage(bytes);
  }
  if (data == null || (data.pages.isEmpty && data.document.pages.isNotEmpty)) {
    throw StateError('notebook $id unreadable: no loose store, no file');
  }
  await canvas.openNotebook(
      metadata: data.metadata,
      document: data.document,
      pages: data.pages,
      remotePath: entry.remotePath,
      assets: data.assets,
      symbolLibraries: data.symbolLibraries.isNotEmpty
          ? data.symbolLibraries.map((j) => SymbolLibrary.fromJson(j)).toList()
          : null);
}

/// goToPage on an on-disk page loads it asynchronously; wait until it is
/// resident and is the current page.
Future<bool> scnWaitPage(ProviderContainer c, int index,
    {Duration timeout = const Duration(seconds: 30)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    final s = c.read(canvasProvider);
    if (s != null &&
        s.currentPageIndex == index &&
        s.pages.containsKey(s.currentPageFileName)) {
      return true;
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  return false;
}

/// One rendered frame; the bare test binding never pumps, so cap the wait.
Future<void> scnOneFrame() async {
  try {
    await WidgetsBinding.instance.endOfFrame
        .timeout(const Duration(milliseconds: 300));
  } on TimeoutException {
    // No frame pump in this environment; not a scenario failure.
  }
}

/// A deterministic pen stroke: random walk inside the page, 40 points.
List<StrokePoint> syntheticStroke(Random rnd, double w, double h) {
  var x = w * 0.2;
  var y = h * 0.3;
  final pts = <StrokePoint>[];
  for (var k = 0; k < 40; k++) {
    x = (x + (rnd.nextDouble() - 0.5) * w * 0.04).clamp(w * 0.05, w * 0.95);
    y = (y + (rnd.nextDouble() - 0.5) * h * 0.04).clamp(h * 0.05, h * 0.95);
    pts.add(StrokePoint(
        x: x.toDouble(),
        y: y.toDouble(),
        pressure: 0.5,
        timestamp: k * 16));
  }
  return pts;
}

/// Pen strokes on a page (ContentElement is a union: count the stroke case).
int scnStrokeCount(PageData p) => p.layers.content
    .map((e) => e.map(
        stroke: (_) => 1,
        text: (_) => 0,
        image: (_) => 0,
        shape: (_) => 0,
        math: (_) => 0,
        unknown: (_) => 0))
    .fold(0, (a, b) => a + b);

/// Nearest-rank percentile (p50, p95, ...) of [ms].
int percentile(List<int> ms, int pct) {
  if (ms.isEmpty) return 0;
  final sorted = List.of(ms)..sort();
  final i = (pct * sorted.length ~/ 100).clamp(0, sorted.length - 1);
  return sorted[i];
}

/// A notebook of [pages] pages, [strokes] synthetic strokes each and the
/// word [findWord] as text on page [textPage], written straight to its
/// store page by page, the way a first download does: nothing goes through
/// the editor, so no undo history or whole-notebook state is built.
Future<NotebookEntry> scnSeedBig(ProviderContainer c,
    {required int pages,
    required int strokes,
    required int textPage,
    required String findWord,
    String? title}) async {
  final library = c.read(notebookListProvider.notifier);
  final fs = c.read(fileServiceProvider);
  final sync = c.read(syncServiceProvider)!;
  final entry = await library.createNotebook(
      title: title ?? 'scn-big-${DateTime.now().millisecondsSinceEpoch}');
  final id = entry.metadata.id;
  final idx = await sync.loadLooseStoreIndex(fs.notebookStoreDir(id));
  if (idx == null) throw StateError('new notebook $id has no store');
  final first = idx.document.pages.first;
  final now = DateTime.now();
  final build = fs.beginStoreBuild(id);
  final entries = <PageEntry>[];
  try {
    for (var i = 0; i < pages; i++) {
      final fileName = i == 0
          ? first.fileName
          : 'page_${(i + 1).toString().padLeft(4, '0')}_scn.json';
      final pageId = i == 0 ? first.pageId : 'scn-page-$i';
      final rnd = Random(i * 7919 + 13);
      final content = <ContentElement>[
        for (var k = 0; k < strokes; k++)
          ContentElement.stroke(
              id: 'scn-$i-$k',
              zIndex: k,
              data: StrokeData(
                  points: syntheticStroke(rnd, first.width, first.height))),
        if (i == textPage)
          ContentElement.text(
              id: 'scn-text',
              zIndex: strokes,
              data: TextData(
                  x: 80,
                  y: 120,
                  width: 400,
                  height: 40,
                  content: '$findWord lives here',
                  fontSize: 16)),
      ];
      final page = PageData(
          pageId: pageId,
          pageNumber: i + 1,
          width: first.width,
          height: first.height,
          layers: RenderingLayers(content: content),
          createdAt: now,
          modifiedAt: now);
      await build.addPage(fileName, encodePageBytes(page));
      entries.add(PageEntry(
          pageId: pageId,
          pageNumber: i + 1,
          fileName: fileName,
          width: first.width,
          height: first.height,
          lastModified: now));
    }
    final metadata = idx.metadata.copyWith(pageCount: pages, modifiedAt: now);
    await build.finish(
        metadataJson: utf8.encode(jsonEncode(metadata.toJson())),
        documentJson: utf8.encode(
            jsonEncode(idx.document.copyWith(pages: entries).toJson())));
  } catch (_) {
    await build.abort();
    rethrow;
  }
  await library.refresh();
  return entry;
}

/// Runs [body] and reports the cost of the frames it caused.
Future<void> scnMeasure(String scn, String step, Future<void> Function() body) async {
  await Future.delayed(const Duration(milliseconds: 1100));
  final timings = <FrameTiming>[];
  void on(List<FrameTiming> t) => timings.addAll(t);
  SchedulerBinding.instance.addTimingsCallback(on);
  scnStep(scn, '${step}_go');
  final sw = Stopwatch()..start();
  // Work outside frames (saves, thumbnails) holds the thread too.
  final gap = Stopwatch()..start();
  final gaps = <int>[];
  final beat = Timer.periodic(const Duration(milliseconds: 1), (_) {
    gaps.add(gap.elapsedMilliseconds);
    gap.reset();
  });
  await body();
  final ms = sw.elapsedMilliseconds;
  await Future.delayed(const Duration(milliseconds: 1200));
  beat.cancel();
  gaps.sort((x, y) => y.compareTo(x));
  SchedulerBinding.instance.removeTimingsCallback(on);
  final b = [for (final t in timings) t.buildDuration.inMicroseconds];
  final r = [for (final t in timings) t.rasterDuration.inMicroseconds];
  // On the web both run on the one thread.
  final sum = [for (var i = 0; i < b.length; i++) b[i] + r[i]];
  // The end of a long stroke is where a growing cost shows.
  final tail = b.sublist(b.length * 3 ~/ 4);
  scnStep(scn, step, ok: b.isNotEmpty, extra: {
    'frames': b.length,
    'ms': ms,
    'ui_p50': percentile(b, 50),
    'ui_p95': percentile(b, 95),
    'ui_max': percentile(b, 100),
    'ui_tail_p50': percentile(tail, 50),
    'raster_p50': percentile(r, 50),
    'raster_p95': percentile(r, 95),
    'sum_p50': percentile(sum, 50),
    'sum_p95': percentile(sum, 95),
    'sum_max': percentile(sum, 100),
    'stalls': gaps.take(4).join(' '),
    // Where the slow ones are: "frame:ui+raster" in ms, slowest first.
    'worst': [
      for (final i in ([for (var i = 0; i < b.length; i++) i]
            ..sort((x, y) => sum[y].compareTo(sum[x])))
          .take(6))
        '$i:${(b[i] / 1000).toStringAsFixed(1)}+${(r[i] / 1000).toStringAsFixed(1)}'
    ].join(' '),
  });
}

/// Longest time the UI thread did not answer while [body] ran, in ms.
Future<int> scnLongestStall(Future<void> Function() body) async {
  final gap = Stopwatch()..start();
  var worst = 0;
  final t = Timer.periodic(const Duration(milliseconds: 5), (_) {
    worst = max(worst, gap.elapsedMilliseconds);
    gap.reset();
  });
  await body();
  await Future<void>.delayed(const Duration(milliseconds: 20));
  t.cancel();
  return max(0, worst - 5);
}

int _pointer = 900;

RenderBox? scnCanvasBox() {
  RenderBox? box;
  void visit(Element e) {
    if (box != null) return;
    if (e.widget is CanvasPaintLayer && e.renderObject is RenderBox) {
      box = e.renderObject as RenderBox;
      return;
    }
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return box;
}

/// What paints the page itself: marking the layer around it would repaint the
/// toolbar and not the page.
RenderCustomPaint scnPagePainter(RenderObject from) {
  RenderCustomPaint? found;
  void visit(RenderObject o) {
    if (found != null) return;
    if (o is RenderCustomPaint) {
      found = o;
      return;
    }
    o.visitChildren(visit);
  }

  visit(from);
  return found!;
}

/// Plays [pts] (global logical pixels) as one stylus contact, [perFrame]
/// samples a frame, as a 240 Hz pen on a 60 Hz screen.
Future<void> scnStylus(List<Offset> pts,
    {int perFrame = 4, Future<void> Function()? beforeLift}) async {
  final id = _pointer++;
  final t0 = DateTime.now().millisecondsSinceEpoch;
  Duration at(int i) => Duration(milliseconds: t0 + i * 4);
  PointerEvent ev(PointerEvent Function(double pressure, Duration t) make, int i) =>
      make(.45 + .25 * sin(i * .11), at(i));
  final b = GestureBinding.instance;
  b.handlePointerEvent(ev(
      (p, t) => PointerDownEvent(
          pointer: id, device: 77, kind: PointerDeviceKind.stylus,
          position: pts.first, pressure: p, pressureMax: 1, timeStamp: t),
      0));
  for (var i = 1; i < pts.length; i++) {
    b.handlePointerEvent(ev(
        (p, t) => PointerMoveEvent(
            pointer: id, device: 77, kind: PointerDeviceKind.stylus,
            position: pts[i], delta: pts[i] - pts[i - 1],
            pressure: p, pressureMax: 1, timeStamp: t),
        i));
    if (i % perFrame == 0) await scnOneFrame();
  }
  await beforeLift?.call();
  b.handlePointerEvent(PointerUpEvent(
      pointer: id, device: 77, kind: PointerDeviceKind.stylus,
      position: pts.last, timeStamp: at(pts.length)));
  await scnOneFrame();
}

/// Words along ruled rows: short wiggly strokes sampled like a real pen.
List<List<StrokePoint>> scnNotes(Random rnd, double w, double h, int rows) {
  final out = <List<StrokePoint>>[];
  for (var r = 0; r < rows; r++) {
    final y0 = h * .08 + r * h * .85 / rows;
    var x = w * .08;
    while (x < w * .9) {
      final len = 8 + rnd.nextDouble() * 16;
      out.add([
        for (var k = 0; k < 36; k++)
          StrokePoint(
              x: x + len * k / 35,
              y: y0 + sin(k * .45 + r) * 5,
              pressure: .45 + .25 * sin(k * .2),
              timestamp: k * 8)
      ]);
      x += len + 4;
    }
  }
  return out;
}
