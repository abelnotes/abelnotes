/// A page's JSON as the binary page form and back: half the size of the JSON
/// once both are compressed. The rest of the app keeps seeing the JSON.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/core/platform/background.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart'
    show foldedOpsOf, withFoldedOps;
import 'package:flutter/foundation.dart' show listEquals;

/// [json] packed, or null when it would not come back byte for byte (a key
/// this version does not know, an older number form): keep the JSON then.
Future<Uint8List?> packPage(Uint8List json) =>
    inBackground(() => _pack(json), json.length);

Future<Uint8List> unpackPage(Uint8List packed) =>
    inBackground(() => _unpack(packed), packed.length * 4);

Uint8List? _pack(Uint8List json) {
  if (json.isEmpty || json[0] != 0x7B) return null;
  try {
    final bare = binaryPageBytes(decodePageBytes(json));
    if (bare == null) return null;
    final packed = withFoldedOps(bare, foldedOpsOf(json));
    return listEquals(_unpack(packed), json) ? packed : null;
  } catch (_) {
    return null;
  }
}

Uint8List _unpack(Uint8List packed) => withFoldedOps(
    utf8.encode(compactPageJson(decodePageBytes(packed))),
    foldedOpsOf(packed));
