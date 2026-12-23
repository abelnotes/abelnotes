// A page of handwriting-like strokes, a lasso selection on part of it, then a
// finger drag of the selection: frame build/raster times while it moves.
import 'dart:math';
import 'dart:ui' as ui show FrameTiming, PictureRecorder, ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/canvas_paint_layer.dart';
import 'package:abelnotes/features/canvas/presentation/editor/page_view_transform.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'sel_drag';

/// Words along ruled rows: [rows] lines of short wiggly strokes.
List<List<StrokePoint>> _notes(Random rnd, double w, double h, int rows) {
  final out = <List<StrokePoint>>[];
  for (var r = 0; r < rows; r++) {
    final y0 = h * 0.08 + r * h * 0.85 / rows;
    var x = w * 0.08;
    while (x < w * 0.9) {
      final len = w * (0.02 + rnd.nextDouble() * 0.05);
      final pts = <StrokePoint>[];
      for (var k = 0; k < 30; k++) {
        final t = k / 29;
        pts.add(StrokePoint(
            x: x + len * t,
            y: y0 + sin(t * 12 + rnd.nextDouble()) * h * 0.006,
            pressure: 0.5,
            timestamp: k * 16));
      }
      out.add(pts);
      x += len + w * 0.015;
    }
  }
  return out;
}

Future<void> selDrag(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  NotebookEntry? entry;
  final timings = <ui.FrameTiming>[];
  void onT(List<ui.FrameTiming> t) => timings.addAll(t);
  try {
    scnStep(_scn, 'ipad', extra: {'act': 'viewport', 'w': 1180, 'h': 820});
    await Future.delayed(const Duration(milliseconds: 1500));
    entry = await library.createNotebook(title: 'scn-sel-drag-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    final page = container.read(canvasProvider)!.currentPage!;
    final strokes = _notes(Random(3), page.width, page.height, 22);
    for (final s in strokes) {
      canvas.commitAndEndStroke(s);
    }
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 4));
    const el = String.fromEnvironment('ABEL_SCN_DEV') == 'el';
    final erase = const String.fromEnvironment('ABEL_SCN_DEV').startsWith('erase');
    const eraser = String.fromEnvironment('ABEL_SCN_DEV') == 'erase_stroke'
        ? CanvasTool.eraserStroke
        : CanvasTool.eraserStandard;
    Rect sel = Rect.fromLTWH(page.width * 0.05, page.height * 0.1, page.width * 0.6, page.height * 0.25);
    if (erase) {
      canvas.setTool(eraser);
    } else if (el) {
      // A picture over the notes, selected as one element.
      final r = ui.PictureRecorder();
      Canvas(r).drawCircle(const Offset(100, 100), 90, Paint()..color = Colors.teal);
      final png = await (await r.endRecording().toImage(200, 200)).toByteData(format: ui.ImageByteFormat.png);
      canvas.addImageElement(sel.topLeft, 'dot.png', png!.buffer.asUint8List(), sel.height, sel.height);
      sel = Rect.fromLTWH(sel.left, sel.top, sel.height, sel.height);
      await Future.delayed(const Duration(seconds: 1));
    } else {
      canvas.setTool(CanvasTool.lasso);
      canvas.commitLassoPath([sel.topLeft, sel.topRight, sel.bottomRight, sel.bottomLeft, sel.topLeft]);
    }
    await Future.delayed(const Duration(seconds: 1));
    final s = container.read(canvasProvider)!;
    scnStep(_scn, 'selected', ok: erase || s.lassoSelection != null || s.selectedElementId != null, extra: {
      'strokes': strokes.length,
      'selected': s.lassoSelection?.selectedIds.length,
      'element': s.selectedElementId,
      'tool': s.currentTool.name,
    });
    RenderBox? box;
    void visit(Element e) {
      if (box != null) return;
      if (e.widget is CanvasPaintLayer && e.renderObject is RenderBox) {
        box = e.renderObject as RenderBox;
        return;
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    final v = WidgetsBinding.instance.platformDispatcher.views.first;
    final win = v.physicalSize / v.devicePixelRatio;
    final g = box!.localToGlobal(PageViewTransform.of(s, box!.size).toScreen(sel.center));
    final start = [g.dx / win.width, g.dy / win.height];
    final path = [
      for (var i = 1; i <= 90; i++)
        [start[0] + 0.25 * sin(i / 90 * pi), start[1] + 0.2 * i / 90]
    ];
    SchedulerBinding.instance.addTimingsCallback(onT);
    scnStep(_scn, 'drag', extra: el
        ? {'act': 'drag', 'p': [start, for (var i = 9; i < 90; i += 9) path[i]], 'hold': 300, 'shot': 'sd_drag'}
        : {'act': 'touch', 'p': start, 'path': path, 'hold': 60, 'during': [1200], 'after': [500, 2500], 'shot': 'sd_drag'});
    await Future.delayed(const Duration(seconds: 6));
    final mid = List.of(timings);
    await Future.delayed(const Duration(seconds: 10));
    SchedulerBinding.instance.removeTimingsCallback(onT);
    final build = [for (final t in mid) t.buildDuration.inMicroseconds ~/ 100];
    final raster = [for (final t in mid) t.rasterDuration.inMicroseconds ~/ 100];
    final total = [for (final t in mid) t.totalSpan.inMicroseconds ~/ 100];
    final moved = container.read(canvasProvider)!.lassoSelection;
    final left = container.read(canvasProvider)!.currentPage!.layers.content.length;
    final img = container.read(canvasProvider)!.currentPage!.layers.content.whereType<ImageElement>().firstOrNull;
    scnStep(_scn, 'frames', ok: mid.length > 20, extra: {
      'n': mid.length, 'n_all': timings.length, 'slow': [for (var i = 0; i < build.length; i++) if (build[i] > 300) '$i:${build[i] ~/ 10}'],
      'build_p50_ms10': percentile(build, 50), 'build_p95_ms10': percentile(build, 95),
      'raster_p50_ms10': percentile(raster, 50), 'raster_p95_ms10': percentile(raster, 95),
      'total_p95_ms10': percentile(total, 95), 'total_max_ms10': percentile(total, 100),
      'bounds_after': moved?.bounds.toString(), 'elements_after': left, 'image_at': img == null ? null : '${img.data.x.round()},${img.data.y.round()}',
    });
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(2).join(' | ')}');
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
