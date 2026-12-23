// Dark page + laser-in-dock scenario: opens a notebook in the real editor with
// black, red and blue ink, then asks the driver for screenshots with the dark
// page on and off. Only checks that nothing throws; the pictures are the result.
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

Future<void> darkView(ProviderContainer container) async {
  const scn = 'dark_view';
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  final settings = container.read(appSettingsProvider.notifier);
  NotebookEntry? entry;
  try {
    entry = await library.createNotebook(
        title: 'scn-dark-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    canvas.setTool(CanvasTool.pen);
    final rnd = Random(7);
    for (final color in [0xFF000000, 0xFFD32F2F, 0xFF1565C0]) {
      final s = container.read(canvasProvider)!;
      canvas.setToolSettings(s.toolSettings.copyWith(color: color, strokeWidth: 4));
      final page = s.document.pages[s.currentPageIndex];
      for (var i = 0; i < 3; i++) {
        canvas.commitAndEndStroke(syntheticStroke(rnd, page.width, page.height));
      }
    }
    settings.setLaserInDock(true);
    settings.setDarkPage(true);
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 3));
    scnStep(scn, 'dark_on', extra: {'shot': 'dark_on'});
    await Future.delayed(const Duration(seconds: 2));
    settings.setDarkPage(false);
    await Future.delayed(const Duration(seconds: 2));
    scnStep(scn, 'dark_off', extra: {'shot': 'dark_off'});
    await Future.delayed(const Duration(seconds: 2));
    settings.setLaserInDock(false);
  } catch (e) {
    scnStep(scn, 'run', ok: false, error: '$e');
  }
  try {
    syncNavigatorKey.currentState?.maybePop();
    await canvas.closeNotebook();
    final ent = entry;
    if (ent != null) await library.deleteNotebook(ent);
    scnStep(scn, 'cleanup');
  } catch (e) {
    scnStep(scn, 'cleanup', ok: false, error: '$e');
  }
}
