import 'dart:async';
import 'dart:convert';
import 'package:abelnotes/core/platform/zip_entry.dart';
import 'package:abelnotes/core/services/zip_guard.dart';
import 'package:abelnotes/core/platform/io.dart';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/core/notebook/start_position.dart';
import 'package:abelnotes/core/pdf/pdf_sources.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/core/services/request_gate.dart';
import 'package:abelnotes/core/services/webdav_batch.dart';
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/server_reach.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/core/sync/device_id.dart';
import 'package:abelnotes/core/sync/stroke_ops_remote.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/named_folder.dart';

part 'sync_service_parts/remote.dart';
part 'sync_service_parts/upload.dart';
part 'sync_service_parts/download.dart';

/// A whole notebook as read from its delta folder.
/// Receives one downloaded page; see [SyncService.downloadWhole].
typedef PageSink = Future<void> Function(String fileName, PageData page);

/// Receives one downloaded asset; see [SyncService.downloadWhole].
typedef AssetSink = Future<void> Function(String name, Uint8List bytes);

typedef ExplodedNotebook = ({
  NotebookMetadata metadata,
  DocumentStructure document,
  Map<String, PageData> pages,
  Map<String, Uint8List> assets,
  List<Map<String, dynamic>> symbolLibraries,
  // Server version of each page received, from the listing taken before
  // the downloads: never newer than the bytes, so safe as a pull baseline.
  Map<String, String> pageEtags,
});

/// Thrown when the notebook has no local copy and no server is reachable
/// to download it. Typed (instead of a bare `Exception(message)`) so the
/// opener can show a localized message to the user.
class NoLocalCopyOfflineException implements Exception {
  @override
  String toString() =>
      'NoLocalCopyOfflineException: no local copy and not connected to a server';
}

/// The server lists pages it does not hold: the device that wrote them has not
/// sent them all yet.
class NotebookHalfUploadedException implements Exception {
  NotebookHalfUploadedException(this.missing);
  final int missing;
  @override
  String toString() =>
      'NotebookHalfUploadedException: $missing pages are not on the server';
}

/// Engine di sincronizzazione offline-first.
///
/// Strategia:
/// 1. Ogni modifica va prima in locale (immediata)
/// 2. Le pagine modificate vengono marcate "dirty"
/// 3. Upload solo delle pagine dirty (delta sync)
/// 4. Conflict detection via ETag comparison
/// Files received so far, of how many.
typedef DownloadProgress = void Function(int done, int total);

class SyncService {
  final RemoteStore? _remoteOrNull;
  final Set<String> _explodedDirsReady = {}; // notebook IDs with confirmed folders
  // Delta folders known to hold metadata.json. Separate from the MKCOL cache:
  // an upload that failed after MKCOL left an empty folder that
  // deltaFolderExists called alive, and callers marked the notebook synced.
  final Set<String> _deltaCommitted = {};
  // The shared `_delta/` parent is known to exist on the server.
  bool _deltaRootReady = false;

  SyncService(this._remoteOrNull, [FileService? fileService]);

  /// True when no server is connected (local-only mode): every pure ZIP /
  /// loose-store helper still works, only genuine network calls are blocked.
  bool get isOffline => _remoteOrNull == null;

  /// Network client. Throws [NoRemoteException] in local-only mode. Pure
  /// helpers (createNotebookPackage, extractNotebookContents,
  /// loadLooseStoreFromDisk, parseNotebookMetadata, buildPackageBytes) never
  /// touch this, so they run offline; only real network operations reach it.
  RemoteStore get remote => _remote;
  RemoteStore get _remote => _remoteOrNull ?? (throw NoRemoteException());

  /// Stroke delta chunks of this server (see StrokeOps); unused while off.
  @visibleForTesting
  late final StrokeOpsRemote strokeOps =
      StrokeOpsRemote(_remote, device: DeviceId.loaded);

  // ── Integrity Protection ──

  /// Validates that a byte buffer is a well-formed ZIP with the required
  /// notebook archive entries (metadata.json + document.json).
  /// Throws [CorruptedArchiveException] on failure.
  static void validateNotebookArchive(Uint8List data, {String context = ''}) {
    if (data.length < 22) {
      throw CorruptedArchiveException(
        'Archive too small (${data.length} bytes)${context.isNotEmpty ? ' [$context]' : ''}',
      );
    }
    // Quick check: ZIP magic number
    if (data[0] != 0x50 || data[1] != 0x4B) {
      throw CorruptedArchiveException(
        'Not a ZIP file (bad magic)${context.isNotEmpty ? ' [$context]' : ''}',
      );
    }
    // Full parse to find End of Central Directory
    try {
      final archive = decodeNotebookArchive(data);
      final hasMetadata = archive.findFile(AppConfig.metadataFile) != null;
      final hasDocument = archive.findFile(AppConfig.documentFile) != null;
      if (!hasMetadata || !hasDocument) {
        throw CorruptedArchiveException(
          'Missing required files (metadata=$hasMetadata, document=$hasDocument)'
          '${context.isNotEmpty ? ' [$context]' : ''}',
        );
      }
    } on CorruptedArchiveException {
      rethrow;
    } catch (e) {
      throw CorruptedArchiveException(
        'ZIP parse failed: $e${context.isNotEmpty ? ' [$context]' : ''}',
      );
    }
  }

  /// True for asset types that are already internally compressed (PNG,
  /// JPEG, PDF, ...). Deflating them again inside the .abelnote ZIP is the
  /// dominant CPU cost of every local autosave on image-heavy notebooks
  /// and yields a ~0-3% size gain — such entries are STOREd instead.
  /// Page/metadata JSON keeps normal deflate (it compresses 5-10×).
  static bool isPrecompressedAsset(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return false;
    switch (name.substring(dot + 1).toLowerCase()) {
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'webp':
      case 'gif':
      case 'heic':
      case 'heif':
      case 'avif':
      case 'pdf':
      case 'zip':
        return true;
    }
    return false;
  }

  /// Parsa un archivio .abelnote scaricato.
  ({NotebookMetadata metadata, DocumentStructure document})
      _parseNotebookArchive(Uint8List data) {
    final archive = decodeNotebookArchive(data);

    // Estrai metadata.json
    final metadataFile = archive.findFile(AppConfig.metadataFile);
    if (metadataFile == null) {
      throw Exception('Invalid .abelnote: missing ${AppConfig.metadataFile}');
    }
    final metadataJson = jsonDecode(
      utf8.decode(metadataFile.content as List<int>),
    );
    final metadata =
        NotebookMetadata.fromJson(metadataJson as Map<String, dynamic>);

    // Estrai document.json
    final documentFile = archive.findFile(AppConfig.documentFile);
    if (documentFile == null) {
      throw Exception('Invalid .abelnote: missing ${AppConfig.documentFile}');
    }
    final documentJson = jsonDecode(
      utf8.decode(documentFile.content as List<int>),
    );
    final document =
        DocumentStructure.fromJson(documentJson as Map<String, dynamic>);

    return (metadata: metadata, document: document);
  }

  /// Public wrapper for parsing .abelnote metadata from raw bytes.
  /// Used by the library to read from local cache.
  ({NotebookMetadata metadata, DocumentStructure document})
      parseNotebookMetadata(Uint8List data) => _parseNotebookArchive(data);

  /// Parse .abelnote metadata off the main thread using compute().
  static Future<NotebookMetadata> parseNotebookMetadataIsolate(Uint8List data) {
    return compute(_parseMetadataInIsolate, data);
  }

  static NotebookMetadata _parseMetadataInIsolate(Uint8List data) {
    final archive = decodeNotebookArchive(data);
    final metadataFile = archive.findFile(AppConfig.metadataFile);
    if (metadataFile == null) {
      throw Exception('Missing ${AppConfig.metadataFile}');
    }
    final json = jsonDecode(utf8.decode(metadataFile.content as List<int>));
    return NotebookMetadata.fromJson(json as Map<String, dynamic>);
  }

  /// Accepts both spellings even though uploads still write
  /// storageExtension: a notebook put there by hand, or by a future version
  /// that renames remote files, must not go missing.
  static List<RemoteItem> notebooksIn(Iterable<RemoteItem> root) => root
      .where((item) => !item.isDirectory && AppConfig.isNotebookPath(item.name))
      .toList();

  /// False once the server answered 412 to the very version it holds: it
  /// does not honour If-Match, so page uploads go back to plain PUTs.
  bool _conditionalPagePuts = true;

  /// Chunk baseline fingerprints of [notebookId], to keep for a later session.
  Map<String, ({String version, String print})> opsPrints(String notebookId) =>
      strokeOps.prints(notebookId);

  /// Fingerprints kept by an earlier session (StrokeOpsRemote.offerSeeds).
  void offerOpsSeeds(String notebookId,
          Map<String, ({String version, String print})> prints) =>
      strokeOps.offerSeeds(notebookId, prints);

  /// Readers gate of each notebook as its document.json last read or
  /// written here said it (README.md, "Readers gate").
  final Map<String, ({String? version, int? since})> _docGates = {};

  /// The page list last read or written here and its server version: with
  /// many pages it is by far the biggest file of a save or a pull, and it
  /// rarely changes.
  final Map<String, ({String version, String digest, DocumentStructure doc})>
      _docSeen = {};

  void _rememberDoc(
      String notebookId, String? version, Uint8List bytes, DocumentStructure doc) {
    if (version == null || version.isEmpty) {
      _docSeen.remove(notebookId);
      return;
    }
    _docSeen[notebookId] =
        (version: version, digest: '${sha256.convert(bytes)}', doc: doc);
  }

  /// The server still holds exactly [bytes] as the page list this device
  /// merged ([base]): writing them again would change nothing.
  Future<bool> _docAlreadyThere(
      String notebookId, String path, String? base, Uint8List bytes) async {
    final seen = _docSeen[notebookId];
    if (base == null || seen == null || !_sameVersion(seen.version, base)) {
      return false;
    }
    if (seen.digest != '${sha256.convert(bytes)}') return false;
    try {
      final now = await _remote.getVersion(path);
      return now != null && _sameVersion(now, base);
    } catch (_) {
      return false; // the write itself tells
    }
  }

  /// Whether this service may write chunks for [notebookId], as far as it
  /// knows without asking the server; null when it does not know yet.
  bool? chunkWritesOpen(String notebookId) {
    if (!StrokeOps.writing) return false;
    final g = _docGates[notebookId];
    return g == null ? null : readersGateOpen(g.since);
  }

  /// First time each page upload found its file gone, see [_putPageIfUnchanged].
  final Map<String, DateTime> _absentSince = {};

  @visibleForTesting
  Duration lostPageGrace = const Duration(seconds: 15);

  static bool _sameVersion(String a, String b) {
    String norm(String v) => v.replaceFirst('W/', '').replaceAll('"', '');
    return norm(a) == norm(b);
  }

  /// Delta upload: sends only the changed pages + metadata + document.
  /// Returns metadata.json ETag + the per-page ETags we actually wrote.
  ///
  /// Upload order ensures consistency:
  ///  1. Assets + pages in parallel (data files)
  ///  2. metadata.json LAST (acts as "commit" — other devices detect
  ///     changes via the metadata ETag, so updating it last guarantees
  ///     that all referenced data is already on the server).
  ///
  /// document.json is uploaded in parallel with Phase 1 because the
  /// "published state" is gated on metadata.json only.
  ///
  /// If any data upload fails, metadata is NOT updated → other devices
  /// see the old consistent state rather than a partial one.
  ///
  /// The returned `pageEtags` map contains ETags from THIS upload only.
  /// Callers should merge these into their cached ETag table rather than
  /// replace it — replacing would swallow concurrent uploads from other
  /// devices (the next pull would treat those pages as unchanged and
  /// silently miss remote edits).
  ///
  /// [pageBaseVersions] holds, per page, the server version the edit started
  /// from: that page only lands over it, else [RemotePagesChangedException].
  Future<({
    String? metaEtag,
    Map<String, String> pageEtags,
    List<String> failedPageDeletes,
    List<String> failedAssetDeletes,
    String? docVersion,
  })> syncDelta({
    required String notebookId,
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> dirtyPages,
    Map<String, Uint8List>? preEncodedPages,
    Map<String, Uint8List>? dirtyAssets,
    List<Map<String, dynamic>>? symbolLibraries,
    List<String>? deletedPageFileNames,
    List<String>? deletedAssetFileNames,
    Map<String, String>? pageBaseVersions,
    String? documentBaseVersion,
    Map<String, PageData>? pageBaselines,
    Set<String> compactPages = const {},
    bool createOnly = false,
    Set<String> createOnlyPages = const {},
  }) async {
    try {
      return await _syncDeltaInner(
        notebookId: notebookId,
        metadata: metadata,
        document: document,
        dirtyPages: dirtyPages,
        preEncodedPages: preEncodedPages,
        dirtyAssets: dirtyAssets,
        symbolLibraries: symbolLibraries,
        deletedPageFileNames: deletedPageFileNames,
        deletedAssetFileNames: deletedAssetFileNames,
        pageBaseVersions: pageBaseVersions,
        documentBaseVersion: documentBaseVersion,
        pageBaselines: pageBaselines,
        compactPages: compactPages,
        createOnly: createOnly,
        createOnlyPages: createOnlyPages,
      );
    } catch (e) {
      // A 409/404 mid-upload usually means the delta folder vanished under
      // us (deleted from another device). Drop the "confirmed" cache entry
      // so the next save re-runs MKCOL instead of failing with 409 forever
      // (until app restart, since _explodedDirsReady was never invalidated).
      final cause = e is MetadataCommitFailedException ? e.cause : e;
      if (cause is RemoteStoreException &&
          (cause.statusCode == 409 || cause.statusCode == 404)) {
        _explodedDirsReady.remove(notebookId);
        _deltaCommitted.remove(notebookId);
        _deltaRootReady = false;
      }
      rethrow;
    }
  }

  Future<({
    String? metaEtag,
    Map<String, String> pageEtags,
    List<String> failedPageDeletes,
    List<String> failedAssetDeletes,
    String? docVersion,
  })> _syncDeltaInner({
    required String notebookId,
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> dirtyPages,
    Map<String, Uint8List>? preEncodedPages,
    Map<String, Uint8List>? dirtyAssets,
    List<Map<String, dynamic>>? symbolLibraries,
    List<String>? deletedPageFileNames,
    List<String>? deletedAssetFileNames,
    Map<String, String>? pageBaseVersions,
    String? documentBaseVersion,
    Map<String, PageData>? pageBaselines,
    Set<String> compactPages = const {},
    bool createOnly = false,
    Set<String> createOnlyPages = const {},
  }) async {
    await _ensureDeltaDir(notebookId);
    final dir = _deltaDir(notebookId);

    // ── Phase 0: Delete removed pages from server (fire in parallel) ──
    // Track which deletes actually failed (vs 404 = already-deleted) so
    // the caller can persist them and retry next save. Without this the
    // request was silently lost on flaky networks and the orphan stayed
    // on the server forever.
    final deleteFutures = <Future<void>>[];
    final failedPageDeletes = <String>[];
    final failedAssetDeletes = <String>[];
    if (deletedPageFileNames != null && deletedPageFileNames.isNotEmpty) {
      for (final fileName in deletedPageFileNames) {
        deleteFutures.add(
          _remote.delete('${dir}pages/$fileName').catchError((Object e) {
            if (e is RemoteStoreException && e.statusCode == 404) return;
            failedPageDeletes.add(fileName);
            debugPrint('[Sync] Delete of pages/$fileName failed: $e');
          }),
        );
        if (StrokeOps.read) {
          deleteFutures.add(strokeOps.deleteChunks(notebookId, dir, fileName,
              strokeOps.chunksOf(notebookId, fileName)));
        }
      }
    }
    if (deletedAssetFileNames != null && deletedAssetFileNames.isNotEmpty) {
      for (final assetName in deletedAssetFileNames) {
        deleteFutures.add(
          _remote.delete('${dir}assets/$assetName').catchError((Object e) {
            if (e is RemoteStoreException && e.statusCode == 404) return;
            failedAssetDeletes.add(assetName);
            debugPrint('[Sync] Delete of assets/$assetName failed: $e');
          }),
        );
      }
    }

    // ── Phase 1: Upload raw data (pages + assets + symbols) in parallel ──
    //
    // Previously document.json was uploaded alongside pages in this phase.
    // That was a silent data-loss bug on flaky networks: if one page upload
    // failed, Future.wait threw and metadata.json stayed old — but
    // document.json had ALREADY uploaded successfully. The server was left
    // in a state where document.json referenced the new pages but some of
    // those page files were still the old version. Remote clients pulled
    // metadata's old ETag, skipped the sync, and silently dropped the
    // strokes that lived on the failed pages.
    //
    // Fix: ordered commit — pages/assets first, document.json only if they
    // all succeeded, then metadata.json as the final commit marker.
    const dt = AppConfig.webdavDeltaTimeoutSeconds;
    // Chunk writers mark document.json; any other write drops the mark.
    final docBase = _conditionalPagePuts ? documentBaseVersion : null;
    int? readersSince;
    var chunksOpen = false;
    if (StrokeOps.writing) {
      final seen = await _readersSinceFor(notebookId, dir, docBase);
      final now = DateTime.now().millisecondsSinceEpoch;
      readersSince = seen == null || seen > now ? now : seen;
      chunksOpen = readersGateOpen(seen);
    }
    final parallel =
        await parallelCallsFor(_remote, dirtyPages.length + (dirtyAssets?.length ?? 0));
    final gate = RequestGate(parallel), bigGate = RequestGate(6);
    final pageUploads = <String, Future<String?>>{};
    final dataUploads = <Future<String?>>[];
    final movedPages = <String>[];
    final chunkChecks = <String, Future<bool> Function()>{};

    for (final e in dirtyPages.entries) {
      final chunk = chunksOpen && !compactPages.contains(e.key)
          ? _chunkFor(notebookId, e.key, e.value,
              pageBaseVersions?[e.key], pageBaselines?[e.key])
          : null;
      if (chunk != null) {
        final fn = e.key;
        pageUploads[fn] = gate
            .run<String?>(() => _putChunk(notebookId, dir, fn, e.value, chunk,
                pageBaseVersions![fn]!, dt,
                onWritten: (check) => chunkChecks[fn] = check))
            .catchError((Object err, StackTrace st) {
          if (err is! _PageMovedOnServer) Error.throwWithStackTrace(err, st);
          movedPages.add(fn);
          return null;
        });
        continue;
      }
      pageUploads[e.key] = _uploadPage(
          notebookId, dir, e.key, e.value, preEncodedPages?[e.key],
          pageBaseVersions?[e.key], gate, dt,
          createOnly: createOnly || createOnlyPages.contains(e.key),
          onMoved: movedPages.add);
    }

    // Track expected sizes of asset uploads for the batched post-PUT
    // verification step below. Without batching, every asset PUT did its
    // own PROPFIND verify (50 PDF-import assets × 80ms RTT on Tailscale
    // = 4 seconds of serialised verification at the end of the save).
    // skipVerify=true here suppresses the per-PUT PROPFIND; we replace
    // it with one directory-level PROPFIND after Future.wait — same
    // truncation safety in 1 RTT instead of N.
    final expectedAssetSizes = <String, int>{};
    if (dirtyAssets != null && dirtyAssets.isNotEmpty) {
      for (final e in dirtyAssets.entries) {
        expectedAssetSizes[e.key] = e.value.length;
        final small = e.value.length <= WebDavBatch.maxFileBytes;
        dataUploads.add((small ? gate : bigGate).run(() => _remote.uploadFile(
            '${dir}assets/${e.key}', e.value,
            timeoutSeconds: dt, skipVerify: true)));
      }
    }

    if (symbolLibraries != null && symbolLibraries.isNotEmpty) {
      final symBytes = Uint8List.fromList(
        utf8.encode(jsonEncode(symbolLibraries)),
      );
      dataUploads.add(gate.run(() => _remote.uploadFile(
          '${dir}symbols.json', symBytes,
          timeoutSeconds: dt)));
    }

    // Wait for every data file. If any throws, we exit here and document.json
    // / metadata.json are NOT written — the server stays in its previous
    // consistent state.
    await Future.wait([
      ...pageUploads.values,
      ...dataUploads,
      ...deleteFutures,
    ]);

    final docBytes = Uint8List.fromList(utf8.encode(jsonEncode({
      ...document.toJson(),
      if (readersSince != null) StrokeOps.readersKey: readersSince,
    })));
    // Asked only now, with the uploads in, so that nothing slow comes between
    // this answer and the commit below; one round trip for all the questions.
    final docAsked = movedPages.isNotEmpty || expectedAssetSizes.isNotEmpty
        ? Future.value(false)
        : _docAlreadyThere(
            notebookId, '${dir}document.json', docBase, docBytes);
    await Future.wait([
      for (final e in chunkChecks.entries)
        gate.run(e.value).then((there) {
          if (there) return;
          movedPages.add(e.key);
          pageUploads[e.key] = Future.value(null);
        }),
    ]);
    final docThere = await docAsked;

    // Another device rewrote some of these pages: nothing may be committed
    // over them until they are merged.
    if (movedPages.isNotEmpty) {
      final uploaded = await _etagsOf(pageUploads);
      throw RemotePagesChangedException(
        fileNames: movedPages,
        uploadedEtags: uploaded,
      );
    }

    if (expectedAssetSizes.isNotEmpty) {
      await _verifyAssets(dir, expectedAssetSizes, dirtyAssets!, dt);
    }

    // ── Phase 1.5: document.json (only after every page/asset succeeded) ──
    // The page list lands only over the version this device last merged:
    // a blind write dropped pages another device had just added.
    final String? docVersion;
    if (docThere ||
        (expectedAssetSizes.isNotEmpty &&
            await _docAlreadyThere(
                notebookId, '${dir}document.json', docBase, docBytes))) {
      docVersion = docBase;
    } else if (docBase == null && !(createOnly && _conditionalPagePuts)) {
      docVersion = await _remote.uploadFile('${dir}document.json', docBytes,
          timeoutSeconds: dt, criticalVerify: true);
    } else {
      try {
        docVersion = docBase == null
            ? await _createDocument('${dir}document.json', docBytes, dt)
            : await _putPageIfUnchanged(
                '${dir}document.json', docBytes, docBase, dt);
      } on _PageMovedOnServer {
        final uploaded = await _etagsOf(pageUploads);
        _docGates.remove(notebookId);
        _docSeen.remove(notebookId);
        throw RemotePagesChangedException(
          fileNames: const [AppConfig.documentFile],
          uploadedEtags: uploaded,
        );
      }
    }
    _recordDocGate(notebookId, docVersion, docBytes);
    _rememberDoc(notebookId, docVersion, docBytes, document);

    // ── Phase 2: Upload metadata.json LAST (commit marker) ──
    // CRITICAL: pages + document are ALREADY committed at this point.
    // If metadata.json fails here, the server is half-committed: other
    // devices fast-path-skip on the unchanged meta-ETag and never see
    // the new pages. We surface the failure with the metadata bytes so
    // the caller can persist them and replay metadata-only until it
    // lands. Prior behaviour swallowed the throw at the outer catch
    // and only retried on the next user save — leaving cross-device
    // sync indefinitely stuck.
    final metaBytes = Uint8List.fromList(
      utf8.encode(jsonEncode(metadata.toJson())),
    );
    String? metaEtag;
    try {
      metaEtag = await _remote.uploadFile('${dir}metadata.json', metaBytes,
          timeoutSeconds: dt, criticalVerify: true);
      _deltaCommitted.add(notebookId);
    } catch (e) {
      throw MetadataCommitFailedException(
        notebookId: notebookId,
        metadataBytes: metaBytes,
        cause: e,
      );
    }

    final pageEtags = await _etagsOf(pageUploads);

    debugPrint('[Sync] Delta sync: ${dirtyPages.length} pages, '
        '${dirtyAssets?.length ?? 0} assets → $dir');

    return (
      metaEtag: metaEtag,
      pageEtags: pageEtags,
      failedPageDeletes: failedPageDeletes,
      failedAssetDeletes: failedAssetDeletes,
      docVersion: docVersion?.replaceAll('"', ''),
    );
  }

  /// Writes one page whole. A page another device moved meanwhile is reported
  /// to [onMoved] and gives null.
  Future<String?> _uploadPage(
      String notebookId,
      String dir,
      String fn,
      PageData page,
      Uint8List? encoded,
      String? baseVersion,
      RequestGate gate,
      int dt,
      {required bool createOnly,
      required void Function(String fileName) onMoved}) {
    // compactPageJson() rounds doubles to 3 decimals — cuts the per-
    // page wire payload by ~60% with zero deserializer changes (it
    // already accepts any numeric precision via `as num`). On a
    // Tailscale link this is the biggest single win for sync speed.
    // preEncodedPages (from the save path's per-identity cache) skips
    // re-running that encode on the UI isolate — the save already
    // produced the exact same bytes for the local ZIP build.
    var bytes = encoded ?? encodePageBytes(page);
    final path = '${dir}pages/$fn';
    var base = _conditionalPagePuts ? baseVersion : null;
    // With stroke chunks, a page write folds the chunks of its base.
    final folded = StrokeOps.read
        ? strokeOps.foldedBy(notebookId, fn, baseVersion)
        : const <ChunkId>{};
    if (StrokeOps.read) {
      bytes = withFoldedOps(bytes, folded);
      if (base != null) base = splitPageVersion(base).snapshot;
    }
    final Future<String?> upload;
    if (base == null && createOnly && _conditionalPagePuts) {
      // Never synced from here: only where no page is yet, else merge first.
      final b = bytes;
      upload = gate
          .run<String?>(() => _remote.uploadFileAtomic(path, b,
              ifAbsent: true, timeoutSeconds: dt))
          .catchError((Object err, StackTrace st) {
        if (err is! RemoteStoreException || err.statusCode != 412) {
          Error.throwWithStackTrace(err, st);
        }
        onMoved(fn);
        return null;
      });
    } else if (base == null) {
      // Atomic even without a precondition: the page overwritten here
      // may be the only good copy anywhere.
      final b = bytes;
      upload = gate.run(
          () => _remote.uploadFileAtomic(path, b, timeoutSeconds: dt));
    } else {
      final b = bytes, v = base;
      upload = gate
          .run(() => _putPageIfUnchanged(path, b, v, dt))
          .catchError((Object err, StackTrace st) {
        if (err is! _PageMovedOnServer) Error.throwWithStackTrace(err, st);
        onMoved(fn);
        return null;
      });
    }
    if (!StrokeOps.read) return upload;
    return upload.then((etag) async {
      if (etag == null) return etag;
      await strokeOps.deleteChunks(notebookId, dir, fn, folded);
      strokeOps.wroteSnapshot(notebookId, fn, etag.replaceAll('"', ''), page,
          folded, bytes.length);
      return etag;
    });
  }

  /// Batched asset-size verification.
  ///
  /// Replaces N per-PUT PROPFINDs with one directory listing. On a
  /// 50-asset save (PDF re-import) this turns ~4s of serialised RTTs
  /// into ~80ms. For each verified-truncated asset we re-upload with
  /// criticalVerify (single-PROPFIND fallback) so the safety net is
  /// identical to the prior per-asset path. Listing failure (network
  /// blip on the PROPFIND) falls back to "trusting the PUT" — same
  /// semantics as the per-PUT verify did when its own PROPFIND timed
  /// out.
  ///
  /// Failure handling is split deliberately: a listDirectory hiccup is
  /// transient and we fall through (PUTs probably stuck — best effort).
  /// But a WebDavSizeMismatchException out of the retry path means we
  /// ALREADY confirmed truncation and exhausted retries — that asset's
  /// bytes on the server are corrupt and we must NOT proceed to
  /// document.json / metadata.json (committing those would advertise
  /// broken assets to every other device, exactly the May 2026
  /// incident). Rethrow so syncDelta aborts before the commit markers.
  Future<void> _verifyAssets(String dir, Map<String, int> expectedAssetSizes,
      Map<String, Uint8List> dirtyAssets, int dt) async {
    Map<String, int>? remoteSizes;
    try {
      final items = await _remote
          .listDirectory('${dir}assets/')
          .timeout(const Duration(seconds: 30));
      remoteSizes = <String, int>{};
      for (final it in items) {
        if (it.contentLength != null) {
          remoteSizes[it.name] = it.contentLength!;
        }
      }
    } catch (e) {
      // ignore: avoid_print
      print('[Sync] Batched asset listDirectory failed '
          '(${expectedAssetSizes.length} assets) — falling back to '
          'per-asset size checks: $e');
    }

    final retriesNeeded = <String>[];
    if (remoteSizes != null) {
      for (final entry in expectedAssetSizes.entries) {
        final remote = remoteSizes[entry.key];
        if (remote == null) {
          // PROPFIND didn't list it (some Nextcloud installations
          // miss freshly-PUT files in the listing for a moment).
          // Treat as "couldn't verify" → retry with single check.
          retriesNeeded.add(entry.key);
        } else if (remote != entry.value) {
          // ignore: avoid_print
          print('[Sync] Asset ${entry.key} TRUNCATED on server: '
              'sent ${entry.value}B, server has ${remote}B — retry');
          retriesNeeded.add(entry.key);
        }
      }
    } else {
      // A single listDirectory blip must NOT skip verification for the
      // WHOLE batch — that was how a truncated asset could slip through to
      // the commit markers (the May 2026 incident). Verify each asset with
      // an individual PROPFIND instead; on a per-asset error, conservatively
      // schedule a criticalVerify re-upload rather than trusting the PUT.
      final sizes = await Future.wait(
        expectedAssetSizes.keys.map((k) async {
          try {
            final sz = await _remote
                .getContentLength('${dir}assets/$k')
                .timeout(const Duration(seconds: 15));
            return MapEntry(k, sz);
          } catch (_) {
            return MapEntry(k, null);
          }
        }),
      );
      for (final e in sizes) {
        final expected = expectedAssetSizes[e.key];
        if (e.value == null || e.value != expected) {
          if (e.value != null) {
            // ignore: avoid_print
            print('[Sync] Asset ${e.key} size mismatch on server: '
                'sent ${expected}B, server has ${e.value}B — retry');
          }
          retriesNeeded.add(e.key);
        }
      }
    }

    if (retriesNeeded.isNotEmpty) {
      // Re-upload only the broken ones with criticalVerify (the
      // strict per-file PROPFIND-with-retries path). A
      // WebDavSizeMismatchException out of here means retries
      // exhausted — propagate, do NOT continue to commit markers.
      await Future.wait(retriesNeeded.map((k) {
        final bytes = dirtyAssets[k]!;
        return _remote.uploadFile('${dir}assets/$k', bytes,
            timeoutSeconds: dt, criticalVerify: true);
      }));
    }
  }

  /// The ETags of page uploads that already succeeded.
  static Future<Map<String, String>> _etagsOf(
      Map<String, Future<String?>> uploads) async {
    final out = <String, String>{};
    for (final e in uploads.entries) {
      final etag = await e.value;
      if (etag != null && etag.isNotEmpty) out[e.key] = etag.replaceAll('"', '');
    }
    return out;
  }

  /// Fetch metadata ETag + page ETags in one parallel call.
  /// Saves one full round-trip vs sequential getDeltaMetaEtag + getRemotePageEtags.
  Future<({String? metaEtag, Map<String, String> pageEtags})>
      getRemoteChangeState(String notebookId) async {
    final results = await Future.wait([
      getDeltaMetaEtag(notebookId),
      getRemotePageEtags(notebookId),
    ]);
    return (
      metaEtag: results[0] as String?,
      pageEtags: results[1] as Map<String, String>,
    );
  }

  /// Gets both ETag + Last-Modified of the remote .abelnote in one PROPFIND.
  /// Returns null on any error or if the file doesn't exist.
  Future<({String? etag, DateTime? lastModified})?> getNotebookFileInfo(
      String remotePath) async {
    final info = await _remote.getFileInfo(remotePath);
    if (info == null) return null;
    return (etag: info.version, lastModified: info.lastModified);
  }

  /// Downloads raw bytes from a remote path.
  Future<Uint8List> downloadFile(String remotePath) async {
    return _remote.downloadFile(remotePath);
  }

  /// Downloads a single page from the exploded folder.
  /// With stroke chunks on, the page at [version] (from a listing), else at
  /// what the server holds now.
  Future<PageData> downloadDeltaPage(
    String notebookId,
    String pageFileName, {
    String? version,
  }) async {
    if (StrokeOps.read) {
      final v = version ??
          (await getPageVersions(notebookId, [pageFileName]))[pageFileName];
      if (v == null) {
        throw RemoteStoreException('no such page: $pageFileName', 404);
      }
      return strokeOps.download(
          notebookId, _deltaDir(notebookId), pageFileName, v);
    }
    final data = await _remote.downloadFile(
      '${_deltaDir(notebookId)}pages/$pageFileName',
    );
    return decodePageBytesInBackground(data);
  }

  /// Downloads metadata + document from the exploded folder.
  /// Parallel download — both requests fire simultaneously.
  ///
  /// [criticalVerify] is forced on: a truncated body on either of these
  /// two files aborts the whole delta pull (the FormatException escapes
  /// every per-page handler), which strands `_lastPageEtags` and forces
  /// the same 300-page changeset to replay every cycle until the user
  /// sees their notebook frozen at 0/330. We pay the +1 RTT PROPFIND
  /// when Nextcloud serves chunked (Content-Length absent) so the body
  /// gets validated even when the cheap header check has nothing to
  /// compare against.
  /// [downloadDeltaMeta] plus the page list's server version, read first:
  /// a newer document downloaded after it only costs one extra merge.
  Future<
      ({
        NotebookMetadata metadata,
        DocumentStructure document,
        String? docVersion
      })> downloadDeltaMetaVersioned(String notebookId) async {
    String? version;
    try {
      version = await _remote
          .getVersion('${_deltaDir(notebookId)}${AppConfig.documentFile}');
    } catch (_) {}
    final r = await downloadDeltaMeta(notebookId, docVersion: version);
    return (
      metadata: r.metadata,
      document: r.document,
      docVersion: version?.replaceAll('"', ''),
    );
  }

  Future<({NotebookMetadata metadata, DocumentStructure document})>
      downloadDeltaMeta(String notebookId, {String? docVersion}) async {
    final dir = _deltaDir(notebookId);
    final seen = _docSeen[notebookId];
    if (docVersion != null &&
        seen != null &&
        _sameVersion(seen.version, docVersion)) {
      final meta = await _remote.downloadFile('${dir}metadata.json',
          criticalVerify: true);
      return (
        metadata: NotebookMetadata.fromJson(
            jsonDecode(utf8.decode(meta)) as Map<String, dynamic>),
        document: seen.doc,
      );
    }
    final results = await Future.wait([
      _remote.downloadFile('${dir}metadata.json', criticalVerify: true),
      _remote.downloadFile('${dir}document.json', criticalVerify: true),
    ]);
    _recordDocGate(notebookId, docVersion, results[1]);
    final doc = DocumentStructure.fromJson(
        jsonDecode(utf8.decode(results[1])) as Map<String, dynamic>);
    _rememberDoc(notebookId, docVersion, results[1], doc);

    return (
      metadata: NotebookMetadata.fromJson(
        jsonDecode(utf8.decode(results[0])) as Map<String, dynamic>,
      ),
      document: doc,
    );
  }

  /// Downloads an asset from the exploded folder.
  Future<Uint8List> downloadDeltaAsset(
    String notebookId,
    String assetPath,
  ) async {
    return _remote.downloadFile(
      '${_deltaDir(notebookId)}assets/$assetPath',
    );
  }

  /// Builds a .abelnote ZIP package from already-decoded parts.
  ///
  /// Used after [downloadExplodedFull] so the caller can persist the freshly
  /// downloaded notebook to local storage (otherwise re-opening would
  /// re-download the whole exploded tree — the "open from server, close,
  /// reopen, re-downloads everything" bug).
  static Future<Uint8List> buildPackageBytes({
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    Map<String, Uint8List>? assets,
    List<Map<String, dynamic>>? symbolLibraries,
  }) {
    final archive = Archive();

    final metaBytes = utf8.encode(jsonEncode(metadata.toJson()));
    archive.addFile(ArchiveFile(AppConfig.metadataFile, metaBytes.length, metaBytes));

    final docBytes = utf8.encode(jsonEncode(document.toJson()));
    archive.addFile(ArchiveFile(AppConfig.documentFile, docBytes.length, docBytes));

    for (final entry in pages.entries) {
      final bytes = encodePageBytes(entry.value);
      archive.addFile(ArchiveFile(
        '${AppConfig.pagesDir}/${entry.key}', bytes.length, bytes,
      ));
    }

    if (assets != null) {
      for (final entry in assets.entries) {
        archive.addFile(ArchiveFile(
          '${AppConfig.assetsDir}/${entry.key}',
          entry.value.length,
          entry.value,
        )..compress = !isPrecompressedAsset(entry.key));
      }
    }

    if (symbolLibraries != null && symbolLibraries.isNotEmpty) {
      final symBytes = utf8.encode(jsonEncode(symbolLibraries));
      archive.addFile(ArchiveFile('symbols.json', symBytes.length, symBytes));
    }

    return packedArchive(archive);
  }

  /// Single-pass extraction of pages + assets + symbol libraries.
  ///
  /// One `ZipDecoder().decodeBytes` walk instead of the three separate
  /// passes that calling [extractAllPages] + [extractAllAssets] +
  /// [extractSymbolLibraries] on the same buffer costs. Use whenever
  /// more than one of those is needed on the same archive.
  NotebookContents extractNotebookContents(Uint8List data) =>
      _extractContentsImpl(data);

  /// Load + parse a notebook's loose store directly from its on-disk directory
  /// [dir] (see [FileService.notebookStoreDir]), on a BACKGROUND ISOLATE,
  /// WITHOUT ever building or decoding a `.abelnote` ZIP. Returns null when the
  /// directory or its metadata/document are missing, so the caller can fall
  /// back to the legacy file / server-download recovery.
  ///
  /// Why an isolate with *synchronous* reads: reading the ~1700 small loose
  /// files with sequential `await readAsBytes` on the MAIN isolate took ~16 s
  /// on a 735-page / 228 MB notebook — not because the disk is slow (a warm
  /// `cat` of the same files is 0.1 s) but because each of the ~1700 async
  /// round-trips had to wait its turn on the open-time-congested main event
  /// loop. A dedicated isolate's event loop is idle and `readAsBytesSync`
  /// has no round-trips at all, bringing it back to ~1-2 s while never
  /// blocking the UI.
  Future<LooseStoreContents?> loadLooseStoreFromDisk(String dir) {
    return compute(_loadLooseStoreImpl, dir);
  }

  /// Metadata, document and the page files present on disk, without decoding
  /// any page or reading any asset (page residency stage 1).
  Future<LooseStoreIndex?> loadLooseStoreIndex(String dir) =>
      compute(_loadLooseStoreIndexImpl, dir);

  /// What each page file at [dir] looks like from outside: another value means
  /// it was written since. No page is read.
  Future<Map<String, String>> storePageStamps(String dir) =>
      compute(_storePageStampsImpl, dir);

  /// Decodes only [fileNames] from the loose store at [dir]. A file that is
  /// missing is left out of `pages`; one that cannot be decoded is listed in
  /// `unreadable` (the caller decides). A locked vault throws. [ink]: see
  /// [decodePageBytes].
  Future<({Map<String, PageData> pages, Set<String> unreadable})> loadStorePages(
      String dir, List<String> fileNames, {bool ink = true}) {
    if (kIsWeb) return _loadStorePagesInline(dir, fileNames, ink);
    return compute(_loadStorePagesImpl, (dir, fileNames, ink));
  }

  /// Scarica un notebook completo con tutte le pagine.
  /// Validates ZIP integrity before parsing.
  Future<({NotebookMetadata metadata, DocumentStructure document, Map<String, PageData> pages, Map<String, Uint8List> assets, List<Map<String, dynamic>> symbolLibraries})>
      downloadNotebookFull(String remotePath) async {
    final data = await _remote.downloadFile(remotePath);

    // ── Validate before any parsing ──
    validateNotebookArchive(data, context: 'downloadFull $remotePath');

    final result = _parseNotebookArchive(data);
    final pages = extractAllPages(data);
    final assets = extractAllAssets(data);
    final symbols = extractSymbolLibraries(data);
    return (
      metadata: result.metadata,
      document: result.document,
      pages: pages,
      assets: assets,
      symbolLibraries: symbols,
    );
  }

  /// Every part of a notebook package already on disk, e.g. one read for
  /// display only.
  LooseStoreContents parsePackage(Uint8List data) {
    validateNotebookArchive(data, context: 'parsePackage');
    final result = _parseNotebookArchive(data);
    return (
      metadata: result.metadata,
      document: result.document,
      pages: extractAllPages(data),
      assets: extractAllAssets(data),
      symbolLibraries: extractSymbolLibraries(data),
    );
  }

  /// Background-isolate version of [buildPackageBytes].
  ///
  /// Serialises the parameters to plain JSON-compatible types (sendable across
  /// isolate boundaries), builds the ZIP on a worker thread, and returns the
  /// raw bytes.  Use this whenever you build a .abelnote off the UI thread.
  static Future<Uint8List> buildPackageBytesIsolated({
    required NotebookMetadata metadata,
    required DocumentStructure document,
    required Map<String, PageData> pages,
    Map<String, Uint8List>? assets,
    List<Map<String, dynamic>>? symbolLibraries,
  }) {
    final params = <String, Object?>{
      'metadata': metadata.toJson(),
      'document': document.toJson(),
      'pages': pages.map((k, v) => MapEntry(k, v.toJson())),
      if (assets != null) 'assets': assets,
      if (symbolLibraries != null && symbolLibraries.isNotEmpty)
        'symbols': symbolLibraries,
    };
    return compute(_buildPackageBytesInIsolate, params);
  }

  void dispose() {}
}

/// A network operation was attempted with no server connected. Technical
/// text only: the UI maps this type to its own localized message.
class NoRemoteException implements Exception {
  @override
  String toString() => 'NoRemoteException: no server connected (local-only mode)';
}

/// Exception thrown when a .abelnote archive is detected as corrupted.
class CorruptedArchiveException implements Exception {
  final String message;
  CorruptedArchiveException(this.message);

  @override
  String toString() => 'CorruptedArchiveException: $message';
}

/// Thrown by [SyncService.syncDelta] when pages + document.json have
/// already been committed to the server but metadata.json (the commit
/// marker) failed to upload. The server is half-committed at this
/// moment: cross-device readers fast-path-skip on the unchanged
/// meta-ETag and miss the new pages. Caller MUST persist
/// [metadataBytes] and replay the metadata.json upload until it lands.
class MetadataCommitFailedException implements Exception {
  final String notebookId;
  final Uint8List metadataBytes;
  final Object cause;

  MetadataCommitFailedException({
    required this.notebookId,
    required this.metadataBytes,
    required this.cause,
  });

  @override
  String toString() =>
      'MetadataCommitFailedException(nb=$notebookId, bytes=${metadataBytes.length}, cause=$cause)';
}

/// Thrown by [SyncService.syncDelta] when another device rewrote some of
/// the pages since the version this upload started from. Those pages were
/// left alone and document.json / metadata.json were not written: merge
/// first, then push again. [uploadedEtags] are the pages that did go up.
class RemotePagesChangedException implements Exception {
  final List<String> fileNames;
  final Map<String, String> uploadedEtags;

  RemotePagesChangedException({
    required this.fileNames,
    required this.uploadedEtags,
  });

  @override
  String toString() => 'RemotePagesChangedException($fileNames)';
}

class _PageMovedOnServer implements Exception {
  const _PageMovedOnServer();
}

/// Pages + assets + symbol libraries decoded from a .abelnote archive in a
/// single pass. See [SyncService.extractNotebookContents].
typedef NotebookContents = ({
  Map<String, PageData> pages,
  Map<String, Uint8List> assets,
  List<Map<String, dynamic>> symbolLibraries,
  /// Source PDFs of imported pages (see PDF_SOURCES.md).
  List<({PdfSourceIndex index, Uint8List pdf})> pdfSources,
});

/// Open-ready notebook data parsed straight from a loose store, bypassing the
/// `.abelnote` ZIP entirely. See [SyncService.loadLooseStoreFromDisk].
typedef LooseStoreContents = ({
  NotebookMetadata metadata,
  DocumentStructure document,
  Map<String, PageData> pages,
  Map<String, Uint8List> assets,
  List<Map<String, dynamic>> symbolLibraries,
});

/// What [SyncService.loadLooseStoreIndex] reads from a loose store without
/// decoding any page: enough to lay out a notebook before pages are needed.
typedef LooseStoreIndex = ({
  NotebookMetadata metadata,
  DocumentStructure document,
  Set<String> pageFiles, // basenames found under pages/
  Set<String> assetKeys, // keys as _loadLooseStoreImpl uses them
  List<Map<String, dynamic>> symbolLibraries,
});

/// The opening page of a loose store, see [SyncService.loadLooseStoreStart].
typedef LooseStoreStart = ({
  NotebookMetadata metadata,
  DocumentStructure document,
  Map<String, PageData> pages,
  Map<String, Uint8List> assets,
  String? chapterId,
  int pageIndex,
});

Future<LooseStoreStart?> _loadLooseStoreStartImpl(
    (String, String?, int) args) async {
  final (dir, savedChapter, savedPage) = args;
  try {
    final metadata = NotebookMetadata.fromJson(jsonDecode(utf8.decode(
            File(p.join(dir, AppConfig.metadataFile)).openBytesSync()))
        as Map<String, dynamic>);
    final document = DocumentStructure.fromJson(jsonDecode(utf8.decode(
            File(p.join(dir, AppConfig.documentFile)).openBytesSync()))
        as Map<String, dynamic>);
    final pos = startPosition(
        metadata, document, savedChapter, savedPage);
    if (pos.pageIndex < 0 || pos.pageIndex >= document.pages.length) {
      return null;
    }
    final fileName = document.pages[pos.pageIndex].fileName;
    final page = (await _decodePageFilesParallel(
            [p.join(dir, AppConfig.pagesDir, fileName)]))
        .values
        .single;
    final assets = <String, Uint8List>{};
    final folder = NamedFolder(p.join(dir, AppConfig.assetsDir));
    for (final key in {
      ...page.assetReferences,
      if (page.layers.background.pdfAsset != null)
        page.layers.background.pdfAsset!,
      for (final e in page.layers.content)
        if (e is ImageElement && e.data.assetPath.isNotEmpty) e.data.assetPath,
    }) {
      final f = folder.file(key);
      if (f.existsSync()) await _readAssetAny(f, key, assets);
    }
    return (
      metadata: metadata,
      document: document,
      pages: {fileName: page},
      assets: assets,
      chapterId: pos.chapterId,
      pageIndex: pos.pageIndex,
    );
  } catch (_) {
    return null; // missing or unreadable: the full load decides what to do
  }
}

/// A damaged asset is left out, so it is fetched again like a missing one.
void _readAsset(File f, String key, Map<String, Uint8List> into) {
  try {
    into[key] = f.openBytesSync();
  } on LocalVaultDamagedException catch (_) {}
}

/// [_readAsset], async on the web: assets there may live only in IndexedDB.
Future<void> _readAssetAny(
    File f, String key, Map<String, Uint8List> into) async {
  if (!kIsWeb) return _readAsset(f, key, into);
  try {
    into[key] = await f.openBytes();
  } on LocalVaultDamagedException catch (_) {}
}

/// Isolate entry point for [SyncService.loadLooseStoreFromDisk]. Reads every
/// loose-store file SYNCHRONOUSLY (no event-loop round-trips); pages are
/// parsed across a few isolates when the device has the cores. Returns null
/// if the store or its metadata/document are missing.
Future<LooseStoreContents?> _loadLooseStoreImpl(String dir) async {
  final header = _readStoreHeader(dir);
  if (header == null) return null;

  // Pages: flat `pages/page_xxx.json`, keyed by file name (matches
  // extractAllPages' `file.name.split('/').last`).
  final pagesDir = Directory(p.join(dir, AppConfig.pagesDir));
  final pagePaths = pagesDir.existsSync()
      ? [
          for (final e in pagesDir.listSync(recursive: true))
            if (e is File && e.path.endsWith('.json')) e.path,
        ]
      : const <String>[];
  final Map<String, PageData> pages;
  try {
    pages = await _decodePageFilesParallel(pagePaths);
  } on LocalVaultLockedException {
    rethrow;
  } catch (_) {
    return null; // corrupt page → full fallback, see note above
  }

  // Assets: keyed by the sub-path after `assets/` (matches extractAllAssets),
  // normalised to forward slashes so nested keys stay stable.
  final assets = <String, Uint8List>{};
  final stored = NamedFolder(p.join(dir, AppConfig.assetsDir)).listSync();
  for (final MapEntry(key: name, value: f) in stored.entries) {
    await _readAssetAny(f, name, assets);
  }

  return (
    metadata: header.metadata,
    document: header.document,
    pages: pages,
    assets: assets,
    symbolLibraries: header.symbolLibraries,
  );
}

/// Metadata, document and symbol libraries of the loose store at [dir], read
/// with the rules shared by [SyncService.loadLooseStoreFromDisk] and
/// [SyncService.loadLooseStoreIndex]: null when the directory or its
/// metadata/document are missing; a [LocalVaultLockedException] is rethrown,
/// any other decode error (truncated/0-byte json from a crash mid-write)
/// gives null so the opener falls through to its designed recovery path
/// (legacy .abelnote → server download). Symbol libraries are tolerant: a
/// malformed file falls back to an empty library.
({
  NotebookMetadata metadata,
  DocumentStructure document,
  List<Map<String, dynamic>> symbolLibraries,
})?
    _readStoreHeader(String dir) {
  if (!Directory(dir).existsSync()) return null;

  final metaFile = File(p.join(dir, AppConfig.metadataFile));
  final docFile = File(p.join(dir, AppConfig.documentFile));
  if (!metaFile.existsSync() || !docFile.existsSync()) return null;

  final NotebookMetadata metadata;
  final DocumentStructure document;
  try {
    metadata = NotebookMetadata.fromJson(
        jsonDecode(utf8.decode(metaFile.openBytesSync()))
            as Map<String, dynamic>);
    document = DocumentStructure.fromJson(
        jsonDecode(utf8.decode(docFile.openBytesSync()))
            as Map<String, dynamic>);
  } on LocalVaultLockedException {
    rethrow; // fine, only not readable now: nothing to recover from
  } catch (_) {
    return null;
  }

  var symbols = <Map<String, dynamic>>[];
  final symFile = File(p.join(dir, 'symbols.json'));
  if (symFile.existsSync()) {
    try {
      symbols = (jsonDecode(utf8.decode(symFile.openBytesSync())) as List)
          .cast<Map<String, dynamic>>();
    } catch (_) {}
  }

  return (
    metadata: metadata,
    document: document,
    symbolLibraries: symbols,
  );
}

/// Isolate entry point for [SyncService.loadLooseStoreIndex]: same
/// metadata/document/symbols rules as [_loadLooseStoreImpl], but pages and
/// assets are only LISTED, never read or decoded.
LooseStoreIndex? _loadLooseStoreIndexImpl(String dir) {
  final header = _readStoreHeader(dir);
  if (header == null) return null;

  final pagesDir = Directory(p.join(dir, AppConfig.pagesDir));
  final pageFiles = pagesDir.existsSync()
      ? {
          for (final e in pagesDir.listSync(recursive: true))
            if (e is File && e.path.endsWith('.json')) p.basename(e.path),
        }
      : <String>{};
  final assetKeys =
      NamedFolder(p.join(dir, AppConfig.assetsDir)).listSync().keys.toSet();

  return (
    metadata: header.metadata,
    document: header.document,
    pageFiles: pageFiles,
    assetKeys: assetKeys,
    symbolLibraries: header.symbolLibraries,
  );
}

Map<String, String> _storePageStampsImpl(String dir) {
  final pages = Directory(p.join(dir, AppConfig.pagesDir));
  if (!pages.existsSync()) return const {};
  final stamps = <String, String>{};
  for (final e in pages.listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.json')) continue;
    final st = e.statSync();
    stamps[p.basename(e.path)] =
        '${st.modified.microsecondsSinceEpoch}:${st.changed.microsecondsSinceEpoch}:${st.size}';
  }
  return stamps;
}

/// Isolate entry point for [SyncService.loadStorePages] (native side).
({Map<String, PageData> pages, Set<String> unreadable}) _loadStorePagesImpl(
    (String, List<String>, bool) args) {
  final (dir, fileNames, ink) = args;
  final pages = <String, PageData>{};
  final unreadable = <String>{};
  for (final name in fileNames) {
    final r = _decodeStorePage(dir, name, ink);
    if (r.page != null) pages[name] = r.page!;
    if (r.unreadable) unreadable.add(name);
  }
  return (pages: pages, unreadable: unreadable);
}

/// Same as [_loadStorePagesImpl] but on the one web thread: yields now and
/// then so the screen keeps drawing, like [_decodePageFilesParallel].
Future<({Map<String, PageData> pages, Set<String> unreadable})>
    _loadStorePagesInline(String dir, List<String> fileNames, bool ink) async {
  final pages = <String, PageData>{};
  final unreadable = <String>{};
  final sw = Stopwatch()..start();
  for (final name in fileNames) {
    final r = await _decodeStorePageAsync(dir, name, ink);
    if (r.page != null) pages[name] = r.page!;
    if (r.unreadable) unreadable.add(name);
    if (sw.elapsedMilliseconds > 12) {
      await Future<void>.delayed(Duration.zero);
      sw.reset();
    }
  }
  return (pages: pages, unreadable: unreadable);
}

/// One page of the loose store at [dir], keyed by its file name: missing
/// file → `page: null`; name escaping the pages dir or undecodable bytes →
/// `unreadable: true`; a locked vault throws.
({PageData? page, bool unreadable}) _decodeStorePage(
    String dir, String name, bool ink) {
  if (name.contains('/') || name.contains('..')) {
    return (page: null, unreadable: true);
  }
  final f = File(p.join(dir, AppConfig.pagesDir, name));
  if (!f.existsSync()) return (page: null, unreadable: false);
  try {
    return (page: decodePageBytes(f.openBytesSync(), ink: ink), unreadable: false);
  } on LocalVaultLockedException {
    rethrow;
  } catch (_) {
    return (page: null, unreadable: true);
  }
}

/// [_decodeStorePage] with an async read (web: pages may live only in
/// IndexedDB).
Future<({PageData? page, bool unreadable})> _decodeStorePageAsync(
    String dir, String name, bool ink) async {
  if (name.contains('/') || name.contains('..')) {
    return (page: null, unreadable: true);
  }
  final f = File(p.join(dir, AppConfig.pagesDir, name));
  if (!f.existsSync()) return (page: null, unreadable: false);
  try {
    return (page: decodePageBytes(await f.openBytes(), ink: ink), unreadable: false);
  } on LocalVaultLockedException {
    rethrow;
  } catch (_) {
    return (page: null, unreadable: true);
  }
}

/// Pages keyed by file name. Native: split over up to 4 isolates (parsing
/// is most of an open). Web has one thread: yields now and then so the
/// screen keeps drawing.
Future<Map<String, PageData>> _decodePageFilesParallel(
    List<String> paths) async {
  final workers =
      kIsWeb ? 1 : (Platform.numberOfProcessors - 1).clamp(1, 4).toInt();
  if (workers == 1 || paths.length < 8) {
    if (!kIsWeb) return _decodePageFiles(paths);
    final pages = <String, PageData>{};
    final sw = Stopwatch()..start();
    for (final path in paths) {
      pages[p.basename(path)] = decodePageBytes(await File(path).openBytes());
      if (sw.elapsedMilliseconds > 12) {
        await Future<void>.delayed(Duration.zero);
        sw.reset();
      }
    }
    return pages;
  }
  // Interleaved so each share gets a mix of light and dense pages.
  final shares = [
    for (var i = 0; i < workers; i++)
      [for (var j = i; j < paths.length; j += workers) paths[j]],
  ];
  final others = [for (final s in shares.skip(1)) compute(_decodePageFiles, s)];
  try {
    final pages = _decodePageFiles(shares.first);
    for (final m in await Future.wait(others)) {
      pages.addAll(m);
    }
    return pages;
  } catch (_) {
    for (final f in others) {
      f.ignore();
    }
    rethrow;
  }
}

Map<String, PageData> _decodePageFiles(List<String> paths) => {
      for (final path in paths)
        p.basename(path): decodePageBytes(File(path).openBytesSync()),
    };

/// Shared implementation for [SyncService.extractNotebookContents] and its
/// isolate variant — top level so [compute] can take it directly.
NotebookContents _extractContentsImpl(Uint8List data) {
  final archive = decodeNotebookArchive(data);
  final pages = <String, PageData>{};
  final assets = <String, Uint8List>{};
  var symbols = <Map<String, dynamic>>[];
  final sources = <String, Uint8List>{};
  const sourcesPrefix = '$kPdfSourcesDir/';
  const pagesPrefix = '${AppConfig.pagesDir}/';
  const assetsPrefix = '${AppConfig.assetsDir}/';
  for (final file in archive.files) {
    if (!file.isFile) continue;
    final name = file.name;
    if (name.startsWith(pagesPrefix) && name.endsWith('.json')) {
      // Skip undecodable pages instead of aborting the whole extraction:
      // one truncated page.json used to brick the entire notebook. A
      // partially-opened notebook is recoverable (ghost-entry repair,
      // server pull); an unopenable one is not. If ALL pages are corrupt,
      // the opener's `pages.isEmpty` check still falls back to a full
      // server download.
      try {
        pages[name.split('/').last] =
            decodePageBytes(file.content as List<int>);
      } catch (_) {}
    } else if (name.startsWith(assetsPrefix)) {
      final assetName = name.substring(assetsPrefix.length);
      if (assetName.isNotEmpty) {
        assets[assetName] = Uint8List.fromList(file.content as List<int>);
      }
    } else if (name.startsWith(sourcesPrefix)) {
      sources[name.substring(sourcesPrefix.length)] =
          Uint8List.fromList(file.content as List<int>);
    } else if (name == 'symbols.json') {
      // Same tolerance as extractSymbolLibraries: malformed symbols must
      // not abort the open — fall back to an empty library.
      try {
        final json = jsonDecode(utf8.decode(file.content as List<int>));
        symbols = (json as List).cast<Map<String, dynamic>>();
      } catch (_) {}
    }
  }
  final pdfSources = <({PdfSourceIndex index, Uint8List pdf})>[];
  for (final MapEntry(:key, :value) in sources.entries) {
    if (!key.endsWith('.json')) continue;
    final index = PdfSourceIndex.tryParse(
        key.substring(0, key.length - '.json'.length), value);
    final pdf = sources[index?.pdf];
    if (index != null && pdf != null) pdfSources.add((index: index, pdf: pdf));
  }
  return (
    pages: pages,
    assets: assets,
    symbolLibraries: symbols,
    pdfSources: pdfSources,
  );
}

/// Top-level entry point for [SyncService.buildPackageBytesIsolated].
///
/// Accepts plain JSON-compatible types so the data can cross the isolate
/// boundary via SendPort. All Freezed models are pre-serialised by the
/// calling side and reconstructed here before building the archive.
Future<Uint8List> _buildPackageBytesInIsolate(Map<String, Object?> params) {
  final metadataJson = params['metadata'] as Map<String, dynamic>;
  final documentJson = params['document'] as Map<String, dynamic>;
  final pagesRaw    = params['pages']    as Map<String, dynamic>;
  final assetsRaw   = params['assets']   as Map<String, Uint8List>?;
  final symbolsRaw  = params['symbols']  as List<dynamic>?;

  final pages = pagesRaw.map(
    (k, v) => MapEntry(k, PageData.fromJson(v as Map<String, dynamic>)),
  );
  final symbols = symbolsRaw
      ?.map((e) => e as Map<String, dynamic>)
      .toList();

  return SyncService.buildPackageBytes(
    metadata: NotebookMetadata.fromJson(metadataJson),
    document: DocumentStructure.fromJson(documentJson),
    pages: pages,
    assets: assetsRaw,
    symbolLibraries: symbols,
  );
}
