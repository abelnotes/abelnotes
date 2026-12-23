part of '../notebook_provider.dart';

extension NotebookListUpload on NotebookListNotifier {
  /// Uploads the root `.abelnote` of notebooks whose create/import PUT never
  /// landed. A 404 check first: a rename or another retry may have written
  /// it since.
  Future<void> _uploadPendingRoots(
    SyncService syncService,
    FileService fileService,
  ) async {
    final pending = await PendingRootUploads.load();
    if (pending.isNotEmpty) {
      unawaited(CrashLogger.append('[Root] pending: ${pending.join(', ')}'));
    }
    for (final id in pending) {
      await _uploadPendingRoot(syncService, fileService, id);
    }
  }

  Future<void> _uploadPendingRoot(
    SyncService syncService,
    FileService fileService,
    String id,
  ) async {
    if (!_rootUploadsInFlight.add(id)) return;
    try {
      final row = await fileService.getNotebookMeta(id);
      final remotePath = row?['remote_path'] as String? ?? '';
      final localOnly = (row?['local_only'] as int? ?? 0) == 1;
      final bytes = row == null || localOnly || remotePath.isEmpty
          ? null
          : await fileService.readNotebookFile(id);
      if (bytes == null) {
        // Deleted, taken off the cloud, or nothing to send: not pending.
        unawaited(CrashLogger.append('[Root] $id dropped: '
            'row=${row != null} localOnly=$localOnly path=$remotePath'));
        await PendingRootUploads.remove(id);
        return;
      }
      // Under the old name it is there already; library sync renames it.
      if (!await syncService.notebookRootExists(remotePath)) {
        SyncService.validateNotebookArchive(bytes, context: 'root retry $id');
        await syncService.uploadNotebookZip(remotePath, bytes);
        storageFull.value = false;
        debugPrint('[Library] Uploaded missing root .abelnote for $id');
        unawaited(CrashLogger.append(
            '[Root] $id uploaded (${bytes.length} bytes) to $remotePath'));
      }
      await PendingRootUploads.remove(id);
      // The card reads the pending set: drop its pending badge now.
      if (mounted) await _loadFromLocalDb(fileService);
    } catch (e) {
      if (e is RemoteStorageFullException) storageFull.value = true;
      debugPrint('[Library] Root upload for $id failed: $e (will retry)');
      unawaited(CrashLogger.append('[Root] $id retry failed: $e'));
    } finally {
      _rootUploadsInFlight.remove(id);
    }
  }

  /// Pushes what a closed notebook failed to upload (dirty_pages), but only
  /// when nobody changed it since this device last synced: the local copy is
  /// then a superset of the server's and needs no merge. Otherwise the
  /// editor does it on open, with its 3-way merge. A pending rename/cover/
  /// tag edit alone ('meta') is patched field by field either way.
  Future<void> _pushUnpushed(
      SyncService syncService, FileService fileService, String id) async {
    final keys = await fileService.dirtyPagesOf(id);
    if (keys.isEmpty) return;
    if (await _ownedByEditor(id)) return; // an editor owns it
    // Only the dirty pages and assets: a big notebook is never decoded whole.
    final local = await syncService.loadLooseStorePartial(
        fileService.notebookStoreDir(id),
        keys.where((k) => k != 'meta' && !k.startsWith('asset:')), [
      for (final k in keys)
        if (k.startsWith('asset:')) k.substring(6)
    ]);
    if (local == null) return;
    final m = local.metadata;
    if (keys.length == 1 && keys.contains('meta')) {
      await _patchDeltaMetadata(
          syncService,
          id,
          (r) => r.copyWith(
              title: m.title,
              coverColor: m.coverColor,
              coverStyle: m.coverStyle,
              tags: m.tags,
              modifiedAt: m.modifiedAt));
      await fileService.clearDirtyPages(id);
      unawaited(CrashLogger.append('[Unpushed] $id metadata patched'));
      return;
    }
    // Listed but unreadable: not sent, and their marks stay.
    final listed = {for (final e in local.document.pages) e.fileName};
    final unreadable = {
      for (final k in keys)
        if (listed.contains(k) && !local.pages.containsKey(k)) k,
    };
    if (unreadable.isNotEmpty) {
      unawaited(CrashLogger.append('[Unpushed] $id: ${unreadable.length} pages '
          'unreadable, kept as not sent'));
      if (unreadable.length == keys.difference({'doc', 'meta'}).length) return;
    }
    final prefs = await SharedPreferences.getInstance();
    final t = await _baselineTarget(fileService, id);
    final base = await SyncBaselines.read(t.dir, id, t.identity);
    final known = base.metaEtag;
    final remote = await syncService.getDeltaMetaEtag(id);
    if (known == null || remote == null) {
      unawaited(CrashLogger.append(
          '[Unpushed] $id left for the editor (server _st unknown)'));
      return;
    }
    final serverMoved = remote != known;
    if (serverMoved &&
        !await _serverMoveIsDisjoint(
            syncService, prefs, id, keys, local, base.pageEtags)) {
      if (await _adoptIfServerHasIt(
          syncService, fileService, prefs, id, keys, local)) {
        return;
      }
      needsOpenToUpload.value = {...needsOpenToUpload.value, id};
      unawaited(CrashLogger.append(
          '[Unpushed] $id left for the editor (server moved)'));
      return;
    }
    final pages = {
      for (final k in keys)
        if (local.pages.containsKey(k)) k: local.pages[k]!,
    };
    final assets = <String, Uint8List>{
      for (final k in keys)
        if (k.startsWith('asset:') && local.assets.containsKey(k.substring(6)))
          k.substring(6): local.assets[k.substring(6)]!,
    };
    // Deletions the editor queued but couldn't send (same keys it reads).
    final pageDeletes =
        prefs.getStringList('pending_page_deletes_$id') ?? const <String>[];
    final assetDeletes =
        openNames(prefs.getStringList('pending_asset_deletes_$id') ?? const []);
    final knownPageEtags = base.pageEtags;
    final ({
      String? metaEtag,
      Map<String, String> pageEtags,
      List<String> failedPageDeletes,
      List<String> failedAssetDeletes,
      String? docVersion,
    }) res;
    try {
      res = await syncService.syncDelta(
        notebookId: id,
        metadata: m,
        document: local.document,
        dirtyPages: pages,
        dirtyAssets: assets.isEmpty ? null : assets,
        symbolLibraries:
            local.symbolLibraries.isNotEmpty ? local.symbolLibraries : null,
        deletedPageFileNames: pageDeletes.isEmpty ? null : pageDeletes,
        deletedAssetFileNames: assetDeletes.isEmpty ? null : assetDeletes,
        pageBaseVersions: {
          for (final k in pages.keys)
            if (knownPageEtags[k] != null) k: knownPageEtags[k]!,
        },
      );
    } on RemotePagesChangedException catch (e) {
      // Another device edited the same pages: only the editor can merge.
      await SyncBaselines.write(t.dir, id, t.identity,
          pushedPages: e.uploadedEtags);
      if (await _adoptIfServerHasIt(
          syncService, fileService, prefs, id, keys, local)) {
        return;
      }
      needsOpenToUpload.value = {...needsOpenToUpload.value, id};
      unawaited(CrashLogger.append(
          '[Unpushed] $id left for the editor (${e.fileNames.length} pages '
          'changed on the server)'));
      return;
    }
    // Deletes that failed come back; the rest are done.
    await prefs.setStringList(
        'pending_page_deletes_$id', res.failedPageDeletes);
    await prefs.setStringList(
        'pending_asset_deletes_$id', sealNames(res.failedAssetDeletes));
    await prefs.remove('unpushed_base_doc_$id');
    await prefs.remove('unpushed_base_meta_$id');
    if (serverMoved) {
      // Other devices' changes are still to be pulled: keep the old meta etag
      // so the editor sees them, and only record the pages sent here.
      await SyncBaselines.write(t.dir, id, t.identity,
          pushedPages: res.pageEtags);
    } else {
      // The baseline the editor reads, so its first pull knows this is ours:
      // without the pages it re-downloaded (or re-sent) what it just sent.
      await SyncBaselines.write(t.dir, id, t.identity,
          metaEtag: res.metaEtag, pushedPages: res.pageEtags);
    }
    await fileService.clearDirtyPagesOf(id, keys.difference(unreadable));
    if (mounted) {
      needsOpenToUpload.value = ({...needsOpenToUpload.value}..remove(id));
    }
    storageFull.value = false; // the server just took a write
    unawaited(CrashLogger.append(
        '[Unpushed] $id pushed ${pages.length} pages, ${assets.length} assets'));
  }

  /// The server moved, but to exactly what this device still has to send
  /// (two devices closed after folding the same strokes): take its versions
  /// as ours instead of flagging a conflict. Any doubt answers false.
  Future<bool> _adoptIfServerHasIt(
      SyncService syncService,
      FileService fileService,
      SharedPreferences prefs,
      String id,
      Set<String> keys,
      LooseStoreContents local) async {
    if ((prefs.getStringList('pending_page_deletes_$id') ?? const [])
            .isNotEmpty ||
        (prefs.getStringList('pending_asset_deletes_$id') ?? const [])
            .isNotEmpty) {
      return false;
    }
    try {
      final pageKeys = <String>[];
      final remote = await syncService.downloadDeltaMeta(id);
      for (final k in keys) {
        if (k == 'doc') {
          if (documentStructurallyDiffers(remote.document, local.document)) {
            return false;
          }
        } else if (k == 'meta') {
          final r = remote.metadata;
          final m = local.metadata;
          if (r.title != m.title ||
              r.coverColor != m.coverColor ||
              r.coverStyle != m.coverStyle ||
              !listEquals(r.tags, m.tags)) {
            return false;
          }
        } else if (k.startsWith('asset:') || !local.pages.containsKey(k)) {
          return false;
        } else {
          pageKeys.add(k);
        }
      }
      final versions = await syncService.getRemotePageEtags(id);
      for (final k in pageKeys) {
        if (versions[k] == null) return false;
        final server = await syncService.downloadDeltaPage(id, k);
        if (!samePageContent(server, local.pages[k]!)) return false;
      }
      final t = await _baselineTarget(fileService, id);
      // Meta etag kept: other changes of the server still get pulled.
      await SyncBaselines.write(t.dir, id, t.identity, pushedPages: {
        for (final k in pageKeys) k: versions[k]!,
      });
      await fileService.clearDirtyPages(id);
      await prefs.remove('unpushed_base_doc_$id');
      await prefs.remove('unpushed_base_meta_$id');
      if (mounted) {
        needsOpenToUpload.value = ({...needsOpenToUpload.value}..remove(id));
      }
      unawaited(CrashLogger.append('[Unpushed] $id already on the server '
          '(${pageKeys.length} pages, same content): nothing to merge'));
      return true;
    } catch (e) {
      debugPrint('[Library] Cannot compare $id with the server: $e');
      return false;
    }
  }

  Future<bool> _serverMoveIsDisjoint(
      SyncService syncService,
      SharedPreferences prefs,
      String id,
      Set<String> keys,
      LooseStoreContents local,
      Map<String, String> knownPages) async {
    try {
      final baseDocRaw =
          LocalVault.openText(prefs.getString('unpushed_base_doc_$id') ?? '');
      final baseMetaRaw =
          LocalVault.openText(prefs.getString('unpushed_base_meta_$id') ?? '');
      final server = await syncService.downloadDeltaMeta(id);
      return serverMoveIsDisjoint(
        dirtyPageKeys: keys,
        knownPageEtags: knownPages,
        serverPageEtags: await syncService.getRemotePageEtags(id),
        baseDocument: baseDocRaw.isNotEmpty
            ? DocumentStructure.fromJson(
                jsonDecode(baseDocRaw) as Map<String, dynamic>)
            : local.document,
        serverDocument: server.document,
        baseMetadata: baseMetaRaw.isNotEmpty
            ? NotebookMetadata.fromJson(
                jsonDecode(baseMetaRaw) as Map<String, dynamic>)
            : local.metadata,
        serverMetadata: server.metadata,
      );
    } catch (e) {
      debugPrint('[Library] Cannot tell whether $id moved elsewhere: $e');
      return false;
    }
  }

  /// After a whole-notebook upload the server holds exactly these versions;
  /// without them the editor's first pull downloads every page again.
  Future<void> _recordFullUploadEtags(
      String id, String? metaEtag, Map<String, String> pageEtags) async {
    final t = await _baselineTarget(_ref.read(fileServiceProvider), id);
    await SyncBaselines.write(t.dir, id, t.identity,
        metaEtag: metaEtag, pageEtags: pageEtags);
  }

  /// The first save of an open notebook creates its server folder with only
  /// the pages it changed; a copy or an import opened before its first upload
  /// still owes the others. Sends them a batch at a time; false when some are
  /// left for the next cycle.
  Future<bool> _sendNeverSentPages(
      SyncService syncService, FileService fileService, String id) async {
    if (await _ownedByEditor(id)) return true; // it does this itself
    final dir = fileService.notebookStoreDir(id);
    final idx = await syncService.loadLooseStoreIndex(dir);
    if (idx == null) return true;
    final t = await _baselineTarget(fileService, id);
    final sent = (await SyncBaselines.read(dir, id, t.identity)).pageEtags;
    if (sent.isEmpty) return true; // nothing known: the editor sorts it out
    final suspects = [
      for (final e in idx.document.pages)
        if (!sent.containsKey(e.fileName) && idx.pageFiles.contains(e.fileName))
          e.fileName,
    ];
    if (suspects.isEmpty) return true;
    final onServer =
        (await syncService.getRemoteChangeState(id)).pageEtags.keys.toSet();
    if (onServer.isEmpty) return false;
    final missing = [
      for (final fn in suspects)
        if (!onServer.contains(fn)) fn,
    ];
    for (var i = 0; i < missing.length; i += 40) {
      final batch = missing.skip(i).take(40).toList();
      final loaded = await syncService.loadStorePages(dir, batch);
      await fileService.addDirtyPages(id, [
        ...loaded.pages.keys,
        for (final page in loaded.pages.values) ...[
          for (final key in page.assetReferences) 'asset:$key',
          if (page.layers.background.pdfAsset case final bg?) 'asset:$bg',
          for (final el in page.layers.content)
            if (el is ImageElement && el.data.assetPath.isNotEmpty)
              'asset:${el.data.assetPath}',
        ],
        'doc',
      ]);
      await _pushUnpushed(syncService, fileService, id);
      final left = await fileService.dirtyPagesOf(id);
      if (left.any(loaded.pages.containsKey)) return false;
      if (loaded.pages.length < batch.length) return false;
    }
    if (missing.isNotEmpty) {
      unawaited(CrashLogger.append(
          '[Unpushed] $id: ${missing.length} pages the server never got, sent'));
    }
    return true;
  }

  Future<void> _retryDirtyRows(
    SyncService syncService,
    FileService fileService,
    List<Map<String, dynamic>> dirtyRows,
  ) async {
    debugPrint(
        '[Library] Retrying ${dirtyRows.length} pending notebook uploads');
    unawaited(CrashLogger.append(
      '[Retry] ${dirtyRows.length} pending notebooks to re-upload',
    ));

    for (final row in dirtyRows) {
      final id = row['id'] as String?;
      final remotePath = row['remote_path'] as String?;
      if (id == null || remotePath == null || remotePath.isEmpty) continue;
      if (isDeletedHere(id)) continue;

      // ── SAFETY: never retry-upload a notebook whose delta folder is
      // alive on the server. Re-uploading ALL pages as 'dirty' would
      // overwrite whatever another device (e.g. iPad) uploaded while this
      // device was offline — and it usually DID, because the whole point
      // of cross-device sync is that other devices make progress too.
      //
      // The canvas pull/save path handles per-page reconciliation with
      // proper dirty-detection. If this notebook has any local-only
      // changes, those will be uploaded when the user next opens it.
      //
      // This retry path is now only for legacy notebooks that were
      // created offline and never made it to the delta folder at all —
      // i.e. the original 'created local, immediate sync attempt failed'
      // scenario this retry was added for.
      try {
        final deltaAlive = await syncService.deltaFolderExists(id, fresh: true);
        if (deltaAlive) {
          debugPrint('[Library] Skipping full-notebook retry for $id — '
              'delta folder is alive on server, canvas pull/save handles '
              'per-page reconciliation');
          try {
            await _pushUnpushed(syncService, fileService, id);
            if (!await _sendNeverSentPages(syncService, fileService, id)) {
              continue;
            }
          } catch (e) {
            if (e is RemoteStorageFullException ||
                (e is MetadataCommitFailedException &&
                    e.cause is RemoteStorageFullException)) {
              storageFull.value = true;
            }
            unawaited(CrashLogger.append('[Unpushed] $id push failed: $e'));
            continue; // still pending: pages may be missing with no mark left
          }
          // Clear the dirty flag since the delta folder IS the committed
          // _st; the DB's 'modified' flag was a vestige from an earlier
          // save path that never got cleared.
          try {
            await fileService.markNotebookSynced(id, row['etag'] as String?);
          } catch (_) {}
          continue;
        }
      } catch (_) {
        // If we can't even check the delta folder, we have no business
        // firing a heavy re-upload. Bail until next cycle.
        debugPrint(
            '[Library] Skipping retry for $id — cannot verify server _st');
        continue;
      }

      // Delta folder absent. Was it ever here? Then another device deleted
      // the notebook: bootstrapping it again would resurrect it behind their
      // back, so it stays on this device until the user resumes sync.
      try {
        if (await _deletedOnServer(syncService, fileService, id, row)) {
          await _keepAfterRemoteDelete(fileService, id);
          continue;
        }
      } catch (e) {
        debugPrint(
            '[Library] Skipping retry for $id — cannot verify server state: $e');
        continue;
      }

      try {
        final pushedKeys = await fileService.dirtyPagesOf(id);
        final localData = await fileService.readNotebookFile(id);
        if (localData == null) continue;
        final result = syncService.parseNotebookMetadata(localData);
        // Single ZIP walk for pages + assets + symbols (was 3 decodes).
        final contents = syncService.extractNotebookContents(localData);
        final allPages = contents.pages;
        final allAssets = contents.assets;
        final symbolLibraries = contents.symbolLibraries;

        // Legacy path: no delta folder yet, do a full upload to bootstrap
        // the notebook on the server.
        final res = await syncService.syncDelta(
          notebookId: id,
          metadata: result.metadata,
          document: result.document,
          dirtyPages: allPages,
          dirtyAssets: allAssets.isNotEmpty ? allAssets : null,
          symbolLibraries: symbolLibraries.isNotEmpty ? symbolLibraries : null,
        );
        // Every page and the metadata read above just went up.
        await fileService.clearDirtyPagesOf(id, pushedKeys);
        await fileService.markNotebookSynced(id, res.metaEtag);
        await _recordFullUploadEtags(id, res.metaEtag, res.pageEtags);
        // The root file is what other devices list; without it the folder
        // just written is invisible to them.
        await PendingRootUploads.add(id);
        await _uploadPendingRoot(syncService, fileService, id);
        debugPrint(
            '[Library] Retried upload OK for $id (bootstrapped delta folder)');
      } catch (e) {
        debugPrint(
            '[Library] Retry upload failed for $id: $e (will retry next cycle)');
      }
    }
  }
}
