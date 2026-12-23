// The handwriting of a page as lines for the search index: the page layout net
// says which ink is text (page_groups.dart), and every row of it is read whole.

import 'package:abelnotes/features/latex/page_groups.dart';
import 'package:abelnotes/features/latex/text_lines.dart';
import 'package:abelnotes/features/search/ink_text.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Lines of the text blocks of [page]; [turn] runs before each one, false stops.
Future<List<InkLine>> readInkLines(
  PageData page, {
  required Future<List<StrokeGroup>> Function(List<StrokeData> strokes) group,
  required Future<List<InkLine>> Function(InkSegment line) read,
  Future<bool> Function()? turn,
}) async {
  final ink = inkStrokes(page), out = <InkLine>[];
  for (final g in await group(ink)) {
    if (g.kind != BlockKind.text) continue;
    for (final piece in textLines([for (final i in g.ids) ink[i]]).expand((row) => row)) {
      if (turn != null && !await turn()) return out;
      out.addAll(await read(piece));
    }
  }
  return out;
}
