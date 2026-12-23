part of '../canvas_provider.dart';

extension CanvasPullOps on CanvasNotifier {
  void _startPullTimer() {
    _sync.pullTimer?.cancel();
    if (_disposed) return;
    _sync.pullAbandoned = false;
    // Immediate pull on notebook open — don't wait first interval.
    // Track the future so closeNotebook can await it.
    // _disposed guard avoids scheduling a pull whose continuation could
    // race a `closeNotebook` issued seconds later on a slow link
    // (downloads keep arriving and try to mutate a torn-down state).
    _sync.pullLoopOn = true;
    _pullThenSchedule();
  }

  /// Runs a pull and arms the next tick only once it has finished, so the
  /// interval reflects how this pull went (the failure backoff counted one
  /// pull late when the next tick was armed at the start).
  void _pullThenSchedule() {
    final f = _pull.pullRemoteChanges();
    _sync.pendingPullFuture = f;
    f.then((_) {}, onError: (_) {}).whenComplete(() {
      if (!_disposed && _sync.pullLoopOn) compactIfGateClosed();
      if (!_disposed && _sync.pullLoopOn) _schedulePullTick();
    });
  }

  /// Restart the pull timer when coming back from a teardown that killed it
  /// (e.g. previous `paused` lifecycle event). No-op if a timer is already
  /// running. Called from the canvas screen on `AppLifecycleState.resumed`.
  void restartPullTimerIfNeeded() {
    if (_preview) return;
    if (_disposed) return;
    if (_core.state == null) return;
    if (_sync.pullTimer != null) return;
    debugPrint('[Canvas] Resume: restarting pull timer');
    _sync.idlePullCount = 0;
    _startPullTimer();
  }

  /// Drops a backed-off pull cadence straight back to the fast one: someone
  /// is using this device, so remote edits should show up promptly.
  void _wakePullFromIdle() {
    if (_sync.idlePullCount < SyncPull.idlePullThreshold) return;
    _sync.idlePullCount = 0;
    if (_sync.pullTimer != null) _schedulePullTick();
  }

  /// Self-rescheduling pull tick. Adds random jitter per cycle so multiple
  /// devices don't hit the server in lockstep, and skips firing while a
  /// save() is still holding the sync lock (save releases the lock only
  /// after its remote upload commits — running a pull against our own
  /// half-committed upload would show the just-saved state as a remote
  /// "conflict").
  ///
  /// Adaptive interval: starts at [AppConfig.deltaPullInterval] (2 s) for
  /// snappy convergence right after a notebook open or a real change.
  /// After [SyncPull.idlePullThreshold] consecutive noop pulls we exponentially
  /// back off up to [_idlePullMaxInterval] so an idle notebook doesn't
  /// keep PROPFIND'ing the server and parsing a 215-entry XML payload
  /// every 2 s — that was burning 100 % of one CPU core for no benefit.
  /// On any real change ([_sync.idlePullCount] reset by [_pullRemoteChanges])
  /// we drop straight back to the fast cadence.
  void _schedulePullTick() {
    if (_disposed) return;
    if (_sync.idlePullCount >= SyncPull.deepIdleThreshold)
      unawaited(SyncThrift.refresh());
    final base = _pull.pullIntervalForIdle();
    final jitterMs =
        _pullJitterRng.nextInt(AppConfig.deltaPullJitter.inMilliseconds + 1);
    // A deferred batch (web): the rest of the pages come on the next tick,
    // so pull again soon instead of waiting the idle interval.
    final next = _sync.pullDeferred &&
            (_core.state?.pendingRemoteChanges == null) &&
            (_core.state?.pendingConflicts.isEmpty ?? true)
        ? const Duration(milliseconds: 300)
        : base + Duration(milliseconds: jitterMs);
    _sync.pullTimer?.cancel();
    _sync.pullTimer = Timer(next, () {
      if (_disposed) return;
      // Skip while the user is actively dragging / zooming. The pull's
      // network HEAD response-handling microtasks would otherwise
      // schedule on the same event loop as pointer events, and the
      // resulting context switches show up as occasional pan stutter.
      // The next tick (re-armed below) will fire the moment the user
      // stops moving (the 150 ms guard window naturally lapses).
      //
      // ALSO skip while a pen stroke or eraser drag is mid-flight
      // (strokeActiveProbe — _isInteractingRecent is only bumped by
      // pan/zoom, NOT by drawing). The safety-net tick runs a full
      // pages/ PROPFIND whose XML parse takes tens of ms on a
      // 400-page notebook; landing that mid-stroke coalesced pointer
      // samples away and segmented the curve being drawn.
      if (_isInteractingRecent ||
          (strokeActiveProbe?.call() ?? false) ||
          _core.state?.eraserCursorPos != null) {
        _schedulePullTick();
        return;
      }
      // Skip if a pull or save is still in flight. _pull.pullRemoteChanges()
      // early-returns on _sync.isPulling already, but we also want to back off
      // when save() is uploading so a concurrent PROPFIND doesn't see our
      // half-committed delta folder and mis-diagnose it as a remote change.
      if (!_sync.isPulling && _sync.lock == null && !_bulkOperationInProgress) {
        _pullThenSchedule();
        return;
      }
      _schedulePullTick();
    });
  }

  /// User accepted the incoming remote changes — apply them to the canvas.
  void acceptRemoteChanges() {
    final s = _core.state;
    final pending = s?.pendingRemoteChanges;
    if (s == null || pending == null) return;

    // Safety net: never apply remote changes belonging to a different
    // notebook than the one currently open (shouldn't happen with the
    // pull-path guards in place, but cheap to double-check).
    if (s.metadata.id != pending.metadata.id) {
      print('[Canvas] Dropping stale pendingRemoteChanges '
          '(pending=${pending.metadata.id}, open=${s.metadata.id})');
      _core.state = s.copyWith(clearPendingRemoteChanges: true);
      return;
    }

    // ── Self-healing: repair duplicate fileNames introduced by the merge ──
    final repaired = CanvasNotifier._repairDuplicateFileNames(
        pending.document, pending.pages);

    // ── Merge page DATA: preserve strokes drawn during the pull window ──
    // pending.pages was captured at pull-start. If the user kept drawing
    // while the pull was in flight (slow Tailscale: 30-90s), state.pages[k]
    // is now a NEW PageData instance while repaired.pages[k] is the pre-pull
    // snapshot. Identity vs _sync.lastSyncedPages tells us whether the user
    // touched this page since last sync; if yes keep live local, else take
    // remote. Plus: keep truly local-only pages, drop remote-deleted ones.
    final mergedPages = <String, PageData>{};
    final newLastSynced = <String, PageData>{};
    final pulledFileNames = {
      for (final d in pending.changedPages) d.fileName,
    };
    var anyAutoMerged = false;
    for (final entry in repaired.pages.entries) {
      final k = entry.key;
      // Deletion-conflicted page whose delete the user has since accepted
      // in resolveConflicts (purged from pages, document and tracking):
      // the pull snapshot still carries its data, and without this guard a
      // later banner-tap resurrects a page the user explicitly chose to
      // delete — undoing the deletion on every other device at next save.
      if (pending.remoteDeletedFileNames.contains(k) &&
          !s.pages.containsKey(k) &&
          !s.document.pages.any((p) => p.fileName == k)) {
        continue;
      }
      final live = s.pages[k];
      final lastSynced = _sync.lastSyncedPages[k];
      // Server page newer than ours while local edits exist (the pull saw
      // disjoint edits, or the user drew during the download): merge,
      // never pick a side. Keeping only live dropped the other device's
      // strokes at the next push, since the pull had already recorded the
      // server's ETag. Pages not pulled this cycle carry local bytes here.
      final userTouchedDuringPull =
          live != null && !identical(live, lastSynced);
      final pulledNow =
          pending.autoMergeable.contains(k) || pulledFileNames.contains(k);
      if (pulledNow &&
          live != null &&
          (pending.autoMergeable.contains(k) || userTouchedDuringPull)) {
        // A same-element clash keeps both sides: an erased stroke may come
        // back, but nothing drawn is lost.
        final reMerged = (lastSynced == null
                ? null
                : mergePageElements(
                    base: lastSynced, local: live, remote: entry.value)) ??
            unionPageElements(local: live, remote: entry.value);
        mergedPages[k] = reMerged;
        // Base = the server page this merge contains. Dropping the base
        // (the old code) made the next pull see "no local edits".
        newLastSynced[k] = entry.value;
        if (reMerged != entry.value) anyAutoMerged = true;
        continue;
      }
      if (userTouchedDuringPull) {
        mergedPages[k] = live;
        if (lastSynced != null) newLastSynced[k] = lastSynced;
      } else {
        mergedPages[k] = entry.value;
        newLastSynced[k] = entry.value;
      }
    }
    for (final entry in s.pages.entries) {
      if (mergedPages.containsKey(entry.key)) continue;
      final wasPreviouslySynced = _sync.lastSyncedPages.containsKey(entry.key);
      if (wasPreviouslySynced) continue; // remote-deleted → drop
      mergedPages[entry.key] = entry.value; // truly local-only → keep
    }
    // A page deleted here, offline, that another device has since edited
    // came back with this pull: the newer edit wins. Draining the queued
    // DELETE afterwards removed the file under a page list still naming it,
    // losing that edit on the server.
    final revived = _sync.pendingPageDeletes
        .where((fn) => repaired.pages.containsKey(fn))
        .toList();
    if (revived.isNotEmpty) {
      _sync.pendingPageDeletes.removeAll(revived);
      unawaited(_persistPendingDeletes(s.metadata.id));
      print('[Canvas] Dropped queued delete for remotely edited page(s): '
          '${revived.join(", ")}');
    }

    // ── 3-way merge of STRUCTURE (page order + per-page chapter) and
    //    METADATA (title/chapters/paper/cover) against the LIVE local state ──
    // This is the fix for the structural-race data-loss bug: the old code
    // applied `repaired.document` (the remote snapshot's order) wholesale,
    // silently discarding any reorder / chapter-move / rename the user made
    // DURING the download window. Feeding the LIVE s.document/s.metadata as
    // the "local" side, with _lastSynced* as the common ancestor, preserves
    // one-sided edits on BOTH sides and only tie-breaks true same-field
    // conflicts. survivingFileNames is the authoritative page set.
    // Keep pages with data, plus data-less entries still pending hydration on
    // the server; prune only ghosts confirmed dead for _ghostPruneThreshold
    // pulls. Without keeping pending-hydration entries, a page whose download
    // merely failed this cycle on a flaky link would be wrongly dropped.
    // Page residency: a page kept on disk HAS its data (in the store), so a
    // pull that wrote a brand-new page straight to the store must keep its
    // document entry here too, or the merge drops it and the save then
    // deletes the fresh store copy. Flag off the disk set is empty.
    final surviving = _pull.survivingFileNames(
      withData: {...mergedPages.keys, ..._pagesOnDisk},
      docPages: s.document.pages,
      serverFileNames: pending.remotePageFileNames,
      remoteDeleted: pending.remoteDeletedFileNames,
    );
    final merged = merge3Way(
      baseMeta: _sync.lastSyncedMetadata,
      localMeta: s.metadata,
      remoteMeta: pending.metadata,
      baseDoc: _sync.lastSyncedDocument,
      localDoc: s.document,
      remoteDoc: repaired.document,
      survivingFileNames: surviving,
    );
    final finalDoc = merged.document;
    final finalMeta =
        merged.metadata.copyWith(pageCount: finalDoc.pages.length);

    // ── Keep the user on the same page they were viewing ──
    // Resolve by fileName against the MERGED order so the user doesn't jump.
    int newPageIndex = s.currentPageIndex;
    if (s.document.pages.isNotEmpty &&
        s.currentPageIndex < s.document.pages.length) {
      final currentFileName = s.document.pages[s.currentPageIndex].fileName;
      final found =
          finalDoc.pages.indexWhere((p) => p.fileName == currentFileName);
      if (found >= 0) {
        newPageIndex = found;
      } else {
        newPageIndex = finalDoc.pages.isEmpty
            ? 0
            : s.currentPageIndex.clamp(0, finalDoc.pages.length - 1);
      }
    }
    // A stale index (outer `if` skipped) must still land inside the merged range.
    newPageIndex = finalDoc.pages.isEmpty
        ? 0
        : newPageIndex.clamp(0, finalDoc.pages.length - 1);
    // Land on an index whose page data actually exists ("Nessuna pagina"
    // guard) — walk forward from the resolved index.
    for (int attempt = 0; attempt < finalDoc.pages.length; attempt++) {
      final idx = (newPageIndex + attempt) % finalDoc.pages.length;
      if (mergedPages.containsKey(finalDoc.pages[idx].fileName)) {
        newPageIndex = idx;
        break;
      }
    }

    // ── Sync activeChapterId with the landed page's actual chapter ──
    String? mergedChapterId = s.activeChapterId;
    if (finalDoc.pages.isNotEmpty) {
      final pageChapterId = finalDoc.pages[newPageIndex].chapterId;
      if (pageChapterId != s.activeChapterId) {
        mergedChapterId = pageChapterId;
      }
    }

    // ── Preserve locally-added assets that haven't been uploaded yet ──
    // pending.assets contains only what the server currently has; merge any
    // local-only assets back so save() can still find their bytes.
    final mergedAssets = Map<String, Uint8List>.from(pending.assets);
    for (final entry in s.assetBytes.entries) {
      mergedAssets.putIfAbsent(entry.key, () => entry.value);
    }
    _sync.uploadedAssetKeys.addAll(pending.assets.keys);

    _core.state = s.copyWith(
      undoStack: CanvasNotifier._sealForMerge(s.undoStack, s.pages),
      redoStack: CanvasNotifier._sealForMerge(s.redoStack, s.pages),
      metadata: finalMeta,
      document: finalDoc,
      pages: mergedPages,
      assetBytes: mergedAssets,
      currentPageIndex: newPageIndex,
      activeChapterId: mergedChapterId,
      clearPendingRemoteChanges: true,
    );
    // Page residency: baselines of pages kept on disk (a pull wrote them
    // straight to the store; they never enter the merge) must survive this
    // rebuild, or eviction/dirty-pin checks would treat them as dirty.
    final diskBaselines = <String, PageData>{
      for (final fn in _pagesOnDisk)
        if (_sync.lastSyncedPages[fn] case final p?) fn: p,
    };
    _sync.lastSyncedPages = {...newLastSynced, ...diskBaselines};
    // Baselines track SERVER TRUTH (what this pull observed), NOT the merged
    // result — the merge isn't on the server until we push it. Setting the
    // baseline to `merged` would let a pull during the push window read
    // local's own unpushed contributions as "remote reverted them" and drop
    // them. save() advances these to the merged doc once the upload commits.
    _sync.lastSyncedDocument = repaired.document;
    _sync.remoteDocVersion = _sync.pendingDocVersion;
    _sync.lastSyncedMetadata = pending.metadata;

    // If our local structural / metadata edits made the merged result differ
    // from what the server has, mark dirty so the next save pushes the merge
    // up. This is what makes two devices CONVERGE instead of ping-ponging.
    //
    // BUT only when the merged document is internally consistent (every entry
    // has page data). If data-less entries remain (pages still hydrating, or
    // ghosts not yet ripe for prune), a triggered save would hit PRE-SAVE
    // GUARD #2, abort, and fire another pull — a hot CPU loop. Defer the push
    // until the state converges; the ghost-prune / hydration will get us there
    // and the NEXT consistent pull marks dirty then.
    // Page residency: a page kept on disk backs its entry too.
    final docConsistent = finalDoc.pages
        .every((e) => mergedPages.containsKey(e.fileName) || _pagesOnDisk.contains(e.fileName));
    final needsPush = docConsistent &&
        (anyAutoMerged ||
            documentStructurallyDiffers(finalDoc, repaired.document) ||
            metadataStructurallyDiffers(finalMeta, pending.metadata));
    if (needsPush && _core.state != null) {
      _core.state = _core.state!.copyWith(isDirty: true);
    }
    print(
        '[Canvas] User accepted remote changes (landed on page $newPageIndex, '
        'chapter $mergedChapterId, needsPush=$needsPush, consistent=$docConsistent)');

    // The pull may have placed us on a different page than the pre-pull
    // one (new pages added, landing shifted). The decode priority loop
    // inside _pullFromDeltaDownload runs against the BEFORE-landing
    // current page, so the AFTER-landing page's images can still be
    // blank bytes-only in state.assetBytes with no ui.Image cached.
    // Without this call the user sees blank images/PDFs until they flip
    // to the next page and back (which triggers decode via goToPage).
    _assets.ensureForCurrentWindow();

    // Persist the merged state locally. Tracked so closeNotebook() can
    // await it — otherwise exiting immediately after an auto-accept loses
    // the pulled pages (they're in memory but the .abelnote wasn't rewritten
    // in time).
    //
    // Validate BEFORE kicking off the save: the merged state already lives
    // in the notifier's state, so if we let _savePulledChangesLocally's own
    // skip conditions trigger later, the in-memory merge survives but disk
    // never catches up → first re-open reverts to pre-merge .abelnote and
    // the pulled pages silently vanish.
    // Validate against the MERGED document + `mergedPages` (what we actually
    // applied to state and are about to persist), NOT the pull-start snapshot.
    // Persisting the snapshot dropped any strokes/structure the user changed
    // DURING the pull window — they survived in memory but the on-disk
    // .abelnote was written from the older snapshot, so a cold reopen lost them.
    // Page residency: disk-backed entries have their data (in the store);
    // counting them here would skip the persist and leave document.json
    // stale → a later save would delete those pages on the server.
    final missingCount = finalDoc.pages
        .where((e) => !mergedPages.containsKey(e.fileName) &&
            !_pagesOnDisk.contains(e.fileName))
        .length;
    if (mergedPages.isEmpty && finalDoc.pages.isNotEmpty) {
      print('[Canvas] acceptRemoteChanges: merged pages empty — '
          'skipping .abelnote persist but refreshing DB metadata');
      // Still refresh the library-visible metadata so the card reflects the
      // (partial) pull — otherwise after a failed pull the notebook is stuck
      // showing the install-time pageCount (e.g. "1 pagina") until the user
      // opens it again and a retry succeeds.
      _sync.pendingPulledLocalSave = _persistPulledMetaOnly(finalMeta);
      return;
    }
    if (missingCount > 0) {
      print('[Canvas] acceptRemoteChanges: $missingCount merged page entries '
          'have no data — skipping .abelnote persist but refreshing DB metadata');
      _sync.pendingPulledLocalSave = _persistPulledMetaOnly(finalMeta);
      return;
    }
    // Two callers reach this point:
    //   a) auto-accept from inside _pullFromDeltaDownload (sync lock ALREADY
    //      held by the enclosing _pullRemoteChanges call), and
    //   b) user tap on the "accept" button in the remote-changes banner
    //      (no lock held — pull already released it long ago).
    //
    // Only (b) can race a concurrent save(): the in-memory state has just
    // been replaced with `repaired.pages`, but the rebuilt ZIP hasn't hit
    // disk yet.  If save() fires first it writes the CORRECT state, then
    // _savePulledChangesLocally lands later with an older snapshot and
    // silently truncates the user's latest edits ("accepted, drew, exited,
    // on re-open stroke is gone").
    //
    // The sync lock already serialises save() / pull correctly for case (a),
    // so all we need in (b) is to hold the lock while this pulled-save
    // actually writes.  `_sync.isPulling` tells us which case we're in.
    if (_sync.isPulling) {
      _sync.pendingPulledLocalSave = _savePulledChangesLocally(
        finalMeta,
        finalDoc,
        mergedPages,
        mergedAssets,
      );
    } else {
      _sync.pendingPulledLocalSave = _runPulledSaveLocked(
        finalMeta,
        finalDoc,
        mergedPages,
        mergedAssets,
      );
    }
  }

  /// Refresh just the SQLite metadata row for a notebook whose pulled
  /// content couldn't be fully materialised on disk (partial pull, missing
  /// page data). Keeps the library card in sync with what the user sees
  /// in memory even when the .abelnote rewrite has to be deferred to a
  /// retry, so a notebook doesn't stay pinned at "1 pagina" after a flaky
  /// first-sync.
  Future<void> _persistPulledMetaOnly(NotebookMetadata metadata) async {
    try {
      final fileService = _ref.read(fileServiceProvider);
      final s = _core.state;
      final existingSize =
          s == null ? 0 : await fileService.looseStoreSize(metadata.id);
      await fileService.upsertNotebookMeta(
        id: metadata.id,
        title: metadata.title,
        remotePath: s?.remotePath ?? '',
        // Leave syncStatus as 'modified' so the next sync cycle will retry
        // the missing pages (synced would mask the incomplete state).
        etag: _sync.remoteMetaEtag,
        // Use now() — see _savePulledChangesLocally for the rationale:
        // the library's overwrite guard compares local_modified_at against
        // the root .abelnote's server mtime. If we stamp a server timestamp
        // here, the next library refresh sees "server newer" and trample
        // our pulled state.
        localModifiedAt: DateTime.now(),
        syncStatus: 'modified',
        fileSize: existingSize,
        coverColor: metadata.coverColor,
        coverStyle: metadata.coverStyle,
        paperType: metadata.paperType,
        pageCount: metadata.pageCount,
        createdAt: metadata.createdAt,
      );
      print('[Canvas] Refreshed DB meta for partial pull '
          '(pageCount=${metadata.pageCount})');
    } catch (e) {
      print('[Canvas] Could not refresh DB meta after partial pull: $e');
    }
  }

  /// Runs [_savePulledChangesLocally] while holding the sync lock so a
  /// concurrent `save()` can't land a newer ZIP on disk before the pulled
  /// state has been persisted (or vice-versa — either ordering loses data
  /// when they run in parallel).
  Future<void> _runPulledSaveLocked(
    NotebookMetadata metadata,
    DocumentStructure document,
    Map<String, PageData> pages,
    Map<String, Uint8List> assets,
  ) async {
    final pulledSaveToken = await _sync.acquireLock();
    if (pulledSaveToken == null) return;
    try {
      await _savePulledChangesLocally(metadata, document, pages, assets);
    } finally {
      _sync.releaseLock(pulledSaveToken);
    }
  }

  /// User dismissed the incoming remote changes — keep local state.
  /// The changes are discarded; they won't re-appear until the remote
  /// side is modified again (ETags already updated).
  void dismissRemoteChanges() {
    if (_core.state == null) return;
    _core.state = _core.state!.copyWith(clearPendingRemoteChanges: true);
    print('[Canvas] User dismissed remote changes');
  }

  /// User resolved per-page conflicts via visual diff screen.
  /// [resolutions]: fileName → true=keep local, false=accept remote.
  void resolveConflicts(Map<String, bool> resolutions) {
    if (_core.state == null || _core.state!.pendingConflicts.isEmpty) return;
    final s = _core.state!;
    final updatedPages = Map<String, PageData>.from(s.pages);
    // fileNames whose remote DELETION the user accepted — these get purged
    // locally (and from the document) instead of copied back from remote.
    final removedByDeletion = <String>{};
    var anyRemoteAccepted = false;
    var anyLocalKept = false;

    for (final conflict in s.pendingConflicts) {
      final keepLocal = resolutions[conflict.fileName] ?? true;
      if (conflict.isDeletion) {
        // Edit-vs-delete conflict: `remotePage` is a placeholder (== local),
        // so the old code's `updatedPages[fn] = remotePage` was a no-op that
        // resurrected the page on BOTH choices → the delete could never win
        // and the two devices ping-ponged forever.
        if (keepLocal) {
          // Reject the deletion: keep + re-upload so the page comes back on
          // the server for the device that deleted it. The re-upload is
          // forced by dropping the page's baseline entry below.
          anyLocalKept = true;
          print('[Canvas] Deletion conflict → KEEP LOCAL (resurrect): '
              '${conflict.fileName}');
        } else {
          // Honour the deletion: drop locally. The server already removed it,
          // so no upload is needed — just purge local traces so the page is
          // not re-detected as a change on the next pull.
          updatedPages.remove(conflict.fileName);
          removedByDeletion.add(conflict.fileName);
          anyRemoteAccepted = true;
          print('[Canvas] Deletion conflict → ACCEPT REMOTE (delete): '
              '${conflict.fileName}');
        }
      } else if (!keepLocal) {
        updatedPages[conflict.fileName] = conflict.remotePage;
        anyRemoteAccepted = true;
        print('[Canvas] Conflict resolved → REMOTE: ${conflict.fileName}');
      } else {
        anyLocalKept = true;
        // The page must be re-uploaded (the server still holds the rejected
        // remote version) — forced by dropping its baseline entry below.
        print('[Canvas] Conflict resolved → LOCAL: ${conflict.fileName}');
      }
    }

    // Rebuild the document without pages whose remote deletion was accepted,
    // so the document never points at missing page data (the "Nessuna
    // pagina" ghost-entry bug). Renumber to keep pageNumbers sequential.
    DocumentStructure updatedDoc = s.document;
    if (removedByDeletion.isNotEmpty) {
      final kept = s.document.pages
          .where((e) => !removedByDeletion.contains(e.fileName))
          .toList();
      for (var i = 0; i < kept.length; i++) {
        kept[i] = kept[i].copyWith(pageNumber: i + 1);
      }
      updatedDoc = DocumentStructure(
        notebookId: s.document.notebookId,
        formatVersion: s.document.formatVersion,
        pages: kept,
      );
    }

    // For pages whose LOCAL version won the conflict, DROP the baseline
    // entry so _saveInner's identity diff flags the page as changed and the
    // triggered save actually re-uploads it. (Setting baseline to the live
    // object here made keep-local a silent no-op: the diff saw no change,
    // nothing was uploaded, and the server kept the rejected version
    // forever.) For pages where remote won, baseline is the new (remote)
    // content — already on the server, nothing to upload. Pages whose
    // deletion we accepted are purged from every tracking map so they can't
    // be resurrected by a later diff.
    //
    // IMPORTANT: pages NOT involved in the conflict keep their previous
    // _sync.lastSyncedPages entry intact — overwriting with the current in-memory
    // page would hide legitimate local edits on unrelated pages.
    final newBaseline = Map<String, PageData>.from(_sync.lastSyncedPages);
    for (final conflict in s.pendingConflicts) {
      if (removedByDeletion.contains(conflict.fileName)) {
        newBaseline.remove(conflict.fileName);
        _sync.lastPageEtags.remove(conflict.fileName);
      } else if (resolutions[conflict.fileName] ?? true) {
        newBaseline.remove(conflict.fileName);
      } else {
        newBaseline[conflict.fileName] = updatedPages[conflict.fileName]!;
      }
    }
    _sync.lastSyncedPages = newBaseline;

    // A removed page may have left currentPageIndex past the end.
    final newIndex = updatedDoc.pages.isEmpty
        ? 0
        : s.currentPageIndex.clamp(0, updatedDoc.pages.length - 1);

    _core.state = s.copyWith(
      undoStack: CanvasNotifier._sealForMerge(s.undoStack, s.pages),
      redoStack: CanvasNotifier._sealForMerge(s.redoStack, s.pages),
      pages: updatedPages,
      document: updatedDoc,
      currentPageIndex: newIndex,
      isDirty: anyRemoteAccepted || anyLocalKept || s.isDirty,
      clearPendingConflicts: true,
    );

    // Save merged result locally + trigger sync whenever the user touched
    // the conflict set, regardless of direction — keep-local still needs an
    // upload so the server reflects the user's chosen version.
    if (anyRemoteAccepted || anyLocalKept) {
      _triggerSaveAfterConflictResolution();
    }
    // The rest of that pull (pages that didn't conflict, the repaired page
    // list) would have been applied silently without the conflict; leaving
    // it pending re-prompted "changes from another device" right after.
    if (_core.state?.pendingRemoteChanges != null) acceptRemoteChanges();
  }

  /// Keep all local versions, discard conflicts.
  void dismissConflicts() {
    if (_core.state == null) return;
    final s = _core.state!;
    // Update the baseline ONLY for the conflicted pages so the next pull
    // doesn't re-detect the same edits. Unrelated pages keep their previous
    // baseline entry — overwriting the whole map with `s.pages` made every
    // unsaved local edit on non-conflicted pages look already-synced,
    // silently excluding it from all future saves.
    final newBaseline = Map<String, PageData>.from(_sync.lastSyncedPages);
    for (final conflict in s.pendingConflicts) {
      final live = s.pages[conflict.fileName];
      if (live != null) newBaseline[conflict.fileName] = live;
    }
    _sync.lastSyncedPages = newBaseline;
    _core.state = s.copyWith(clearPendingConflicts: true);
    print('[Canvas] User dismissed all conflicts (kept local)');
  }

  /// After conflict resolution, save merged state.
  Future<void> _triggerSaveAfterConflictResolution() async {
    if (_core.state == null) return;
    // Mark dirty so save() picks it up
    _core.state = _core.state!.copyWith(isDirty: true);
    await save();
  }

  /// Accept remote changes and navigate to a specific page.
  void acceptAndGoToPage(int pageIndex) {
    acceptRemoteChanges();
    if (_core.state != null &&
        pageIndex >= 0 &&
        pageIndex < _core.state!.document.pages.length) {
      goToPage(pageIndex);
    }
  }

  /// Build a ZIP from the pulled state and save it locally so changes
  /// survive close/reopen without re-downloading.
  ///
  /// PARTIAL saves are allowed: if the document references pages whose data
  /// hasn't been pulled yet, they're silently dropped from the stored ZIP
  /// AND from the stored document, so the library card stays accurate and
  /// the next pull will re-request them via the "missingLocally" branch of
  /// `_pullFromDelta`.  This replaces the old behaviour that REFUSED
  /// to save on any missing page — that guard was meant to prevent a
  /// "Nessuna pagina" state but in practice it meant that on a 100-page
  /// first-time pull a single transient failure threw away every already-
  /// downloaded page, forcing the whole thing to restart from zero on every
  /// app launch.
  Future<void> _savePulledChangesLocally(
    NotebookMetadata metadata,
    DocumentStructure document,
    Map<String, PageData> pages,
    Map<String, Uint8List> assets,
  ) async {
    // Total abort only when we'd save a wholly empty notebook on top of a
    // non-empty one — that's a sign the call chain is broken, not a
    // recoverable missing-page scenario.
    if (pages.isEmpty && document.pages.isNotEmpty) {
      print('[Canvas] _savePulledChangesLocally: refusing to save — '
          'pages map is empty but document has ${document.pages.length} entries');
      return;
    }

    // Drop document entries whose page data is missing so the saved ZIP is
    // internally consistent (every PageEntry has matching page bytes).  The
    // server's canonical document structure is preserved via the delta
    // folder; the next pull re-discovers the dropped entries as new pages
    // and merges them in.
    // Page residency: an entry kept on disk HAS its data (in the store);
    // dropping it would shrink document.json to the window, and a later
    // save would delete those pages on the server.
    DocumentStructure persistedDoc = document;
    NotebookMetadata persistedMeta = metadata;
    bool backed(String fn) =>
        pages.containsKey(fn) || _pagesOnDisk.contains(fn);
    final missingEntries =
        document.pages.where((e) => !backed(e.fileName)).toList();
    if (missingEntries.isNotEmpty) {
      print('[Canvas] _savePulledChangesLocally: saving PARTIAL snapshot — '
          '${missingEntries.length} / ${document.pages.length} entries have '
          'no data yet, deferred to next pull');
      persistedDoc = DocumentStructure(
        notebookId: document.notebookId,
        formatVersion: document.formatVersion,
        pages: document.pages.where((e) => backed(e.fileName)).toList(),
      );
      persistedMeta = metadata.copyWith(
        pageCount: persistedDoc.pages.length,
      );
    }

    // Only what the store lacks, like save(): rebuilding and rewriting the
    // whole notebook on every pull cost hundreds of MB of disk writes on a
    // large one. Queued with the editor's own local writes.
    await _save.withLocalLock(() =>
        _savePulledIncremental(persistedMeta, persistedDoc, pages, assets));
    // Edits made after the merge are newer than what was just written.
    _save.persistLocalIfBehind();
  }

  /// Writes only the pulled pages and assets the local store doesn't hold yet,
  /// the same way save() persists edits.
  Future<void> _savePulledIncremental(
    NotebookMetadata metadata,
    DocumentStructure document,
    Map<String, PageData> pages,
    Map<String, Uint8List> assets,
  ) async {
    try {
      final fileService = _ref.read(fileServiceProvider);
      final id = metadata.id;
      final hasStore = await fileService.hasLooseStore(id);
      final toWrite = <String, PageData>{
        for (final e in pages.entries)
          if (!hasStore || !identical(_save.storedPages[e.key], e.value))
            e.key: e.value,
      };
      final newAssets = <String, Uint8List>{
        for (final e in assets.entries)
          if (!hasStore || !_save.storedAssets.contains(e.key)) e.key: e.value,
      };
      final docFiles = document.pages.map((e) => e.fileName).toSet();
      final deleted = [
        for (final fn in _save.storedPages.keys)
          if (!pages.containsKey(fn) && !docFiles.contains(fn)) fn,
      ];
      final symbols = _core.state?.symbolLibraries ?? const <SymbolLibrary>[];
      final encoded = await _encodePagesWithCache(toWrite, evictMissing: false);
      await fileService.saveNotebookIncremental(
        id,
        metadataJson:
            Uint8List.fromList(utf8.encode(jsonEncode(metadata.toJson()))),
        documentJson:
            Uint8List.fromList(utf8.encode(jsonEncode(document.toJson()))),
        changedPages: encoded,
        changedAssets: newAssets,
        deletedPages: deleted,
        symbolsJson: symbols.isNotEmpty
            ? Uint8List.fromList(utf8
                .encode(jsonEncode(symbols.map((l) => l.toJson()).toList())))
            : null,
      );
      if (_core.state?.metadata.id == id) {
        if (!hasStore) {
          _save.storedPages = {};
          _save.storedAssets = {};
        }
        _save.storedPages.addAll(toWrite);
        for (final fn in deleted) {
          _save.storedPages.remove(fn);
        }
        _save.storedAssets.addAll(newAssets.keys);
        _save.storedDoc = document;
        _save.storedMeta = metadata;
        _save.storedSymbols = _core.state?.symbolLibraries;
      }
      await fileService.upsertNotebookMeta(
        id: id,
        title: metadata.title,
        remotePath: _core.state?.remotePath ?? '',
        etag: _sync.remoteMetaEtag,
        localModifiedAt: DateTime.now(),
        syncStatus: 'synced',
        fileSize: await fileService.looseStoreSize(id),
        coverColor: metadata.coverColor,
        coverStyle: metadata.coverStyle,
        paperType: metadata.paperType,
        pageCount: metadata.pageCount,
        createdAt: metadata.createdAt,
      );
      // A sketch edited elsewhere: its library preview shows this device's copy.
      final live = _core.state;
      if (!kIsWeb &&
          live != null &&
          live.metadata.id == id &&
          metadata.paperType == AppConfig.infinitePaperType &&
          document.pages.isNotEmpty &&
          toWrite.containsKey(document.pages.first.fileName)) {
        _thumbnails.refresh(live, id);
      }
      print('[Canvas] Saved pulled changes locally (incremental): '
          '${encoded.length} pages, ${newAssets.length} assets, '
          '${deleted.length} deleted');
    } catch (e) {
      print('[Canvas] Failed to save pulled changes locally: $e');
      unawaited(
          CrashLogger.append('[Pull] local save of pulled pages FAILED: $e'));
    }
  }

  /// Encodes every page in [pages] to JSON bytes, reusing cached encodings for
  /// pages whose [PageData] instance hasn't changed since the last save.
  ///
  /// Returns a fresh Map safe to ship to a background isolate. Stale cache
  /// entries (for pages that were deleted) are evicted.
  ///
  /// Yields to the event loop every [_encodeYieldBatch] pages so first-save
  /// on a large notebook (e.g. 140 pages) doesn't block the UI thread for
  /// hundreds of ms on low-end hardware (Linux laptops, iPads, phones).
  /// Cache hits are free — the yield only fires during actual re-encoding.
  /// [evictMissing] must stay true only when [pages] is the FULL page
  /// map — the eviction pass treats anything not in [pages] as deleted.
  /// The dirty-only pre-encode in [_saveInner] passes false.
  Future<Map<String, Uint8List>> _encodePagesWithCache(
    Map<String, PageData> pages, {
    bool evictMissing = true,
  }) async {
    final result = <String, Uint8List>{};
    final seen = <String>{};
    var encodedSinceYield = 0;
    for (final entry in pages.entries) {
      seen.add(entry.key);
      final cached = _pageJsonCache[entry.key];
      if (cached != null && identical(cached.page, entry.value)) {
        result[entry.key] = cached.bytes;
        continue;
      }
      // Cache miss → a real jsonEncode is coming (10-50 ms for a dense
      // page). Hold it while the pen is down so the encode chunk never
      // steals pointer samples from a stroke in progress.
      await _waitForQuietPointer();
      final bytes = encodePageBytes(entry.value);
      _pageJsonCache[entry.key] = _CachedPageJson(entry.value, bytes);
      result[entry.key] = bytes;
      encodedSinceYield++;
      if (encodedSinceYield >= CanvasNotifier._encodeYieldBatch) {
        encodedSinceYield = 0;
        await Future<void>.delayed(Duration.zero);
      }
    }
    // Evict deleted pages from the cache.
    if (evictMissing) {
      _pageJsonCache.removeWhere((k, _) => !seen.contains(k));
    }
    return result;
  }
}
