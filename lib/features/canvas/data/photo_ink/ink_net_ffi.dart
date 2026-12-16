import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'package:abelnotes/features/canvas/data/circuit_recognizer/native_engine_ffi.dart'
    show circuitEngineLibrary;

import 'photo_ink.dart';

typedef _LoadC = Pointer<Void> Function(Pointer<Uint8>, Size);
typedef _Load = Pointer<Void> Function(Pointer<Uint8>, int);
typedef _FreeC = Void Function(Pointer<Void>);
typedef _Free = void Function(Pointer<Void>);
typedef _SegC = Int32 Function(
    Pointer<Void>, Pointer<Float>, Pointer<Float>, Pointer<Float>, Int32, Int32, Pointer<Uint8>);
typedef _Seg = int Function(Pointer<Void>, Pointer<Float>, Pointer<Float>, Pointer<Float>, int, int, Pointer<Uint8>);
typedef _RunC = Int32 Function(Pointer<Void>, Pointer<Float>, Int32, Pointer<Int64>, Pointer<Pointer<Float>>,
    Pointer<Int32>, Pointer<Int64>);
typedef _Run = int Function(
    Pointer<Void>, Pointer<Float>, int, Pointer<Int64>, Pointer<Pointer<Float>>, Pointer<Int32>, Pointer<Int64>);

typedef _OpenC = Pointer<Void> Function(Pointer<Void>, Pointer<Void>, Pointer<Uint8>, Pointer<Uint8>, Int32, Int32,
    Int32, Int32, Pointer<Double>, Int32, Int32, Pointer<Double>, Pointer<Double>, Int32, Double, Double, Pointer<Double>);
typedef _Open = Pointer<Void> Function(Pointer<Void>, Pointer<Void>, Pointer<Uint8>, Pointer<Uint8>, int, int, int, int,
    Pointer<Double>, int, int, Pointer<Double>, Pointer<Double>, int, double, double, Pointer<Double>);
typedef _EmitC = Int32 Function(Pointer<Void>, Double, Double, Double, Pointer<Pointer<Double>>);
typedef _Emit = int Function(Pointer<Void>, double, double, double, Pointer<Pointer<Double>>);
typedef _InfoC = Void Function(Pointer<Void>, Pointer<Int32>);
typedef _Info = void Function(Pointer<Void>, Pointer<Int32>);
typedef _PictureC = Pointer<Uint8> Function(Pointer<Void>, Int32, Pointer<Double>);
typedef _Picture = Pointer<Uint8> Function(Pointer<Void>, int, Pointer<Double>);
typedef _WarpC = Void Function(Pointer<Uint8>, Int32, Int32, Pointer<Double>, Pointer<Uint8>, Int32, Int32);
typedef _Warp = void Function(Pointer<Uint8>, int, int, Pointer<Double>, Pointer<Uint8>, int, int);
typedef _LookC = Int32 Function(Pointer<Uint8>, Int32, Int32, Pointer<Uint8>);
typedef _Look = int Function(Pointer<Uint8>, int, int, Pointer<Uint8>);

/// Benches and tests: trace in Dart even where the engine could.
bool photoInkDartOnly = false;

Pointer<Double> _doubles(Arena a, List<double> v) =>
    a<Double>(v.length + 1)..asTypedList(v.length).setAll(0, v);

Pointer<Uint8> _bytes(Arena a, Uint8List v) => a<Uint8>(v.length)..asTypedList(v.length).setAll(0, v);

/// The whole trace in the engine (photo_trace.c), null when it is too old
/// or fails: the Dart code then does it.
PhotoInk? _engineInk(DynamicLibrary lib, InkNet net, PrintNet? print, Uint8List rgba, int w, int h, SheetRegion? sheet,
    PhotoInkOptions o) {
  if (photoInkDartOnly || !lib.providesSymbol('ce_photo_open')) return null;
  final watch = Stopwatch()..start();
  final plan = PhotoPlan.of(rgba, w, h, o, sheet);
  if (plan == null) return null;
  photoInkLaps?['plan'] = watch.elapsedMilliseconds;
  final close = lib.lookupFunction<_FreeC, _Free>('ce_photo_close');
  final emit = lib.lookupFunction<_EmitC, _Emit>('ce_photo_emit');
  return using((a) {
    final inv = plan.inv, board = plan.board;
    final t = using((b) => lib.lookupFunction<_OpenC, _Open>('ce_photo_open')(
        net._m,
        print?._m ?? nullptr,
        _bytes(b, rgba),
        board == null ? nullptr : _bytes(b, board),
        w,
        h,
        plan.srcW,
        plan.srcH,
        inv == null ? nullptr : _doubles(a, inv),
        plan.sheetW,
        plan.sheetH,
        _doubles(a, plan.toSource),
        _doubles(a, plan.outlines),
        plan.outlineCount,
        plan.gridX,
        plan.gridY,
        _doubles(a, [o.penPx, o.maxSide.toDouble(), o.printMin])));
    photoInkLaps?['open'] = watch.elapsedMilliseconds;
    if (t == nullptr) return null;
    try {
      final info = a<Int32>(3), box = a<Double>(6), out = a<Pointer<Double>>();
      lib.lookupFunction<_InfoC, _Info>('ce_photo_info')(t, info);
      final pictureAt = lib.lookupFunction<_PictureC, _Picture>('ce_photo_picture');
      final pictures = <PhotoPicture>[];
      for (var i = 0; i < info[2]; i++) {
        final p = pictureAt(t, i, box), pw = box[4].toInt(), ph = box[5].toInt();
        pictures.add(
            PhotoPicture(Uint8List.fromList(p.asTypedList(4 * pw * ph)), pw, ph, box[0], box[1], box[2], box[3]));
      }
      PhotoInk? run(PhotoInkOptions o) {
        final n = emit(t, o.splice, o.stiff, o.thin, out);
        return n < 0 ? null : plan.ink(out.value.asTypedList(n), info[0].toDouble(), info[1].toDouble(), pictures);
      }

      photoInkTap?.call((o) => run(o)!);
      final ink = run(o);
      photoInkLaps?['emit'] = watch.elapsedMilliseconds;
      return ink;
    } finally {
      close(t);
    }
  });
}

/// [straightenRgba] on all cores, in Dart without the engine.
(Uint8List, int, int) straightenFast(Uint8List rgba, int w, int h, List<(double, double)> quad,
    {int maxSide = 2400, DynamicLibrary? lib}) {
  lib ??= circuitEngineLibrary();
  if (photoInkDartOnly || lib == null || !lib.providesSymbol('ce_photo_warp')) {
    return straightenRgba(rgba, w, h, quad, maxSide: maxSide);
  }
  final (W, H, inv) = straightenMap(quad, maxSide);
  final warp = lib.lookupFunction<_WarpC, _Warp>('ce_photo_warp');
  return using((a) {
    final out = a<Uint8>(4 * W * H);
    warp(_bytes(a, rgba), w, h, _doubles(a, inv), out, W, H);
    return (Uint8List.fromList(out.asTypedList(4 * W * H)), W, H);
  });
}

/// [scanLook] on all cores, in Dart for a board or without the engine.
Uint8List scanLookFast(Uint8List rgba, int w, int h, PhotoSurface surface, {DynamicLibrary? lib}) {
  lib ??= circuitEngineLibrary();
  if (photoInkDartOnly || surface == PhotoSurface.board || lib == null || !lib.providesSymbol('ce_photo_look')) {
    return scanLook(rgba, w, h, surface);
  }
  final look = lib.lookupFunction<_LookC, _Look>('ce_photo_look');
  return using((a) {
    final out = a<Uint8>(4 * w * h);
    if (look(_bytes(a, rgba), w, h, out) != 0) return scanLook(rgba, w, h, surface);
    return Uint8List.fromList(out.asTypedList(4 * w * h));
  });
}

/// A photo's sheet straightened, with the scan look when [look]: RGBA,
/// width, height.
Future<(Uint8List, int, int)> scanPage(Uint8List rgba, int w, int h, List<(double, double)> quad,
        {required int maxSide, required bool look, required PhotoSurface surface}) =>
    Isolate.run(() {
      final (p, pw, ph) = straightenFast(rgba, w, h, quad, maxSide: maxSide);
      return (look ? scanLookFast(p, pw, ph, surface) : p, pw, ph);
    });

/// The ink net loaded in the native engine (one thread's use at a time).
class InkNet {
  InkNet._(this._m, this._free, this._seg);

  final Pointer<Void> _m;
  final _Free _free;
  final _Seg _seg;

  /// Null when the engine or the model does not load; [lib] for benches.
  static InkNet? open(Uint8List model, {DynamicLibrary? lib}) {
    lib ??= circuitEngineLibrary();
    if (lib == null) return null;
    try {
      final load = lib.lookupFunction<_LoadC, _Load>('abnn_load');
      final buf = malloc<Uint8>(model.length);
      buf.asTypedList(model.length).setAll(0, model);
      final m = load(buf, model.length);
      malloc.free(buf);
      if (m == nullptr) return null;
      return InkNet._(m, lib.lookupFunction<_FreeC, _Free>('abnn_free'), lib.lookupFunction<_SegC, _Seg>('abnn_inkseg'));
    } on ArgumentError {
      return null; // an older engine without abnn_inkseg
    }
  }

  /// Classes at 2w x 2h (see [InkNetFn]), null if the run failed.
  Uint8List? classes(Float32List r, Float32List g, Float32List b, int w, int h) {
    final n = w * h;
    final pr = malloc<Float>(n), pg = malloc<Float>(n), pb = malloc<Float>(n);
    final out = malloc<Uint8>(4 * n);
    try {
      pr.asTypedList(n).setAll(0, r);
      pg.asTypedList(n).setAll(0, g);
      pb.asTypedList(n).setAll(0, b);
      if (_seg(_m, pr, pg, pb, w, h, out) != 0) return null;
      return Uint8List.fromList(out.asTypedList(4 * n));
    } finally {
      malloc
        ..free(pr)
        ..free(pg)
        ..free(pb)
        ..free(out);
    }
  }

  void dispose() => _free(_m);
}

/// The print classifier (assets/models/photo_print.abnn) in the native engine.
class PrintNet {
  PrintNet._(this._m, this._free, this._run);

  final Pointer<Void> _m;
  final _Free _free;
  final _Run _run;

  static PrintNet? open(Uint8List model, {DynamicLibrary? lib}) {
    lib ??= circuitEngineLibrary();
    if (lib == null) return null;
    try {
      final load = lib.lookupFunction<_LoadC, _Load>('abnn_load');
      final buf = malloc<Uint8>(model.length);
      buf.asTypedList(model.length).setAll(0, model);
      final m = load(buf, model.length);
      malloc.free(buf);
      if (m == nullptr) return null;
      return PrintNet._(m, lib.lookupFunction<_FreeC, _Free>('abnn_free'), lib.lookupFunction<_RunC, _Run>('abnn_run'));
    } on ArgumentError {
      return null;
    }
  }

  /// "Printed" logits at w/4 x h/4 (see [PrintNetFn]), null if the run failed.
  Float32List? logits(Float32List x, int w, int h) {
    final inp = malloc<Float>(x.length);
    final dims = malloc<Int64>(4), out = malloc<Pointer<Float>>(), nd = malloc<Int32>(), od = malloc<Int64>(8);
    try {
      inp.asTypedList(x.length).setAll(0, x);
      dims.asTypedList(4).setAll(0, [1, 1, h, w]);
      if (_run(_m, inp, 4, dims, out, nd, od) != 0 || nd.value != 4) return null;
      final n = (h ~/ 4) * (w ~/ 4);
      if (od[2] * od[3] != n) return null;
      return Float32List.fromList(out.value.asTypedList(n));
    } finally {
      malloc
        ..free(inp)
        ..free(dims)
        ..free(out)
        ..free(nd)
        ..free(od);
    }
  }

  void dispose() => _free(_m);
}

/// The sheet in a photo by the sheet net, off the UI thread.
Future<SheetRegion?> sheetInPhoto(Uint8List rgba, int w, int h, Uint8List? model) async {
  if (model == null) return null;
  final (r, g, b, sw, sh) = sheetNetInput(rgba, w, h);
  return sheetFromClasses(
      await Isolate.run(() {
        final net = InkNet.open(model);
        try {
          return net?.classes(r, g, b, sw, sh);
        } finally {
          net?.dispose();
        }
      }),
      w,
      h);
}

/// The sheet finder for live frames, kept loaded ([dispose] frees it); used
/// in the scanner's isolate.
class LiveSheet {
  LiveSheet(Uint8List? model) : _net = model == null ? null : InkNet.open(model);
  final InkNet? _net;

  Future<SheetRegion?> find(Uint8List rgba, int w, int h) async {
    final net = _net;
    return net == null ? null : sheetRegion(rgba, w, h, net.classes, minArea: 0.1);
  }

  void dispose() => _net?.dispose();
}

/// [photoToInk] in a background isolate, with the net when [model] loads in
/// the engine, else the heuristic threshold, and the print classifier when
/// [printModel] loads; the string says which, for the log.
Future<(PhotoInk, String)> tracePhotoInk(Uint8List rgba, int w, int h, Uint8List? model,
        [Uint8List? printModel, Uint8List? sheetModel]) =>
    Isolate.run(() => traceWithNet(rgba, w, h, model, printModel: printModel, sheetModel: sheetModel));

/// The isolate's body, also the benches' entry ([lib]: a given engine build).
(PhotoInk, String) traceWithNet(Uint8List rgba, int w, int h, Uint8List? model,
    {Uint8List? printModel, Uint8List? sheetModel, DynamicLibrary? lib, PhotoInkOptions o = const PhotoInkOptions()}) {
  final net = model == null ? null : InkNet.open(model, lib: lib);
  if (net == null) {
    return (photoToInk(rgba, w, h), model == null ? 'heuristic: no model' : 'heuristic: engine did not load');
  }
  final pnet = printModel == null ? null : PrintNet.open(printModel, lib: lib);
  final snet = sheetModel == null ? null : InkNet.open(sheetModel, lib: lib);
  final ce = lib ?? circuitEngineLibrary()!;
  try {
    final sheet = snet == null ? null : sheetRegion(rgba, w, h, snet.classes);
    if (printModel == null || pnet != null) {
      final ink = _engineInk(ce, net, pnet, rgba, w, h, sheet, o);
      if (ink != null) return (ink, pnet == null ? 'net' : 'net + print');
    }
    var ran = true;
    var printRan = pnet != null;
    final ink = photoToInk(rgba, w, h, o, (r, g, b, iw, ih) {
      final watch = Stopwatch()..start();
      final c = net.classes(r, g, b, iw, ih);
      photoInkLaps?['net'] = (photoInkLaps?['net'] ?? 0) + watch.elapsedMilliseconds;
      ran = c != null;
      return c;
    }, pnet == null
        ? null
        : (x, pw, ph) {
            final watch = Stopwatch()..start();
            final o = pnet.logits(x, pw, ph);
            photoInkLaps?['printNet'] = (photoInkLaps?['printNet'] ?? 0) + watch.elapsedMilliseconds;
            printRan = o != null;
            return o;
          }, snet?.classes);
    final how = !ran
        ? 'heuristic: net run failed'
        : printModel == null
            ? 'net'
            : pnet == null
                ? 'net, print classifier did not load'
                : printRan
                    ? 'net + print'
                    : 'net, print run failed';
    return (ink, how);
  } finally {
    net.dispose();
    pnet?.dispose();
    snet?.dispose();
  }
}
