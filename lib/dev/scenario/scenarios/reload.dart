// Reload scenario (web): a notebook written to disk survives a page reload.
// First run seeds 200 pages, edits one far page, waits until every write is
// stored and asks the driver to reload; the run after the reload reopens it
// and checks the edit, the text page and the last page, then deletes it.
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/platform/web_update.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/search/notebook_find.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _title = 'scn-reload';
const _pages = 200;
const _edited = 120;
const _textPage = 150;
const _word = 'scnreloadneedle';

Future<void> reload(ProviderContainer container) async {
  const scn = 'reload';
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  await library.refresh();
  final existing = (container.read(notebookListProvider).valueOrNull ?? [])
      .where((e) => e.metadata.title == _title)
      .toList();

  if (existing.isEmpty) {
    try {
      final entry = await scnSeedBig(container,
          pages: _pages, strokes: 10, textPage: _textPage, findWord: _word,
          title: _title);
      await scnOpenOnCanvas(container, entry);
      canvas.goToPage(_edited);
      if (!await scnWaitPage(container, _edited)) {
        throw StateError('page $_edited not resident');
      }
      final s = container.read(canvasProvider)!;
      final pe = s.document.pages[_edited];
      canvas.setTool(CanvasTool.pen);
      canvas.commitAndEndStroke(syntheticStroke(Random(5), pe.width, pe.height));
      await canvas.save();
      await canvas.closeNotebook();
      final up = platformWebUpdate();
      final end = DateTime.now().add(const Duration(seconds: 60));
      while (up != null &&
          !up.settledFor(const Duration(milliseconds: 500)) &&
          DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      scnStep(scn, 'seeded', extra: {'reload': true});
    } catch (e) {
      scnStep(scn, 'seeded', ok: false, error: '$e');
    }
    return Future<void>.delayed(const Duration(days: 1)); // the reload ends it
  }

  final entry = existing.first;
  try {
    await scnOpenOnCanvas(container, entry);
    final s0 = container.read(canvasProvider)!;
    if (s0.document.pages.length != _pages) {
      throw StateError('${s0.document.pages.length} pages after reload, want $_pages');
    }
    canvas.goToPage(_edited);
    if (!await scnWaitPage(container, _edited)) {
      throw StateError('page $_edited not resident');
    }
    final s = container.read(canvasProvider)!;
    final n = scnStrokeCount(s.pages[s.currentPageFileName]!);
    if (n != 11) throw StateError('page $_edited has $n strokes, want 11');
    canvas.goToPage(_pages - 1);
    if (!await scnWaitPage(container, _pages - 1)) {
      throw StateError('last page not resident');
    }
    final s2 = container.read(canvasProvider)!;
    final hits = findInNotebook(
        s2.document, {...s2.pages, ...await canvas.findStubs()}, _word);
    if (!hits.any((m) => m.pageIndex == _textPage)) {
      throw StateError('text page lost');
    }
    scnStep(scn, 'reopened', extra: {'pages': _pages});
  } catch (e) {
    scnStep(scn, 'reopened', ok: false, error: '$e');
  }
  try {
    await canvas.closeNotebook();
    await library.deleteNotebook(entry);
  } catch (_) {}
}
