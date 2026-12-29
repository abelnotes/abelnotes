part of '../sync_service.dart';

extension SyncServiceDownload on SyncService {
  /// [downloadExplodedFull], or the package of a notebook nobody edited since
  /// it was uploaded: that one has no delta folder yet.
  ///
  /// With [onPage] / [onAsset] each page and asset is handed over as it
  /// arrives and NOT kept: the result then has empty [pages] and [assets]
  /// (page residency, notebooks too big for memory).
  Future<ExplodedNotebook> downloadWhole(
      String notebookId, String remotePath,
      {DownloadProgress? onProgress,
      PageSink? onPage,
      AssetSink? onAsset}) async {
    try {
      return await downloadExplodedFull(notebookId,
          onProgress: onProgress, onPage: onPage, onAsset: onAsset);
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 404 ||
          remotePath.isEmpty ||
          await deltaFolderExists(notebookId, fresh: true)) {
        rethrow;
      }
    }
    final c = parsePackage(await _remote.downloadFile(remotePath,
        timeoutSeconds: AppConfig.webdavLargeDownloadTimeoutSeconds));
    if (c.metadata.id != notebookId) {
      throw RemoteStoreException('$remotePath holds another notebook', 404);
    }
    // A package is decoded whole anyway (never edited since upload, so
    // small in practice); the sinks still get every part.
    if (onPage != null) {
      for (final e in c.pages.entries) {
        await onPage(e.key, e.value);
      }
    }
    if (onAsset != null) {
      for (final e in c.assets.entries) {
        await onAsset(e.key, e.value);
      }
    }
    return (
      metadata: c.metadata,
      document: c.document,
      pages: onPage == null ? c.pages : const <String, PageData>{},
      assets: onAsset == null ? c.assets : const <String, Uint8List>{},
      symbolLibraries: c.symbolLibraries,
      pageEtags: const <String, String>{},
    );
  }

  /// [downloadExplodedFull], given up as soon as the server is found silent.
  Future<ExplodedNotebook> downloadWhileReachable(String notebookId) =>
      whileReachable(_remoteOrNull, downloadExplodedFull(notebookId));

  /// Upload di un notebook completo sul server.
  /// Extract symbol libraries from an .abelnote archive.
  List<Map<String, dynamic>> extractSymbolLibraries(Uint8List data) {
    final archive = decodeNotebookArchive(data);
    final symbolsFile = archive.findFile('symbols.json');
    if (symbolsFile == null) return [];
    try {
      final json = jsonDecode(utf8.decode(symbolsFile.content as List<int>));
      return (json as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  // ══════════════════════════════════════════════════════════════
  //  DELTA SYNC — exploded per-page storage on server
  // ══════════════════════════════════════════════════════════════

  /// Remote folder for a notebook's exploded files.
  /// Layout:  /HandWriter/.sync/<id>/metadata.json
  ///          /HandWriter/.sync/<id>/document.json
  ///          /HandWriter/.sync/<id>/pages/page_001.json
  ///          /HandWriter/.sync/<id>/assets/images/foo.png
  ///          /HandWriter/.sync/<id>/symbols.json
  String _deltaDir(String notebookId) =>
      '${_remote.basePath}${AppConfig.deltaSyncDir}$notebookId/';

  /// Creates the exploded folder structure on the server (idempotent).
  /// Throws if any directory creation fails (except 405 = already exists).
  Future<void> _ensureDeltaDir(String notebookId) async {
    if (_explodedDirsReady.contains(notebookId)) return;
    final dir = _deltaDir(notebookId);
    debugPrint('[Sync] Ensuring delta dir: $dir');

    // MKCOL tolerates 405 (already exists) inside createDirectory().
    // Only catch RemoteStoreException with 405 — propagate real errors.
    // Skipped once the parent is known: each 405 is an error line on the server.
    if (!_deltaRootReady) {
      try {
        await _remote.createDirectory(
            '${_remote.basePath}${AppConfig.deltaSyncDir}');
      } on RemoteStoreException catch (e) {
        if (e.statusCode != 405) rethrow;
      }
      _deltaRootReady = true;
    }
    // These are critical — propagate real errors.
    await _remote.createDirectory(dir);
    await _remote.createDirectory('${dir}pages/');
    await _remote.createDirectory('${dir}assets/');

    _explodedDirsReady.add(notebookId);
  }

  /// Mirrors the notebook's `sources/` folder (source PDFs of imported
  /// pages) with the server. Its files are immutable, so each side just
  /// gets what the other lacks; PDFs travel before the indexes naming them.
  /// A `<id>.gone` marker on either side retires that import everywhere.
  /// Returns whether the local folder changed.
  Future<bool> syncPdfSources(String notebookId, PdfSourceStore local) async {
    final dir = '${_deltaDir(notebookId)}$kPdfSourcesDir/';
    Set<String> remote;
    try {
      remote = {
        for (final i in await _remote.listDirectory(dir))
          if (!i.isDirectory) i.name,
      };
    } on RemoteStoreException catch (e) {
      if (e.statusCode != 404) rethrow;
      remote = {};
    }
    final mine = await local.list();
    final gone = {
      for (final n in {...mine, ...remote})
        if (n.endsWith(kGoneSuffix)) pdfSourceIdOf(n),
    };
    bool retired(String n) =>
        !n.endsWith(kGoneSuffix) && gone.contains(pdfSourceIdOf(n));
    int pdfFirst(String a, String b) =>
        (a.endsWith('.json') ? 1 : 0) - (b.endsWith('.json') ? 1 : 0);

    var changed = false;
    for (final n in mine.where(retired)) {
      await local.delete(n);
      changed = true;
    }
    for (final n in remote.where(retired)) {
      try {
        await _remote.delete('$dir$n');
      } on RemoteStoreException catch (e) {
        if (e.statusCode != 404) rethrow;
      }
    }

    final up = mine
        .where((n) => !retired(n))
        .toSet()
        .difference(remote)
        .toList()
      ..sort(pdfFirst);
    if (up.isNotEmpty) {
      await _ensureDeltaDir(notebookId);
      try {
        await _remote.createDirectory(dir);
      } on RemoteStoreException catch (e) {
        if (e.statusCode != 405) rethrow;
      }
      for (final name in up) {
        final bytes = await local.read(name);
        if (bytes != null) await _remote.uploadFile('$dir$name', bytes);
      }
    }

    final down = remote
        .difference(mine)
        .where((n) =>
            PdfSourceIndex.isSafeName(n) && !n.endsWith('.tmp') && !retired(n))
        .toList()
      ..sort(pdfFirst);
    for (final name in down) {
      final bytes = name.endsWith(kGoneSuffix)
          ? Uint8List(0)
          : await _remote.downloadFile('$dir$name');
      await local.writeFile(name, bytes);
      changed = true;
    }
    return changed;
  }

  /// Fetches ONLY `.sync/<id>/metadata.json` — a ≤1 KB file containing the
  /// authoritative library-card info (title, pageCount, coverColor, ...).
  /// Much cheaper than [downloadDeltaMeta] (which also pulls the entire
  /// document.json) or [downloadExplodedFull] (which pulls every page).
  ///
  /// Returns null on any error so the caller can fall back to the root
  /// .abelnote metadata without propagating a failure.
  Future<NotebookMetadata?> downloadDeltaMetadataOnly(String notebookId) async {
    try {
      final bytes = await _remote
          .downloadFile('${_deltaDir(notebookId)}metadata.json',
              criticalVerify: true)
          .timeout(const Duration(seconds: 10));
      return NotebookMetadata.fromJson(
        jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  /// One-time migration: explodes a .abelnote ZIP into the per-page folder.
  Future<void> migrateToExploded(String notebookId, Uint8List archiveData) async {
    await _ensureDeltaDir(notebookId);
    final dir = _deltaDir(notebookId);
    final archive = decodeNotebookArchive(archiveData);

    // Create asset subdirectories that might be needed
    final subDirs = <String>{};
    for (final file in archive.files) {
      if (file.isFile && file.name.contains('/')) {
        final parent = file.name.substring(0, file.name.lastIndexOf('/'));
        if (parent.startsWith(AppConfig.assetsDir) && parent != AppConfig.assetsDir) {
          subDirs.add(parent);
        }
      }
    }
    for (final sub in subDirs) {
      await _remote.createDirectory('$dir$sub/');
    }

    final files = archive.files.where((f) => f.isFile).toList();
    final gate = RequestGate(await parallelCallsFor(_remote, files.length));
    final bigGate = RequestGate(6);
    final futures = files
        .map((f) => (f.size <= WebDavBatch.maxFileBytes ? gate : bigGate).run(() => _remote.uploadFile(
              '$dir${f.name}',
              Uint8List.fromList(f.content as List<int>),
            )))
        .toList();

    await Future.wait(futures);
    debugPrint('[Sync] Migrated $notebookId to exploded format '
        '(${futures.length} files)');
  }

  /// Downloads a full notebook from the exploded folder structure.
  /// [onProgress] hears of pages and assets, once both are listed.
  Future<ExplodedNotebook> downloadExplodedFull(String notebookId,
      {DownloadProgress? onProgress,
      PageSink? onPage,
      AssetSink? onAsset}) async {
    var done = 0, total = 0, lists = 0;
    void listedMore(int files) {
      total += files;
      lists++;
      if (lists == 2) onProgress?.call(done, total);
    }

    void oneDone() {
      done++;
      if (lists == 2) onProgress?.call(done, total);
    }

    final dir = _deltaDir(notebookId);

    final meta = await downloadDeltaMeta(notebookId);
    final gate = RequestGate(
        await parallelCallsFor(_remote, meta.document.pages.length));
    final assetGate = RequestGate(6);

    // Assets and symbols don't depend on the pages: fetched alongside them,
    // each round trip counts on Drive.
    final assetsDone = _downloadExplodedAssets(
        notebookId, dir, assetGate, listedMore, oneDone, onAsset);
    final symbolsDone = _downloadExplodedSymbols(dir);

    // Download all pages with per-page retry
    final listed = await Future.wait<Object?>([
      _remote.listDirectory('${dir}pages/'),
      if (StrokeOps.read) strokeOps.list(notebookId, dir),
    ]);
    final pageItems = listed[0] as List<RemoteItem>;
    final ops = StrokeOps.read ? listed[1] as OpsListing : null;
    final versions = ops == null
        ? null
        : strokeOps.versions({
            for (final item in pageItems)
              if (item.version != null) item.name: item.version!,
          }, ops);
    final pages = <String, PageData>{};
    // Every page received, kept or handed to [onPage].
    final received = <String>{};

    Future<void> downloadPage(String fileName) async {
      const maxPageRetries = 3;
      for (var attempt = 0; attempt < maxPageRetries; attempt++) {
        try {
          final v = versions?[fileName];
          final page = v != null
              ? await strokeOps.download(notebookId, dir, fileName, v)
              : await decodePageBytesInBackground(
                  await _remote.downloadFile('${dir}pages/$fileName'));
          if (onPage != null) {
            await onPage(fileName, page);
          } else {
            pages[fileName] = page;
          }
          received.add(fileName);
          return;
        } catch (e) {
          if (attempt == maxPageRetries - 1) {
            debugPrint('[Sync] FAILED to download page $fileName '
                'for $notebookId after $maxPageRetries attempts: $e');
            rethrow;
          }
          await Future.delayed(
              Duration(milliseconds: 200 * (attempt + 1)));
        }
      }
    }

    final pageFutures = <Future<void>>[];
    for (final item in pageItems) {
      if (!item.isDirectory && item.name.endsWith('.json')) {
        pageFutures
            .add(gate.run(() => downloadPage(item.name)).then((_) => oneDone()));
      }
    }
    listedMore(pageFutures.length);
    // eagerError:false so all pages attempt even if some fail
    await Future.wait(pageFutures, eagerError: false);

    // Verify we got every page listed in document.pages
    final expectedFileNames = meta.document.pages
        .map((e) => e.fileName)
        .where((f) => f.isNotEmpty)
        .toSet();
    final missingPages = expectedFileNames.difference(received);
    if (missingPages.isNotEmpty) {
      debugPrint('[Sync] Retrying ${missingPages.length} missing pages '
          'for $notebookId: $missingPages');
      // Sequential retry for the stragglers
      for (final fileName in missingPages) {
        try {
          await downloadPage(fileName);
        } catch (e) {
          debugPrint('[Sync] Page $fileName still missing after retry: $e');
          // Continue — caller will detect the mismatch
        }
      }
    }

    final assets = await assetsDone;
    final symbols = await symbolsDone;

    return (
      metadata: meta.metadata,
      document: meta.document,
      pages: pages,
      assets: assets,
      symbolLibraries: symbols,
      pageEtags: {
        for (final item in pageItems)
          if (item.version != null && received.contains(item.name))
            item.name: versions?[item.name] ?? item.version!,
      },
    );
  }

  /// Every asset of an exploded notebook; a failed one is logged, not fatal.
  Future<Map<String, Uint8List>> _downloadExplodedAssets(
      String notebookId,
      String dir,
      RequestGate gate,
      void Function(int files) onListed,
      void Function() onDone,
      [AssetSink? onAsset]) async {
    // Download assets. eagerError:false so a single transient WebDAV
    // failure on a flaky network (e.g. Tailscale) doesn't abort the
    // whole batch and leave the rebuilt .abelnote missing assets the
    // server actually has — those would later render with the orange
    // broken-image badge on the iPad even though "Ricarica" appeared
    // to succeed. Per-asset retry mirrors the per-page retry above.
    final assets = <String, Uint8List>{};
    final failedAssets = <String>[];
    try {
      final assetItems = await _remote.listDirectory('${dir}assets/');

      Future<void> downloadAsset(String name) async {
        const maxAssetRetries = 3;
        for (var attempt = 0; attempt < maxAssetRetries; attempt++) {
          try {
            final data = await _remote.downloadFile('${dir}assets/$name');
            if (onAsset != null) {
              await onAsset(name, data);
            } else {
              assets[name] = data;
            }
            return;
          } catch (e) {
            if (attempt == maxAssetRetries - 1) {
              debugPrint('[Sync] FAILED to download asset $name '
                  'for $notebookId after $maxAssetRetries attempts: $e');
              failedAssets.add(name);
              return;
            }
            await Future.delayed(Duration(milliseconds: 200 * (attempt + 1)));
          }
        }
      }

      final assetFutures = <Future<void>>[];
      for (final item in assetItems) {
        if (!item.isDirectory) {
          assetFutures.add(
              gate.run(() => downloadAsset(item.name)).then((_) => onDone()));
        }
      }
      onListed(assetFutures.length);
      await Future.wait(assetFutures, eagerError: false);
      if (failedAssets.isNotEmpty) {
        debugPrint('[Sync] downloadExplodedFull($notebookId): '
            '${failedAssets.length} asset(s) failed after retries: '
            '$failedAssets');
      }
    } catch (e) {
      debugPrint('[Sync] downloadExplodedFull($notebookId) asset phase '
          'aborted: $e');
    }
    return assets;
  }

  Future<List<Map<String, dynamic>>> _downloadExplodedSymbols(String dir) async {
    try {
      final symData = await _remote.downloadFile('${dir}symbols.json');
      return (jsonDecode(utf8.decode(symData)) as List)
          .cast<Map<String, dynamic>>();
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  /// Estrae tutte le pagine da un archivio .abelnote raw bytes.
  Map<String, PageData> extractAllPages(Uint8List data) {
    final archive = decodeNotebookArchive(data);
    final pages = <String, PageData>{};

    for (final file in archive.files) {
      if (file.name.startsWith('${AppConfig.pagesDir}/') &&
          file.name.endsWith('.json')) {
        final fileName = file.name.split('/').last;
        pages[fileName] = decodePageBytes(file.content as List<int>);
      }
    }

    return pages;
  }

  /// Background-isolate version of [extractNotebookContents].
  ///
  /// Replaces the old extractAllPagesIsolated + extractAllAssetsIsolated
  /// pair on the notebook-open path: one isolate spawn and ONE copy of
  /// the multi-MB archive across the isolate boundary instead of two.
  Future<NotebookContents> extractNotebookContentsIsolated(Uint8List data) {
    return compute(_extractContentsImpl, data);
  }

  /// Header of the loose store at [dir] plus only the pages [pageKeys] and
  /// assets [assetKeys] it holds: what a background push of a few dirty
  /// pages needs, without decoding the whole notebook. Null when the store
  /// or its header cannot be read.
  Future<LooseStoreContents?> loadLooseStorePartial(String dir,
      Iterable<String> pageKeys, Iterable<String> assetKeys) async {
    final idx = await loadLooseStoreIndex(dir);
    if (idx == null) return null;
    final wanted = [
      for (final k in pageKeys)
        if (idx.pageFiles.contains(k)) k,
    ];
    final loaded = await loadStorePages(dir, wanted);
    final assets = <String, Uint8List>{};
    final folder = NamedFolder(p.join(dir, AppConfig.assetsDir));
    for (final k in assetKeys) {
      if (!idx.assetKeys.contains(k)) continue;
      await _readAssetAny(folder.file(k), k, assets);
    }
    return (
      metadata: idx.metadata,
      document: idx.document,
      pages: loaded.pages,
      assets: assets,
      symbolLibraries: idx.symbolLibraries,
    );
  }

  /// Just the page a notebook opens on (see [startPosition])
  /// and the assets it shows, so the editor can appear while
  /// [loadLooseStoreFromDisk] reads the rest. Null when the store or that
  /// page cannot be read: the caller then waits for the full load.
  Future<LooseStoreStart?> loadLooseStoreStart(
      String dir, String? savedChapter, int savedPage) {
    return compute(_loadLooseStoreStartImpl, (dir, savedChapter, savedPage));
  }

  /// Estrae tutti gli asset binari (immagini) da un archivio .abelnote.
  Map<String, Uint8List> extractAllAssets(Uint8List data) {
    final archive = decodeNotebookArchive(data);
    final assets = <String, Uint8List>{};
    for (final file in archive.files) {
      if (file.name.startsWith('${AppConfig.assetsDir}/') && file.isFile) {
        final fileName = file.name.substring('${AppConfig.assetsDir}/'.length);
        if (fileName.isNotEmpty) {
          assets[fileName] = Uint8List.fromList(file.content as List<int>);
        }
      }
    }
    return assets;
  }
}
