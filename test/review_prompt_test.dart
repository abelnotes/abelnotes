import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/features/review/review_prompt.dart';

void main() {
  late DateTime now;
  late int requests;
  late bool troubled;
  late ReviewPrompter prompter;

  ReviewPrompter make({Future<void> Function()? request}) => ReviewPrompter(
        request: request ?? () async => requests++,
        clock: () => now,
        troubled: () => troubled,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 1, 1, 10);
    requests = 0;
    troubled = false;
    prompter = make();
  });

  /// [days] distinct days, [sessions] stroke sessions spread over them.
  Future<void> use({int days = 5, int sessions = 15}) async {
    final perDay = (sessions / days).ceil();
    for (var d = 0; d < days; d++) {
      await prompter.recordLaunch();
      for (var s = 0; s < perDay && sessions > 0; s++, sessions--) {
        await prompter.onEditorClosed(drewStrokes: true);
      }
      now = now.add(const Duration(days: 1));
    }
  }

  test('never asks on first run', () async {
    await prompter.recordLaunch();
    expect(await prompter.onEditorClosed(drewStrokes: true), isFalse);
    expect(requests, 0);
  });

  test('asks once every condition holds, after the install is 7 days old',
      () async {
    await use(days: 5, sessions: 15);
    expect(requests, 0, reason: 'only 5 days since install');
    now = now.add(const Duration(days: 2));
    expect(await prompter.onEditorClosed(drewStrokes: false), isTrue);
    expect(requests, 1);
  });

  test('needs 5 distinct days', () async {
    await use(days: 4, sessions: 15);
    now = now.add(const Duration(days: 10));
    // A launch on the same day as a session counts that day only once.
    await prompter.recordLaunch();
    await prompter.recordLaunch();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(ReviewPrompter.kActiveDays), 5);
    expect(await prompter.onEditorClosed(drewStrokes: true), isTrue);
  });

  test('sessions without strokes do not count', () async {
    await use(days: 5, sessions: 14);
    now = now.add(const Duration(days: 5));
    for (var i = 0; i < 5; i++) {
      expect(await prompter.onEditorClosed(drewStrokes: false), isFalse);
    }
    expect(await prompter.onEditorClosed(drewStrokes: true), isTrue);
  });

  test('stays quiet after a crash or sync error this session', () async {
    await use();
    now = now.add(const Duration(days: 5));
    troubled = true;
    expect(await prompter.onEditorClosed(drewStrokes: true), isFalse);
    troubled = false;
    expect(await prompter.onEditorClosed(drewStrokes: true), isTrue);
  });

  test('at most once per 120 days and 3 times ever', () async {
    await use();
    now = now.add(const Duration(days: 5));
    expect(await prompter.onEditorClosed(drewStrokes: true), isTrue);
    now = now.add(const Duration(days: 119));
    expect(await prompter.onEditorClosed(drewStrokes: true), isFalse);
    now = now.add(const Duration(days: 1));
    expect(await prompter.onEditorClosed(drewStrokes: true), isTrue);
    now = now.add(const Duration(days: 120));
    expect(await prompter.onEditorClosed(drewStrokes: true), isTrue);
    now = now.add(const Duration(days: 365));
    expect(await prompter.onEditorClosed(drewStrokes: true), isFalse);
    expect(requests, 3);
  });

  test('a failing request is recorded and not retried at once', () async {
    prompter = make(request: () async => throw StateError('no Play'));
    await use();
    now = now.add(const Duration(days: 5));
    expect(await prompter.onEditorClosed(drewStrokes: true), isTrue);
    expect(await prompter.onEditorClosed(drewStrokes: true), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(ReviewPrompter.kAskCount), 1);
  });

  test('disabled outside Play builds', () {
    expect(ReviewPrompter.app, isNull);
  });
}
