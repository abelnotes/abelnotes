part of '../canvas_provider.dart';

extension CanvasSyncBookkeeping on CanvasNotifier {
  /// Repair the current `state.document` when it references fewer pages
  /// than `state.pages` holds data for.  This is the in-memory mirror of
  /// the server-side heal in `_pullFromDeltaDownload`: it catches the case
  /// where a previous buggy session wrote a stale 1-entry document.json
  /// locally, so on open the user would see only that one entry in the
  /// navigator even though dozens of page files are sitting in the local
  /// ZIP, unreachable.
  ///
  /// Reconstructs the missing PageEntries:
  ///   • chapterId is recovered from `metadata.chapters[i].pageIds` so
  ///     orphan pages keep their chapter membership instead of being
  ///     dropped into "no chapter" — that bug is what corrupted every
  ///     notebook on the server during the previous heal cycle.
  ///   • Sort key is the numeric suffix of the filename (page_001 …
  ///     page_NNN), not the `pageNumber` field, which has been observed
  ///     duplicated/corrupt and produced random navigation order.
  ///   • Marks dirty so `save()` pushes the repaired document back to
  ///     the server, breaking the corruption cycle permanently.
  void _healOrphanedPagesInState() {
    final s = _core.state;
    if (s != null) _listOrphanPages(s, s.pages);
  }

  /// The same repair for page files on disk the document does not list (the
  /// app died between writing a page and the page list). Read, listed, and
  /// left on disk; one that cannot be read stays unlisted, never deleted.
  Future<void> _healUnlistedOnDisk() async {
    final start = _core.state;
    if (start == null) return;
    final listed = {for (final p in start.document.pages) p.fileName};
    final orphans = _pagesOnDisk.where((fn) => !listed.contains(fn)).toList();
    if (orphans.isEmpty) return;
    _unlistedOnDisk.addAll(orphans);
    final prefs = await SharedPreferences.getInstance();
    // Deleted here, the server not told yet: the file is a leftover.
    final deleted = prefs.getStringList(
            CanvasNotifier._pendingPageDeletesPrefsKey(start.metadata.id)) ??
        const <String>[];
    _unlistedOnDisk.removeAll(deleted);
    for (var i = 0; i < orphans.length; i += 20) {
      final batch = [
        for (final fn in orphans.skip(i).take(20))
          if (_unlistedOnDisk.contains(fn)) fn,
      ];
      if (batch.isEmpty) continue;
      final gen = _openGeneration;
      final loaded = await _loadPagesFromStore(start.metadata.id, batch);
      final s = _core.state;
      if (_disposed || s == null || _openGeneration != gen) return;
      _listOrphanPages(s, loaded);
      _unlistedOnDisk.removeAll(loaded.keys);
    }
  }

  void _listOrphanPages(CanvasState s, Map<String, PageData> pages) {
    final docFileNames = s.document.pages.map((p) => p.fileName).toSet();
    final pageIdToChapter = CanvasNotifier._chapterByPageId(s.metadata);

    final orphans = <PageEntry>[];
    int recoveredChapter = 0;
    int unmappedChapter = 0;
    for (final entry in pages.entries) {
      if (docFileNames.contains(entry.key)) continue;
      final pid = entry.value.pageId;
      final ch = pageIdToChapter[pid];
      if (ch != null) {
        recoveredChapter++;
      } else {
        unmappedChapter++;
      }
      orphans.add(PageEntry(
        pageId: pid,
        pageNumber: entry.value.pageNumber,
        fileName: entry.key,
        lastModified: entry.value.modifiedAt,
        chapterId: ch,
      ));
    }
    if (orphans.isEmpty) return;

    print('[Canvas] HEAL (in-state): document has ${s.document.pages.length} '
        'entries, ${pages.length} pages with data — synthesising '
        '${orphans.length} PageEntries '
        '(chapter recovered: $recoveredChapter, unmapped: $unmappedChapter). '
        'Notebook marked dirty so save() pushes the repaired document.');

    // Append orphans AFTER the existing document order: the user's
    // page-manager reorder lives in `s.document.pages` and must survive
    // the heal. Sorting the whole combined list by filename was wiping a
    // local reorder every time the heal fired on open or pre-save. Sort
    // only orphans among themselves so their relative order is
    // deterministic across devices when a heal actually recovers files.
    orphans.sort(
        (a, b) => CanvasNotifier._filenameNum(a.fileName).compareTo(CanvasNotifier._filenameNum(b.fileName)));
    final combined = [...s.document.pages, ...orphans];
    for (var i = 0; i < combined.length; i++) {
      combined[i] = combined[i].copyWith(pageNumber: i + 1);
    }
    final repairedDoc = DocumentStructure(
      notebookId: s.document.notebookId,
      formatVersion: s.document.formatVersion,
      pages: combined,
    );
    _core.state = s.copyWith(
      document: repairedDoc,
      metadata: s.metadata.copyWith(pageCount: combined.length),
      isDirty: true,
    );
  }

  /// Store folder of [notebookId] and the server its baseline is for.
  Future<({String dir, String? identity})> _baselineTarget(
      String notebookId) async {
    try {
      final dir = _ref.read(fileServiceProvider).notebookStoreDir(notebookId);
      final remote = _ref.read(remoteStoreProvider);
      return (dir: dir, identity: await SyncBaselines.identityOf(remote));
    } catch (_) {
      return (dir: '', identity: null); // no store or disposed: prefs only
    }
  }

  Future<void> _forgetBaseline(String notebookId) async {
    final t = await _baselineTarget(notebookId);
    await SyncBaselines.forget(t.dir, notebookId, t.identity);
  }

  /// Restore [_sync.lastPageEtags] from disk. This MUST reflect the ETags of the
  /// page content we actually have locally — i.e. only ETags that were
  /// successfully downloaded or uploaded. Never pre-populate from live
  /// server state on open: the server may have moved while we were closed,
  /// and pre-filling with current server ETags would silently make the
  /// first pull think 'nothing changed' even though our local .abelnote is
  /// stale (the 'iPad wrote page_164 while PC was offline → PC opens but
  /// pull is no-op → local stays stale forever' bug).
  ///
  /// Also primes [_sync.remoteMetaEtag]. Both come from [SyncBaselines]:
  /// the store's shared file, else this install's prefs.
  Future<void> _initPageEtags(String notebookId) async {
    try {
      final t = await _baselineTarget(notebookId);
      final base = await SyncBaselines.read(t.dir, notebookId, t.identity);

      // Last-saved meta ETag lets the first pull skip cheaply when the
      // server hasn't moved. Kept if already in memory (same notebook).
      if (_sync.remoteMetaEtag == null && base.metaEtag != null) {
        _sync.remoteMetaEtag = base.metaEtag;
      }

      // Empty on a fresh install with no shared baseline: the first pull
      // then treats every page as potentially changed and downloads it.
      _sync.lastPageEtags = base.pageEtags;
      final sync = _ref.read(syncServiceProvider);
      if (StrokeOps.writing && sync != null && !sync.isOffline) {
        sync.offerOpsSeeds(notebookId,
            await SyncBaselines.readOpsPrints(t.dir, notebookId, t.identity));
      }
      unawaited(CrashLogger.append('[Pull] baseline: '
          '${base.pageEtags.length} page versions, '
          'meta ${base.metaEtag != null ? "known" : "unknown"}'));

      // NOTE: we intentionally do NOT seed _sync.lastPageEtags from the server's
      // current state when prefs is empty. Seeding from live server state
      // is UNSAFE: if another device (iPad) has uploaded new page content
      // but the ordered commit didn't finish (metadata.json still stale),
      // the server's page ETags are newer than what our local .abelnote
      // reflects — caching them as-is lies to the pull diff ('cached ==
      // server, nothing to download') and the iPad edits stay invisible
      // forever. Silent data loss.
      //
      // Acceptable cost: first post-upgrade open re-downloads every page
      // once. After that, the persisted cache kicks in and cross-device
      // sync works with 2 s latency. Correctness > bandwidth.

      debugPrint(
          '[Canvas] Initialized ${_sync.lastPageEtags.length} page ETags '
          '(persisted meta etag: ${_sync.remoteMetaEtag != null})');
    } catch (e) {
      debugPrint('[Canvas] Could not init page ETags: $e');
    }
  }

  /// Drives the library's out-of-space notice, which only the library's own
  /// sync used to set and nothing ever cleared.
  void _reportStorageFull(bool full) {
    try {
      final n = _ref.read(notebookListProvider.notifier).storageFull;
      if (n.value != full) n.value = full;
    } catch (_) {}
  }

  /// Keeps the library's "server not reachable" notice in step with what
  /// the editor sees.
  void _reportReachable(bool reachable) {
    try {
      final n = _ref.read(notebookListProvider.notifier).serverUnreachable;
      if (n.value == reachable) n.value = !reachable;
    } catch (_) {}
  }

  /// The notes are safe, but the next sync may repeat or miss a step. Only
  /// the type goes in the log: a parse error quotes titles.
  void _bookkeepingFailed(String what, Object e) =>
      unawaited(CrashLogger.append('[Sync] $what FAILED: ${e.runtimeType}'));

  Future<void> _loadPendingDeletes(String notebookId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final p = prefs.getStringList(CanvasNotifier._pendingPageDeletesPrefsKey(notebookId));
      final a = openNames(
          prefs.getStringList(CanvasNotifier._pendingAssetDeletesPrefsKey(notebookId)) ??
              const []);
      _sync.pendingPageDeletes
        ..clear()
        ..addAll(p ?? const []);
      _sync.pendingAssetDeletes
        ..clear()
        ..addAll(a);
      if (_sync.pendingPageDeletes.isNotEmpty ||
          _sync.pendingAssetDeletes.isNotEmpty) {
        debugPrint('[Canvas] Loaded pending deletes: '
            '${_sync.pendingPageDeletes.length} pages, '
            '${_sync.pendingAssetDeletes.length} assets');
      }
      // Pending metadata commit: a previous run may have left the server
      // half-committed (pages + document landed but metadata.json
      // upload failed). Pick up where we left off — retry every minute
      // until it lands. Other devices' meta-ETag won't advance until
      // this commits, so cross-device sync is stuck without it.
      final metaB64 =
          CanvasNotifier._opened(prefs.getString(CanvasNotifier._pendingMetaCommitPrefsKey(notebookId)));
      if (metaB64 != null && metaB64.isNotEmpty) {
        try {
          _sync.pendingMetaCommitBytes = base64Decode(metaB64);
          debugPrint('[Canvas] Loaded pending metadata commit: '
              '${_sync.pendingMetaCommitBytes!.length} bytes');
          _push.scheduleMetaCommitRetry();
        } catch (_) {
          await prefs.remove(CanvasNotifier._pendingMetaCommitPrefsKey(notebookId));
        }
      }
    } catch (e) {
      _bookkeepingFailed('reading pending deletes', e);
    }
  }

  Future<void> _persistPendingDeletes(String notebookId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(CanvasNotifier._pendingPageDeletesPrefsKey(notebookId),
          _sync.pendingPageDeletes.toList());
      await prefs.setStringList(CanvasNotifier._pendingAssetDeletesPrefsKey(notebookId),
          sealNames(_sync.pendingAssetDeletes));
    } catch (e) {
      _bookkeepingFailed('saving pending deletes', e);
    }
  }

  Future<void> _persistPendingMetaCommit(
      String notebookId, Uint8List? bytes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (bytes == null) {
        await prefs.remove(CanvasNotifier._pendingMetaCommitPrefsKey(notebookId));
      } else {
        await prefs.setString(CanvasNotifier._pendingMetaCommitPrefsKey(notebookId),
            LocalVault.sealText(base64Encode(bytes)));
      }
    } catch (e) {
      _bookkeepingFailed('saving the pending metadata commit', e);
    }
  }

  void _recomputeSyncStatus() {
    if (_disposed) return; // a push that finished after the editor closed
    final next = _sync.consecutiveSyncFailures > 0 ||
        _sync.pendingMetaCommitBytes != null ||
        _sync.pullUnreachable ||
        _sync.consecutiveFailedPulls >= SyncPull.failedPullsShown;
    if (next) SessionHealth.markTrouble();
    if (hasSyncFailure.value != next) hasSyncFailure.value = next;
  }

  /// Persist [_sync.lastPageEtags] to disk. Called after every pull/save cycle
  /// that updates the map so a cold restart resumes with the ETag state
  /// that matches our local .abelnote content.
  Future<void> _persistLastPageEtags(String notebookId) async {
    // The disk misses a write: versions it does not hold must not be recorded
    // as here. The write that catches up records them.
    if (_save.isBehind) return;
    final t = await _baselineTarget(notebookId);
    final sync = _ref.read(syncServiceProvider);
    await SyncBaselines.write(t.dir, notebookId, t.identity,
        pageEtags: Map.of(_sync.lastPageEtags),
        opsPrints: StrokeOps.writing && sync != null && !sync.isOffline
            ? sync.opsPrints(notebookId)
            : null);
  }

  /// Persist the current [_sync.remoteMetaEtag] so next app launch can skip the
  /// redundant first pull when nothing changed on the server.
  ///
  /// Also mirrors the ETag into the SQLite notebooks row. Without that, the
  /// library's background sync (which reads the etag from the DB) sees a
  /// stale value for any notebook that was pulled WITHOUT a save() cycle —
  /// and then re-downloads every page of every notebook on the next BgSync
  /// tick, burning Tailscale bandwidth and delaying the real sync of the
  /// notebook the user currently has open ("0 new, 109 refresh" x every
  /// notebook in the library).
  Future<void> _persistRemoteMetaEtag(String notebookId) async {
    final etag = _sync.remoteMetaEtag;
    if (etag == null || etag.isEmpty || _save.isBehind) return;
    final t = await _baselineTarget(notebookId);
    await SyncBaselines.write(t.dir, notebookId, t.identity, metaEtag: etag);
    // Mirror into the DB so BgSync's ETag comparison sees the current value.
    try {
      final fileService = _ref.read(fileServiceProvider);
      final doc = _core.state?.document;
      if (doc == null || _sync.allPagesSent(doc)) {
        await fileService.markNotebookSynced(notebookId, etag);
      }
    } catch (e) {
      debugPrint('[Canvas] Could not mirror meta ETag to DB: $e');
    }
  }

  /// Drain every in-flight pull / pulled-save / remote-save so the .abelnote +
  /// SQLite metadata are up to date on disk.  Keeps `state` alive so the UI
  /// doesn't flash the "Nessun notebook aperto" fallback while the caller is
  /// still animating a pop.
  ///
  /// **Call this BEFORE `Navigator.pop()`** if the caller relies on reloading
  /// library metadata after the pop — otherwise the library's `.then()` fires
  /// as soon as the pop begins and reads a stale SQLite row (the bug where a
  /// notebook syncs 31 pages on open but the library card stays at "1 pagina"
  /// after exit because the pulled-save hadn't reached SQLite yet).
  /// With [compact], pages with at least [compactFrom] stroke chunks are
  /// written whole first, so releases that read only snapshots see every
  /// stroke (closing: every page with chunks; going to the background: busy ones).
  Future<void> flushPendingWork(
      {bool compact = false,
      int compactFrom = 1,
      bool abandonPull = false}) async {
    _thumbnails.flush();
    _sync.pullLoopOn = false;
    _sync.pullTimer?.cancel();
    _sync.pullTimer = null;
    if (abandonPull) _sync.pullAbandoned = true;
    _saveLastPosition();

    final pendingPull = _sync.pendingPullFuture;
    if (pendingPull != null) {
      try {
        await pendingPull;
      } catch (_) {}
    }
    _sync.pendingPullFuture = null;

    final pendingSave = _sync.pendingPulledLocalSave;
    if (pendingSave != null) {
      try {
        await pendingSave;
      } catch (_) {}
    }
    _sync.pendingPulledLocalSave = null;

    if (compact &&
        StrokeOps.writing &&
        !_save.discardRequested &&
        _core.state != null) {
      // An upload still running may add a chunk: count after it.
      final inFlight = _sync.pendingRemoteSave;
      if (inFlight != null) {
        try {
          await inFlight;
        } catch (_) {}
      }
      final withChunks = [
        for (final e in _sync.lastPageEtags.entries)
          if (splitPageVersion(e.value).chunks.length >= compactFrom) e.key,
      ];
      if (withChunks.isNotEmpty && _core.state != null) {
        _sync.compactNext.addAll(withChunks);
        _core.state = _core.state!.copyWith(isDirty: true);
      }
    }

    // Edits since the last autosave go up as well, not only to disk:
    // leaving no longer waits for a "save before leaving?" answer.
    if (!_save.discardRequested && (_core.state?.isDirty ?? false)) {
      try {
        await save();
      } catch (_) {}
    }

    // Await any in-flight remote sync (launched fire-and-forget by save())
    // — without this, exiting during an upload can leave a half-committed
    // delta folder on the server (pages written, metadata.json stale),
    // which another device will then see as a conflict.
    final pendingRemoteSave = _sync.pendingRemoteSave;
    if (pendingRemoteSave != null) {
      try {
        await pendingRemoteSave;
      } catch (_) {}
    }
    _sync.pendingRemoteSave = null;

    // Await in-flight local ZIP rebuild (from save()'s background task).
    // Otherwise exit-after-stroke can leave the .abelnote without the very
    // last stroke, and a cold reopen would show pre-stroke content until
    // the next pull brings it back from the server.
    await _save.awaitPendingWrite();

    // Last word to the disk: whatever the state holds and the store lacks,
    // then every queued local write.
    if (!_save.discardRequested && _core.state != null) {
      try {
        await _save.persistLocal();
      } catch (_) {}
    }
    await _save.awaitWriteQueue();
  }

  /// Pages whose last known server version has stroke chunks.
  List<String> _pagesWithChunks() => [
        for (final e in _sync.lastPageEtags.entries)
          if (splitPageVersion(e.value).chunks.isNotEmpty) e.key,
      ];

  /// After a pull: the readers gate closed while chunks are live, so the
  /// next save writes those pages whole.
  void compactIfGateClosed() {
    final s = _core.state;
    if (s == null || _disposed || !StrokeOps.writing) return;
    final sync = _ref.read(syncServiceProvider);
    if (sync == null || sync.chunkWritesOpen(s.metadata.id) != false) return;
    final docFns = s.document.pages.map((e) => e.fileName).toSet();
    final pages = <String>[];
    for (final fn in _pagesWithChunks()) {
      if (s.pages.containsKey(fn)) {
        pages.add(fn);
        continue;
      }
      // Page residency: a page kept on disk is compacted too — the save
      // loads it from the store and writes it whole. It must still be in
      // the document: a stale etag for a deleted page must not resurrect.
      if (CanvasNotifier.pageResidency && _pagesOnDisk.contains(fn) && docFns.contains(fn)) {
        pages.add(fn);
      }
    }
    if (pages.isEmpty || _sync.compactNext.containsAll(pages)) return;
    _sync.compactNext.addAll(pages);
    if (!s.isDirty) _core.state = s.copyWith(isDirty: true);
    unawaited(save().catchError((Object e) {
      debugPrint('[Canvas] compaction save failed: $e');
    }));
  }

  Future<void> closeNotebook() async {
    // Snapshot the generation: if another openNotebook() fires while we're
    // draining, the new open bumps [_openGeneration], and the teardown
    // below is skipped — otherwise we'd null out the freshly-populated
    // state and the canvas would be stuck on "Nessun notebook aperto".
    final myGen = _openGeneration;

    // Drain first so pulled pages + metadata actually land on disk before
    // the notifier tears down (the "ci rientro ed è scomparso tutto" bug).
    final closingId = _core.state?.metadata.id;
    await flushPendingWork(compact: true, abandonPull: true);
    // A day of edits gets one restorable copy.
    if (closingId != null && !_save.discardRequested && !_preview) {
      unawaited(_ref
          .read(fileServiceProvider)
          .snapshotIfDue(closingId, every: const Duration(hours: 24)));
    }

    if (_openGeneration != myGen) {
      // A newer open superseded us — the new generation owns `state` now.
      // Do not touch disposal flags or null the state.
      return;
    }

    // Only now tear down — everything that needed state has finished.
    // Dispose GPU textures BEFORE nulling state; otherwise the ui.Image
    // references get dropped without image.dispose() being called, which
    // on Linux leaks GPU handles until the renderer shuts down and
    // segfaults at exit.
    releaseImageCache();
    // Drop the static picture cache so the closed notebook's PageData
    // refs + ~5-10 MB of Skia picture buffers don't linger as zombie
    // memory across notebook switches.
    CanvasRenderEngine.disposeStaticCache();
    _disposed = true;
    _bulkOperationInProgress = false;
    _eraser.discard();
    _sync.isPulling = false;
    _sync.pullDeferred = false;
    _sync.batchDone = 0;
    _sync.batchTotal = 0;
    isPullingFromRemote.value = false;
    _sync.pendingMetaCommitTimer?.cancel();
    _sync.pendingMetaCommitTimer = null;
    _sync.remoteRetryTimer?.cancel();
    _sync.remoteRetryTimer = null;
    remoteSaveInFlight.value = false;
    _sync.forceReleaseLock();
    _sync.dirtyAssetKeys.clear();
    _sync.lastSyncedPages = {};
    _pagesOnDisk.clear();
    _unlistedOnDisk.clear();
    _storeRevision.clear();
    _diskThumbs?.clear();
    _findStubsSnapshot = null;
    _findStubs.clear();
    _diskAssetRefs.clear();
    _sync.healOnDiskPages.clear();
    _sync.neverSentPages.clear();
    _residency = PageResidency();
    _residencyOrderDoc = null;
    _save.closed();
    _preview = false;
    _endLoadingSnapshot();
    _sync.lastSyncedDocument = null;
    _sync.lastSyncedMetadata = null;
    _sync.ghostEntryStrikes.clear();
    _sync.consecutiveInconsistentPulls = 0;
    _sync.consecutiveInconsistentSince = null;
    _sync.preSaveGuardAborts = 0;
    _sync.preSaveGuardSince = null;
    _assets.resetOnClose();
    _assetsByLength.clear();
    _assetIndexBuilt = false;
    _pageJsonCache.clear();
    // Keep _sync.remoteMetaEtag, _sync.lastPageEtags across
    // close/open to avoid re-pulling all pages on re-enter.
    _core.state = null;
  }

  Future<void> _saveLastPosition() async {
    if (_core.state == null || _preview) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final nbId = _core.state!.metadata.id;
      await prefs.setInt('last_page_$nbId', _core.state!.currentPageIndex);
      if (_core.state!.activeChapterId != null) {
        await prefs.setString('last_chapter_$nbId', _core.state!.activeChapterId!);
      } else {
        await prefs.remove('last_chapter_$nbId');
      }
    } catch (_) {
      // Non-critical — silently ignore
    }
  }
}
