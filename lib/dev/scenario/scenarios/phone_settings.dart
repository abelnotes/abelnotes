// Settings on a phone: list, sections with switches, Back arrow, list after
// Back, light and dark, plus a tablet width to show it is unchanged.
import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

import '../scn_log.dart';

const _scn = 'phone_settings';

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

Future<bool> _touchAt(String step, List<double>? p, {String? shot}) async {
  scnStep(_scn, '$step:find', ok: p != null);
  if (p == null) return false;
  await _act(step, {'act': 'touch', 'p': p, 'hold': 60, if (shot != null) 'after': [1800], if (shot != null) 'shot': shot},
      waitMs: 2200);
  return true;
}

Future<bool> _tap(String step, String label, {String? shot}) => _touchAt(
    step, _centreOf((w) => (w is Text && w.data == label) || (w is Tooltip && w.message == label)),
    shot: shot);

Future<bool> _back(String step, {String? shot}) =>
    _touchAt(step, _centreOf((w) => w is IconButton), shot: shot);

Future<void> _shot(String name) => _act('shot_$name', {'act': 'shot', 'shot': name}, waitMs: 1200);

Future<void> phoneSettings(ProviderContainer container) async {
  final settings = container.read(appSettingsProvider.notifier);
  try {
    await _act('phone', {'act': 'viewport', 'w': 400, 'h': 860}, waitMs: 3000);
    final l10n = AppLocalizations.of(syncNavigatorKey.currentContext!);
    await _tap('start', l10n.onbStartWriting);
    await Future.delayed(const Duration(seconds: 3));
    syncNavigatorKey.currentState?.maybePop();
    await Future.delayed(const Duration(seconds: 3));
    await _tap('more', l10n.libMoreTooltip);
    await _tap('settings', l10n.libSettingsTooltip, shot: 'ps_01_list');
    final sections = [
      (l10n.setSectionGeneral, 'general'),
      (l10n.setSectionInput, 'input'),
      (l10n.setSectionModules, 'modules'),
    ];
    var n = 2;
    for (final (label, id) in sections) {
      if (!await _tap('open_$id', label, shot: 'ps_0${n}_$id')) continue;
      await _act('scroll_$id', {'act': 'touch', 'p': [0.5, 0.8], 'path': [[0.5, 0.4]], 'hold': 200, 'after': [800], 'shot': 'ps_0${n}b_${id}_scrolled'});
      await _back('back_$id', shot: 'ps_0${n}c_list_after_$id');
      n++;
    }
    // Back arrow in the list vs inside a section, same crop.
    await _tap('open_arrow', l10n.setSectionGeneral, shot: 'ps_05_arrow_section');
    await _back('back_arrow', shot: 'ps_06_arrow_list');
    settings.setThemeMode(ThemeMode.dark);
    await _act('dark', {'act': 'shot', 'shot': 'ps_07_dark_list'}, waitMs: 2000);
    await _tap('dark_input', l10n.setSectionInput, shot: 'ps_08_dark_input');
    await _back('dark_back', shot: 'ps_09_dark_list_after');
    settings.setThemeMode(ThemeMode.light);
    await _act('tablet', {'act': 'viewport', 'w': 1180, 'h': 820}, waitMs: 3000);
    await _shot('ps_10_tablet_general');
    await _tap('tab_input', l10n.setSectionInput, shot: 'ps_11_tablet_input');
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(2).join(' | ')}');
  }
  settings.setThemeMode(ThemeMode.system);
  scnStep(_scn, 'cleanup');
}
