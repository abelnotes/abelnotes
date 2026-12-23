import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:abelnotes/core/providers/canvas/asset_cache.dart';
import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/disk_pages.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

/// Assets no page uses any more: dropped here and queued for deletion on the
/// server.
class OrphanAssets {
  OrphanAssets(this._core, this._sync, this._assets, this._disk);

  final CanvasCore _core;
  final SyncSession _sync;
  final AssetCache _assets;
  final DiskPages _disk;

  /// The read of missing asset refs in flight; at most one runs.
  Future<void>? _scan;

  /// Returns the set of asset keys referenced by ANY page in the document,
  /// or null when page residency is on and some page the document lists is
  /// neither in [pages] nor in [DiskPages.assetRefs]: the refs of that page are
  /// unknown, so its assets would look orphaned and nothing may be deleted
  /// on this answer (the caller fills the gap and asks again).
  /// Used to detect orphan entries in `assetBytes`/`imageCache` left behind
  /// after the pages that referenced them were deleted (e.g. when the user
  /// re-imports a PDF after dropping the prior pages — the new pages get
  /// fresh asset IDs and the old bytes would otherwise sit in storage and
  /// keep showing up in corrupt-asset logs forever).
  /// Flag off: never null — pages missing from memory are skipped exactly
  /// as before residency.
  Set<String>? referencedIds(
      DocumentStructure doc, Map<String, PageData> pages) {
    final refs = <String>{};
    for (final entry in doc.pages) {
      final page = pages[entry.fileName];
      if (page != null) {
        refs.addAll(DiskPages.assetRefsOf(page));
        continue;
      }
      if (!DiskPages.enabled) continue;
      final cached = _disk.assetRefs(entry.fileName);
      if (cached == null) return null;
      refs.addAll(cached);
    }
    return refs;
  }

  /// Removes asset entries no longer referenced by any page from
  /// `state.assetBytes`, `state.imageCache`, and the local corrupt-id set.
  /// Stages orphan IDs into [_sync.pendingAssetDeletes] so the next save —
  /// even if this one's remote upload throws — will retry the server-side
  /// delete. Symbol assets (assetPath prefixed with `symbol_`) are kept as
  /// they live in `imageCache` only and are never stored in `assetBytes`
  /// to begin with — the difference here naturally excludes them.
  void prune() {
    final s = _core.state;
    if (s == null) return;
    final referenced = referencedIds(s.document, s.pages);
    // Page residency: null refs mean some page on disk has no cached asset
    // refs. Fill them from the store (at most one scan in flight) and prune
    // again when it lands; until then nothing is deleted. Flag off never
    // yields null, so this branch is residency-only.
    if (referenced == null) {
      if (_scan != null || _core.isDisposed) return;
      final id = s.metadata.id;
      final gen = _core.openGeneration;
      _scan = () async {
        final ok = await _disk.ensureAssetRefs();
        _scan = null;
        if (!ok) return;
        final st = _core.state;
        if (st == null || _core.isDisposed) return;
        if (st.metadata.id != id || _core.openGeneration != gen) return;
        prune();
      }();
      return;
    }
    final orphans = <String>[];
    for (final key in s.assetBytes.keys) {
      if (!referenced.contains(key)) orphans.add(key);
    }
    // Also catch imageCache entries with no assetBytes backing AND no page
    // reference — these come from symbol elements that get deleted; we
    // don't return them as server deletes (no server-side asset file
    // exists for symbols), just dispose locally.
    final cacheOnlyOrphans = <String>[];
    for (final key in s.imageCache.keys) {
      if (!referenced.contains(key) && !s.assetBytes.containsKey(key)) {
        cacheOnlyOrphans.add(key);
      }
    }
    if (orphans.isEmpty && cacheOnlyOrphans.isEmpty) return;

    final newAssets = Map<String, Uint8List>.from(s.assetBytes);
    final newCache = Map<String, ui.Image>.from(s.imageCache);
    for (final id in orphans) {
      newAssets.remove(id);
      newCache.remove(id)?.dispose();
      _assets.forgetOrphan(id);
      _sync.dirtyAssetKeys.remove(id);
    }
    for (final id in cacheOnlyOrphans) {
      newCache.remove(id)?.dispose();
      _assets.forgetCacheOnlyOrphan(id);
    }
    _core.state = s.copyWith(
      assetBytes: newAssets,
      imageCache: newCache,
    );
    _assets.imageCacheVersion.value++;
    // Stage server-side deletes for orphans we're CONFIDENT exist on the
    // server (we successfully uploaded them at least once in this session
    // or pulled them from remote). Local-only orphans (created but never
    // synced) skip the queue — issuing a DELETE for an asset the server
    // never had can race a concurrent upload from another device that
    // happens to use the same id, or just spin in a 404 retry.
    final serverConfirmed =
        orphans.where(_sync.uploadedAssetKeys.contains).toList();
    _sync.pendingAssetDeletes.addAll(serverConfirmed);
    // Drop the no-longer-tracked orphan ids from the uploaded set so it
    // doesn't grow unbounded over a long session.
    for (final id in orphans) {
      _sync.uploadedAssetKeys.remove(id);
    }
    print('[Canvas] Pruned ${orphans.length} orphan assets '
        '(${serverConfirmed.length} queued for server delete, '
        '${cacheOnlyOrphans.length} cache-only) — freeing storage');
  }
}
