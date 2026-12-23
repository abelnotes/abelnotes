// Written text as the line reader wants it: one line at a time, and a long or
// slanting line in pieces cut between words. A line is scaled to a fixed
// height, so one that climbs across the page would reach the reader tiny.

import 'dart:math' as math;

import 'package:abelnotes/features/search/ink_text.dart' show InkSegment;
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Wider than this many times its height, a line is cut if a word gap allows.
/// Short pieces read much worse than the whole line: this is for very long ones.
const _maxAspect = 8;

/// A gap between words, in letter heights: spaced capitals stay together.
const _wordGap = 0.6;

/// Middles of letters farther apart than this (in letter heights) are two rows.
const _rowGap = 0.65;

/// What a line says and how sure its letters are, 0 to 1 on average.
typedef ReadText = ({String text, double sure});
typedef LineReader = Future<ReadText?> Function(InkSegment line);

typedef _Span = ({StrokeData s, double x0, double y0, double x1, double y1});

_Span _span(StrokeData s) {
  var x0 = double.infinity, y0 = double.infinity, x1 = -double.infinity, y1 = -double.infinity;
  for (final p in s.points) {
    x0 = math.min(x0, p.x);
    x1 = math.max(x1, p.x);
    y0 = math.min(y0, p.y);
    y1 = math.max(y1, p.y);
  }
  return (s: s, x0: x0, y0: y0, x1: x1, y1: y1);
}

InkSegment _segment(List<_Span> v) => InkSegment([for (final e in v) e.s], v.map((e) => e.x0).reduce(math.min),
    v.map((e) => e.y0).reduce(math.min), v.map((e) => e.x1).reduce(math.max), v.map((e) => e.y1).reduce(math.max));

/// The lines written in [strokes], top to bottom, each in pieces left to right.
List<List<InkSegment>> textLines(List<StrokeData> strokes) {
  final all = [
    for (final s in strokes)
      if (s.points.isNotEmpty) _span(s)
  ];
  if (all.isEmpty) return const [];
  final heights = [for (final e in all) e.y1 - e.y0]..sort();
  final letter = math.max(heights[heights.length * 3 ~/ 4], 1e-3);
  final rows = _rows(all, heights[heights.length ~/ 2], letter);
  return [for (final r in rows) _pieces(r, letter)];
}

/// Rows of [all]: the slope that stacks the letters best, then the empty bands
/// between their middles. Dots, accents and long tails say nothing about where
/// a row is; they join the nearest one.
List<List<_Span>> _rows(List<_Span> all, double usual, double letter) {
  final body = [
    for (final e in all)
      if (e.y1 - e.y0 >= 0.5 * usual && e.y1 - e.y0 <= 1.8 * usual) e
  ];
  if (body.length < 2) return [all];
  final left = all.map((e) => e.x0).reduce(math.min), width = all.map((e) => e.x1).reduce(math.max) - left;
  double mid(_Span e, double slope) => (e.y0 + e.y1) / 2 - slope * ((e.x0 + e.x1) / 2 - left);
  var slope = 0.0, best = -1.0;
  for (var k = 0; k <= 24; k++) {
    final t = (k.isEven ? k : -k - 1) ~/ 2 * 0.015; // level first, so ties stay level
    // A slope is only seen on a block wider than a word.
    if (t != 0 && width * t.abs() > 0.5 * width * width / (6 * letter)) continue;
    var near = 0.0;
    final m = [for (final e in body) mid(e, t)];
    for (var i = 0; i < m.length; i++) {
      for (var j = 0; j < i; j++) {
        final d = (m[i] - m[j]) / (0.25 * letter);
        near += math.exp(-d * d);
      }
    }
    if (near > best * 1.02) {
      best = near;
      slope = t;
    }
  }
  final sorted = [...body]..sort((a, b) => mid(a, slope).compareTo(mid(b, slope)));
  final rows = [
    <_Span>[sorted.first]
  ];
  for (var i = 1; i < sorted.length; i++) {
    if (mid(sorted[i], slope) - mid(sorted[i - 1], slope) > _rowGap * letter) rows.add([]);
    rows.last.add(sorted[i]);
  }
  final at = [for (final r in rows) (r.map((e) => mid(e, slope)).toList()..sort())[r.length ~/ 2]];
  final seen = Set<StrokeData>.identity()..addAll([for (final e in body) e.s]);
  for (final e in all) {
    if (seen.contains(e.s)) continue;
    var to = 0, far = double.infinity;
    for (var r = 0; r < rows.length; r++) {
      final near = rows[r].map((o) => math.max(0.0, math.max(o.x0, e.x0) - math.min(o.x1, e.x1))).reduce(math.min);
      final y = slope * ((e.x0 + e.x1) / 2 - left) + at[r];
      final d = math.max(0.0, math.max(e.y0 - y, y - e.y1)) + 0.2 * near + 0.1 * ((e.y0 + e.y1) / 2 - y).abs();
      if (d < far) {
        far = d;
        to = r;
      }
    }
    rows[to].add(e);
  }
  final order = {for (var i = 0; i < all.length; i++) all[i].s: i};
  for (final r in rows) {
    r.sort((a, b) => order[a.s]!.compareTo(order[b.s]!));
  }
  return rows;
}

List<InkSegment> _pieces(List<_Span> row, double letter) {
  final s = _segment(row);
  final order = {for (var i = 0; i < row.length; i++) row[i].s: i};
  if (s.x1 - s.x0 <= _maxAspect * math.max(s.y1 - s.y0, letter)) return [s];
  final v = [...row]..sort((a, b) => a.x0.compareTo(b.x0));
  var cut = -1, best = 0.0, reach = v.first.x1;
  for (var i = 1; i < v.length; i++) {
    final gap = v[i].x0 - reach;
    if (gap > _wordGap * letter) {
      // The widest gap, the middle of the line preferred.
      final at = ((v[i].x0 + reach) / 2 - s.x0) / (s.x1 - s.x0), w = math.min(gap, 2 * letter) * at * (1 - at);
      if (w > best) {
        best = w;
        cut = i;
      }
    }
    reach = math.max(reach, v[i].x1);
  }
  if (cut < 0) return [s];
  List<_Span> written(Iterable<_Span> p) => p.toList()..sort((a, b) => order[a.s]!.compareTo(order[b.s]!));
  return [..._pieces(written(v.take(cut)), letter), ..._pieces(written(v.skip(cut)), letter)];
}

/// What [strokes] say, read with [read] piece by piece; null when nothing was.
Future<ReadText?> readText(List<StrokeData> strokes, LineReader read) async {
  final lines = <String>[];
  var sure = 0.0, letters = 0;
  for (final l in textLines(strokes)) {
    final words = <String>[];
    for (final p in l) {
      final r = await read(p);
      final t = r?.text.trim() ?? '';
      if (t.isEmpty) continue;
      words.add(t);
      sure += r!.sure * t.length;
      letters += t.length;
    }
    if (words.isNotEmpty) lines.add(words.join(' '));
  }
  return lines.isEmpty ? null : (text: lines.join('\n'), sure: sure / letters);
}
