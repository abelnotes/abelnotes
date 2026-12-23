// The page shown before a LaTeX or Markdown export: what was read beside its ink.

import 'dart:async';
import 'dart:ui' show Rect;

import 'package:abelnotes/features/latex/page_reader.dart';
import 'package:abelnotes/features/latex/read_review.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _box = Rect.fromLTWH(0, 0, 100, 20);
List<PageBlock> _blocks() => [
      const TextBlock(_box, 'typed words', typed: true),
      const TextBlock(_box, 'read words', ids: {'a'}),
      const FormulaBlock(_box, 'x+1', unsure: true, ids: {'b'}),
      const CircuitBlock(_box, r'\draw;', {'c'}),
    ];

void main() {
  late List<ReadPage> saved;
  late Completer<void> second;
  bool? closedWith;
  var saves = true;
  final inked = <PageBlock>[];

  Future<void> open(WidgetTester t, {bool pictures = false, Size size = const Size(1200, 900)}) async {
    saved = [];
    second = Completer();
    closedWith = null;
    saves = true;
    inked.clear();
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (c) => TextButton(
          child: const Text('go'),
          onPressed: () async => closedWith = await Navigator.of(c).push<bool>(MaterialPageRoute(
            builder: (_) => ReadReview(
              title: 'LaTeX',
              total: 2,
              circuitsAsPictures: pictures,
              read: (add, stopped) async {
                add(ReadPage('p1', 1, 500, _blocks()));
                await second.future;
                if (!stopped()) add(ReadPage('p2', 2, 500, [const TextBlock(_box, 'last', ids: {'z'})]));
                return true;
              },
              ink: (p, b) async {
                inked.add(b);
                return null;
              },
              save: (pages) async {
                saved = pages;
                return saves;
              },
            ),
          )),
        ),
      ),
    ));
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> finish(WidgetTester t) async {
    second.complete();
    await t.pumpAndSettle();
  }

  bool canSave(WidgetTester t) => t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).enabled;

  testWidgets('the document grows while it is read; one save writes all of it', (t) async {
    await open(t);
    expect(find.text('Reading page 2 of 2…'), findsOneWidget);
    expect(find.text('read words'), findsOneWidget);
    // Pressed early, it waits for the last page.
    await t.tap(find.text('Save'));
    await t.pump();
    expect(saved, isEmpty);
    // Only the circuit is drawn: the rest shows as it was read.
    expect(inked, everyElement(isA<CircuitBlock>()));
    await finish(t);
    expect(saved.map((p) => p.number), [1, 2]);
    expect(closedWith, isTrue);
  });

  testWidgets('the unsure ones alone, until they are said to be right', (t) async {
    await open(t);
    await finish(t);
    await t.tap(find.text('1 to check'));
    await t.pumpAndSettle();
    expect(find.text('read words'), findsNothing);
    await t.tap(find.byTooltip('Looks right'));
    await t.pumpAndSettle();
    expect(find.text('1 to check'), findsNothing);
    expect(find.text('read words'), findsOneWidget);
  });

  testWidgets('a piece shows its ink when tapped, typed text has none', (t) async {
    await open(t);
    await finish(t);
    expect(find.byTooltip('Edit'), findsNothing);
    await t.tap(find.text('typed words'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Edit'), findsNothing);
    await t.tap(find.text('read words'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Edit'), findsOneWidget);
    expect(inked.whereType<TextBlock>().single.text, 'read words');
    await t.tap(find.text('read words').first);
    await t.pumpAndSettle();
    expect(find.byTooltip('Edit'), findsNothing);
  });

  testWidgets('a wrong reading is put right, or kept as a picture and back', (t) async {
    await open(t);
    await finish(t);
    await t.tap(find.text('read words'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Edit'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'better words');
    await t.tap(find.widgetWithText(FilledButton, 'Save').last);
    await t.pumpAndSettle();
    expect(find.text('better words'), findsNWidgets(2)); // in the document and beside its ink
    await t.tap(find.byTooltip('Keep as picture'));
    await t.pumpAndSettle();
    expect(find.text('Stays a picture'), findsOneWidget);
    await t.tap(find.byTooltip('Back to what was read'));
    await t.pumpAndSettle();
    expect(find.text('Stays a picture'), findsNothing);
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect((saved.first.blocks[1] as TextBlock).text, 'better words');
    expect(saved.first.blocks[1].ids, {'a'});
  });

  testWidgets('leaving asks only when something was corrected', (t) async {
    await open(t);
    await finish(t);
    await t.tap(find.text('1 to check'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Looks right'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('read words'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('Discard'));
    await t.pumpAndSettle();
    expect(closedWith, isFalse);
  });

  testWidgets('leaving while pages are read stops the reading', (t) async {
    await open(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    second.complete();
    await t.pumpAndSettle();
    expect(find.text('go'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('backing out of the file dialog keeps the page open', (t) async {
    await open(t);
    await finish(t);
    saves = false;
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('read words'), findsOneWidget);
    expect(canSave(t), isTrue);
  });

  testWidgets('Markdown shows circuits as pictures; a phone fits', (t) async {
    await open(t, pictures: true, size: const Size(360, 740));
    await finish(t);
    await t.tap(find.text('read words'));
    await t.pumpAndSettle();
    expect(inked.whereType<CircuitBlock>(), isNotEmpty);
    expect(find.byTooltip('Keep as picture'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
