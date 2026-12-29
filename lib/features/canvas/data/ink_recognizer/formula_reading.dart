// How a formula is put to the model.
//
// The model reads strokes in the order they come and scales the whole ink to
// one height. Two things then go wrong on real notes: an index added later
// arrives after everything else, and in a tall formula each letter is small.
// So the same ink is read in more than one way and the reading the model is
// surest of wins:
//  - as written;
//  - part by part from left to right, each part as written;
//  - with every fraction read on its own, above and below its bar, and a letter
//    standing in for it in the rest of the formula.

import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:abelnotes/shared/models/notebook_format.dart';

typedef Ink = List<StrokeData>;

/// What a model made of some ink: its text, the probability of its least
/// certain token, and the sum of the log probabilities of all [tokens].
typedef Reading = ({String latex, double least, double sum, int tokens});

/// Null when there is no ink to read.
typedef ReadOnce = Reading? Function(Ink ink);

double _mean(Reading r) => r.sum / r.tokens;

Reading? _surer(Reading? a, Reading? b) => a == null || (b != null && _mean(b) > _mean(a)) ? b : a;

/// The surest reading of [ink].
Reading? readFormula(Ink ink, ReadOnce read) {
  final s = withoutPointers(ink);
  final first = read(s);
  // Then another way never read better (259 formulas, 2026-12).
  if (first != null && first.least > 0.7) return first;
  final whole = _readWhole(s, read, first);
  if (fractions(s).isEmpty) return whole;
  // The second letter only where the first was not read back.
  return _surer(whole, _readFractions(s, read, _standIns[0]) ?? _readFractions(s, read, _standIns[1]));
}

Reading? _readWhole(Ink ink, ReadOnce read, [Reading? first]) {
  final other = leftToRight(ink);
  final same = [for (var i = 0; i < ink.length; i++) identical(ink[i], other[i])].every((e) => e);
  first ??= read(ink);
  return same ? first : _surer(first, read(other));
}

Rect _box(StrokeData d) {
  var r = Rect.fromLTWH(d.points.first.x, d.points.first.y, 0, 0);
  for (final p in d.points) {
    r = Rect.fromLTRB(math.min(r.left, p.x), math.min(r.top, p.y), math.max(r.right, p.x), math.max(r.bottom, p.y));
  }
  return r;
}

/// The usual height of a letter among [boxes]; null for dashes alone.
double? _letter(List<Rect> boxes) {
  final h = [for (final r in boxes) if (r.height > 0.5 * r.width) r.height]..sort();
  return h.isEmpty ? null : h[h.length ~/ 2];
}

/// [ink] without the lines that lead to it from the row above ("this comes
/// from there"): upright, longer than a letter, and mostly over all the rest.
Ink withoutPointers(Ink ink) {
  if (ink.length < 3) return ink;
  final b = [for (final d in ink) _box(d)];
  bool pointer(int i) {
    if (b[i].width > 0.2 * b[i].height) return false;
    final others = [for (var k = 0; k < b.length; k++) if (k != i) b[k]], h = _letter(others);
    return h != null &&
        b[i].height > 1.5 * h &&
        others.map((r) => r.top).reduce(math.min) - b[i].top > 0.7 * b[i].height;
  }

  return [for (var i = 0; i < ink.length; i++) if (!pointer(i)) ink[i]];
}

/// [ink] in parts that do not overlap seen from above, left to right; the
/// strokes of a part stay as written, a fraction being one part.
Ink leftToRight(Ink ink) {
  final b = [for (final d in ink) _box(d)];
  final order = [for (var i = 0; i < ink.length; i++) i]..sort((x, y) => b[x].left.compareTo(b[y].left));
  final parts = <List<int>>[];
  var right = double.negativeInfinity;
  for (final i in order) {
    final lean = 0.12 * math.min(b[i].width, 40);
    if (parts.isEmpty || b[i].left + lean >= right) {
      parts.add([i]);
      right = b[i].right - lean;
    } else {
      parts.last.add(i);
      right = math.max(right, b[i].right - lean);
    }
  }
  return [for (final p in parts) for (final i in p..sort()) ink[i]];
}

/// A fraction: the stroke that is its bar, those above and those below.
typedef Fraction = ({int bar, List<int> above, List<int> below});

/// The outermost fractions of [ink].
List<Fraction> fractions(Ink ink) {
  final b = [for (final d in ink) _box(d)], letter = _letter(b);
  if (letter == null) return const [];
  final h = letter;
  final flat = [
    for (var i = 0; i < b.length; i++)
      if (b[i].width > 0.5 * h && b[i].height < 0.25 * b[i].width) i
  ]..sort((x, y) => b[y].width.compareTo(b[x].width));
  final used = <int>{}, out = <Fraction>[];

  /// The ink on one side of bar [i].
  List<int> side(int i, {required bool above}) {
    final bar = b[i], y = bar.center.dy;
    double near(int k) => above ? y - b[k].bottom : b[k].top - y;
    double far(int k) => above ? y - b[k].top : b[k].bottom - y;
    bool on(int k) => k != i && !used.contains(k) && near(k) > -0.3 * h && (near(k) + far(k)) / 2 > 0.1 * h;
    final over = [
      for (var k = 0; k < b.length; k++)
        if (on(k) && b[k].center.dx > bar.left - 0.15 * h && b[k].center.dx < bar.right + 0.15 * h) k
    ]..sort((p, q) => near(p).compareTo(near(q)));
    // Up to a gap taller than a letter.
    final got = <int>[];
    var edge = 0.0;
    for (final k in over) {
      if (near(k) - edge > 1.6 * h) break;
      got.add(k);
      edge = math.max(edge, far(k));
    }
    if (got.isEmpty) return got;
    // Writing that runs past an end of the bar, unless something stands there
    // at the bar's own level.
    var all = got.map((k) => b[k]).reduce((p, q) => p.expandToInclude(q));
    final top = all.top, bottom = all.bottom;
    bool blocked(int k) {
      final away = b[k].center.dx - bar.center.dx;
      return [for (var q = 0; q < b.length; q++) q].any((q) {
        final to = b[q].center.dx - bar.center.dx;
        return q != i && b[q].top < y && b[q].bottom > y && to * away > 0 && to.abs() < away.abs() &&
            to.abs() > bar.width / 2 - 0.2 * h;
      });
    }

    for (var more = true; more;) {
      more = false;
      for (var k = 0; k < b.length; k++) {
        if (got.contains(k) || !on(k) || near(k) < 0.02 * h || b[k].bottom < top || b[k].top > bottom) continue;
        if (math.max(b[k].left - all.right, all.left - b[k].right) > 0.5 * h || blocked(k)) continue;
        got.add(k);
        all = all.expandToInclude(b[k]);
        more = true;
      }
    }
    return got..sort();
  }

  for (final i in flat) {
    if (used.contains(i)) continue;
    // The dashes of an equals sign are no fraction.
    bool dashes(List<int> v) => v.every((k) => b[k].height < 0.3 * h && b[k].width > 0.4 * b[i].width);
    final above = side(i, above: true), below = side(i, above: false);
    if (above.isEmpty || below.isEmpty || dashes(above) || dashes(below)) continue;
    used
      ..add(i)
      ..addAll(above)
      ..addAll(below);
    out.add((bar: i, above: above, below: below));
  }
  return out;
}

/// Letters standing in for a fraction, drawn in a box of one by one. Straight
/// capitals the model reads back best, and rare enough beside fractions: one
/// that is really there changes the count, and the reading is dropped.
const _standIns = <({String letter, List<List<(double, double)>> lines})>[
  (letter: 'N', lines: [[(-0.4, 0.5), (-0.4, -0.5), (0.4, 0.5), (0.4, -0.5)]]),
  (letter: 'A', lines: [[(-0.4, 0.5), (0, -0.5), (0.4, 0.5)], [(-0.2, 0.1), (0.2, 0.1)]]),
];

Reading? _readFractions(Ink ink, ReadOnce read, ({String letter, List<List<(double, double)>> lines}) standIn) {
  final found = fractions(ink);
  if (found.isEmpty) return _readWhole(ink, read);
  final b = [for (final d in ink) _box(d)], h = _letter(b)!;
  found.sort((p, q) => b[p.bar].center.dx.compareTo(b[q.bar].center.dx));
  final latex = <String>[], inside = <int>{}, letters = <int, Ink>{};
  var least = 1.0, sum = 0.0, tokens = 0;
  void count(Reading r) {
    least = math.min(least, r.least);
    sum += r.sum;
    tokens += r.tokens;
  }

  for (final f in found) {
    final above = _readFractions([for (final k in f.above) ink[k]], read, standIn);
    final below = _readFractions([for (final k in f.below) ink[k]], read, standIn);
    if (above == null || below == null) return null;
    count(above);
    count(below);
    latex.add('\\frac{${above.latex}}{${below.latex}}');
    inside
      ..add(f.bar)
      ..addAll(f.above)
      ..addAll(f.below);
    final at = b[f.bar].center;
    letters[f.bar] = [
      for (final l in standIn.lines)
        StrokeData(points: [for (final (x, y) in l) StrokePoint(x: at.dx + 1.3 * h * x, y: at.dy + 1.5 * h * y)])
    ];
  }
  if (found.length == 1 && inside.length == ink.length) {
    return (latex: latex.single, least: least, sum: sum, tokens: tokens);
  }
  final rest = _readWhole([
    for (var i = 0; i < ink.length; i++)
      if (letters[i] case final l?) ...l else if (!inside.contains(i)) ink[i]
  ], read);
  if (rest == null) return null;
  final around = rest.latex.split(standIn.letter);
  if (around.length != found.length + 1) return null;
  count(rest);
  final text = StringBuffer(around.first);
  for (var i = 0; i < found.length; i++) {
    text
      ..write(latex[i])
      ..write(around[i + 1].trimLeft());
  }
  return (latex: '$text', least: least, sum: sum, tokens: tokens);
}
