// Camera frames to small RGBA copies, rotated upright, for the live sheet
// finder. Pure Dart: runs in the scan worker.

import 'dart:math' as math;
import 'dart:typed_data';

enum FrameFormat { yuv420, nv21, bgra, rgba }

/// One camera frame as the plugin gives it: planes with their strides, and
/// the clockwise turn (0, 90, 180, 270) that makes it upright.
class FramePlanes {
  FramePlanes(this.format, this.width, this.height, this.planes, this.rowStrides, this.pixelStrides,
      {this.rotation = 0});

  final FrameFormat format;
  final int width, height;
  final List<Uint8List> planes;
  final List<int> rowStrides, pixelStrides;
  final int rotation;
}

/// The frame upright and at most [side] px long, as RGBA. Each output
/// pixel averages a few source pixels of grey (thin ink stays visible);
/// colour is read at the cell's centre.
(Uint8List, int, int) smallRgba(FramePlanes f, int side) {
  final rot = ((f.rotation % 360) + 360) % 360;
  final turned = rot == 90 || rot == 270;
  final uw = turned ? f.height : f.width, uh = turned ? f.width : f.height;
  final s = math.min(1.0, side / math.max(uw, uh));
  final ow = math.max(1, (uw * s).round()), oh = math.max(1, (uh * s).round());
  final cell = 1 / s;
  final taps = math.max(1, math.min(3, cell.floor()));
  final out = Uint8List(ow * oh * 4);
  for (var oy = 0; oy < oh; oy++) {
    for (var ox = 0; ox < ow; ox++) {
      var sr = 0, sg = 0, sb = 0, n = 0;
      for (var ty = 0; ty < taps; ty++) {
        for (var tx = 0; tx < taps; tx++) {
          // Upright cell position -> frame position.
          final ux = ((ox + (tx + 0.5) / taps) * cell).floor().clamp(0, uw - 1);
          final uy = ((oy + (ty + 0.5) / taps) * cell).floor().clamp(0, uh - 1);
          final int fx, fy;
          switch (rot) {
            case 90:
              fx = uy;
              fy = f.height - 1 - ux;
            case 180:
              fx = f.width - 1 - ux;
              fy = f.height - 1 - uy;
            case 270:
              fx = f.width - 1 - uy;
              fy = ux;
            default:
              fx = ux;
              fy = uy;
          }
          final (r, g, b) = _rgbAt(f, fx, fy);
          sr += r;
          sg += g;
          sb += b;
          n++;
        }
      }
      final o = 4 * (oy * ow + ox);
      out[o] = sr ~/ n;
      out[o + 1] = sg ~/ n;
      out[o + 2] = sb ~/ n;
      out[o + 3] = 255;
    }
  }
  return (out, ow, oh);
}

(int, int, int) _rgbAt(FramePlanes f, int x, int y) {
  switch (f.format) {
    case FrameFormat.rgba:
    case FrameFormat.bgra:
      final p = f.planes[0];
      final i = y * f.rowStrides[0] + x * 4;
      if (i + 2 >= p.length) return (0, 0, 0);
      return f.format == FrameFormat.rgba ? (p[i], p[i + 1], p[i + 2]) : (p[i + 2], p[i + 1], p[i]);
    case FrameFormat.nv21:
      // One plane: Y then interleaved V, U at half resolution.
      final p = f.planes[0];
      final ys = f.rowStrides[0];
      final yv = p[math.min(p.length - 1, y * ys + x)];
      final c = f.height * ys + (y >> 1) * ys + (x & ~1);
      if (c + 1 >= p.length) return (yv, yv, yv);
      return _yuv(yv, p[c + 1], p[c]);
    case FrameFormat.yuv420:
      final yp = f.planes[0];
      final yv = yp[math.min(yp.length - 1, y * f.rowStrides[0] + x)];
      if (f.planes.length < 3) return (yv, yv, yv);
      final ci = (y >> 1) * f.rowStrides[1] + (x >> 1) * f.pixelStrides[1];
      final up = f.planes[1], vp = f.planes[2];
      if (ci >= up.length || ci >= vp.length) return (yv, yv, yv);
      return _yuv(yv, up[ci], vp[ci]);
  }
}

(int, int, int) _yuv(int y, int u, int v) {
  final du = u - 128, dv = v - 128;
  return (
    (y + 1.402 * dv).round().clamp(0, 255),
    (y - 0.344 * du - 0.714 * dv).round().clamp(0, 255),
    (y + 1.772 * du).round().clamp(0, 255),
  );
}

/// [rgba] turned a quarter clockwise ([turns] times).
(Uint8List, int, int) rotateRgba(Uint8List rgba, int w, int h, int turns) {
  final t = ((turns % 4) + 4) % 4;
  if (t == 0) return (rgba, w, h);
  final nw = t == 2 ? w : h, nh = t == 2 ? h : w;
  final out = Uint8List(rgba.length);
  final a = rgba.offsetInBytes % 4 == 0 ? rgba : Uint8List.fromList(rgba);
  final src = a.buffer.asUint32List(a.offsetInBytes, w * h);
  final dst = out.buffer.asUint32List(0, w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final int nx, ny;
      switch (t) {
        case 1:
          nx = h - 1 - y;
          ny = x;
        case 2:
          nx = w - 1 - x;
          ny = h - 1 - y;
        default:
          nx = y;
          ny = w - 1 - x;
      }
      dst[ny * nw + nx] = src[y * w + x];
    }
  }
  return (out, nw, nh);
}
