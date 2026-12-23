// Helpers shared by the scenarios: the provider-level half of the card-tap
// open path, page-residency waits, synthetic pen strokes, percentiles.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/canvas/store_open.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Loads and opens a notebook on the canvas the way the library card does
/// (loose store first, legacy file as fallback), minus the UI parts.
Future<void> scnOpenOnCanvas(ProviderContainer c, NotebookEntry entry) async {
  final canvas = c.read(canvasProvider.notifier);
  final fs = c.read(fileServiceProvider);
  final sync = c.read(syncServiceProvider)!;
  final id = entry.metadata.id;
  // Page residency: the card opens only the pages around the start.
  if (CanvasNotifier.pageResidency &&
      await fs.hasLooseStore(id) &&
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
