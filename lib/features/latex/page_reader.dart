// Reads a whole page: a small net cuts the ink into blocks and says what each
// one is, then each block goes to its reader; what nothing reads stays a picture.

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_graph.dart' show Pt;
import 'package:abelnotes/features/canvas/data/circuit_recognizer/circuit_recognizer_service.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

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
  const CircuitBlock(Rect box, this.tikz, [Set<String> ids = const {}]) : super(box, ids);
  final String tikz;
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
    final tikz = await _readCircuit(page, readers, strokes);
    debugReadPage?.call('circuit ${g.ids.length}+${strokes.length - g.ids.length} ${tikz != null}');
    if (tikz == null) continue;
    blocks.add(CircuitBlock(_union(strokes.map((s) => s.box)), tikz, {for (final s in strokes) s.id}));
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
  return readingOrder([
    for (final b in blocks)
      if (b.box.width >= 0 && b.box.height >= 0) b
  ]);
}

/// [ink] read as text or formula where [probs] (by [BlockKind]) make either
/// likely, the more likely first; null when neither reads it.
Future<PageBlock?> readGroup(List<PageInk> ink, List<double> probs,
    {required LineReader text, required FormulaReader formula}) async {
  final strokes = [for (final s in ink) s.data], box = _union(ink.map((s) => s.box)), ids = {for (final s in ink) s.id};
  final top = probs.reduce(math.max);
  final order = [BlockKind.text, BlockKind.formula]..sort((a, b) => probs[b.index].compareTo(probs[a.index]));
  for (final kind in order) {
    final p = probs[kind.index];
    if (p < top && p < 0.2) continue;
    if (kind == BlockKind.text) {
      final t = await readText(strokes, text);
      if (t != null) return TextBlock(box, t.text, unsure: t.sure < minTextConfidence, ids: ids);
    } else {
      final f = await formula(strokes);
      if (f != null && f.confidence >= minFormulaGuess && f.latex.trim().isNotEmpty) {
        return FormulaBlock(box, f.latex.trim(), unsure: f.confidence < minFormulaConfidence, ids: ids);
      }
    }
  }
  return null;
}

/// The same path, and the same result, as circling the drawing with the lasso.
Future<String?> _readCircuit(PageData page, PageReaders readers, List<PageInk> ink) async {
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
  return circuitikz(r, labels: labels, extra: extra);
}

/// Column by column, each top to bottom; in one, blocks sharing most of their
/// height are one row, left to right.
List<PageBlock> readingOrder(List<PageBlock> blocks) => [
      for (final c in columns(blocks))
        for (final row in rows(c)) ...row
    ];

/// [blocks] in the parts they are read in: where two stacks of blocks stand
/// side by side with nothing across, the left one comes first. Stacks whose
/// rows line up (`a = 1   b = 2`) are read across, as one part.
List<List<PageBlock>> columns(List<PageBlock> blocks) {
  if (blocks.length < 3) return [if (blocks.isNotEmpty) blocks];
  final all = [...blocks]..sort((a, b) => a.box.center.dy.compareTo(b.box.center.dy));
  final heights = [for (final b in all) b.box.height]..sort();
  final gutter = 0.5 * heights[heights.length ~/ 2];
  ({int from, int to, double x})? best;
  var most = 0;
  for (final x in {for (final b in all) b.box.right + gutter / 2}) {
    bool across(PageBlock b) => b.box.left < x + gutter / 2 && b.box.right > x - gutter / 2;
    for (var from = 0; from < all.length; from++) {
      if (across(all[from])) continue;
      var to = from;
      while (to < all.length && !across(all[to])) {
        to++;
      }
      final next = to;
      // Rows that line up at either end are read across, before and after.
      final run = rows(all.sublist(from, to));
      while (run.isNotEmpty && run.first.length > 1) {
        from += run.removeAt(0).length;
      }
      while (run.isNotEmpty && run.last.length > 1) {
        to -= run.removeLast().length;
      }
      final left = [
        for (final b in all.sublist(from, math.max(from, to)))
          if (b.box.right <= x) b
      ];
      final right = [
        for (final b in all.sublist(from, math.max(from, to)))
          if (b.box.right > x) b
      ];
      final few = math.min(left.length, right.length);
      final paired = run.where((r) => r.any((b) => b.box.right <= x) && r.any((b) => b.box.right > x)).length;
      if (few >= 2 && paired * 2 < few && few - paired > most) {
        final a = _union(left.map((b) => b.box)), b = _union(right.map((b) => b.box));
        final share = math.min(a.bottom, b.bottom) - math.max(a.top, b.top);
        if (share > 0.5 * math.min(a.height, b.height)) {
          most = few - paired;
          best = (from: from, to: to, x: x);
        }
      }
      from = next;
    }
  }
  if (best == null) return [all];
  final (:from, :to, :x) = best;
  final run = all.sublist(from, to);
  return [
    ...columns(all.sublist(0, from)),
    ...columns([
      for (final b in run)
        if (b.box.right <= x) b
    ]),
    ...columns([
      for (final b in run)
        if (b.box.right > x) b
    ]),
    ...columns(all.sublist(to)),
  ];
}

List<List<PageBlock>> rows(List<PageBlock> blocks) {
  final sorted = [...blocks]..sort((a, b) => a.box.center.dy.compareTo(b.box.center.dy));
  final out = <List<PageBlock>>[];
  for (final b in sorted) {
    final last = out.isEmpty ? null : out.last;
    if (last != null &&
        last.every((o) {
          final share = math.min(o.box.bottom, b.box.bottom) - math.max(o.box.top, b.box.top);
          return share > 0.5 * math.max(o.box.height, b.box.height) &&
              (o.box.right <= b.box.left || b.box.right <= o.box.left);
        })) {
      last.add(b);
    } else {
      out.add([b]);
    }
  }
  for (final r in out) {
    r.sort((a, b) => a.box.left.compareTo(b.box.left));
  }
  return out;
}

/// A paragraph of rows with text in them, or one block on its own.
typedef PagePart = ({List<List<PageBlock>> lines, PageBlock? alone});

/// [blocks] as a document flows: text rows joined into paragraphs, a formula
/// beside text kept in its row, everything else by itself.
List<PagePart> flow(List<PageBlock> blocks) {
  final out = <PagePart>[];
  var lines = <List<PageBlock>>[];
  void flush() {
    if (lines.isNotEmpty) out.add((lines: lines, alone: null));
    lines = [];
  }

  for (final part in columns(blocks)) {
    flush();
    for (final row in rows(part)) {
      if (row.every((b) => b is TextBlock || b is FormulaBlock) && row.any((b) => b is TextBlock)) {
        // A gap wider than a line starts a new paragraph.
        if (lines.isNotEmpty && row.first.box.top - lines.last.first.box.bottom > 0.9 * row.first.box.height) flush();
        lines.add(row);
      } else {
        flush();
        out.addAll([for (final b in row) (lines: const [], alone: b)]);
      }
    }
  }
  flush();
  return out;
}
