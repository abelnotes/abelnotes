// Cost of a library of many notebooks: create them, scroll the grid down and
// up, type a search, open and close one. The numbers are the result.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/ui/screens/library_screen.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'lib_perf';
const int _count = int.fromEnvironment('ABEL_SCN_NOTEBOOKS', defaultValue: 150);

ScrollPosition? _longest() {
  ScrollPosition? best;
  void visit(Element e) {
    if (e is StatefulElement && e.state is ScrollableState) {
      final p = (e.state as ScrollableState).position;
      if (p.hasContentDimensions &&
          p.axis == Axis.vertical &&
          p.maxScrollExtent > (best?.maxScrollExtent ?? 0)) {
        best = p;
      }
    }
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return best;
}

Future<void> libPerf(ProviderContainer container) async {
  final library = container.read(notebookListProvider.notifier);
  final canvas = container.read(canvasProvider.notifier);
  final made = <NotebookEntry>[];
  try {
    {
      final sw = Stopwatch();
      final each = <int>[];
      for (var i = 0; i < _count; i++) {
        sw
          ..reset()
          ..start();
        made.add(await library.createNotebook(title: 'scn-lib-$i'));
        each.add(sw.elapsedMicroseconds);
      }
      scnStep(_scn, 'create_each', extra: {
        'first10_us': percentile(each.sublist(0, 10), 50),
        'last10_us': percentile(each.sublist(each.length - 10), 50),
      });
    }
    // Ink on some, so covers have something to show.
    final rnd = Random(3);
    for (var i = 0; i < 12; i++) {
      await scnOpenOnCanvas(container, made[i * 5]);
      final page = container.read(canvasProvider)!.currentPage!;
      for (var k = 0; k < 60; k++) {
        canvas.commitAndEndStroke(syntheticStroke(rnd, page.width, page.height));
      }
      await canvas.closeNotebook();
    }
    // Past the welcome screen of an empty profile.
    syncNavigatorKey.currentState!.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LibraryScreenV2()), (_) => false);
    await Future.delayed(const Duration(seconds: 2));
    final pos = _longest();
    if (pos == null) throw StateError('no scrollable library');
    await scnMeasure(_scn, 'scroll_first', () async {
      for (var i = 0; i < 150; i++) {
        pos.jumpTo(pos.maxScrollExtent * i / 149);
        await scnOneFrame();
      }
    });
    await scnMeasure(_scn, 'scroll_again', () async {
      for (var i = 0; i < 150; i++) {
        pos.jumpTo(pos.maxScrollExtent * (1 - i / 149));
        await scnOneFrame();
      }
    });
    await scnMeasure(_scn, 'rename', () async {
      for (var i = 0; i < 10; i++) {
        await library.renameNotebook(made[i], 'scn-lib-renamed-$i');
        await scnOneFrame();
      }
    });
    final open = Stopwatch()..start();
    await scnOpenOnCanvas(container, made[5]);
    final opened = open.elapsedMilliseconds;
    await scnMeasure(_scn, 'close', canvas.closeNotebook);
    scnStep(_scn, 'open', extra: {'ms': opened});
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(3).join(' | ')}');
  }
  final sw = Stopwatch()..start();
  for (final e in made) {
    try {
      await library.deleteNotebook(e);
    } catch (_) {}
  }
  scnStep(_scn, 'delete', extra: {'ms': sw.elapsedMilliseconds});
}
