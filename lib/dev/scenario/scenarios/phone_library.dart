// Screenshots of the phone library, import row, More sheet and dark dock,
// plus the library and More sheet at tablet size to show them unchanged.
import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

import '../scn_log.dart';

const _scn = 'phone_library';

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

Future<void> phoneLibrary(ProviderContainer container) async {
  final settings = container.read(appSettingsProvider.notifier);
  Future<void> ink(int argb) async {
    final n = container.read(canvasProvider.notifier);
    final s = container.read(canvasProvider);
    if (s == null) return;
    n.setToolSettings(s.toolSettings.copyWith(color: argb));
  }

  try {
    await _act('phone', {'act': 'viewport', 'w': 400, 'h': 860}, waitMs: 3000);
    final l10n = AppLocalizations.of(syncNavigatorKey.currentContext!);
    await _tap('start', l10n.onbStartWriting, shot: 'pl_01_editor_light', waitMs: 3000);
    // A finger stroke makes the web build treat the device as touch.
    await _act('finger', {'act': 'touch', 'p': [0.3, 0.55], 'path': [[0.4, 0.56], [0.5, 0.55], [0.6, 0.57]], 'hold': 300, 'after': [600]});
    // Dock: black, then light pen colours, light and dark theme.
    await ink(0xFF000000);
    await _act('light_black', {'act': 'shot', 'shot': 'pl_02_dock_light_black'});
    settings.setThemeMode(ThemeMode.dark);
    await _act('dark_black', {'act': 'shot', 'shot': 'pl_03_dock_dark_black'}, waitMs: 2000);
    await ink(0xFF1A1A2E);
    await _act('dark_navy', {'act': 'shot', 'shot': 'pl_04_dock_dark_nearblack'});
    await ink(0xFFE0E0E0);
    await _act('dark_light', {'act': 'shot', 'shot': 'pl_05_dock_dark_lightink'});
    await ink(0xFFE53935);
    await _act('dark_red', {'act': 'shot', 'shot': 'pl_06_dock_dark_red'});
    settings.setThemeMode(ThemeMode.light);
    await ink(0xFF000000);
    await _act('light', {'act': 'shot', 'shot': 'pl_07_dock_light_again'}, waitMs: 1500);
    await _tap('more', l10n.chromeMore, shot: 'pl_08_more_phone');
    await _act('more_close', {'act': 'key', 'k': 'Escape'});
    // Tablet: the same More sheet, which must keep Find in notebook + Open beside.
    await _act('tablet', {'act': 'viewport', 'w': 1180, 'h': 820}, waitMs: 3000);
    await _tap('more_t', l10n.chromeMore, shot: 'pl_09_more_tablet');
    await _act('more_t_close', {'act': 'key', 'k': 'Escape'});
    await _act('phone2', {'act': 'viewport', 'w': 400, 'h': 860}, waitMs: 3000);
    await _act('tablet2', {'act': 'viewport', 'w': 1180, 'h': 820}, waitMs: 3000);
    syncNavigatorKey.currentState?.maybePop();
    await Future.delayed(const Duration(seconds: 3));
    await _act('lib_tablet', {'act': 'shot', 'shot': 'pl_10_library_tablet'});
    await _act('phone3', {'act': 'viewport', 'w': 400, 'h': 860}, waitMs: 3000);
    await _act('lib_phone', {'act': 'shot', 'shot': 'pl_11_library_phone_1nb'});
    await _act('lib_scroll', {'act': 'touch', 'p': [0.5, 0.8], 'path': [[0.5, 0.6], [0.5, 0.3]], 'hold': 200, 'after': [800], 'shot': 'pl_12_library_phone_scrolled'});
    // Compact import row and the chooser it opens.
    await _tap('invite', l10n.libImportInviteTitle, shot: 'pl_13_import_sheet', waitMs: 2000);
    await _act('invite_close', {'act': 'key', 'k': 'Escape'});
    await _act('invite_closed', {'act': 'shot', 'shot': 'pl_14_import_closed'});
    // A folder chip with the notebook filed in it.
    settings.createFolder('Physics');
    await Future.delayed(const Duration(seconds: 1));
    final folder = container.read(appSettingsProvider).folders.firstOrNull;
    final nb = container.read(notebookListProvider).valueOrNull?.firstOrNull;
    scnStep(_scn, 'folder', ok: folder != null && nb != null);
    if (folder != null && nb != null) settings.setNotebookFolder(nb.metadata.id, folder.id);
    await _act('lib_top', {'act': 'touch', 'p': [0.5, 0.3], 'path': [[0.5, 0.6], [0.5, 0.9]], 'hold': 200, 'after': [800]});
    await _tap('chip', 'Physics', shot: 'pl_15_library_folder_chip', waitMs: 2000);
    await _tap('chip_all', l10n.libAllNotebooks, shot: 'pl_16_library_all_chip', waitMs: 2000);
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(2).join(' | ')}');
  }
  settings.setThemeMode(ThemeMode.system);
  scnStep(_scn, 'cleanup');
}
