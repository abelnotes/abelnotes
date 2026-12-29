import 'dart:typed_data';

import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Page JSON bytes, kept per file name while the page does not change: a save
/// that touches one page encodes one page.
class PageEncoder {
  PageEncoder(this._waitForQuietPointer);

  final Future<void> Function() _waitForQuietPointer;
  final Map<String, _CachedPage> _cache = {};

  static const int _yieldBatch = 3;

  void clear() => _cache.clear();

  /// Bytes of a page that is not the open one's current state: not kept. No
  /// wait for the pen: most of its elements were just encoded with the page.
  Future<Uint8List> encodeOnce(PageData page) async {
    await overElements(page, compactElementBytes,
        () => Future<void>.delayed(Duration.zero));
    return encodePageBytes(page);
  }

  /// Encodes every page in [pages] to JSON bytes, reusing cached encodings for
  /// pages whose [PageData] instance hasn't changed since the last save.
  ///
  /// Returns a fresh Map safe to ship to a background isolate. Stale cache
  /// entries (for pages that were deleted) are evicted.
  ///
  /// Yields to the event loop every [_yieldBatch] pages so first-save
  /// on a large notebook (e.g. 140 pages) doesn't block the UI thread for
  /// hundreds of ms on low-end hardware (Linux laptops, iPads, phones).
  /// Cache hits are free — the yield only fires during actual re-encoding.
  /// [evictMissing] must stay true only when [pages] is the FULL page
  /// map — the eviction pass treats anything not in [pages] as deleted.
  /// The dirty-only pre-encode of a save passes false.
  Future<Map<String, Uint8List>> encode(
    Map<String, PageData> pages, {
    bool evictMissing = true,
  }) async {
    final result = <String, Uint8List>{};
    final seen = <String>{};
    var encodedSinceYield = 0;
    for (final entry in pages.entries) {
      seen.add(entry.key);
      final cached = _cache[entry.key];
      if (cached != null && identical(cached.page, entry.value)) {
        result[entry.key] = cached.bytes;
        continue;
      }
      // Cache miss → a real jsonEncode is coming (10-50 ms for a dense
      // page). Hold it while the pen is down so the encode chunk never
      // steals pointer samples from a stroke in progress.
      await _waitForQuietPointer();
      final waited = Stopwatch()..start();
      await overElements(entry.value, compactElementBytes, () async {
        await Future<void>.delayed(Duration.zero);
        // One cap for the page: each wait alone may take seconds.
        if (waited.elapsedMilliseconds < 3000) await _waitForQuietPointer();
      });
      final bytes = encodePageBytes(entry.value);
      _cache[entry.key] = _CachedPage(entry.value, bytes);
      result[entry.key] = bytes;
      encodedSinceYield++;
      if (encodedSinceYield >= _yieldBatch) {
        encodedSinceYield = 0;
        await Future<void>.delayed(Duration.zero);
      }
    }
    // Evict deleted pages from the cache.
    if (evictMissing) {
      _cache.removeWhere((k, _) => !seen.contains(k));
    }
    return result;
  }
}

/// The bytes and the exact [PageData] instance they came from.
class _CachedPage {
  final PageData page;
  final Uint8List bytes;
  const _CachedPage(this.page, this.bytes);
}
