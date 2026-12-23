part of '../notebook_provider.dart';

extension NotebookListSyncWithServer on NotebookListNotifier {
  /// Sync with server: only download notebooks whose ETag has changed.
  /// Detects remote deletions and parallelizes downloads.
  Future<void> _syncWithServer(
    SyncService syncService,
    RemoteStore remote,
    FileService fileService,
    int e2eGen,
  ) async {
    final settled = {..._deleteSettled};
    var root = await syncService.listRemoteRoot();
    final e2e = _ref.read(e2eControllerProvider);
    if (e2e.value.mode == E2eMode.off &&
        root.any((i) => !i.isDirectory && i.name == e2eKeyFileName)) {
      // A plain listing holding a key file: encryption is coming on.
      debugPrint('[Library] Key file appeared: sync paused, rechecking');
      unawaited(e2e.recheck(force: true));
      return;
    }
    root = await _adoptLegacyRoots(remote, root);
    unawaited(_ref.read(folderSyncProvider).sync(root: root));
    final remoteFiles = SyncService.notebooksIn(root);
    debugPrint('[Library] PROPFIND returned ${remoteFiles.length} notebooks');

    // Build map of locally cached ETags keyed by remote path, without the
    // extension: a rename half-done by another device must still match.
    final localRows = await fileService.getAllNotebookMeta();
    final localByPath = <String, Map<String, dynamic>>{};
    final localById = <String, Map<String, dynamic>>{};
    for (final row in localRows) {
      final rp = row['remote_path'] as String? ?? '';
      if (rp.isNotEmpty) localByPath[AppConfig.notebookStem(rp)] = row;
      localById[row['id'] as String] = row;
    }

    // Track which remote paths we've seen (to detect deletions)
    final seenRemotePaths = <String>{};

    // A root renamed on the server (an encrypted library drops titles from
    // names, lib/core/e2e/README.md) is the same notebook: its id is in the
    // name. Follow it here instead of taking it for a new one and the old
    // name for a deletion.
    for (final file in remoteFiles) {
      final remotePath = '${AppConfig.defaultRemotePath}${file.name}';
      final stem = AppConfig.notebookStem(remotePath);
      if (localByPath.containsKey(stem)) continue;
      final id = NotebookListNotifier._rootIdRe.firstMatch(file.name)?.group(1);
      final row = id == null ? null : localById[id];
      if (row == null) continue;
      final oldPath = row['remote_path'] as String? ?? '';
      if (oldPath.isNotEmpty &&
          remoteFiles.any((f) =>
              AppConfig.notebookStem(
                  '${AppConfig.defaultRemotePath}${f.name}') ==
              AppConfig.notebookStem(oldPath))) {
        continue; // both names on the server: leave it to the twin rules
      }
      await fileService.setNotebookRemotePath(id!, remotePath);
      final moved = {...row, 'remote_path': remotePath};
      if (oldPath.isNotEmpty) {
        localByPath.remove(AppConfig.notebookStem(oldPath));
        // The cleanup below walks rows by their old name: not a deletion.
        seenRemotePaths.add(AppConfig.notebookStem(oldPath));
      }
      localByPath[stem] = moved;
      unawaited(CrashLogger.append('[Library] $id renamed on server'));
    }
    var changed = false;
    final skipped = <String>[];

    // ── Identify which notebooks need downloading ──
    final toDownload = <({String remotePath, RemoteItem file})>[];
    // Rows we deliberately don't download but still want an accurate card
    // for: refreshed from the tiny delta metadata further down.
    final metaOnlyRows = <Map<String, dynamic>>[];
    // Deleted here, remote delete still queued: downloading it would bring
    // the notebook straight back.
    final deleting = await PendingRemoteDeletes.load();
    final deletingPaths = {
      for (final rp in deleting.values) AppConfig.notebookStem(rp),
      ..._deletedHere.values,
    };
    // The check below asks the server about each notebook whose root moved;
    // one after the other that took a second each at every launch.
    final deltaKnown = await _deltaFoldersAlive(syncService, [
      for (final file in remoteFiles)
        if (localByPath[AppConfig.notebookStem(
                '${AppConfig.defaultRemotePath}${file.name}')]
            case final row?
            when (row['download_skipped'] as int? ?? 0) == 0 &&
                (row['etag'] == null || row['etag'] != file.version))
          row['id'] as String,
    ]);
    for (final file in remoteFiles) {
      final remotePath = '${AppConfig.defaultRemotePath}${file.name}';
      final stem = AppConfig.notebookStem(remotePath);
      seenRemotePaths.add(stem);
      if (deletingPaths.contains(stem)) continue;
      // Renamed on the server since (an encrypted library drops the title).
      final fileId = NotebookListNotifier._rootIdRe.firstMatch(file.name)?.group(1);
      if (deleting.containsKey(fileId) || _deletedHere.containsKey(fileId)) {
        continue;
      }

      final localRow = localByPath[stem];
      final localEtag = localRow?['etag'] as String?;

      // This device was told not to keep this notebook. It stays a stub card
      // until the user opens it; the opener downloads on demand.
      if (localRow != null &&
          (localRow['download_skipped'] as int? ?? 0) != 0) {
        metaOnlyRows.add(localRow);
        continue;
      }

      // Skip if ETag matches — notebook hasn't changed on the server.
      if (localEtag != null && localEtag == file.version) continue;

      // Skip if the currently-open notebook in the canvas owns this row.
      // The canvas has an authoritative in-memory state and just persisted
      // the fresh version locally via RemoteMerge.savePulledLocally / save().
      // Overwriting its .abelnote with the server's stale root ZIP while the
      // user is editing would trample pulled pages (the "orphan page_071
      // hydrated then vanished" bug).
      if (localRow != null) {
        final lrId = localRow['id'] as String?;
        if (lrId != null && await _ownedByEditor(lrId)) {
          debugPrint('[Library] Skipping .abelnote download for $remotePath '
              '(notebook is open in canvas, which owns the local copy)');
          continue;
        }
      }

      // Skip downloading the server .abelnote if a local row AND a delta
      // folder exist on the server.  Delta sync is authoritative for
      // these notebooks and the root .abelnote is a legacy snapshot that
      // no delta-era writer updates; it's typically stale by minutes to
      // hours. Downloading it would rewrite the local cache with old
      // content and reset the library page count (the bug where AICD's
      // 71st hydrated page was immediately overwritten back to 70 by
      // the following library refresh).
      //
      // Falls back to the normal timestamp-based check when the delta
      // folder check fails (network glitch, or genuinely absent delta
      // folder for a legacy single-device notebook).
      if (localRow != null) {
        final lrId = localRow['id'] as String?;
        if (lrId != null) {
          // Network/uncertainty: let the timestamp check below decide.
          if (deltaKnown.contains(lrId)) {
            debugPrint('[Library] Skipping .abelnote download for $remotePath '
                '(delta folder on server is authoritative)');
            // The root changed (rename, cover, tags): pick up the title and
            // cover from the delta metadata, which those edits also patch.
            metaOnlyRows.add(localRow);
            continue;
          }
        }
      }

      // Skip downloading the server .abelnote if local data is NEWER.
      // Notebooks that use delta sync are never re-packaged into the server
      // .abelnote — their local copy is always more up-to-date than the static
      // file on the server.  Re-downloading would corrupt the local cache
      // with stale data and reset the library page-count to an old value.
      // The pull timer inside CanvasNotifier handles actual remote-change
      // detection for delta notebooks.
      if (localRow != null && file.lastModified != null) {
        final localModAt = localRow['local_modified_at'] as String?;
        if (localModAt != null) {
          final localDt = DateTime.tryParse(localModAt);
          if (localDt != null && localDt.isAfter(file.lastModified!)) {
            debugPrint('[Library] Skipping .abelnote download for $remotePath '
                '(local $localDt > server ${file.lastModified})');
            // Even though we skip the download, refresh the DB from the local
            // .abelnote so the library card always shows correct page-count/title.
            // Without this, a notebook that was never opened on this device
            // (so RemoteMerge.savePulledLocally never ran) can show stale metadata.
            final nbId = localRow['id'] as String;
            try {
              final localBytes = await fileService.readNotebookFile(nbId);
              if (localBytes != null) {
                final parsed = syncService.parseNotebookMetadata(localBytes);
                final existingPageCount = localRow['page_count'] as int? ?? 0;
                if (parsed.metadata.pageCount != existingPageCount) {
                  await fileService.refreshNotebookCard(
                    id: nbId,
                    title: parsed.metadata.title,
                    localModifiedAt: parsed.metadata.modifiedAt,
                    coverColor: parsed.metadata.coverColor,
                    coverStyle: parsed.metadata.coverStyle,
                    paperType: parsed.metadata.paperType,
                    pageCount: parsed.metadata.pageCount,
                    createdAt: parsed.metadata.createdAt,
                  );
                  changed = true;
                }
              }
            } catch (e) {
              debugPrint(
                  '[Library] Could not refresh DB from local cache for $nbId: $e');
            }
            continue;
          }
        }
      }

      toDownload.add((remotePath: remotePath, file: file));
    }

    // ── Download changed/new notebooks in parallel (max 4 concurrent) ──
    if (toDownload.isNotEmpty) {
      debugPrint(
          '[Library] Downloading ${toDownload.length} changed notebooks');
      syncProgress.value = (done: 0, total: toDownload.length);
      const maxConcurrent = 4;
      var completed = 0;
      for (var i = 0; i < toDownload.length; i += maxConcurrent) {
        if (!mounted) return; // notifier disposed
        final batch = toDownload.skip(i).take(maxConcurrent);
        final futures = batch.map((item) => _downloadAndCache(
            remote, syncService, fileService, item.remotePath, item.file));
        final results = await Future.wait(futures);
        if (results.any((ok) => ok)) changed = true;
        skipped.addAll(results
            .asMap()
            .entries
            .where((e) => !e.value)
            .map((e) => toDownload[i + e.key].file.name));
        completed += results.length;
        syncProgress.value = (done: completed, total: toDownload.length);
        // Incrementally refresh the library while the batch drains so
        // already-downloaded notebooks appear before the whole sync finishes.
        if (changed && mounted) {
          await _loadFromLocalDb(fileService);
        }
      }
    }

    // ── Lightweight library-meta refresh for ETag-unchanged notebooks ──
    //
    // The root `.abelnote` ETag doesn't move when another device delta-syncs
    // (it writes to `.sync/<id>/*` and never re-packs the root), so the
    // ETag-skip above can leave the library card stuck at an old page
    // count even though the real content moved on.  Fix: for every
    // ETag-unchanged notebook, fetch ONLY `.sync/<id>/metadata.json` (tiny)
    // and upsert its pageCount/title into SQLite.  This is much cheaper
    // than downloading the whole delta tree but keeps the library card
    // accurate between opens.
    final etagUnchanged = <Map<String, dynamic>>[];
    for (final file in remoteFiles) {
      final remotePath = '${AppConfig.defaultRemotePath}${file.name}';
      final localRow = localByPath[AppConfig.notebookStem(remotePath)];
      if (localRow == null) continue;
      final localEtag = localRow['etag'] as String?;
      if (localEtag == null || localEtag != file.version) continue;
      // Only ETag-unchanged notebooks that we didn't already redownload.
      etagUnchanged.add(localRow);
    }
    for (final row in metaOnlyRows) {
      if (!etagUnchanged.any((r) => r['id'] == row['id']))
        etagUnchanged.add(row);
    }
    if (etagUnchanged.isNotEmpty && mounted) {
      const metaConcurrency = 6;
      for (var i = 0; i < etagUnchanged.length; i += metaConcurrency) {
        if (!mounted) return;
        final batch = etagUnchanged.skip(i).take(metaConcurrency).toList();
        final metas = await Future.wait(batch.map((row) {
          final id = row['id'] as String;
          return syncService.downloadDeltaMetadataOnly(id);
        }));
        for (var k = 0; k < batch.length; k++) {
          final row = batch[k];
          final deltaMeta = metas[k];
          if (deltaMeta == null) continue;
          final id = row['id'] as String;
          // A rename/cover/tag edit not yet on the server: the remote copy is
          // the stale side, and copying it here would undo the edit.
          if ((await fileService.dirtyPagesOf(id)).contains('meta')) continue;
          await _mirrorMetaLocally(fileService, deltaMeta);
          final existingCount = row['page_count'] as int? ?? 0;
          final existingTitle = row['title'] as String? ?? '';
          final existingModified =
              DateTime.tryParse(row['local_modified_at'] as String? ?? '');
          // Skip the UPDATE when nothing user-visible differs — avoids
          // spurious SQLite writes and library rebuilds. The timestamp has
          // to be part of that: a sketch is always one page with the same
          // title, so on count+title alone its card would never move, and
          // editing it on another device would leave this one showing a
          // stale "modified 3 days ago" forever.
          if (existingCount == deltaMeta.pageCount &&
              existingTitle == deltaMeta.title &&
              existingModified != null &&
              !deltaMeta.modifiedAt.isAfter(existingModified)) {
            continue;
          }
          await fileService.refreshNotebookCard(
            id: id,
            title: deltaMeta.title,
            localModifiedAt: deltaMeta.modifiedAt,
            coverColor: deltaMeta.coverColor,
            coverStyle: deltaMeta.coverStyle,
            paperType: deltaMeta.paperType,
            pageCount: deltaMeta.pageCount,
            createdAt: deltaMeta.createdAt,
          );
          changed = true;
        }
      }
    }

    // ── Detect remote deletions: remove notebooks no longer on server ──
    //
    // The PROPFIND only lists root-level `.abelnote` files. A notebook whose
    // root `.abelnote` is missing may still be alive via its delta folder
    // (another device may have deleted the legacy ZIP by accident, or a
    // pre-delta sync cycle never uploaded one). Before wiping the local
    // cache, verify the delta folder doesn't exist — without that check
    // we were silently destroying notebooks that the user had JUST been
    // editing on another device (the "AICD scompare dalla libreria" bug).
    //
    // Also: never touch a notebook that's currently open in the canvas.
    // Deleting its files out from under the user mid-edit is catastrophic.
    //
    // Encryption turned on or off since this pass began moves the whole
    // library: the listing is stale, nothing is gone.
    final gone = localRows.where((row) {
      final rp = row['remote_path'] as String? ?? '';
      return rp.isNotEmpty &&
          row['sync_status'] == 'synced' &&
          (row['local_only'] as int? ?? 0) != 1 &&
          !seenRemotePaths.contains(AppConfig.notebookStem(rp)) &&
          // Whatever its name, a file with its id means it is still there.
          !root.any(
              (i) => !i.isDirectory && i.name.contains(row['id'] as String));
    }).toList();
    if (gone.isNotEmpty && await e2e.changedSince(e2eGen)) {
      debugPrint('[Library] Encryption changed during sync: '
          '${gone.length} missing notebooks kept, nothing trashed');
      return;
    }
    for (final row in gone) {
      final rp = row['remote_path'] as String? ?? '';
      final syncStatus = row['sync_status'] as String? ?? '';
      final id = row['id'] as String;
      if (rp.isEmpty || syncStatus != 'synced') continue;
      // Kept on this device on purpose: not being on the remote is its
      // normal state, not proof the user deleted it elsewhere.
      if ((row['local_only'] as int? ?? 0) == 1) continue;
      if (seenRemotePaths.contains(AppConfig.notebookStem(rp))) continue;
      if (await _ownedByEditor(id)) {
        debugPrint(
            '[Library] Skipping remote-delete cleanup for $id — notebook is currently open');
        continue;
      }
      // Root .abelnote missing — check the delta folder. If it's still
      // there, the notebook is alive; just the legacy ZIP is gone.
      //
      // PARANOID default: assume alive on ANY uncertainty. deltaFolderExists
      // silently returns false on network errors, and we must never mistake
      // a Tailscale glitch or transient 5xx for "notebook was deleted" —
      // that mistake permanently wipes the local .abelnote + snapshots + DB
      // row for a notebook the user is still actively using.
      bool deltaAlive = true;
      bool deltaConfirmed = false;
      try {
        deltaAlive = await syncService.deltaFolderExists(id, fresh: true);
        deltaConfirmed = deltaAlive;
      } catch (e) {
        debugPrint(
            '[Library] deltaFolderExists error for $id — assuming alive: $e');
        deltaAlive = true; // explicit: uncertainty ⇒ keep local
      }
      if (deltaAlive) {
        debugPrint(
            '[Library] Root .abelnote missing for $id but delta folder alive — '
            'skipping cleanup (notebook still exists on server)');
        // Other devices discover notebooks only through the root file, so
        // without it this one stays invisible there. Pre-fix notebooks never
        // entered the pending set: heal them here.
        if (deltaConfirmed) {
          await PendingRootUploads.add(id);
          await _uploadPendingRoot(syncService, fileService, id);
        }
        continue;
      }
      debugPrint('[Library] Notebook $id removed from server, moving to trash');
      // Deleted on another device: that device's trash is the only other
      // copy, so this one keeps its own instead of wiping it.
      await fileService.moveNotebookToTrash(id);
      try {
        await _ref.read(thumbnailServiceProvider).deleteThumbnail(id);
      } catch (_) {}
      syncService.forgetNotebook(id);
      changed = true;
    }

    if (skipped.isNotEmpty) {
      debugPrint('[Library] Skipped ${skipped.length} notebooks: $skipped');
    }
    for (final id in settled) {
      _deletedHere.remove(id);
      _deleteSettled.remove(id);
    }

    // Reload from DB if anything changed
    if (changed && mounted) {
      await _loadFromLocalDb(fileService);
    }
  }
}
