// The scanner's screens with a fake camera feeding synthetic frames: the
// live hint and auto capture, the corner editor, the result and insert.
import 'dart:async';
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/photo_ink/ink_net.dart';
import 'package:abelnotes/features/scan/data/scan_frame.dart';
import 'package:abelnotes/features/scan/data/scan_worker.dart';
import 'package:abelnotes/features/scan/presentation/scan_camera.dart';
import 'package:abelnotes/features/scan/presentation/scan_flow.dart';
import 'package:abelnotes/features/scan/presentation/scan_review_screen.dart';
import 'package:abelnotes/features/scan/presentation/scan_screen.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'scan_fixtures.dart';

class _FakeCamera implements ScanCamera {
  _FakeCamera(this.frame, this.still, {this.fail});
  final FramePlanes frame;
  final Uint8List still;
  final ScanCameraError? fail;
  final _frames = StreamController<FramePlanes>.broadcast();
  int captures = 0;

  @override
  Future<void> start() async {
    if (fail != null) throw ScanCameraException(fail!);
  }

  void tick() => _frames.add(frame);

  @override
  double get aspect => 3 / 4;
  @override
  Widget preview() => const ColoredBox(color: Colors.black);
  @override
  Stream<FramePlanes> get frames => _frames.stream;
  @override
  Future<Uint8List> capture() async {
    captures++;
    return still;
  }

  @override
  bool get hasTorch => true;
  @override
  Future<void> setTorch(bool on) async {}
  @override
  Future<void> meterAt(double x, double y) async {}
  @override
  Future<void> setExposureBias(double ev) async {}
  @override
  Future<void> dispose() => _frames.close();
}

/// Looks on the test's own thread, never busy.
class _InlineWorker implements ScanWorker {
  @override
  Future<FrameLook?> look(FramePlanes frame) async => lookAtPlanes(frame, kLiveSide, LiveSheet(null));
  @override
  void dispose() {}
}

Widget _app(Widget home) => MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  (_FakeCamera, Uint8List) camera({ScanCameraError? fail}) {
    final (im, _) = paperOnDesk(w: 600, h: 800);
    final small = img.copyResize(im, width: 192, height: 256, interpolation: img.Interpolation.average);
    final frame = FramePlanes(FrameFormat.rgba, 192, 256, [rgbaOf(small)], [192 * 4], [4]);
    final png = Uint8List.fromList(img.encodePng(im));
    return (_FakeCamera(frame, png, fail: fail), png);
  }

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('live: the sheet is found, held still it is captured and reviewed', (tester) async {
    await phone(tester);
    final (cam, _) = camera();
    await tester.pumpWidget(_app(ScanScreen(camera: cam, goal: ScanGoal.picture, worker: _InlineWorker())));
    await tester.pump();
    expect(find.text('Looking for the sheet'), findsOneWidget);
    expect(find.text('Paper'), findsOneWidget);
    // Frames every 100 ms of fake time; the countdown is 0.9 s.
    for (var i = 0; i < 14 && cam.captures == 0; i++) {
      await tester.runAsync(() async {
        cam.tick();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump(const Duration(milliseconds: 16));
      if (i == 2) expect(find.text('Sheet found'), findsOneWidget);
    }
    expect(cam.captures, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ScanReviewScreen), findsOneWidget);
  });

  testWidgets('live: auto capture off waits for the shutter', (tester) async {
    await phone(tester);
    SharedPreferences.setMockInitialValues({'scan_auto_capture': false});
    final (cam, _) = camera();
    await tester.pumpWidget(_app(ScanScreen(camera: cam, goal: ScanGoal.picture, worker: _InlineWorker())));
    await tester.pump();
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(() async {
        cam.tick();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(cam.captures, 0);
    expect(find.text('Sheet found: tap to capture'), findsOneWidget);
    await tester.tap(find.byTooltip('Capture'));
    await tester.pump();
    expect(cam.captures, 1);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('live: a denied camera offers a picture instead', (tester) async {
    await phone(tester);
    final (cam, _) = camera(fail: ScanCameraError.denied);
    await tester.pumpWidget(_app(ScanScreen(camera: cam, goal: ScanGoal.picture, worker: _InlineWorker())));
    await tester.pump();
    expect(find.textContaining('Camera access was denied'), findsOneWidget);
    expect(find.text('Pick a picture'), findsWidgets);
  });

  testWidgets('review: corners, then the straightened scan is inserted', (tester) async {
    await phone(tester);
    final (_, png) = camera();
    ScanOutcome? out;
    await tester.pumpWidget(_app(Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () async => out = await Navigator.of(context).push<ScanOutcome>(
              MaterialPageRoute(builder: (_) => ScanReviewScreen(bytes: png, goal: ScanGoal.picture))),
          child: const Text('go'),
        ),
      ),
    )));
    await tester.tap(find.text('go'));
    await tester.pump();
    Future<void> settle(bool Function() done) async {
      for (var i = 0; i < 60 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    // Decode and analysis run for real (codec, isolate). The sheet is found:
    // the review opens on the result, no corners to drag.
    await settle(() => find.text('Insert picture').evaluate().isNotEmpty);
    expect(find.text('Insert picture'), findsOneWidget);
    expect(find.text('Drag the corners onto the edges of the sheet'), findsNothing);
    // The corners can still be adjusted.
    await tester.tap(find.text('Edges'));
    await tester.pump();
    expect(find.text('Drag the corners onto the edges of the sheet'), findsOneWidget);
    // Drag a corner: the loupe shows while dragging.
    final box = tester.getRect(find.byType(RawImage));
    final g = await tester.startGesture(box.topLeft + Offset(box.width * 0.215, box.height * 0.13));
    await g.moveBy(const Offset(4, 4));
    await tester.pump();
    await g.moveBy(const Offset(-4, -4));
    await tester.pump();
    await g.up();
    await tester.pump();

    await tester.tap(find.text('Next'));
    await tester.pump();
    for (var i = 0; i < 60 && find.text('Insert picture').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('Original'), findsOneWidget);
    // Insert works once the result is rendered.
    for (var i = 0; i < 60 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(RawImage), findsOneWidget);
    await tester.tap(find.text('Insert picture'));
    for (var i = 0; i < 60 && out == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(out, isNotNull);
    expect(out!.asInk, isFalse);
    // The sheet is about 3:4.6 portrait.
    expect(out!.width / out!.height, closeTo(740 / 1090, 0.05));
    expect(out!.jpeg.sublist(0, 2), [0xFF, 0xD8]);
  });

  testWidgets('review: no sheet found opens on the corners', (tester) async {
    await phone(tester);
    final im = scene(300, 400, [(-5, -5), (305, -5), (305, 405), (-5, 405)], [240, 240, 235], [0, 0, 0]);
    final png = Uint8List.fromList(img.encodePng(im));
    await tester.pumpWidget(_app(ScanReviewScreen(bytes: png, goal: ScanGoal.ink)));
    for (var i = 0; i < 40 && find.text('No sheet found: drag the corners onto its edges').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('No sheet found: drag the corners onto its edges'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
  });

  test('a live quad from a 9:16 preview lands on a 3:4 still', () {
    // Portrait 3000x4000 still; the 9:16 preview is its middle 2250 px wide.
    final q = hintOnStill([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 9 / 16, 3000, 4000);
    expect(q[0].$1, closeTo(375, 1));
    expect(q[1].$1, closeTo(2625, 1));
    expect(q[2].$2, closeTo(4000, 1));
    final same = hintOnStill([(0.25, 0.5)], 3 / 4, 3000, 4000);
    expect(same[0], (750.0, 2000.0));
  });
}
