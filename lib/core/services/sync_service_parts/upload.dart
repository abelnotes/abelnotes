part of '../sync_service.dart';

extension SyncServiceUpload on SyncService {
  /// Crea un pacchetto .abelnote da metadata, document e pagine.
  ///
  /// [preEncodedPages] è una cache opzionale di `fileName -> jsonBytes`: se la
  /// pagina è presente qui, i suoi byte verranno riusati senza rifare
  /// `jsonEncode`, che per pagine con molti stroke è l'overhead dominante.
  /// Le pagine non presenti nella cache vengono codificate normalmente.
  Uint8List createNotebookPackage({
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    Map<String, Uint8List>? assets,
    List<Map<String, dynamic>>? symbolLibraries,
    Map<String, Uint8List>? preEncodedPages,
  }) {
    final archive = Archive();

    // metadata.json
    final metadataBytes = utf8.encode(jsonEncode(metadata.toJson()));
    archive.addFile(ArchiveFile(
      AppConfig.metadataFile,
      metadataBytes.length,
      metadataBytes,
    ));

    // document.json
    final documentBytes = utf8.encode(jsonEncode(document.toJson()));
    archive.addFile(ArchiveFile(
      AppConfig.documentFile,
      documentBytes.length,
      documentBytes,
    ));

    // pages/
    for (final entry in pages.entries) {
      final cached = preEncodedPages?[entry.key];
      final pageBytes = cached ?? encodePageBytes(entry.value);
      archive.addFile(ArchiveFile(
        '${AppConfig.pagesDir}/${entry.key}',
        pageBytes.length,
        pageBytes,
      ));
    }

    // assets/
    if (assets != null) {
      for (final entry in assets.entries) {
        archive.addFile(ArchiveFile(
          '${AppConfig.assetsDir}/${entry.key}',
          entry.value.length,
          entry.value,
        )..compress = !SyncService.isPrecompressedAsset(entry.key));
      }
    }

    // symbols.json
    if (symbolLibraries != null && symbolLibraries.isNotEmpty) {
      final symbolsBytes = utf8.encode(jsonEncode(symbolLibraries));
      archive.addFile(ArchiveFile(
        'symbols.json',
        symbolsBytes.length,
        symbolsBytes,
      ));
    }

    return Uint8List.fromList(ZipEncoder().encode(archive)!);
  }

  Future<String?> uploadNotebook({
    required String remotePath,
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    Map<String, Uint8List>? assets,
    List<Map<String, dynamic>>? symbolLibraries,
  }) async {
    final package = createNotebookPackage(
      metadata: metadata,
      document: document,
      pages: pages,
      assets: assets,
      symbolLibraries: symbolLibraries,
    );

    // ── Pre-upload validation ──
    SyncService.validateNotebookArchive(package, context: 'pre-upload ${metadata.title}');
    debugPrint('[Sync] Validated package for "${metadata.title}": '
        '${package.length} bytes, uploading...');

    final etag = await _remote.uploadFile(remotePath, package);

    // ── Post-upload size verification ──
    try {
      final remoteSize = await _remote.getContentLength(remotePath);
      if (remoteSize != null && remoteSize != package.length) {
        debugPrint('[Sync] WARNING: Upload size mismatch for '
            '"${metadata.title}": local=${package.length}, '
            'remote=$remoteSize — deleting corrupted upload!');
        // Remove the corrupted file so other devices don't download it.
        try {
          await _remote.delete(remotePath);
        } catch (_) {}
        throw CorruptedArchiveException(
          'Upload size mismatch: expected ${package.length} bytes, '
          'server has $remoteSize bytes. Upload corrupted and removed.',
        );
      }
      debugPrint('[Sync] Upload verified for "${metadata.title}": '
          '$remoteSize bytes on server.');
    } catch (e) {
      if (e is CorruptedArchiveException) rethrow;
      // Non-critical: size check failed but upload itself succeeded
      debugPrint('[Sync] Could not verify upload size: $e');
    }

    return etag;
  }

  /// Forgets what this session cached about a notebook's server folder, so
  /// re-uploading it (a restore after a delete elsewhere) recreates it.
  void forgetNotebook(String notebookId) {
    _explodedDirsReady.remove(notebookId);
    _deltaCommitted.remove(notebookId);
    _remote.forgetCached(_deltaDir(notebookId));
    if (StrokeOps.read) strokeOps.forget(notebookId);
    _docGates.remove(notebookId);
  }

  /// Upload the full .abelnote ZIP to the server at the given remotePath.
  /// This keeps the ZIP in sync with the delta folder so other devices
  /// that download the .abelnote can see the latest changes.
  Future<String?> uploadNotebookZip(String remotePath, Uint8List package) async {
    return _remote.uploadFile(remotePath, package);
  }

  /// document.json of a notebook never synced from here: only if absent.
  Future<String?> _createDocument(
      String path, Uint8List bytes, int timeoutSeconds) async {
    try {
      return await _remote.uploadFileConditional(path, bytes,
          ifAbsent: true, timeoutSeconds: timeoutSeconds);
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 412) throw const _PageMovedOnServer();
      rethrow;
    }
  }

  /// PUT that only lands over [base], the server version this edit started
  /// from. Throws [_PageMovedOnServer] when another device wrote since.
  Future<String?> _putPageIfUnchanged(
      String path, Uint8List bytes, String base, int timeoutSeconds) async {
    try {
      return await _remote.uploadFileAtomic(path, bytes,
          ifMatchVersion: base, timeoutSeconds: timeoutSeconds);
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 412) rethrow;
      String? now;
      var absent = false;
      try {
        now = await _remote.getVersion(path);
        absent = now == null;
      } on RemoteStoreException catch (e) {
        absent = e.statusCode == 404;
      } catch (_) {/* unreachable: treat as moved */}
      if (now != null && SyncService._sameVersion(now, base)) {
        _conditionalPagePuts = false;
        debugPrint('[Sync] Server ignores If-Match on $path; '
            'page uploads fall back to plain PUT');
        return _remote.uploadFileAtomic(path, bytes,
            timeoutSeconds: timeoutSeconds);
      }
      // Gone while the page list still names it. A device deleting the page
      // removes the file a few seconds before its new list lands; a file
      // still missing after [lostPageGrace] is lost, and merging would never
      // change that: every retry failed the same way, forever.
      if (absent) {
        final since = _absentSince.putIfAbsent(path, DateTime.now);
        if (DateTime.now().difference(since) >= lostPageGrace &&
            await _stillListed(path)) {
          _absentSince.remove(path);
          debugPrint('[Sync] $path lost on the server: restoring it');
          return _remote.uploadFileAtomic(path, bytes,
              timeoutSeconds: timeoutSeconds);
        }
      } else {
        _absentSince.remove(path);
      }
      throw const _PageMovedOnServer();
    }
  }

  void _recordDocGate(String notebookId, String? version, List<int> docBytes) =>
      _docGates[notebookId] = (
        version: version?.replaceAll('"', ''),
        since: readersSinceOf(docBytes),
      );

  /// The gate time of the document.json a push over [docBase] replaces:
  /// cached when known for that version, else read from the server.
  Future<int?> _readersSinceFor(
      String notebookId, String dir, String? docBase) async {
    final g = _docGates[notebookId];
    if (g != null &&
        g.version != null &&
        docBase != null &&
        SyncService._sameVersion(g.version!, docBase)) {
      return g.since;
    }
    try {
      final bytes = await _remote.downloadFile('${dir}document.json');
      _recordDocGate(notebookId, null, bytes);
      return readersSinceOf(bytes);
    } on RemoteStoreException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// The chunk for [page] when one may replace the page write (design:
  /// lib/core/sync/README.md, "Push"); null writes the page.
  OpChunk? _chunkFor(String notebookId, String fileName, PageData page,
      String? baseVersion, PageData? baseline) {
    var rec = strokeOps.baseOf(notebookId, fileName);
    if (baseVersion != null &&
        baseline != null &&
        (rec == null || !identical(rec.page, baseline))) {
      strokeOps.trySeed(notebookId, fileName, baseVersion, baseline);
      rec = strokeOps.baseOf(notebookId, fileName);
    }
    if (baseVersion == null ||
        baseline == null ||
        rec == null ||
        !identical(rec.page, baseline) ||
        rec.version != baseVersion) {
      return null;
    }
    if (splitPageVersion(baseVersion).chunks.length >=
        StrokeOps.maxLiveChunks) {
      return null;
    }
    final chunk = diffPage(baseline, page);
    if (chunk == null) return null;
    final snapshot = strokeOps.snapshotBytes(notebookId, fileName);
    final live = strokeOps.chunkBytes(notebookId, fileName, baseVersion);
    if (snapshot >= StrokeOps.compactFromBytes &&
        live + encodeChunk(chunk).length > snapshot) {
      return null;
    }
    return chunk;
  }

  /// Uploads [chunk] for [fileName] over [baseVersion]; returns the page's
  /// new version. [onWritten] gets the check to run once every upload is in.
  Future<String> _putChunk(String notebookId, String dir, String fileName,
      PageData page, OpChunk chunk, String baseVersion, int timeoutSeconds,
      {required void Function(Future<bool> Function() stillThere) onWritten}) async {
    final base = splitPageVersion(baseVersion);
    if (chunk.isEmpty && chunk.modifiedAt == strokeOps.baseOf(notebookId, fileName)?.page.modifiedAt) {
      strokeOps.recordBase(notebookId, fileName, baseVersion, page, wrote: true);
      return baseVersion;
    }
    final id = await strokeOps.write(dir, fileName, chunk,
        timeoutSeconds: timeoutSeconds);
    final version = pageVersion(base.snapshot, [...base.chunks, id]);
    final before = strokeOps.baseOf(notebookId, fileName);
    strokeOps.recordBase(notebookId, fileName, version, page, wrote: true);
    onWritten(() async {
      // Deleted on another device meanwhile: the pull must show that.
      var gone = false;
      try {
        gone = await _remote.getVersion('${dir}pages/$fileName') == null &&
            _remote.nullVersionMeansAbsent;
      } on RemoteStoreException catch (e) {
        if (e.statusCode != 404) rethrow;
        gone = true;
      }
      if (!gone) return true;
      if (before != null) {
        strokeOps.recordBase(notebookId, fileName, before.version, before.page);
      }
      await strokeOps.deleteChunks(notebookId, dir, fileName, [id]);
      return false;
    });
    return version;
  }

  /// Whether the server's page list still names the page at [path].
  /// Any doubt answers false, which leaves the merge to decide.
  Future<bool> _stillListed(String path) async {
    final i = path.lastIndexOf('/pages/');
    if (i < 0) return false;
    final fileName = path.substring(i + '/pages/'.length);
    try {
      final raw = await _remote
          .downloadFile('${path.substring(0, i + 1)}${AppConfig.documentFile}');
      final doc = DocumentStructure.fromJson(
          jsonDecode(utf8.decode(raw)) as Map<String, dynamic>);
      return doc.pages.any((e) => e.fileName == fileName);
    } catch (_) {
      return false;
    }
  }

  /// Replay-only metadata.json upload, used to recover from a
  /// half-committed delta where pages + document.json landed on the
  /// server but [syncDelta]'s final metadata PUT failed
  /// ([MetadataCommitFailedException]). Returns the new ETag on
  /// success, throws on failure (caller keeps retrying). Idempotent:
  /// re-uploading identical bytes is harmless.
  Future<String?> replayMetadataCommit({
    required String notebookId,
    required Uint8List metadataBytes,
  }) async {
    final dir = _deltaDir(notebookId);
    final etag = await _remote.uploadFile(
      '${dir}metadata.json',
      metadataBytes,
      timeoutSeconds: AppConfig.webdavDeltaTimeoutSeconds,
      criticalVerify: true,
    );
    _deltaCommitted.add(notebookId);
    return etag;
  }

  /// Temporary files of atomic uploads whose client died before the rename.
  /// An hour is far past any upload still in flight.
  void _sweepAbandonedUploads(String folder, List<RemoteItem> items) {
    final cutoff = DateTime.now().subtract(const Duration(hours: 1));
    for (final item in items) {
      final lm = item.lastModified;
      if (item.isDirectory ||
          !item.name.contains(atomicUploadMarker) ||
          lm == null ||
          lm.isAfter(cutoff)) {
        continue;
      }
      unawaited(_remote.delete('$folder${item.name}').catchError((Object _) {}));
    }
  }
}
