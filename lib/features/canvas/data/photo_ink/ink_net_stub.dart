import 'dart:typed_data';

import 'photo_ink.dart';

/// No engine on this platform: the heuristic threshold traces the photo.
Future<(PhotoInk, String)> tracePhotoInk(Uint8List rgba, int w, int h, Uint8List? model,
        [Uint8List? printModel, Uint8List? sheetModel]) async =>
    (photoToInk(rgba, w, h), 'heuristic: no engine on this platform');

Future<SheetRegion?> sheetInPhoto(Uint8List rgba, int w, int h, Uint8List? model) async => null;

class LiveSheet {
  LiveSheet(Uint8List? model);
  Future<SheetRegion?> find(Uint8List rgba, int w, int h) async => null;
  void dispose() {}
}

Future<(Uint8List, int, int)> scanPage(Uint8List rgba, int w, int h, List<(double, double)> quad,
    {required int maxSide, required bool look, required PhotoSurface surface}) async {
  final (p, pw, ph) = straightenRgba(rgba, w, h, quad, maxSide: maxSide);
  return (look ? scanLook(p, pw, ph, surface) : p, pw, ph);
}
