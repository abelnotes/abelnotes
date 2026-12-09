import 'dart:typed_data';

/// Minimal protobuf encoder for building Squid `.page` test data. Layout must
/// stay byte-identical to `tool/gen_squid_fixture.py`.
class ProtoWriter {
  final BytesBuilder _b = BytesBuilder();

  void _rawVarint(int v) {
    // Negative values are emitted as 64-bit two's complement (10 bytes).
    while (v < 0 || v > 0x7F) {
      _b.addByte((v & 0x7F) | 0x80);
      v >>>= 7;
    }
    _b.addByte(v);
  }

  void varint(int field, int v) {
    _rawVarint(field << 3);
    _rawVarint(v);
  }

  void blob(int field, List<int> v) {
    _rawVarint(field << 3 | 2);
    _rawVarint(v.length);
    _b.add(v);
  }

  void f32(int field, double v) {
    _rawVarint(field << 3 | 5);
    _b.add((ByteData(4)..setFloat32(0, v, Endian.little)).buffer.asUint8List());
  }

  void msg(int field, ProtoWriter inner) {
    final bytes = inner.bytes();
    _rawVarint(field << 3 | 2);
    _rawVarint(bytes.length);
    _b.add(bytes);
  }

  Uint8List bytes() => _b.toBytes();
}

class TestStroke {
  const TestStroke({
    this.color = 0xFF000000,
    this.widthCm = 0.05,
    required this.x,
    required this.y,
    this.offsets = const [],
    this.type,
  });

  final int color;
  final double widthCm;
  final double x;
  final double y;
  final List<(double ox, double oy, double p)> offsets;
  final int? type;
}

/// Encodes a `.page` message: header (1) + content (3) with one stroke item
/// (field 1 -> field 1000) per [strokes] entry.
Uint8List squidPageBytes({
  required double wCm,
  required double hCm,
  int? pdfPage,
  bool template = false,
  List<TestStroke> strokes = const [],
}) {
  final header = ProtoWriter()
    ..varint(1, pdfPage != null ? 4 : (template ? 5 : 1))
    ..f32(4, wCm)
    ..f32(5, hCm);
  if (pdfPage != null) {
    header.msg(1003, ProtoWriter()..varint(3, pdfPage));
  } else if (template) {
    header.msg(1004, ProtoWriter());
  }
  final content = ProtoWriter();
  for (final s in strokes) {
    final st = ProtoWriter()
      ..varint(1, s.color.toSigned(32))
      ..f32(2, s.widthCm)
      ..msg(
        3,
        ProtoWriter()
          ..f32(1, s.x)
          ..f32(2, s.y),
      );
    for (final d in s.offsets) {
      st.msg(
        4,
        ProtoWriter()
          ..f32(1, d.$1)
          ..f32(2, d.$2)
          ..f32(3, d.$3),
      );
    }
    if (s.type != null) st.varint(6, s.type!);
    content.msg(1, ProtoWriter()..msg(1000, st));
  }
  return (ProtoWriter()
        ..msg(1, header)
        ..msg(3, content))
      .bytes();
}
