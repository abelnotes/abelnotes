part of '../notebook_provider.dart';

extension NotebookListSync on NotebookListNotifier {
  /// Open in an editor, this window's or another's (Android multi-window):
  /// that editor owns the local copy and its sync.
  Future<bool> _ownedByEditor(String id) async =>
      _ref.read(canvasProvider)?.metadata.id == id ||
      await AppWindows.heldElsewhere(id);

  Future<void> loadDeletedElsewhere() async {
    final prefs = await SharedPreferences.getInstance();
    final saved =
        (prefs.getStringList(NotebookListNotifier._deletedElsewhereKey) ?? const <String>[]).toSet();
    // A notebook since trashed here leaves nothing to warn about.
    var kept = saved;
    try {
      final live = {
        for (final r
            in await _ref.read(fileServiceProvider).getAllNotebookMeta())
          r['id'] as String
      };
      kept = saved.where(live.contains).toSet();
    } catch (_) {}
    deletedElsewhere.value = kept;
    if (kept.length != saved.length) {
      await prefs.setStringList(NotebookListNotifier._deletedElsewhereKey, kept.toList());
    }
  }

  Future<void> dismissDeletedElsewhere([String? id]) async {
    final next =
        id == null ? <String>{} : ({...deletedElsewhere.value}..remove(id));
    deletedElsewhere.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(NotebookListNotifier._deletedElsewhereKey, next.toList());
  }

  /// The remote client was replaced: connect, disconnect or new credentials.
  Future<void> onRemoteChanged({required bool hadRemote}) async {
    if (!mounted) return;
    await _loadFromLocalDb(_ref.read(fileServiceProvider));
    // A re-login keeps the library on screen with no connect event of its own.
    if (hadRemote && _ref.read(remoteStoreProvider) != null && mounted) {
      await syncNow(showProgress: false);
    }
  }

  /// Pull what the server has, then push what is waiting.
  Future<void> syncNow({bool showProgress = true}) async {
    if (isSyncing.value) return;
    await refresh(showProgress: showProgress);
    // Each waiting upload would go through its own timeouts.
    if (!mounted || serverUnreachable.value) return;
    try {
      await retryPendingUploads();
    } catch (e) {
      debugPrint('[Library] Retry after refresh failed: $e');
    }
  }

  /// The server half of [refresh]. Never throws: it sets the notices itself,
  /// also when [refresh] stopped waiting for it.
  Future<void> _syncRemote(FileService fileService) async {
    try {
      // Encryption turned on or off elsewhere switches the store first.
      final e2e = _ref.read(e2eControllerProvider);
      if (_ref.read(backendStoreProvider) != null) {
        await e2e.recheck();
        unawaited(e2e.adoptStrays().then((moved) {
          if (moved && mounted) unawaited(refresh(showProgress: false));
        }, onError: (Object e) {
          debugPrint('[E2E] adopting plain files failed: $e');
        }));
      }
      final e2eGen = e2e.generation;
      final syncService = _ref.read(syncServiceProvider);
      final webdav = _ref.read(remoteStoreProvider);
      if (syncService == null || webdav == null) return;
      // One window syncs the library; the others read the shared database.
      if (!await AppWindows.isLeader()) return;

      await _syncWithServer(syncService, webdav, fileService, e2eGen);
      if (mounted) serverUnreachable.value = false;
      unawaited(prefetchPending());
    } on RemoteStorageFullException catch (e) {
      debugPrint('[Library] Remote is out of space: $e');
      storageFull.value = true;
    } catch (e) {
      debugPrint('[Library] Remote sync failed: $e');
      if (!mounted) return;
      // A library whose key file could not be read refuses to list: that
      // may be the silent server again.
      final store = _ref.read(backendStoreProvider);
      if (isServerUnreachable(e) ||
          (e is E2eLockedException &&
              store is ReachableStore &&
              !await (store as ReachableStore).reachable())) {
        if (mounted) serverUnreachable.value = true;
      }
      // Local data is already shown — no need to show error
    }
  }

  /// The encrypted library vanished and the user chose to go on in the
  /// clear: what this device holds is sent up again. Left as `synced`, the
  /// rows would read an empty server as "deleted elsewhere" and go to the
  /// trash, as after a change of server (FileService.markAllNotebooksLocal).
  Future<void> syncWithoutEncryption() async {
    final files = _ref.read(fileServiceProvider);
    await files.markAllNotebooksLocal();
    await RemoteBaselines.forgetAll(
        notebooksRoot: files.notebooksDir,
        leaving:
            await SyncBaselines.identityOf(_ref.read(remoteStoreProvider)));
    await _ref.read(e2eControllerProvider).acceptMissing();
    await refresh();
  }

  /// True when the notebook was on the server and its folder and root file
  /// are both gone now. Throws if the server can't say.
  Future<bool> _deletedOnServer(SyncService syncService,
      FileService fileService, String id, Map<String, dynamic> row) async {
    if ((await PendingRootUploads.load()).contains(id)) return false;
    final t = await _baselineTarget(fileService, id);
    final wasOnServer = row['etag'] != null ||
        (await SyncBaselines.read(t.dir, id, t.identity)).metaEtag != null;
    if (!wasOnServer) return false;
    final e2e = _ref.read(e2eControllerProvider);
    final gen = e2e.generation;
    if (await syncService.deltaFolderExists(id, fresh: true)) return false;
    final root = row['remote_path'] as String? ?? '';
    final absent = root.isEmpty || await syncService.notebookRootAbsent(root);
    // Encryption turned on or off moved the library, not deleted it.
    return absent && !await e2e.changedSince(gen);
  }

  Future<void> _keepAfterRemoteDelete(
      FileService fileService, String id) async {
    await fileService.setNotebookLocalOnly(id, true);
    await fileService.clearDirtyPages(id);
    final t = await _baselineTarget(fileService, id);
    await SyncBaselines.forget(t.dir, id, t.identity);
    unawaited(CrashLogger.append(
        '[Sync] $id deleted on the server: kept on this device only'));
    await noteDeletedElsewhere(id);
  }

  Future<void> _syncNotebookNow(
      SyncService syncService, FileService fileService, String id) async {
    final alive = await syncService.deltaFolderExists(id, fresh: true);
    if (alive) {
      await _pushUnpushed(syncService, fileService, id);
      if ((await fileService.dirtyPagesOf(id)).isEmpty) {
        final row = await fileService.getNotebookMeta(id);
        await fileService.markNotebookSynced(id, row?['etag'] as String?);
      }
    } else {
      final local = await syncService
          .loadLooseStoreFromDisk(fileService.notebookStoreDir(id));
      if (local == null) throw StateError('No local copy of $id');
      // A stale baseline would read the rebuilt pages as foreign changes.
      final t = await _baselineTarget(fileService, id);
      await SyncBaselines.forget(t.dir, id, t.identity);
      final res = await syncService.syncDelta(
        notebookId: id,
        metadata: local.metadata,
        document: local.document,
        dirtyPages: local.pages,
        dirtyAssets: local.assets.isEmpty ? null : local.assets,
        symbolLibraries:
            local.symbolLibraries.isEmpty ? null : local.symbolLibraries,
      );
      await _recordFullUploadEtags(id, res.metaEtag, res.pageEtags);
      await fileService.clearDirtyPages(id);
      await fileService.markNotebookSynced(id, res.metaEtag);
    }
    // Both cases: the root file other devices list must be there too.
    await _uploadPendingRoot(syncService, fileService, id);
  }
}
