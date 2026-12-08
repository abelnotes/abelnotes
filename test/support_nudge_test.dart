import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/ui/screens/support_nudge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const day = 24 * 3600 * 1000;
  const now = 1000 * day;
  bool show({
    bool allowed = true,
    bool backup = false,
    int sessions = 10,
    int? dismissed,
  }) =>
      shouldShowSupportNudge(
          allowed: allowed,
          backupShown: backup,
          contentSessions: sessions,
          dismissedAtMs: dismissed,
          nowMs: now);

  test('only in builds that may link, after real use', () {
    expect(show(), isTrue);
    expect(show(allowed: false), isFalse, reason: 'store builds');
    expect(show(sessions: 9), isFalse);
  });

  test('waits for the backup reminder', () {
    expect(show(backup: true), isFalse);
  });

  test('not now hides it four months; opening the page hides it for good', () {
    expect(show(dismissed: now - 119 * day), isFalse);
    expect(show(dismissed: now - 120 * day), isTrue);
    expect(show(dismissed: -1), isFalse);
  });

  test('store builds compile it off', () {
    expect(kSponsorLink, isFalse, reason: 'tests run without the define');
  });

  test('the second "not now" is the last one', () async {
    SharedPreferences.setMockInitialValues({});
    final n = AppSettingsNotifier();
    await n.ready;
    n.dismissSupportNudge();
    expect(n.state.supportNudgeDismissedAt, greaterThan(0));
    n.dismissSupportNudge();
    expect(n.state.supportNudgeDismissedAt, -1);
  });
}
