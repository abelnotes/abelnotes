import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List> _through(Uint8List data, JSObject stream) async {
  final pair = stream as web.ReadableWritablePair;
  final out = web.Blob([data.toJS].toJS).stream().pipeThrough(pair);
  final buffer = await web.Response(out).arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}

Future<Uint8List> deflate(Uint8List data) =>
    _through(data, web.CompressionStream('deflate'));

/// Throws [FormatException] for anything that is not a whole zlib stream.
Future<Uint8List> inflate(Uint8List data) async {
  try {
    return await _through(data, web.DecompressionStream('deflate'));
  } catch (e) {
    throw FormatException('bad zlib stream: $e');
  }
}

/// [data] as one gzip member.
Future<Uint8List> gzipped(Uint8List data) =>
    _through(data, web.CompressionStream('gzip'));

/// Throws unless [data] is one whole gzip member with the right checksum.
Future<Uint8List> gunzipped(Uint8List data) =>
    _through(data, web.DecompressionStream('gzip'));
