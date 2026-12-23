part of '../sync_pull.dart';

extension _SyncPullDeltaPull on SyncPull {
  /// Stage 3: moves the cached meta ETag on only when the pull fully hydrated
  /// the notebook that is still open.
  Future<void> _advanceMetaEtag(String? metaEtag, String pullNotebookId) async {
    if (_sync.pullAbandoned) return; // closing, nothing was merged
    // Only advance _sync.remoteMetaEtag if the notebook is STILL open and
    // still the same one we started the pull for. If the user closed
    // or switched mid-pull, the merge aborted and the pulled pages
    // never reached local disk — advancing the ETag here would tell
    // the next session "you're already in sync" and permanently lose
    // those pages.
    // Advance the cached meta ETag only when the pull fully hydrated
    // us — same notebook still open, no per-page failures, AND the
    // resulting state is internally consistent (every document entry
    // has page data in memory). Persisting an ETag that matches a
    // truncated local state is the wedge we spent this afternoon
    // chasing: next pull would fast-path skip, leaving missing pages
    // unreachable until manual "Forza sync".
    final stillOpen = _state != null && _state!.metadata.id == pullNotebookId;
    final sNow = stillOpen ? _state! : null;
    // Per-fileName check, not a length comparison: a local-only page
    // can make `pages.length >= document.pages.length` true while a
    // DIFFERENT document entry still has no page data. Advancing the
    // meta ETag in that state makes the gap permanent (next pull
    // fast-path skips). Require that EVERY document entry is backed by
    // page data in memory — exactly what the comment above intends.
    // Page residency: pages kept on disk back their document entries too.
    final stateConsistent = sNow == null
        ? false
        : sNow.document.pages.every((e) => _core.hasPage(e.fileName));
    if (stillOpen &&
        !_sync.pullHadFailures &&
        !_sync.pullDeferred &&
        stateConsistent) {
      // Wait for the pulled-changes local save to land on disk BEFORE
      // persisting the meta ETag. Otherwise a crash/kill in the small
      // window between persist and save completion leaves the
      // _sync.remoteMetaEtag matching the server while the .abelnote zip is
      // still the pre-pull version — next open's fast path skips
      // because ETag matches, and the user is wedged at the old
      // page count until they manually force-sync.
      final pendingSave = _sync.pendingPulledLocalSave;
      if (pendingSave != null) {
        try {
          await pendingSave;
        } catch (e) {
          print('[Canvas] Pre-ETag save wait failed: $e');
        }
      }
      _alive();
      _sync.remoteMetaEtag = metaEtag;
      if (_sync.consecutiveFailedPulls > 0) {
        _sync.consecutiveFailedPulls = 0;
        _status.recompute();
      }
      // Real progress (ETag advanced) → reset the inconsistent-loop
      // watchdog. The next inconsistent pull starts a fresh window.
      _sync.consecutiveInconsistentPulls = 0;
      _sync.consecutiveInconsistentSince = null;
      // Persist so next cold-start's first pull can skip immediately.
      // Awaited: SharedPreferences.setString is a few ms, and we need
      // it on disk before the caller assumes the ETag survived a crash.
      await _records.saveMetaEtag(pullNotebookId);
      unawaited(CrashLogger.append(
        '[Pull] ETag advanced: $metaEtag',
      ));
    } else if (_sync.pullDeferred) {
      // A batch landed; the rest comes with the next pull (not a failure).
      print('[Canvas] Pull batch done — more pages next tick');
    } else if (_sync.pullHadFailures) {
      _sync.consecutiveFailedPulls++;
      _status.recompute();
      print('[Canvas] Pull had failures — leaving _sync.remoteMetaEtag stale '
          'so next sync retries missing content');
      unawaited(CrashLogger.append(
        '[Pull] ETag not advanced: pull failed '
        '(${_sync.consecutiveFailedPulls} in a row, next in '
        '${pullIntervalForIdle().inSeconds}s)',
      ));
    } else if (stillOpen && !stateConsistent) {
      // Increment the watchdog inside a rolling window. Once it crosses
      // SyncPull._maxInconsistentPulls, the slow-path branch above stops
      // resetting _sync.idlePullCount so the next tick is at the slower
      // adaptive cadence (eventually 30 s) instead of 2 s — preventing
      // any silent CPU loop if the ghost-prune ever fails to converge.
      final now = DateTime.now();
      if (_sync.consecutiveInconsistentSince == null ||
          now.difference(_sync.consecutiveInconsistentSince!) >
              SyncPull._inconsistentWindow) {
        _sync.consecutiveInconsistentSince = now;
        _sync.consecutiveInconsistentPulls = 0;
      }
      _sync.consecutiveInconsistentPulls++;
      print('[Canvas] Pull done but state still inconsistent '
          '(pages=${sNow!.pages.length} < doc=${sNow.document.pages.length}) '
          '— leaving _sync.remoteMetaEtag stale so next pull retries '
          '[loop ${_sync.consecutiveInconsistentPulls}/${SyncPull._maxInconsistentPulls}]');
      unawaited(CrashLogger.append(
        '[Pull] ETag not advanced: state still mismatch '
        '(pages=${sNow.pages.length} < doc=${sNow.document.pages.length})',
      ));
    }
  }

  /// Pull changed pages from the exploded _delta/ folder.
  /// Uses per-page WebDAV ETags to detect which pages actually changed.
  /// Returns true if any pages were merged.
  /// The page ETags are the ones the caller already fetched.
  Future<bool> _pullFromDelta(
    CanvasState s,
    SyncService syncService,
    Map<String, String> remotePageEtags,
  ) async {
    print(
        '[Canvas] Remote has ${remotePageEtags.length} pages, local cache has ${_sync.lastPageEtags.length} ETags');
    final plan = _planPull(s, remotePageEtags);
    if (plan == null) return false;
    final (:pagesToPull, :preKnownCorrupt, :deletedRemotelyByEtag) = plan;

    // Edge case: every "changed" page on the server was already known to
    // be corrupt at this very ETag. Nothing to network-fetch, but we still
    // need to push the heal save so the server gets fresh bytes — fall
    // through to the download path so the heal scheduling fires.
    if (pagesToPull.isEmpty &&
        deletedRemotelyByEtag.isEmpty &&
        preKnownCorrupt.isEmpty) {
      return _syncMetadataOnly(s, syncService, remotePageEtags);
    }

    print('[Canvas] Delta pull: ${pagesToPull.length} pages changed, '
        '${deletedRemotelyByEtag.length} pages deleted remotely');
    unawaited(CrashLogger.append(
      '[Pull] diff: pull=${pagesToPull.length} '
      '(${pagesToPull.take(3).join(",")}${pagesToPull.length > 3 ? "..." : ""}) '
      'del=${deletedRemotelyByEtag.length} '
      '(${deletedRemotelyByEtag.take(3).join(",")}${deletedRemotelyByEtag.length > 3 ? "..." : ""})',
    ));

    // Real download starting — show the "Sincronizzazione…" pill. Flipped
    // here (not in the outer PROPFIND-only cycle) so the indicator only
    // appears when we're actually bringing down new content, not during
    // the silent 4-second polling.
    isPullingFromRemote.value = true;
    try {
      return await _pullFromDeltaDownload(
        s,
        syncService,
        remotePageEtags,
        pagesToPull,
        deletedRemotelyByEtag,
        preKnownCorrupt,
      );
    } finally {
      if (!_core.isDisposed) {
        // Keep the pill lit while batches of the same pull are deferred.
        if (!_sync.pullDeferred) {
          isPullingFromRemote.value = false;
          pullProgress.value = (done: 0, total: 0);
        }
      }
    }
  }

  /// Stage 2, nothing to fetch: the meta ETag moved, so adopt a metadata-only
  /// change (title, chapters, order) by a 3-way merge. Always false.
  Future<bool> _syncMetadataOnly(CanvasState s, SyncService syncService,
      Map<String, String> remotePageEtags) async {
    // ── Metadata-only change check ───────────────────────────────────
    // We're here because the meta-ETag moved (slow path was triggered)
    // but no per-page ETag changed. The most common cause is a metadata-
    // only edit on another device: chapter renamed, chapter added with
    // no pages yet, title changed, paper type changed. The old code
    // dropped through to the ETag-advance path without ever downloading
    // metadata.json/document.json — so a chapter rename done on PC was
    // INVISIBLE on iPad until the next page edit happened to bump a
    // page ETag. Now we always pull the metadata pair when the slow
    // path fires, and apply any content changes so they propagate.
    try {
      final remoteMeta =
          await syncService.downloadDeltaMetaVersioned(s.metadata.id);
      if (_state != null && _state!.metadata.id == s.metadata.id) {
        // 3-way merge against the LIVE state (not the pull-start snapshot)
        // so a reorder / chapter-move / rename the user made during this
        // tick isn't clobbered by the remote metadata. No page data moved on
        // this path (pagesToPull empty), so any doc entry without local data
        // is NOT on the server (else it'd be in pagesToPull) → a ghost. Prune
        // it via the strike policy so a long-broken document.json (more
        // entries than real pages) finally converges instead of pinning the
        // pull in a hot retry loop forever.
        final live = _state!;
        final surviving = _merge.survivingFileNames(
          withData: {...live.pages.keys, ..._core.pagesOnDisk},
          docPages: live.document.pages,
          serverFileNames: remotePageEtags.keys.toSet(),
          remoteDeleted: const {},
        );
        final merged = merge3Way(
          baseMeta: _sync.lastSyncedMetadata,
          localMeta: live.metadata,
          remoteMeta: remoteMeta.metadata,
          baseDoc: _sync.lastSyncedDocument,
          localDoc: live.document,
          remoteDoc: remoteMeta.document,
          survivingFileNames: surviving,
        );
        final finalDoc = merged.document;
        final finalMeta =
            merged.metadata.copyWith(pageCount: finalDoc.pages.length);
        final changed = documentStructurallyDiffers(finalDoc, live.document) ||
            metadataStructurallyDiffers(finalMeta, live.metadata);
        if (changed) {
          // Mark dirty only when our merge differs from what the server has
          // (local-side edits to push) AND the document is internally
          // consistent — pushing while data-less entries remain would just
          // trip PRE-SAVE GUARD #2 → abort → pull → hot loop. Defer until the
          // ghost-prune / hydration makes it consistent.
          // Page residency: disk pages back their entries too; flag off
          // the disk set is empty, same result as before.
          final docConsistent =
              finalDoc.pages.every((e) => _core.hasPage(e.fileName));
          final needsPush = docConsistent &&
              (documentStructurallyDiffers(finalDoc, remoteMeta.document) ||
                  metadataStructurallyDiffers(finalMeta, remoteMeta.metadata));
          final landing = PagesAndChapters.landAfterMerge(
              live, finalMeta, finalDoc, _core.hasPage);
          _state = live.copyWith(
            metadata: finalMeta,
            document: finalDoc,
            currentPageIndex: landing.pageIndex,
            previousPageIndex: landing.previous,
            clearPreviousPage: landing.previous == null,
            activeChapterId: landing.chapterId,
            clearActiveChapter: landing.chapterId == null,
            isDirty: needsPush || live.isDirty,
          );
          // Adopting the remote order/chapters/title only changed memory:
          // with the meta ETag now marked seen, a reopen loaded the old
          // page list from disk and never pulled it again.
          if (!needsPush) {
            _sync.pendingPulledLocalSave = _merge.savePulledLocally(
                finalMeta, finalDoc, live.pages, live.assetBytes);
          }
          print('[Canvas] Pull noop: merged metadata/structure '
              '(needsPush=$needsPush) — chapters/title/paper/order');
          unawaited(CrashLogger.append(
            '[Pull] noop: 3-way merged metadata/structure '
            '(needsPush=$needsPush)',
          ));
        }
        // Baseline tracks SERVER TRUTH regardless of whether we adopted a
        // change, so the next merge has the correct common ancestor.
        _sync.lastSyncedDocument = remoteMeta.document;
        _sync.remoteDocVersion = remoteMeta.docVersion;
        _sync.lastSyncedMetadata = remoteMeta.metadata;
      }
    } catch (e) {
      // Don't fail the whole pull on a metadata-fetch hiccup: the meta ETag
      // stays old, so the next pull asks again.
      _sync.pullHadFailures = true;
      print('[Canvas] Pull noop: metadata-content check failed: $e');
    }
    _alive();

    print('[Canvas] Delta pull: no page ETags changed, no deletions');
    unawaited(CrashLogger.append(
      '[Pull] diff: noop (remote=${remotePageEtags.length} '
      'cached=${_sync.lastPageEtags.length} state=${s.pages.length})',
    ));
    _sync.lastPageEtags = Map.of(remotePageEtags);
    // Await the persist — the user can close the notebook during the
    // 'noop' tick of the pull loop, and if the unawaited write hadn't
    // landed yet the next open would reset _sync.lastPageEtags to empty and
    // force a full 183-page re-sync next time.
    await _records.savePageEtags(s.metadata.id);
    return false;
  }

  Future<bool> _pullFromDeltaDownload(
    CanvasState s,
    SyncService syncService,
    Map<String, String> remotePageEtags,
    List<String> pagesToPull,
    Set<String> deletedRemotelyByEtag,
    List<String> preKnownCorrupt,
  ) async {
    // Never synced from here: the local pages are not the server's past, so
    // they merge with an empty base (union) instead of being replaced.
    if (_sync.lastPageEtags.isEmpty && _sync.remoteMetaEtag == null) {
      _sync.lastSyncedPages = {
        ..._sync.lastSyncedPages,
        for (final fn in pagesToPull)
          if (s.pages[fn] case final p?)
            fn: p.copyWith(
                layers: RenderingLayers(
                    background: p.layers.background, content: const [])),
      };
    }
    final run = _PullRun(s, syncService, remotePageEtags, pagesToPull,
        deletedRemotelyByEtag, preKnownCorrupt);
    // Download metadata + changed pages in parallel (one round-trip)
    _startMetaDownload(run);
    await _downloadPages(run);
    _alive();
    if (_sync.pullAbandoned) return _abandon(run);
    if (!await _awaitRemoteMeta(run)) return false;
    _alive();
    if (_sync.pullAbandoned) return _abandon(run);
    _dropUnreceivedEtags(run);
    _keepLostPages(run);
    await _downloadAssets(run);
    _alive();
    final deletionConflicts = _detectRemoteDeletions(run);

    // Notebook-switch guard: if the user opened a different notebook while
    // we were downloading pages/assets, this data belongs to the old one.
    // Writing it to state would corrupt the now-active notebook.
    if (_state == null || _state!.metadata.id != s.metadata.id) {
      print('[Canvas] Delta merge aborted — notebook switched mid-pull '
          '(expected ${s.metadata.id}, got ${_state?.metadata.id})');
      return false;
    }

    // Page residency: pages the server deleted that live on disk (never
    // in memory) leave store and caches here, awaited before any ETag is
    // recorded. The merge below prunes their document entries.
    if (run.diskDeletions.isNotEmpty) {
      for (final fn in run.diskDeletions) {
        await _disk.removePulled(fn);
      }
    }

    // Enter the merge/accept block when ANY of the following is true:
    //   - we successfully pulled at least one page (anyPageChanged)
    //   - we detected a remote deletion that needs reconciling
    //   - we detected at least one page that's corrupt on the server
    //     (heal-via-reupload path; needs to land in pendingRemoteChanges
    //     so acceptRemoteChanges + the corruption-heal post-step run and
    //     the auto-save Timer is scheduled). Without this third guard,
    //     a pull where ALL changed pages are corrupt skips the entire
    //     block, never schedules the save, and the loop continues
    //     forever.
    if ((run.anyPageChanged ||
            deletionConflicts.isNotEmpty ||
            run.corruptedPages.isNotEmpty) &&
        _state != null) {
      _mergeIntoState(run, deletionConflicts);
    }
    _sync.lastPageEtags = Map.of(run.remotePageEtags);
    // The stored baseline must describe the disk: a kill before the pulled
    // pages' local save landed left it claiming versions the disk lacked.
    final pulledSave = _sync.pendingPulledLocalSave;
    if (pulledSave != null) {
      try {
        await pulledSave;
      } catch (_) {}
    }
    // Awaited: a close right after the pull must not lose the baseline.
    await _records.savePageEtags(s.metadata.id);
    return run.anyPageChanged;
  }

  /// Stage 6: decides what the pulled pages mean for the open notebook.
  void _mergeIntoState(_PullRun run, List<PageConflict> deletionConflicts) {
    final (:conflicts, :safePages, :autoMergeable) =
        _classifyPageChanges(run, deletionConflicts);
    final (:details, :newCount, :modCount) = _describeChanges(run, safePages);
    final (:mergedDocument, :orphanSynthEntries) = _healedDocument(run);
    _applyPulled(run, deletionConflicts, conflicts, details, newCount, modCount,
        autoMergeable, mergedDocument, orphanSynthEntries);
  }

  /// Stage 0: starts the document and metadata download, in parallel with the pages.
  void _startMetaDownload(_PullRun run) {
    final s = run.s;
    run.metaFuture =
        run.syncService.downloadDeltaMetaVersioned(s.metadata.id).then((r) {
      _sync.pendingDocVersion = r.docVersion;
      return (metadata: r.metadata, document: r.document);
    });
    // Awaited after the pages: failing while they download is no stray error.
    run.metaFuture.ignore();
  }

  /// The notebook is closing: nothing is merged, so its ETags stay and the
  /// next open fetches the same pages again.
  Future<bool> _abandon(_PullRun run) async {
    _sync.pullHadFailures = true;
    try {
      await run.metaFuture;
    } catch (_) {}
    return false;
  }

  /// Stage 2: waits for the document and metadata; false when they failed.
  Future<bool> _awaitRemoteMeta(_PullRun run) async {
    final completed = run.completed;
    // ── Defensive meta-fetch: never let document.json / metadata.json
    //    failure abort the whole pull cycle.
    //
    // metaFuture is downloadDeltaMeta() which throws on truncated /
    // empty / unparseable body (very common during Tailscale flaps:
    // server closes the connection mid-response → 200 OK with 0
    // bytes → jsonDecode('') → FormatException). If we let that
    // propagate, the function aborts BEFORE line 7836 where per-page
    // ETags get persisted. Next pull tick sees _sync.lastPageEtags = 1
    // again and tries the full 102-page re-pull from scratch — the
    // infinite-loop bug.
    //
    // On meta failure: mark _sync.pullHadFailures so the meta ETag stays
    // stale (next tick will retry the whole cycle) and return false.
    try {
      run.remoteMeta = await run.metaFuture;
    } catch (e) {
      _alive();
      print('[Canvas] Meta fetch failed mid-pull '
          '(${completed.length} pages still got through): $e');
      _sync.pullHadFailures = true;
      // None of the downloaded pages was merged: their ETags stay unrecorded
      // so the next pull fetches and merges them.
      return false;
    }

    return true;
  }

  /// Stage 3: logs the download and keeps the ETags only of what arrived.
  void _dropUnreceivedEtags(_PullRun run) {
    final pagesToPull = run.pagesToPull;
    final completed = run.completed;
    final failedPages = run.failedPages;
    final corruptedPages = run.corruptedPages;
    final cooledDown = run.cooledDown;
    if (run.anyPageChanged) {
      print('[Canvas] Pulled ${completed.length}/${pagesToPull.length} pages '
          '(${failedPages.length} failed, ${corruptedPages.length} corrupt → reupload)');
    }
    unawaited(CrashLogger.append(
      '[Pull] download done: ok=${completed.length}/${pagesToPull.length} '
      'failed=${failedPages.length}'
      '${failedPages.isEmpty ? "" : " (${failedPages.take(3).join(",")})"} '
      'corrupt=${corruptedPages.length}'
      '${corruptedPages.isEmpty ? "" : " (${corruptedPages.take(3).join(",")})"}',
    ));
    // Evict per-page ETags for any download that failed so the next pull
    // re-attempts them; we must NOT advance _sync.lastPageEtags for pages we
    // didn't actually receive. Also evict pages we skipped due to the
    // cooldown — they still haven't been received either. And evict
    // corrupt-on-server pages so the next save() (which uploads the
    // local-good copy) is followed by a pull that DOES re-fetch the
    // freshly-correct bytes — leaving the corrupt etag in our cache
    // would make the post-heal pull skip them.
    if (failedPages.isNotEmpty ||
        cooledDown.isNotEmpty ||
        corruptedPages.isNotEmpty ||
        run.deferred.isNotEmpty) {
      run.remotePageEtags = Map.of(run.remotePageEtags);
      for (final fn in failedPages) {
        // Keep the previous ETag we had (if any) so the "changed" comparison
        // still picks this page up next time the ETag actually changes again,
        // but ensure the new remotePageEtags entry for this file does NOT
        // make it into _sync.lastPageEtags below.
        run.remotePageEtags.remove(fn);
      }
      for (final fn in cooledDown) {
        run.remotePageEtags.remove(fn);
      }
      for (final fn in corruptedPages) {
        run.remotePageEtags.remove(fn);
      }
      // Deferred pages were not received either: the next pull retries them.
      for (final fn in run.deferred) {
        run.remotePageEtags.remove(fn);
      }
    }
  }
}
