import 'package:abelnotes/core/services/crash_logger.dart';

import 'scan_frame.dart';
import 'scan_worker.dart';

/// The web has no isolates here: frames are looked at between UI frames,
/// smaller, and the camera side offers them less often.
class PlatformScanWorker implements ScanWorker {
  bool _busy = false, _closed = false;
  int _errors = 0;

  @override
  Future<FrameLook?> look(FramePlanes frame) async {
    if (_busy || _closed) return null;
    _busy = true;
    try {
      await Future<void>.delayed(Duration.zero);
      return lookAtPlanes(frame, 256);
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
