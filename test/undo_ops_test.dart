// Undo and redo take back element operations, not page snapshots: what
// another device merged in since a local step survives its undo.

import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/core/providers/canvas/undo_ops.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

ContentElement _line(String id, double y, {int z = 0}) => ContentElement.stroke(
      id: id,
      zIndex: z,
      data: StrokeData(
          points: [StrokePoint(x: 10, y: y), StrokePoint(x: 100, y: y)]),
    );

PageData _page(String id, List<ContentElement> content) => PageData(
      pageId: id,
      pageNumber: 1,
      width: 595,
      height: 842,
      layers: RenderingLayers(content: content),
    );

PageData _with(PageData p, List<ContentElement> content) =>
    p.copyWith(layers: p.layers.copyWith(content: content));

List<String> _ids(PageData? p) => [for (final e in p!.layers.content) e.id];

double _y(PageData p, String id) => p.layers.content
    .map((e) => e.mapOrNull(stroke: (s) => s))
    .firstWhere((s) => s?.id == id)!
    .data
    .points
    .first
    .y;

CanvasState _state(Map<String, PageData> pages) {
  final now = DateTime(2026);
  return CanvasState(
    metadata: NotebookMetadata(id: 'n', title: 't', createdAt: now, modifiedAt: now),
    document: DocumentStructure(notebookId: 'n', pages: [
      for (final e in pages.entries)
        PageEntry(pageId: e.value.pageId, pageNumber: 1, fileName: e.key),
    ]),
    pages: pages,
    remotePath: '',
  );
}

void main() {
  group('revertStep', () {
    final a = _line('a', 10), b = _line('b', 20), c = _line('c', 30);
    final base = _page('p', [a, b, c]);

    test('an added element is removed, others kept', () {
      final after = _with(base, [a, b, c, _line('x', 40)]);
      final now = _with(after, [...after.layers.content, _line('r', 50)]);
      expect(_ids(revertStep(now, from: after, to: base)), ['a', 'b', 'c', 'r']);
    });

    test('an added element changed elsewhere since stays', () {
      final after = _with(base, [a, b, c, _line('x', 40)]);
      final now = _with(base, [a, b, c, _line('x', 99)]);
      expect(_ids(revertStep(now, from: after, to: base)), ['a', 'b', 'c', 'x']);
    });

    test('an erased element comes back next to its neighbour', () {
      final after = _with(base, [a, c]);
      final now = _with(base, [a, c, _line('r', 50)]);
      expect(_ids(revertStep(now, from: after, to: base)), ['a', 'b', 'c', 'r']);
    });

    test('a moved element goes back unless changed or deleted since', () {
      final after = _with(base, [a, _line('b', 200), c]);
      expect(_y(revertStep(after, from: after, to: base), 'b'), 20);
      final movedAgain = _with(base, [a, _line('b', 300), c]);
      expect(_y(revertStep(movedAgain, from: after, to: base), 'b'), 300);
      final deleted = _with(base, [a, c]);
      expect(_ids(revertStep(deleted, from: after, to: base)), ['a', 'c']);
    });

    test('a stroke that came back through the server is still the step\'s',
        () {
      final mine = ContentElement.stroke(
          id: 'm',
          zIndex: 3,
          data: StrokeData(points: [
            for (var i = 0; i < 20; i++)
              StrokePoint(
                  x: 10.123456 + i, y: 20.987654, pressure: 0.3333333, timestamp: 1700000000123 + i),
          ]));
      final after = _with(base, [a, b, c, mine]);
      final pulled = decodePageBytes(encodePageBytes(after));
      expect(_ids(revertStep(pulled, from: after, to: base)), ['a', 'b', 'c']);
      expect(sameOnTheWire(mine, _line('m', 20)), isFalse);
    });

    test('page fields go back only where the step left them', () {
      final after = base.copyWith(
          layers: base.layers
              .copyWith(background: const BackgroundLayer(type: 'grid')),
          assetReferences: ['img1']);
      final resizedElsewhere = after.copyWith(width: 420);
      final r = revertStep(resizedElsewhere, from: after, to: base);
      expect(r.layers.background.type, base.layers.background.type);
      expect(r.width, 420);
      expect(r.assetReferences, isEmpty);
    });
  });

  group('editor', () {
    late ProviderContainer c;
    late CanvasNotifier n;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      c = ProviderContainer();
      n = c.read(canvasProvider.notifier);
    });
    tearDown(() => c.dispose());

    PageData cur([String f = 'p1.json']) => c.read(canvasProvider)!.pages[f]!;

    void draw(String id, double y, [String f = 'p1.json']) {
      final s = n.state!;
      final page = s.pages[f]!;
      n.commitPageEdit(s, f, _with(page, [...page.layers.content, _line(id, y)]),
          undoOf: page);
    }

    /// What a pull merge does: seal the open steps, then swap the pages.
    void merge(PageData Function(PageData) remote, [String f = 'p1.json']) {
      final s = n.state!;
      n.state = s.copyWith(
          pages: {...s.pages, f: remote(s.pages[f]!)},
          undoStack: CanvasNotifier.sealForMergeForTest(s.undoStack, s.pages),
          redoStack: CanvasNotifier.sealForMergeForTest(s.redoStack, s.pages));
    }

    test('A draws, B\'s stroke arrives, A undoes: B\'s stroke survives', () {
      n.state = _state({'p1.json': _page('p1', [_line('a', 10)])});
      draw('mine', 40);
      merge((p) => _with(p, [...p.layers.content, _line('theirs', 70)]));
      n.undo();
      expect(_ids(cur()), ['a', 'theirs']);
      expect(c.read(canvasProvider)!.isDirty, isTrue);
      n.redo();
      expect(_ids(cur()), unorderedEquals(['a', 'theirs', 'mine']));
      n.undo();
      expect(_ids(cur()), ['a', 'theirs']);
    });

    test('several local steps around a merge undo in order', () {
      n.state = _state({'p1.json': _page('p1', [])});
      draw('m1', 10);
      draw('m2', 20);
      merge((p) => _with(p, [...p.layers.content, _line('t', 70)]));
      draw('m3', 30);
      n.undo();
      n.undo();
      expect(_ids(cur()), ['m1', 't']);
      n.undo();
      expect(_ids(cur()), ['t']);
      expect(n.canUndo, isFalse);
      n.redo();
      n.redo();
      n.redo();
      expect(_ids(cur()), unorderedEquals(['m1', 'm2', 't', 'm3']));
    });

    test('an element deleted elsewhere does not come back through undo', () {
      n.state = _state({'p1.json': _page('p1', [_line('a', 10), _line('b', 20)])});
      n.startDragElement('b');
      n.moveElement('b', const Offset(0, 100));
      merge((p) => _with(p, [_line('a', 10)]));
      n.undo();
      expect(_ids(cur()), ['a']);
    });

    test('an erase is undone next to the other device\'s new stroke', () {
      n.state = _state({'p1.json': _page('p1', [_line('a', 10), _line('b', 20)])});
      n.deleteElement('b');
      merge((p) => _with(p, [...p.layers.content, _line('theirs', 70)]));
      n.undo();
      expect(_ids(cur()), ['a', 'b', 'theirs']);
    });

    test('a drag cut by a merge is undone whole', () {
      n.state = _state({'p1.json': _page('p1', [_line('a', 10)])});
      n.startDragElement('a');
      n.moveElement('a', const Offset(0, 50));
      merge((p) => _with(p, [...p.layers.content, _line('theirs', 70)]));
      n.moveElement('a', const Offset(0, 50));
      expect(_y(cur(), 'a'), 110);
      n.undo();
      expect(_y(cur(), 'a'), 10);
      expect(_ids(cur()), ['a', 'theirs']);
      n.redo();
      expect(_y(cur(), 'a'), 110);
    });

    test('a grouped all-pages paper change keeps merged strokes', () {
      n.state = _state({
        'p1.json': _page('p1', [_line('a', 10)]),
        'p2.json': _page('p2', []),
      });
      final paper = cur().layers.background;
      n.setPaperType(PaperType.grid, allPages: true);
      merge((p) => _with(p, [...p.layers.content, _line('theirs', 70)]),
          'p2.json');
      n.undo();
      expect(cur().layers.background, paper);
      expect(cur('p2.json').layers.background, paper);
      expect(_ids(cur('p2.json')), ['theirs']);
    });

    test('undo of a local stroke keeps a resize made elsewhere', () {
      n.state = _state({'p1.json': _page('p1', [])});
      draw('mine', 40);
      merge((p) => p.copyWith(width: 420));
      n.undo();
      expect(_ids(cur()), isEmpty);
      expect(cur().width, 420);
    });

    test('without merges undo and redo restore the exact pages', () {
      final start = _page('p1', [_line('a', 10)]);
      n.state = _state({'p1.json': start});
      draw('m', 20);
      final drawn = cur();
      n.undo();
      expect(identical(cur(), start), isTrue);
      n.redo();
      expect(identical(cur(), drawn), isTrue);
    });
  });
}
