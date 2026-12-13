
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

Future<Uint8List> encodeJpeg(Uint8List rgba, int w, int h, {int quality = 85}) =>
    compute(_encode, (rgba, w, h, quality));

Uint8List _encode((Uint8List, int, int, int) p) {
  final im = img.Image.fromBytes(width: p.$2, height: p.$3, bytes: p.$1.buffer, numChannels: 4,
      bytesOffset: p.$1.offsetInBytes, order: img.ChannelOrder.rgba);
  return img.encodeJpg(im, quality: p.$4);
}
