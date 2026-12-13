// Photo to ink on the web with the ink net as WebAssembly (engine worker), the
// app's own path (ink_net_web.dart), with the print classifier. Built and run by tool/web_photo_ink_bench.sh
// on pictures given at run time; prints "PHOTO_INK_BENCH {...}": per picture
// the strokes (as the native bench writes them, to compare) and the laps.
import 'dart:convert';
import 'dart:js_interop';

import 'package:abelnotes/features/canvas/data/photo_ink/ink_net.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:image/image.dart' as img;
import 'package:web/web.dart' as web;

Future<web.Response> _fetch(String url) => web.window.fetch(url.toJS).toDart;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final report = <String, Object?>{};
  try {
    final d = await rootBundle.load('assets/models/photo_ink.abnn');
    final model = d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
    final dp = await rootBundle.load('assets/models/photo_print.abnn');
    final printModel = dp.buffer.asUint8List(dp.offsetInBytes, dp.lengthInBytes);
    final ds = await rootBundle.load('assets/models/photo_sheet.abnn');
    final sheetModel = ds.buffer.asUint8List(ds.offsetInBytes, ds.lengthInBytes);
    final names = (jsonDecode((await (await _fetch('bench/index.json')).text().toDart).toDart) as List).cast<String>();
    final out = <String, Object?>{};
    for (final n in names) {
      final bytes = (await (await _fetch('bench/$n')).arrayBuffer().toDart).toDart.asUint8List();
      final im = img.decodeImage(bytes)!.convert(numChannels: 4);
      photoInkLaps = {};
      final watch = Stopwatch()..start();
      final (ink, how) = await tracePhotoInk(im.getBytes(order: img.ChannelOrder.rgba), im.width, im.height, model, printModel, sheetModel);
      final m = ink.toSource;
      List<double> toSrc(List<double> p) => [
            for (var i = 0; i + 1 < p.length; i += 2)
              for (final v in () {
                final z = m[6] * p[i] + m[7] * p[i + 1] + m[8];
                return [(m[0] * p[i] + m[1] * p[i + 1] + m[2]) / z, (m[3] * p[i] + m[4] * p[i + 1] + m[5]) / z];
              }())
                (v * 10).round() / 10
          ];
      out[n] = {
        'how': how,
        'ms': watch.elapsedMilliseconds,
        'laps': photoInkLaps,
        'rectified': ink.rectified,
        'strokes': [
          for (final s in ink.strokes) {'p': toSrc(s.points), 'w': s.width, 'c': s.color, 'hl': s.highlighter}
        ],
        'pictures': [
          for (final p in ink.pictures)
            {'rect': [p.x, p.y, p.w, p.h], 'w': p.pw, 'h': p.ph, 'alpha': [for (var i = 3; i < p.rgba.length; i += 4) p.rgba[i]].fold<int>(0, (a, b) => a + b)}
        ],
      };
    }
    report['pictures'] = out;
  } catch (e, st) {
    report['error'] = '$e\n$st';
  }
  web.console.log('PHOTO_INK_BENCH ${jsonEncode(report)}'.toJS);
}
