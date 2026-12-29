// DiskPageThumbs (stage 7c of page residency): the on-disk page raster
// cache behind the Pages grid and the page strip: deduped, batched (8),
// LRU-capped, forgettable, versioned, re-rendered at a wider request.
//
// Fake load/render: pages are made-up PageData, images are tiny rasters
// painted once with ui.PictureRecorder. ui.Image.dispose() cannot be
// observed from a test (its width/height stay readable), so the dispose
// assertions go through what the cache itself exposes: the lookup is gone
// and a later request re-renders.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas/disk_page_thumbs.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

const atMark = '@';

String nameOf(int i) => 'p$i.json';

/// What the fake render records for page [i] at width [w].
String mark(int i, int w) => '${nameOf(i)}$atMark$w';

Future<ui.Image> smallImage(int w, int h) async {
  final rec = ui.PictureRecorder();
  Canvas(rec).drawRect(Rect.fromLTRB(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = const Color(0xFFEEEEEE));
  final pic = rec.endRecording();
  try {
    return await pic.toImage(w, h);
  } finally {
    pic.dispose();
  }
}

PageData pageAt(String fileName) => PageData(
      pageId: fileName,
      pageNumber: 1,
      width: 595,
      height: 842,
      layers: const RenderingLayers(content: []),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<List<String>> loads;
  late List<String> rendered;
  late Map<String, PageData> store;
  late DiskPageThumbs thumbs;

  setUp(() {
    loads = [];
    rendered = [];
    store = {};
    for (var i = 0; i < 20; i++) {
      store[nameOf(i)] = pageAt(nameOf(i));
    }
    thumbs = DiskPageThumbs(
      load: (names) async {
        loads.add(List.of(names));
        return {
          for (final n in names)
            if (store.containsKey(n)) n: store[n]!,
        };
      },
      render: (page, widthPx) async {
        rendered.add(page.pageId + atMark + widthPx.toString());
        return smallImage(widthPx, (widthPx * 1.4).round());
      },
    );
  });

  /// Lets every queued microtask/event-loop turn settle (loads and renders
  /// here never block).
  Future<void> flush() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  tearDown(() {
    thumbs.clear();
    thumbs.version.dispose();
  });

  test('two requests for one page make one load', () async {
    thumbs.request(nameOf(0), 40);
    thumbs.request(nameOf(0), 40);
    await flush();
    expect(loads, [
      [nameOf(0)]
    ]);
    expect(rendered, [mark(0, 40)]);
    expect(thumbs.imageFor(nameOf(0)), isNotNull);
  });

  test('requests are batched, at most 8 names per load', () async {
    for (var i = 0; i < 10; i++) {
      thumbs.request(nameOf(i), 40);
    }
    await flush();
    expect(loads.length, 2, reason: '10 names -> two batches of at most 8');
    for (final batch in loads) {
      expect(batch.length, lessThanOrEqualTo(8));
    }
    expect(loads.expand((b) => b).toSet(), hasLength(10));
    expect(thumbs.imageFor(nameOf(9)), isNotNull);
  });

  test('over capacity the least recently used image goes', () async {
    final capped = DiskPageThumbs(
      load: thumbs.load,
      render: thumbs.render,
      capacity: 2,
    );
    addTearDown(() {
      capped.clear();
      capped.version.dispose();
    });
    capped.request(nameOf(0), 40);
    capped.request(nameOf(1), 40);
    await flush();
    expect(capped.imageFor(nameOf(0)), isNotNull);
    expect(capped.imageFor(nameOf(1)), isNotNull);
    // p1 was used last (imageFor just above): p0 is the LRU victim.
    capped.request(nameOf(2), 40);
    await flush();
    expect(capped.imageFor(nameOf(0)), isNull,
        reason: 'the least recently used image was evicted');
    expect(capped.imageFor(nameOf(1)), isNotNull);
    expect(capped.imageFor(nameOf(2)), isNotNull);
    // The evicted page re-renders when asked again.
    final before = rendered.length;
    capped.request(nameOf(0), 40);
    await flush();
    expect(rendered.length, greaterThan(before),
        reason: 'the evicted page is re-rendered on the next request');
    expect(capped.imageFor(nameOf(0)), isNotNull);
  });

  test('forget drops the image and cancels queued requests', () async {
    thumbs.request(nameOf(0), 40);
    await flush();
    expect(thumbs.imageFor(nameOf(0)), isNotNull);
    final v = thumbs.version.value;
    thumbs.forget(nameOf(0));
    expect(thumbs.imageFor(nameOf(0)), isNull);
    expect(thumbs.version.value, greaterThan(v));
    // Queued request for a forgotten page: cancelled, no load, no render.
    thumbs.request(nameOf(1), 40);
    thumbs.forget(nameOf(1));
    await flush();
    expect(loads.expand((b) => b), isNot(contains(nameOf(1))));
    expect(rendered.where((r) => r.startsWith(nameOf(1))), isEmpty,
        reason: 'the forgotten page is never rendered');
  });

  test('clear empties the cache', () async {
    thumbs.request(nameOf(0), 40);
    thumbs.request(nameOf(1), 40);
    await flush();
    expect(thumbs.imageFor(nameOf(0)), isNotNull);
    thumbs.clear();
    expect(thumbs.imageFor(nameOf(0)), isNull);
    expect(thumbs.imageFor(nameOf(1)), isNull);
  });

  test('a wider request re-renders the image', () async {
    thumbs.request(nameOf(0), 40);
    await flush();
    expect(thumbs.imageFor(nameOf(0))!.width, 40);
    // Same width again: no re-render.
    thumbs.request(nameOf(0), 40);
    await flush();
    expect(rendered, [mark(0, 40)]);
    // Wider: re-rendered once at the new width.
    thumbs.request(nameOf(0), 80);
    await flush();
    expect(rendered, [mark(0, 40), mark(0, 80)]);
    expect(thumbs.imageFor(nameOf(0))!.width, 80);
    // Narrower request on the wide image: kept as is.
    thumbs.request(nameOf(0), 20);
    await flush();
    expect(rendered, [mark(0, 40), mark(0, 80)]);
    expect(thumbs.imageFor(nameOf(0))!.width, 80);
  });

  test('version bumps when images arrive', () async {
    final v0 = thumbs.version.value;
    thumbs.request(nameOf(0), 40);
    await flush();
    expect(thumbs.version.value, greaterThan(v0));
    final v1 = thumbs.version.value;
    thumbs.request(nameOf(0), 40); // cached at that width: no bump
    await flush();
    expect(thumbs.version.value, v1);
    thumbs.request(nameOf(1), 40);
    await flush();
    expect(thumbs.version.value, greaterThan(v1));
  });

  test('a page the store cannot show is simply skipped', () async {
    thumbs.request('missing.json', 40);
    await flush();
    expect(thumbs.imageFor('missing.json'), isNull);
    expect(thumbs.version.value, 0, reason: 'nothing arrived: no bump');
  });

  /// A tile on screen: asks again whenever the cache says something changed.
  void watch(DiskPageThumbs of, String name) {
    void ask() {
      if (of.imageFor(name) == null) of.request(name, 40);
    }

    of.version.addListener(ask);
    addTearDown(() => of.version.removeListener(ask));
    ask();
  }

  test('a queue emptied before it started still serves later requests', () async {
    thumbs.request(nameOf(0), 40);
    thumbs.clear();
    await flush();
    thumbs.request(nameOf(1), 40);
    await flush();
    expect(thumbs.imageFor(nameOf(1)), isNotNull);
  });

  test('a page rewritten while its tile waits is asked for again', () async {
    watch(thumbs, nameOf(0));
    thumbs.forget(nameOf(0));
    await flush();
    expect(thumbs.imageFor(nameOf(0)), isNotNull);
  });

  test('what was asked for last, on screen now, comes before the rest', () async {
    for (var i = 0; i < 20; i++) {
      thumbs.request(nameOf(i), 40);
    }
    await flush();
    expect(loads.first, [for (var i = 12; i < 20; i++) nameOf(i)]);
    expect(loads.expand((b) => b).toSet(), hasLength(20));
  });

  test('a page that could not be read comes by itself later, no endless tries', () async {
    final page = store.remove(nameOf(3))!;
    watch(thumbs, nameOf(3));
    await flush();
    expect(thumbs.imageFor(nameOf(3)), isNull);
    store[nameOf(3)] = page;
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(thumbs.imageFor(nameOf(3)), isNotNull);

    store.remove(nameOf(4));
    watch(thumbs, nameOf(4));
    await Future<void>.delayed(const Duration(seconds: 5));
    expect(loads.where((b) => b.contains(nameOf(4))).length, 4);
  });

  test('a load completing after dispose stores nothing and does not throw',
      () async {
    // The load is gated: dispose lands while the first batch is in flight.
    final gate = Completer<Map<String, PageData>>();
    final gated =
        DiskPageThumbs(load: (_) => gate.future, render: thumbs.render);
    gated.request(nameOf(0), 40);
    await flush(); // the drain has started, awaiting the gate
    gated.dispose();
    gate.complete({nameOf(0): pageAt(nameOf(0))});
    await flush();
    expect(rendered.where((r) => r.startsWith(nameOf(0))), isEmpty,
        reason: 'a disposed cache renders nothing');
    expect(gated.imageFor(nameOf(0)), isNull,
        reason: 'nothing is stored after dispose');
  });

  test('request after dispose does nothing', () async {
    final own = DiskPageThumbs(load: thumbs.load, render: thumbs.render);
    own.request(nameOf(0), 40);
    await flush();
    expect(own.imageFor(nameOf(0)), isNotNull);
    own.dispose();
    own.request(nameOf(1), 40);
    own.forget(nameOf(0));
    own.clear();
    await flush();
    expect(loads.expand((b) => b), isNot(contains(nameOf(1))),
        reason: 'a request after dispose loads nothing');
    expect(rendered.where((r) => r.startsWith(nameOf(1))), isEmpty);
    expect(own.imageFor(nameOf(1)), isNull);
  });
}
