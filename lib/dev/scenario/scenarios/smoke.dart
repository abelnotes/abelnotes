// Smoke scenario: a 2-page notebook, one stroke, reopen, verify, delete.
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';

import '../scn_log.dart';
import 'scn_support.dart';

Future<void> smoke(ProviderContainer container) async {
  const scn = 'smoke';
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  NotebookEntry? entry;

  // 1. create: two pages, one pen stroke on the second.
  final createSw = Stopwatch()..start();
  try {
    entry = await library
        .createNotebook(title: 'scn-smoke-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    canvas.setTool(CanvasTool.pen);
    canvas.addPage();
    final s = container.read(canvasProvider)!;
    final page = s.document.pages[s.currentPageIndex];
    canvas.commitAndEndStroke(
        syntheticStroke(Random(3), page.width, page.height));
    await canvas.save();
    await canvas.closeNotebook();
    scnStep(scn, 'create', extra: {'ms': createSw.elapsedMilliseconds});
  } catch (e) {
    scnStep(scn, 'create', ok: false, error: '$e');
    try {
      await canvas.closeNotebook();
      final ent = entry;
      if (ent != null) await library.deleteNotebook(ent);
    } catch (_) {}
    return;
  }

  // 2. verify: reopen and the stroke must still be on the last page.
  final verifySw = Stopwatch()..start();
  try {
    await scnOpenOnCanvas(container, entry);
    final s = container.read(canvasProvider)!;
    final last = s.document.pages.last;
    final n = scnStrokeCount(s.pages[last.fileName]!);
    await canvas.closeNotebook();
    scnStep(scn, 'verify',
        ok: n == 1,
        error: n == 1 ? null : 'last page has $n strokes, want 1',
        extra: {'ms': verifySw.elapsedMilliseconds, 'strokes': n});
  } catch (e) {
    scnStep(scn, 'verify', ok: false, error: '$e');
  }

  // 3. cleanup: delete the scenario notebook.
  final cleanSw = Stopwatch()..start();
  try {
    await library.deleteNotebook(entry);
    scnStep(scn, 'cleanup', extra: {'ms': cleanSw.elapsedMilliseconds});
  } catch (e) {
    scnStep(scn, 'cleanup', ok: false, error: '$e');
  }
}