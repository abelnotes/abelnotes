// iPad-size window, finger only: Duplicate and Copy from the selection bar and
// from the long-press menu, with screenshots while the finger is down and at
// fixed times after it lifts. Logs the page's element count and the selection
// after each step: the pictures and counts are the result.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/canvas_paint_layer.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_widgets.dart';
import 'package:abelnotes/features/canvas/presentation/editor/page_view_transform.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'touch_dup';
const _after = [0, 80, 200, 400, 800, 1500];

Future<void> _act(String step, Map<String, Object?> a, {int waitMs = 4000}) async {
  scnStep(_scn, step, extra: a);
  await Future.delayed(Duration(milliseconds: waitMs));
}

/// The selection's centre on screen, as fractions of the window.
List<double>? _selectionCentre(ProviderContainer c) {
  final s = c.read(canvasProvider)!;
  final b = s.lassoSelection?.bounds;
  RenderBox? box;
  void visit(Element e) {
    if (box != null) return;
    if (e.widget is CanvasPaintLayer) {
      final ro = e.renderObject;
      if (ro is RenderBox && ro.attached && ro.hasSize) box = ro;
      return;
    }
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  final bx = box;
  if (b == null || bx == null) return null;
  final local = PageViewTransform.of(s, bx.size).toScreen(b.center);
  final g = bx.localToGlobal(local);
  final v = WidgetsBinding.instance.platformDispatcher.views.first;
  final size = v.physicalSize / v.devicePixelRatio;
  return [g.dx / size.width, g.dy / size.height];
}

/// Centre of the first widget matching [test], as fractions of the window.
List<double>? _find(bool Function(Widget w) test) {
  Offset? hit;
  void visit(Element e) {
    if (hit != null) return;
    if (test(e.widget)) {
      final ro = e.renderObject;
      if (ro is RenderBox && ro.attached && ro.hasSize) {
        hit = ro.localToGlobal(ro.size.center(Offset.zero));
        return;
      }
    }
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  final h = hit;
  if (h == null) return null;
  final v = WidgetsBinding.instance.platformDispatcher.views.first;
  final size = v.physicalSize / v.devicePixelRatio;
  return [h.dx / size.width, h.dy / size.height];
}

void _report(ProviderContainer c, String step) {
  final s = c.read(canvasProvider)!;
  scnStep(_scn, '$step:state', extra: {
    'elements': s.currentPage?.layers.content.length,
    'selected': s.lassoSelection?.selectedIds.length,
    'bounds': s.lassoSelection?.bounds.toString(),
    'menu_open': _find((w) => w is PopupMenuItem) != null,
  });
}

Future<void> touchDup(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  NotebookEntry? entry;
  try {
    await _act('ipad', {'act': 'viewport', 'w': 1180, 'h': 820}, waitMs: 1500);
    entry = await library.createNotebook(
        title: 'scn-touch-dup-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    final rnd = Random(5);
    final s0 = container.read(canvasProvider)!;
    final page = s0.document.pages[s0.currentPageIndex];
    for (var i = 0; i < 6; i++) {
      canvas.commitAndEndStroke(syntheticStroke(rnd, page.width, page.height));
    }
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 4));
    canvas.setTool(CanvasTool.lasso);
    canvas.selectAll();
    await Future.delayed(const Duration(seconds: 1));
    await _act('sel', {'act': 'shot', 'shot': 'td_sel'}, waitMs: 1500);
    _report(container, 'sel');

    // 1. Duplicate from the selection bar.
    final dup = _find((w) => w is FloatingActionBtn && w.icon == Icons.copy_all_rounded);
    scnStep(_scn, 'bar_dup_pos', ok: dup != null, extra: {'p': dup});
    if (dup != null) {
      await _act('bar_dup', {'act': 'touch', 'p': dup, 'hold': 90, 'after': _after, 'shot': 'td_bardup'});
      _report(container, 'bar_dup');
    }

    // 2. Copy from the selection bar.
    final copy = _find((w) => w is FloatingActionBtn && w.icon == Icons.copy_rounded);
    if (copy != null) {
      await _act('bar_copy', {'act': 'touch', 'p': copy, 'hold': 90, 'after': _after, 'shot': 'td_barcopy'});
      _report(container, 'bar_copy');
    }

    // 3. Long press on the selection, then Duplicate in the menu.
    Future<void> menuItem(String value, String tag) async {
      // On empty paper beside the selection: a finger inside it drags it.
      final sc = _selectionCentre(container);
      final centre = sc == null ? null : [sc[0] + 0.35, sc[1] - 0.25];
      scnStep(_scn, '$tag:target', ok: centre != null, extra: {'p': centre});
      if (centre == null) return;
      await _act('${tag}_hold', {
        'act': 'touch', 'p': centre, 'hold': 1100,
        'during': [300, 700, 1000], 'after': [100, 500], 'shot': 'td_${tag}lp'
      }, waitMs: 4500);
      _report(container, '${tag}_hold');
      final item = _find((w) => w is PopupMenuItem && w.value == value);
      scnStep(_scn, '${tag}_item_pos', ok: item != null, extra: {'p': item});
      if (item != null) {
        await _act('${tag}_tap', {'act': 'touch', 'p': item, 'hold': 90, 'after': _after, 'shot': 'td_${tag}menu'});
        _report(container, '${tag}_tap');
      }
    }

    // As on an iPad once the Pencil has been seen: fingers move the page, so
    // a finger held on the lasso selection opens the menu instead of dragging.
    container.read(appSettingsProvider.notifier).setStylusOnlyDrawing(true);
    await Future.delayed(const Duration(seconds: 1));
    _report(container, 'finger_pans');
    await menuItem('duplicate_sel', 'mdup');
    await menuItem('copy', 'mcopy');
  } catch (e) {
    scnStep(_scn, 'run', ok: false, error: '$e');
  }
  try {
    container.read(appSettingsProvider.notifier).setStylusOnlyDrawing(false);
    syncNavigatorKey.currentState?.maybePop();
    await canvas.closeNotebook();
    final ent = entry;
    if (ent != null) await library.deleteNotebook(ent);
    scnStep(_scn, 'cleanup');
  } catch (e) {
    scnStep(_scn, 'cleanup', ok: false, error: '$e');
  }
}
