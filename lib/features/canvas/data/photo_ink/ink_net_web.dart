import 'dart:js_interop';
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/circuit_recognizer/engine_worker_web.dart';

import 'photo_ink.dart';

Future<int?>? _handle, _printHandle, _sheetHandle;

Future<int?> _loadOn(EngineWorker w, Uint8List model) async {
  try {
    final m = ((await w.ask('abnnLoad', {'bytes': model.toJS})) as JSNumber).toDartInt;
    return m == 0 ? null : m;
  } catch (_) {
    return null;
  }
}

/// The models in the shared engine worker, each loaded once per session.
Future<int?> _load(EngineWorker w, Uint8List model) => _handle ??= _loadOn(w, model);
Future<int?> _loadPrint(EngineWorker w, Uint8List model) => _printHandle ??= _loadOn(w, model);

/// Classes of model [m] run in the worker, null if the run failed.
Future<Uint8List?> _classes(EngineWorker w, int m, (Float32List, Float32List, Float32List, int, int) x) async {
  try {
    final o = await w.ask('inkseg', {
      'm': m.toJS,
      'r': x.$1.toJS,
      'g': x.$2.toJS,
      'b': x.$3.toJS,
      'w': x.$4.toJS,
      'h': x.$5.toJS,
    });
    return (o as JSUint8Array?)?.toDart;
  } catch (_) {
    return null;
  }
}

/// The sheet in a photo by the sheet net.
Future<SheetRegion?> sheetInPhoto(Uint8List rgba, int w, int h, Uint8List? model, {double minArea = 0.15}) async {
  final worker = model == null ? null : await EngineWorker.shared();
  final m = worker == null ? null : await (_sheetHandle ??= _loadOn(worker, model!));
  if (m == null) return null;
  return sheetFromClasses(await _classes(worker!, m, sheetNetInput(rgba, w, h)), w, h, minArea: minArea);
}

/// The sheet finder for live frames.
class LiveSheet {
  LiveSheet(this._model);
  final Uint8List? _model;
  Future<SheetRegion?> find(Uint8List rgba, int w, int h) => sheetInPhoto(rgba, w, h, _model, minArea: 0.1);
  void dispose() {}
}

/// [photoToInk] with the net and the print classifier as WebAssembly in the
/// engine's worker (the rest on this thread, as before); the heuristic
/// threshold when the net can't run.
Future<(PhotoInk, String)> tracePhotoInk(Uint8List rgba, int w, int h, Uint8List? model,
    [Uint8List? printModel, Uint8List? sheetModel]) async {
  final worker = model == null ? null : await EngineWorker.shared();
  final m = worker == null ? null : await _load(worker, model!);
  final sheet = m == null ? null : await sheetInPhoto(rgba, w, h, sheetModel);
  final st = photoInkStage(rgba, w, h, net: m != null, sheet: sheet);
  if (m == null) {
    return (st.finish(null), model == null ? 'heuristic: no model' : 'heuristic: engine did not load');
  }
  final watch = Stopwatch()..start();
  st.fitScale(await _classes(worker!, m, st.probeInput()));
  final (r, g, b) = st.netInput();
  final cls = await _classes(worker, m, (r, g, b, st.netW, st.netH));
  photoInkLaps?['net'] = watch.elapsedMilliseconds;
  if (cls == null) return (st.finish(null), 'heuristic: net run failed');
  final pm = printModel == null ? null : await _loadPrint(worker, printModel);
  final pin = pm == null ? null : st.printInput(cls);
  Float32List? logits;
  if (pin != null) {
    final (x, pw, ph) = pin;
    final t = Stopwatch()..start();
    final tiles = printTiles(pw, ph);
    final parts = <Float32List?>[];
    for (final tl in tiles) {
      try {
        final o = await worker.ask('abnnRun', {
          'm': pm!.toJS,
          'x': printTileInput(x, pw, tl).toJS,
          'dims': Int32List.fromList([1, 1, tl.$4, tl.$3]).toJS,
        });
        parts.add((o as JSFloat32Array?)?.toDart);
      } catch (_) {
        parts.add(null);
      }
    }
    logits = printAssemble(parts, tiles, pw, ph);
    photoInkLaps?['printNet'] = t.elapsedMilliseconds;
  }
  final how = printModel == null
      ? 'net'
      : pm == null
          ? 'net, print classifier did not load'
          : logits != null
              ? 'net + print'
              : 'net, print run failed';
  return (st.finish(cls, logits), how);
}
