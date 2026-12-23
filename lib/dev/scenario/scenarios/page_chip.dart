// The page chip, its panel and the pinned column: every state on tablet
// (landscape, portrait), phone, light and dark, 8 and 40 pages. The
// screenshots are the result; the steps check navigation and pinning.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'page_chip';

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

void _scribble(CanvasNotifier canvas, PageData page, int seed) {
  final rnd = Random(seed);
  for (var r = 0; r < 6 + seed % 6; r++) {
    final y0 = page.height * (0.1 + r * 0.07);
    var x = page.width * 0.1;
    while (x < page.width * (0.5 + rnd.nextDouble() * 0.35)) {
      final len = page.width * (0.04 + rnd.nextDouble() * 0.06);
      canvas.commitAndEndStroke([
        for (var k = 0; k < 16; k++)
          StrokePoint(
              x: x + len * k / 15,
              y: y0 + sin(k * 1.3 + rnd.nextDouble()) * 6,
              pressure: 0.5,
              timestamp: k * 16)
      ]);
      x += len + page.width * 0.02;
    }
  }
}

Future<void> pageChip(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  final settings = container.read(appSettingsProvider.notifier);
  NotebookEntry? entry;
  try {
    settings.setPageRail(false);
    await _act('ipad', {'act': 'viewport', 'w': 1180, 'h': 820});
    entry = await library.createNotebook(title: 'scn-pages-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    for (var i = 0; i < 8; i++) {
      if (i > 0) canvas.addPage();
      canvas.goToPage(i);
      _scribble(canvas, container.read(canvasProvider)!.currentPage!, i + 1);
    }
    canvas.goToPage(3);
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 4));
    final l10n = AppLocalizations.of(syncNavigatorKey.currentContext!);
    int page() => container.read(canvasProvider)!.currentPageIndex + 1;
    List<double>? chip() => _centreOf((w) => w is HwPageChip);
    List<double>? tip(String m) => _centreOf((w) => w is Tooltip && w.message == m);

    Future<void> states(String tag, {bool pin = true}) async {
      await _act('$tag:closed', {'act': 'shot', 'shot': 'pc_${tag}_closed'});
      final c = chip();
      scnStep(_scn, '$tag:chip', ok: c != null, extra: {'p': c});
      if (c == null) return;
      await _act('$tag:open', {'act': 'click', 'p': c, 'shot': 'pc_${tag}_open'});
      final pinAt = tip(l10n.chromePinPages);
      scnStep(_scn, '$tag:pin_offered', ok: (pinAt != null) == pin, extra: {'p': pinAt});
      if (pin && pinAt != null) {
        await _act('$tag:pin', {'act': 'click', 'p': pinAt, 'shot': 'pc_${tag}_rail'});
        scnStep(_scn, '$tag:pinned',
            ok: container.read(appSettingsProvider).pageRail && chip() == null);
        final unpin = tip(l10n.chromeUnpinPages);
        await _act('$tag:unpin', {'act': 'click', 'p': unpin});
        scnStep(_scn, '$tag:unpinned', ok: !container.read(appSettingsProvider).pageRail && chip() != null);
      } else {
        await _act('$tag:close', {'act': 'click', 'p': c});
      }
    }

    // Navigation: next arrow, then a tile in the panel.
    final next = tip(l10n.chromeNextPage);
    final before = page();
    await _act('next', {'act': 'click', 'p': next});
    scnStep(_scn, 'next_page', ok: page() == before + 1, extra: {'from': before, 'to': page()});
    await _act('open_for_tile', {'act': 'click', 'p': chip()});
    final tile = _centreOf((w) => w is HwPageTile && w.index == 1);
    await _act('tile', {'act': 'click', 'p': tile});
    scnStep(_scn, 'tile_page', ok: page() == 2 && _centreOf((w) => w is HwPagePanel) == null,
        extra: {'page': page()});
    canvas.goToPage(3);
    await Future.delayed(const Duration(seconds: 1));

    await states('tab');
    settings.setThemeMode(ThemeMode.dark);
    settings.setDarkPage(true);
    await Future.delayed(const Duration(seconds: 2));
    await states('dark');
    settings.setThemeMode(ThemeMode.light);
    settings.setDarkPage(false);
    await _act('portrait', {'act': 'viewport', 'w': 820, 'h': 1180}, waitMs: 2500);
    await states('port', pin: false);
    await _act('phone', {'act': 'viewport', 'w': 400, 'h': 860}, waitMs: 2500);
    await states('phone', pin: false);
    // A long notebook: the panel scrolls to the open page.
    for (var i = 0; i < 32; i++) {
      canvas.addPage();
    }
    canvas.goToPage(30);
    await Future.delayed(const Duration(seconds: 2));
    await states('phone40', pin: false);
    await _act('ipad40', {'act': 'viewport', 'w': 1180, 'h': 820}, waitMs: 2500);
    await states('tab40');
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(2).join(' | ')}');
  }
  try {
    settings.setPageRail(false);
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
