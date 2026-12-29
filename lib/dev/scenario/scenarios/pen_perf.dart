// Frame cost of the everyday gestures on a busy page, driven by real pointer
// events: one long scribble, a line of short letters, an eraser sweep, a pan
// and a zoom sweep. The numbers are the result; no screenshots.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'pen_perf';
Future<void> penPerf(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  NotebookEntry? entry;
  try {
    entry = await library.createNotebook(
        title: 'scn-pen-perf-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    final rnd = Random(5);
    final page = container.read(canvasProvider)!.currentPage!;
    for (final st in scnNotes(rnd, page.width, page.height, 24)) {
      canvas.commitAndEndStroke(st);
    }
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 2));
    final box = scnCanvasBox()!;
    final area = box.localToGlobal(Offset.zero) & box.size;
    final c = area.center, w = min(area.width, 600.0) * .3;
    final paper = scnPagePainter(box);
    int strokes() => scnStrokeCount(container.read(canvasProvider)!.currentPage!);

    canvas.setTool(CanvasTool.pen);
    final before = strokes();
    // Floors: a frame that draws nothing, and one that shows the page as it is.
    await scnMeasure(_scn, 'floor_empty', () async {
      for (var i = 0; i < 120; i++) {
        await scnOneFrame();
      }
    });
    await scnMeasure(_scn, 'floor_repaint', () async {
      for (var i = 0; i < 120; i++) {
        paper.markNeedsPaint();
        await scnOneFrame();
      }
    });
    await scnMeasure(_scn, 'scribble', () => scnStylus([
          for (var i = 0; i < 1000; i++)
            c + Offset(w * sin(i * .013) + 14 * cos(i * .3), w * cos(i * .017) + 14 * sin(i * .3))
        ]));
    await scnMeasure(_scn, 'letters', () async {
      for (var k = 0; k < 24; k++) {
        final o = c + Offset((k % 12 - 6) * w / 6, (k ~/ 12) * 24.0);
        await scnStylus([for (var i = 0; i < 40; i++) o + Offset(i * .3, 8 * sin(i * .3))]);
      }
    });
    scnStep(_scn, 'ink', ok: strokes() == before + 25, extra: {'added': strokes() - before});

    canvas.setTool(CanvasTool.eraserStandard);
    await scnMeasure(_scn, 'erase', () => scnStylus([
          for (var i = 0; i < 320; i++) c + Offset(w * sin(i * .05), -w + i * w / 160)
        ]));

    final s = container.read(canvasProvider)!;
    await scnMeasure(_scn, 'pan', () async {
      for (var i = 0; i < 120; i++) {
        canvas.setZoomAndPan(s.zoom, s.panOffset + Offset(sin(i / 8) * 120, i * 1.5));
        await scnOneFrame();
      }
    });
    await scnMeasure(_scn, 'zoom', () async {
      for (var i = 0; i < 120; i++) {
        canvas.setZoomAndPan(s.zoom * (1 + i / 60), s.panOffset);
        await scnOneFrame();
      }
    });
    canvas.setZoomAndPan(s.zoom, s.panOffset);
    canvas.setTool(CanvasTool.calligraphy);
    await scnMeasure(_scn, 'calligraphy', () => scnStylus([
          for (var i = 0; i < 1000; i++)
            c + Offset(w * cos(i * .013) + 14 * cos(i * .3), w * sin(i * .017) + 14 * sin(i * .3))
        ]));
    await scnMeasure(_scn, 'pen_after', () => scnStylus([
          for (var i = 0; i < 60; i++) c + Offset(i * 2.0, w * .5)
        ]));

    // Two more dense pages, then back and forth.
    for (var n = 0; n < 2; n++) {
      canvas.addPage();
      await scnOneFrame();
      for (final st in scnNotes(rnd, page.width, page.height, 24)) {
        canvas.commitAndEndStroke(st);
      }
      await Future.delayed(const Duration(milliseconds: 600));
    }
    final turns = <int>[];
    for (final to in [0, 1, 2, 1, 0, 2, 0, 1]) {
      await Future.delayed(const Duration(milliseconds: 700));
      turns.add(await scnLongestStall(() async {
        await canvas.goToPage(to);
        for (var i = 0; i < 6; i++) {
          await scnOneFrame();
        }
      }));
    }
    scnStep(_scn, 'page_turn', extra: {'stall_ms': '$turns'});

    canvas.setTool(CanvasTool.highlighter);
    await scnMeasure(_scn, 'highlight', () => scnStylus([
          for (var i = 0; i < 700; i++)
            c + Offset(w * sin(i * .013), w * cos(i * .017))
        ]));
    await Future.delayed(const Duration(seconds: 1));
    // A picture before the pen lifts, and one after.
    // Held still long enough, it becomes a straight line.
    int things() => container.read(canvasProvider)!.currentPage!.layers.content.length;
    final inkBefore = things();
    await scnStylus([
      for (var i = 0; i < 300; i++) c + Offset(-w + i * w / 150, w * .8 + 10 * sin(i * .05))
    ], beforeLift: () async {
      scnStep(_scn, 'highlight_live', ok: things() == inkBefore, extra: {'shot': 'hl_live'});
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await Future.delayed(const Duration(milliseconds: 1500));
    scnStep(_scn, 'highlight_done', ok: things() == inkBefore + 1, extra: {'shot': 'hl_done'});
    await Future.delayed(const Duration(milliseconds: 1500));
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(3).join(' | ')}');
  }
  try {
    syncNavigatorKey.currentState?.maybePop();
    await canvas.closeNotebook();
    final ent = entry;
    if (ent != null) await library.deleteNotebook(ent);
    scnStep(_scn, 'cleanup');
  } catch (e) {
    scnStep(_scn, 'cleanup', ok: false, error: '$e');
  }
}
