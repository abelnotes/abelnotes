// Reads a whole page: a small net cuts the ink into blocks and says what each
// one is, then each block goes to its reader; what nothing reads stays a picture.

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:abelnotes/core/render/render_engine.dart' show shapeOutline;
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_graph.dart' show Pt;
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_recognizer_service.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'circuit_drawing.dart';
import 'circuitikz.dart';
import 'page_groups.dart';
import 'text_lines.dart';

typedef FormulaReader = Future<({String latex, double confidence})?> Function(List<StrokeData> strokes);

/// The recognizers a page needs; one that cannot run returns null.
class PageReaders {
  const PageReaders({required this.group, required this.circuit, required this.formula, required this.text});
  final Future<List<StrokeGroup>> Function(List<StrokeData> strokes) group;
  final Future<CircuitResult?> Function(List<StrokeData> strokes, double pageWidth) circuit;
  final FormulaReader formula;
  final LineReader text;
}

sealed class PageBlock {
  const PageBlock(this.box, [this.ids = const {}]);
  final Rect box;

  /// The elements it was read from.
  final Set<String> ids;
}

class TextBlock extends PageBlock {
  const TextBlock(Rect box, this.text, {this.typed = false, this.size = 0, this.data, this.unsure = false, Set<String> ids = const {}})
      : super(box, ids);
  final String text;

  /// The element it was typed in, with its formatting.
  final TextData? data;

  /// Some of its letters were close to a guess.
  final bool unsure;

  /// Typed on the page, not read from ink.
  final bool typed;
  final double size;
}

class FormulaBlock extends PageBlock {
  const FormulaBlock(Rect box, this.latex, {this.unsure = false, Set<String> ids = const {}}) : super(box, ids);
  final String latex;

  /// Some symbol was close to a guess: the document asks for a check.
  final bool unsure;
}

class CircuitBlock extends PageBlock {
  const CircuitBlock(Rect box, this.tikz, [Set<String> ids = const {}, this.drawing]) : super(box, ids);
  final String tikz;

  /// How [tikz] will look.
  final CircuitDrawing? drawing;
}

/// Part of the page shown as it looks: these elements, cropped to [box].
class PictureBlock extends PageBlock {
  const PictureBlock(Rect box, Set<String> ids) : super(box, ids);
}

/// A formula's confidence is that of its least certain symbol, so a long one
/// read right still scores low: under the first the document asks for a check,
/// under the second the ink is kept as a picture.
const minFormulaConfidence = 0.5;
const minFormulaGuess = 0.1;

/// Under this average a text is mostly wrong: 88 % of such blocks had an error,
/// and three in four of the badly read ones are under it (2026-12, 227 blocks).
const minTextConfidence = 0.85;

/// A circuit needs this many parts, so a lone "=" read as a capacitor is not one.
const _minParts = 2;

/// Tests: one line per group read.
void Function(String)? debugReadPage;

/// A stroke of the page and its box.
typedef PageInk = ({String id, StrokeData data, Rect box});

Rect inkBox(Iterable<StrokePoint> p) {
  var x0 = double.infinity, y0 = double.infinity, x1 = -double.infinity, y1 = -double.infinity;
  for (final q in p) {
    x0 = math.min(x0, q.x);
    x1 = math.max(x1, q.x);
    y0 = math.min(y0, q.y);
    y1 = math.max(y1, q.y);
  }
  return Rect.fromLTRB(x0, y0, x1, y1);
}

Rect _union(Iterable<Rect> r) => r.reduce((a, b) => a.expandToInclude(b));

/// Touching counts: a horizontal stroke's box has no height.
bool _meet(Rect a, Rect b) => a.left <= b.right && b.left <= a.right && a.top <= b.bottom && b.top <= a.bottom;

/// Groups of indices whose boxes, grown by [gap], meet.
List<List<int>> _clusters(List<Rect> boxes, double gap) {
  final left = {for (var i = 0; i < boxes.length; i++) i};
  final out = <List<int>>[];
  while (left.isNotEmpty) {
    final group = [left.first];
    left.remove(group.first);
    for (var k = 0; k < group.length; k++) {
      final b = boxes[group[k]].inflate(gap);
      final near = left.where((j) => _meet(b, boxes[j])).toList();
      left.removeAll(near);
      group.addAll(near);
    }
    out.add(group..sort());
  }
  return out;
}

/// A lone letter with serifs reads as a number set; a label never is one.
String _plainLetters(String tex) => tex.replaceAllMapped(RegExp(r'\\mathbb\s*\{(\w)\}'), (m) => m[1]!);

/// The blocks of [page] in reading order.
Future<List<PageBlock>> readPage(PageData page, PageReaders readers) async {
  // An imported page or a photo of a sheet: notes on it only make sense there.
  final sheet = page.layers.background.pdfAsset != null ||
      page.layers.content
          .any((e) => e is ImageElement && e.data.width * e.data.height > 0.6 * page.width * page.height);
  if (sheet) {
    return [
      PictureBlock(Rect.fromLTWH(0, 0, page.width, page.height), {for (final e in page.layers.content) e.id})
    ];
  }
  final blocks = <PageBlock>[];
  final ink = <PageInk>[];
  final pictures = <(String, Rect)>[];
  for (final e in page.layers.content) {
    switch (e) {
      case StrokeElement(:final id, :final data):
        // Highlighter marks what is under it; it is not content of its own.
        if (data.points.isEmpty || data.isHighlighter || data.toolType == 'highlighter') break;
        final box = inkBox(data.points);
        if (isTechnicalTool(data.toolType)) {
          pictures.add((id, box));
        } else {
          ink.add((id: id, data: data, box: box));
        }
      case TextElement(:final data):
        if (data.content.trim().isEmpty) break;
        blocks.add(TextBlock(Rect.fromLTWH(data.x, data.y, data.width, data.height), data.content.trim(),
            typed: true, size: data.fontSize, data: data));
      case MathElement(:final data):
        blocks.add(FormulaBlock(Rect.fromLTWH(data.x, data.y, data.width, data.height), data.latex));
      case ImageElement(:final id, :final data):
        pictures.add((id, Rect.fromLTWH(data.x, data.y, data.width, data.height)));
      case ShapeElement(:final id, :final data):
        if (data.isHighlighter) break;
        // A held stroke became a clean shape, but it is still a fraction bar, a
        // wire or a source ring: read with the ink around it.
        final outline = data.fillColor == null ? shapeOutline(data) : null;
        if (outline != null) {
          final stroke = StrokeData(
              points: [for (final p in outline) StrokePoint(x: p.dx, y: p.dy)],
              color: data.strokeColor,
              baseWidth: data.strokeWidth);
          ink.add((id: id, data: stroke, box: inkBox(stroke.points)));
          break;
        }
        pictures.add((id, Rect.fromPoints(Offset(data.x1, data.y1), Offset(data.x2, data.y2))));
      case UnknownElement():
        break;
    }
  }

  final marks = <(String, Rect)>[];
  final groups = await readers.group([for (final s in ink) s.data]);
  Rect boxOf(StrokeGroup g) => _union(g.ids.map((i) => ink[i].box));
  final taken = <StrokeGroup>{};
  // A circuit first, with the labels and values around it that the net may
  // have left as blocks of their own: the same strokes the lasso would take.
  final circuits = [
    for (final g in groups)
      if (g.probs[BlockKind.circuit.index] >= 0.2) g
  ]..sort((a, b) => b.ids.length.compareTo(a.ids.length));
  for (final g in circuits) {
    if (taken.contains(g)) continue;
    final box = boxOf(g), area = box.inflate(0.1 * box.longestSide);
    final near = [
      for (final o in groups)
        if (o != g && !taken.contains(o) && o.ids.length * 4 <= g.ids.length && area.contains(boxOf(o).center)) o
    ];
    final all = [g, ...near],
        strokes = [
          for (final o in all)
            for (final i in o.ids) ink[i]
        ];
    final read = await _readCircuit(page, readers, strokes);
    debugReadPage?.call('circuit ${g.ids.length}+${strokes.length - g.ids.length} ${read != null}');
    if (read == null) continue;
    blocks.add(CircuitBlock(
        _union(strokes.map((s) => s.box)), read.tikz, {for (final s in strokes) s.id}, read.drawing));
    taken.addAll(all);
  }
  for (final g in groups) {
    if (taken.contains(g)) continue;
    final read = await readGroup([for (final i in g.ids) ink[i]], g.probs, text: readers.text, formula: readers.formula);
    debugReadPage?.call('${g.kind.name} ${[for (final p in g.probs) p.toStringAsFixed(2)]} $read');
    if (read != null) {
      blocks.add(read);
    } else {
      (g.kind == BlockKind.mark ? marks : pictures).addAll([for (final i in g.ids) (ink[i].id, ink[i].box)]);
    }
  }
  // A frame, an underline, an arrow next to what was read add nothing to a
  // document; one on its own is kept as it looks.
  for (final g in _clusters([for (final m in marks) m.$2], 3)) {
    final box = _union(g.map((i) => marks[i].$2));
    if (!blocks.any((b) => _meet(b.box, box.inflate(10)))) pictures.addAll([for (final i in g) marks[i]]);
  }
  // What overlaps is one picture: a photo and the notes drawn on it.
  for (final g in _clusters([for (final p in pictures) p.$2], 10)) {
    final box = _union(g.map((i) => pictures[i].$2)).inflate(3);
    blocks.add(
        PictureBlock(box.intersect(Rect.fromLTWH(0, 0, page.width, page.height)), {for (final i in g) pictures[i].$1}));
  }
  return readingOrder(_withArrows([
    for (final b in blocks)
      if (b.box.width >= 0 && b.box.height >= 0) b
  ]), written: {for (final (i, e) in page.layers.content.indexed) e.id: i});
}

const _arrows = {r'\Rightarrow', r'\rightarrow', r'\Leftrightarrow', r'\Longrightarrow', r'\longrightarrow'};

/// [blocks] with an arrow on its own ("it follows that") put at the start of
/// the formula it points to.
List<PageBlock> _withArrows(List<PageBlock> blocks) {
  final out = [...blocks];
  for (final a in blocks.whereType<FormulaBlock>()) {
    if (a.ids.isEmpty || !_arrows.contains(a.latex)) continue;
    final at = a.box.center.dy;
    double gap(PageBlock b) => b.box.left - a.box.right;
    final near = [
      for (final b in out)
        if (b != a && b.box.top <= at && b.box.bottom >= at && gap(b) >= 0) b
    ]..sort((p, q) => gap(p).compareTo(gap(q)));
    final to = near.firstOrNull;
    if (to is! FormulaBlock || to.ids.isEmpty || gap(to) > 2 * to.box.height) continue;
    out[out.indexOf(to)] = FormulaBlock(a.box.expandToInclude(to.box), '${a.latex} ${to.latex}',
        unsure: a.unsure || to.unsure, ids: {...a.ids, ...to.ids});
    out.remove(a);
  }
  return out;
}

/// [ink] read as text or formula where [probs] (by [BlockKind]) make either
/// likely, the more likely first; null when neither reads it. Where the net
/// wavers and the first reader does too, the other one has its say.
Future<PageBlock?> readGroup(List<PageInk> ink, List<double> probs,
    {required LineReader text, required FormulaReader formula}) async {
  final strokes = [for (final s in ink) s.data], box = _union(ink.map((s) => s.box)), ids = {for (final s in ink) s.id};
  final top = probs.reduce(math.max);
  final pText = probs[BlockKind.text.index], pFormula = probs[BlockKind.formula.index];
  bool likely(double p) => p == top || p >= 0.2;

  Future<(TextBlock, double)?> asText() async {
    final t = await readText(strokes, text);
    return t == null ? null : (TextBlock(box, t.text, unsure: t.sure < minTextConfidence, ids: ids), t.sure);
  }

  Future<(FormulaBlock, double)?> asFormula() async {
    final f = await formula(strokes);
    if (f == null || f.confidence < minFormulaGuess || f.latex.trim().isEmpty) return null;
    return (
      FormulaBlock(box, f.latex.trim(), unsure: f.confidence < minFormulaConfidence, ids: ids),
      f.confidence
    );
  }

  if (pText >= pFormula) {
    final t = likely(pText) ? await asText() : null;
    if (t != null && (!t.$1.unsure || pFormula < _wavering)) return t.$1;
    final f = likely(pFormula) || (t != null && pFormula >= _wavering) ? await asFormula() : null;
    return f?.$1 ?? t?.$1;
  }
  final f = likely(pFormula) ? await asFormula() : null;
  if (f != null && (f.$2 >= _poorFormula || pText < _wavering)) return f.$1;
  final t = likely(pText) || (f != null && pText >= _wavering) ? await asText() : null;
  if (f != null && (t == null || t.$2 < _sureText)) return f.$1;
  return t?.$1;
}

/// Above this the less likely kind may still be the right one.
const _wavering = 0.1;

/// A formula below the first gives way to text above the second.
const _poorFormula = 0.3, _sureText = 0.9;

/// The same path, and the same result, as circling the drawing with the lasso.
Future<({String tikz, CircuitDrawing drawing})?> _readCircuit(PageData page, PageReaders readers, List<PageInk> ink) async {
  final r = await readers.circuit([for (final s in ink) s.data], page.width);
  if (r == null || !r.replaced || r.components < _minParts) return null;
  final labels = <CircuitLabel>[];
  final extra = <List<Pt>>[];
  final rest = [
    for (var k = 0; k < ink.length; k++)
      if (!r.removed.contains(k)) ink[k]
  ];
  for (final c in _clusters([for (final s in rest) s.box], 0.12 * r.rlen)) {
    final s = [for (final k in c) rest[k].data];
    final f = await readers.formula(s);
    if (f != null && f.confidence >= minFormulaConfidence && f.latex.trim().isNotEmpty) {
      final at = _union(c.map((k) => rest[k].box)).center;
      labels.add((x: at.dx, y: at.dy, tex: _plainLetters(f.latex.trim())));
    } else {
      extra.addAll([
        for (final d in s) [for (final p in d.points) Pt(p.x, p.y)]
      ]);
    }
  }
  return (
    tikz: circuitikz(r, labels: labels, extra: extra),
    drawing: CircuitDrawing(r, labels: labels, extra: extra),
  );
}

/// [blocks] as a person reads them: rows top to bottom, each left to right, and
/// where two stacks stand side by side the left one first.
///
/// Whether stacks are columns or rows that merely do not line up cannot be told
/// from their places alone, but whoever wrote them went down one and then down
/// the other: [written] is when each element was drawn, and of the ways to cut
/// the page the one closest to it wins. Without it (typed text) only stacks
/// whose rows clearly do not line up are columns.
List<PageBlock> readingOrder(List<PageBlock> blocks, {Map<String, int> written = const {}}) {
  final when = <PageBlock, int>{};
  for (final b in blocks) {
    final at = [for (final id in b.ids) if (written[id] case final t?) t]..sort();
    if (at.isNotEmpty) when[b] = at[at.length ~/ 2];
  }
  return _ordered(blocks, when);
}

/// Of the pairs a cut puts the other way round, how many more than not must
/// follow the writing: a few notes added later prove nothing.
const _minGain = 0.15;

List<PageBlock> _ordered(List<PageBlock> blocks, Map<PageBlock, int> when) {
  final rs = rows(blocks), all = [for (final r in rs) ...r];
  if (all.length < 3) return all;
  final heights = [for (final b in all) b.box.height]..sort();
  final gutter = 0.5 * heights[heights.length ~/ 2];
  final rowOf = {for (final (i, r) in rs.indexed) for (final b in r) b: i};
  ({int from, int to, double x})? best;
  var most = (0.0, 0);
  for (final x in {for (final b in all) b.box.right + gutter / 2}) {
    bool crossed(List<PageBlock> r) => r.any((b) => b.box.left < x + gutter / 2 && b.box.right > x - gutter / 2);
    for (var start = 0; start < rs.length; start++) {
      if (crossed(rs[start])) continue;
      var end = start + 1;
      while (end < rs.length && !crossed(rs[end])) {
        end++;
      }
      for (var from = start; from < end; from++) {
        // Rows that line up at either end are read across, before and after.
        if (rs[from].length > 1) continue;
        final left = <PageBlock>[], right = <PageBlock>[];
        var paired = 0;
        for (var to = from + 1; to <= end; to++) {
          final row = rs[to - 1];
          for (final b in row) {
            (b.box.right <= x ? left : right).add(b);
          }
          if (row.length > 1) {
            if (row.first.box.right <= x && row.last.box.right > x) paired++;
            continue;
          }
          final few = math.min(left.length, right.length);
          if (few == 0 || paired * 2 >= few) continue;
          final a = _union(left.map((b) => b.box)), b = _union(right.map((b) => b.box));
          final share = math.min(a.bottom, b.bottom) - math.max(a.top, b.top);
          if (share <= 0.5 * math.min(a.height, b.height)) continue;
          var gain = 0, known = false;
          for (final l in left) {
            for (final r in right) {
              final tl = when[l], tr = when[r];
              if (tl == null || tr == null) continue;
              known = true;
              if (rowOf[r]! < rowOf[l]!) gain += (tr - tl).sign;
            }
          }
          if (known ? gain < _minGain * left.length * right.length : few < 2 || from > start || to < end) continue;
          final score = (known ? gain.toDouble() : 0.0, few - paired);
          if (best == null || score.$1 > most.$1 || (score.$1 == most.$1 && score.$2 > most.$2)) {
            (most, best) = (score, (from: from, to: to, x: x));
          }
        }
      }
      start = end;
    }
  }
  if (best == null) return all;
  final (:from, :to, :x) = best;
  List<PageBlock> part(int a, int b, [bool Function(PageBlock)? where]) => _ordered([
        for (final r in rs.sublist(a, b))
          for (final q in r)
            if (where == null || where(q)) q
      ], when);
  return [
    ...part(0, from),
    ...part(from, to, (b) => b.box.right <= x),
    ...part(from, to, (b) => b.box.right > x),
    ...part(to, rs.length),
  ];
}

/// Whether [b] stands beside [row] on one line.
bool sameRow(List<PageBlock> row, PageBlock b) => row.every((o) {
      final share = math.min(o.box.bottom, b.box.bottom) - math.max(o.box.top, b.box.top);
      return share > 0.5 * math.max(o.box.height, b.box.height) &&
          (o.box.right <= b.box.left || b.box.right <= o.box.left);
    });

/// Top to bottom; blocks sharing most of their height are one row, left to right.
List<List<PageBlock>> rows(List<PageBlock> blocks) {
  final sorted = [...blocks]..sort((a, b) => a.box.center.dy.compareTo(b.box.center.dy));
  final out = <List<PageBlock>>[];
  for (final b in sorted) {
    final last = out.lastOrNull;
    last != null && sameRow(last, b) ? last.add(b) : out.add([b]);
  }
  for (final r in out) {
    r.sort((a, b) => a.box.left.compareTo(b.box.left));
  }
  return out;
}

/// A paragraph of rows with text in them, or one block on its own.
typedef PagePart = ({List<List<PageBlock>> lines, PageBlock? alone});

/// [blocks], in [readingOrder], as a document flows: rows of text that follow
/// each other are a paragraph, a formula beside text is kept in its row,
/// everything else is by itself.
List<PagePart> flow(List<PageBlock> blocks) {
  final out = <PagePart>[];
  var lines = <List<PageBlock>>[];
  void flush() {
    if (lines.isNotEmpty) out.add((lines: lines, alone: null));
    lines = [];
  }

  // Neighbours in the order that share a row.
  final inRows = <List<PageBlock>>[];
  for (final b in blocks) {
    final last = inRows.lastOrNull;
    last != null && sameRow(last, b) && last.last.box.right <= b.box.left ? last.add(b) : inRows.add([b]);
  }
  for (final row in inRows) {
    if (row.every((b) => b is TextBlock || b is FormulaBlock) && row.any((b) => b is TextBlock)) {
      if (lines.isNotEmpty) {
        // A gap wider than a line starts a new paragraph, and so does a column.
        final above = _union(lines.last.map((b) => b.box)), here = _union(row.map((b) => b.box));
        if (row.first.box.top - lines.last.first.box.bottom > 0.9 * row.first.box.height ||
            here.center.dy < above.center.dy ||
            here.left >= above.right ||
            above.left >= here.right) {
          flush();
        }
      }
      lines.add(row);
    } else {
      flush();
      out.addAll([for (final b in row) (lines: const [], alone: b)]);
    }
  }
  flush();
  return out;
}
