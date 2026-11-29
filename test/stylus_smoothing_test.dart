import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/features/canvas/presentation/canvas_painter_notifiers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('smooths lateral jitter while keeping the endpoints and sample data',
      () {
    final stroke = ActiveStrokeNotifier()
      ..start(Offset.zero, 0.5, stylusSmoothingScale: 1);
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
      ..start(Offset.zero, 0.5, stylusSmoothingScale: 1);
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
    for (final scale in [0.5, 2.0]) {
      stroke.start(Offset.zero, 0.5, stylusSmoothingScale: scale);
      stroke.addPoint(const Offset(14, 8) * scale, 0.5);
      stroke.addPoint(const Offset(28, 0) * scale, 0.5);

      final raw = stroke.points[1];
      final smooth = stroke.displayPoints[1];
      final displacement = Offset(raw.x - smooth.x, raw.y - smooth.y).distance;
      expect(displacement / scale, closeTo(1.25, 1e-9));
    }
  });

  test('incremental preview matches a full refit when input becomes fractional',
      () {
    final stroke = ActiveStrokeNotifier()
      ..start(Offset.zero, 0.5,
          pageUnitsPerPx: 1, stylusSmoothingScale: 1, integerCoords: true);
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

  test('is off for existing settings and persists across starts', () async {
    SharedPreferences.setMockInitialValues({'app_settings_v1': '{}'});
    final settings = AppSettingsNotifier();
    addTearDown(settings.dispose);
    await settings.ready;
    expect(settings.state.stylusSmoothing, isFalse);

    for (final value in [true, false]) {
      settings.setStylusSmoothing(value);
      await Future<void>.delayed(Duration.zero);
      final restarted = AppSettingsNotifier();
      addTearDown(restarted.dispose);
      await restarted.ready;
      expect(restarted.state.stylusSmoothing, value);
    }
  });
}
