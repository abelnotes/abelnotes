/// ZIP entries packed and unpacked off the UI thread. `package:archive` does
/// both in Dart, which froze a web page for 13 s on a 600-page notebook.
/// A gzip member is the same deflate data with the same CRC-32, and the
/// platform makes and checks those itself.
library;

import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:abelnotes/core/platform/background.dart';
import 'package:abelnotes/core/platform/deflate.dart';

const _header = [0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 0xff];

/// Below this a checksum in Dart is quicker than handing the bytes over.
const _small = 64 * 1024;

/// An entry ready for a [ZipEncoder], which then only copies it. If the
/// platform cannot, the encoder does the work as before.
Future<ArchiveFile> packedEntry(String name, Uint8List bytes,
    {bool compress = true}) async {
  final plain = ArchiveFile(name, bytes.length, bytes)..compress = compress;
  if (bytes.isEmpty) return plain;
  if (!compress) {
    plain.crc32 = bytes.length < _small
        ? getCrc32(bytes)
        : await inBackground(() => getCrc32(bytes), bytes.length);
    return plain;
  }
  try {
    final gz = await gzipped(bytes);
    // No optional header field: the data starts right after ten bytes.
    if (gz.length < 18 || gz[0] != 0x1f || gz[1] != 0x8b || gz[3] != 0) {
      return plain;
    }
    final end = gz.length - 8;
    return ArchiveFile(name, bytes.length, Uint8List.sublistView(gz, 10, end),
        ArchiveFile.DEFLATE)
      ..crc32 = ByteData.sublistView(gz, end).getUint32(0, Endian.little);
  } catch (_) {
    return plain;
  }
}

/// The content of an entry read by a [ZipDecoder]. An entry the platform
/// refuses is left to `archive`, which decides as it always did.
Future<Uint8List> unpackedEntry(ArchiveFile f) async {
  final crc = f.crc32, raw = f.rawContent;
  if (f.compressionType == ArchiveFile.DEFLATE &&
      crc != null &&
      raw != null &&
      f.size > 0) {
    try {
      final data = raw.toUint8List();
      final gz = Uint8List(data.length + 18)
        ..setAll(0, _header)
        ..setAll(10, data);
      ByteData.sublistView(gz, data.length + 10)
        ..setUint32(0, crc, Endian.little)
        ..setUint32(4, f.size, Endian.little);
      return await gunzipped(gz);
    } catch (_) {}
  }
  return _asBytes(f.content);
}

/// [archive] as a ZIP, its entries packed a few at a time.
Future<Uint8List> packedArchive(Archive archive) async {
  final out = OutputStream();
  final zip = ZipEncoder()..startEncode(out);
  final files = archive.files;
  for (var i = 0; i < files.length; i += 6) {
    final some = files.sublist(i, i + 6 < files.length ? i + 6 : files.length);
    for (final f in await Future.wait([
      for (final f in some)
        packedEntry(f.name, _asBytes(f.content), compress: f.compress),
    ])) {
      zip.addFile(f);
    }
  }
  zip.endEncode();
  return Uint8List.fromList(out.getBytes());
}

Uint8List _asBytes(dynamic content) =>
    content is Uint8List ? content : Uint8List.fromList(content as List<int>);
