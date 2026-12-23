part of '../sync_pull.dart';

extension _SyncPullPageDownload on SyncPull {
  /// Stops the pull when the notifier was disposed during the last await.
  void _alive() {
    if (_core.isDisposed) throw const _PullAborted();
  }

  /// Stage 1: the changed pages, with retries, cooldown and corruption handling.
  Future<void> _downloadPages(_PullRun run) async {
    final s = run.s;
    final syncService = run.syncService;
    final pagesToPull = run.pagesToPull;
    final preKnownCorrupt = run.preKnownCorrupt;
    final updatedPages = run.updatedPages;
    // ── Per-page download with retry + live progress counter ──
    //
    // The previous code fired `Future.wait` with a single attempt per
    // page; any transient failure (Tailscale relay flap, Nextcloud
    // hiccup, TLS reset) dropped that page and left the user's notebook
    // incomplete until the NEXT 4-second pull cycle fired.  For a
    // 100-page first-time hydration over a flaky network that could mean
    // minutes of incomplete state without any visible progress.
    //
    // Now each page has its own 3-attempt retry loop with exponential
    // backoff, capped by [AppConfig.webdavDeltaTimeoutSeconds] per attempt.
    // A live counter feeds [pullProgress] so the sync pill can show
    // "Sincronizzazione 23/100" instead of a generic spinner.
    final completed = <String>[];
    final failedPages = <String>[];
    // Pages whose server-side bytes are CORRUPT (e.g. JSON truncated mid-
    // stroke at a 1024-byte boundary, observed when an interrupted PUT
    // from another device left a partial body on Nextcloud). These do
    // NOT count as transient failures: re-downloading will hit the same
    // bad bytes forever, so we must NOT block the meta-ETag advance and
    // MUST NOT apply the per-page cooldown — that combination is exactly
    // what produced the every-2-second pull-loop hammering the server.
    // Instead we hand the page back to save() with the local-good copy
    // re-flagged as dirty, so the next save heals the server.
    //
    // Seeded with pages whose current server ETag matches an entry in
    // [_sync.knownCorruptEtags] — those were already proven corrupt this
    // session, so we skip the redundant GET entirely.
    final corruptedPages = <String>[...preKnownCorrupt];
    if (preKnownCorrupt.isNotEmpty) {
      print('[Canvas] Pull: skipping ${preKnownCorrupt.length} GET(s) for '
          'pages already known corrupt at their current server ETag '
          '(sample: ${preKnownCorrupt.take(3).join(",")}'
          '${preKnownCorrupt.length > 3 ? "..." : ""}) — heal via save '
          'will run');
    }
    var completedCount = 0;

    // ── Per-page failure cooldown (P2) ──
    //
    // Skip pages that have failed [maxConsecutiveFailures] times in a row
    // until [pageCooldown] has elapsed since the last failure. Without this
    // the same 8 broken downloads (e.g. server-side gone, permission glitch,
    // bad bytes) re-fired every 2 s pull cycle forever, draining battery
    // and the IOClient connection pool. After the cooldown a single retry
    // is allowed; if it succeeds counters reset, otherwise the cooldown
    // is reapplied.
    const maxConsecutiveFailures = 5;
    const pageCooldown = Duration(seconds: 60);
    final now = DateTime.now();
    final cooledDown = <String>[];
    pagesToPull.removeWhere((fn) {
      final until = _sync.pageFailureCooldownUntil[fn];
      if (until != null && now.isBefore(until)) {
        cooledDown.add(fn);
        return true;
      }
      return false;
    });
    if (cooledDown.isNotEmpty) {
      _sync.pullHadFailures = true; // keep meta etag stale until they recover
      unawaited(CrashLogger.append(
        '[Pull] cooldown skip: ${cooledDown.length} pages '
        '(sample: ${cooledDown.take(3).join(",")}'
        '${cooledDown.length > 3 ? "..." : ""}) — '
        'will retry after cooldown expires',
      ));
    }
    // ── Batching (web): a big pull takes only [SyncPull.batchSize] pages;
    // the rest wait for the next pull tick instead of one giant merge.
    final limit = SyncPull.batchSize;
    var batched = false;
    if (limit != null && pagesToPull.length > limit) {
      batched = true;
      final batch = <String>[];
      final rest = <String>[];
      for (final fn in pagesToPull) {
        // Pages with no local copy at all must arrive now — they are never
        // deferred. A page kept on disk HAS a local copy (hasPage), so it
        // may batch; flag off the disk set is empty, same result.
        if (!_core.hasPage(fn)) {
          batch.add(fn);
        } else {
          rest.add(fn);
        }
      }
      // The page the user is on goes first among the known pages.
      final idx = s.currentPageIndex;
      if (idx >= 0 && idx < s.document.pages.length) {
        final current = s.document.pages[idx].fileName;
        if (rest.remove(current)) rest.insert(0, current);
      }
      batch.addAll(rest.take((limit - batch.length).clamp(0, rest.length)));
      // Everything not in the batch waits for the next pull.
      run.deferred.addAll(pagesToPull.where((fn) => !batch.contains(fn)));
      pagesToPull
        ..clear()
        ..addAll(batch);
      _sync.pullDeferred = true;
    }
    // A new big pull starts here: progress spans all of its batches.
    if (batched && _sync.batchTotal == 0) {
      _sync.batchTotal = pagesToPull.length + run.deferred.length;
      _sync.batchDone = 0;
    }

    // The pill counts across the batches of one big pull, not per batch.
    void showProgress(int done) {
      pullProgress.value = _sync.batchTotal > 0
          ? (done: _sync.batchDone + done, total: _sync.batchTotal)
          : (done: done, total: pagesToPull.length);
    }

    // Refresh totals after cooldown filter so the progress pill is honest.
    showProgress(0);

    Future<void> pullOne(String pageFileName) async {
      const maxAttempts = 3;
      Object? lastError;
      for (var attempt = 0; attempt < maxAttempts; attempt++) {
        try {
          final remotePage = await syncService.downloadDeltaPage(
              s.metadata.id, pageFileName,
              version: run.remotePageEtags[pageFileName]);
          // Page residency: no page in memory means the page was evicted
          // (or is brand-new outside the window). The received PageData —
          // chunks already folded by downloadDeltaPage — goes straight to
          // the store, never into RAM. A failed write throws here: the
          // retries below then end in failedPages and the ETag stays old,
          // so the next pull retries. The store copy is durable BEFORE
          // any ETag is recorded (rule: compaction uploads store copies
          // and relies on them matching lastPageEtags).
          // Live state, not the snapshot: a page that became resident while
          // it downloaded takes the in-memory path.
          if (_pageResidency() &&
              (_core.state?.pages ?? s.pages)[pageFileName] == null) {
            final stored = await _storePulledPage(pageFileName, remotePage);
            if (!stored) {
              throw StateError('store write for $pageFileName did not land');
            }
            run.directWrites.add(pageFileName);
            run.directWriteEntries[pageFileName] = PageEntry(
                pageId: remotePage.pageId,
                pageNumber: remotePage.pageNumber,
                fileName: pageFileName,
                lastModified: remotePage.modifiedAt,
                chapterId: null);
            run.pulledAssetRefs.addAll(SyncPull._imageAssetPathsOf(remotePage));
            run.anyPageChanged = true;
            completed.add(pageFileName);
            completedCount++;
            showProgress(completedCount);
            _sync.pageFailureCount.remove(pageFileName);
            _sync.pageFailureCooldownUntil.remove(pageFileName);
            return;
          }
          updatedPages[pageFileName] = remotePage;
          run.anyPageChanged = true;
          completed.add(pageFileName);
          completedCount++;
          showProgress(completedCount);
          // Success: reset failure tracking for this page.
          _sync.pageFailureCount.remove(pageFileName);
          _sync.pageFailureCooldownUntil.remove(pageFileName);
          return;
        } catch (e) {
          lastError = e;
          // ── Server-side corruption short-circuit ──
          // FormatException from `jsonDecode(utf8.decode(bytes))` means
          // the bytes the server gave us are not valid JSON — typically
          // truncated mid-stroke at a 1024-byte boundary because an
          // earlier PUT from some device only partially committed.
          // Re-trying the download won't help (the bad bytes are stable
          // on the server), and the FormatException is wrapped as a
          // bare Exception by the http path, so we sniff the message
          // too. We bail out of the retry loop immediately and let the
          // outer code reroute this page through the heal-via-reupload
          // path instead of the network-failure path.
          final isCorruption =
              e is FormatException || e.toString().contains('FormatException');
          if (isCorruption) {
            corruptedPages.add(pageFileName);
            // Reset any prior cooldown — corruption is a one-shot
            // categorisation, not a flaky-network counter.
            _sync.pageFailureCount.remove(pageFileName);
            _sync.pageFailureCooldownUntil.remove(pageFileName);
            // Remember the exact server ETag we just confirmed corrupt
            // so subsequent pull cycles before save() lands skip the
            // GET entirely (the bad bytes are stable; re-downloading
            // them just burns bandwidth).
            final corruptEtag = run.remotePageEtags[pageFileName];
            if (corruptEtag != null) {
              _sync.knownCorruptEtags[pageFileName] = corruptEtag;
            }
            print('[Canvas] Page $pageFileName: server-side JSON '
                'corruption detected ($e) — scheduling heal via '
                're-upload from local copy');
            return;
          }
          if (attempt == maxAttempts - 1) break;
          // Exponential backoff: 200 ms, 600 ms, 1.8 s.
          await Future.delayed(Duration(milliseconds: 200 * (1 << attempt)));
          // Abort all further attempts if the notebook was closed.
          if (_core.isDisposed || _state?.metadata.id != s.metadata.id) return;
          if (_sync.pullAbandoned) return;
        }
      }
      failedPages.add(pageFileName);
      _sync.pullHadFailures = true;
      // Track consecutive failures so we can apply a cooldown next pull.
      final fc = (_sync.pageFailureCount[pageFileName] ?? 0) + 1;
      _sync.pageFailureCount[pageFileName] = fc;
      if (fc >= maxConsecutiveFailures) {
        _sync.pageFailureCooldownUntil[pageFileName] =
            DateTime.now().add(pageCooldown);
        print('[Canvas] Page $pageFileName failed $fc times — '
            'applying ${pageCooldown.inSeconds}s cooldown');
      }
      print('[Canvas] Failed to pull page $pageFileName '
          'after $maxAttempts attempts: $lastError');
    }

    // Pull pages with explicit concurrency cap (NOT via the IOClient pool).
    // The pool's queueing piles every in-flight GET onto the same N
    // sockets — when those go stale together (typical Tailscale signature:
    // middlebox closes idle keep-alive after ~30 s), dozens of queued
    // requests all surface "Connection closed" before the circuit
    // breaker rebuilds the client. With an explicit worker pool we only
    // ever have [batchSize] requests in flight: a stale-pool burst trips
    // ONE rebuild, the next batchSize requests use the fresh pool, and
    // the cascade stops at batchSize instead of pagesToPull.length.
    final batchSize =
        await parallelCallsFor(syncService.remote, pagesToPull.length);
    final queue = List<String>.from(pagesToPull);
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        if (_core.isDisposed || _state?.metadata.id != s.metadata.id) return;
        if (_sync.pullAbandoned) return;
        final fn = queue.removeLast();
        await pullOne(fn);
      }
    }

    final workers = List.generate(
        batchSize < queue.length ? batchSize : queue.length, (_) => worker());
    await Future.wait(workers);
    // Progress across the batches of this big pull; reset when it is done.
    if (_sync.batchTotal > 0) {
      _sync.batchDone += completed.length;
      if (run.deferred.isEmpty) {
        _sync.batchDone = 0;
        _sync.batchTotal = 0;
      }
    }
    // A corrupt server page this device never had cannot be healed by a
    // re-upload: healing marked the notebook dirty and rewrote its metadata
    // on every pull, forever. Left alone until another device rewrites it.
    // Page residency: a page kept on disk HAS a local copy (hasPage covers
    // memory and the store), so it is healable too — the save loads it
    // from the store. Flag off _pagesOnDisk is always empty: same result.
    final unhealable = corruptedPages
        .where((fn) => !s.pages.containsKey(fn) && !_core.hasPage(fn))
        .toList();
    if (unhealable.isNotEmpty) {
      corruptedPages.removeWhere(unhealable.contains);
      unawaited(CrashLogger.append('[Pull] unreadable on the server and '
          'not on this device, left alone: ${unhealable.join(",")}'));
    }
    run.completed = completed;
    run.failedPages = failedPages;
    run.corruptedPages = corruptedPages;
    run.cooledDown = cooledDown;
  }

  /// Stage 4: the assets the pulled pages need, current page first.
  Future<void> _downloadAssets(_PullRun run) async {
    final s = run.s;
    final syncService = run.syncService;
    final updatedPages = run.updatedPages;
    final updatedAssets = run.updatedAssets;
    // Download new assets in parallel
    // Collect asset references from both assetReferences list AND image elements.
    //
    // An asset is considered "missing" and worth pulling from the server if:
    //   1. It's NOT in the local assetBytes map, OR
    //   2. It IS in the local map but flagged as corrupt — this is the
    //      heal path for the historic 1024-aligned-truncation bug. If
    //      another device re-uploaded clean bytes after we cached the
    //      corrupt copy, the path hasn't changed and the previous
    //      `containsKey` short-circuit kept the broken bytes forever.
    //      Re-fetching forces a fresh decode attempt; on success
    //      `_decodeAndCacheImage` clears the corrupt flag.
    final missingAssets = <String>{};
    bool needsHeal(String ref) =>
        !_knownAbsent(ref) &&
        (!updatedAssets.containsKey(ref) ||
            _assets.corruptAssetIds.contains(ref));
    for (final page in updatedPages.values) {
      // Only what an image element draws: assetReferences is append-only and
      // keeps ids of deleted images, which were fetched (404) on every pull.
      for (final el in page.layers.content) {
        el.map(
          unknown: (_) {},
          stroke: (_) {},
          text: (_) {},
          shape: (_) {},
          math: (_) {},
          image: (img) {
            final path = img.data.assetPath;
            if (path.isNotEmpty && needsHeal(path)) {
              missingAssets.add(path);
            }
          },
        );
      }
    }
    // Page residency: assets of pages written straight to the store never
    // enter updatedPages; their image ids are tracked separately so the
    // download below still covers them (and prune never orphans them).
    for (final ref in run.pulledAssetRefs) {
      if (needsHeal(ref)) missingAssets.add(ref);
    }
    // Drop the cached bytes for any asset we're about to re-pull so the
    // download path actually writes the fresh bytes back instead of
    // short-circuiting on "already in updatedAssets".
    for (final ref in missingAssets) {
      updatedAssets.remove(ref);
    }
    // ── Asset download: priority (current page) sync, rest in background ─
    //
    // Previously the entire asset download was awaited inline before the
    // function could return. For an asset-heavy notebook (Automotive: 200+
    // assets / 60+ MB) over Tailscale the awaited pull took 2-5 minutes,
    // and the meta-ETag persist (which happens AFTER this function returns)
    // never ran if the user closed the app during that window. Result:
    // every reopen replayed a full 389-page slow-path pull because
    // `_sync.remoteMetaEtag` was still null on disk.
    //
    // Now we only await the current page's assets (so the visible page
    // renders correctly when this function returns); the rest fire as an
    // unawaited background task that updates `state.assetBytes` incremen-
    // tally and marks the notebook dirty so the next save flushes them to
    // the .abelnote zip. The ETag can advance as soon as page commit + local
    // save complete, independent of asset progress.
    if (missingAssets.isNotEmpty) {
      final maxAssetConcurrency =
          (defaultTargetPlatform == TargetPlatform.iOS ||
                  defaultTargetPlatform == TargetPlatform.android)
              ? 4
              : 6;
      final notebookId = s.metadata.id;
      final curPageRefs =
          _assets.refsForPage(s.currentPageIndex, s.document, updatedPages);
      final priorityList = missingAssets.where(curPageRefs.contains).toList();
      final backgroundList =
          missingAssets.where((r) => !curPageRefs.contains(r)).toList();

      Future<(String, Uint8List?, Object?)> pullOneAsset(String ref) async {
        const maxAttempts = 3;
        Object? lastError;
        for (var attempt = 0; attempt < maxAttempts; attempt++) {
          try {
            final data = await syncService.downloadDeltaAsset(notebookId, ref);
            return (ref, data, null);
          } catch (e) {
            lastError = e;
            // Not on the server: retrying (now or next pull) can't help.
            if (e is RemoteStoreException && e.statusCode == 404) {
              _sync.absentRemoteAssets[ref] = DateTime.now();
              unawaited(CrashLogger.append('[Pull] asset missing on the '
                  'server, asked again in 10 min: $ref'));
              break;
            }
            if (attempt == maxAttempts - 1) break;
            await Future.delayed(Duration(milliseconds: 200 * (1 << attempt)));
            if (_core.isDisposed || _state?.metadata.id != notebookId) {
              return (ref, null, lastError);
            }
          }
        }
        return (ref, null, lastError);
      }

      // Priority pass: await current-page assets so the visible page renders
      // correctly when the function returns.
      final priorityDownloaded = <String, Uint8List>{};
      for (var i = 0; i < priorityList.length; i += maxAssetConcurrency) {
        if (_core.isDisposed) break;
        final batch = priorityList.skip(i).take(maxAssetConcurrency);
        final batchResults = await Future.wait(batch.map(pullOneAsset));
        for (final (ref, data, err) in batchResults) {
          if (data != null) {
            updatedAssets[ref] = data;
            priorityDownloaded[ref] = data;
            run.anyPageChanged = true;
          } else if (err != null) {
            print('[Canvas] Failed to pull priority asset $ref: $err '
                '(will retry next pull)');
          }
        }
      }
      if (priorityDownloaded.isNotEmpty) {
        for (final entry in priorityDownloaded.entries) {
          unawaited(_assets.decodeAndCache(entry.key, entry.value));
        }
      }

      // Background pass: fire-and-forget. Aborts if the user switches notebooks.
      //
      // Previously this `state = state!.copyWith(assetBytes: merged)` ran
      // PER-BATCH — and `merged` was a fresh `Map<String, Uint8List>.from(50MB)`
      // every iteration, plus every state mutation cascaded into a full
      // rebuild of the canvas widget tree (which `ref.watch(canvasProvider)`s
      // the entire state). On a 60-asset notebook the rebuild storm + Map
      // re-allocations alone burned a CPU core for the whole download
      // window. Now we accumulate every batch into a local map and commit
      // ONCE at the end of the pass — image decoding still streams in
      // (each batch fires `_decodeAndCacheImage` so the canvas can show
      // them as soon as they're decoded).
      //
      // We also no longer flip `isDirty=true`: the assets are reachable
      // from `_pageJsonCache` lookups and will be flushed by the NEXT
      // user-driven save, which is enough — flipping dirty here triggered
      // a full-notebook 50 MB ZIP rebuild + remote sync just because some
      // bytes arrived from the server, which is exactly the work we want
      // to avoid.
      if (backgroundList.isNotEmpty) {
        unawaited(() async {
          final bgDownloaded = <String, Uint8List>{};
          int bgOk = 0;
          int bgFailed = 0;
          for (var i = 0; i < backgroundList.length; i += maxAssetConcurrency) {
            if (_core.isDisposed || _state?.metadata.id != notebookId) break;
            final batch = backgroundList.skip(i).take(maxAssetConcurrency);
            final batchResults = await Future.wait(batch.map(pullOneAsset));
            for (final (ref, data, err) in batchResults) {
              if (data != null) {
                bgDownloaded[ref] = data;
                bgOk++;
                // Decode now so the canvas paints the asset as soon as
                // each batch resolves — _decodeAndCacheImage updates
                // state.imageCache atomically and is independent of the
                // assetBytes commit below.
                unawaited(_assets.decodeAndCache(ref, data));
              } else if (err != null) {
                bgFailed++;
                print('[Canvas] Failed to pull bg asset $ref: $err '
                    '(will retry next pull)');
              }
            }
          }
          print('[Canvas] Background asset pull done: '
              '$bgOk/${backgroundList.length} ok, $bgFailed failed');
          // Single commit at the end. Skip if the notifier was disposed
          // or the notebook closed mid-pass — without the _disposed check
          // a post-dispose `state = ...` would set a value on a notifier
          // Riverpod considers torn-down, surfacing as "tried to use
          // ProviderContainer after it was disposed" if any listener
          // outlives the dispose.
          if (!_core.isDisposed &&
              bgDownloaded.isNotEmpty &&
              _state != null &&
              _state!.metadata.id == notebookId) {
            final merged = Map<String, Uint8List>.from(_state!.assetBytes)
              ..addAll(bgDownloaded);
            _state = _state!.copyWith(assetBytes: merged);
            // Anything we just pulled from the server is by definition
            // server-confirmed. Mark these as eligible for future
            // server-side DELETE (used by _pruneOrphanAssets).
            _sync.uploadedAssetKeys.addAll(bgDownloaded.keys);
          }
        }());
      }
    }
    run.missingAssets = missingAssets;
  }

  bool _knownAbsent(String ref) {
    final at = _sync.absentRemoteAssets[ref];
    if (at == null) return false;
    if (DateTime.now().difference(at) < SyncPull._absentAssetRetry) return true;
    _sync.absentRemoteAssets.remove(ref);
    return false;
  }
}
