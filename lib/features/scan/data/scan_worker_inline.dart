import 'dart:typed_data';

import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/ink_net.dart';

import 'scan_frame.dart';
import 'scan_worker.dart';

/// The web has no isolates here: frames are looked at between UI frames,
/// smaller, and the camera side offers them less often.
class PlatformScanWorker implements ScanWorker {
  PlatformScanWorker(Future<Uint8List?> sheetModel) : _sheet = sheetModel.then(LiveSheet.new);

  final Future<LiveSheet> _sheet;
  bool _busy = false, _closed = false;
  int _errors = 0;

  @override
  Future<FrameLook?> look(FramePlanes frame) async {
    if (_busy || _closed) return null;
    _busy = true;
    try {
      await Future<void>.delayed(Duration.zero);
      return await lookAtPlanes(frame, 256, await _sheet);
    } catch (e) {
      if (_errors++ < 3) CrashLogger.append('[scan] live look failed: $e');
      return null;
    } finally {
      _busy = false;
    }
  }

  @override
  void dispose() => _closed = true;
}
