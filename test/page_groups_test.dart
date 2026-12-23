import 'dart:ffi';
import 'dart:io';

import 'package:abelnotes/features/canvas/data/circuit_recognizer/native_engine_ffi.dart' show circuitEngineLibrary;
import 'package:abelnotes/features/latex/page_groups.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';

/// A word of [n] letters 10 high at ([x], [y]).
List<StrokeData> _word(double x, double y, int n) => [
      for (var i = 0; i < n; i++)
        StrokeData(points: [
          StrokePoint(x: x + 9 * i, y: y),
          StrokePoint(x: x + 9 * i + 4, y: y + 10),
          StrokePoint(x: x + 9 * i + 8, y: y),
        ])
    ];

typedef _Cut = int Function(int, int, Pointer<Int32>, Pointer<Float>, double, Pointer<Int32>);

void main() {
  final lib = circuitEngineLibrary();
  final skip = lib == null ? 'native engine (packages/circuit_engine/src/build) missing' : false;
  late PageGrouper grouper;
  if (lib != null) {
    setUpAll(() async => grouper = (await PageGrouper.open(File(pageGroupsAsset).readAsBytesSync()))!);
    tearDownAll(() => grouper.close());
  }

  test('every stroke lands in exactly one group', () async {
    final ink = [..._word(50, 100, 6), ..._word(120, 100, 5), ..._word(50, 400, 7), ..._word(400, 700, 4)];
    final groups = await grouper.group(ink);
    expect([for (final g in groups) ...g.ids]..sort(), [for (var i = 0; i < ink.length; i++) i]);
    for (final g in groups) {
      expect(g.probs.reduce((a, b) => a + b), closeTo(1, 1e-6));
    }
  }, skip: skip);

  test('one stroke, or none', () async {
    expect(await grouper.group([]), isEmpty);
    expect((await grouper.group(_word(0, 0, 1))).single.ids, [0]);
    expect([for (final g in await grouper.group(_word(0, 0, 2))) ...g.ids]..sort(), [0, 1]);
  }, skip: skip);

  test('ink far apart is never one block', () async {
    final ink = [..._word(50, 100, 6), ..._word(50, 700, 6)];
    final groups = await grouper.group(ink);
    expect(groups.where((g) => g.ids.any((i) => i < 6) && g.ids.any((i) => i >= 6)), isEmpty);
  }, skip: skip);

  test('the cut joins by the sum of what the members say', () {
    // 0-1 sure together, 1-2 a little together, 0-2 sure apart: 2 stays out.
    final cut = lib!
        .lookupFunction<Int32 Function(Int32, Int32, Pointer<Int32>, Pointer<Float>, Float, Pointer<Int32>), _Cut>(
            'ce_pages_cut');
    using((a) {
      final near = a<Int32>(6)..asTypedList(6).setAll(0, [1, 2, 0, 2, 0, 1]);
      final same = a<Float>(6)..asTypedList(6).setAll(0, [5, -6, 5, 1, -6, 1]);
      final ids = a<Int32>(3);
      expect(cut(3, 2, near, same, 0, ids), 0);
      expect(ids.asTypedList(3), [0, 0, 2]);
    });
  }, skip: skip);
}
