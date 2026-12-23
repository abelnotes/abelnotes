// iPad-size window: lasso a selection with a finger (then with the mouse) and
// tap another dock tool once. Logs the tool and the selection after the tap:
// the tap must switch the tool on its own, without a second one.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/canvas_paint_layer.dart';
import 'package:abelnotes/features/canvas/presentation/editor/page_view_transform.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'lasso_tool';

Future<void> _act(String step, Map<String, Object?> a, {int waitMs = 2500}) async {
  scnStep(_scn, step, extra: a);
  await Future.delayed(Duration(milliseconds: waitMs));
}

Size _window() {
  final v = WidgetsBinding.instance.platformDispatcher.views.first;
  return v.physicalSize / v.devicePixelRatio;
}

RenderBox? _box(bool Function(Widget w) test) {
  RenderBox? box;
  void visit(Element e) {
    if (box != null) return;
    if (test(e.widget)) {
      final ro = e.renderObject;
      if (ro is RenderBox && ro.attached && ro.hasSize) {
        box = ro;
        return;
      }
    }
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return box;
}

List<double>? _centreOf(bool Function(Widget w) test) {
  final b = _box(test);
  if (b == null) return null;
  final g = b.localToGlobal(b.size.center(Offset.zero));
  final s = _window();
  return [g.dx / s.width, g.dy / s.height];
}

/// A closed loop around the page's strokes, as window fractions.
List<List<double>>? _loop(ProviderContainer c) {
  final s = c.read(canvasProvider)!;
  final bx = _box((w) => w is CanvasPaintLayer);
  final page = s.currentPage;
  if (bx == null || page == null) return null;
  Rect? r;
  for (final el in page.layers.content) {
    if (el is! StrokeElement) continue;
    for (final p in el.data.points) {
      final q = Rect.fromLTWH(p.x, p.y, 0, 0);
      r = r == null ? q : r.expandToInclude(q);
    }
  }
  if (r == null) return null;
  final view = PageViewTransform.of(s, bx.size);
  final win = _window();
  final out = <List<double>>[];
  for (var i = 0; i <= 24; i++) {
    final a = i / 24 * 2 * pi;
    final p = Offset(r.center.dx + r.width * 0.75 * cos(a),
        r.center.dy + r.height * 0.75 * sin(a));
    final g = bx.localToGlobal(view.toScreen(p));
    out.add([(g.dx / win.width).clamp(0.05, 0.95), (g.dy / win.height).clamp(0.1, 0.75)]);
  }
  return out;
}

void _report(ProviderContainer c, String step, {CanvasTool? want, bool? sel}) {
  final s = c.read(canvasProvider)!;
  final selected = s.lassoSelection?.selectedIds.length;
  final ok = (want == null || s.currentTool == want) &&
      (sel == null || (selected != null) == sel);
  scnStep(_scn, step, ok: ok, extra: {
    'tool': s.currentTool.name,
    'selected': selected,
    if (want != null) 'want': want.name,
  });
}

Future<void> lassoTool(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  NotebookEntry? entry;
  try {
    await _act('ipad', {'act': 'viewport', 'w': 1180, 'h': 820}, waitMs: 1500);
    entry = await library.createNotebook(
        title: 'scn-lasso-tool-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    final rnd = Random(7);
    final s0 = container.read(canvasProvider)!;
    final page = s0.document.pages[s0.currentPageIndex];
    for (var i = 0; i < 8; i++) {
      canvas.commitAndEndStroke(syntheticStroke(rnd, page.width, page.height));
    }
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 4));
    final ctx = syncNavigatorKey.currentContext!;
    final l10n = AppLocalizations.of(ctx);
    List<double>? dockBtn(String label) =>
        _centreOf((w) => w is Tooltip && w.message == label);

    Future<void> round(String dev, String target, CanvasTool want, String label) async {
      Map<String, Object?> tap(List<double> p, String shot) => switch (dev) {
            'touch' => {'act': 'touch', 'p': p, 'hold': 80, 'after': [300], 'shot': shot},
            'pen' => {'act': 'pen', 'p': [p], 'hold': 60, 'after': [300], 'shot': shot},
            _ => {'act': 'click', 'p': p, 'shot': shot},
          };
      final lasso = dockBtn(l10n.chromeToolLasso);
      scnStep(_scn, '$dev:lasso_btn', ok: lasso != null, extra: {'p': lasso});
      if (lasso == null) return;
      await _act('$dev:tap_lasso', tap(lasso, '${dev}_lasso'));
      _report(container, '$dev:after_lasso_tap', want: CanvasTool.lasso);
      final loop = _loop(container);
      if (loop == null) return;
      await _act(
          '$dev:draw_loop',
          switch (dev) {
            'touch' => {'act': 'touch', 'p': loop.first, 'path': loop.sublist(1), 'hold': 60, 'after': [400], 'shot': '${dev}_loop'},
            'pen' => {'act': 'pen', 'p': loop, 'after': [400], 'shot': '${dev}_loop'},
            _ => {'act': 'drag', 'p': loop, 'shot': '${dev}_loop', 'shotAfter': true},
          },
          waitMs: dev == 'mouse' ? 12000 : 3000);
      _report(container, '$dev:after_loop', want: CanvasTool.lasso, sel: true);
      final btn = dockBtn(label);
      if (btn == null) return;
      await _act('$dev:tap_$target', tap(btn, '${dev}_$target'));
      _report(container, '$dev:after_${target}_tap', want: want, sel: false);
    }

    const only = String.fromEnvironment('ABEL_SCN_DEV');
    if (only.isEmpty || only == 'touch') {
      await round('touch', 'pen', CanvasTool.pen, l10n.chromeToolPen);
      await round('touch', 'text', CanvasTool.text, l10n.chromeToolText);
    }
    if (only.isEmpty || only == 'pen') {
      await round('pen', 'pen', CanvasTool.pen, l10n.chromeToolPen);
      await round('pen', 'highlighter', CanvasTool.highlighter, l10n.chromeToolHighlighter);
      await round('pen', 'text', CanvasTool.text, l10n.chromeToolText);
    }
    if (only.isEmpty || only == 'mouse') {
      await round('mouse', 'pen', CanvasTool.pen, l10n.chromeToolPen);
      await round('mouse', 'eraser', CanvasTool.eraserStroke, l10n.chromeToolEraser);
    }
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
