import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_state.dart'
    show StylusSmoothing;
import 'package:abelnotes/features/canvas/presentation/canvas_painter_notifiers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('the ink follows the pen by the same screen distance at each zoom', () {
    final stroke = ActiveStrokeNotifier();
    addTearDown(stroke.dispose);
    for (final scale in [0.5, 2.0]) {
      stroke.start(Offset.zero, 0.5,
          stylusSmoothing: StylusSmoothing.standard,
          stylusFollow: true,
          stylusPageUnitsPerPx: scale);

      stroke.addPoint(Offset(2 * scale, 0), 0.5);
      expect(stroke.displayPoints, hasLength(1));
      stroke.addPoint(Offset(15 * scale, 0), 0.7);
      expect(stroke.displayPoints.last.x / scale, closeTo(11.5, 1e-9));
      stroke.addPoint(Offset(15 * scale, 10 * scale), 0.7);
      final ink = stroke.displayPoints.last;
      final pen = stroke.followedStylusPosition!;
      expect((pen - Offset(ink.x, ink.y)).distance / scale, closeTo(3.5, 1e-9));
      expect(ink.x, lessThan(pen.dx));
      expect(stroke.snapshotForCommit().last.x, pen.dx);
      expect(stroke.snapshotForCommit().last.y, pen.dy);
    }
  });

  test('taps and strokes shorter than the trailing distance survive lift', () {
    final stroke = ActiveStrokeNotifier()
      ..start(Offset.zero, 0.5, stylusFollow: true, stylusPageUnitsPerPx: 1);
    addTearDown(stroke.dispose);

    expect(stroke.snapshotForCommit(), hasLength(1));
    stroke.addPoint(const Offset(1, 0), 0.5);
    expect(stroke.displayPoints, hasLength(1));
    stroke.noteLiftPosition(const Offset(2, 0));
    final saved = stroke.snapshotForCommit();
    expect(saved, hasLength(2));
    expect(saved.last.x, 2);
    expect(saved.last.pressure, 0.5);
  });

  test('smooths lateral jitter while keeping the endpoints and sample data',
      () {
    final stroke = ActiveStrokeNotifier()
      ..start(Offset.zero, 0.5,
          stylusSmoothing: StylusSmoothing.standard, stylusPageUnitsPerPx: 1);
    addTearDown(stroke.dispose);

    for (var i = 1; i <= 20; i++) {
      stroke.addPoint(Offset(i * 4.0, i.isEven ? -0.8 : 0.8), 0.3 + i * 0.02);
    }

    final original = stroke.points;
    final live = stroke.displayPoints;
    expect(live, stroke.snapshotForCommit());
    expect(live.first, original.first);
    expect(live.last, original.last);
    for (var i = 1; i < live.length - 1; i++) {
      expect(live[i].y.abs(), lessThan(original[i].y.abs()));
      expect(live[i].pressure, original[i].pressure);
      expect(live[i].timestamp, original[i].timestamp);
    }
  });

  test('keeps short taps and right-angle corners intact', () {
    final stroke = ActiveStrokeNotifier()
      ..start(Offset.zero, 0.5,
          stylusSmoothing: StylusSmoothing.strong, stylusPageUnitsPerPx: 1);
    addTearDown(stroke.dispose);

    expect(stroke.snapshotForCommit(), stroke.points);
    stroke.addPoint(const Offset(10, 0), 0.5);
    // A reversal at the corner stays sharp even with the light position
    // smoothing some platforms apply before the optional filter.
    stroke.addPoint(const Offset(8, 10), 0.5);

    expect(stroke.snapshotForCommit(), stroke.points);
  });

  test('caps extra displacement in screen pixels at each zoom', () {
    final stroke = ActiveStrokeNotifier();
    addTearDown(stroke.dispose);
    const caps = {
      StylusSmoothing.light: 0.65,
      StylusSmoothing.standard: 1.25,
      StylusSmoothing.strong: 2.0,
    };
    for (final entry in caps.entries) {
      for (final scale in [0.5, 2.0]) {
        stroke.start(Offset.zero, 0.5,
            stylusSmoothing: entry.key, stylusPageUnitsPerPx: scale);
        stroke.addPoint(const Offset(14, 8) * scale, 0.5);
        stroke.addPoint(const Offset(28, 0) * scale, 0.5);

        final raw = stroke.points[1];
        final smooth = stroke.displayPoints[1];
        final displacement =
            Offset(raw.x - smooth.x, raw.y - smooth.y).distance;
        expect(displacement / scale, closeTo(entry.value, 1e-9));
      }
    }
  });

  test('incremental preview matches a full refit when input becomes fractional',
      () {
    final stroke = ActiveStrokeNotifier()
      ..start(Offset.zero, 0.5,
          pageUnitsPerPx: 1,
          stylusSmoothing: StylusSmoothing.strong,
          stylusPageUnitsPerPx: 1,
          integerCoords: true);
    addTearDown(stroke.dispose);

    for (var i = 1; i <= 80; i++) {
      stroke.addPoint(Offset(i * 4.0, i.isEven ? -1 : 1), 0.5);
      expect(stroke.displayPoints, stroke.snapshotForCommit());
    }
    stroke.noteFractionalInput();
    stroke.addPoint(const Offset(324.5, 0.5), 0.5);
    expect(stroke.displayPoints, stroke.snapshotForCommit());

    stroke.start(Offset.zero, 0.5);
    stroke.addPoint(const Offset(4, 1), 0.5);
    stroke.addPoint(const Offset(8, -1), 0.5);
    expect(stroke.displayPoints, stroke.points);
  });

  test('migrates the old enabled setting and persists all four choices',
      () async {
    SharedPreferences.setMockInitialValues({
      'app_settings_v1': '{"stylus_smoothing":true}',
    });
    final settings = AppSettingsNotifier();
    addTearDown(settings.dispose);
    await settings.ready;
    expect(settings.state.stylusSmoothing, StylusSmoothing.standard);

    for (final value in StylusSmoothing.values) {
      settings.setStylusSmoothing(value);
      await Future<void>.delayed(Duration.zero);
      final restarted = AppSettingsNotifier();
      addTearDown(restarted.dispose);
      await restarted.ready;
      expect(restarted.state.stylusSmoothing, value);
    }
  });

  test('leaves smoothing off by default and for old disabled settings',
      () async {
    for (final json in ['{}', '{"stylus_smoothing":false}']) {
      SharedPreferences.setMockInitialValues({'app_settings_v1': json});
      final settings = AppSettingsNotifier();
      addTearDown(settings.dispose);
      await settings.ready;
      expect(settings.state.stylusSmoothing, StylusSmoothing.off);
    }
  });

  test('stylus follow is off in older settings and persists independently',
      () async {
    SharedPreferences.setMockInitialValues({
      'app_settings_v1': '{"stylus_smoothing_strength":"strong"}',
    });
    final settings = AppSettingsNotifier();
    addTearDown(settings.dispose);
    await settings.ready;
    expect(settings.state.stylusFollow, isFalse);
    settings.setStylusFollow(true);
    await Future<void>.delayed(Duration.zero);

    final restarted = AppSettingsNotifier();
    addTearDown(restarted.dispose);
    await restarted.ready;
    expect(restarted.state.stylusFollow, isTrue);
    expect(restarted.state.stylusSmoothing, StylusSmoothing.strong);
  });
}
