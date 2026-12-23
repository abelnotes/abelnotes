part of '../notebook_provider.dart';

extension NotebookListDownload on NotebookListNotifier {
  /// The card reads the DB row but the editor reads the stored metadata.json:
  /// a rename made elsewhere has to reach both or they disagree.
  Future<void> _mirrorMetaLocally(
      FileService fileService, NotebookMetadata remote) async {
    // The open editor owns its copy and merges the change itself.
    if (await _ownedByEditor(remote.id)) return;
    try {
      final f = File(p.join(
          fileService.notebookStoreDir(remote.id), AppConfig.metadataFile));
      if (!await f.exists()) return;
      final local = NotebookMetadata.fromJson(
          jsonDecode(await f.openString()) as Map<String, dynamic>);
      if (!remote.modifiedAt.isAfter(local.modifiedAt) ||
          (local.title == remote.title &&
              local.coverColor == remote.coverColor &&
              listEquals(local.tags, remote.tags))) {
        return;
      }
      final patched = local.copyWith(
        title: remote.title,
        coverColor: remote.coverColor,
        tags: remote.tags,
        modifiedAt: remote.modifiedAt,
      );
      await fileService.saveNotebookIncremental(remote.id,
          metadataJson:
              Uint8List.fromList(utf8.encode(jsonEncode(patched.toJson()))));
    } catch (e) {
      debugPrint('[Library] Could not mirror metadata of ${remote.id}: $e');
    }
  }

  /// Download a single notebook's cache + library metadata.
  ///
  /// IMPORTANT: the `<name>.abelnote` file at the server root is NOT updated
  /// by other devices doing delta-sync — they write pages directly to the
  /// `.sync/<id>/` folder and never re-pack the monolithic ZIP.  Downloading
  /// the root `.abelnote` therefore yields a stale snapshot for the page
  /// count (often just "1 pagina" until the user opens the notebook).
  ///
  /// Two-stage strategy to keep the library fast AND show a correct count:
  ///   1. Cache the root `.abelnote` bytes as-is so `_openNotebook` has
  ///      something to open instantly offline.
  ///   2. Fetch ONLY `.sync/<id>/metadata.json` (tiny, ~1 KB) and use
  ///      that metadata to stamp the library card — gives real pageCount
  ///      without downloading all pages.  Pages are fetched on-demand by
  ///      the canvas pull timer when the notebook is opened.
  ///
  /// Previously this did a full `downloadExplodedFull` on every notebook
  /// on first-sync, which issued N+1 HTTP requests per notebook (N pages
  /// + assets + PROPFINDs).  For a library of 10 large notebooks this
  /// turned into 1000+ requests sequentially → "estremamente lento".
  Future<bool> _downloadAndCache(
    dynamic webdav,
    SyncService syncService,
    FileService fileService,
    String remotePath,
    RemoteItem file,
  ) async {
    const maxRetries = 2;
    for (var attempt = 0; attempt < maxRetries; attempt++) {
      try {
        // ── Best-effort UUID extraction from filename ──────────────────
        // The app names new notebooks as `${sanitized_title}_${uuid}.abelnote`.
        // If the pattern matches we can kick off the delta-metadata GET in
        // PARALLEL with the root download, halving the per-notebook latency
        // on the initial sync pass.  If the filename doesn't embed a UUID,
        // fall back to sequential fetch after parsing the root ZIP.
        final uuidMatch = NotebookListNotifier._rootIdRe.firstMatch(file.name);

        // ── Fast path: if we already have a local copy of this notebook AND
        // the delta folder is alive on the server, skip the big root .abelnote
        // download entirely. We only need the tiny `<id>/metadata.json`
        // (~1 KB) to refresh the library card; the canvas pull takes care
        // of pulling page content when the notebook is opened.
        //
        // Saves ~33 MB per library refresh for a heavy notebook whose root
        // .abelnote is stale anyway (nobody rewrites it in the delta era).
        if (uuidMatch != null) {
          final candidateId = uuidMatch.group(1)!;
          final hasLocal = await fileService.hasLocalCopy(candidateId);
          if (hasLocal) {
            try {
              final deltaMeta =
                  await syncService.downloadDeltaMetadataOnly(candidateId);
              if (deltaMeta != null) {
                final existing = await fileService.getNotebookMeta(candidateId);
                await fileService.upsertNotebookMeta(
                  id: candidateId,
                  title: deltaMeta.title,
                  remotePath: remotePath,
                  // Preserve the canvas-maintained etag + localModifiedAt —
                  // the library has no authority over those, they reflect
                  // the live delta _st maintained by the canvas pull/save.
                  etag: existing?['etag'] as String?,
                  localModifiedAt: existing?['local_modified_at'] != null
                      ? DateTime.tryParse(
                              existing!['local_modified_at'] as String) ??
                          deltaMeta.modifiedAt
                      : deltaMeta.modifiedAt,
                  remoteModifiedAt: file.lastModified,
                  syncStatus: (existing?['sync_status'] as String?) ?? 'synced',
                  fileSize: existing?['file_size'] as int?,
                  coverColor: deltaMeta.coverColor,
                  coverStyle: deltaMeta.coverStyle,
                  paperType: deltaMeta.paperType,
                  pageCount: deltaMeta.pageCount,
                  createdAt: deltaMeta.createdAt,
                );
                debugPrint('[Library] Fast-path refresh for $candidateId '
                    '(delta-meta only, root .abelnote NOT downloaded, '
                    'pageCount=${deltaMeta.pageCount})');
                return true;
              }
            } catch (e) {
              debugPrint('[Library] Fast-path delta-meta fetch failed for '
                  '$candidateId, falling back to root download: $e');
              // Fall through to the slow path below.
            }
          }
        }

        // First sight of a delta notebook: its root is a stale snapshot (up to
        // 150 MB) and the card needs only metadata.json, so skip the root.
        if (uuidMatch != null) {
          final candidateId = uuidMatch.group(1)!;
          if (!await fileService.hasLocalCopy(candidateId)) {
            final deltaMeta =
                await syncService.downloadDeltaMetadataOnly(candidateId);
            if (deltaMeta != null && deltaMeta.id == candidateId) {
              await _saveStubRow(fileService, deltaMeta, remotePath, file);
              debugPrint('[Library] $candidateId listed from delta metadata '
                  '(root not downloaded)');
              return true;
            }
          }
        }

        final Future<NotebookMetadata?> deltaFut = uuidMatch != null
            ? syncService.downloadDeltaMetadataOnly(uuidMatch.group(1)!)
            : Future.value(null);

        // Use the long timeout for the root .abelnote — these can be 60+ MB
        // for heavy notebooks and the default 120 s deadline killed the
        // request mid-stream (Automotive notebook download timing out
        // after 2 minutes on Tailscale).
        final Uint8List fullData = await webdav.downloadFile(
          remotePath,
          timeoutSeconds: AppConfig.webdavLargeDownloadTimeoutSeconds,
        );

        // Validate ZIP integrity before touching anything else
        SyncService.validateNotebookArchive(fullData,
            context: 'downloadAndCache $remotePath');

        // Parse metadata off the main thread (cheap, single-file decode)
        final rootMeta =
            await SyncService.parseNotebookMetadataIsolate(fullData);

        // ── Get authoritative pageCount from delta folder if present ──
        NotebookMetadata libraryMeta = rootMeta;
        DateTime libraryModifiedAt = rootMeta.modifiedAt;
        NotebookMetadata? deltaMeta = await deltaFut;
        // If the filename didn't embed a UUID we couldn't start the delta
        // fetch in parallel — run it now with the real ID from metadata.
        if (deltaMeta == null && uuidMatch == null) {
          deltaMeta = await syncService.downloadDeltaMetadataOnly(rootMeta.id);
        }
        // Safety: a UUID-from-filename mismatch (user renamed file?) would
        // make the parallel fetch return the wrong metadata.  Trust the root
        // ZIP's ID — if the two diverge, fall back to a fresh fetch by the
        // real ID.
        if (deltaMeta != null &&
            uuidMatch != null &&
            deltaMeta.id != rootMeta.id) {
          deltaMeta = await syncService.downloadDeltaMetadataOnly(rootMeta.id);
        }
        if (deltaMeta != null) {
          libraryMeta = deltaMeta;
          libraryModifiedAt = deltaMeta.modifiedAt;
          debugPrint('[Library] Refreshed library meta for '
              '"${rootMeta.title}" from delta '
              '(pageCount=${deltaMeta.pageCount})');
        } else {
          // No delta metadata (legacy single-device notebook or transient
          // network failure) — fall back to the root .abelnote's metadata
          // and integrity-check it since it's now our source of truth.
          if (rootMeta.pageCount > 0) {
            final actualPages = syncService.extractAllPages(fullData);
            if (actualPages.length < rootMeta.pageCount) {
              throw CorruptedArchiveException(
                'Page count mismatch for $remotePath: '
                'metadata says ${rootMeta.pageCount} pages, '
                'archive contains ${actualPages.length}',
              );
            }
          }
        }

        // Save file ONLY if a local copy doesn't already exist. An
        // existing local .abelnote is always considered more authoritative
        // than the server's root ZIP: the delta-sync path writes pages
        // directly to .sync/<id>/* without updating the root ZIP, so the
        // root is typically stale by minutes to hours. Overwriting local
        // with the stale server ZIP would silently destroy pages the
        // canvas just pulled (the 'AICD saved 43 MB of strokes, library
        // refresh ran, now file is 33 MB and 10 MB of content is gone'
        // bug). First-time cache of a never-before-seen notebook still
        // works because then there is no local file.
        final hasLocal = await fileService.hasLocalCopy(rootMeta.id);
        // The root of a delta notebook is a stale snapshot: caching it would
        // make the notebook open blank offline. Left as a stub, it is
        // downloaded whole the first time it is opened.
        final stub = !hasLocal && deltaMeta != null;
        if (stub) {
          debugPrint('[Library] ${rootMeta.id} kept as a stub until opened');
        } else if (!hasLocal) {
          await fileService.saveNotebookFile(rootMeta.id, fullData);
          debugPrint('[Library] First-time cache of ${rootMeta.id} '
              '(${fullData.length} bytes from server root .abelnote)');
        } else {
          debugPrint(
              '[Library] NOT overwriting local .abelnote for ${rootMeta.id} '
              '(local is canvas-maintained, server root ZIP is stale)');
        }
        await fileService.upsertNotebookMeta(
          id: rootMeta.id,
          title: libraryMeta.title,
          remotePath: remotePath,
          etag: file.version,
          localModifiedAt: libraryModifiedAt,
          remoteModifiedAt: file.lastModified,
          syncStatus: 'synced',
          fileSize: stub
              ? null
              : hasLocal
                  ? (await fileService.readNotebookFile(rootMeta.id))?.length ??
                      fullData.length
                  : fullData.length,
          coverColor: libraryMeta.coverColor,
          coverStyle: libraryMeta.coverStyle,
          paperType: libraryMeta.paperType,
          pageCount: libraryMeta.pageCount,
          createdAt: libraryMeta.createdAt,
        );
        if (stub) {
          await fileService.setNotebookDownloadSkipped(rootMeta.id, true,
              pending: true);
        }
        return true;
      } catch (e) {
        if (e is CorruptedArchiveException) {
          debugPrint('[Library] CORRUPTED notebook ${file.name}: $e');
          return false;
        }
        if (attempt == maxRetries - 1) {
          debugPrint(
              '[Library] FAILED to load ${file.name} after $maxRetries attempts: $e');
          return false;
        }
        await Future.delayed(const Duration(milliseconds: 500));
      }
    }
    return false;
  }

  Future<void> _saveStubRow(FileService fileService, NotebookMetadata meta,
      String remotePath, RemoteItem file) async {
    await fileService.upsertNotebookMeta(
      id: meta.id,
      title: meta.title,
      remotePath: remotePath,
      etag: file.version,
      localModifiedAt: meta.modifiedAt,
      remoteModifiedAt: file.lastModified,
      syncStatus: 'synced',
      fileSize: null,
      coverColor: meta.coverColor,
      coverStyle: meta.coverStyle,
      paperType: meta.paperType,
      pageCount: meta.pageCount,
      createdAt: meta.createdAt,
    );
    await fileService.setNotebookDownloadSkipped(meta.id, true, pending: true);
  }
}
