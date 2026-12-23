// Screenshots of the pen panel's Recent row and of a picture that cannot be
// decoded, light and dark, tablet and phone size. The pictures are the result.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/preset_colors_provider.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'ui_check';

Future<void> _act(String step, Map<String, Object?> a, {int waitMs = 2000}) async {
  scnStep(_scn, step, extra: a);
  await Future.delayed(Duration(milliseconds: waitMs));
}

List<double>? _centreOf(bool Function(Widget w) test) {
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
  final s = v.physicalSize / v.devicePixelRatio;
  return [h.dx / s.width, h.dy / s.height];
}

Future<void> uiCheck(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  final settings = container.read(appSettingsProvider.notifier);
  NotebookEntry? entry;
  try {
    await _act('ipad', {'act': 'viewport', 'w': 1180, 'h': 820}, waitMs: 1500);
    entry = await library.createNotebook(title: 'scn-ui-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    final page = container.read(canvasProvider)!.currentPage!;
    // Not an image: its decode fails, so it is drawn as a broken picture.
    canvas.addImageElement(Offset(page.width * 0.1, page.height * 0.05), 'broken.jpg',
        Uint8List.fromList(List.filled(2048, 7)), page.width * 0.5, page.width * 0.35);
    canvas.deselectElement();
    final presets = container.read(presetColorsProvider);
    final recent = container.read(recentColorsProvider.notifier);
    for (final c in [0xFF4DB6AC, 0xFFFF7043, 0xFF5C6BC0]) {
      recent.use(c, presets);
    }
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 4));
    final l10n = AppLocalizations.of(syncNavigatorKey.currentContext!);
    canvas.setTool(CanvasTool.pen);
    await Future.delayed(const Duration(seconds: 1));

    Future<void> shots(String tag) async {
      await _act('$tag:page', {'act': 'shot', 'shot': 'ui_${tag}_page'});
      final pen = _centreOf((w) => w is Tooltip && w.message == l10n.chromeToolPen);
      scnStep(_scn, '$tag:pen', ok: pen != null, extra: {'p': pen});
      if (pen == null) return;
      await _act('$tag:open', {'act': 'click', 'p': pen, 'shot': 'ui_${tag}_popup'});
      final row = _centreOf((w) => w is Text && w.data == l10n.chromeRecentColors);
      scnStep(_scn, '$tag:recent_row', ok: row != null, extra: {'p': row});
      await _act('$tag:close', {'act': 'key', 'k': 'Escape'});
      await _act('$tag:close2', {'act': 'click', 'p': pen}, waitMs: 500);
      await _act('$tag:close3', {'act': 'click', 'p': pen});
    }

    await shots('light');
    settings.setThemeMode(ThemeMode.dark);
    settings.setDarkPage(true);
    await Future.delayed(const Duration(seconds: 2));
    await shots('dark');
    settings.setThemeMode(ThemeMode.light);
    settings.setDarkPage(false);
    await _act('phone', {'act': 'viewport', 'w': 400, 'h': 860}, waitMs: 2500);
    await shots('phone');
  } catch (e) {
    scnStep(_scn, 'run', ok: false, error: '$e');
  }
  try {
    settings.setThemeMode(ThemeMode.system);
    settings.setDarkPage(false);
    syncNavigatorKey.currentState?.maybePop();
    await canvas.closeNotebook();
    final ent = entry;
    if (ent != null) await library.deleteNotebook(ent);
    scnStep(_scn, 'cleanup');
  } catch (e) {
    scnStep(_scn, 'cleanup', ok: false, error: '$e');
  }
}
