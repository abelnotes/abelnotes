// Synthetic scanner scenes: a sheet on a desk, a board on a wall, chalk
// writing; drawn here, nothing from real notes.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

typedef Quad = List<(double, double)>;

/// Made-up handwriting: loops, arches and crossed bars from (x, y).
List<List<(double, double)>> words(double x, double y, double size, int letters) {
  final out = <List<(double, double)>>[];
  for (var k = 0; k < letters; k++) {
    final cx = x + k * size * 1.1;
    switch (k % 3) {
      case 0:
        out.add([
          for (var t = 0; t <= 40; t++)
            (cx + size * 0.4 * math.cos(t / 40 * 2 * math.pi * 0.9), y - size * 0.4 + size * 0.4 * math.sin(t / 40 * 2 * math.pi * 0.9))
        ]);
      case 1:
        out.add([for (var t = 0; t <= 30; t++) (cx - size * 0.4 + t / 30 * size * 0.8, y - size * 0.8 * math.sin(t / 30 * math.pi))]);
      default:
        out.add([(cx, y - size * 1.4), (cx, y)]);
        out.add([(cx - size * 0.35, y - size * 0.9), (cx + size * 0.35, y - size * 0.9)]);
    }
  }
  return out;
}

bool _inside(Quad q, double x, double y) {
  var sign = 0;
  for (var i = 0; i < 4; i++) {
    final (ax, ay) = q[i];
    final (bx, by) = q[(i + 1) % 4];
    final c = (bx - ax) * (y - ay) - (by - ay) * (x - ax);
    final s = c >= 0 ? 1 : -1;
    if (sign != 0 && s != sign) return false;
    sign = s;
  }
  return true;
}

/// [surface] inside [quad], [around] outside, light falling off to one side.
img.Image scene(int w, int h, Quad quad, List<int> surface, List<int> around, {double falloff = 0.15}) {
  final im = img.Image(width: w, height: h, numChannels: 4);
  for (final p in im) {
    final c = _inside(quad, p.x + 0.5, p.y + 0.5) ? surface : around;
    final l = 1 - falloff * p.x / w;
    p
      ..r = (c[0] * l).round()
      ..g = (c[1] * l).round()
      ..b = (c[2] * l).round()
      ..a = 255;
  }
  return im;
}

/// Lines drawn over [im] blending toward [colour] (opaque ink or chalk).
void draw(img.Image im, List<List<(double, double)>> lines, double width, List<int> colour) {
  final mask = img.Image(width: im.width, height: im.height, numChannels: 1);
  for (final l in lines) {
    for (var i = 0; i + 1 < l.length; i++) {
      img.drawLine(mask,
          x1: l[i].$1.round(), y1: l[i].$2.round(), x2: l[i + 1].$1.round(), y2: l[i + 1].$2.round(),
          color: img.ColorUint8.rgb(255, 255, 255), thickness: width, antialias: true);
    }
  }
  for (final p in im) {
    final a = mask.getPixel(p.x, p.y).r / 255;
    if (a == 0) continue;
    p
      ..r = p.r * (1 - a) + colour[0] * a
      ..g = p.g * (1 - a) + colour[1] * a
      ..b = p.b * (1 - a) + colour[2] * a;
  }
}

Uint8List rgbaOf(img.Image im) => im.getBytes(order: img.ChannelOrder.rgba);

/// A tilted paper sheet with writing on a dark desk.
(img.Image, Quad) paperOnDesk({int w = 1200, int h = 1600}) {
  final k = w / 1200;
  final q = <(double, double)>[for (final (x, y) in [(260.0, 210.0), (980.0, 260.0), (1010.0, 1330.0), (190.0, 1290.0)]) (x * k, y * k)];
  final im = scene(w, h, q, [242, 240, 232], [70, 52, 40]);
  for (var row = 0; row < 6; row++) {
    draw(im, words(330 * k, (420 + row * 140.0) * k, 46 * k, 10), 5 * k, [30, 30, 40]);
  }
  return (im, q);
}

/// A green board on a light wall, white chalk and a yellow line.
(img.Image, Quad) boardOnWall({int w = 1600, int h = 1200}) {
  final q = <(double, double)>[(150, 170), (1460, 120), (1500, 1060), (110, 1010)];
  final im = scene(w, h, q, [38, 72, 55], [214, 208, 192]);
  for (var row = 0; row < 4; row++) {
    draw(im, words(260, 360 + row * 150.0, 50, 14), 6, [228, 230, 222]);
  }
  draw(im, words(260, 920, 50, 8), 6, [236, 214, 96]);
  return (im, q);
}

double cornerError(Quad a, Quad b) {
  var m = 0.0;
  for (var i = 0; i < 4; i++) {
    m = math.max(m, math.sqrt(math.pow(a[i].$1 - b[i].$1, 2) + math.pow(a[i].$2 - b[i].$2, 2)));
  }
  return m;
}
