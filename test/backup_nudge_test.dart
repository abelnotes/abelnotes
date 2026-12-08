import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/ui/screens/backup_nudge.dart';

void main() {
  const day = 24 * 3600 * 1000;
  bool show({bool connected = false, int sessions = 3, int? dismissed, int now = 100 * day}) =>
      shouldShowBackupNudge(
          connected: connected,
          contentSessions: sessions,
          dismissedAtMs: dismissed,
          nowMs: now);

  test('waits for three sessions that added content', () {
    expect(show(sessions: 2), isFalse);
    expect(show(sessions: 3), isTrue);
  });

  test('never shows while connected', () {
    expect(show(connected: true, sessions: 10), isFalse);
  });

  test('after a dismissal it returns at most once in 30 days', () {
    expect(show(dismissed: 80 * day), isFalse);
    expect(show(dismissed: 70 * day), isTrue);
  });
}
