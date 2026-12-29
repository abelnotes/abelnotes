import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Only for opaque pixels: a canvas would round see-through ones.
Future<Uint8List?> encodePngInBrowser(Uint8List rgba, int w, int h) async {
  final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement
    ..width = w
    ..height = h;
  final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  ctx.putImageData(
      web.ImageData(
          Uint8ClampedList.view(rgba.buffer, rgba.offsetInBytes, rgba.length).toJS, w, h.toJS),
      0, 0);
  final done = Completer<web.Blob?>();
  canvas.toBlob((web.Blob? b) {
    done.complete(b);
  }.toJS, 'image/png');
  final blob = await done.future;
  if (blob == null) return null;
  return (await blob.arrayBuffer().toDart).toDart.asUint8List();
}
