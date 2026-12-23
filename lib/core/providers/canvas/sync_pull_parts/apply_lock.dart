part of '../sync_pull.dart';

extension _SyncPullApplyLock on SyncPull {
  /// Ends an interrupted batch sequence: clears the deferred flag and the
  /// batch counters, and turns the pull pill off.
  void _endBatches() {
    _sync.pullDeferred = false;
    _sync.batchDone = 0;
    _sync.batchTotal = 0;
    if (!_core.isDisposed) {
      isPullingFromRemote.value = false;
      pullProgress.value = (done: 0, total: 0);
    }
  }

  /// Stage 2: under the sync lock, fetch the change state, pull what moved and
  /// advance the cached ETag when that left the notebook whole.
  Future<void> _pullUnderLock(
      SyncService syncService, String pullNotebookId) async {
    // ── Slow path: remote changed (or safety-net cycle), acquire lock ──
    //
    // We deliberately do NOT reset _sync.idlePullCount here. The slow path
    // is entered both for genuine changes AND for the periodic safety
    // net (every [_propfindSafetyNetEvery] ticks). Resetting on
    // safety-net cycles defeated the adaptive backoff: every 8th tick
    // dropped us back to the 2 s cadence, then 8 more ticks of 2 s,
    // then safety-net again, forever — the whole point of the backoff
    // (idle should converge to 30 s) never materialised, and a
    // 215-page notebook kept paying a full pages/ PROPFIND every 16 s
    // for nothing. The reset now happens deeper in the function, only
    // when [changeState.metaEtag != _sync.remoteMetaEtag] (true work to
    // do).
    final pullLockToken = await _sync.acquireLock();
    if (pullLockToken == null) return;
    try {
      _alive();
      if (_state == null || _state!.metadata.id != pullNotebookId) return;
      final s = _state!;

      // Fetch metadata ETag + page ETags in parallel (only on change path)
      final changeState =
          await syncService.getRemoteChangeState(pullNotebookId);
      _alive();

      // Guard: did the user switch notebooks while we were awaiting the
      // network? If so this pull belongs to the OLD notebook — dropping
      // its data into the new one would swap the user's current notebook
      // out from under them (the "Automotive turned into AICD" bug).
      if (_state == null || _state!.metadata.id != pullNotebookId) {
        print('[Canvas] Pull aborted — notebook switched during PROPFIND '
            '(expected $pullNotebookId, got ${_state?.metadata.id})');
        return;
      }

      unawaited(CrashLogger.append(
        '[Pull] changeState: metaEtag=${changeState.metaEtag ?? "null"} '
        'remotePages=${changeState.pageEtags.length}',
      ));
      // Re-evaluate server inconsistency here against the inside-lock
      // change state. We enter the download path if ANY of:
      //   - meta ETag moved
      //   - pages/ folder has more files than local document
      //   - server has page fileNames we don't know about
      //   - an EXISTING page's ETag moved (ordered-commit race: page
      //     uploaded but metadata.json never committed, so meta ETag
      //     looks unchanged). Without this check, strokes written on
      //     another device and uploaded into an existing page are
      //     invisible here until the meta ETag eventually moves.
      // Also: a page the document lists and the server has, but whose data
      // this device lacks (e.g. pulled into memory but never persisted).
      // Page residency: hasPage also counts pages kept on disk; flag off
      // the disk set is empty, same result as before.
      final localDataMissing = s.document.pages.any((e) =>
          !_core.hasPage(e.fileName) &&
          changeState.pageEtags.containsKey(e.fileName));
      final innerInconsistent = localDataMissing ||
          changeState.pageEtags.length > s.document.pages.length ||
          (_sync.lastPageEtags.isNotEmpty &&
              changeState.pageEtags.keys
                  .any((k) => !_sync.lastPageEtags.containsKey(k))) ||
          (_sync.lastPageEtags.isNotEmpty &&
              changeState.pageEtags.entries.any((e) =>
                  _sync.lastPageEtags[e.key] != null &&
                  _sync.lastPageEtags[e.key] != e.value)) ||
          _sync.lastPageEtags.keys
              .any((k) => !changeState.pageEtags.containsKey(k));
      if (changeState.metaEtag != null &&
          (changeState.metaEtag != _sync.remoteMetaEtag || innerInconsistent)) {
        // Real work detected → reset idle counter so the next ticks
        // happen at the snappy 2 s cadence until things stabilise.
        // Watchdog: if we've been in the "inconsistent" loop too long
        // without progress (>= SyncPull._maxInconsistentPulls in the window), do NOT
        // reset to the fast cadence — let adaptive backoff stretch the next
        // tick out. Defense-in-depth on top of the ghost-prune (which
        // normally converges in ~3 strikes); guards against any future
        // regression where state can't converge for unknown reasons.
        if (_sync.consecutiveInconsistentPulls < SyncPull._maxInconsistentPulls) {
          _sync.idlePullCount = 0;
        } else {
          print('[Canvas] Pull watchdog: ${_sync.consecutiveInconsistentPulls} '
              'consecutive inconsistent pulls — suppressing fast-cadence '
              'reset, letting adaptive backoff engage');
        }
        if (changeState.metaEtag == _sync.remoteMetaEtag && innerInconsistent) {
          print('[Canvas] Meta ETag unchanged but pages/ folder grew '
              '(${changeState.pageEtags.length} remote vs '
              '${s.document.pages.length} local document). '
              'Hydrating orphan pages from server.');
          unawaited(CrashLogger.append(
            '[Pull] hydrating orphan pages despite matching meta ETag '
            '(remote pages=${changeState.pageEtags.length}, '
            'local doc=${s.document.pages.length})',
          ));
        } else {
          print('[Canvas] Delta metadata changed, pulling delta...');
        }
        // The pill is NOT flipped here — metadata ETag changes even when
        // nothing of substance was downloaded (e.g. same content re-uploaded
        // from this device, weak/strong ETag reformatting by the server).
        // Showing it every 4s during normal polling is distracting.
        // _pullFromDelta flips it only when real pages/assets will
        // actually be fetched.
        await _pullFromDelta(
          s,
          syncService,
          changeState.pageEtags,
        );
        await _advanceMetaEtag(changeState.metaEtag, pullNotebookId);
      }
    } finally {
      // Hand the lock to a background task that awaits any local-save
      // spawned by acceptRemoteChanges() before releasing. Without this
      // the next save() / pull can race the pulled ZIP rewrite on disk:
      //   • save() would overwrite the on-disk file before the pulled
      //     pages are persisted → pulled edits lost on next open
      //   • the _pageJsonCache would be re-populated out of order
      final pendingSave = _sync.pendingPulledLocalSave;
      if (pendingSave == null) {
        _sync.releaseLock(pullLockToken);
      } else {
        () async {
          try {
            await pendingSave;
          } catch (e) {
            print('[Canvas] Pending pulled-save failed: $e');
          } finally {
            // Clear only if still the same future (a later pull may have
            // replaced it).
            if (identical(_sync.pendingPulledLocalSave, pendingSave)) {
              _sync.pendingPulledLocalSave = null;
            }
            _sync.releaseLock(pullLockToken);
          }
        }();
      }
    }
  }

  /// A page file gone while the server's own page list still names it was lost
  /// (a replacement that failed half way), or is being deleted and the new
  /// list is about to land. Neither is a deletion yet: the page stays, and the
  /// next save offers it again. The push puts it back only once the file has
  /// been missing for a while with the list unchanged (_putPageIfUnchanged).
  void _keepLostPages(_PullRun run) {
    final listed = {
      for (final e in run.remoteMeta.document.pages) e.fileName,
    };
    final lost = run.deletedRemotelyByEtag.where(listed.contains).toList();
    if (lost.isEmpty) return;
    run.deletedRemotelyByEtag.removeAll(lost);
    run.remotePageEtags = {
      ...run.remotePageEtags,
      // The version it had: a later listing still tells it is missing.
      for (final fn in lost) fn: _sync.lastPageEtags[fn]!,
    };
    final here = lost.where(_core.hasPage).toList();
    unawaited(CrashLogger.append('[Pull] ${lost.length} pages missing on the '
        'server but still in its list: kept, ${here.length} to send again'));
    if (here.isEmpty) return;
    _sync.compactNext.addAll(here);
    if (!_state!.isDirty) _state = _state!.copyWith(isDirty: true);
  }

  /// Stage 5: pages the server dropped; a locally edited one becomes a conflict.
  List<PageConflict> _detectRemoteDeletions(_PullRun run) {
    final s = run.s;
    final deletedRemotelyByEtag = run.deletedRemotelyByEtag;
    final updatedPages = run.updatedPages;
    // ── Detect remote deletions: pages in local state but gone from
    //    remote pages/ folder ──
    final deletionConflicts = <PageConflict>[];

    if (deletedRemotelyByEtag.isNotEmpty) {
      for (final fileName in deletedRemotelyByEtag) {
        final localPage = s.pages[fileName];
        if (localPage == null) {
          // Page residency: the copy may live on disk (evicted after a
          // pull wrote it, or written straight by an earlier pull). The
          // store copy goes through _removePulledPage in the download
          // flow; the merge prunes the document entry as usual. Flag off
          // _pagesOnDisk is empty: same result as before. A disk page is
          // clean by construction (eviction drops it only when clean), so
          // the locally-edited conflict below cannot apply to it.
          if (_core.hasPage(fileName)) {
            run.diskDeletions.add(fileName);
            run.anyPageChanged = true;
          }
          continue;
        }
        // Was this page edited locally since last sync?
        final locallyEdited = _sync.lastSyncedPages[fileName] != null &&
            localPage != _sync.lastSyncedPages[fileName];
        if (locallyEdited) {
          // Conflict: local edit vs remote deletion — let user decide
          final pageIndex =
              s.document.pages.indexWhere((e) => e.fileName == fileName);
          final pageEntry = pageIndex >= 0 ? s.document.pages[pageIndex] : null;
          final chapterName = SyncPull.chapterNameForPage(pageEntry, s.metadata);
          deletionConflicts.add(PageConflict(
            fileName: fileName,
            pageNumber: localPage.pageNumber,
            chapterName: chapterName,
            localPage: localPage,
            remotePage: localPage, // no remote version — show local as both
            localImageCache: Map.of(_state!.imageCache),
            remoteImageCache: const {},
            isDeletion: true,
          ));
          print(
              '[Canvas] CONFLICT: $fileName edited locally but deleted remotely');
        } else {
          // Safe deletion — auto-remove
          updatedPages.remove(fileName);
          run.anyPageChanged = true;
          print('[Canvas] Auto-removing page deleted remotely: $fileName');
        }
      }
    }
    return deletionConflicts;
  }

  /// Stage 7: puts the pulled changes into the state, or raises the prompt.
  void _applyPulled(
      _PullRun run,
      List<PageConflict> deletionConflicts,
      List<PageConflict> conflicts,
      List<PageChangeDetail> details,
      int newCount,
      int modCount,
      Set<String> autoMergeable,
      DocumentStructure mergedDocument,
      List<PageEntry> orphanSynthEntries) {
    final s = run.s;
    final deletedRemotelyByEtag = run.deletedRemotelyByEtag;
    final updatedPages = run.updatedPages;
    final updatedAssets = run.updatedAssets;
    final corruptedPages = run.corruptedPages;
    final missingAssets = run.missingAssets;
    final remoteMeta = run.remoteMeta;
    // Count safe deletions (auto-removed, not conflicting)
    final safeDeleteCount =
        deletedRemotelyByEtag.length - deletionConflicts.length;

    // Show conflicts if any, plus non-conflicting changes banner.
    // Also trigger the pending/accept flow when the server document was
    // healed from orphan pages — even if no "user-visible" changes were
    // detected, the in-memory state still needs to pick up the repaired
    // document so the subsequent save() uploads it back to the server.
    final needsHeal = orphanSynthEntries.isNotEmpty;
    // ALSO trigger when at least one page was found corrupt on the server —
    // we need to push the local-good copy back up to overwrite the bad
    // bytes, otherwise the next pull will hit the same FormatException.
    final needsCorruptionHeal = corruptedPages.isNotEmpty;
    // Page residency: a pull that only wrote pages straight to the store
    // has no details to show, but the document must still catch up (a new
    // page joins it), so direct writes force this block too.
    if (conflicts.isNotEmpty ||
        details.isNotEmpty ||
        safeDeleteCount > 0 ||
        needsHeal ||
        needsCorruptionHeal ||
        run.directWrites.isNotEmpty) {
      final pending = (details.isNotEmpty ||
              safeDeleteCount > 0 ||
              needsHeal ||
              needsCorruptionHeal ||
              run.directWrites.isNotEmpty)
          ? PendingRemoteChanges(
              metadata: remoteMeta.metadata,
              document: mergedDocument,
              pages: updatedPages,
              assets: updatedAssets,
              changedPages: details,
              newPageCount: newCount,
              modifiedPageCount: modCount,
              deletedPageCount: safeDeleteCount,
              newAssetCount: missingAssets.length,
              autoMergeable: autoMergeable,
              // The server's ACTUAL page listing (PROPFIND of pages/), NOT
              // document.json — document.json is exactly what contains the
              // ghost entries we're trying to detect. A doc entry whose
              // fileName isn't in this set and has no local data is a ghost.
              remotePageFileNames: run.remotePageEtags.keys.toSet(),
              remoteDeletedFileNames: deletedRemotelyByEtag.toSet(),
              pagesWrittenToDisk: run.directWrites.toSet(),
            )
          : null;

      // Auto-accept all non-conflicting changes silently.
      // Only show UI when there are true per-page conflicts
      // (both local and remote edited the same page).
      if (conflicts.isEmpty && pending != null) {
        print('[Canvas] Auto-accepting ${pending.totalChanges} remote '
            'changes ($newCount new, $modCount modified'
            '${needsHeal ? ", ${orphanSynthEntries.length} healed orphans" : ""}'
            '${needsCorruptionHeal ? ", ${corruptedPages.length} corrupt-page reuploads" : ""})');
        _state = _state!.copyWith(
          pendingRemoteChanges: pending,
          clearPendingConflicts: true,
        );
        _acceptRemoteChanges();
        // Any healed orphan means the server's document.json/metadata.json
        // is inconsistent (page files exist in pages/ but aren't listed
        // in document). Mark dirty so the next save() pushes the repaired
        // document back to the server — regardless of whether we also
        // received other pending changes in this cycle. Without this, a
        // pull that both 'accepts' real new pages AND heals an orphan
        // left the server broken forever (details.isNotEmpty gated the
        // repair-upload out even though the repair is exactly what's
        // needed to break the cycle).
        if (needsHeal && _state != null) {
          _state = _state!.copyWith(isDirty: true);
        }
        // Corrupt-page heal: acceptRemoteChanges just rebuilt
        // _sync.lastSyncedPages from the merged map (which contains the
        // LOCAL bytes for these pages, since updatedPages was seeded
        // from s.pages and we never overwrote them). To make the next
        // save() actually re-upload, we must evict their entries so
        // _saveInner's `!_sync.lastSyncedPages.containsKey(key)` branch
        // detects them as fresh. Then mark dirty + schedule a save:
        // the local copies overwrite the truncated server bytes, and
        // a subsequent pull picks up the freshly-written ETag without
        // FormatException.
        if (needsCorruptionHeal && _state != null) {
          for (final fn in corruptedPages) {
            _sync.lastSyncedPages.remove(fn);
            // Page residency: a corrupt page kept on disk has no memory
            // copy to re-upload; queue it so the next save loads the store
            // copy through the upload plan. Flag off: hasPage is false for
            // everything outside memory, nothing is queued.
            if (!_state!.pages.containsKey(fn) && _core.hasPage(fn)) {
              _sync.healOnDiskPages.add(fn);
            }
          }
          _state = _state!.copyWith(isDirty: true);
          print('[Canvas] HEAL: ${corruptedPages.length} pages corrupt on '
              'server (sample: ${corruptedPages.take(3).join(",")}'
              '${corruptedPages.length > 3 ? "..." : ""}) — will re-upload '
              'from local on the next save (auto-scheduled)');
          // Schedule save just after the current pull releases its sync
          // lock. 500ms gives the in-flight _savePulledChangesLocally
          // time to land; save() acquires the lock cooperatively so a
          // race here just queues behind the local persist instead of
          // being dropped.
          Timer(const Duration(milliseconds: 500), () {
            if (_core.isDisposed) return;
            if (_state == null || _state!.metadata.id != s.metadata.id) return;
            unawaited(_save());
          });
        }
      } else {
        _state = _state!.copyWith(
          pendingRemoteChanges: pending,
          pendingConflicts: conflicts.isNotEmpty ? conflicts : null,
          clearPendingRemoteChanges: pending == null,
          clearPendingConflicts: conflicts.isEmpty,
        );
        print('[Canvas] Pull result: ${conflicts.length} conflicts, '
            '$modCount safe merges, $newCount new pages');
      }
    }
  }

  /// Records a strike for each ghost [candidates] fileName this pull and
  /// returns those confirmed dead for [SyncPull._ghostPruneThreshold] consecutive pulls
  /// (i.e. safe to prune from the document). Candidates absent this cycle have
  /// their strike count reset, so a page that reappears on the server before
  /// ripening is never pruned.
  Set<String> _updateGhostStrikes(Set<String> candidates) {
    _sync.ghostEntryStrikes.removeWhere((fn, _) => !candidates.contains(fn));
    final ripe = <String>{};
    for (final fn in candidates) {
      final n = (_sync.ghostEntryStrikes[fn] ?? 0) + 1;
      _sync.ghostEntryStrikes[fn] = n;
      if (n >= SyncPull._ghostPruneThreshold) ripe.add(fn);
    }
    return ripe;
  }
}
