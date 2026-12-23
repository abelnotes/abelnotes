import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'package:abelnotes/features/canvas/data/circuit_recognizer/native_engine_ffi.dart' show circuitEngineLibrary;

import 'page_net_stub.dart' show PageNetResult;

typedef _OpenC = Pointer<Void> Function(Pointer<Float>, Int32, Int32, Int32, Int32);
typedef _Open = Pointer<Void> Function(Pointer<Float>, int, int, int, int);
typedef _RunC = Int32 Function(
    Pointer<Void>, Pointer<Float>, Pointer<Int32>, Int32, Int32, Float, Pointer<Int32>, Pointer<Float>);
typedef _Run = int Function(
    Pointer<Void>, Pointer<Float>, Pointer<Int32>, int, int, double, Pointer<Int32>, Pointer<Float>);

/// The page net's weights in the engine, until [dispose].
class PageNet {
  PageNet._(this._h, this._close);

  final Pointer<Void> _h;
  final void Function(Pointer<Void>) _close;
  int _running = 0;
  bool _disposed = false;

  static Future<PageNet?> load(Float32List weights, {required int dim, required int edge, required int rounds}) async {
    final lib = circuitEngineLibrary();
    if (lib == null) return null;
    final w = malloc<Float>(weights.length)..asTypedList(weights.length).setAll(0, weights);
    try {
      final h = lib.lookupFunction<_OpenC, _Open>('ce_pages_open')(w, weights.length, dim, edge, rounds);
      if (h == nullptr) return null;
      return PageNet._(
          h, lib.lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>('ce_pages_close'));
    } on ArgumentError {
      return null; // an older engine without the page net
    } finally {
      malloc.free(w);
    }
  }

  /// At least two strokes: xy pairs one after the other, and where each stroke starts.
  Future<PageNetResult?> run(Float32List xy, Int32List starts, double bias) async {
    if (_disposed) return null;
    final h = _h.address;
    _running++;
    try {
      return await Isolate.run(() => _runOn(h, xy, starts, bias), debugName: 'page net');
    } finally {
      _running--;
      if (_disposed && _running == 0) _close(_h);
    }
  }

  static PageNetResult? _runOn(int h, Float32List xy, Int32List starts, double bias) {
    final run = circuitEngineLibrary()!.lookupFunction<_RunC, _Run>('ce_pages_run');
    final n = starts.length;
    return using((a) {
      final p = a<Float>(xy.length)..asTypedList(xy.length).setAll(0, xy);
      final s = a<Int32>(n)..asTypedList(n).setAll(0, starts);
      final ids = a<Int32>(n), kinds = a<Float>(5 * n);
      if (run(Pointer.fromAddress(h), p, s, n, xy.length ~/ 2, bias, ids, kinds) != 0) return null;
      return (
        ids: Int32List.fromList(ids.asTypedList(n)),
        kinds: Float32List.fromList(kinds.asTypedList(5 * n)),
      );
    }, malloc);
  }

  /// Waits for a page still being read.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_running == 0) _close(_h);
  }
}
