import 'dart:io';
import 'dart:typed_data';

import 'package:abelnotes/core/platform/background.dart';

Uint8List _bytes(List<int> b) => b is Uint8List ? b : Uint8List.fromList(b);

Future<Uint8List> deflate(Uint8List data) =>
    inBackground(() => _bytes(zlib.encode(data)), data.length);

/// Throws [FormatException] for anything that is not a whole zlib stream.
Future<Uint8List> inflate(Uint8List data) =>
    inBackground(() => _bytes(zlib.decode(data)), data.length * 4);
