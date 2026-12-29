// What a selection, ink over the page's edge and an infinite sketch cost on a
// busy page: the times are the result, the pictures show nothing went missing.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/page_view_transform.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'still_perf';

Future<void> _shot(String name) async {
  await Future.delayed(const Duration(milliseconds: 1500));
  scnStep(_scn, name, extra: {'shot': 'still_$name'});
  await Future.delayed(const Duration(milliseconds: 700));
}

Future<void> stillPerf(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  final made = <NotebookEntry>[];
  CanvasState state() => container.read(canvasProvider)!;

  Future<void> show({required bool infinite}) async {
    final e = await library.createNotebook(
        title: 'scn-still-${DateTime.now().millisecondsSinceEpoch}',
        infinite: infinite);
    made.add(e);
    await scnOpenOnCanvas(container, e);
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 2));
  }

  Future<void> hide() async {
    syncNavigatorKey.currentState?.maybePop();
    await Future.delayed(const Duration(milliseconds: 800));
    await canvas.closeNotebook();
  }

  try {
    await show(infinite: false);
    final page = state().currentPage!;
    for (final st in scnNotes(Random(5), page.width, page.height, 40)) {
      canvas.commitAndEndStroke(st);
    }
    await Future.delayed(const Duration(seconds: 1));
    final box = scnCanvasBox()!;
    Offset at(double x, double y) => box.localToGlobal(
        PageViewTransform.of(state(), box.size).toScreen(Offset(page.width * x, page.height * y)));

    for (final (name, w, h) in [('small', .25, .08), ('half', .84, .4)]) {
      canvas.setTool(CanvasTool.lasso);
      final a = at(.07, .3), b = at(.07 + w, .3 + h);
      final loop = [
        for (var i = 0; i <= 160; i++)
          () {
            final t = i / 40;
            return switch (t) {
              < 1 => Offset(a.dx + (b.dx - a.dx) * t, a.dy),
              < 2 => Offset(b.dx, a.dy + (b.dy - a.dy) * (t - 1)),
              < 3 => Offset(b.dx - (b.dx - a.dx) * (t - 2), b.dy),
              _ => Offset(a.dx, b.dy - (b.dy - a.dy) * (t - 3)),
            };
          }()
      ];
      await scnMeasure(_scn, 'lasso_$name', () => scnStylus(loop));
      final picked = state().lassoSelection?.selectedIds.length ?? 0;
      final mid = Offset.lerp(a, b, .5)!;
      await scnMeasure(_scn, 'drag_$name', () => scnStylus([
            for (var i = 0; i <= 240; i++) mid + Offset(sin(i / 40) * 30, i * .2)
          ]));
      scnStep(_scn, 'picked_$name', ok: picked > 0, extra: {'n': picked});
      await _shot('dropped_$name');
      await scnMeasure(_scn, 'off_$name', () async {
        canvas.setTool(CanvasTool.pen);
        for (var i = 0; i < 10; i++) {
          await scnOneFrame();
        }
      });
    }

    // Half on the page, half beside it.
    canvas.commitAndEndStroke([
      for (var i = 0; i < 60; i++)
        StrokePoint(x: page.width - 60 + i * 2.0, y: 60 + 20 * sin(i * .2), pressure: .5, timestamp: i * 8)
    ]);
    canvas.setZoomAndPan(.5, const Offset(300, 60));
    await _shot('edge');
    canvas.setZoomAndPan(.45, const Offset(300, 60));
    await _shot('edge_zoomed');
    await hide();

    await show(infinite: true);
    final sheet = state().currentPage!;
    final sbox = scnCanvasBox()!;
    final view = PageViewTransform.of(state(), sbox.size);
    final tl = view.toPage(Offset.zero), br = view.toPage(sbox.size.bottomRight(Offset.zero));
    for (final st in scnNotes(Random(6), br.dx - tl.dx, br.dy - tl.dy, 26)) {
      canvas.commitAndEndStroke([
        for (final p in st) p.copyWith(x: p.x + tl.dx, y: p.y + tl.dy)
      ]);
    }
    await Future.delayed(const Duration(seconds: 1));
    final c = sbox.localToGlobal(sbox.size.center(Offset.zero));
    canvas.setTool(CanvasTool.pen);
    final before = scnStrokeCount(state().currentPage!);
    await scnMeasure(_scn, 'sketch_letters', () async {
      for (var k = 0; k < 24; k++) {
        final o = c + Offset((k % 12 - 6) * 26, (k ~/ 12) * 24.0);
        await scnStylus([for (var i = 0; i < 40; i++) o + Offset(i * .3, 8 * sin(i * .3))]);
      }
    });
    scnStep(_scn, 'sketch_ink',
        ok: scnStrokeCount(state().currentPage!) == before + 24 && sheet.width > 5000);
    canvas.setTool(CanvasTool.eraserStandard);
    await scnMeasure(_scn, 'sketch_erase', () => scnStylus([
          for (var i = 0; i < 320; i++) c + Offset(150 * sin(i * .05), -150 + i * .9)
        ]));
    canvas.setTool(CanvasTool.highlighter);
    await scnStylus([for (var i = 0; i < 200; i++) c + Offset(-250 + i * 2.5, 120 + 10 * sin(i * .1))]);
    await _shot('sketch');
    final s = state();
    await scnMeasure(_scn, 'sketch_pan', () async {
      for (var i = 0; i < 120; i++) {
        canvas.setZoomAndPan(s.zoom, s.panOffset + Offset(sin(i / 8) * 120, i * 3));
        await scnOneFrame();
      }
    });
    await _shot('sketch_panned');
    canvas.setZoomAndPan(s.zoom, s.panOffset);
    await scnMeasure(_scn, 'sketch_zoom', () async {
      for (var i = 0; i < 90; i++) {
        final z = s.zoom * (1 + i / 60);
        final f = sbox.size.center(Offset.zero);
        canvas.setZoomAndPan(z, f - (f - s.panOffset) * (z / s.zoom));
        await scnOneFrame();
      }
    });
    await _shot('sketch_zoomed');
    await hide();
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(3).join(' | ')}');
  }
  try {
    await canvas.closeNotebook();
    for (final e in made) {
      await library.deleteNotebook(e);
    }
    scnStep(_scn, 'cleanup');
  } catch (e) {
    scnStep(_scn, 'cleanup', ok: false, error: '$e');
  }
}
