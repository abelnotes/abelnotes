import 'dart:io';
import 'dart:typed_data';

import 'package:abelnotes/core/platform/background.dart';

Uint8List _bytes(List<int> b) => b is Uint8List ? b : Uint8List.fromList(b);

Future<Uint8List> deflate(Uint8List data) =>
    inBackground(() => _bytes(zlib.encode(data)), data.length);

/// Throws [FormatException] for anything that is not a whole zlib stream.
Future<Uint8List> inflate(Uint8List data) =>
    inBackground(() => _bytes(zlib.decode(data)), data.length * 4);

/// [data] as one gzip member.
Future<Uint8List> gzipped(Uint8List data) =>
    inBackground(() => _bytes(gzip.encode(data)), data.length);

/// Throws unless [data] is one whole gzip member with the right checksum.
Future<Uint8List> gunzipped(Uint8List data) =>
    inBackground(() => _bytes(gzip.decode(data)), data.length * 4);
