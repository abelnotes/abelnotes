// A recognised circuit as it will look in the exported document, for the review.

import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_graph.dart' show Pt;
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_recognizer_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import 'circuitikz.dart' show CircuitLabel;

/// What `circuitikz` writes out, in page points: the tidied symbols and wires,
/// the ink near them that was not read, and the labels.
class CircuitDrawing {
  CircuitDrawing(CircuitResult r, {this.labels = const [], List<List<Pt>> extra = const []})
      : rlen = r.rlen > 0 ? r.rlen : 50,
        lines = [
          for (final (i, a) in r.added.indexed)
            (
              i < r.kinds.length ? r.kinds[i] : CircuitInk.drawn,
              [for (var k = 0; k + 1 < a.length; k += 2) Offset(a[k], a[k + 1])]
            ),
          for (final l in extra) (CircuitInk.drawn, [for (final p in l) Offset(p.x, p.y)]),
        ];

  /// The length of a symbol.
  final double rlen;
  final List<(CircuitInk, List<Offset>)> lines;
  final List<CircuitLabel> labels;

  late final Rect bounds = () {
    final all = [for (final (_, l) in lines) ...l, for (final l in labels) Offset(l.x, l.y)];
    if (all.isEmpty) return Rect.zero;
    return all.fold(all.first & Size.zero, (r, p) => r.expandToInclude(p & Size.zero)).inflate(0.45 * rlen);
  }();
}

/// [drawing] in [color], no wider than there is room for.
class CircuitView extends StatelessWidget {
  const CircuitView(this.drawing, {super.key, required this.color});
  final CircuitDrawing drawing;
  final Color color;

  /// A symbol's length on screen, beside formulas at 18.
  static const _symbol = 52.0;

  @override
  Widget build(BuildContext context) {
    final k = _symbol / drawing.rlen, b = drawing.bounds;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: b.width * k,
        height: b.height * k,
        child: CustomPaint(
          painter: _CircuitPainter(drawing, color, k),
          child: Stack(clipBehavior: Clip.none, children: [
            for (final l in drawing.labels)
              Positioned(
                left: (l.x - b.left) * k,
                top: (l.y - b.top) * k,
                child: FractionalTranslation(
                  translation: const Offset(-0.5, -0.5),
                  child: Math.tex(
                    l.tex,
                    mathStyle: MathStyle.text,
                    textStyle: TextStyle(fontSize: 16, color: color),
                    onErrorFallback: (_) => Text(l.tex, style: TextStyle(fontSize: 13, color: color)),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _CircuitPainter extends CustomPainter {
  _CircuitPainter(this.drawing, this.color, this.scale);
  final CircuitDrawing drawing;
  final Color color;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final o = drawing.bounds.topLeft;
    for (final (kind, line) in drawing.lines) {
      if (line.length < 2) continue;
      final fill = kind == CircuitInk.fill;
      canvas.drawPath(
        Path()..addPolygon([for (final p in line) (p - o) * scale], fill),
        Paint()
          ..color = color
          ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = kind == CircuitInk.body ? 1.8 : 1.1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_CircuitPainter old) => old.drawing != drawing || old.color != color || old.scale != scale;
}
