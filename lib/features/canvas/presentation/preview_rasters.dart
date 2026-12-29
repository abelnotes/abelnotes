import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Page previews as bitmaps, each made once: the pages panel everywhere, the
/// pages grid on the web.
///
/// CanvasKit replays a vector picture by re-stroking every path, so a grid
/// of page previews redrew all their ink on every frame of a scroll or of the
/// sheet sliding in. A bitmap is one blit. Bitmaps are made a few at a time
/// between frames: not during the sheet's slide-in, so
/// that keeps its frames and the previews fill in right after.
class PreviewRasters {
  PreviewRasters._();
  static final PreviewRasters instance = PreviewRasters._();

  /// Bumped when bitmaps were made; previews rebuild to pick them up.
  final ValueNotifier<int> version = ValueNotifier<int>(0);

  // Insertion order = recency (lookups move a key to the end).
  final LinkedHashMap<PreviewKey, ui.Image> _images = LinkedHashMap();
  final LinkedHashMap<PreviewKey, ui.Image Function()> _queue = LinkedHashMap();
  final Set<PreviewKey> _failed = {};
  bool _running = false;

  // At least two screens of previews, more when they are small. Dropped bitmaps are not disposed: a
  // preview still on screen may hold one; CanvasKit frees it once unused.
  static const int _min = 48, _maxPixels = 12000000;
  int _pixels = 0;

  ui.Image? lookup(PreviewKey key) {
    final img = _images.remove(key);
    if (img != null) _images[key] = img;
    return img;
  }

  /// True when [key] could not be made: draw it as a vector instead.
  bool failed(PreviewKey key) => _failed.contains(key);

  void request(PreviewKey key, ui.Image Function() render) {
    if (_images.containsKey(key) || _failed.contains(key)) return;
    _queue[key] = render;
    if (!_running) {
      _running = true;
      _schedule();
    }
  }

  void _work() {
    final sw = Stopwatch()..start();
    var made = false;
    while (_queue.isNotEmpty) {
      final key = _queue.keys.first;
      final render = _queue.remove(key)!;
      try {
        final old = _images.remove(key);
        if (old != null) _pixels -= old.width * old.height;
        final img = _images[key] = render();
        _pixels += img.width * img.height;
        made = true;
      } catch (_) {
        _failed.add(key);
      }
      while (_images.length > _min && _pixels > _maxPixels) {
        final gone = _images.remove(_images.keys.first)!;
        _pixels -= gone.width * gone.height;
      }
      // Leave the rest to the next turn so a frame can be drawn in between.
      if (sw.elapsedMilliseconds >= 8) break;
    }
    if (made || _queue.isEmpty) version.value++;
    if (_queue.isEmpty) {
      _running = false;
    } else {
      _schedule(_patience); // waited once already
    }
  }

  /// Not while something slides in, but no longer than [_patience]: an
  /// animation that never ends (a spinner) must not leave the pages blank.
  void _schedule([int waited = 0]) {
    Timer(const Duration(milliseconds: _turn), () {
      var moving = false;
      try {
        moving = SchedulerBinding.instance.transientCallbackCount > 0;
      } catch (_) {
        // No binding (tests without one).
      }
      if (moving && waited < _patience) {
        _schedule(waited + _turn);
      } else {
        _work();
      }
    });
  }

  static const int _turn = 4, _patience = 250;
}

/// A preview bitmap of one page state at one size. Pages are compared by
/// identity (replaced, never changed in place). [images] stands for the
/// decoded images that page draws (see [imagesSignature]): another page's
/// image finishing its decode must not throw this bitmap away.
@immutable
class PreviewKey {
  const PreviewKey(this.page, this.width, this.height, this.images);
  final Object page;
  final int width;
  final int height;
  final int images;

  @override
  bool operator ==(Object other) =>
      other is PreviewKey &&
      identical(other.page, page) &&
      other.images == images &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(identityHashCode(page), images, width, height);
}

/// Identity of the decoded images behind [paths]; 0 for a page without any.
int imagesSignature(Iterable<String> paths, Map<String, Object?> cache) {
  var h = 0;
  for (final p in paths) {
    h = Object.hash(h, p, identityHashCode(cache[p]));
  }
  return h;
}
