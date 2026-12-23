// A 4000x3000 picture on a page: the web keeps it decoded at screen size,
// while crop and copy still work on the file's pixels.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/canvas/asset_cache.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import '../scn_log.dart';
import 'scn_support.dart';

const _scn = 'big_image';

Future<void> bigImage(ProviderContainer container) async {
  final canvas = container.read(canvasProvider.notifier);
  final library = container.read(notebookListProvider.notifier);
  NotebookEntry? entry;
  try {
    scnStep(_scn, 'ipad', extra: {'act': 'viewport', 'w': 1180, 'h': 820});
    await Future.delayed(const Duration(milliseconds: 1500));
    entry = await library.createNotebook(title: 'scn-big-image-${DateTime.now().millisecondsSinceEpoch}');
    await scnOpenOnCanvas(container, entry);
    syncNavigatorKey.currentState!
        .push(MaterialPageRoute(builder: (_) => const EditorWithReference()));
    await Future.delayed(const Duration(seconds: 3));
    // Bands of colour, so a crop shows which part it kept.
    final r = ui.PictureRecorder();
    final c = Canvas(r);
    for (var i = 0; i < 8; i++) {
      c.drawRect(Rect.fromLTWH(i * 500.0, 0, 500, 3000),
          Paint()..color = Colors.primaries[i * 2 % Colors.primaries.length]);
    }
    final pic = r.endRecording();
    final full = await pic.toImage(4000, 3000);
    final png = (await full.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    full.dispose();
    canvas.addImageElement(const Offset(40, 80), 'big.png', png, 400, 300);
    ImageElement? el;
    ui.Image? cached;
    for (var i = 0; i < 50 && cached == null; i++) {
      await Future.delayed(const Duration(milliseconds: 200));
      final s = container.read(canvasProvider)!;
      el = s.currentPage!.layers.content.whereType<ImageElement>().firstOrNull;
      if (el != null) cached = s.imageCache[el.data.assetPath];
    }
    await Future.delayed(const Duration(seconds: 1));
    scnStep(_scn, 'cached', ok: cached != null && cached.width == (kIsWeb ? AssetCache.kWebImageMaxSide : 4000), extra: {
      'w': cached?.width, 'h': cached?.height, 'png_kb': png.length ~/ 1024, 'shot': 'big_image_before'});
    final whole = await canvas.fullResolutionImage(el!.data.assetPath);
    scnStep(_scn, 'full', ok: whole?.width == 4000, extra: {'w': whole?.width});
    whole?.dispose();
    await canvas.cropImageElement(el.id, const Rect.fromLTRB(0, 0, 0.5, 1));
    await Future.delayed(const Duration(seconds: 1));
    final s = container.read(canvasProvider)!;
    final cropped = s.currentPage!.layers.content.whereType<ImageElement>().firstOrNull;
    final bytes = cropped == null ? null : s.assetBytes[cropped.data.assetPath];
    int? cw;
    if (bytes != null) {
      final codec = await ui.instantiateImageCodec(bytes);
      final f = await codec.getNextFrame();
      cw = f.image.width;
      f.image.dispose();
      codec.dispose();
    }
    scnStep(_scn, 'crop', ok: cw == 2000, extra: {'file_w': cw, 'shot': 'big_image'});
    await Future.delayed(const Duration(seconds: 1));
  } catch (e, st) {
    scnStep(_scn, 'run', ok: false, error: '$e ${st.toString().split('\n').take(2).join(' | ')}');
  }
  try {
    syncNavigatorKey.currentState?.maybePop();
    await canvas.closeNotebook();
    final ent = entry;
    if (ent != null) await library.deleteNotebook(ent);
    scnStep(_scn, 'cleanup');
  } catch (e) {
    scnStep(_scn, 'cleanup', ok: false, error: '$e');
  }
}
