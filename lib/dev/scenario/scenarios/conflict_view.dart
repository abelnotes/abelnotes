// Screenshots of the conflict screen: tablet and phone, light and dark, an
// edit on both sides and a page deleted elsewhere.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/canvas/presentation/conflict_resolution_screen.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'conflict_view';

Future<void> _act(String step, Map<String, Object?> a, {int waitMs = 1500}) async {
  scnStep(_scn, step, extra: a);
  await Future.delayed(Duration(milliseconds: waitMs));
}

ContentElement _wave(String id, double y, int color) => ContentElement.stroke(
      id: id,
      zIndex: 0,
      data: StrokeData(color: color, baseWidth: 3, points: [
        for (var i = 0; i < 30; i++)
          StrokePoint(x: 60 + i * 14, y: y + (i.isEven ? 0 : 18)),
      ]),
    );

Future<void> conflictView(ProviderContainer container) async {
  final library = container.read(notebookListProvider.notifier);
  final settings = container.read(appSettingsProvider.notifier);
  NotebookEntry? entry;
  try {
    entry = await library.createNotebook(title: 'scn-conflict');
    await scnOpenOnCanvas(container, entry);
    final canvas = container.read(canvasProvider.notifier);
    final page = container.read(canvasProvider)!.currentPage!;
    PageData version(List<ContentElement> content) =>
        page.copyWith(layers: page.layers.copyWith(content: content));
    final ours = version([_wave('a', 120, 0xFF1A1A1A), _wave('b', 220, 0xFF1A1A1A)]);
    final theirs = version([_wave('a', 120, 0xFF1A1A1A)]);
    canvas.state = container.read(canvasProvider)!.copyWith(pendingConflicts: [
      for (var i = 1; i <= 4; i++)
        PageConflict(
            fileName: 'c$i',
            pageNumber: i,
            chapterName: i == 1 ? 'Reti elettriche' : null,
            localPage: ours,
            remotePage: theirs,
            isDeletion: i == 2),
    ]);
    final nav = syncNavigatorKey.currentState!;
    nav.push(MaterialPageRoute(builder: (_) => const ConflictResolutionScreen()));
    for (final (tag, w, h) in [('tablet', 1180, 820), ('phone', 390, 844)]) {
      await _act('$tag:size', {'act': 'viewport', 'w': w, 'h': h});
      for (final theme in [ThemeMode.light, ThemeMode.dark]) {
        settings.setThemeMode(theme);
        await Future.delayed(const Duration(milliseconds: 800));
        await _act('$tag:${theme.name}',
            {'act': 'shot', 'shot': 'cf_${tag}_${theme.name}'});
      }
    }
    nav.pop();
  } finally {
    settings.setThemeMode(ThemeMode.system);
    container.read(canvasProvider.notifier).dismissConflicts();
    if (entry != null) await library.deleteNotebook(entry);
    scnStep(_scn, 'cleanup');
  }
}
