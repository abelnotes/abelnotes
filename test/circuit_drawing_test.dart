import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_graph.dart' show Pt;
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_recognizer_service.dart';
import 'package:abelnotes/features/latex/circuit_drawing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final r = CircuitResult({0}, [
    Float64List.fromList([0, 0, 400, 0]),
    Float64List.fromList([400, 0, 400, 300, 380, 300]),
  ], [-1, -1], 1, 0, null, kinds: [CircuitInk.wire, CircuitInk.fill], rlen: 50);

  test('holds what is exported: lines, ink not read, labels', () {
    final d = CircuitDrawing(r, labels: [(x: 200, y: -80, tex: 'R_1')], extra: [
      [Pt(0, 0), Pt(-60, 20)]
    ]);
    expect([for (final (k, _) in d.lines) k], [CircuitInk.wire, CircuitInk.fill, CircuitInk.drawn]);
    for (final p in [const Offset(200, -80), const Offset(-60, 20), const Offset(400, 300)]) {
      expect(d.bounds.contains(p), isTrue);
    }
  });

  testWidgets('shrinks to the room there is, labels in their place', (t) async {
    final d = CircuitDrawing(r, labels: [(x: 200, y: 150, tex: 'R_1')]);
    await t.pumpWidget(MaterialApp(
        home: Center(child: SizedBox(width: 200, child: Center(child: CircuitView(d, color: Colors.black))))));
    expect(t.takeException(), isNull);
    final box = t.getRect(find.byType(FittedBox)), label = t.getRect(find.byType(Math));
    expect(box.width, lessThanOrEqualTo(200));
    expect((label.center - box.center).distance, lessThan(3));
  });
}
