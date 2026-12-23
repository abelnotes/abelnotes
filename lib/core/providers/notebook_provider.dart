import 'dart:async';
import 'dart:convert';
import 'package:abelnotes/core/platform/io.dart' show File;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/folder_sync_provider.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart' show e2eKeyFileName;
import 'package:abelnotes/core/providers/canvas_provider.dart'
    show CanvasNotifier, canvasProvider, encodePageBytes;
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/services/app_windows.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/features/canvas/data/pdf_sources.dart';
import 'package:abelnotes/core/services/pending_remote_deletes.dart';
import 'package:abelnotes/core/services/pending_root_uploads.dart';
import 'package:abelnotes/core/services/search_service.dart';
import 'package:abelnotes/features/search/search_indexer.dart';
import 'package:abelnotes/features/search/region_route.dart'
    show regionRouterAsset;
import 'package:abelnotes/core/services/remote_baselines.dart';
import 'package:abelnotes/core/services/sync_baselines.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/core/services/sync_thrift.dart';
import 'package:abelnotes/core/services/unpushed_guard.dart';
import 'package:abelnotes/core/sync/page_merge.dart'
    show documentStructurallyDiffers, samePageContent;
import 'package:abelnotes/features/pages_tray/application/pages_tray_provider.dart';
import 'package:abelnotes/core/e2e/encrypted_remote_store.dart'
    show E2eLockedException;
import 'package:abelnotes/core/services/remote_store.dart';
import 'package:abelnotes/core/services/server_reach.dart';

import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:uuid/uuid.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/core/vault/vault_cells.dart';
import 'package:abelnotes/shared/utils/stamp.dart';

part 'notebook_provider_parts/sync.dart';
part 'notebook_provider_parts/fetch.dart';
part 'notebook_provider_parts/sync_with_server.dart';
part 'notebook_provider_parts/download.dart';
part 'notebook_provider_parts/create.dart';
part 'notebook_provider_parts/delete.dart';
part 'notebook_provider_parts/upload.dart';

/// Full-text search across all notebooks, from the search index.
final searchServiceProvider = Provider<SearchService>(
    (ref) => SearchService(ref.watch(fileServiceProvider)));

/// Keeps the search index current; started by the library screen.
final searchIndexerProvider = Provider<SearchIndexer>((ref) {
  final indexer =
      SearchIndexer(ref.watch(fileServiceProvider), inkModel: _loadInkModel);
  ref.onDispose(indexer.dispose);
  return indexer;
});

/// The bundled handwriting model (runs on the C engine: native, or WebAssembly on the web).
Future<InkModel?> _loadInkModel() async {
  final meta =
      await rootBundle.loadString('assets/models/handwriting_text.json');
  final data = await rootBundle.load('assets/models/handwriting_text.abnn');
  final version =
      (jsonDecode(meta) as Map<String, dynamic>)['version'] as String;
  final lexicon =
      await rootBundle.loadString('assets/models/handwriting_lexicon.tsv');
  final router = await rootBundle.load(regionRouterAsset);
  return (
    bytes: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    metaJson: meta,
    version: version,
    lexicon: lexicon,
    router:
        router.buffer.asUint8List(router.offsetInBytes, router.lengthInBytes),
  );
}

/// Un notebook nella libreria (metadata + info remote).
/// Deleting a notebook this device doesn't hold needs a copy for the trash
/// first, and none could be downloaded. Nothing was deleted.
class NoCopyForTrashException implements Exception {
  @override
  String toString() =>
      'NoCopyForTrashException: notebook not on this device and not downloadable';
}

class NotebookEntry {
  final NotebookMetadata metadata;
  final String remotePath;
  final DateTime? lastSynced;
  final bool isLocal; // creato localmente, non ancora sincronizzato

  /// The user asked for this notebook to stay on this device. Different from
  /// [isLocal], which means "not uploaded yet": this one is never going.
  final bool localOnly;

  /// The mirror image of [localOnly]: the notebook lives on the remote and
  /// this device was told not to keep it. The card is a stub — title and page
  /// count only — until the user opens it, which downloads it.
  final bool notOnDevice;

  /// No server is configured at all: nothing is pending, everything is local.
  final bool serverless;

  /// Its root file was never uploaded, so other devices can't see it at all.
  /// The rest of [isLocal] are notebooks already there with edits to send.
  final bool neverUploaded;

  const NotebookEntry({
    required this.metadata,
    required this.remotePath,
    this.lastSynced,
    this.isLocal = false,
    this.localOnly = false,
    this.notOnDevice = false,
    this.serverless = false,
    this.neverUploaded = false,
  });

  NotebookEntry copyWith({
    NotebookMetadata? metadata,
    String? remotePath,
    DateTime? lastSynced,
    bool? isLocal,
    bool? localOnly,
    bool? notOnDevice,
    bool? serverless,
    bool? neverUploaded,
  }) =>
      NotebookEntry(
        metadata: metadata ?? this.metadata,
        remotePath: remotePath ?? this.remotePath,
        lastSynced: lastSynced ?? this.lastSynced,
        isLocal: isLocal ?? this.isLocal,
        localOnly: localOnly ?? this.localOnly,
        notOnDevice: notOnDevice ?? this.notOnDevice,
        serverless: serverless ?? this.serverless,
        neverUploaded: neverUploaded ?? this.neverUploaded,
      );
}

/// Provider del SyncService.
final syncServiceProvider = Provider<SyncService?>((ref) {
  // Always non-null: SyncService's pure ZIP / loose-store helpers must work
  // in local-only mode (no server). `webdav` is null then, and any genuine
  // network call throws a clear "modalità solo-locale" error. Nullable type
  // kept for source compatibility with existing `== null` guards.
  final remote = ref.watch(remoteStoreProvider);
  final fileService = ref.watch(fileServiceProvider);
  final service = SyncService(remote, fileService);
  ref.onDispose(() => service.dispose());
  return service;
});

/// Provider della lista notebook nella libreria.
final notebookListProvider = StateNotifierProvider<NotebookListNotifier,
    AsyncValue<List<NotebookEntry>>>((ref) {
  final notifier = NotebookListNotifier(ref);
  ref.read(folderSyncProvider); // starts the edit-triggered folder sync
  // Connecting, disconnecting or re-authenticating changes what every card
  // should say; the list was only rebuilt on the next refresh.
  ref.listen(remoteStoreProvider, (prev, next) {
    unawaited(notifier.onRemoteChanged(hadRemote: prev != null));
  });
  return notifier;
});

class NotebookListNotifier
    extends StateNotifier<AsyncValue<List<NotebookEntry>>> {
  // For the part files: `state` is protected outside the class body.
  AsyncValue<List<NotebookEntry>> get _st => state;
  set _st(AsyncValue<List<NotebookEntry>> v) => state = v;

  final Ref _ref;

  NotebookListNotifier(this._ref) : super(const AsyncValue.loading());

  /// True while a background sync with the server is running. The library UI
  /// watches this to distinguish "cold install, still fetching" from "really
  /// no notebooks" when the local DB is empty.
  final ValueNotifier<bool> isSyncing = ValueNotifier<bool>(false);

  /// True once the remote has refused a write for lack of space.
  ///
  /// Worth its own flag rather than a passing error: it does not fix itself
  /// by waiting, the user has to go and free space, and until they do every
  /// upload will fail the same way. The library shows it until a sync
  /// succeeds.
  final ValueNotifier<bool> storageFull = ValueNotifier<bool>(false);

  /// The last library sync failed on the network, not on the server's
  /// answer: shown so a silent offline isn't mistaken for "all synced".
  final ValueNotifier<bool> serverUnreachable = ValueNotifier<bool>(false);

  /// Notebooks another device deleted while this one still held edits: kept
  /// here as local-only, listed until the user dismisses the notice.
  final ValueNotifier<Set<String>> deletedElsewhere =
      ValueNotifier<Set<String>>(const {});

  /// Notebooks whose pending edits touch what another device changed too: the
  /// editor's merge has to run, so they wait until opened.
  final ValueNotifier<Set<String>> needsOpenToUpload =
      ValueNotifier<Set<String>>(const {});
  static const _deletedElsewhereKey = 'qs_deleted_elsewhere_v1';

  /// Deleted on this device, id to remote stem: the server losing them is
  /// our own doing, not another device's.
  final Map<String, String> _deletedHere = {};

  bool isDeletedHere(String id) => _deletedHere.containsKey(id);

  /// Deleted here and gone from the server. Dropped from [_deletedHere] by
  /// the first listing that started after: until then a listing taken
  /// before the delete could bring it back, and after it a restore from
  /// another device's trash must show up here again.
  final Set<String> _deleteSettled = {};

  Future<void> noteDeletedElsewhere(String id) async {
    if (isDeletedHere(id)) return;
    final next = {...deletedElsewhere.value, id};
    deletedElsewhere.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_deletedElsewhereKey, next.toList());
    if (mounted) await _loadFromLocalDb(_ref.read(fileServiceProvider));
  }

  /// Notebooks deleted here whose remote copy is still waiting to go.
  final ValueNotifier<int> pendingRemoteDeletes = ValueNotifier<int>(0);

  /// Progress during first sync: "downloaded/total" where 0/0 means PROPFIND
  /// is still in flight. UI shows this beside the spinner so first-install
  /// users can tell work is happening.
  final ValueNotifier<({int done, int total})> syncProgress =
      ValueNotifier<({int done, int total})>((done: 0, total: 0));

  @override
  void dispose() {
    isSyncing.dispose();
    storageFull.dispose();
    serverUnreachable.dispose();
    deletedElsewhere.dispose();
    needsOpenToUpload.dispose();
    pendingRemoteDeletes.dispose();
    syncProgress.dispose();
    super.dispose();
  }

  /// Carica la lista dei notebook dal server, con fallback locale offline.
  ///
  /// [showProgress] drives the "syncing with server" banner. The periodic
  /// background tick passes false: the user didn't ask for that sync and a
  /// banner blinking on its own every few minutes reads as a glitch.
  Future<void> refresh({bool showProgress = true}) async {
    final fileService = _ref.read(fileServiceProvider);

    // The symbol library rides along with the library refresh — which runs at
    // launch and on pull-to-refresh — instead of owning a timer of its own.
    // Costs one version check when nothing changed, and means the symbols are
    // already there by the time the user opens a notebook. Unawaited: the
    // notebook list must never wait on it.
    unawaited(_ref.read(symbolLibraryServiceProvider).reconcile());

    // ── Step 1: Show cached notebooks instantly from local DB ──
    await _loadFromLocalDb(fileService);

    // ── Step 2: Sync with server in background ──
    if (showProgress) isSyncing.value = true;
    final store = _ref.read(backendStoreProvider);
    try {
      // Known to be down: one short question instead of a pile of requests.
      if (serverUnreachable.value &&
          store is ReachableStore &&
          !await (store as ReachableStore).reachable()) {
        return;
      }
      if (!mounted) return;
      await whileReachable(store, _syncRemote(fileService));
    } on ServerUnreachableException {
      debugPrint('[Library] Server silent, sync goes on in the background');
      if (mounted) serverUnreachable.value = true;
    } finally {
      if (mounted) {
        // syncProgress is always reset, banner or not: _syncWithServer sets
        // it while downloading, and a leftover count would flash on the next
        // visible sync before its own PROPFIND lands.
        if (showProgress) isSyncing.value = false;
        syncProgress.value = (done: 0, total: 0);
      }
    }
  }

  /// `[<title>_]<uuid>.abelnote`.
  static final _rootIdRe = RegExp(
      r'([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\.abelnote$');

  final Map<String, Future<ExplodedNotebook>> _fetching = {};

  /// Files received of each notebook [fetchToDevice] is bringing down; a
  /// total of 0 until the server has listed them.
  final fetchProgress =
      ValueNotifier<Map<String, ({int done, int total})>>(const {});

  bool _prefetching = false;

  /// Until the app restarts.
  bool _prefetchStopped = false;
  static const prefetchDelay = Duration(seconds: 8);

  /// Crea un nuovo notebook vuoto. Salva localmente e tenta upload remoto.
  Future<NotebookEntry> createNotebook({
    required String title,
    String paperType = 'lined',
    int coverColor = 0xFF1565C0,
    String coverStyle = 'default',
    List<String> tags = const [],
    // Free-sketch mode: one big infinite canvas instead of A4 pages.
    // When true, `paperType` is forced to the infinite marker and the
    // single page uses [backgroundType] (blank/grid/dotted) for its
    // visible texture over a [AppConfig.scratchPageSize] square sheet.
    bool infinite = false,
    String backgroundType = 'dotted',
    String chapterTitle = 'Chapter 1',
    // Page size in points for paged notebooks; A4 when not given.
    double pageWidth = AppConfig.defaultPageWidth,
    double pageHeight = AppConfig.defaultPageHeight,
  }) async {
    final syncService = _ref.read(syncServiceProvider);
    final fileService = _ref.read(fileServiceProvider);

    const uuid = Uuid();
    final notebookId = uuid.v4();
    final now = stampNow();
    final pageId = uuid.v4();
    final chapterId = uuid.v4();

    // Infinite/scratch: the metadata paperType becomes the marker, the
    // single page is a big square, and its visible texture is `backgroundType`.
    final effectivePaperType =
        infinite ? AppConfig.infinitePaperType : paperType;
    final pageW = infinite ? AppConfig.scratchPageSize : pageWidth;
    final pageH = infinite ? AppConfig.scratchPageSize : pageHeight;
    final bgType = infinite ? backgroundType : paperType;

    final metadata = NotebookMetadata(
      id: notebookId,
      title: title,
      createdAt: now,
      modifiedAt: now,
      paperType: effectivePaperType,
      coverColor: coverColor,
      coverStyle: coverStyle,
      pageCount: 1,
      tags: tags,
      chapters: [
        Chapter(id: chapterId, title: chapterTitle, pageIds: [pageId]),
      ],
    );

    final document = DocumentStructure(
      notebookId: notebookId,
      pages: [
        PageEntry(
          pageId: pageId,
          pageNumber: 1,
          fileName: 'page_001.json',
          width: pageW,
          height: pageH,
          lastModified: now,
          chapterId: chapterId,
        ),
      ],
    );

    final pageData = PageData(
      pageId: pageId,
      pageNumber: 1,
      width: pageW,
      height: pageH,
      layers: RenderingLayers(
        background: BackgroundLayer(type: bgType),
        content: const [],
      ),
      createdAt: now,
      modifiedAt: now,
    );

    final remotePath = AppConfig.remoteNotebookPath(title, notebookId);

    // Always save locally first
    if (syncService != null) {
      final package = syncService.createNotebookPackage(
        metadata: metadata,
        document: document,
        pages: {'page_001.json': pageData},
      );
      await fileService.saveNotebookFile(notebookId, package);
      await fileService.upsertNotebookMeta(
        id: notebookId,
        title: title,
        remotePath: remotePath,
        localModifiedAt: now,
        syncStatus: 'modified',
        coverColor: coverColor,
        coverStyle: coverStyle,
        paperType: effectivePaperType,
        pageCount: 1,
        createdAt: now,
      );

      // The root is always queued; without a server nothing is attempted
      // (an upload could only fail) and the queue is worked off on connect.
      await PendingRootUploads.add(notebookId);
      if (!syncService.isOffline) {
        // Upload in the BACKGROUND — never on the path to the editor.
        //
        // This used to be awaited, so "new notebook"/"new sketch" sat on a
        // frozen library for as long as the first PUT took: ~2 s on a normal
        // connection, the full socket timeout on a flaky one, for a notebook
        // that is already safely on disk. Offline-first means the local write
        // above is the commit; the remote copy is catch-up work. The row stays
        // `modified` until the upload lands, which is what the pending-upload
        // badge is for, and a failure is just the next sync's job.
        _rootUploadsInFlight.add(notebookId);
        unawaited(() async {
          try {
            await syncService.uploadNotebook(
              remotePath: remotePath,
              metadata: metadata,
              document: document,
              pages: {'page_001.json': pageData},
            );
            await PendingRootUploads.remove(notebookId);
            await fileService.markNotebookSynced(notebookId, null);
            // Flip the card's "local only" badge off without a full refetch.
            final list = mounted ? state.valueOrNull : null;
            if (list != null) {
              state = AsyncValue.data([
                for (final e in list)
                  if (e.metadata.id == notebookId)
                    NotebookEntry(
                      metadata: e.metadata,
                      remotePath: e.remotePath,
                      lastSynced: DateTime.now(),
                      isLocal: false,
                    )
                  else
                    e,
              ]);
            }
          } catch (e) {
            debugPrint('[Library] Created notebook locally, sync deferred: $e');
            unawaited(CrashLogger.append(
                '[Root] create upload $notebookId failed: $e'));
          } finally {
            _rootUploadsInFlight.remove(notebookId);
          }
        }());
      }
    }

    final entry = NotebookEntry(
      metadata: metadata,
      remotePath: remotePath,
      lastSynced: null,
      isLocal: true,
      serverless: syncService?.isOffline ?? true,
    );

    // Aggiungi alla lista
    final current = state.valueOrNull ?? [];
    state = AsyncValue.data([entry, ...current]);

    return entry;
  }

  /// Fresh ids for a duplicate: new notebook id and new page and chapter ids,
  /// so the copy shares no id with the original anywhere.
  ({
    String newId,
    DateTime now,
    Map<String, String> pageIds,
    NotebookMetadata metadata,
    DocumentStructure document,
  }) _duplicateIds(
      NotebookMetadata source, DocumentStructure sourceDoc, String title) {
    const uuid = Uuid();
    final newId = uuid.v4();
    final now = stampNow();
    final pageIds = {for (final e in sourceDoc.pages) e.pageId: uuid.v4()};
    final chapterIds = {for (final c in source.chapters) c.id: uuid.v4()};
    final metadata = source.copyWith(
      id: newId,
      title: title,
      createdAt: now,
      modifiedAt: now,
      chapters: [
        for (final c in source.chapters)
          Chapter(
            id: chapterIds[c.id]!,
            title: c.title,
            pageIds: [for (final id in c.pageIds) pageIds[id] ?? id],
          ),
      ],
    );
    final document = sourceDoc.copyWith(
      notebookId: newId,
      pages: [
        for (final e in sourceDoc.pages)
          e.copyWith(
            pageId: pageIds[e.pageId]!,
            chapterId: chapterIds[e.chapterId] ?? e.chapterId,
          ),
      ],
    );
    return (
      newId: newId,
      now: now,
      pageIds: pageIds,
      metadata: metadata,
      document: document,
    );
  }

  /// Soft-deletes a notebook: moves it to the local trash and removes it from
  /// the remote server. Can be undone via [restoreFromTrash]. `remotePending`
  /// is true when the remote delete failed and was queued for retry.
  Future<({String? trashId, bool remotePending})> deleteNotebook(
      NotebookEntry entry) async {
    final webdav = _ref.read(remoteStoreProvider);
    final fileService = _ref.read(fileServiceProvider);
    final thumbs = _ref.read(thumbnailServiceProvider);
    final id = entry.metadata.id;
    if (await AppWindows.heldElsewhere(id)) {
      throw NotebookOpenElsewhereException();
    }

    // Not on this device: fetch it first, or the trash gets nothing while
    // the server copy (permanent on Drive) is deleted below.
    if (webdav != null && !await fileService.hasLocalCopy(id)) {
      await _fetchCopyForTrash(id, entry.remotePath);
    }

    // Card goes now: the remote delete can take seconds, and reopening the
    // notebook meanwhile reads the vanishing server as a delete elsewhere.
    _deletedHere[id] = AppConfig.notebookStem(entry.remotePath);
    state = AsyncValue.data(
      (state.valueOrNull ?? []).where((e) => e.metadata.id != id).toList(),
    );

    var remotePending = false;
    if (webdav != null) {
      try {
        await _deleteRemoteNotebook(id, entry.remotePath);
      } catch (e) {
        debugPrint('[Library] Remote delete failed, queued: $e');
        unawaited(CrashLogger.append('[Delete] $id queued: $e'));
        await PendingRemoteDeletes.add(id, entry.remotePath);
        remotePending = true;
      }
      pendingRemoteDeletes.value = (await PendingRemoteDeletes.load()).length;
    }

    // Soft-delete locally: preserve the .abelnote in the trash so it can be restored.
    final String? trashId;
    try {
      trashId = await fileService.moveNotebookToTrash(entry.metadata.id);
    } catch (_) {
      _deletedHere.remove(id);
      if (mounted) await _loadFromLocalDb(fileService);
      rethrow;
    }

    // Best-effort thumbnail cleanup.
    try {
      await thumbs.deleteThumbnail(entry.metadata.id);
    } catch (_) {}

    if (deletedElsewhere.value.contains(id)) {
      await dismissDeletedElsewhere(id);
    }
    unawaited(_ref
        .read(pagesTrayProvider.notifier)
        .onNotebookDeleted(entry.metadata.id));
    if (!remotePending && webdav != null) _deleteSettled.add(id);
    return (trashId: trashId, remotePending: remotePending);
  }

  /// Root uploads running now, keyed by notebook id. Two writers on one root
  /// race the create-time size check, which deletes a file it sees mismatch.
  final Set<String> _rootUploadsInFlight = {};

  /// Called after a successful canvas delta sync: the network demonstrably
  /// works, while the library-driven retry only runs with the library on
  /// screen.
  Future<void> uploadPendingRootFor(String id) async {
    final syncService = _ref.read(syncServiceProvider);
    if (syncService == null || syncService.isOffline) return;
    if (!(await PendingRootUploads.load()).contains(id)) return;
    await _uploadPendingRoot(syncService, _ref.read(fileServiceProvider), id);
  }

  /// Best-effort re-upload of every notebook whose local sync status is still
  /// `modified` — i.e. previous save() couldn't reach the server (offline,
  /// Tailscale drop, Nextcloud restart). Driven by the library screen: once
  /// at cold boot, again the first time a server is connected mid-session,
  /// and on its periodic background-sync tick.
  ///
  /// Uses the local .abelnote as source of truth, pushes it via the delta-sync
  /// exploded folder. Failures are logged but never throw — the notebook stays
  /// marked `modified` so the next retry picks it up again.
  Future<void> retryPendingUploads() async {
    final syncService = _ref.read(syncServiceProvider);
    final fileService = _ref.read(fileServiceProvider);
    // Local-only mode: nothing to upload, and every server probe would just
    // throw. Bail before the loop instead of throwing once per notebook.
    if (syncService == null || syncService.isOffline) return;
    if (!await AppWindows.isLeader()) return;

    await _retryPendingRemoteDeletes();
    await _uploadPendingRoots(syncService, fileService);

    final dirtyRows = await fileService.getDirtyNotebooks();
    final stillDirty = {for (final r in dirtyRows) r['id'] as String};
    needsOpenToUpload.value =
        needsOpenToUpload.value.where(stillDirty.contains).toSet();
    if (dirtyRows.isEmpty) return;
    // Rows cleared below only reach the pending-uploads banner on a reload.
    try {
      await _retryDirtyRows(syncService, fileService, dirtyRows);
    } finally {
      if (mounted) await _loadFromLocalDb(fileService);
    }
  }

  /// Store folder of [id] and the server its baseline is for.
  Future<({String dir, String? identity})> _baselineTarget(
          FileService fileService, String id) async =>
      (
        dir: fileService.notebookStoreDir(id),
        identity:
            await SyncBaselines.identityOf(_ref.read(remoteStoreProvider)),
      );

  /// "Sync this notebook again": lets the notebook sync and makes the server
  /// match it now. A copy still on the server is merged by the editor as
  /// usual; a missing one (deleted elsewhere, or never uploaded) is rebuilt
  /// whole, root file and delta folder together. Returns false when the
  /// server could not be reached or the editor has to merge: the notebook
  /// then waits as pending.
  Future<bool> resumeSync(NotebookEntry entry) async {
    final id = entry.metadata.id;
    final fileService = _ref.read(fileServiceProvider);
    // Its server copy was to go: wanted there again.
    await PendingRemoteDeletes.remove(id);
    await fileService.setNotebookLocalOnly(id, false);
    await fileService.markNotebookDirty(id);
    await dismissDeletedElsewhere(id);
    final syncService = _ref.read(syncServiceProvider);
    if (syncService == null || syncService.isOffline) return false;
    try {
      await _syncNotebookNow(syncService, fileService, id);
      return (await fileService.dirtyPagesOf(id)).isEmpty;
    } catch (e) {
      debugPrint('[Library] Resume sync of $id deferred: $e');
      return false;
    } finally {
      if (mounted) await _loadFromLocalDb(fileService);
    }
  }

}
