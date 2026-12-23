import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/circuit_recognizer/engine_worker_web.dart';

import 'page_net_stub.dart' show PageNetResult;

/// The page net in the engine's worker.
class PageNet {
  PageNet._(this._w, this._h);

  final EngineWorker _w;
  final int _h;
  bool _disposed = false;

  static Future<PageNet?> load(Float32List weights, {required int dim, required int edge, required int rounds}) async {
    final w = await EngineWorker.shared();
    if (w == null) return null;
    try {
      final h = await w.ask('pagesOpen', {'w': weights.toJS, 'd': dim.toJS, 'e': edge.toJS, 'r': rounds.toJS});
      final at = (h as JSNumber).toDartInt;
      return at == 0 ? null : PageNet._(w, at);
    } catch (_) {
      return null;
    }
  }

  Future<PageNetResult?> run(Float32List xy, Int32List starts, double bias) async {
    if (_disposed) return null;
    final r = await _w.ask('pagesRun', {'h': _h.toJS, 'xy': xy.toJS, 'starts': starts.toJS, 'bias': bias.toJS});
    if (r == null) return null;
    final o = r as JSObject;
    return (
      ids: (o['ids'] as JSInt32Array).toDart,
      kinds: (o['kinds'] as JSFloat32Array).toDart,
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _w.ask('pagesClose', {'h': _h.toJS}).ignore();
  }
}
