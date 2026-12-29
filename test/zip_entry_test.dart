import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/platform/zip_entry.dart';

void main() {
  final rnd = Random(4);
  final text = utf8.encode([for (var i = 0; i < 40000; i++) '{"x":${rnd.nextInt(900)}}'].join(','));
  final noise = Uint8List.fromList([for (var i = 0; i < 300000; i++) rnd.nextInt(256)]);
  final contents = <String, (Uint8List, bool)>{
    'pages/a.json': (text, true),
    'pages/tiny.json': (utf8.encode('{}'), true),
    'pages/empty.json': (Uint8List(0), true),
    'assets/noise.png': (noise, false),
    'assets/small.png': (Uint8List.fromList([1, 2, 3]), false),
    'assets/èß.bin': (noise, true),
  };

  Future<Uint8List> packed() async {
    final out = OutputStream();
    final zip = ZipEncoder()..startEncode(out);
    for (final MapEntry(key: name, value: (bytes, compress)) in contents.entries) {
      zip.addFile(await packedEntry(name, bytes, compress: compress));
    }
    zip.endEncode();
    return Uint8List.fromList(out.getBytes());
  }

  test('archive reads what packedEntry made, checksums included', () async {
    final zip = ZipDecoder().decodeBytes(await packed(), verify: true);
    expect(zip.files.map((f) => f.name), contents.keys);
    for (final f in zip.files) {
      final (bytes, compress) = contents[f.name]!;
      expect(f.size, bytes.length);
      expect(f.compress, compress, reason: f.name);
      expect(f.content, bytes, reason: f.name);
    }
    expect((await packed()).length, lessThan(noise.length * 2 + text.length ~/ 2));
  });

  test('unpackedEntry reads its own entries and those archive made', () async {
    final old = Archive();
    for (final MapEntry(key: name, value: (bytes, compress)) in contents.entries) {
      old.addFile(ArchiveFile(name, bytes.length, bytes)..compress = compress);
    }
    for (final zip in [await packed(), ZipEncoder().encode(old)!]) {
      for (final f in ZipDecoder().decodeBytes(zip).files) {
        expect(await unpackedEntry(f), contents[f.name]!.$1, reason: f.name);
      }
    }
  });
}
