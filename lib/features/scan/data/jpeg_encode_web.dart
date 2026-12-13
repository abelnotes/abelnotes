import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List> encodeJpeg(Uint8List rgba, int w, int h, {int quality = 85}) async {
  final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement
    ..width = w
    ..height = h;
  final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  final data = web.ImageData(Uint8ClampedList.view(rgba.buffer, rgba.offsetInBytes, rgba.length).toJS, w, h.toJS);
  ctx.putImageData(data, 0, 0);
  final done = Completer<web.Blob?>();
  canvas.toBlob((web.Blob? b) {
    done.complete(b);
  }.toJS, 'image/jpeg', (quality / 100).toJS);
  final blob = await done.future;
  if (blob == null) throw StateError('jpeg');
  final buf = await blob.arrayBuffer().toDart;
  return buf.toDart.asUint8List();
}
