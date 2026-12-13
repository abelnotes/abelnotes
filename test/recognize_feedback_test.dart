// Recognize never ends silently: every "nothing changed" outcome has a
// message, and the one-time lasso hint waits for real writing.

import 'dart:convert';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/editor_widgets.dart';
import 'package:abelnotes/features/canvas/presentation/editor/recognize_feedback.dart';
import 'package:abelnotes/features/modules/recognize_route.dart';
import 'package:abelnotes/l10n/app_localizations_en.dart';
import 'package:abelnotes/l10n/app_localizations_it.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('messages', () {
    test('an empty result says so', () {
      expect(recognizeNoteText(AppLocalizationsEn(), RecognizeNote.nothingRecognized),
          'Nothing recognized in the selection.');
      expect(recognizeNoteText(AppLocalizationsIt(), RecognizeNote.nothingRecognized),
          'Niente da riconoscere nella selezione.');
    });

    test('every note has text', () {
      for (final n in RecognizeNote.values) {
        expect(recognizeNoteText(AppLocalizationsEn(), n), isNotEmpty, reason: n.name);
      }
    });
  });

  group('hint', () {
    bool show({
      bool seen = false,
      bool ready = true,
      int strokes = 10,
      Duration since = const Duration(minutes: 1),
      bool writing = false,
    }) =>
        RecognizeHintRule.shouldShow(
            seen: seen,
            recognizerReady: ready,
            strokes: strokes,
            sinceOpen: since,
            writing: writing);

    test('after ten strokes, not in the first seconds, not mid-stroke', () {
      expect(show(), isTrue);
      expect(show(strokes: 9), isFalse);
      expect(show(since: const Duration(seconds: 5)), isFalse);
      expect(show(writing: true), isFalse);
    });

    test('never once seen or used, nor without a recognizer', () {
      expect(show(seen: true), isFalse);
      expect(show(ready: false), isFalse);
    });

    test('seen survives a restart', () async {
      SharedPreferences.setMockInitialValues({});
      final n = AppSettingsNotifier();
      await n.ready;
      n.setRecognizeHintSeen();
      await Future<void>.delayed(Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('app_settings_v1')!;
      expect((jsonDecode(raw) as Map)['recognize_hint_seen'], isTrue);
      SharedPreferences.setMockInitialValues({'app_settings_v1': raw});
      final again = AppSettingsNotifier();
      await again.ready;
      expect(again.state.recognizeHintSeen, isTrue);
    });
  });

  testWidgets('a busy button spins and ignores taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: HwThemeScope(
        palette: HwPalette.light,
        variant: HwThemeVariant.light,
        child: Scaffold(
          body: FloatingActionBtn(Icons.auto_fix_high_rounded, 'Recognize',
              () => taps++,
              busy: true),
        ),
      ),
    ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.auto_fix_high_rounded), findsNothing);
    await tester.tap(find.text('Recognize'));
    expect(taps, 0);
  });
}
