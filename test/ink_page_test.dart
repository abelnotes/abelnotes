// What the search index reads on a page of handwriting.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/features/latex/page_groups.dart';
import 'package:abelnotes/features/search/ink_page.dart';
import 'package:abelnotes/features/search/ink_text.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/engine_parity.dart';

StrokeData _moved(StrokeData s, double dx, double dy) =>
    StrokeData(points: [for (final p in s.points) StrokePoint(x: p.x + dx, y: p.y + dy)]);

void main() {
  test('only text is read, and a stop is honoured', () async {
    final net = await PageGrouper.open(File(pageGroupsAsset).readAsBytesSync());
    if (net == null) return markTestSkipped('native engine (packages/circuit_engine/src/build) missing');
    addTearDown(net.close);
    final units =
        (jsonDecode(File('test/fixtures/region_router/units.json').readAsStringSync()) as Map)['units'] as List;
    List<StrokeData> ink(int i, double dy) =>
        [for (final s in unitStrokes(units[i] as Map<String, dynamic>)) _moved(s, 0, dy)];
    final page = PageData(
      pageId: 'p',
      pageNumber: 1,
      width: 2000,
      height: 4000,
      layers: RenderingLayers(content: [
        for (final (i, s) in [...ink(0, 0), ...ink(2, 2000)].indexed) StrokeElement(id: 's$i', zIndex: i, data: s),
      ]),
    );
    final read = <InkSegment>[];
    Future<List<InkLine>> reader(InkSegment l) async {
      read.add(l);
      return [InkLine('x', l.x0, l.y0, l.x1, l.y1, const [])];
    }

    final lines = await readInkLines(page, group: net.group, read: reader);
    expect(lines, isNotEmpty);
    expect(read.every((l) => l.y0 < 1500), isTrue);
    read.clear();
    expect(await readInkLines(page, group: net.group, read: reader, turn: () async => false), isEmpty);
    expect(read, isEmpty);
  });
}
