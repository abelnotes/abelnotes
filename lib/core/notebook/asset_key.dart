import 'dart:convert';

import 'package:uuid/uuid.dart';

/// Bytes of a file's own name kept in its asset key. Longer ones would not
/// fit once encrypted (lib/core/e2e/e2e_names.dart).
const maxAssetNameBytes = 120;

/// The key a new picture or PDF page is stored under: a fresh id and
/// [fileName], cut in the middle when long so the extension stays.
String newAssetKey(String fileName) =>
    '${const Uuid().v4()}_${shortAssetName(fileName)}';

String shortAssetName(String fileName) {
  if (utf8.encode(fileName).length <= maxAssetNameBytes) return fileName;
  final chars = fileName.runes.toList();
  final tail = chars.sublist(chars.length - 20);
  var room = maxAssetNameBytes -
      utf8.encode(String.fromCharCodes(tail)).length;
  final head = <int>[];
  for (final c in chars) {
    room -= utf8.encode(String.fromCharCode(c)).length;
    if (room < 0) break;
    head.add(c);
  }
  return String.fromCharCodes([...head, ...tail]);
}
