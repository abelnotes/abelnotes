part of '../notebook_provider.dart';

extension NotebookListFetch on NotebookListNotifier {
  /// Re-reads the cards from the local database, without touching the server.
  Future<void> reloadFromLocal() =>
      _loadFromLocalDb(_ref.read(fileServiceProvider));

  /// Build notebook entries directly from local SQLite metadata (no ZIP parsing).
  Future<void> _loadFromLocalDb(FileService fileService) async {
    final allMeta = await fileService.getAllNotebookMeta();
    if (allMeta.isEmpty) {
      _st = const AsyncValue.data([]);
      return;
    }

    // A root file still queued means other devices can't see the notebook,
    // whatever the delta sync says: the card must not read as synced.
    final pendingRoots = await PendingRootUploads.load();
    pendingRemoteDeletes.value = (await PendingRemoteDeletes.load()).length;
    final serverless = _ref.read(syncServiceProvider)?.isOffline ?? true;
    final entries = <NotebookEntry>[];
    for (final row in allMeta) {
      if (isDeletedHere(row['id'] as String)) continue;
      final e = _notebookEntryFromRow(row);
      entries.add(e.copyWith(
        isLocal: e.isLocal || pendingRoots.contains(e.metadata.id),
        neverUploaded: pendingRoots.contains(e.metadata.id),
        serverless: serverless,
      ));
    }
    entries
        .sort((a, b) => b.metadata.modifiedAt.compareTo(a.metadata.modifiedAt));
    _st = AsyncValue.data(entries);
  }

  /// Create a NotebookEntry from a DB row without parsing ZIP.
  NotebookEntry _notebookEntryFromRow(Map<String, dynamic> row) {
    return NotebookEntry(
      metadata: NotebookMetadata(
        id: row['id'] as String,
        title: row['title'] as String? ?? 'Untitled',
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.now(),
        modifiedAt:
            DateTime.tryParse(row['local_modified_at'] as String? ?? '') ??
                DateTime.now(),
        coverColor: row['cover_color'] as int? ?? 0xFF1565C0,
        coverStyle: row['cover_style'] as String? ?? 'default',
        paperType: row['paper_type'] as String? ?? 'lined',
        pageCount: row['page_count'] as int? ?? 0,
      ),
      remotePath: row['remote_path'] as String? ?? '',
      lastSynced: row['remote_modified_at'] != null
          ? DateTime.tryParse(row['remote_modified_at'] as String)
          : null,
      isLocal: row['sync_status'] != 'synced',
      localOnly: (row['local_only'] as int? ?? 0) == 1,
      notOnDevice: (row['download_skipped'] as int? ?? 0) != 0,
    );
  }

  /// Which of [ids] have a delta folder on the server; one that can't be
  /// told now is left out.
  Future<Set<String>> _deltaFoldersAlive(
      SyncService sync, List<String> ids) async {
    const atOnce = 6;
    final alive = <String>{};
    for (var i = 0; i < ids.length; i += atOnce) {
      await Future.wait(ids.skip(i).take(atOnce).map((id) async {
        try {
          if (await sync.deltaFolderExists(id)) alive.add(id);
        } catch (_) {}
      }));
    }
    return alive;
  }

  /// Downloads a notebook this device lists but does not hold and stores it.
  /// Concurrent calls for the same id share one download.
  /// Throws [ServerUnreachableException] soon after the server goes silent.
  Future<ExplodedNotebook> fetchToDevice(String id, String remotePath) async {
    try {
      final r = await whileReachable(
        _ref.read(remoteStoreProvider),
        _fetchShared(id, remotePath),
        firstCheck: serverUnreachable.value
            ? Duration.zero
            : const Duration(seconds: 1),
      );
      if (mounted) serverUnreachable.value = false;
      return r;
    } catch (e) {
      if (mounted && isServerUnreachable(e)) serverUnreachable.value = true;
      rethrow;
    }
  }

  Future<ExplodedNotebook> _fetchShared(String id, String remotePath) {
    return _fetching[id] ??= () async {
      try {
        final sync = _ref.read(syncServiceProvider);
        if (sync == null || sync.isOffline) throw NoLocalCopyOfflineException();
        fetchProgress.value = {...fetchProgress.value, id: (done: 0, total: 0)};
        void progress(int done, int total) {
          if (!mounted) return;
          fetchProgress.value = {
            ...fetchProgress.value,
            id: (done: done, total: total),
          };
        }

        // Page residency: pages go to disk as they arrive, never all in RAM.
        if (CanvasNotifier.pageResidency) {
          return await _fetchToStore(sync, id, remotePath, progress);
        }
        final r =
            await sync.downloadWhole(id, remotePath, onProgress: progress);
        try {
          await _storeFetched(
              _ref.read(fileServiceProvider), id, remotePath, r);
        } catch (e) {
          // Still openable from memory; the next open downloads it again.
          debugPrint('[Library] storing fetched $id failed: $e');
          unawaited(CrashLogger.append('[Fetch] store $id failed: $e'));
        }
        return r;
      } finally {
        _fetching.remove(id);
        if (mounted) {
          fetchProgress.value = {...fetchProgress.value}..remove(id);
        }
      }
    }();
  }

  /// [fetchToDevice] with page residency: every page and asset is written to
  /// a side store as it arrives and dropped, the store swaps in whole at
  /// the end. The result carries no pages and no assets: the caller opens
  /// from the store. Throws when a page the document lists did not arrive,
  /// leaving any old copy untouched.
  Future<ExplodedNotebook> _fetchToStore(SyncService sync, String id,
      String remotePath, DownloadProgress progress) async {
    final fileService = _ref.read(fileServiceProvider);
    final build = fileService.beginStoreBuild(id);
    final written = <String>{};
    try {
      final r = await sync.downloadWhole(id, remotePath, onProgress: progress,
          onPage: (fn, page) async {
        await build.addPage(fn, encodePageBytes(page));
        written.add(fn);
      }, onAsset: build.addAsset);
      final missing = r.document.pages
          .map((e) => e.fileName)
          .where((f) => f.isNotEmpty && !written.contains(f))
          .toList();
      if (missing.isNotEmpty) {
        throw StateError('${missing.length} page(s) of $id did not arrive');
      }
      await build.finish(
        metadataJson: utf8.encode(jsonEncode(r.metadata.toJson())),
        documentJson: utf8.encode(jsonEncode(r.document.toJson())),
        symbolsJson: r.symbolLibraries.isEmpty
            ? null
            : utf8.encode(jsonEncode(r.symbolLibraries)),
      );
      await fileService.upsertNotebookMeta(
        id: id,
        title: r.metadata.title,
        remotePath: remotePath,
        localModifiedAt: r.metadata.modifiedAt,
        syncStatus: 'synced',
        fileSize: build.bytes,
        coverColor: r.metadata.coverColor,
        coverStyle: r.metadata.coverStyle,
        paperType: r.metadata.paperType,
        pageCount: r.metadata.pageCount,
        createdAt: r.metadata.createdAt,
      );
      await fileService.setNotebookDownloadSkipped(id, false);
      final t = await _baselineTarget(fileService, id);
      await CanvasNotifier.seedPageEtags(t.dir, id, t.identity, r.pageEtags);
      if (!kIsWeb &&
          r.metadata.paperType == AppConfig.infinitePaperType &&
          r.document.pages.isNotEmpty) {
        try {
          final start = await sync.loadLooseStoreStart(
              fileService.notebookStoreDir(id), null, 0);
          final first = start?.pages[r.document.pages.first.fileName];
          if (first != null) {
            await _ref
                .read(thumbnailServiceProvider)
                .renderAndCache(id, first, assetBytes: start!.assets);
          }
        } catch (_) {}
      }
      return r;
    } catch (e) {
      await build.abort();
      unawaited(CrashLogger.append('[Fetch] stream $id failed: $e'));
      rethrow;
    }
  }

  Future<void> _storeFetched(FileService fileService, String id,
      String remotePath, ExplodedNotebook r) async {
    final bytes = await SyncService.buildPackageBytes(
      metadata: r.metadata,
      document: r.document,
      pages: r.pages,
      assets: r.assets,
      symbolLibraries: r.symbolLibraries,
    );
    await fileService.saveNotebookFile(id, bytes);
    await fileService.upsertNotebookMeta(
      id: id,
      title: r.metadata.title,
      remotePath: remotePath,
      localModifiedAt: r.metadata.modifiedAt,
      syncStatus: 'synced',
      fileSize: bytes.length,
      coverColor: r.metadata.coverColor,
      coverStyle: r.metadata.coverStyle,
      paperType: r.metadata.paperType,
      pageCount: r.metadata.pageCount,
      createdAt: r.metadata.createdAt,
    );
    await fileService.setNotebookDownloadSkipped(id, false);
    final t = await _baselineTarget(fileService, id);
    await CanvasNotifier.seedPageEtags(t.dir, id, t.identity, r.pageEtags);
    // The preview must show the downloaded sketch, not an older local one.
    if (!kIsWeb &&
        r.metadata.paperType == AppConfig.infinitePaperType &&
        r.document.pages.isNotEmpty) {
      final first = r.pages[r.document.pages.first.fileName];
      if (first != null) {
        try {
          await _ref
              .read(thumbnailServiceProvider)
              .renderAndCache(id, first, assetBytes: r.assets);
        } catch (_) {}
      }
    }
  }

  /// After a sync, brings down the notebooks still waiting for their first
  /// download, one at a time, newest first, so they open without the server.
  /// Phones do it on an unmetered network and with no notebook open (the
  /// decoding would stutter the pen). The web fetches on open: browsers give
  /// it little storage.
  Future<void> prefetchPending() async {
    if (kIsWeb || _prefetching || _prefetchStopped) return;
    final phone = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    _prefetching = true;
    try {
      // The notebook the user taps right after launch goes first.
      await Future.delayed(NotebookListNotifier.prefetchDelay);
      if (!mounted) return;
      final fileService = _ref.read(fileServiceProvider);
      for (final n in await fileService.pendingDownloads()) {
        while (mounted &&
            (_fetching.isNotEmpty ||
                (phone && _ref.read(canvasProvider) != null))) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
        if (!mounted) return;
        final sync = _ref.read(syncServiceProvider);
        if (sync == null || sync.isOffline) return;
        if (!await SyncThrift.canDownloadAhead() || !mounted) return;
        // The open editor owns that notebook's store.
        if (_ref.read(canvasProvider)?.metadata.id == n.id) continue;
        if (!await fileService.isNotebookDownloadSkipped(n.id)) continue;
        try {
          await fetchToDevice(n.id, n.remotePath);
          if (await fileService.isNotebookDownloadSkipped(n.id)) {
            // Could not be stored (disk full?): don't download it every minute.
            _prefetchStopped = true;
            return;
          }
          unawaited(CrashLogger.append('[Prefetch] ${n.id} downloaded'));
          if (mounted) await _loadFromLocalDb(fileService);
        } catch (e) {
          debugPrint('[Library] prefetch of ${n.id} failed: $e');
          // The next sync retries; one broken notebook holds up no other.
          if (isServerUnreachable(e)) return;
          continue;
        }
      }
    } finally {
      _prefetching = false;
    }
  }
}
