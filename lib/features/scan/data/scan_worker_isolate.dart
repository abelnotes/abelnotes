import 'dart:async';
import 'dart:isolate';

import 'package:abelnotes/core/services/crash_logger.dart';

import 'scan_frame.dart';
import 'scan_worker.dart';

class PlatformScanWorker implements ScanWorker {
  PlatformScanWorker() {
    _ready = _start();
  }

  late final Future<SendPort> _ready;
  Isolate? _isolate;
  final _replies = ReceivePort();
  Completer<FrameLook?>? _pending;
  bool _closed = false;
  int _errors = 0;

  Future<SendPort> _start() async {
    final first = Completer<SendPort>();
    _replies.listen((m) {
      if (m is SendPort) {
        first.complete(m);
      } else {
        final p = _pending;
        _pending = null;
        if (m is String) {
          // A frame the finder could not read: logged, the next one is tried.
          if (_errors++ < 3) CrashLogger.append('[scan] live look failed: $m');
          p?.complete(null);
        } else {
          p?.complete(m as FrameLook?);
        }
      }
    });
    _isolate = await Isolate.spawn(_main, _replies.sendPort, debugName: 'scan');
    return first.future;
  }

  static void _main(SendPort out) {
    final inbox = ReceivePort();
    out.send(inbox.sendPort);
    inbox.listen((m) {
      try {
        out.send(lookAtPlanes(m as FramePlanes, kLiveSide));
      } catch (e, st) {
        out.send('$e ${st.toString().split('\n').take(3).join(' | ')}');
      }
    });
  }

  @override
  Future<FrameLook?> look(FramePlanes frame) async {
    if (_closed || _pending != null) return null;
    final done = _pending = Completer<FrameLook?>();
    (await _ready).send(frame);
    return done.future;
  }

  @override
  void dispose() {
    _closed = true;
    _pending?.complete(null);
    _pending = null;
    _isolate?.kill(priority: Isolate.immediate);
    _replies.close();
  }
}
