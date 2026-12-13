// Looks at live frames off the UI thread where the platform allows it.

import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/photo_ink/ink_net.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';

import 'scan_frame.dart';
import 'scan_worker_inline.dart' if (dart.library.isolate) 'scan_worker_isolate.dart' as impl;

/// The sheet in a live frame plus how long finding it took.
class FrameLook {
  FrameLook(this.look, this.ms);
  final SheetLook look;
  final double ms;
}

/// Finds the sheet in camera frames. A frame offered while the previous one
/// is still being looked at is dropped: the camera never waits.
abstract class ScanWorker {
  /// [sheetModel]: the sheet net's weights, once loaded.
  factory ScanWorker(Future<Uint8List?> sheetModel) = impl.PlatformScanWorker;

  /// The look at [frame], or null when busy (frame dropped).
  Future<FrameLook?> look(FramePlanes frame);
  void dispose();
}

/// Working size of live frames: big enough for a sheet filling a fifth of
/// the view, small enough for a mid phone (ms per frame: ../README.md).
const int kLiveSide = 256;

/// The work itself, the same in the isolate and inline.
Future<FrameLook> lookAtPlanes(FramePlanes frame, int side, LiveSheet sheet) async {
  final watch = Stopwatch()..start();
  final (rgba, w, h) = smallRgba(frame, side);
  final look = lookAtFrame(rgba, w, h, sheet: await sheet.find(rgba, w, h));
  return FrameLook(look, watch.elapsedMicroseconds / 1000);
}
