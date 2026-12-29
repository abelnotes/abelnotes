// ═══════════════════════════════════════════════════════════════
//  disk_page_thumbs.dart
//
//  Small rendered images of pages kept on disk (page residency), for the
//  Pages grid and the page strip. LRU-capped; never holds PageData.
// ═══════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'package:abelnotes/shared/models/notebook_format.dart';

class _ThumbEntry {
  _ThumbEntry(this.image, this.widthPx, this.paper, this.pageWidth);
  final ui.Image image;
  final int widthPx;
  final BackgroundLayer paper;
  final double pageWidth;
}

/// Small rendered images of pages kept on disk (page residency), for the
/// Pages grid and the page strip. LRU-capped; never holds PageData.
///
/// Tiles call [request] for a page they cannot draw live; requests made in
/// the same frame are batched (at most 8 names per [load] call, one batch at
/// a time), deduped per file name, rendered through [render] into a
/// [ui.Image] and kept in an LRU of at most [capacity] entries. A request
/// for a wider image than one already cached re-renders it. [version] bumps
/// when images arrive (or are dropped) so tiles rebuild. Nothing here ever
/// merges a PageData into the editor's state.
class DiskPageThumbs {
  DiskPageThumbs({
    required this.load,
    required this.render,
    this.capacity = 200,
  });

  /// Loads the named pages from the store (the notifier's store loader).
  final Future<Map<String, PageData>> Function(List<String> fileNames) load;

  /// Paints [page] into an image [widthPx] device pixels wide; null when
  /// the page cannot be shown.
  final Future<ui.Image?> Function(PageData page, int widthPx) render;

  /// Most images kept; beyond that the least recently used ones go.
  final int capacity;

  /// Names loaded per [load] call.
  static const int batchSize = 8;

  /// Bumps when images arrive, are forgotten or the cache is cleared.
  final ValueNotifier<int> version = ValueNotifier(0);

  // fileName -> image. Insertion order is the LRU order: least recently
  // used first, most recently used last (imageFor touches an entry).
  final LinkedHashMap<String, _ThumbEntry> _cache = LinkedHashMap();

  // Requested but not loaded yet (deduped), with the width asked for.
  final Set<String> _queued = <String>{};
  final Map<String, int> _widths = <String, int>{};

  // Pages that could not be read or drawn, and how often: asked again a few
  // times, as no tile would.
  final Map<String, int> _failures = <String, int>{};
  Timer? _retry;
  static const int _maxFailures = 4;

  // True while a batch is loading/rendering: requests queue behind it.
  bool _processing = false;

  // True after [dispose]: request/forget/clear do nothing, a drain in
  // flight stops after its current await and [version] is never bumped.
  bool _disposed = false;

  /// The cached image for [fileName], marking it recently used; null when
  /// none is ready.
  ui.Image? imageFor(String fileName) {
    final entry = _cache[fileName];
    if (entry == null) return null;
    _touch(fileName);
    return entry.image;
  }

  /// The paper of a page with an image: a thumbnail shows its ruling coarser.
  ({BackgroundLayer paper, double pageWidth})? paperFor(String fileName) =>
      switch (_cache[fileName]) {
        final e? => (paper: e.paper, pageWidth: e.pageWidth),
        null => null,
      };

  /// Asks for [fileName] rendered [widthPx] device pixels wide. Queued and
  /// batched; a request already queued or already cached at that width (or
  /// wider) does nothing.
  void request(String fileName, int widthPx) {
    if (_disposed || widthPx <= 0) return;
    final cached = _cache[fileName];
    if (cached != null) {
      _touch(fileName);
      if (cached.widthPx >= widthPx) return;
    }
    if ((_failures[fileName] ?? 0) >= _maxFailures) return;
    // Asked again: on screen again.
    if (_queued.remove(fileName)) _queued.add(fileName);
    final pending = _widths[fileName];
    if (pending != null && pending >= widthPx) return;
    _widths[fileName] = widthPx;
    if (_queued.add(fileName)) _maybeProcess();
  }

  /// Drops [fileName]'s image (page changed, loaded into memory, deleted)
  /// and any queued request for it.
  void forget(String fileName) {
    if (_disposed) return;
    _queued.remove(fileName);
    _failures.remove(fileName);
    final asked = _widths.remove(fileName) != null;
    final entry = _cache.remove(fileName);
    entry?.image.dispose();
    // A tile still waiting asks again: nobody else would.
    if (entry != null || asked) version.value++;
  }

  /// Disposes every image and empties the queue (notebook close/open).
  void clear() {
    if (_disposed) return;
    _forgetRequests();
    for (final entry in _cache.values) {
      entry.image.dispose();
    }
    _cache.clear();
    version.value++;
  }

  /// Disposes every image and [version] (provider teardown). After it,
  /// [request], [forget] and [clear] do nothing, a [_drain] in flight stops
  /// after its current await (disposing any image it rendered instead of
  /// storing it), and [version] is never bumped again.
  void dispose() {
    _disposed = true;
    _forgetRequests();
    for (final entry in _cache.values) {
      entry.image.dispose();
    }
    _cache.clear();
    version.dispose();
  }

  void _forgetRequests() {
    _queued.clear();
    _widths.clear();
    _failures.clear();
    _retry?.cancel();
    _retry = null;
  }

  void _touch(String fileName) {
    final entry = _cache.remove(fileName);
    if (entry != null) _cache[fileName] = entry;
  }

  void _maybeProcess() {
    if (_processing || _queued.isEmpty) return;
    _processing = true;
    // Deferred so every request made in the same frame lands in the queue
    // before the first batch is taken.
    scheduleMicrotask(() {
      if (_queued.isEmpty) {
        _processing = false;
      } else {
        unawaited(_drain());
      }
    });
  }

  /// Loads and renders queued names batch by batch, one batch at a time.
  Future<void> _drain() async {
    try {
      while (_queued.isNotEmpty) {
        // The last asked for are the ones on screen now.
        final batch =
            _queued.skip(math.max(0, _queued.length - batchSize)).toList();
        _queued.removeAll(batch);
        Map<String, PageData> loaded;
        try {
          loaded = await load(batch);
        } catch (_) {
          loaded = const {};
        }
        // Dispose during the load: stop, render nothing, bump nothing.
        if (_disposed) return;
        final spent = Stopwatch()..start();
        var arrived = false;
        for (final fileName in batch) {
          // A forget while loading (the page entered memory) cancelled it.
          final widthPx = _widths[fileName];
          if (widthPx == null) continue;
          final page = loaded[fileName];
          ui.Image? image;
          try {
            if (page != null) image = await render(page, widthPx);
          } catch (_) {
            // Counted as a failure below.
          }
          if (page == null || image == null) {
            if (!_disposed && _widths.remove(fileName) != null) _failed(fileName, widthPx);
            continue;
          }
          // Dispose during the render: drop the image, store nothing.
          if (_disposed) {
            image.dispose();
            return;
          }
          // Forgotten while it was drawn: this is the page as it was.
          if (_widths[fileName] == null) {
            image.dispose();
            continue;
          }
          if (_widths[fileName] == widthPx) _widths.remove(fileName);
          _failures.remove(fileName);
          _store(fileName, image, widthPx, page);
          arrived = true;
          // One frame has no room for a whole batch.
          if (spent.elapsedMilliseconds >= 6) {
            arrived = false;
            version.value++;
            await Future<void>.delayed(const Duration(milliseconds: 8));
            if (_disposed) return;
            spent.reset();
          }
        }
        if (arrived) version.value++;
      }
    } finally {
      _processing = false;
    }
  }

  void _failed(String fileName, int widthPx) {
    final n = _failures[fileName] = (_failures[fileName] ?? 0) + 1;
    if (n >= _maxFailures) return;
    _retry ??= Timer(Duration(milliseconds: 250 << n), () {
      _retry = null;
      // The tiles still on screen ask again.
      version.value++;
    });
  }

  void _store(String fileName, ui.Image image, int widthPx, PageData page) {
    _cache.remove(fileName)?.image.dispose();
    _cache[fileName] = _ThumbEntry(
        image, widthPx, page.layers.background, page.width);
    while (_cache.length > capacity) {
      final oldest = _cache.entries.first;
      _cache.remove(oldest.key);
      oldest.value.image.dispose();
    }
  }
}
