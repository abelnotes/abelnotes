// Where the blocks of a page stand, so that the document looks like it: what
// was side by side stays side by side, and a line keeps its distance from the
// left.

import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'page_reader.dart';

/// The width of the paper that a stretch of the document stands for.
typedef Frame = ({double from, double width});

/// The paper between the margins the writer kept, the same on both sides.
Frame pageFrame(List<PageBlock> blocks, double pageWidth) {
  if (blocks.isEmpty) return (from: 0, width: pageWidth);
  final left = blocks.map((b) => b.box.left).reduce(math.min), right = blocks.map((b) => b.box.right).reduce(math.max);
  final from = left.clamp(0.0, 0.1 * pageWidth);
  return (from: from, width: math.max(pageWidth - from, right) - from);
}

/// How far [b] stands from the left of [f], as a part of its width. A hair
/// from the edge is the edge.
double indentOf(PageBlock b, Frame f) {
  final x = (b.box.left - f.from) / f.width;
  return x < 0.02 ? 0 : math.min(x, 0.95);
}

/// A stretch of the page: [left] across all of it, or with [right] beside it,
/// apart at [at].
typedef PageBand = ({List<PageBlock> left, List<PageBlock> right, double at});

/// Farther apart than this part of the width, words on one row are not one
/// line but two things side by side.
const _apart = 0.1;

/// Taller than this part of the page width, stacks follow each other: two boxes
/// side by side cannot go on over a page break.
const _tallest = 0.7;

/// [blocks], in reading order, in bands from top to bottom.
List<PageBand> pageBands(List<PageBlock> blocks, double pageWidth) {
  final out = <PageBand>[];
  var plain = <PageBlock>[];
  void flush() {
    if (plain.isNotEmpty) out.add((left: plain, right: const [], at: 0));
    plain = [];
  }

  for (var i = 0; i < blocks.length;) {
    final cut = _beside(blocks, i, pageWidth);
    if (cut == null) {
      plain.add(blocks[i++]);
      continue;
    }
    flush();
    final left = blocks.sublist(i, cut.$1), right = blocks.sublist(cut.$1, cut.$2);
    i = cut.$2;
    // Written after the right stack, under the left one, still beside it.
    while (i < blocks.length) {
      final b = blocks[i].box, a = _union(left), r = _union(right);
      if (b.right > r.left || b.top < a.bottom - 0.3 * b.height || b.center.dy > r.bottom) break;
      left.add(blocks[i++]);
    }
    out.add((left: left, right: right, at: (_union(left).right + _union(right).left) / 2));
  }
  flush();
  return out;
}

Rect _union(List<PageBlock> v) => v.map((b) => b.box).reduce((a, b) => a.expandToInclude(b));

/// Where the stack starting at [i] ends and the one beside it ends, the longest
/// there is.
(int, int)? _beside(List<PageBlock> blocks, int i, double pageWidth) {
  (int, int)? best;
  var a = blocks[i].box;
  for (var k = i + 1; k < blocks.length; a = a.expandToInclude(blocks[k].box), k++) {
    var b = blocks[k].box;
    for (var j = k + 1; j <= blocks.length; j++) {
      if (j > k + 1) b = b.expandToInclude(blocks[j - 1].box);
      if (b.left < a.right || a.expandToInclude(b).height > _tallest * pageWidth) break;
      final share = math.min(a.bottom, b.bottom) - math.max(a.top, b.top);
      if (share <= 0.5 * math.min(a.height, b.height)) continue;
      // Neither stack starts or ends with something that has nothing beside it.
      bool meets(PageBlock q, Rect other) => q.box.bottom > other.top && q.box.top < other.bottom;
      if (!meets(blocks[i], b) || !meets(blocks[k - 1], b) || !meets(blocks[k], a) || !meets(blocks[j - 1], a)) continue;
      // Words and what continues them are one line.
      if (_oneLine(blocks[k - 1], blocks[k], pageWidth)) continue;
      if (best == null || j > best.$2) best = (k, j);
    }
  }
  return best;
}

bool _oneLine(PageBlock a, PageBlock b, double pageWidth) =>
    (a is TextBlock || b is TextBlock) &&
    (a is TextBlock || a is FormulaBlock) &&
    (b is TextBlock || b is FormulaBlock) &&
    sameRow([a], b) &&
    b.box.left - a.box.right <= _apart * pageWidth;

/// Whether the stacks of [band] start together, rather than share a middle.
bool startTogether(PageBand band) {
  final a = _union(band.left), b = _union(band.right);
  return (a.top - b.top).abs() <= (a.center.dy - b.center.dy).abs();
}

/// The frames of the two stacks of [band] in [f], and the part of its width the
/// left one takes.
(Frame, Frame, double) split(PageBand band, Frame f) {
  final part = ((band.at - f.from) / f.width).clamp(0.12, 0.88);
  return ((from: f.from, width: part * f.width), (from: f.from + part * f.width, width: (1 - part) * f.width), part);
}
