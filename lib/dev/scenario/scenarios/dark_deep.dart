// Dark page across every layer and interaction drawn over the page: swipe
// preview, eraser, lasso + handles, laser, text editing, zoom, find bar,
// app dark theme and a phone-size window. The web driver performs the pointer
// actions and takes a screenshot per state; the pictures are the result.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'dark_deep';

Future<void> _act(String step, Map<String, Object?> a,
    {int waitMs = 5000}) async {
  scnStep(_scn, step, extra: a);
  await Future.delayed(Duration(milliseconds: waitMs));
}

Future<void> darkDeep(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  final settings = container.read(appSettingsProvider.notifier);
  NotebookEntry? entry;
  try {
    entry = await library.createNotebook(
        title: 'scn-dark-deep-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    final rnd = Random(7);
    // Two pages of black, red and blue ink.
    for (var pg = 0; pg < 2; pg++) {
      if (pg == 1) canvas.addPage();
      for (final color in [0xFF000000, 0xFFD32F2F, 0xFF1565C0]) {
        final s = container.read(canvasProvider)!;
        canvas.setToolSettings(
            s.toolSettings.copyWith(color: color, strokeWidth: 4));
        final page = s.document.pages[s.currentPageIndex];
        for (var i = 0; i < 3; i++) {
          canvas.commitAndEndStroke(
              syntheticStroke(rnd, page.width, page.height));
        }
      }
    }
    canvas.goToPage(0);
    settings.setLaserInDock(true);
    settings.setMouseDraws(true);
    settings.setDarkPage(true);
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 4));
    await _act('base', {'act': 'shot', 'shot': 'dd_base'});

    canvas.setTool(CanvasTool.pan);
    await _act('swipe_next', {
      'act': 'drag',
      'p': [[0.70, 0.5], [0.40, 0.5], [0.12, 0.5]],
      'hold': 900,
      'shot': 'dd_swipe_next'
    }, waitMs: 3500);
    canvas.goToPage(1);
    await Future.delayed(const Duration(seconds: 2));
    await _act('swipe_prev', {
      'act': 'drag',
      'p': [[0.30, 0.5], [0.60, 0.5], [0.88, 0.5]],
      'hold': 900,
      'shot': 'dd_swipe_prev'
    }, waitMs: 3500);
    canvas.goToPage(0);
    await Future.delayed(const Duration(seconds: 2));

    canvas.setTool(CanvasTool.eraserStandard);
    await _act('eraser_press', {
      'act': 'drag',
      'p': [[0.06, 0.50], [0.18, 0.62], [0.30, 0.80]],
      'hold': 600,
      'shot': 'dd_eraser'
    });
    await _act('erased', {'act': 'shot', 'shot': 'dd_erased'}, waitMs: 1500);

    canvas.setTool(CanvasTool.lasso);
    await _act('lasso_draw', {
      'act': 'drag',
      'p': [[0.02, 0.33], [0.34, 0.33], [0.34, 0.84], [0.02, 0.84], [0.02, 0.34]],
      'hold': 300,
      'shot': 'dd_lasso_drawing'
    });
    await _act('lasso_selected', {'act': 'shot', 'shot': 'dd_lasso_selected'});
    await _act('lasso_clear', {'act': 'key', 'k': 'Escape'});
    await _act('pages_grid', {'act': 'click', 'p': [0.065, 0.925]});
    await _act('pages_grid_shot', {'act': 'shot', 'shot': 'dd_pages_grid'});
    await _act('pages_grid_close', {'act': 'key', 'k': 'Escape'});

    canvas.setTool(CanvasTool.laser);
    await _act('laser', {
      'act': 'drag',
      'p': [[0.30, 0.6], [0.50, 0.5], [0.70, 0.6]],
      'hold': 150,
      'shot': 'dd_laser'
    });

    canvas.setTool(CanvasTool.text);
    await _act('text_tap', {'act': 'click', 'p': [0.45, 0.75]});
    await _act('text_type', {'act': 'type', 'text': 'Dark text'});
    await _act('text_edit', {'act': 'shot', 'shot': 'dd_text_edit'});
    await _act('text_done', {'act': 'key', 'k': 'Escape'});

    canvas.setTool(CanvasTool.pan);
    await _act('zoom', {
      'act': 'wheel',
      'p': [0.18, 0.65],
      'dy': -200,
      'ctrl': true,
      'shot': 'dd_zoom_moving'
    }, waitMs: 1500);
    await _act('zoom_settled', {'act': 'shot', 'shot': 'dd_zoom_settled'});

    await _act('find', {'act': 'key', 'k': 'Control+f'});
    await _act('find_type', {'act': 'type', 'text': 'a'});
    await _act('find_bar', {'act': 'shot', 'shot': 'dd_find'});
    await _act('find_close', {'act': 'key', 'k': 'Escape'});

    final theme = container.read(appSettingsProvider).themeMode;
    settings.setThemeMode(ThemeMode.dark);
    await Future.delayed(const Duration(seconds: 2));
    await _act('app_dark', {'act': 'shot', 'shot': 'dd_app_dark'});
    settings.setThemeMode(theme);

    await _act('phone', {'act': 'viewport', 'w': 390, 'h': 844},
        waitMs: 3000);
    await _act('phone_shot', {'act': 'shot', 'shot': 'dd_phone'});
    await _act('tablet', {'act': 'viewport', 'w': 1280, 'h': 800});
  } catch (e) {
    scnStep(_scn, 'run', ok: false, error: '$e');
  }
  try {
    settings.setDarkPage(false);
    settings.setLaserInDock(false);
    settings.setMouseDraws(false);
    syncNavigatorKey.currentState?.maybePop();
    await canvas.closeNotebook();
    final ent = entry;
    if (ent != null) await library.deleteNotebook(ent);
    scnStep(_scn, 'cleanup');
  } catch (e) {
    scnStep(_scn, 'cleanup', ok: false, error: '$e');
  }
}
