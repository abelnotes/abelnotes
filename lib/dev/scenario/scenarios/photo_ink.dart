// Picture to strokes on a phone-size photo, the way the image menu runs it:
// the photo is fetched from the served root (scn_photo.jpg, put there by the
// runner, never in the repo), placed on a page and converted. Logs the time
// and the result; the runner watches the browser's memory meanwhile.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/canvas/data/photo_ink/photo_ink_strokes.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'photo_ink';

Future<void> photoInk(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  NotebookEntry? entry;
  try {
    final res = await http.get(Uri.base.resolve('scn_photo.jpg'));
    final bytes = res.bodyBytes;
    scnStep(_scn, 'fetch', ok: res.statusCode == 200, extra: {'kb': bytes.length ~/ 1024});
    if (res.statusCode != 200) throw StateError('no scn_photo.jpg');
    entry = await library.createNotebook(
        title: 'scn-photo-ink-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    final s0 = container.read(canvasProvider)!;
    final page = s0.currentPage!;
    canvas.addImageElement(const Offset(20, 20), 'photo.jpg', bytes,
        page.width - 40, (page.width - 40) * 0.75);
    await Future.delayed(const Duration(seconds: 2));
    final s = container.read(canvasProvider)!;
    final img = s.currentPage!.layers.content.whereType<ImageElement>().first;
    final data = s.assetBytes[img.data.assetPath]!;
    scnStep(_scn, 'placed', extra: {'shot': 'pi_placed'});
    for (var run = 1; run <= 2; run++) {
      final sw = Stopwatch()..start();
      final (result, why) = await photoInkStrokes(data, img.data);
      scnStep(_scn, 'convert$run', ok: result != null, extra: {
        'ms': sw.elapsedMilliseconds,
        'strokes': result?.strokes.length,
        'why': why,
      });
      await Future.delayed(const Duration(seconds: 2));
    }
  } catch (e) {
    scnStep(_scn, 'run', ok: false, error: '$e');
  }
  try {
    await canvas.closeNotebook();
    final ent = entry;
    if (ent != null) await library.deleteNotebook(ent);
    scnStep(_scn, 'cleanup');
  } catch (e) {
    scnStep(_scn, 'cleanup', ok: false, error: '$e');
  }
}
