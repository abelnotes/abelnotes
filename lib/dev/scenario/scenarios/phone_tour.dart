// Screenshots of the phone screens a first-time user meets: welcome, first
// stroke, library, settings, More sheet, pages, export, new notebook, dark
// dock, landscape. The pictures are the result; steps say what was found.
import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

import '../scn_log.dart';

const _scn = 'phone_tour';

Future<void> _act(String step, Map<String, Object?> a, {int waitMs = 1500}) async {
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
        // Only what a tap there would reach: skips offstage copies.
        final c = ro.localToGlobal(ro.size.center(Offset.zero));
        final r = HitTestResult();
        WidgetsBinding.instance.hitTestInView(
            r, c, WidgetsBinding.instance.platformDispatcher.views.first.viewId);
        if (r.path.any((en) => identical(en.target, ro))) {
          hit = c;
          return;
        }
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

List<double>? _text(String t) =>
    _centreOf((w) => (w is Text && w.data == t) || (w is Tooltip && w.message == t));

Future<bool> _tap(String step, String label, {String? shot, int waitMs = 1800}) async {
  final p = _text(label);
  scnStep(_scn, '$step:find', ok: p != null, extra: {'label': label});
  if (p == null) return false;
  await _act(step, {'act': 'touch', 'p': p, 'hold': 60, if (shot != null) 'after': [waitMs], if (shot != null) 'shot': shot},
      waitMs: waitMs + 400);
  return true;
}

Future<void> phoneTour(ProviderContainer container) async {
  final settings = container.read(appSettingsProvider.notifier);
  try {
    await _act('phone', {'act': 'viewport', 'w': 400, 'h': 860}, waitMs: 3000);
    await _act('welcome', {'act': 'shot', 'shot': 'pt_01_welcome'});
    final l10n = AppLocalizations.of(syncNavigatorKey.currentContext!);
    await _tap('start', l10n.onbStartWriting, shot: 'pt_02_editor_first', waitMs: 3000);
    final s = container.read(canvasProvider);
    scnStep(_scn, 'editor', ok: s != null, extra: {
      'tool': s?.currentTool.name,
      'zoom': s?.zoom,
    });
    // A stylus stroke right away, then a finger stroke, as a new user would.
    await _act('pen', {'act': 'pen', 'p': [[0.3, 0.4], [0.4, 0.42], [0.5, 0.4], [0.6, 0.43]], 'shot': 'pt_03_after_pen'});
    final n1 = container.read(canvasProvider)?.currentPage?.layers.content.length ?? -1;
    scnStep(_scn, 'pen_wrote', ok: n1 > 0, extra: {'elements': n1});
    await _act('finger', {'act': 'touch', 'p': [0.3, 0.55], 'path': [[0.4, 0.56], [0.5, 0.55], [0.6, 0.57]], 'hold': 300, 'after': [600], 'shot': 'pt_04_after_finger'});
    final n2 = container.read(canvasProvider)?.currentPage?.layers.content.length ?? -1;
    scnStep(_scn, 'finger', extra: {'elements': n2, 'wrote': n2 > n1});
    await _tap('more', l10n.chromeMore, shot: 'pt_05_more');
    await _act('more_close', {'act': 'key', 'k': 'Escape'});
    await _tap('pages', l10n.chromeAllPages, shot: 'pt_06_page_panel');
    await _act('pages_close', {'act': 'key', 'k': 'Escape'});
    // Sheets of the editor: insert, export, the pages grid, paper.
    await _tap('insert', l10n.chromeInsert, shot: 'pt_06b_insert');
    await _act('insert_close', {'act': 'key', 'k': 'Escape'});
    for (final (id, label) in [
      ('export', l10n.chromeExport),
      ('paper', l10n.csChangePaperType),
    ]) {
      await _tap('more_$id', l10n.chromeMore);
      await _tap(id, label, shot: 'pt_06c_$id');
      await _act('${id}_close', {'act': 'key', 'k': 'Escape'});
    }
    await _tap('grid_panel', l10n.chromeAllPages);
    await _tap('grid', l10n.chromeAllPages, shot: 'pt_06d_grid', waitMs: 2500);
    syncNavigatorKey.currentState?.maybePop();
    await Future.delayed(const Duration(seconds: 1));
    settings.setThemeMode(ThemeMode.dark);
    await _act('dark', {'act': 'shot', 'shot': 'pt_07_dark_dock'}, waitMs: 2000);
    settings.setThemeMode(ThemeMode.light);
    await _act('land', {'act': 'viewport', 'w': 860, 'h': 400}, waitMs: 2500);
    await _act('land_shot', {'act': 'shot', 'shot': 'pt_08_landscape'});
    await _act('port', {'act': 'viewport', 'w': 400, 'h': 860}, waitMs: 2500);
    syncNavigatorKey.currentState?.maybePop();
    await Future.delayed(const Duration(seconds: 3));
    await _act('library', {'act': 'shot', 'shot': 'pt_09_library'});
    await _act('library_scroll', {'act': 'touch', 'p': [0.5, 0.8], 'path': [[0.5, 0.6], [0.5, 0.4]], 'hold': 200, 'after': [800], 'shot': 'pt_09b_library_scrolled'});
    await _tap('new', l10n.libNew, shot: 'pt_10_new_menu');
    await _tap('new_nb', l10n.libNewNotebook, shot: 'pt_10b_new_notebook');
    await _act('new_close', {'act': 'key', 'k': 'Escape'});
    // On a phone Settings sits in the library's own menu.
    if (_text(l10n.libSettingsTooltip) == null) {
      await _tap('library_more', l10n.libMoreTooltip);
    }
    await _tap('settings', l10n.libSettingsTooltip, shot: 'pt_11_settings', waitMs: 2500);
    final sect = _text(l10n.setSectionSync);
    if (sect != null) {
      await _act('section', {'act': 'touch', 'p': sect, 'hold': 60, 'after': [1500], 'shot': 'pt_12_section'}, waitMs: 2000);
      syncNavigatorKey.currentState?.maybePop();
      await Future.delayed(const Duration(seconds: 2));
      await _act('section_back', {'act': 'shot', 'shot': 'pt_13_settings_after_back'});
    } else {
      scnStep(_scn, 'section:find', ok: false);
    }
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(2).join(' | ')}');
  }
  settings.setThemeMode(ThemeMode.system);
  scnStep(_scn, 'cleanup');
}
