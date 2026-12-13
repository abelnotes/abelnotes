import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/ink_net.dart';

import 'scan_frame.dart';
import 'scan_worker.dart';

class PlatformScanWorker implements ScanWorker {
  PlatformScanWorker(Future<Uint8List?> sheetModel) {
    _ready = _start(sheetModel);
  }

  late final Future<SendPort> _ready;
  Isolate? _isolate;
  final _replies = ReceivePort();
  Completer<FrameLook?>? _pending;
  bool _closed = false;
  int _errors = 0;

  Future<SendPort> _start(Future<Uint8List?> sheetModel) async {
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
    final model = await sheetModel;
    if (_closed) return first.future;
    _isolate = await Isolate.spawn(_main, (_replies.sendPort, model), debugName: 'scan');
    if (_closed) _isolate!.kill();
    return first.future;
  }

  static void _main((SendPort, Uint8List?) p) {
    final out = p.$1, sheet = LiveSheet(p.$2);
    final inbox = ReceivePort();
    out.send(inbox.sendPort);
    inbox.listen((m) async {
      try {
        if (m == null) {
          // Closing: the net's memory is outside the isolate's heap.
          sheet.dispose();
          Isolate.exit();
        }
        out.send(await lookAtPlanes(m as FramePlanes, kLiveSide, sheet));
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
    if (_isolate != null) unawaited(_ready.then((p) => p.send(null)));
    _replies.close();
  }
}
