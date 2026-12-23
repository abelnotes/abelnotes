import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_graph.dart';
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_recognizer_service.dart';
import 'package:abelnotes/features/canvas/data/circuit_recognizer/detector.dart';
import 'package:abelnotes/features/canvas/data/ink_recognizer/model_file.dart';
import 'package:abelnotes/features/latex/circuitikz.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('recognised drawings become named parts and wires', () {
    final det = CircuitDetector.fromModelFile(ModelFile.parse(File(kBundledCircuitModelAsset).readAsBytesSync()));
    final out = Platform.environment['ABEL_TIKZ_OUT'];
    for (final name in ['mouse_rc', 'syn_bjt', 'syn_opamp', 'syn_pmos', 'syn_coil_dependent']) {
      final j = jsonDecode(File('test/fixtures/circuits/$name.json').readAsStringSync()) as Map<String, dynamic>;
      final strokes = [
        for (final s in j['strokes'] as List) Float64List.fromList([for (final v in s as List) (v as num).toDouble()])
      ];
      final r = CircuitRecognizer.run(det, strokes, (j['pageWidth'] as num).toDouble());
      final tex = circuitikz(r);
      if (out != null) File('$out/$name.tex').writeAsStringSync(tex);
      expect(tex, startsWith(r'\begin{circuitikz}'), reason: name);
      expect(r.partOf.length, r.added.length);
      expect(RegExp(r'to\[|node\[ground\]').allMatches(tex).length, r.parts.length, reason: name);
    }
  });

  test('a wire joined to a lead stops at the terminal', () {
    final r = CircuitResult({0}, [Float64List.fromList([0, 0, 120, 0]), Float64List.fromList([120, -5, 180, 5])],
        [-1, -1], 1, 0, null,
        kinds: [CircuitInk.wire, CircuitInk.body], rlen: 100, partOf: [-1, 0],
        parts: const [CircuitPart('resistor', Pt(100, 0), Pt(200, 0))]);
    final tex = circuitikz(r);
    expect(tex, contains('(0,0.07) -- (1.4,0.07);'));
    expect(tex, contains('(1.4,0.07) to[R] (2.8,0.07);'));
  });
}
