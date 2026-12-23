// Big notebook scenario: create a large local notebook, open it as the UI
// does, turn pages, jump far, edit a far page, find a word, close, delete.
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/search/notebook_find.dart';

import '../scn_log.dart';
import '../scn_rss.dart';
import 'scn_support.dart';

const int kScnPages = int.fromEnvironment('ABEL_SCN_PAGES', defaultValue: 1490);
const int kScnStrokes =
    int.fromEnvironment('ABEL_SCN_STROKES', defaultValue: 30);

/// The word the find step looks for; created as text on page N-3.
const String kScnFindWord = 'scnneedle';

/// Sizes come from [pages]/[strokes] (defines are only the defaults), so the
/// tests can run this small.
Future<void> bigOpen(ProviderContainer container,
    {int pages = kScnPages, int strokes = kScnStrokes}) async {
  const scn = 'big_open';
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  final textPage = (pages - 3).clamp(0, pages - 1);
  NotebookEntry? entry;

  // 1. create: the notebook written to disk page by page, as a download
  //    does (the editor never holds it whole).
  final createSw = Stopwatch()..start();
  try {
    entry = await scnSeedBig(container,
        pages: pages, strokes: strokes, textPage: textPage, findWord: kScnFindWord);
    scnStep(scn, 'create', extra: {
      'ms': createSw.elapsedMilliseconds,
      'pages': pages,
      'strokes': strokes,
      'rss_mb': scnRssMb(),
    });
  } catch (e) {
    scnStep(scn, 'create', ok: false, error: '$e');
    try {
      final ent = entry;
      if (ent != null) await library.deleteNotebook(ent);
    } catch (_) {}
    return;
  }

  // 2. open: ms, resident pages, residency flag, RSS.
  final openSw = Stopwatch()..start();
  try {
    await scnOpenOnCanvas(container, entry);
    final s = container.read(canvasProvider)!;
    canvas.setTool(CanvasTool.pen);
    scnStep(scn, 'open', extra: {
      'ms': openSw.elapsedMilliseconds,
      'pages_resident': s.pages.length,
      'pages': s.document.pages.length,
      'residency': CanvasNotifier.pageResidency,
      'rss_mb': scnRssMb(),
    });
  } catch (e) {
    scnStep(scn, 'open', ok: false, error: '$e');
  }

  // 3. turn: 40 sequential pages, p50/p95 of each.
  final turnSw = Stopwatch()..start();
  final times = <int>[];
  try {
    final count = container.read(canvasProvider)!.document.pages.length;
    var idx = container.read(canvasProvider)!.currentPageIndex;
    for (var i = 0; i < 40; i++) {
      idx = (idx + 1) % count;
      final one = Stopwatch()..start();
      canvas.goToPage(idx);
      if (!await scnWaitPage(container, idx)) {
        throw StateError('page $idx not resident after goToPage');
      }
      await scnOneFrame();
      times.add(one.elapsedMilliseconds);
    }
    scnStep(scn, 'turn', extra: {
      'p50': percentile(times, 50),
      'p95': percentile(times, 95),
      'n': times.length,
      'ms': turnSw.elapsedMilliseconds,
    });
  } catch (e) {
    scnStep(scn, 'turn', ok: false, error: '$e');
  }

  // 4. jump: 10 deterministic far pages spread over the notebook.
  final jumpSw = Stopwatch()..start();
  final jtimes = <int>[];
  try {
    final count = container.read(canvasProvider)!.document.pages.length;
    for (var k = 0; k < 10; k++) {
      final idx = ((k * count) ~/ 10).clamp(0, count - 1);
      final one = Stopwatch()..start();
      canvas.goToPage(idx);
      if (!await scnWaitPage(container, idx)) {
        throw StateError('page $idx not resident after goToPage');
      }
      await scnOneFrame();
      jtimes.add(one.elapsedMilliseconds);
    }
    scnStep(scn, 'jump', extra: {
      'p50': percentile(jtimes, 50),
      'p95': percentile(jtimes, 95),
      'n': jtimes.length,
      'ms': jumpSw.elapsedMilliseconds,
    });
  } catch (e) {
    scnStep(scn, 'jump', ok: false, error: '$e');
  }

  // 5. edit_far: one stroke + undo + redo on the last page.
  final editSw = Stopwatch()..start();
  try {
    final count = container.read(canvasProvider)!.document.pages.length;
    final far = count - 1;
    canvas.goToPage(far);
    if (!await scnWaitPage(container, far)) {
      throw StateError('page $far not resident after goToPage');
    }
    await scnOneFrame();
    final s = container.read(canvasProvider)!;
    final fileName = s.currentPageFileName;
    final before = scnStrokeCount(s.pages[fileName]!);
    canvas.commitAndEndStroke(
        syntheticStroke(Random(7), s.document.pages[far].width, s.document.pages[far].height));
    final added = scnStrokeCount(container.read(canvasProvider)!.pages[fileName]!);
    canvas.undo();
    final undone = scnStrokeCount(container.read(canvasProvider)!.pages[fileName]!);
    canvas.redo();
    final redone = scnStrokeCount(container.read(canvasProvider)!.pages[fileName]!);
    if (added != before + 1 || undone != before || redone != before + 1) {
      throw StateError('stroke counts $before/$added/$undone/$redone, want $before/+1/-1/+1');
    }
    scnStep(scn, 'edit_far',
        extra: {'strokes': before, 'ms': editSw.elapsedMilliseconds});
  } catch (e) {
    scnStep(scn, 'edit_far', ok: false, error: '$e');
  }

  // 6. find: the word must match on the text page.
  final findSw = Stopwatch()..start();
  try {
    final s = container.read(canvasProvider)!;
    final pagesMap = {...s.pages, ...await canvas.findStubs()};
    final matches = findInNotebook(s.document, pagesMap, kScnFindWord);
    final hit = matches.any((m) => m.pageIndex == textPage);
    scnStep(scn, 'find',
        ok: hit,
        error: hit ? null : 'no match on page $textPage (${matches.length} matches elsewhere)',
        extra: {'ms': findSw.elapsedMilliseconds, 'matches': matches.length});
  } catch (e) {
    scnStep(scn, 'find', ok: false, error: '$e');
  }

  // 7. close: then delete the scenario notebook (local only).
  final closeSw = Stopwatch()..start();
  try {
    await canvas.closeNotebook();
    await library.deleteNotebook(entry);
    scnStep(scn, 'close',
        extra: {'ms': closeSw.elapsedMilliseconds, 'rss_mb': scnRssMb()});
  } catch (e) {
    scnStep(scn, 'close', ok: false, error: '$e');
    try {
      await library.deleteNotebook(entry);
    } catch (_) {}
  }
}