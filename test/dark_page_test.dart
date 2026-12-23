import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/features/canvas/presentation/editor/dark_page.dart';

/// Applies a 5x4 row-major matrix by hand (R, G, B, A, offset per row),
/// offsets in 0-255, results clamped to 0-255.
List<double> _apply(List<double> m, int r, int g, int b) {
  final out = <double>[];
  for (var row = 0; row < 4; row++) {
    var v = m[row * 5 + 4];
    v += m[row * 5 + 0] * r + m[row * 5 + 1] * g + m[row * 5 + 2] * b +
        m[row * 5 + 3] * 255;
    out.add(v.clamp(0.0, 255.0));
  }
  return out;
}

void main() {
  test('filter maps white to black', () {
    final out = _apply(kDarkPageMatrix, 255, 255, 255);
    expect(out[0], closeTo(0, 0.5));
    expect(out[1], closeTo(0, 0.5));
    expect(out[2], closeTo(0, 0.5));
  });

  test('filter maps black to white', () {
    final out = _apply(kDarkPageMatrix, 0, 0, 0);
    expect(out[0], closeTo(255, 0.5));
    expect(out[1], closeTo(255, 0.5));
    expect(out[2], closeTo(255, 0.5));
  });

  test('filter keeps red hue: bright red, some green and blue', () {
    final out = _apply(kDarkPageMatrix, 255, 0, 0);
    expect(out[0], closeTo(255, 0.5));
    expect(out[1], inInclusiveRange(140, 150));
    expect(out[2], inInclusiveRange(140, 150));
  });

  testWidgets('DarkPage(on: false) adds no ColorFiltered', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: DarkPage(on: false, child: SizedBox(key: Key('page'))),
    ));
    expect(find.byType(ColorFiltered), findsNothing);
    expect(find.byKey(const Key('page')), findsOneWidget);
  });

  testWidgets('DarkPage(on: true) wraps the child in a ColorFiltered',
      (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: DarkPage(on: true, child: SizedBox(key: Key('page'))),
    ));
    expect(find.byType(ColorFiltered), findsOneWidget);
    final filter = tester.widget<ColorFiltered>(find.byType(ColorFiltered));
    expect(filter.colorFilter, same(kDarkPageFilter));
    expect(find.byKey(const Key('page')), findsOneWidget);
  });

  test('darkPage round-trips through settings', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(appSettingsProvider).darkPage, isFalse);

    c.read(appSettingsProvider.notifier).setDarkPage(true);
    expect(c.read(appSettingsProvider).darkPage, isTrue);

    await Future<void>.delayed(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(prefs.getString('app_settings_v1')!) as Map<String, dynamic>;
    expect(stored['dark_page'], isTrue);

    final restarted = ProviderContainer();
    addTearDown(restarted.dispose);
    restarted.read(appSettingsProvider);
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
      if (restarted.read(appSettingsProvider).darkPage) break;
    }
    expect(restarted.read(appSettingsProvider).darkPage, isTrue);
  });
}