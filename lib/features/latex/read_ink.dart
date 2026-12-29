// Lassoed handwriting as typed text, and formulas where it has some.

import 'package:abelnotes/shared/models/read_ink.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'page_groups.dart';
import 'page_reader.dart';
import 'text_lines.dart' show LineReader;

/// The user asked for text: something is a formula only when it surely is one.
const _formulaIfSure = 0.7;

/// What [ink] says, top to bottom: lines of the same paragraph are one part,
/// a formula is a part of its own. Drawings, frames and what could not be read
/// are in no part, so their ink stays.
Future<List<ReadInk>> readInk(
  List<(String, StrokeData)> ink, {
  required Future<List<StrokeGroup>> Function(List<StrokeData> strokes) group,
  required LineReader text,
  required FormulaReader formula,
}) async {
  final all = <PageInk>[
    for (final (id, data) in ink)
      if (data.points.isNotEmpty) (id: id, data: data, box: inkBox(data.points))
  ];
  if (all.isEmpty) return const [];
  final blocks = <PageBlock>[];
  for (final g in await group([for (final s in all) s.data])) {
    if (g.kind != BlockKind.text && g.kind != BlockKind.formula) continue;
    final sure = g.probs[BlockKind.formula.index] >= _formulaIfSure;
    final b = await readGroup([for (final i in g.ids) all[i]], sure ? const [0, 1, 0, 0, 0] : const [1, 0, 0, 0, 0],
        text: text, formula: formula);
    if (b != null) blocks.add(b);
  }
  // One group the net takes for a drawing, but the user says is text.
  if (blocks.isEmpty) {
    final b = await readGroup(all, const [1, 0, 0, 0, 0], text: text, formula: formula);
    if (b != null) blocks.add(b);
  }
  final out = <ReadInk>[];
  void add(List<PageBlock> v) => out.add((
        ids: {for (final b in v) ...b.ids},
        text: v.first is TextBlock ? [for (final b in v) (b as TextBlock).text].join('\n') : null,
        latex: v.first is FormulaBlock ? (v.first as FormulaBlock).latex : null,
      ));
  for (final part in flow(readingOrder(blocks, written: {for (final (i, s) in ink.indexed) s.$1: i}))) {
    if (part.alone case final b?) {
      add([b]);
      continue;
    }
    var lines = <PageBlock>[];
    void flush() {
      if (lines.isNotEmpty) add(lines);
      lines = [];
    }

    for (final row in part.lines) {
      if (row.length == 1) {
        lines.add(row.single);
      } else {
        // Side by side: each stays where it was written.
        flush();
        for (final b in row) {
          add([b]);
        }
      }
    }
    flush();
  }
  return out;
}
