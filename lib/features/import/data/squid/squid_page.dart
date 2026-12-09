import 'dart:convert';
import 'dart:typed_data';

/// Points per centimetre; Squid stores lengths in cm, PDF pages use pt.
const double kPtPerCm = 72 / 2.54;

enum SquidBackgroundKind { pdf, template, blank }

/// A stroke sample in absolute page coordinates (cm), pressure 0..1.
class SquidPoint {
  const SquidPoint(this.x, this.y, this.pressure);
  final double x, y, pressure;
}

class SquidStroke {
  const SquidStroke(this.colorArgb, this.widthCm, this.points, {this.type});
  final int colorArgb;
  final double widthCm;
  final List<SquidPoint> points;

  /// Squid's stroke kind (field 6): 3 = highlighter; null when absent.
  final int? type;
}

/// A box in page coordinates (cm), stored as left, right, top, bottom.
class SquidRect {
  const SquidRect(this.left, this.right, this.top, this.bottom);
  final double left, right, top, bottom;

  double get width => right - left;
  double get height => bottom - top;
  bool get isFinite =>
      left.isFinite && right.isFinite && top.isFinite && bottom.isFinite;
}

/// An ellipse or arc: centre and radii in cm, angles in degrees.
class SquidEllipse {
  const SquidEllipse({
    required this.colorArgb,
    required this.widthCm,
    required this.cx,
    required this.cy,
    required this.rx,
    required this.ry,
    required this.startDeg,
    required this.sweepDeg,
  });
  final int colorArgb;
  final double widthCm, cx, cy, rx, ry, startDeg, sweepDeg;
}

class SquidText {
  const SquidText(this.content, this.colorArgb, this.size, this.rect);
  final String content;
  final int colorArgb;

  /// Font size as stored; read as points.
  final double size;
  final SquidRect rect;
}

/// An image placed on the page; [hash] names `data/imgs/<hash>`.
class SquidImage {
  const SquidImage({
    required this.hash,
    required this.rect,
    required this.flipX,
  });
  final String hash;
  final SquidRect rect;
  final bool flipX;
}

class SquidPage {
  const SquidPage({
    required this.widthCm,
    required this.heightCm,
    required this.kind,
    required this.pdfPageIndex,
    required this.strokes,
    this.ellipses = const [],
    this.texts = const [],
    this.images = const [],
    required this.skippedItems,
  });

  /// 0 x 0 means an unbounded page.
  final double widthCm, heightCm;
  final SquidBackgroundKind kind;
  final int? pdfPageIndex;
  final List<SquidStroke> strokes;
  final List<SquidEllipse> ellipses;
  final List<SquidText> texts;
  final List<SquidImage> images;

  /// Items that are not imported: shapes other than ellipses, and items that
  /// cannot be read.
  final int skippedItems;
}

/// Decodes a `.page` protobuf (wire types only, no schema). Throws
/// [FormatException] on truncated or malformed input, never [RangeError].
SquidPage decodeSquidPage(Uint8List bytes) {
  final top = _readFields(bytes);
  var width = 0.0, height = 0.0;
  var kind = SquidBackgroundKind.blank;
  int? pdfIndex;
  final strokes = <SquidStroke>[];
  final ellipses = <SquidEllipse>[];
  final texts = <SquidText>[];
  final images = <SquidImage>[];
  var skipped = 0;

  for (final f in top) {
    if (f.number == 1 && f.data != null) {
      for (final h in _readFields(f.data!)) {
        if (h.number == 4) width = h.float;
        if (h.number == 5) height = h.float;
        if (h.number == 1003 && h.data != null) {
          kind = SquidBackgroundKind.pdf;
          pdfIndex = 0;
          for (final p in _readFields(h.data!)) {
            if (p.number == 3) pdfIndex = p.value;
          }
        } else if (h.number == 1004 && kind != SquidBackgroundKind.pdf) {
          kind = SquidBackgroundKind.template;
        }
      }
    } else if (f.number == 3 && f.data != null) {
      for (final item in _readFields(f.data!)) {
        if (item.number != 1 || item.data == null) continue;
        for (final inner in _readFields(item.data!)) {
          if (inner.number == 1000 && inner.data != null) {
            final s = _decodeStroke(inner.data!);
            if (s != null) strokes.add(s);
          } else if (inner.number == 1001 && inner.data != null) {
            final e = _decodeShape(inner.data!);
            if (e == null) {
              skipped++;
            } else {
              ellipses.add(e);
            }
          } else if (inner.number == 1002 && inner.data != null) {
            final t = _decodeText(inner.data!);
            if (t == null) {
              skipped++;
            } else if (t.content.trim().isNotEmpty) {
              texts.add(t); // a bare line break is not worth a box
            }
          } else if (inner.number == 1003 && inner.data != null) {
            final i = _decodeImage(inner.data!);
            if (i == null) {
              skipped++;
            } else {
              images.add(i);
            }
          } else if (inner.number >= 1001 && inner.number <= 1003) {
            skipped++;
          }
        }
      }
    }
  }
  return SquidPage(
    widthCm: width,
    heightCm: height,
    kind: kind,
    pdfPageIndex: pdfIndex,
    strokes: strokes,
    ellipses: ellipses,
    texts: texts,
    images: images,
    skippedItems: skipped,
  );
}

/// The ellipse in a shape item (field 1000); null for any other shape.
SquidEllipse? _decodeShape(Uint8List data) {
  for (final f in _readFields(data)) {
    if (f.number != 1000 || f.data == null) continue;
    var color = 0xFF000000;
    final v = <int, double>{};
    for (final e in _readFields(f.data!)) {
      if (e.number == 1) {
        color = e.value.toSigned(32) & 0xFFFFFFFF;
      } else {
        v[e.number] = e.float;
      }
    }
    final cx = v[3], cy = v[4], rx = v[5], ry = v[6];
    if (cx == null || cy == null || rx == null || ry == null) return null;
    final e = SquidEllipse(
      colorArgb: color,
      widthCm: v[2] ?? 0.05,
      cx: cx,
      cy: cy,
      rx: rx.abs(),
      ry: ry.abs(),
      startDeg: v[9] ?? 0,
      sweepDeg: v[10] ?? 360,
    );
    final finite = [e.widthCm, cx, cy, e.rx, e.ry, e.startDeg, e.sweepDeg]
        .every((n) => n.isFinite);
    return finite ? e : null;
  }
  return null;
}

SquidRect? _decodeRect(Uint8List data) {
  double? l, r, t, b;
  for (final f in _readFields(data)) {
    switch (f.number) {
      case 1:
        l = f.float;
      case 2:
        r = f.float;
      case 3:
        t = f.float;
      case 4:
        b = f.float;
    }
  }
  if (l == null || r == null || t == null || b == null) return null;
  final rect = SquidRect(l, r, t, b);
  return rect.isFinite ? rect : null;
}

/// A text box; null when it has no readable box.
SquidText? _decodeText(Uint8List data) {
  var content = '';
  var color = 0xFF000000;
  var size = 16.0;
  SquidRect? rect;
  for (final f in _readFields(data)) {
    switch (f.number) {
      case 1 when f.data != null:
        content = utf8.decode(f.data!, allowMalformed: true);
      case 2:
        color = f.value.toSigned(32) & 0xFFFFFFFF;
      case 3:
        size = f.float;
      case 4 when f.data != null:
        rect = _decodeRect(f.data!);
    }
  }
  if (rect == null) return null;
  return SquidText(
    content,
    color,
    size.isFinite && size > 0 ? size : 16.0,
    rect,
  );
}

SquidImage? _decodeImage(Uint8List data) {
  String? hash;
  SquidRect? rect;
  var flipX = false;
  for (final f in _readFields(data)) {
    switch (f.number) {
      case 2 when f.data != null:
        hash = utf8.decode(f.data!, allowMalformed: true);
      case 3 when f.data != null:
        rect = _decodeRect(f.data!);
      case 4:
        flipX = f.value != 0;
    }
  }
  if (hash == null || hash.isEmpty || rect == null) return null;
  return SquidImage(
    hash: hash,
    rect: rect,
    flipX: flipX,
  );
}

SquidStroke? _decodeStroke(Uint8List data) {
  var color = 0xFF000000;
  var widthCm = 0.0;
  double? x, y;
  int? type;
  final offsets = <(double, double, double)>[];
  for (final f in _readFields(data)) {
    switch (f.number) {
      case 1:
        color = f.value.toSigned(32) & 0xFFFFFFFF;
      case 2:
        widthCm = f.float;
      case 3 when f.data != null:
        for (final c in _readFields(f.data!)) {
          if (c.number == 1) x = c.float;
          if (c.number == 2) y = c.float;
        }
      case 4 when f.data != null:
        var ox = 0.0, oy = 0.0, p = 1.0;
        for (final c in _readFields(f.data!)) {
          if (c.number == 1) ox = c.float;
          if (c.number == 2) oy = c.float;
          if (c.number == 3) p = c.float;
        }
        offsets.add((ox, oy, p));
      case 6:
        type = f.value;
    }
  }
  if (x == null || y == null) return null;
  // The start is an anchor, not a sample: each sample is start + its offset.
  // Only a stroke without offsets (a tap) is drawn at the start itself.
  final points = <SquidPoint>[
    if (offsets.isEmpty) SquidPoint(x, y, 1.0),
    for (final d in offsets) SquidPoint(x + d.$1, y + d.$2, d.$3),
  ];
  return SquidStroke(color, widthCm, points, type: type);
}

/// One decoded protobuf field. [value] holds a varint or the raw bits of a
/// fixed32/fixed64; [data] is set for length-delimited fields.
class _Field {
  _Field(this.number, this.value, this.data);
  final int number;
  final int value;
  final Uint8List? data;

  double get float {
    final b = ByteData(4)..setUint32(0, value & 0xFFFFFFFF);
    return b.getFloat32(0);
  }
}

List<_Field> _readFields(Uint8List b) {
  final out = <_Field>[];
  var pos = 0;

  int varint() {
    var result = 0;
    for (var shift = 0; shift < 70; shift += 7) {
      if (pos >= b.length) {
        throw const FormatException('Truncated varint');
      }
      final byte = b[pos++];
      if (shift < 64) result |= (byte & 0x7F) << shift;
      if (byte & 0x80 == 0) return result;
    }
    throw const FormatException('Varint too long');
  }

  int fixed(int n) {
    if (b.length - pos < n) throw const FormatException('Truncated value');
    var v = 0;
    for (var i = n - 1; i >= 0; i--) {
      v = (v << 8) | b[pos + i];
    }
    pos += n;
    return v;
  }

  while (pos < b.length) {
    final tag = varint();
    final number = tag >>> 3;
    if (number == 0) throw const FormatException('Invalid field number');
    switch (tag & 7) {
      case 0:
        out.add(_Field(number, varint(), null));
      case 1:
        out.add(_Field(number, fixed(8), null));
      case 5:
        out.add(_Field(number, fixed(4), null));
      case 2:
        final len = varint();
        if (len < 0 || len > b.length - pos) {
          throw const FormatException('Truncated field');
        }
        out.add(_Field(number, 0, Uint8List.sublistView(b, pos, pos + len)));
        pos += len;
      default:
        throw const FormatException('Unsupported wire type');
    }
  }
  return out;
}
