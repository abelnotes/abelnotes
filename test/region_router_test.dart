// Region router: C inputs and logits against the Python reference (fixtures:
// synthetic strokes, expected features, view sums and onnxruntime logits).

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/features/search/region_router.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

List<StrokeData> _strokes(Map<String, dynamic> u) {
  final xy = (u['xy'] as List).cast<num>();
  final st = (u['starts'] as List).cast<int>();
  return [
    for (var s = 0; s < st.length; s++)
      StrokeData(points: [
        for (var i = st[s]; i < (s + 1 < st.length ? st[s + 1] : xy.length ~/ 2); i++)
          StrokePoint(x: xy[2 * i].toDouble(), y: xy[2 * i + 1].toDouble()),
      ]),
  ];
}

void main() {
  final model = File(regionRouterAsset);
  final router = model.existsSync() ? RegionRouter.open(model.readAsBytesSync()) : null;
  final skip = router == null ? 'native engine (packages/circuit_engine/src/build) missing' : false;
  final fx = jsonDecode(File('test/fixtures/region_router/units.json').readAsStringSync())
      as Map<String, dynamic>;
  final units = (fx['units'] as List).cast<Map<String, dynamic>>();
  tearDownAll(() => router?.dispose());

  test('softmax and ranking', () {
    final p = RegionProbs.fromLogits([0, 2, 1, -1]);
    expect(p.text + p.formula + p.circuit + p.drawing, closeTo(1, 1e-9));
    expect(p.top, RegionKind.formula);
    expect(p.ranked, [RegionKind.formula, RegionKind.circuit, RegionKind.text, RegionKind.drawing]);
  });

  test('fixtures cover every class', () {
    expect({for (final u in units) u['label']}, {'text', 'formula', 'circuit', 'drawing'});
  });

  test('C features and views match the Python reference', () {
    for (final u in units) {
      final r = router!.inputs(_strokes(u))!;
      final want = (u['feats'] as List).cast<num>();
      for (var i = 0; i < 24; i++) {
        final w = want[i].toDouble();
        expect((r.feats[i] - w).abs() / math.max(1, w.abs()), lessThan(1e-5),
            reason: 'feature $i');
      }
      double sum(List<double> v) => v.fold(0.0, (a, b) => a + b);
      expect(sum(r.glob), closeTo((u['glob_sum'] as num).toDouble(), 1e-2));
      expect(sum(r.local), closeTo((u['local_sum'] as num).toDouble(), 1e-2));
    }
  }, skip: skip);

  test('C logits match onnxruntime', () {
    for (final u in units) {
      final p = router!.classify(_strokes(u))!;
      final want = RegionProbs.fromLogits(
          [for (final v in (u['logits'] as List).cast<num>()) v.toDouble()]);
      for (final k in RegionKind.values) {
        expect(p.of(k), closeTo(want.of(k), 1e-4), reason: '${u['label']} $k');
      }
      expect(p.top, want.top);
    }
  }, skip: skip);

  test('empty groups are not classified', () {
    expect(router!.classify(const []), isNull);
    expect(router.classify([const StrokeData(points: [])]), isNull);
  }, skip: skip);

  test('a single point still classifies', () {
    final p = router!.classify([
      const StrokeData(points: [StrokePoint(x: 5, y: 5)])
    ]);
    expect(p, isNotNull);
  }, skip: skip);

  test('text and formula are told apart', () {
    expect(router!.classify(_strokes(units[0]))!.text, greaterThan(0.5));
    expect(router.classify(_strokes(units[2]))!.text, lessThan(0.2));
  }, skip: skip);
}
