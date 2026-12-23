// Two tabs scenario (web): the first tab draws a stroke and stays in the
// editor; the driver opens a second tab and takes the library there. That
// tab runs this same scenario and must find the stroke.
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'two_tabs';
const _title = 'scn-two-tabs';

Future<void> twoTabs(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  await container.read(notebookListProvider.notifier).refresh();
  final existing = (container.read(notebookListProvider).valueOrNull ?? [])
      .where((e) => e.metadata.title == _title)
      .toList();
  int strokes() => container
      .read(canvasProvider)!
      .currentPage!
      .layers
      .content
      .whereType<StrokeElement>()
      .length;

  if (existing.isEmpty) {
    final entry = await scnSeedBig(container,
        pages: 3, strokes: 4, textPage: 2, findWord: 'scntab', title: _title);
    await scnOpenOnCanvas(container, entry);
    final page = container.read(canvasProvider)!.currentPage!;
    canvas.setTool(CanvasTool.pen);
    // No save: the second tab must get it all the same.
    canvas.commitAndEndStroke(
        syntheticStroke(Random(5), page.width, page.height));
    scnStep(_scn, 'drawn', extra: {'strokes': strokes()});
    return Future<void>.delayed(const Duration(days: 1)); // the driver goes on
  }

  await scnOpenOnCanvas(container, existing.single);
  scnStep(_scn, 'found', ok: strokes() == 5, extra: {'strokes': strokes()});
}
