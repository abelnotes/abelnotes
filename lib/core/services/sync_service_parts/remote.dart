part of '../sync_service.dart';

extension SyncServiceRemote on SyncService {
  /// Lista i notebook .abelnote presenti sul server nella cartella base.
  /// Throws on network/server errors so the UI can show them.
  Future<List<RemoteItem>> listRemoteNotebooks() async =>
      SyncService.notebooksIn(await listRemoteRoot());

  /// Everything directly under the remote base directory.
  Future<List<RemoteItem>> listRemoteRoot() async {
    // List first: an unconditional MKCOL logs a 405 on the server every sync.
    try {
      return _noteDeltaRoot(await _remote.listDirectory(_remote.basePath));
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    await _remote.ensureBaseDirectory();
    return _noteDeltaRoot(await _remote.listDirectory(_remote.basePath));
  }

  List<RemoteItem> _noteDeltaRoot(List<RemoteItem> root) {
    const name = AppConfig.deltaSyncDir;
    _deltaRootReady = root.any((i) =>
        i.isDirectory &&
        i.name.replaceAll('/', '') == name.replaceAll('/', ''));
    return root;
  }

  /// Whether [remotePath] is on the server. A backend that can't tell
  /// (WebDAV maps errors to null) reads as absent.
  Future<bool> remoteFileExists(String remotePath) async =>
      (await _remote.getFileInfo(remotePath)) != null;

  /// Gets ETags for all pages in the exploded folder.
  /// Returns {pageFileName: etag}.
  ///
  /// Throws on network failure instead of returning an empty map. Returning
  /// empty on failure was catastrophic: the pull diff interpreted the zero
  /// result as 'every locally-cached page was deleted from the server' and
  /// wiped the local state (observed in production: 183 pages auto-removed
  /// then restored as BLANK placeholders after a Tailscale hiccup). Callers
  /// that want a tolerant default can catch and interpret themselves.
  Future<Map<String, String>> getRemotePageEtags(String notebookId) async {
    final dir = _deltaDir(notebookId);
    final List<RemoteItem> items;
    OpsListing? ops;
    if (StrokeOps.read) {
      final both = await Future.wait<Object>([
        _remote.listDirectory('${dir}pages/'),
        strokeOps.list(notebookId, dir),
      ]);
      items = both[0] as List<RemoteItem>;
      ops = both[1] as OpsListing;
    } else {
      items = await _remote.listDirectory('${dir}pages/');
    }
    _sweepAbandonedUploads('${dir}pages/', items);
    final etags = {
      for (final item in items)
        if (!item.isDirectory &&
            item.name.endsWith('.json') &&
            item.version != null)
          item.name: item.version!,
    };
    if (ops == null) return etags;
    // Only writers sweep: README.md, "Read on, write off".
    if (StrokeOps.writing) {
      strokeOps.sweepOrphans(notebookId, dir, {
        for (final item in items)
          if (!item.isDirectory && item.name.endsWith('.json')) item.name,
      });
    }
    return strokeOps.versions(etags, ops);
  }

  /// Version of the notebook's whole folder, null where the server has none
  /// (see [VersionedFolders]) or did not answer.
  Future<String?> deltaFolderVersion(String notebookId) async {
    try {
      return await folderVersionOf(_remote, _deltaDir(notebookId));
    } catch (_) {
      return null;
    }
  }

  /// Gets the ETag of the remote metadata.json (cheap change-detection).
  /// Uses HEAD request — faster than PROPFIND.
  Future<String?> getDeltaMetaEtag(String notebookId) async {
    try {
      return await _remote.getVersionFast('${_deltaDir(notebookId)}metadata.json')
          ?? await _remote.getVersion('${_deltaDir(notebookId)}metadata.json');
    } catch (_) {
      return null;
    }
  }

  /// Checks whether the exploded folder exists on the server.
  ///
  /// Returns true if the folder's metadata.json can be HEAD'd, false on a
  /// definite 404 (folder absent). Any OTHER error (timeout, TLS, 5xx) is
  /// RETHROWN so callers can distinguish "server says gone" from "I don't
  /// know". The library's remote-deletion cleanup depends on this
  /// distinction — treating a network blip as "gone" would permanently
  /// wipe the local .abelnote of a notebook that's actually still alive.
  Future<bool> deltaFolderExists(String notebookId,
      {bool fresh = false}) async {
    // Fast path: already confirmed in this session ([fresh] skips it: another
    // device may have deleted the folder since).
    if (!fresh && _deltaCommitted.contains(notebookId)) return true;
    if (fresh) {
      _deltaCommitted.remove(notebookId);
      _explodedDirsReady.remove(notebookId);
    }
    try {
      final version =
          await _remote.getVersion('${_deltaDir(notebookId)}metadata.json');
      // Drive reports a missing file as null; counting that as alive marked
      // never-uploaded notebooks synced and kept ones deleted elsewhere.
      if (version == null && _remote.nullVersionMeansAbsent) return false;
      _deltaCommitted.add(notebookId);
      _explodedDirsReady.add(notebookId);
      return true;
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 404) return false;
      rethrow;
    }
  }

  /// True only on a definite "not there" from the server; any other failure
  /// (network, 5xx, auth) rethrows so callers never mistake it for absence.
  Future<bool> remoteFileAbsent(String remotePath) async {
    try {
      final version = await _remote.getVersion(remotePath);
      return version == null && _remote.nullVersionMeansAbsent;
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 404) return true;
      rethrow;
    }
  }

  /// [remoteFileAbsent] for a notebook root.
  Future<bool> notebookRootAbsent(String remotePath) async =>
      await remoteFileAbsent(remotePath) &&
      // Not renamed yet (see NotebookListNotifier._adoptLegacyRoots).
      await remoteFileAbsent('${AppConfig.notebookStem(remotePath)}'
          '${AppConfig.legacyStorageExtension}');

  /// Whether the notebook root is on the server.
  Future<bool> notebookRootExists(String remotePath) =>
      remoteFileExists(remotePath);

  /// Current server version of each of [fileNames] under pages/, null where
  /// the page is not there. Throws on any failure other than a 404.
  Future<Map<String, String?>> getPageVersions(
      String notebookId, Iterable<String> fileNames) async {
    final dir = '${_deltaDir(notebookId)}pages/';
    final out = <String, String?>{};
    OpsListing? ops;
    await Future.wait([
      ...fileNames.map((fn) async {
        try {
          final v = await _remote.getVersionFast('$dir$fn') ??
              await _remote.getVersion('$dir$fn');
          out[fn] = v?.replaceAll('"', '');
        } on RemoteStoreException catch (e) {
          if (e.statusCode != 404) rethrow;
          out[fn] = null;
        }
      }),
      if (StrokeOps.read)
        strokeOps
            .list(notebookId, _deltaDir(notebookId))
            .then((l) => ops = l),
    ]);
    if (ops != null) {
      for (final fn in out.keys) {
        final v = out[fn];
        if (v != null) out[fn] = pageVersion(v, ops!.byPage[fn] ?? const []);
      }
    }
    return out;
  }

  /// Deletes the notebook's exploded delta folder from the server.
  ///
  /// Must be called when a notebook is deleted: the library's remote-deletion
  /// cleanup keeps any notebook whose delta folder is still alive (see
  /// deltaFolderExists callers), so a leftover `.sync/<id>/` makes the
  /// deleted notebook resurrect on other devices at their next save.
  /// WebDAV DELETE on a collection is recursive; 404 is tolerated.
  Future<void> deleteDeltaFolder(String notebookId) async {
    _explodedDirsReady.remove(notebookId);
    _deltaCommitted.remove(notebookId);
    await _remote.delete(_deltaDir(notebookId));
  }
}
