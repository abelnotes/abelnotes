import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:abelnotes/features/canvas/data/circuit_recognizer/engine_worker_web.dart';

import 'photo_ink.dart';

/// Working side on the web: at 4800 a phone photo grew the engine worker's
/// memory to ~1.6 GB and the iPad tab died; 3200 is ~0.7 GB and reads the
/// photos as well.
const kWebPhotoInkMaxSide = 3200;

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

/// A photo's sheet straightened, with the scan look when [look], by the
/// engine in a worker of its own (its memory goes with it); in Dart on this
/// thread where it cannot run.
Future<(Uint8List, int, int)> scanPage(Uint8List rgba, int w, int h, List<(double, double)> quad,
    {required int maxSide, required bool look, required PhotoSurface surface}) async {
  final paper = surface == PhotoSurface.paper;
  final (W, H, inv) = straightenMap(quad, maxSide);
  final worker = await EngineWorker.start();
  Uint8List? out;
  try {
    out = ((await worker?.ask('scanPage', {
      'rgba': rgba.toJS,
      'w': w.toJS,
      'h': h.toJS,
      'inv': inv.toJS,
      'W': W.toJS,
      'H': H.toJS,
      'look': (look && paper).toJS,
    })) as JSUint8Array?)
        ?.toDart;
  } catch (_) {
    out = null;
  } finally {
    worker?.dispose();
  }
  if (out != null) return (look && !paper ? scanLook(out, W, H, surface) : out, W, H);
  final (p, pw, ph) = straightenRgba(rgba, w, h, quad, maxSide: maxSide);
  return (look ? scanLook(p, pw, ph, surface) : p, pw, ph);
}

/// The whole trace in the engine, in a worker of its own; null when it fails
/// (the Dart code then does it).
Future<PhotoInk?> _engineInk(Uint8List rgba, int w, int h, Uint8List model, Uint8List? print, SheetRegion? sheet) async {
  const o = PhotoInkOptions(maxSide: kWebPhotoInkMaxSide);
  final plan = PhotoPlan.of(rgba, w, h, o, sheet);
  final worker = plan == null ? null : await EngineWorker.start();
  if (plan == null || worker == null) return null;
  try {
    final m = await _loadOn(worker, model), p = print == null ? null : await _loadOn(worker, print);
    if (m == null || (print != null && p == null)) return null;
    final r = await worker.ask('photoInk', {
      'm': m.toJS,
      'p': (p ?? 0).toJS,
      'rgba': rgba.toJS,
      'board': plan.board?.toJS,
      'w': w.toJS,
      'h': h.toJS,
      'srcW': plan.srcW.toJS,
      'srcH': plan.srcH.toJS,
      'inv': plan.inv?.toJS,
      'W': plan.sheetW.toJS,
      'H': plan.sheetH.toJS,
      'toSource': plan.toSource.toJS,
      'outlines': plan.outlines.toJS,
      'n': plan.outlineCount.toJS,
      'gridX': plan.gridX.toJS,
      'gridY': plan.gridY.toJS,
      'opt': Float64List.fromList([o.penPx, o.maxSide.toDouble(), o.printMin]).toJS,
      'splice': o.splice.toJS,
      'stiff': o.stiff.toJS,
      'thin': o.thin.toJS,
    }) as JSObject?;
    if (r == null) return null;
    final size = (r['size'] as JSInt32Array).toDart;
    final pictures = <PhotoPicture>[];
    for (final q in (r['pictures'] as JSArray<JSObject>).toDart) {
      final b = (q['box'] as JSFloat64Array).toDart;
      pictures.add(PhotoPicture((q['rgba'] as JSUint8Array).toDart, b[4].toInt(), b[5].toInt(), b[0], b[1], b[2], b[3]));
    }
    return plan.ink((r['strokes'] as JSFloat64Array).toDart, size[0].toDouble(), size[1].toDouble(), pictures);
  } catch (_) {
    return null;
  } finally {
    worker.dispose();
  }
}

/// [photoToInk] with the net and the print classifier as WebAssembly in the
/// engine's worker (the rest on this thread, as before); the heuristic
/// threshold when the net can't run.
Future<(PhotoInk, String)> tracePhotoInk(Uint8List rgba, int w, int h, Uint8List? model,
    [Uint8List? printModel, Uint8List? sheetModel]) async {
  final worker = model == null ? null : await EngineWorker.shared();
  final m = worker == null ? null : await _load(worker, model!);
  final sheet = m == null ? null : await sheetInPhoto(rgba, w, h, sheetModel);
  if (m != null) {
    final t = Stopwatch()..start();
    final ink = await _engineInk(rgba, w, h, model!, printModel, sheet);
    photoInkLaps?['engine'] = t.elapsedMilliseconds;
    if (ink != null) return (ink, printModel == null ? 'net' : 'net + print');
  }
  final st = photoInkStage(rgba, w, h,
      o: const PhotoInkOptions(maxSide: kWebPhotoInkMaxSide), net: m != null, sheet: sheet);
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
