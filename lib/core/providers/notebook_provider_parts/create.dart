part of '../notebook_provider.dart';

extension NotebookListCreate on NotebookListNotifier {
  /// Copies a notebook under a fresh id; the copy syncs as a new notebook.
  /// Returns null when this device holds no copy of the source.
  Future<NotebookEntry?> duplicateNotebook(
      NotebookEntry entry, String title) async {
    final syncService = _ref.read(syncServiceProvider);
    final fileService = _ref.read(fileServiceProvider);
    if (syncService == null) return null;
    // Loose store: copy through a StoreBuild a batch of pages at a time and
    // never hold the whole notebook in memory. A null result means the store
    // index could not be read: fall back to the package path below.
    if (await fileService.hasLooseStore(entry.metadata.id)) {
      final copy =
          await _duplicateFromStore(syncService, fileService, entry, title);
      if (copy != null) return copy;
    }

    final localData = await fileService.readNotebookFile(entry.metadata.id);
    if (localData == null) return null;

    final parsed = syncService.parseNotebookMetadata(localData);
    final contents = syncService.extractNotebookContents(localData);
    final d = _duplicateIds(parsed.metadata, parsed.document, title);
    final pages = {
      for (final e in contents.pages.entries)
        e.key: e.value
            .copyWith(pageId: d.pageIds[e.value.pageId] ?? e.value.pageId),
    };

    final package = await syncService.createNotebookPackage(
      metadata: d.metadata,
      document: d.document,
      pages: pages,
      assets: contents.assets.isNotEmpty ? contents.assets : null,
      symbolLibraries:
          contents.symbolLibraries.isNotEmpty ? contents.symbolLibraries : null,
    );
    await fileService.saveNotebookFile(d.newId, package);
    return _finishDuplicate(
      entry: entry,
      title: title,
      newId: d.newId,
      now: d.now,
      metadata: d.metadata,
    );
  }

  /// [_duplicateNotebook] on a loose store: pages copied in batches of 20 and
  /// every asset through a [FileService.beginStoreBuild], swapped in whole at
  /// the end, so no copy of the notebook is ever held in memory. Throws when
  /// a page the document lists did not copy, leaving nothing half-written.
  /// Returns null only when the store index cannot be read (caller falls back
  /// to the package path).
  Future<NotebookEntry?> _duplicateFromStore(SyncService syncService,
      FileService fileService, NotebookEntry entry, String title) async {
    final dir = fileService.notebookStoreDir(entry.metadata.id);
    final idx = await syncService.loadLooseStoreIndex(dir);
    if (idx == null) return null;
    final d = _duplicateIds(idx.metadata, idx.document, title);
    final build = fileService.beginStoreBuild(d.newId);
    try {
      const batchSize = 20;
      final fns = idx.document.pages
          .map((e) => e.fileName)
          .where((f) => f.isNotEmpty)
          .toList();
      for (var i = 0; i < fns.length; i += batchSize) {
        final batch = fns.sublist(
            i, i + batchSize > fns.length ? fns.length : i + batchSize);
        final loaded = await syncService.loadStorePages(dir, batch);
        for (final fn in batch) {
          final page = loaded.pages[fn];
          if (page == null) {
            throw StateError('page $fn of ${entry.metadata.id} did not copy');
          }
          await build.addPage(
              fn,
              encodePageBytes(page.copyWith(
                  pageId: d.pageIds[page.pageId] ?? page.pageId)));
        }
      }
      for (final key in idx.assetKeys) {
        final bytes = await fileService.readStoreAsset(entry.metadata.id, key);
        if (bytes != null) await build.addAsset(key, bytes);
      }
      await build.finish(
        metadataJson: utf8.encode(jsonEncode(d.metadata.toJson())),
        documentJson: utf8.encode(jsonEncode(d.document.toJson())),
        symbolsJson: idx.symbolLibraries.isEmpty
            ? null
            : utf8.encode(jsonEncode(idx.symbolLibraries)),
      );
    } catch (e) {
      await build.abort();
      debugPrint('[Library] Streamed duplicate of ${entry.metadata.id} '
          'failed: $e');
      rethrow;
    }
    return _finishDuplicate(
      entry: entry,
      title: title,
      newId: d.newId,
      now: d.now,
      metadata: d.metadata,
      fileSize: build.bytes,
    );
  }

  /// Everything after the copy is on disk, shared by both paths of
  /// [duplicateNotebook]: PDF sources, the DB row, flags, upload queue, list.
  Future<NotebookEntry> _finishDuplicate({
    required NotebookEntry entry,
    required String title,
    required String newId,
    required DateTime now,
    required NotebookMetadata metadata,
    int? fileSize,
  }) async {
    final fileService = _ref.read(fileServiceProvider);
    final remotePath = AppConfig.remoteNotebookPath(title, newId);
    // Before the root upload packs the store: the copy keeps sharp PDF zoom.
    await PdfSourceStore(fileService.notebookStoreDir(entry.metadata.id))
        .copyTo(PdfSourceStore(fileService.notebookStoreDir(newId)));
    await fileService.upsertNotebookMeta(
      id: newId,
      title: title,
      remotePath: remotePath,
      localModifiedAt: now,
      syncStatus: 'modified',
      fileSize: fileSize,
      coverColor: metadata.coverColor,
      coverStyle: metadata.coverStyle,
      paperType: metadata.paperType,
      pageCount: metadata.pageCount,
      createdAt: now,
    );
    // A copy of a notebook kept off the cloud stays off the cloud.
    if (entry.localOnly) await fileService.setNotebookLocalOnly(newId, true);
    await PendingRootUploads.add(newId);
    if (_ref.read(remoteStoreProvider) != null && !entry.localOnly) {
      unawaited(uploadPendingRootFor(newId));
    }

    final copy = NotebookEntry(
      metadata: metadata,
      remotePath: remotePath,
      isLocal: true,
      localOnly: entry.localOnly,
      serverless: entry.serverless,
    );
    _st = AsyncValue.data([copy, ...(_st.valueOrNull ?? [])]);
    return copy;
  }

  /// Replaces the tag list on a notebook. Persists locally and re-uploads
  /// (best-effort). The `syncStatus` is flipped to `modified` so the next
  /// background sync picks it up when offline.
  /// Other devices read title, cover and tags from the delta metadata.json,
  /// not the root file the edits below rewrite. Patches only those fields on
  /// the server copy: the local metadata may be behind another device's.
  Future<void> _patchDeltaMetadata(
    SyncService syncService,
    String id,
    NotebookMetadata Function(NotebookMetadata) patch,
  ) async {
    final remote = await syncService.downloadDeltaMetadataOnly(id);
    if (remote == null) return; // no delta folder yet
    await syncService.replayMetadataCommit(
      notebookId: id,
      metadataBytes:
          Uint8List.fromList(utf8.encode(jsonEncode(patch(remote).toJson()))),
    );
  }

  /// Applies [edit] to a notebook's metadata, persists it, flips the row to
  /// `modified` and pushes it (best-effort).
  ///
  /// Only metadata.json is rewritten on disk. Rebuilding the whole notebook
  /// from a copy read first undid any page an editor saved in between.
  Future<void> _editNotebookMetadata(
    NotebookEntry entry,
    NotebookMetadata Function(NotebookMetadata) edit,
    String what,
  ) async {
    final syncService = _ref.read(syncServiceProvider);
    final webdav = _ref.read(remoteStoreProvider);
    final fileService = _ref.read(fileServiceProvider);
    if (syncService == null) return;

    final now = stampNow();
    NotebookMetadata? edited;
    final patched =
        await fileService.patchStoredMetadata(entry.metadata.id, (json) {
      edited = edit(NotebookMetadata.fromJson(json)).copyWith(modifiedAt: now);
      return edited!.toJson();
    });
    final updatedMeta = edited;
    if (patched == null || updatedMeta == null) {
      debugPrint('[Library] $what: no local copy of ${entry.metadata.id}');
      return;
    }
    await fileService.upsertNotebookMeta(
      id: updatedMeta.id,
      title: updatedMeta.title,
      remotePath: entry.remotePath,
      localModifiedAt: updatedMeta.modifiedAt,
      syncStatus: 'modified',
      coverColor: updatedMeta.coverColor,
      coverStyle: updatedMeta.coverStyle,
      paperType: updatedMeta.paperType,
      pageCount: updatedMeta.pageCount,
      createdAt: updatedMeta.createdAt,
    );

    var remoteDone = false;
    try {
      if (webdav != null) {
        // The root file is a full copy, built from the disk as it is now.
        final localData = await fileService.readNotebookFile(updatedMeta.id);
        if (localData == null) throw StateError('local copy vanished');
        final result = syncService.parseNotebookMetadata(localData);
        // Single ZIP walk for pages + assets + symbols.
        final contents = syncService.extractNotebookContents(localData);
        final etag = await syncService.uploadNotebook(
          remotePath: entry.remotePath,
          metadata: updatedMeta,
          document: result.document,
          pages: contents.pages,
          assets: contents.assets.isNotEmpty ? contents.assets : null,
          symbolLibraries: contents.symbolLibraries.isNotEmpty
              ? contents.symbolLibraries
              : null,
        );
        await _patchDeltaMetadata(syncService, updatedMeta.id,
            (m) => edit(m).copyWith(modifiedAt: updatedMeta.modifiedAt));
        await fileService.markNotebookSynced(updatedMeta.id, etag);
        remoteDone = true;
      }
    } catch (e) {
      debugPrint('[Library] $what saved locally, remote sync deferred: $e');
      // Stays pending until the delta metadata carries it: the library
      // retry patches it once the server answers.
      await fileService.addDirtyPages(updatedMeta.id, const ['meta']);
    }

    final current = _st.valueOrNull ?? [];
    _st = AsyncValue.data(current.map((e) {
      if (e.metadata.id == entry.metadata.id) {
        return e.copyWith(metadata: updatedMeta, isLocal: !remoteDone);
      }
      return e;
    }).toList());
  }

  /// Change a notebook's cover colour and pattern.
  Future<void> updateNotebookCover(
      NotebookEntry entry, int newCoverColor, String newCoverStyle) {
    return _editNotebookMetadata(
        entry,
        (m) => m.copyWith(coverColor: newCoverColor, coverStyle: newCoverStyle),
        'Cover change');
  }

  /// Rinomina un notebook.
  Future<void> renameNotebook(NotebookEntry entry, String newTitle) {
    return _editNotebookMetadata(
        entry, (m) => m.copyWith(title: newTitle), 'Rename');
  }
}
