// Fingers draw on a touch device until a real stylus shows up; then they
// move the page, unless the user chose finger drawing. "Stylus only" waits for
// a stylus: without one nothing could write.

import 'dart:convert';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'app_settings_v1';

Future<AppSettingsNotifier> _load(Map<String, Object?>? stored) async {
  SharedPreferences.setMockInitialValues(
      stored == null ? {} : {_key: jsonEncode(stored)});
  final n = AppSettingsNotifier();
  await n.ready;
  return n;
}

Future<Map<String, dynamic>> _saved() async {
  // _persist is fire-and-forget.
  await Future<void>.delayed(Duration.zero);
  final prefs = await SharedPreferences.getInstance();
  return jsonDecode(prefs.getString(_key)!) as Map<String, dynamic>;
}

void main() {
  test('fresh install: fingers draw', () async {
    final n = await _load(null);
    expect(n.state.fingerPans, isFalse);
  });

  test('the first stylus switches fingers to panning, once', () async {
    final n = await _load(null);
    expect(n.noteStylusSeen(), isTrue);
    expect(n.state.fingerPans, isTrue);
    expect(n.noteStylusSeen(), isFalse, reason: 'snackbar only once');
    expect((await _saved())['stylus_seen'], isTrue);
    final again = await _load(await _saved());
    expect(again.state.fingerPans, isTrue, reason: 'survives a restart');
  });

  test('keeping finger drawing after the switch is a choice for good',
      () async {
    final n = await _load(null);
    n.noteStylusSeen();
    n.setStylusOnlyDrawing(false);
    expect(n.state.fingerPans, isFalse);
    final again = await _load(await _saved());
    expect(again.state.fingerPans, isFalse);
    expect(again.noteStylusSeen(), isFalse);
  });

  test('an explicit choice before any stylus is never switched', () async {
    final n = await _load(null);
    n.setStylusOnlyDrawing(false);
    expect(n.noteStylusSeen(), isFalse);
    expect(n.state.fingerPans, isFalse);

    final hand = await _load(null);
    hand.setStylusOnlyDrawing(true);
    expect(hand.state.fingerPans, isFalse, reason: 'no stylus to write with');
    expect(hand.noteStylusSeen(), isTrue);
    expect(hand.state.fingerPans, isTrue);
  });

  test('a stored preference from an older version is kept', () async {
    final draws = await _load({'stylus_only_drawing': false});
    expect(draws.noteStylusSeen(), isFalse);
    expect(draws.state.fingerPans, isFalse);

    // 0.39.0 stored this from one tap on the top bar's hand.
    final pans = await _load({'stylus_only_drawing': true});
    expect(pans.state.fingerPans, isFalse, reason: 'no stylus seen yet');
    expect(pans.state.stylusOnlyChoice, isTrue, reason: 'kept, not erased');
    pans.noteStylusSeen();
    expect(pans.state.fingerPans, isTrue);
    expect((await _saved())['stylus_only_drawing'], isTrue);

    final pen = await _load({'stylus_only_drawing': true, 'stylus_seen': true});
    expect(pen.state.fingerPans, isTrue);
  });

  test('on a computer "stylus only" needs no stylus seen', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final n = await _load(null);
    expect(n.state.fingerPans, isFalse);
    n.setStylusOnlyDrawing(true);
    expect(n.state.fingerPans, isTrue);
  });
}
