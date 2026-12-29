// The pages panel on a reopened notebook, where most pages are on disk only:
// every thumbnail must come by itself, and opening must not stall.
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_page_strip.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'page_panel';

Future<void> _act(String step, Map<String, Object?> a, {int waitMs = 1500}) async {
  scnStep(_scn, step, extra: a);
  await Future.delayed(Duration(milliseconds: waitMs));
}

/// From inside the app: the Android driver has no taps.
Future<void> _tap(Offset at) async {
  final b = GestureBinding.instance;
  b.handlePointerEvent(PointerDownEvent(pointer: 9001, device: 78, kind: PointerDeviceKind.mouse, position: at));
  await Future<void>.delayed(const Duration(milliseconds: 40));
  b.handlePointerEvent(PointerUpEvent(pointer: 9001, device: 78, kind: PointerDeviceKind.mouse, position: at));
}

List<Element> _all(bool Function(Widget w) test) {
  final out = <Element>[];
  void visit(Element e) {
    if (test(e.widget)) out.add(e);
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return out;
}

/// Thumbnails built, and those with a picture in them.
({int tiles, int ready}) _thumbs() {
  var ready = 0;
  final tiles = _all((w) => w is PageThumb);
  for (final t in tiles) {
    var has = false;
    void visit(Element e) {
      if (e.widget is RawImage) has = true;
      if (!has) e.visitChildren(visit);
    }

    t.visitChildren(visit);
    if (has) ready++;
  }
  return (tiles: tiles.length, ready: ready);
}

Future<void> pagePanel(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  final settings = container.read(appSettingsProvider.notifier);
  NotebookEntry? entry;
  try {
    settings.setPageRail(false);
    await _act('ipad', {'act': 'viewport', 'w': 1180, 'h': 820});
    entry = await library.createNotebook(title: 'scn-panel-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    for (var i = 0; i < 40; i++) {
      if (i > 0) canvas.addPage();
      canvas.goToPage(i);
      final page = container.read(canvasProvider)!.currentPage!;
      final rnd = Random(i);
      for (var k = 0; k < 150; k++) {
        final x = page.width * (0.08 + (k % 15) * 0.055), y = page.height * (0.08 + (k ~/ 15) * 0.08);
        canvas.commitAndEndStroke([
          for (var j = 0; j < 30; j++)
            StrokePoint(x: x + j * 2, y: y + sin(j * 0.6 + rnd.nextDouble()) * 14, pressure: 0.5, timestamp: j * 8)
        ]);
      }
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    await canvas.closeNotebook();

    Future<void> open(String tag, int page, {required bool phone}) async {
      await scnOpenOnCanvas(container, entry!);
      canvas.goToPage(page);
      syncNavigatorKey.currentState!
          .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
      await Future.delayed(const Duration(seconds: 4));
      // As on a big notebook: only the pages around are in memory.
      final all = container.read(canvasProvider)!;
      for (final (i, e) in all.document.pages.indexed) {
        // ignore: invalid_use_of_visible_for_testing_member
        if ((i - page).abs() > 2) canvas.debugEvictPage(e.fileName);
      }
      await scnOneFrame();
      final s = container.read(canvasProvider)!;
      scnStep(_scn, '$tag:opened', extra: {'in_memory': s.pages.length, 'of': s.document.pages.length});
      final chip = _all((w) => w is HwPageChip).last.renderObject! as RenderBox;
      final c = chip.localToGlobal(chip.size.center(Offset.zero));
      final at = <String>[];
      await scnMeasure(_scn, 'open_panel_$tag', () async {
        final clock = Stopwatch()..start();
        await _tap(c);
        var last = -1;
        // The emulator draws in software: half a second a picture.
        while (clock.elapsedMilliseconds < 5000 || clock.elapsedMilliseconds < 15000 && last < _thumbs().tiles) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          final t = _thumbs();
          if (t.ready != last) at.add('${clock.elapsedMilliseconds}ms ${t.ready}/${t.tiles}');
          last = t.ready;
        }
      });
      final t = _thumbs();
      scnStep(_scn, '$tag:all_there', ok: t.tiles > 5 && t.ready == t.tiles, extra: {'timeline': at.join(', ')});
      await _act('$tag:shot', {'act': 'shot', 'shot': 'pp_$tag'});
      // Closed and opened again: every picture is there already.
      await _tap(c);
      await Future.delayed(const Duration(seconds: 1));
      var first = -1;
      await scnMeasure(_scn, 'again_$tag', () async {
        final clock = Stopwatch()..start();
        await _tap(c);
        while (clock.elapsedMilliseconds < 2000) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          final t = _thumbs();
          if (first < 0 && t.tiles > 5 && t.ready == t.tiles) first = clock.elapsedMilliseconds;
        }
      });
      scnStep(_scn, '$tag:again_there', ok: first >= 0 && first < 400, extra: {'ms': first});
      syncNavigatorKey.currentState?.maybePop();
      await Future.delayed(const Duration(seconds: 1));
      await canvas.closeNotebook();
    }

    await open('tab', 20, phone: false);
    settings.setThemeMode(ThemeMode.dark);
    settings.setDarkPage(true);
    await open('dark', 3, phone: false);
    settings.setThemeMode(ThemeMode.light);
    settings.setDarkPage(false);
    await _act('phone', {'act': 'viewport', 'w': 400, 'h': 860});
    await open('phone', 20, phone: true);
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(3).join(' | ')}');
  }
  settings.setThemeMode(ThemeMode.system);
  settings.setDarkPage(false);
  final ent = entry;
  if (ent != null) await library.deleteNotebook(ent);
  scnStep(_scn, 'cleanup');
}
