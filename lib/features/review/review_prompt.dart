import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/platform/io.dart' as io;
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/session_health.dart';

/// When the Play review sheet may be requested. See README.md here.
class ReviewPolicy {
  static const int minActiveDays = 5;
  static const int minStrokeSessions = 15;
  static const Duration minInstallAge = Duration(days: 7);
  static const Duration minGap = Duration(days: 120);
  static const int maxAsks = 3;
}

/// Counts usage in shared_preferences and asks Google Play for the review
/// sheet after an editor session, when [ReviewPolicy] allows it.
class ReviewPrompter {
  static const kFirstSeen = 'review_first_seen_ms';
  static const kActiveDays = 'review_active_days';
  static const kLastDay = 'review_last_day';
  static const kStrokeSessions = 'review_stroke_sessions';
  static const kLastAsked = 'review_last_asked_ms';
  static const kAskCount = 'review_ask_count';

  ReviewPrompter({
    required this.request,
    DateTime Function()? clock,
    bool Function()? troubled,
  })  : _clock = clock ?? DateTime.now,
        _troubled = troubled ?? (() => SessionHealth.troubled);

  /// Shows (or silently skips, Google decides) the platform review flow.
  final Future<void> Function() request;
  final DateTime Function() _clock;
  final bool Function() _troubled;

  /// Play builds on Android only; null everywhere else.
  static final ReviewPrompter? app =
      AppConfig.isPlayBuild && !kIsWeb && io.Platform.isAndroid
          ? ReviewPrompter(request: _playReview)
          : null;

  static Future<void> _playReview() async {
    final review = InAppReview.instance;
    if (await review.isAvailable()) await review.requestReview();
  }

  static int _dayKey(DateTime t) => t.year * 10000 + t.month * 100 + t.day;

  Future<void> _touchDay(SharedPreferences prefs, DateTime now) async {
    if (!prefs.containsKey(kFirstSeen)) {
      await prefs.setInt(kFirstSeen, now.millisecondsSinceEpoch);
    }
    final day = _dayKey(now);
    if (prefs.getInt(kLastDay) != day) {
      await prefs.setInt(kLastDay, day);
      await prefs.setInt(kActiveDays, (prefs.getInt(kActiveDays) ?? 0) + 1);
    }
  }

  /// Call once per launch.
  Future<void> recordLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    await _touchDay(prefs, _clock());
  }

  /// True when every condition of [ReviewPolicy] holds at [now].
  bool shouldAsk(SharedPreferences prefs, DateTime now) {
    if (_troubled()) return false;
    final first = prefs.getInt(kFirstSeen);
    if (first == null) return false;
    final ms = now.millisecondsSinceEpoch;
    if (ms - first < ReviewPolicy.minInstallAge.inMilliseconds) return false;
    if ((prefs.getInt(kActiveDays) ?? 0) < ReviewPolicy.minActiveDays) {
      return false;
    }
    if ((prefs.getInt(kStrokeSessions) ?? 0) < ReviewPolicy.minStrokeSessions) {
      return false;
    }
    if ((prefs.getInt(kAskCount) ?? 0) >= ReviewPolicy.maxAsks) return false;
    final last = prefs.getInt(kLastAsked);
    if (last != null && ms - last < ReviewPolicy.minGap.inMilliseconds) {
      return false;
    }
    return true;
  }

  /// The editor closed and the library is back. Returns true if it asked.
  Future<bool> onEditorClosed({required bool drewStrokes}) async {
    final prefs = await SharedPreferences.getInstance();
    final now = _clock();
    await _touchDay(prefs, now);
    if (drewStrokes) {
      await prefs.setInt(
          kStrokeSessions, (prefs.getInt(kStrokeSessions) ?? 0) + 1);
    }
    if (!shouldAsk(prefs, now)) return false;
    // Recorded first: a request that throws must not be retried at once.
    await prefs.setInt(kLastAsked, now.millisecondsSinceEpoch);
    await prefs.setInt(kAskCount, (prefs.getInt(kAskCount) ?? 0) + 1);
    try {
      await request();
    } catch (e) {
      unawaited(CrashLogger.append('[Review] request failed: $e'));
    }
    return true;
  }
}
