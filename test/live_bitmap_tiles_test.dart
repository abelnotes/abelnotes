// The page bitmap is made of tiles anchored to the page: what it shows
// must match the vector drawing, panning must keep the tiles, and merging new
// strokes must rebuild only the tiles they touch.

// Hundreds of renders: slow on a busy machine.
@Timeout(Duration(minutes: 5))
library;

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/core/render/element_geometry.dart';
import 'package:abelnotes/core/render/render_engine.dart';
import 'package:abelnotes/core/render/zoom_snapshot.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

const _size = Size(400, 600);
const _dpr = 2.0;
// Off-page pen sample: marks the pen as down without drawing anything visible.
const _penDown = [StrokePoint(x: -5000, y: -5000)];

ContentElement _stroke(Random rnd, int i, {double? x, double? y}) {
  final cx = x ?? 20 + rnd.nextDouble() * 360, cy = y ?? 20 + rnd.nextDouble() * 560;
  return ContentElement.stroke(
    id: 's$i',
    zIndex: i,
    data: StrokeData(
      baseWidth: 1.5 + rnd.nextDouble() * 2,
      color: 0xFF000000 | rnd.nextInt(0xFFFFFF),
      points: [
        for (var j = 0; j < 60; j++)
          StrokePoint(
            x: cx + 25 * sin(j / 6 + i),
            y: cy + j * 0.6 + 8 * cos(j / 4),
            pressure: 0.3 + 0.5 * (j % 7) / 7,
          ),
      ],
    ),
  );
}

PageData _page(List<ContentElement> content) => PageData(
      pageId: 'p',
      pageNumber: 0,
      width: 400,
      height: 600,
      layers: RenderingLayers(content: content),
    );

Future<Uint8List> _render(PageData page,
    {ZoomSnapshot? snap,
    required double zoom,
    required Offset pan,
    bool pen = true,
    bool infinite = false,
    LassoSelection? sel}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec)..scale(_dpr);
  CanvasRenderEngine(
    pageData: page,
    zoom: zoom,
    panOffset: pan,
    devicePixelRatio: _dpr,
    zoomSnapshot: snap,
    infiniteCanvas: infinite,
    lassoSelection: sel,
    activeStroke: pen ? _penDown : null,
  ).paint(canvas, _size);
  final img = rec.endRecording().toImageSync(
      (_size.width * _dpr).toInt(), (_size.height * _dpr).toInt());
  final bytes = (await img.toByteData())!.buffer.asUint8List();
  img.dispose();
  return bytes;
}

/// Share of channel values that differ by more than [tol].
double _diff(Uint8List a, Uint8List b, {int tol = 8}) {
  var bad = 0;
  for (var i = 0; i < a.length; i++) {
    if ((a[i] - b[i]).abs() > tol) bad++;
  }
  return bad / a.length;
}

void main() {
  for (final web in [false, true]) {
    group(web ? 'a bitmap a frame' : 'as many as fit', () {
      setUp(() => CanvasRenderEngine.tilesInPieces = web);
      _tests();
    });
  }
}

void _tests() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Pan chosen so the page corner lands on a whole device pixel: tiles and
  // vector then rasterise the same pixels.
  const zoom = 1.3;
  const pan = Offset(5.7, 5.7);

  test('tiles show what the vector drawing shows, and survive a pan', () async {
    final rnd = Random(7);
    final page = _page([for (var i = 0; i < 40; i++) _stroke(rnd, i)]);
    final snap = ZoomSnapshot();
    final vector = await _render(page, zoom: zoom, pan: pan);
    final tiled = await _render(page, snap: snap, zoom: zoom, pan: pan);
    expect(snap.liveTiles, isNotEmpty, reason: 'busy page with the pen down');
    expect(_diff(vector, tiled), lessThan(0.001));

    final before = Map.of(snap.liveTiles);
    const panned = Offset(5.7 - 64, 5.7 - 32); // whole device pixels
    final v2 = await _render(page, zoom: zoom, pan: panned);
    final t2 = await _render(page, snap: snap, zoom: zoom, pan: panned);
    expect(_diff(v2, t2), lessThan(0.001));
    final kept = before.entries.where((e) => identical(snap.liveTiles[e.key], e.value));
    expect(kept, isNotEmpty, reason: 'panning reuses the tiles still on screen');
    snap.dispose();
  });

  test('new strokes draw over the tiles, then merge only where they land', () async {
    final rnd = Random(11);
    final base = [for (var i = 0; i < 40; i++) _stroke(rnd, i)];
    final snap = ZoomSnapshot();
    await _render(_page(base), snap: snap, zoom: zoom, pan: pan);
    final before = Map.of(snap.liveTiles);
    expect(before.length, greaterThan(4));

    // A few strokes in the top-left corner: drawn over the tiles, not merged.
    final added = [
      for (var i = 0; i < 3; i++) _stroke(rnd, 100 + i, x: 40 + i * 5.0, y: 40),
    ];
    var page = _page([...base, ...added]);
    expect(_diff(await _render(page, zoom: zoom, pan: pan),
            await _render(page, snap: snap, zoom: zoom, pan: pan)),
        lessThan(0.001));

    // More than the overlay limit: merged into the tiles under them only.
    final more = [
      for (var i = 0; i < 9; i++) _stroke(rnd, 200 + i, x: 50 + i * 4.0, y: 50),
    ];
    page = _page([...base, ...added, ...more]);
    final tiled = await _render(page, snap: snap, zoom: zoom, pan: pan);
    expect(identical(snap.livePage, page), isTrue, reason: 'merged');
    expect(_diff(await _render(page, zoom: zoom, pan: pan), tiled),
        lessThan(0.001));
    final changed = snap.patches.keys;
    expect(changed, isNotEmpty);
    expect(changed.length, lessThan(before.length), reason: 'only touched tiles');
    snap.dispose();
  });

  test('an erase drops the tiles and the next paint rebuilds them', () async {
    final rnd = Random(3);
    final base = [for (var i = 0; i < 40; i++) _stroke(rnd, i)];
    final snap = ZoomSnapshot();
    await _render(_page(base), snap: snap, zoom: zoom, pan: pan);
    final page = _page(base.sublist(1));
    final tiled = await _render(page, snap: snap, zoom: zoom, pan: pan);
    expect(identical(snap.livePage, page), isTrue);
    expect(_diff(await _render(page, zoom: zoom, pan: pan), tiled),
        lessThan(0.001));
    snap.dispose();
  });

  test('any mix of writing and erasing shows what the vector drawing shows', () async {
    for (var seed = 0; seed < 6; seed++) {
      final rnd = Random(40 + seed);
      var n = 0;
      var content = [for (; n < 40; n++) _stroke(rnd, n)];
      final snap = ZoomSnapshot();
      await _render(_page(content), snap: snap, zoom: zoom, pan: pan);
      final kept = Map.of(snap.liveTiles);
      for (var step = 0; step < 14; step++) {
        final erase = rnd.nextBool();
        if (erase) {
          content = [...content]..removeAt(rnd.nextInt(content.length));
        } else {
          content = [...content, _stroke(rnd, n++)];
        }
        final page = _page(content);
        // Sometimes the pen has rested: what is pending goes into the tiles.
        final rested = rnd.nextInt(4) == 0;
        if (rested) {
          await _render(page, snap: snap, zoom: zoom, pan: pan);
          snap.bakeDue = true;
        }
        final tiled = await _render(page, snap: snap, zoom: zoom, pan: pan, pen: !rested);
        final vector = await _render(page, zoom: zoom, pan: pan, pen: !rested);
        expect(_diff(vector, tiled), lessThan(0.001),
            reason: 'seed $seed step $step ${erase ? 'erase' : 'write'} rested $rested');
        if (rested) {
          for (var i = 0; i < 40 && snap.staleSpots.isNotEmpty; i++) {
            final more = await _render(page, snap: snap, zoom: zoom, pan: pan, pen: false);
            expect(_diff(vector, more), lessThan(0.001), reason: 'half way through merging');
          }
          expect(snap.staleSpots, isEmpty);
        }
      }
      expect(kept.entries.where((e) => snap.liveTiles.containsKey(e.key)).length, kept.length,
          reason: 'never thrown away as a whole');
      snap.dispose();
    }
  });

  test('a cut stroke is drawn again around the cut only, and looks right', () async {
    for (final tool in ['pen', 'ballpoint', 'brush', 'calligraphy', 'highlighter']) {
      for (var seed = 0; seed < 4; seed++) {
        final rnd = Random(70 + seed);
        var n = 100;
        ContentElement long(int i) => ContentElement.stroke(
              id: 'l$i',
              zIndex: i,
              data: StrokeData(
                toolType: tool,
                isHighlighter: tool == 'highlighter',
                baseWidth: tool == 'highlighter' ? 14 : 3,
                color: 0xFF000000 | rnd.nextInt(0xFFFFFF),
                points: [
                  for (var j = 0; j < 400; j++)
                    StrokePoint(
                      x: 200 + 170 * sin(j / 60 + i) + 12 * cos(j / 3),
                      y: 100 + j + 12 * sin(j / 3),
                      pressure: 0.5 + 0.4 * sin(j / 9),
                      timestamp: j * 8,
                    ),
                ],
              ),
            );
        var content = [for (var i = 0; i < 30; i++) _stroke(rnd, i), long(30), long(31)];
        final snap = ZoomSnapshot();
        await _render(_page(content), snap: snap, zoom: zoom, pan: pan);
        for (var step = 0; step < 8; step++) {
          final shown = {for (final l in snap.patches.values) for (final q in l) q.image};
          // A cut through the first long piece left, as the eraser makes it.
          final at = content.indexWhere((e) => (e as StrokeElement).data.points.length > 60);
          if (at < 0) break;
          final cut = content[at] as StrokeElement;
          final p = cut.data.points;
          final from = rnd.nextInt(p.length - 12), to = from + 3 + rnd.nextInt(9);
          content = [
            ...content.sublist(0, at),
            for (final part in [p.sublist(0, from), p.sublist(to)])
              if (part.length >= 2)
                ContentElement.stroke(
                    id: 'c${n++}', zIndex: cut.zIndex, data: cut.data.copyWith(points: part)),
            ...content.sublist(at + 1),
          ];
          final page = _page(content);
          final tiled = await _render(page, snap: snap, zoom: zoom, pan: pan);
          expect(_diff(await _render(page, zoom: zoom, pan: pan), tiled), lessThan(0.0002),
              reason: '$tool seed $seed step $step');
          if (CanvasRenderEngine.tilesInPieces) {
            for (var f = 0; f < 3; f++) {
              await _render(page, snap: snap, zoom: zoom, pan: pan);
            }
          }
          if (tool == 'pen' || tool == 'ballpoint') {
            expect(snap.staleSpots, isEmpty, reason: 'small enough for a patch');
            final fresh = snap.patches.values.expand((l) => l).where((q) => !shown.contains(q.image));
            expect(fresh.length, inInclusiveRange(1, 8));
            expect(fresh.fold(0.0, (a, q) => a + q.area.width * q.area.height), lessThan(512 * 200),
                reason: 'the cut, not the stroke');
          }
        }
        snap.dispose();
      }
    }
  });

  test('zooming shows the page on every frame and ends as sharp as the vector', () async {
    double mean(Uint8List a, Uint8List b) {
      var sum = 0;
      for (var i = 0; i < a.length; i++) {
        sum += (a[i] - b[i]).abs();
      }
      return sum / a.length;
    }

    // Page corner on a whole device pixel, as above.
    double snapTo(double v, double z) => ((v - 4 * z) * _dpr).round() / _dpr + 4 * z;
    Offset at(double z) => Offset(snapTo(200 - 200 * z, z), snapTo(300 - 300 * z, z));
    for (final (from, to, edit) in [
      (1.0, 2.6, 'none'), (2.6, 0.7, 'none'), (1.6, 0.6, 'write'), (1.6, 0.6, 'erase'),
      (1.6, 0.6, 'fresh'),
    ]) {
      final rnd = Random(17);
      var content = [for (var i = 0; i < 60; i++) _stroke(rnd, i)];
      final snap = ZoomSnapshot();
      if (edit != 'fresh') {
        await _render(_page(content), snap: snap, zoom: from, pan: at(from));
        expect(snap.liveWhole, isTrue);
      }
      if (edit == 'write') content = [...content, _stroke(rnd, 90, x: 200, y: 280)];
      if (edit == 'erase') content = [...content]..removeRange(0, 6);
      final page = _page(content);
      await _render(page, snap: snap, zoom: from, pan: at(from), pen: false);
      var worst = 0.0;
      for (var i = 1; i <= 12; i++) {
        final z = from + (to - from) * i / 12;
        final shown = await _render(page, snap: snap, zoom: z, pan: at(z), pen: false);
        final want = await _render(page, zoom: z, pan: at(z), pen: false);
        final blank = await _render(_page(const []), zoom: z, pan: at(z), pen: false);
        // Softer than the vector, yet far nearer to it than an empty page.
        worst = max(worst, mean(shown, want) / mean(blank, want));
        expect(snap.liveTiles, isEmpty, reason: 'the zoom moves');
      }
      expect(worst, lessThan(0.4), reason: '$from to $to $edit');
      await Future.delayed(ZoomSnapshot.settle + const Duration(milliseconds: 40));
      var frames = 0;
      late Uint8List last;
      final want = await _render(page, zoom: to, pan: at(to), pen: false);
      do {
        last = await _render(page, snap: snap, zoom: to, pan: at(to), pen: false);
        expect(mean(last, want) / mean(await _render(_page(const []), zoom: to, pan: at(to), pen: false), want),
            lessThan(0.55), reason: 'frame $frames of the sharpening');
        frames++;
      } while (!snap.liveWhole && frames < 80);
      expect(snap.liveWhole, isTrue);
      expect(snap.back, isEmpty);
      expect(_diff(await _render(page, zoom: to, pan: at(to), pen: false), last), lessThan(0.004),
          reason: '$from to $to $edit');
      snap.dispose();
    }
  });

  test('a scribble larger than a frame can redo stays right until merged', () async {
    final rnd = Random(31);
    final base = [for (var i = 0; i < 40; i++) _stroke(rnd, i)];
    final big = ContentElement.stroke(
        id: 'big', zIndex: 99,
        data: StrokeData(baseWidth: 3, isHighlighter: true, toolType: 'highlighter', points: [
          for (var j = 0; j < 500; j++)
            StrokePoint(x: 200 + 195 * sin(j / 9), y: j * 1.2, timestamp: j * 8),
        ]));
    final snap = ZoomSnapshot();
    await _render(_page(base), snap: snap, zoom: zoom, pan: pan);
    for (final content in [[...base, big], base]) {
      final page = _page(content);
      snap.bakeDue = true;
      final want = await _render(page, zoom: zoom, pan: pan, pen: false);
      var frames = 0;
      do {
        expect(_diff(want, await _render(page, snap: snap, zoom: zoom, pan: pan, pen: false)),
            lessThan(0.001), reason: 'frame $frames');
        frames++;
        if (!snap.bakeDue) snap.bakeDue = true;
      } while (snap.staleSpots.isNotEmpty && frames < 60);
      expect(snap.staleSpots, isEmpty);
      expect(frames, greaterThan(1), reason: 'not all in one frame');
    }
    snap.dispose();
  });

  test('another page never shows the bitmaps or the paper of the last one', () async {
    final rnd = Random(23);
    final lined = _page([for (var i = 0; i < 40; i++) _stroke(rnd, i)]);
    final other = _page([for (var i = 0; i < 40; i++) _stroke(rnd, 50 + i)])
        .copyWith(width: 300, height: 500);
    final snap = ZoomSnapshot();
    Future<Uint8List> show(PageData p, double z) =>
        _render(p, snap: snap, zoom: z, pan: pan, pen: false);
    await _render(lined, snap: snap, zoom: 1, pan: pan);
    await show(lined, 1.1);
    await show(lined, 0.8);
    const whole = Offset(5.2, 5.2);
    final got = await _render(other, snap: snap, zoom: 0.8, pan: whole);
    // Against tiles made from nothing: at this size they are never aligned
    // with the vector drawing.
    final clean = ZoomSnapshot();
    expect(_diff(await _render(other, snap: clean, zoom: 0.8, pan: whole), got, tol: 0), 0);
    expect(clean.liveTiles, isNotEmpty);
    clean.dispose();
    snap.dispose();
  });

  test('a resting view gets its tiles even while frames keep coming', () async {
    final rnd = Random(9);
    final page = _page([for (var i = 0; i < 40; i++) _stroke(rnd, i)]);
    final snap = ZoomSnapshot();
    // Frames every 50 ms with the pen up, as an animation elsewhere would cause.
    for (var i = 0; i < 10 && snap.liveTiles.isEmpty; i++) {
      await _render(page, snap: snap, zoom: zoom, pan: pan, pen: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await _render(page, snap: snap, zoom: zoom, pan: pan, pen: false);
    expect(snap.liveTiles, isNotEmpty, reason: 'built before the next stroke');
    snap.dispose();
  });

  testWidgets('a pan after a zoom fills in new tiles one a frame, without a hole', (tester) async {
    final rnd = Random(5);
    final page = _page([for (var i = 0; i < 40; i++) _stroke(rnd, i)]);
    final snap = ZoomSnapshot();
    const pan = Offset(6, 6), panned = Offset(-594, -894); // whole device pixels
    await tester.runAsync(() async {
      await _render(page, snap: snap, zoom: 3.1, pan: pan);
      await _render(page, snap: snap, zoom: 3, pan: pan); // zooming: the bitmap
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await _render(page, snap: snap, zoom: 3, pan: pan);
      final n = snap.liveTiles.length;
      final vector = await _render(page, zoom: 3, pan: panned);
      final first = await _render(page, snap: snap, zoom: 3, pan: panned);
      expect(snap.liveTiles.length, inInclusiveRange(CanvasRenderEngine.tilesInPieces ? n : n + 1, n + 1));
      expect(_diff(vector, first, tol: 100), lessThan(0.02), reason: 'softer, nothing missing');
      for (var i = 0; i < 100; i++) {
        await _render(page, snap: snap, zoom: 3, pan: panned);
      }
      expect(_diff(vector, await _render(page, snap: snap, zoom: 3, pan: panned)), lessThan(0.001));
    });
    snap.dispose();
  });

  /// [after] painted over the tiles of [before], pen down then at rest.
  Future<void> same(List<ContentElement> before, List<ContentElement> after,
      {double zoom = 1.3, Offset pan = const Offset(5.7, 5.7), void Function()? between}) async {
    final snap = ZoomSnapshot();
    await _render(_page(before), snap: snap, zoom: zoom, pan: pan);
    expect(snap.liveTiles, isNotEmpty);
    between?.call();
    final page = _page(after);
    final vector = await _render(page, zoom: zoom, pan: pan);
    expect(_diff(vector, await _render(page, snap: snap, zoom: zoom, pan: pan)), lessThan(0.001));
    snap.bakeDue = true;
    expect(_diff(vector, await _render(page, snap: snap, zoom: zoom, pan: pan, pen: false)),
        lessThan(0.001));
    snap.dispose();
  }

  test('a filled shape goes away whole, also inside its outline', () async {
    final rnd = Random(3);
    final base = [for (var i = 0; i < 40; i++) _stroke(rnd, i)];
    final disc = ContentElement.stroke(
        id: 'disc',
        zIndex: 99,
        data: StrokeData(toolType: kTechnicalFillTool, color: 0xFF000000, points: [
          for (var j = 0; j <= 48; j++)
            StrokePoint(x: 200 + 150 * cos(j * pi / 24), y: 300 + 150 * sin(j * pi / 24)),
        ]));
    const at = Offset(-800, -1300);
    await same([...base, disc], base, zoom: 5, pan: at);
    await same(base, [...base, disc], zoom: 5, pan: at);
  });

  test('a stroke moved above another shows above it', () async {
    final rnd = Random(4);
    final base = [for (var i = 0; i < 40; i++) _stroke(rnd, i)];
    const line = [StrokePoint(x: 100, y: 300), StrokePoint(x: 200, y: 300), StrokePoint(x: 300, y: 300)];
    const cross = [StrokePoint(x: 200, y: 200), StrokePoint(x: 200, y: 300), StrokePoint(x: 200, y: 400)];
    ContentElement red(int z) => ContentElement.stroke(
        id: 'red', zIndex: z, data: const StrokeData(color: 0xFFFF0000, baseWidth: 50, points: line));
    const blue = ContentElement.stroke(
        id: 'blue', zIndex: 51, data: StrokeData(color: 0xFF0000FF, baseWidth: 50, points: cross));
    await same([...base, red(50), blue], [...base, red(52), blue]);
  });

  test('at rest the patches hold no more than a few bitmaps', () async {
    final rnd = Random(6);
    final all = [for (var i = 0; i < 160; i++) _stroke(rnd, i)];
    final snap = ZoomSnapshot();
    await _render(_page(all), snap: snap, zoom: zoom, pan: pan);
    var most = 0;
    for (var n = 159; n > 40; n--) {
      await _render(_page(all.sublist(0, n)), snap: snap, zoom: zoom, pan: pan);
      most = max(most, snap.patchPixels);
    }
    // Whether some are still there at the end depends on the machine's pace.
    expect(most, greaterThan(3 << 20));
    final last = _page(all.sublist(0, 40));
    await _render(last, snap: snap, zoom: zoom, pan: pan);
    for (var i = 0; i < 12; i++) {
      snap.bakeDue = true;
      await _render(last, snap: snap, zoom: zoom, pan: pan, pen: false);
    }
    expect(snap.patchPixels, lessThanOrEqualTo(4 << 20));
    snap.dispose();
  });

  /// 1500 strokes of one pen, as notes are.
  List<StrokeElement> onePen(Random rnd) => [
        for (var i = 0; i < 1500; i++)
          if (_stroke(rnd, i) case final StrokeElement e)
            e.copyWith(zIndex: 0, data: e.data.copyWith(color: 0xFF102030, baseWidth: 2)),
      ];

  test('turning between dense pages does not compare their strokes', () async {
    PageData dense(int n) => _page(onePen(Random(n))).copyWith(pageId: 'p$n');

    final a = dense(1), b = dense(2);
    // Paths and stroke bounds of both are worked out before the clock starts.
    await _render(a, zoom: zoom, pan: pan);
    final vector = await _render(b, zoom: zoom, pan: pan);
    final snap = ZoomSnapshot();
    await _render(a, snap: snap, zoom: zoom, pan: pan);
    final clock = Stopwatch()..start();
    final turned = await _render(b, snap: snap, zoom: zoom, pan: pan);
    debugPrint('turn ${clock.elapsedMilliseconds} ms');
    expect(clock.elapsedMilliseconds, lessThan(1500));
    expect(_diff(vector, turned), lessThan(0.001));
    snap.dispose();
  });

  test('erasing much of a dense page at once stays quick', () async {
    final all = onePen(Random(9));
    // Every other stroke cut in two: as undo of a long erase does, backwards.
    final cut = [
      for (final (i, e) in all.indexed)
        if (i.isEven)
          e
        else ...[
          e.copyWith(id: 'a$i', data: e.data.copyWith(points: e.data.points.sublist(0, 25))),
          e.copyWith(id: 'b$i', data: e.data.copyWith(points: e.data.points.sublist(35))),
        ],
    ];
    final vector = await _render(_page(cut), zoom: zoom, pan: pan);
    final snap = ZoomSnapshot();
    await _render(_page(all), snap: snap, zoom: zoom, pan: pan);
    final clock = Stopwatch()..start();
    final erased = await _render(_page(cut), snap: snap, zoom: zoom, pan: pan);
    debugPrint('cut ${clock.elapsedMilliseconds} ms');
    expect(clock.elapsedMilliseconds, lessThan(1500));
    expect(_diff(vector, erased), lessThan(0.001));
    snap.dispose();
  });

  test('tiles follow a change of the pen width style', () async {
    addTearDown(() => CanvasRenderEngine.speedWidth = true);
    CanvasRenderEngine.speedWidth = true;
    final rnd = Random(5);
    final base = [
      for (var i = 0; i < 40; i++) _stroke(rnd, i),
      ContentElement.stroke(
          id: 'fast',
          zIndex: 60,
          data: StrokeData(baseWidth: 8, points: [
            for (var j = 0; j < 40; j++) StrokePoint(x: 20.0 + j * 9, y: 300, timestamp: j * 4),
          ])),
    ];
    await same(base, base, between: () => CanvasRenderEngine.speedWidth = false);
  });

  test('a light page stays vector while it zooms (off the web)', () async {
    final page = _page([for (var i = 0; i < 5; i++) _stroke(Random(2), i)]);
    final snap = ZoomSnapshot();
    await _render(page, snap: snap, zoom: 1.3, pan: pan, pen: false);
    final a = await _render(page, snap: snap, zoom: 1.4, pan: pan, pen: false);
    expect(_diff(await _render(page, zoom: 1.4, pan: pan, pen: false), a, tol: 0), 0);
    snap.dispose();
  });

  PageData sketch(List<ContentElement> content, String paper) => PageData(
        pageId: 'sk',
        pageNumber: 0,
        width: 6000,
        height: 6000,
        layers: RenderingLayers(
            background: BackgroundLayer(type: paper), content: content),
      );

  for (final paper in ['dotted', 'grid', 'lined', 'isometric', 'blank']) {
    test('an endless $paper sketch shows the same from tiles', () async {
      final rnd = Random(31);
      var content = [
        for (var i = 0; i < 50; i++) _stroke(rnd, i, x: -150 + rnd.nextDouble() * 500),
      ];
      final snap = ZoomSnapshot();
      const z = 1.0;
      var at = const Offset(200, 20); // the sheet's own corner is on screen
      Future<void> same(String when) async {
        final page = sketch(content, paper);
        final v = await _render(page, zoom: z, pan: at, infinite: true);
        expect(_diff(v, await _render(page, snap: snap, zoom: z, pan: at, infinite: true)),
            lessThan(0.002), reason: when);
        expect(snap.liveTiles, isNotEmpty, reason: when);
      }

      await same('first');
      final before = Map.of(snap.liveTiles);
      content = [...content, for (var i = 0; i < 3; i++) _stroke(rnd, 100 + i, x: -60)];
      await same('written');
      content = [...content]..removeRange(4, 9);
      await same('erased');
      expect(before.entries.where((e) => identical(snap.liveTiles[e.key], e.value)),
          isNotEmpty, reason: 'only what changed is drawn again');
      at += const Offset(-90, 130);
      await same('panned');
      snap.dispose();
    });
  }

  test('ink beyond the edge of the page is not cut', () async {
    final rnd = Random(37);
    var content = [for (var i = 0; i < 40; i++) _stroke(rnd, i)];
    final snap = ZoomSnapshot();
    const z = .5, at = Offset(100, 150);
    final light = await _render(_page(content), snap: snap, zoom: z, pan: at);
    expect(light, isNotEmpty);
    content = [...content, _stroke(rnd, 90, x: 400, y: 100), _stroke(rnd, 91, x: -30, y: -50)];
    final page = _page(content);
    final v = await _render(page, zoom: z, pan: at);
    expect(_diff(v, await _render(page, snap: snap, zoom: z, pan: at)), lessThan(0.002));
    final kept = Map.of(snap.liveTiles);
    // Near the edge again: the tiles stay where they are.
    content = [...content, _stroke(rnd, 92, x: 395, y: 300)];
    await _render(_page(content), snap: snap, zoom: z, pan: at);
    expect(snap.liveTiles.keys, containsAll(kept.keys));
    snap.dispose();
  });

  test('a selection dragged over a dense page shows it moved, and only its place is redrawn',
      () async {
    final rnd = Random(41);
    final all = <ContentElement>[
      for (var i = 0; i < 60; i++) _stroke(rnd, i),
      const ContentElement.text(
          id: 'txt',
          zIndex: 100,
          data: TextData(x: 60, y: 80, width: 120, height: 20, content: 'Moved')),
      const ContentElement.shape(
          id: 'shp',
          zIndex: 101,
          data: ShapeData(shapeType: 'arrow', x1: 60, y1: 120, x2: 140, y2: 160)),
    ];
    // On top, as a drag shows it.
    const ids = ['s58', 's59', 'txt', 'shp'];
    const by = Offset(20, 40);
    final snap = ZoomSnapshot();
    final page = _page(all);
    await _render(page, snap: snap, zoom: zoom, pan: pan);
    final before = Map.of(snap.liveTiles);
    const sel = LassoSelection(selectedIds: ids, bounds: Rect.zero);
    // Selecting draws no tile again.
    await _render(page, snap: snap, zoom: zoom, pan: pan, sel: sel);
    expect(snap.liveTiles.values, containsAll(before.values));

    final moved = _page([
      for (final e in all) ids.contains(e.id) ? translateElement(e, by) : e,
    ]);
    final want = await _render(moved, zoom: zoom, pan: pan);
    final got = await _render(page,
        snap: snap, zoom: zoom, pan: pan, sel: sel.copyWith(dragOffset: by));
    expect(_diff(want, got), lessThan(0.004));
    expect(before.values.where(snap.liveTiles.values.contains), isNotEmpty);
    // Dropped for good.
    expect(_diff(want, await _render(moved, snap: snap, zoom: zoom, pan: pan)),
        lessThan(0.002));
    snap.dispose();
  });

  for (final infinite in [false, true]) {
    test('tiles made in quarters end up the same (infinite: $infinite)', () async {
      final rnd = Random(43);
      var content = [for (var i = 0; i < 60; i++) _stroke(rnd, i)];
      final snap = ZoomSnapshot();
      PageData page() => infinite ? sketch(content, 'dotted') : _page(content);
      // The bitmap's corner on a whole device pixel, as a vector has no other.
      final edge = infinite ? 0 : 4;
      double whole(double v, double z) => ((v - edge * z) * _dpr).round() / _dpr + edge * z;
      Offset at(double z) => Offset(whole(pan.dx, z), whole(pan.dy, z));
      Future<Uint8List> shot(double z, {ZoomSnapshot? on}) =>
          _render(page(), snap: on, zoom: z, pan: at(z), pen: false, infinite: infinite);
      snap.bakeDue = true;
      for (var i = 0; i < 40; i++) {
        await shot(1.2, on: snap);
        if (!snap.liveWhole) snap.bakeDue = true;
      }
      expect(snap.liveTiles, isNotEmpty);
      await shot(1.5, on: snap); // zooming
      await Future<void>.delayed(ZoomSnapshot.settle * 1.5);
      // A stroke while the quarters are coming in.
      await shot(1.5, on: snap);
      content = [...content, _stroke(rnd, 99)];
      for (var i = 0; i < 200 && !snap.liveWhole; i++) {
        await shot(1.5, on: snap);
      }
      expect(snap.liveWhole, isTrue);
      expect(_diff(await shot(1.5), await shot(1.5, on: snap)), lessThan(0.002));
      snap.dispose();
    });
  }

  test('writing on while a wide stroke goes into the tiles', () async {
    final rnd = Random(47);
    var content = <ContentElement>[for (var i = 0; i < 40; i++) _stroke(rnd, i)];
    final snap = ZoomSnapshot();
    await _render(_page(content), snap: snap, zoom: zoom, pan: pan);
    for (var n = 0; n < 6; n++) {
      content = [
        ...content,
        ContentElement.stroke(
            id: 'h$n', zIndex: 200 + n * 2,
            data: StrokeData(baseWidth: 12, isHighlighter: true, toolType: 'highlighter', points: [
              for (var j = 0; j < 200; j++)
                StrokePoint(x: 190 + 180 * sin(j / 9 + n), y: 20 + j * 2.4, timestamp: j * 8),
            ])),
        _stroke(rnd, 300 + n),
      ];
      final page = _page(content);
      final want = await _render(page, zoom: zoom, pan: pan, pen: false);
      snap.bakeDue = true;
      for (var f = 0; f < 3; f++) {
        expect(_diff(want, await _render(page, snap: snap, zoom: zoom, pan: pan, pen: false)),
            lessThan(0.002), reason: 'stroke $n frame $f');
      }
    }
    snap.dispose();
  });

  test('many small erasures in one place stay right while patches pile up', () async {
    final rnd = Random(53);
    var content = <ContentElement>[
      for (var i = 0; i < 200; i++)
        _stroke(rnd, i, x: 100 + rnd.nextDouble() * 200, y: 100 + rnd.nextDouble() * 200),
    ];
    final snap = ZoomSnapshot();
    await _render(_page(content), snap: snap, zoom: 1, pan: const Offset(4, 4));
    var most = 0;
    for (var n = 0; n < 120; n++) {
      // The eraser shortens one stroke at a time.
      final at = n % content.length;
      final d = (content[at] as StrokeElement).data;
      content = [...content]
        ..[at] = ContentElement.stroke(id: 'e$n', zIndex: at, data: d.copyWith(points: d.points.sublist(4)));
      final got = await _render(_page(content), snap: snap, zoom: 1, pan: const Offset(4, 4));
      for (final p in snap.patches.values) {
        most = max(most, p.length);
      }
      if (n % 10 == 9) {
        expect(_diff(await _render(_page(content), zoom: 1, pan: const Offset(4, 4)), got),
            lessThan(0.0005), reason: 'step $n');
      }
    }
    expect(most, greaterThan(10), reason: 'patches did pile up');
    expect(most, lessThan(45));
    snap.dispose();
  });
}
