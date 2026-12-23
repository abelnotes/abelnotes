import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/providers/canvas/page_residency.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

List<String> pages(int n) => List<String>.generate(n, (i) => 'p$i');

void main() {
  group('window', () {
    test('toLoad is the window around the viewed page, viewed first', () {
      final r = PageResidency()
        ..setOrder(pages(100))
        ..view(50);
      expect(r.toLoad(), ['p50', 'p51', 'p49', 'p52', 'p48', 'p53', 'p47']);
      for (final name in r.toLoad()) {
        r.loaded(name, 10);
      }
      expect(r.toLoad(), isEmpty);
    });

    test('window clamps at 0 and at the end', () {
      final r = PageResidency()
        ..setOrder(pages(100))
        ..view(0);
      expect(r.toLoad(), ['p0', 'p1', 'p2', 'p3']);
      r.view(99);
      expect(r.toLoad(), ['p99', 'p98', 'p97', 'p96']);
      r.view(200); // clamped into the order
      expect(r.toLoad(), ['p99', 'p98', 'p97', 'p96']);
    });

    test('moving the view makes the old window droppable', () {
      final r = PageResidency()
        ..setOrder(pages(100))
        ..view(50);
      for (final name in r.toLoad()) {
        r.loaded(name, 10);
      }
      r.view(80);
      for (final name in r.toLoad()) {
        r.loaded(name, 10);
      }
      final drops = r.toDrop();
      for (final name in ['p47', 'p48', 'p49', 'p50', 'p51', 'p52', 'p53']) {
        expect(drops, contains(name));
      }
      for (final name in ['p77', 'p78', 'p79', 'p80', 'p81', 'p82', 'p83']) {
        expect(drops, isNot(contains(name)));
      }
    });
  });

  group('pins', () {
    test('a dirty page far away is never in toDrop; after unpin it is', () {
      final r = PageResidency()
        ..setOrder(pages(100))
        ..view(50);
      r.pin('p10', 'dirty');
      r.loaded('p10', 10);
      expect(r.isPinned('p10'), isTrue);
      expect(r.toDrop(), isNot(contains('p10')));
      r.unpin('p10', 'dirty');
      expect(r.isPinned('p10'), isFalse);
      expect(r.toDrop(), contains('p10'));
    });

    test('multiple reasons keep the pin until all are removed', () {
      final r = PageResidency()..setOrder(pages(10));
      r.pin('p2', 'dirty');
      r.pin('p2', 'undo');
      r.unpin('p2', 'dirty');
      expect(r.isPinned('p2'), isTrue);
      r.unpin('p2', 'undo');
      expect(r.isPinned('p2'), isFalse);
    });
  });

  group('caps', () {
    test('maxResident evicts least recently used pages', () {
      final r = PageResidency(radius: 1, maxResident: 5)..setOrder(pages(20));
      r.view(0);
      for (final name in r.toLoad()) {
        r.loaded(name, 10);
      }
      r.view(5);
      for (final name in r.toLoad()) {
        r.loaded(name, 10);
      }
      expect(r.resident.length, 5);
      r.view(10);
      for (final name in r.toLoad()) {
        r.loaded(name, 10);
      }
      expect(r.resident.length, 8);
      // toLoad visits p5 before p4, so LRU eviction order is p0, p1, p5.
      expect(r.toDrop(), ['p0', 'p1', 'p5']);
    });

    test('pinned pages are allowed above the cap', () {
      final r = PageResidency(radius: 1, maxResident: 5)..setOrder(pages(20));
      r.view(0);
      for (final name in r.toLoad()) {
        r.loaded(name, 10);
      }
      r.view(5);
      for (final name in r.toLoad()) {
        r.loaded(name, 10);
      }
      r.view(10);
      for (final name in r.toLoad()) {
        r.loaded(name, 10);
      }
      for (final name in r.toDrop()) {
        r.dropped(name);
      }
      r.pin('p2', 'dirty');
      r.loaded('p2', 10); // 6 resident, cap is 5
      final drops = r.toDrop();
      expect(drops, isNot(contains('p2')));
      expect(r.resident.length, 6); // pinned excess tolerated
    });

    test('maxPoints triggers drops under maxResident', () {
      final r = PageResidency(radius: 1, maxResident: 24, maxPoints: 50)
        ..setOrder(pages(20));
      r.view(5);
      r.loaded('p4', 10);
      r.loaded('p5', 10);
      r.loaded('p6', 10);
      r.loaded('p0', 100); // outside the window, heavy
      expect(r.residentPoints, 130);
      expect(r.toDrop(), ['p0']); // point cap alone forces it out
    });
  });

  group('costs', () {
    test('pagePointCount counts stroke points, other elements count 1', () {
      const page = PageData(
        pageId: 'a',
        pageNumber: 0,
        width: 100,
        height: 100,
        layers: RenderingLayers(content: [
          ContentElement.stroke(
            id: 's1',
            zIndex: 0,
            data: StrokeData(points: [
              StrokePoint(x: 0, y: 0),
              StrokePoint(x: 1, y: 1),
              StrokePoint(x: 2, y: 2),
            ]),
          ),
          ContentElement.stroke(
            id: 's2',
            zIndex: 1,
            data: StrokeData(points: [
              StrokePoint(x: 0, y: 0),
              StrokePoint(x: 1, y: 1),
              StrokePoint(x: 2, y: 2),
              StrokePoint(x: 3, y: 3),
            ]),
          ),
          ContentElement.text(
            id: 't1',
            zIndex: 2,
            data: TextData(x: 0, y: 0, width: 10, height: 10, content: 'hi'),
          ),
        ]),
      );
      expect(pagePointCount(page), 8);
    });

    test('dropped() removes from resident and residentPoints', () {
      final r = PageResidency()..setOrder(pages(10));
      r.loaded('p3', 25);
      expect(r.resident, {'p3'});
      expect(r.residentPoints, 25);
      r.dropped('p3');
      expect(r.resident, isEmpty);
      expect(r.residentPoints, 0);
    });

    test('setOrder losing a resident page makes it droppable', () {
      final r = PageResidency()
        ..setOrder(pages(10))
        ..view(0);
      r.loaded('p0', 5);
      r.loaded('gone', 5);
      r.setOrder(pages(5)); // 'gone' is no longer in the notebook
      expect(r.resident, contains('gone')); // not dropped automatically
      expect(r.toDrop(), contains('gone'));
    });
  });
}
