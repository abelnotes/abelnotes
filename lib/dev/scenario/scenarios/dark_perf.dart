// Cost of the dark page filter: the same pan sweep over a busy page with the
// filter off and on (twice each, alternating), per-step wall time and the
// engine's frame timings. The numbers are the result; no screenshots.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'dark_perf';

Future<void> darkPerf(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  final settings = container.read(appSettingsProvider.notifier);
  final wasDark = container.read(appSettingsProvider).darkPage;
  NotebookEntry? entry;
  try {
    entry = await library.createNotebook(
        title: 'scn-dark-perf-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    final rnd = Random(11);
    final s0 = container.read(canvasProvider)!;
    final page = s0.document.pages[s0.currentPageIndex];
    for (var i = 0; i < 600; i++) {
      canvas.commitAndEndStroke(syntheticStroke(rnd, page.width, page.height));
    }
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 4));

    for (final dark in [false, true, false, true]) {
      settings.setDarkPage(dark);
      await Future.delayed(const Duration(seconds: 2));
      final timings = <FrameTiming>[];
      void onTimings(List<FrameTiming> t) => timings.addAll(t);
      SchedulerBinding.instance.addTimingsCallback(onTimings);
      final steps = <int>[];
      final s = container.read(canvasProvider)!;
      final base = s.panOffset;
      for (var i = 0; i < 120; i++) {
        final sw = Stopwatch()..start();
        canvas.setZoomAndPan(s.zoom, base + Offset(sin(i / 8) * 120, i * 1.5));
        await scnOneFrame();
        steps.add(sw.elapsedMicroseconds);
      }
      await Future.delayed(const Duration(milliseconds: 500));
      SchedulerBinding.instance.removeTimingsCallback(onTimings);
      canvas.setZoomAndPan(s.zoom, base);
      List<int> us(int Function(FrameTiming) f) => [for (final t in timings) f(t)];
      final build = us((t) => t.buildDuration.inMicroseconds);
      final raster = us((t) => t.rasterDuration.inMicroseconds);
      scnStep(_scn, dark ? 'dark' : 'light', extra: {
        'step_p50_us': percentile(steps, 50),
        'step_p95_us': percentile(steps, 95),
        'frames': timings.length,
        'build_p50_us': build.isEmpty ? null : percentile(build, 50),
        'build_p95_us': build.isEmpty ? null : percentile(build, 95),
        'raster_p50_us': raster.isEmpty ? null : percentile(raster, 50),
        'raster_p95_us': raster.isEmpty ? null : percentile(raster, 95),
      });
    }
  } catch (e) {
    scnStep(_scn, 'run', ok: false, error: '$e');
  }
  try {
    settings.setDarkPage(wasDark);
    syncNavigatorKey.currentState?.maybePop();
    await canvas.closeNotebook();
    final ent = entry;
    if (ent != null) await library.deleteNotebook(ent);
    scnStep(_scn, 'cleanup');
  } catch (e) {
    scnStep(_scn, 'cleanup', ok: false, error: '$e');
  }
}
