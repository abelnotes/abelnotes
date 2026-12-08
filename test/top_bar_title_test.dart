// A short notebook title is never cut by the top bar on a phone: the free
// room goes to the title before the spacer, and the finger switch collapses
// to one button on narrow bars.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/editor/hw_editor_chrome.dart';
import 'package:abelnotes/ui/primitives/sync_badge.dart';

// The test font is wider than the real one, so the titles are short ones.
void main() {
  for (final (w, name) in [(320.0, 'Note'), (412.0, 'Notes'), (540.0, 'Taccuino')]) {
    testWidgets('title "$name" is whole on a ${w.toInt()} dp bar',
        (tester) async {
      tester.view.physicalSize = Size(w, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(children: [
              HwEditorTopBar(
                notebookTitle: name,
                coverColor: const Color(0xFF884422),
                currentPage: 1,
                totalPages: 1,
                dirty: false,
                canUndo: true,
                canRedo: false,
                syncState: HwSyncState.ok,
                onBack: () {},
                onUndo: () {},
                onRedo: () {},
                onPagesTap: () {},
                onAddPage: () {},
                onImportFileTap: () {},
                onMoreTap: () {},
                touchDraws: false,
                onSetTouchDraws: (_) {},
              ),
            ]),
          ),
        ),
      ));
      final title = find.text(name);
      expect(title, findsOneWidget);
      final p = tester.renderObject<RenderParagraph>(title);
      expect(p.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
