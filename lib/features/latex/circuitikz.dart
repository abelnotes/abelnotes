// A recognised circuit as CircuiTikZ source: standard symbols by name, wires as
// paths, and whatever has no standard symbol line by line, so the result always
// compiles and keeps the drawing's layout.

import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_graph.dart' show CircuitPart, Pt;
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_recognizer_service.dart';

/// CircuiTikZ's default basic length.
const _rlenCm = 1.4;

/// A label beside the circuit: LaTeX centred on a page point.
typedef CircuitLabel = ({double x, double y, String tex});

/// The `circuitikz` environment for [r]. [extra] polylines (ink near the
/// circuit that was not read) are drawn as they are.
String circuitikz(CircuitResult r,
    {List<CircuitLabel> labels = const [], List<List<Pt>> extra = const []}) {
  final k = _rlenCm / (r.rlen > 0 ? r.rlen : 50);
  final lines = [
    for (final a in r.added) [for (var i = 0; i + 1 < a.length; i += 2) Pt(a[i], a[i + 1])]
  ];
  // Origin at the lower left, on a terminal when there is one.
  final ref = [
    for (final l in lines) ...l,
    for (final l in extra) ...l,
  ];
  if (ref.isEmpty) return '';
  final x0 = ref.map((p) => p.x).reduce((a, b) => a < b ? a : b);
  final y1 = ref.map((p) => p.y).reduce((a, b) => a > b ? a : b);
  String n(double v) {
    final t = v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return t == '-0' ? '0' : t;
  }

  String at(Pt p) => '(${n((p.x - x0) * k)},${n((y1 - p.y) * k)})';
  String path(List<Pt> p) {
    final out = <String>[];
    for (final q in p.map(at)) {
      if (out.isEmpty || out.last != q) out.add(q);
    }
    return out.length < 2 ? '' : out.join(' -- ');
  }

  final wires = <String>[], body = <String>[];
  for (var i = 0; i < lines.length; i++) {
    if (i < r.partOf.length && r.partOf[i] >= 0) continue;
    final kind = i < r.kinds.length ? r.kinds[i] : CircuitInk.drawn;
    final p = path(kind == CircuitInk.wire ? _withoutLeads(lines[i], r.parts, r.rlen) : _thin(lines[i], r.rlen * 0.01));
    if (p.isEmpty) continue;
    switch (kind) {
      case CircuitInk.wire:
        wires.add('  \\draw $p;');
      case CircuitInk.body:
        body.add('  \\draw[line width=0.8pt] $p;');
      case CircuitInk.fill:
        body.add('  \\fill $p -- cycle;');
      case CircuitInk.drawn:
        body.add('  \\draw $p;');
    }
  }
  final parts = [
    for (final p in r.parts)
      if (p.kind == 'gnd')
        '  \\draw ${at(p.s)} node[ground]{};'
      else if (_bipole(p) case (final name, final reverse))
        '  \\draw ${at(reverse ? p.e : p.s)} to[$name] ${at(reverse ? p.s : p.e)};'
  ];
  final ink = [
    for (final l in extra)
      if (path(_thin(l, r.rlen * 0.01)) case final p when p.isNotEmpty) '  \\draw $p;'
  ];
  return [
    r'\begin{circuitikz}',
    ...wires,
    ...parts,
    ...body,
    ...ink,
    for (final l in labels) '  \\node at ${at(Pt(l.x, l.y))} {\$${l.tex}\$};',
    r'\end{circuitikz}',
  ].join('\n');
}

/// CircuiTikZ's name for [p], and whether it runs from its end to its start.
(String, bool)? _bipole(CircuitPart p) => switch (p.kind) {
      'resistor' => ('R', false),
      'resistor.box' => ('generic', false),
      'capacitor' => ('C', false),
      'inductor' => ('L', false),
      'switch' => ('nos', p.flip),
      'diode' => ('D', p.flip),
      'voltage.battery' => ('battery1', !p.flip),
      'voltage.dc' => (p.diamond ? 'american controlled voltage source' : 'american voltage source', !p.flip),
      'voltage.ac' => (p.diamond ? 'controlled sinusoidal voltage source' : 'sinusoidal voltage source', false),
      'current_source' => (
          p.diamond ? 'american controlled current source' : 'american current source',
          !p.forward
        ),
      _ => null,
    };

/// A wire joined to a part's lead ends inside the part: cut it back to the
/// terminal, where the symbol's own lead takes over.
List<Pt> _withoutLeads(List<Pt> line, List<CircuitPart> parts, double rlen) {
  var p = line;
  for (final atEnd in [false, true]) {
    if (atEnd) p = p.reversed.toList();
    for (final c in parts) {
      if (p.length < 2) continue;
      if (c.kind == 'gnd') {
        // The ground's stem: the wire ends where the symbol hangs.
        final onStem = (p[0].x - c.s.x).abs() < 0.02 * rlen && p[0].y > c.s.y && p[0].y - c.s.y < 0.8 * rlen;
        final i = p.indexWhere((q) => q.y <= c.s.y + 0.001);
        if (onStem && i > 0 && (p[i].x - c.s.x).abs() < 0.02 * rlen) p = [c.s, ...p.sublist(i)];
        continue;
      }
      final d = c.e - c.s, len = d.len;
      if (len == 0) continue;
      final t = (p.first - c.s).dot(d) / (len * len);
      final off = (p.first - (c.s + d * t)).len;
      if (off > 0.02 * len || t <= 0.001 || t >= 0.999) continue;
      final out = (p[1] - p[0]).dot(d) > 0 ? c.e : c.s;
      // Drop points still on the lead, then start from the terminal.
      var i = 1;
      while (i < p.length) {
        final u = (p[i] - c.s).dot(d) / (len * len);
        if ((p[i] - (c.s + d * u)).len > 0.02 * len || u < -0.001 || u > 1.001) break;
        i++;
      }
      p = [out, ...p.sublist(i)];
    }
    if (atEnd) p = p.reversed.toList();
  }
  return p;
}

/// [p] without points closer than [eps] to the line they sit on.
List<Pt> _thin(List<Pt> p, double eps) {
  if (p.length < 3) return p;
  final a = p.first, b = p.last, d = b - a, len = d.len;
  var far = 0.0, at = 0;
  for (var i = 1; i + 1 < p.length; i++) {
    final v = p[i] - a;
    final dist = len < 1e-9 ? v.len : (v.x * d.y - v.y * d.x).abs() / len;
    if (dist > far) (far, at) = (dist, i);
  }
  if (far <= eps) return [a, b];
  return [..._thin(p.sublist(0, at + 1), eps), ..._thin(p.sublist(at), eps).skip(1)];
}
