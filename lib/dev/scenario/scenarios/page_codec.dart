// Page bytes in the real build: both forms read back alike, damage is seen as
// damage, and what each form costs. On the web this is dart2js, where ints
// are doubles and a release build checks no index.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';

const _scn = 'page_codec';

PageData _dense(int strokes) {
  final r = Random(3);
  return PageData(
    pageId: 'p',
    pageNumber: 1,
    width: 595,
    height: 842,
    layers: RenderingLayers(content: [
      for (var s = 0; s < strokes; s++)
        ContentElement.stroke(
          id: 'stroke-$s',
          zIndex: s,
          data: StrokeData(points: [
            for (var i = 0; i < 40; i++)
              StrokePoint(
                x: (s % 30) * 18 + i * .3 + r.nextDouble(),
                y: (s ~/ 30) * 14 + 8 * sin(i * .3) + r.nextDouble(),
                pressure: .3 + r.nextDouble() * .5,
                timestamp: 1781849370321 + s * 900 + i * 7,
              ),
          ]),
        ),
    ]),
  );
}

/// The least any reader must do: every number out of the bytes, one object
/// per point, and the browser's own parser on the rest.
int _floorRead(Uint8List b, int strokes) {
  var pos = 5, len = 0, scale = 1;
  while (true) {
    final x = b[pos++];
    len += (x % 0x80) * scale;
    if (x < 0x80) break;
    scale *= 0x80;
  }
  final parsed = jsonDecode(utf8.decode(Uint8List.sublistView(b, pos, pos + len))) as Map;
  var sum = parsed.length;
  for (pos += len; pos < b.length; pos++) {
    if (b[pos] < 0x80) sum++;
  }
  final points = [
    for (var i = 0; i < strokes * 40; i++) StrokePoint(x: i / 1000, y: i / 1000, timestamp: i),
  ];
  return sum + points.length;
}

/// The fastest of [runs]: other work on the machine only ever adds.
int _best(int runs, void Function() f) {
  final t = <int>[];
  for (var i = 0; i < runs; i++) {
    final sw = Stopwatch()..start();
    f();
    t.add(sw.elapsedMicroseconds);
  }
  return t.reduce(min);
}

Future<void> pageCodec(ProviderContainer container) async {
  for (final n in [300, 3000]) {
    final page = _dense(n);
    final json = compactPageBytes(page);
    final bin = binaryPageBytes(page)!;
    PageData? a, b;
    _best(3, () => decodePageBytes(json));
    _best(3, () => decodePageBytes(bin));
    final fromJson = _best(15, () => a = decodePageBytes(json));
    final fromBin = _best(15, () => b = decodePageBytes(bin));
    final floorRead = _best(15, () => _floorRead(bin, n));
    final floorWrite = _best(15, () => Uint8List.fromList(bin));
    final fresh = [for (var i = 0; i < 12; i++) decodePageBytes(bin)];
    var i = 0;
    final toJson = _best(6, () => compactPageBytes(fresh[i++]));
    final toBin = _best(6, () => binaryPageBytes(fresh[i++]));
    scnStep(_scn, 'cost_$n', ok: a == b && utf8.decode(json) == compactPageJson(b!), extra: {
      'json_kb': json.length ~/ 1024,
      'bin_kb': bin.length ~/ 1024,
      'read_json_us': fromJson,
      'read_bin_us': fromBin,
      'write_json_us': toJson,
      'write_bin_us': toBin,
      'floor_read_us': floorRead,
      'floor_write_us': floorWrite,
      'write_again_us': _best(5, () => binaryPageBytes(b!)),
    });
  }
  final bin = binaryPageBytes(_dense(20))!;
  final missed = <int>[];
  for (var cut = 5; cut < bin.length; cut++) {
    try {
      decodePageBytes(Uint8List.sublistView(bin, 0, cut));
      missed.add(cut);
    } on FormatException {
      // seen as damage
    } catch (_) {
      missed.add(-cut);
    }
  }
  scnStep(_scn, 'cut_short', ok: missed.isEmpty, extra: {'of': bin.length, 'missed': missed.take(8).toList()});
}
