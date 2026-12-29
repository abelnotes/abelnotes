part of '../notebook_provider.dart';

extension NotebookListDelete on NotebookListNotifier {
  /// Removes only the remote copy, leaving the notebook here untouched.
  ///
  /// For the user who takes a notebook off sync and asks for the uploaded
  /// copy to go too. Deliberately separate from [deleteNotebook]: this must
  /// never touch the local file or the trash.
  Future<void> deleteRemoteCopy(NotebookEntry entry) async {
    final remote = _ref.read(remoteStoreProvider);
    if (remote == null) return;
    if (!await _ref.read(fileServiceProvider).hasLocalCopy(entry.metadata.id)) {
      throw StateError(
          'the server holds the only copy of ${entry.metadata.id}');
    }
    try {
      // The exploded folder is the real content; leaving it behind would let
      // another device treat the notebook as alive and re-upload it.
      await _deleteRemoteNotebook(entry.metadata.id, entry.remotePath);
    } catch (e) {
      debugPrint('[Library] Remote copy delete failed, queued: $e');
      await PendingRemoteDeletes.add(entry.metadata.id, entry.remotePath);
      pendingRemoteDeletes.value = (await PendingRemoteDeletes.load()).length;
    }
  }

  /// Frees this device's copy, leaving the notebook on the remote.
  ///
  /// Not a deletion: the row stays, the card stays, and opening it downloads
  /// the notebook again. Never touches the remote or the trash. Returns the
  /// bytes freed. Throws [StateError] when the remote isn't known to hold
  /// everything (unsynced changes, or a local-only notebook).
  Future<int> evictLocalCopy(NotebookEntry entry) async {
    final id = entry.metadata.id;
    if (await AppWindows.heldElsewhere(id)) {
      throw NotebookOpenElsewhereException();
    }
    return _ref.read(fileServiceProvider).evictLocalCopy(id);
  }

  /// Downloads a notebook this device only listed. Throws when that fails,
  /// and the card keeps saying it is not here.
  Future<void> keepOnDevice(NotebookEntry entry) async {
    final id = entry.metadata.id;
    final files = _ref.read(fileServiceProvider);
    if (!await files.hasLocalCopy(id)) {
      await fetchToDevice(id, entry.remotePath);
      if (!await files.hasLocalCopy(id)) {
        throw StateError('downloaded copy of $id was not stored');
      }
    }
    await files.setNotebookDownloadSkipped(id, false);
  }

  /// Downloads a notebook this device doesn't hold, so deleting it can put
  /// it in the trash. Returns quietly when the server no longer has it
  /// either; throws [NoCopyForTrashException] when it can't be fetched.
  Future<void> _fetchCopyForTrash(String id, String remotePath) async {
    final sync = _ref.read(syncServiceProvider);
    final fileService = _ref.read(fileServiceProvider);
    if (sync == null || sync.isOffline) throw NoCopyForTrashException();
    try {
      final r = await sync.downloadWhileReachable(id);
      await fileService.saveNotebookFile(
          id,
          await SyncService.buildPackageBytes(
            metadata: r.metadata,
            document: r.document,
            pages: r.pages,
            assets: r.assets,
            symbolLibraries: r.symbolLibraries,
          ));
      return;
    } catch (e) {
      debugPrint('[Library] delta download for trash failed: $e');
    }
    // Notebooks from before the delta folder live only in the root file.
    if (remotePath.isNotEmpty) {
      try {
        final bytes = await sync.downloadFile(remotePath);
        SyncService.validateNotebookArchive(bytes, context: remotePath);
        await fileService.saveNotebookFile(id, bytes);
        return;
      } catch (e) {
        debugPrint('[Library] root download for trash failed: $e');
      }
    }
    try {
      if (!await sync.deltaFolderExists(id, fresh: true) &&
          (remotePath.isEmpty || await sync.notebookRootAbsent(remotePath))) {
        return; // already gone everywhere: nothing left to keep
      }
    } catch (_) {}
    throw NoCopyForTrashException();
  }

  /// Delta folder first: a root left behind is a stale copy the retry
  /// removes, a delta left behind makes other devices keep and re-upload it.
  Future<void> _deleteRemoteNotebook(String id, String remotePath) async {
    final remote = _ref.read(remoteStoreProvider);
    final syncService = _ref.read(syncServiceProvider);
    if (remote == null || syncService == null) {
      throw StateError('No remote to delete from');
    }
    await syncService.deleteDeltaFolder(id);
    await _deleteRoot(remote, id, remotePath);
  }

  /// Every root with this [id]: the name changes when encryption goes on,
  /// and this device may only know the old one.
  Future<void> _deleteRoot(
      RemoteStore remote, String id, String remotePath) async {
    if (remotePath.isNotEmpty) await remote.delete(remotePath);
    final List<RemoteItem> left;
    try {
      left = await remote.listDirectory(remote.basePath);
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 404) return;
      rethrow;
    }
    for (final i in left) {
      if (i.isDirectory || !i.name.contains(id)) continue;
      final path = '${remote.basePath}${i.name}';
      if (path != remotePath) await remote.delete(path);
    }
  }

  /// Server files still called `.ncnote`: notebooks nobody has edited since
  /// before 0.37.7. Renamed, or they would read as deleted. With the new name
  /// there too, the old one is a stale copy and is left alone.
  Future<List<RemoteItem>> _adoptLegacyRoots(
      RemoteStore remote, List<RemoteItem> root) async {
    final out = <RemoteItem>[];
    for (final f in root) {
      final next = AppConfig.toStorageName(f.name);
      final id = NotebookListNotifier._rootIdRe.firstMatch(next)?.group(1);
      if (f.isDirectory ||
          next == f.name ||
          root.any((i) =>
              AppConfig.isNotebookPath(i.name) &&
              (i.name == next || id != null && i.name.contains(id)))) {
        out.add(f);
        continue;
      }
      try {
        await remote.rename(
            '${remote.basePath}${f.name}', '${remote.basePath}$next');
        unawaited(CrashLogger.append('[Ext] renamed a file'));
        out.add(RemoteItem(
          path: '${remote.basePath}$next',
          name: next,
          isDirectory: false,
          contentLength: f.contentLength,
          version: f.version,
          lastModified: f.lastModified,
          contentType: f.contentType,
        ));
      } catch (e) {
        debugPrint('[Library] Could not rename ${f.name}: $e');
        out.add(f);
      }
    }
    return out;
  }

  Future<void> _retryPendingRemoteDeletes() async {
    final pending = await PendingRemoteDeletes.load();
    for (final e in pending.entries) {
      try {
        await _deleteRemoteNotebook(e.key, e.value);
        await PendingRemoteDeletes.remove(e.key);
        _deleteSettled.add(e.key);
        unawaited(CrashLogger.append('[Delete] ${e.key} remote delete done'));
      } catch (err) {
        unawaited(CrashLogger.append('[Delete] ${e.key} retry failed: $err'));
      }
    }
    if (pending.isNotEmpty && mounted) {
      pendingRemoteDeletes.value = (await PendingRemoteDeletes.load()).length;
    }
  }

  /// Restores a notebook from the trash and re-uploads it straight away,
  /// since the delete removed it from the server.
  Future<void> restoreFromTrash(String trashId) async {
    final fileService = _ref.read(fileServiceProvider);
    final meta = await fileService.restoreFromTrash(trashId);
    final id = meta?['id'] as String?;
    if (id != null) {
      // Wanted back: cancel a queued remote delete, and re-upload the root
      // the delete may already have removed.
      _deletedHere.remove(id);
      await PendingRemoteDeletes.remove(id);
      _ref.read(syncServiceProvider)?.forgetNotebook(id);
      await PendingRootUploads.add(id);
    }
    if (meta != null) await syncNow(showProgress: false);
  }

  /// Lists notebooks in the trash.
  Future<List<TrashEntry>> listTrash() {
    return _ref.read(fileServiceProvider).listTrash();
  }

  /// Permanently deletes a single trash entry.
  Future<void> purgeTrashEntry(String trashId) async {
    final files = _ref.read(fileServiceProvider);
    final before = await files.listTrash();
    await files.purgeTrashEntry(trashId);
    await _forgetPurged(before);
  }

  /// Permanently empties the trash.
  Future<void> emptyTrash() async {
    final files = _ref.read(fileServiceProvider);
    final before = await files.listTrash();
    await files.emptyTrash();
    await _forgetPurged(before);
  }

  /// Star, last opening and folder of notebooks that can no longer come
  /// back. One still in the library, or in another trash entry, keeps them;
  /// folders are synced, so without the library's list nothing is touched.
  Future<void> _forgetPurged(List<TrashEntry> before) async {
    final library = _st.valueOrNull;
    if (library == null) return;
    final kept = {
      for (final e in library) e.metadata.id,
      for (final t in await _ref.read(fileServiceProvider).listTrash())
        t.originalId,
    };
    final settings = _ref.read(appSettingsProvider.notifier);
    for (final id in {for (final t in before) t.originalId}) {
      if (!kept.contains(id)) settings.purgeNotebook(id);
    }
  }
}
