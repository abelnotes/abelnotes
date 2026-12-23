import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/e2e/e2e_controller.dart' show E2eMode;
import 'package:abelnotes/core/providers/canvas/asset_cache.dart';
import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/pdf_sources.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart'
    show backendStoreProvider, e2eControllerProvider;
import 'package:abelnotes/core/providers/canvas/pages_and_chapters.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart'
    show syncServiceProvider;
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/remote_store.dart'
    show RemoteStoreException;
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/core/services/sync_thrift.dart';
import 'package:abelnotes/core/services/webdav_batch.dart';
import 'package:abelnotes/core/sync/page_merge.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

part 'sync_pull_parts/delta_pull.dart';
part 'sync_pull_parts/page_download.dart';
part 'sync_pull_parts/apply_lock.dart';

/// Pulling the open notebook from the server: the cheap change probe, the
/// download of what changed and the merge of it into the editor's state.
class SyncPull {
  SyncPull(
    this._core,
    this._sync, {
    required this.isPullingFromRemote,
    required this.pullProgress,
    required PdfSources pdfSources,
    required AssetCache assets,
    required bool Function() isPreview,
    required Future<bool> Function(String id) isLocalOnly,
    required Future<int?> Function() acquireSyncLock,
    required void Function(int token) releaseSyncLock,
    required Future<void> Function(String id) persistLastPageEtags,
    required Future<void> Function(String id) persistRemoteMetaEtag,
    required Future<void> Function(NotebookMetadata, DocumentStructure,
            Map<String, PageData>, Map<String, Uint8List>)
        savePulledChangesLocally,
    required void Function() onRemoteReachable,
    required Future<bool> Function(SyncService sync) remoteNotebookGone,
    required Future<void> Function() onRemoteNotebookGone,
    required void Function(bool reachable) reportReachable,
    required void Function() recomputeSyncStatus,
    required Future<void> Function() save,
    required void Function() acceptRemoteChanges,
    required int Function(String fileName) filenameNum,
    required Map<String, String> Function(NotebookMetadata) chapterByPageId,
    required bool Function() pageResidency,
    required Future<bool> Function(String fileName, PageData page)
        storePulledPage,
    required Future<void> Function(String fileName) removePulledPage,
  })  : _pdfSources = pdfSources,
        _assets = assets,
        _isPreview = isPreview,
        _isLocalOnly = isLocalOnly,
        _acquireSyncLock = acquireSyncLock,
        _releaseSyncLock = releaseSyncLock,
        _persistLastPageEtags = persistLastPageEtags,
        _persistRemoteMetaEtag = persistRemoteMetaEtag,
        _savePulledChangesLocally = savePulledChangesLocally,
        _onRemoteReachable = onRemoteReachable,
        _remoteNotebookGone = remoteNotebookGone,
        _onRemoteNotebookGone = onRemoteNotebookGone,
        _reportReachable = reportReachable,
        _recomputeSyncStatus = recomputeSyncStatus,
        _save = save,
        _acceptRemoteChanges = acceptRemoteChanges,
        _filenameNum = filenameNum,
        _chapterByPageId = chapterByPageId,
        _pageResidency = pageResidency,
        _storePulledPage = storePulledPage,
        _removePulledPage = removePulledPage;

  final CanvasCore _core;
  final SyncSession _sync;

  /// The editor state; a pull that finds the notifier gone stops here.
  CanvasState? get _state {
    if (_core.isDisposed) throw const _PullAborted();
    return _core.state;
  }

  set _state(CanvasState? value) => _core.state = value;

  final PdfSources _pdfSources;
  final AssetCache _assets;
  final bool Function() _isPreview;
  final Future<bool> Function(String id) _isLocalOnly;
  final Future<int?> Function() _acquireSyncLock;
  final void Function(int token) _releaseSyncLock;
  final Future<void> Function(String id) _persistLastPageEtags;
  final Future<void> Function(String id) _persistRemoteMetaEtag;
  final Future<void> Function(NotebookMetadata, DocumentStructure,
      Map<String, PageData>, Map<String, Uint8List>) _savePulledChangesLocally;
  final void Function() _onRemoteReachable;
  final Future<bool> Function(SyncService sync) _remoteNotebookGone;
  final Future<void> Function() _onRemoteNotebookGone;
  final void Function(bool reachable) _reportReachable;
  final void Function() _recomputeSyncStatus;
  final Future<void> Function() _save;
  final void Function() _acceptRemoteChanges;
  final int Function(String fileName) _filenameNum;
  final Map<String, String> Function(NotebookMetadata) _chapterByPageId;

  /// Page residency (README): read live so a test that flips the flag
  /// between pulls is seen. Off => the pull behaves exactly as before.
  final bool Function() _pageResidency;

  /// Writes a pulled page straight to the local store (page residency):
  /// the page is not resident, so it must not enter memory. False when the
  /// write did not land — the pull then treats the page as failed and keeps
  /// its old ETag, so the next pull retries.
  final Future<bool> Function(String fileName, PageData page) _storePulledPage;

  /// Removes a store page the server deleted while it was kept on disk
  /// (page residency): store copy and caches go, like the resident path.
  final Future<void> Function(String fileName) _removePulledPage;

  /// True while a background pull is downloading for the open notebook.
  final ValueNotifier<bool> isPullingFromRemote;

  /// Progress of the current pull: (done, total); total 0 is indeterminate.
  final ValueNotifier<({int done, int total})> pullProgress;

  static const int _ghostPruneThreshold = 3;
  static const int _maxInconsistentPulls = 6;
  static const Duration _inconsistentWindow = Duration(seconds: 60);
  static const int idlePullThreshold = 3;
  static const Duration _idlePullMaxInterval = Duration(seconds: 30);
  static const int deepIdleThreshold = 30;
  static const Duration _deepIdleMaxInterval = Duration(seconds: 60);
  static const Duration _deepIdleThriftyInterval = Duration(minutes: 5);
  static const int propfindSafetyNetEvery = 8;
  static const Duration _propfindSafetyNetMaxAge = Duration(minutes: 5);

  /// Past this the pages are listed even if the folder looks untouched: a
  /// server that forgets to move its version may delay a change, not hide it.
  static const Duration _folderVersionMaxAge = Duration(minutes: 30);

  /// How long a listing stands before the tick count may ask for another:
  /// writing keeps the polls at 2 s, and a listing grows with the pages
  /// (~0.5 KB each). 100 pages wait 20 s, 1500 the full five minutes.
  static Duration safetyNetMinAge(int pages) {
    final d = Duration(milliseconds: 200 * pages);
    return d < _propfindSafetyNetMaxAge ? d : _propfindSafetyNetMaxAge;
  }

  static const Duration _absentAssetRetry = Duration(minutes: 10);
  static const int _failedPullsBackoff = 3;
  static const int failedPullsShown = 5;
  static const Duration _failedPullMaxInterval = Duration(minutes: 5);

  /// Pages one pull takes in the browser; the rest wait for the next pull.
  /// Null means no batching (native builds pull everything at once).
  @visibleForTesting
  static int? batchSize = kIsWeb ? 12 : null;

  /// Checks if the remote metadata.json ETag has changed, then pulls
  /// only the pages that differ. Falls back to checking the .abelnote ZIP
  /// for devices that don't use delta sync. Merges into the live canvas.
  ///
  /// Now mutex-protected: waits for any in-flight save() to finish first,
  /// and if local pages are dirty, creates per-page conflicts instead of
  /// silently overwriting.
  Future<void> pullRemoteChanges() async {
    if (_isPreview()) return;
    if (_sync.isPulling || _state == null || _core.bulkOperationInProgress)
      return;
    // Don't pull while user is resolving conflicts or reviewing pending
    // remote changes — avoids overwriting with a fresh pull.
    if (_state!.pendingConflicts.isNotEmpty) {
      _endBatches();
      return;
    }
    if (_state!.pendingRemoteChanges != null) {
      _endBatches();
      return;
    }
    _sync.isPulling = true;
    _sync.pullHadFailures = false;
    _sync.pullDeferred = false;
    // NOTE: isPullingFromRemote is NOT flipped here. The pill should only
    // appear when we're actually *downloading* new remote content — not
    // during every 4-second PROPFIND poll, which is silent and quick.
    // We set it true below only if the metadata ETag indicates real
    // changes to fetch.

    try {
      final target = await _probeRemote();
      if (target == null) {
        // The probe stopped (locked library, offline, nothing to fetch):
        // a batch sequence left over from a previous tick is over.
        if (_sync.pullDeferred) _endBatches();
        return;
      }
      await _pullUnderLock(target.sync, target.notebookId);
    } on _PullAborted {
      // The notifier is gone: nothing left to report or reset.
    } catch (e) {
      print('[Canvas] Pull failed: $e');
    } finally {
      _sync.isPulling = false;
      // The pill stays lit between the batches of one big pull: only
      // clear it once nothing is deferred anymore.
      if (!_core.isDisposed && !_sync.pullDeferred) {
        isPullingFromRemote.value = false;
      }
    }
  }

  /// Stage 1: the cheap probe, without the lock: has the server changed, and
  /// is there anything to fetch. Null when there is nothing to pull.
  Future<({SyncService sync, String notebookId})?> _probeRemote() async {
    // ── Fast path: cheap HEAD on metadata.json only — NO LOCK ──
    //
    // The common case on every 4-second poll (and most notebook opens)
    // is "nothing changed". Running the HEAD inside `_sync.lock` blocked
    // any concurrent save() for 100-200ms on every idle poll; with the
    // HEAD outside the lock, idle polling has zero contention with user
    // saves. Only the slow path (getRemoteChangeState + page downloads)
    // needs the lock, and save() doesn't touch `_sync.remoteMetaEtag`, so
    // reading it without the lock is safe.
    // Encryption turned on or off elsewhere switches the store (throttled).
    if (_core.ref.read(backendStoreProvider) != null) {
      await _core.ref.read(e2eControllerProvider).recheck();
      _alive();
      if (_state == null) return null;
      // A locked (or still checking) library cannot pull anything: the
      // library shows its own unlock notice — the server is fine.
      final mode = _core.ref.read(e2eControllerProvider).value.mode;
      if (mode == E2eMode.locked || mode == E2eMode.checking) {
        // An earlier tick may have flagged the server unreachable right
        // before the lock landed: retract the flag.
        if (_sync.pullUnreachable) {
          _sync.pullUnreachable = false;
          _reportReachable(true);
          _recomputeSyncStatus();
        }
        return null;
      }
    }
    final syncService = _core.ref.read(syncServiceProvider);
    // syncServiceProvider always returns a non-null instance now (see its
    // doc comment) — local-only mode is signaled by isOffline, not null.
    if (syncService == null || syncService.isOffline) return null;
    final pullNotebookId = _state!.metadata.id;
    // Nothing to pull for a notebook that was never meant to leave.
    if (await _isLocalOnly(pullNotebookId)) return null;
    // A diff against a baseline still loading would fetch every page.
    await _sync.baselineLoad;
    _alive();
    // closeNotebook may have nulled state (or switched notebooks) during the await.
    if (_state == null || _state!.metadata.id != pullNotebookId) return null;
    final s0 = _state!;
    unawaited(CrashLogger.append(
      '[Pull] start nb=${pullNotebookId.substring(0, 8)} '
      'state.pages=${s0.pages.length}/doc=${s0.document.pages.length} '
      'cachedMetaEtag=${_sync.remoteMetaEtag ?? "null"} '
      'lastPageEtags=${_sync.lastPageEtags.length}',
    ));
    // ── Cheap idle path: meta-ETag HEAD only ──
    //
    // Fetching meta-ETag AND a full pages/ PROPFIND every 2 s burnt a
    // whole CPU core idle on a 215-page notebook (XML payload ~50 KB +
    // parse + Map diff). Almost every poll is a noop, so we now do
    // ONLY the meta-ETag HEAD (a few-byte response) on most ticks and
    // fall through to the full PROPFIND only when meta-ETag actually
    // moved, or every [_propfindSafetyNetEvery] cycles as a safety
    // net catching the rare ordered-commit race (another device wrote
    // pages + document.json but crashed before committing
    // metadata.json — meta-ETag unchanged but pages/ folder has new
    // files invisible from a HEAD).
    String? fastMetaEtag;
    var fullStateFetched = false;
    ({String? metaEtag, Map<String, String> pageEtags})? remoteState;
    // Safety-net: by tick count OR by wall-clock age (whichever fires
    // first). Pre-fix, deep-idle stretched the cap to 5 min per tick,
    // and the tick-only safety-net `>= 8` could push a full PROPFIND
    // out to ~40 min. The wall-clock anchor caps the worst case at
    // [_propfindSafetyNetMaxAge].
    final now = DateTime.now();
    final listingAge = now.difference(_sync.lastFullPropfindAt);
    final mustDoSafetyNet = _sync.forceFullListing ||
        (++_sync.pagePropfindCounter >= propfindSafetyNetEvery &&
            listingAge >= safetyNetMinAge(_state!.document.pages.length)) ||
        listingAge >= _propfindSafetyNetMaxAge;
    try {
      fastMetaEtag = await syncService.getDeltaMetaEtag(pullNotebookId);
    } catch (e) {
      unawaited(CrashLogger.append('[Pull] meta-HEAD failed: $e'));
      return null;
    }
    _alive();
    // getDeltaMetaEtag folds errors into null; null for a notebook we
    // already know is on the server means the server isn't answering.
    if (fastMetaEtag != null) {
      _onRemoteReachable();
    } else if (_sync.remoteMetaEtag != null && !_sync.pullUnreachable) {
      if (await _remoteNotebookGone(syncService)) {
        await _onRemoteNotebookGone();
        return null;
      }
      _alive();
      _sync.pullUnreachable = true;
      _reportReachable(false);
      _recomputeSyncStatus();
    }
    // Delta folder never seen from here (the first save creates it): the
    // full fetch below would only repeat the same 404s. The safety net looks.
    if (fastMetaEtag == null &&
        _sync.remoteMetaEtag == null &&
        _sync.lastPageEtags.isEmpty &&
        !mustDoSafetyNet) {
      _sync.idlePullCount++;
      return null;
    }
    final metaMoved = fastMetaEtag != null &&
        (_sync.remoteMetaEtag == null || fastMetaEtag != _sync.remoteMetaEtag);
    if (fastMetaEtag != null) {
      unawaited(_pdfSources.syncQuietly(syncService, pullNotebookId,
          upToDate: !metaMoved && _sync.remoteMetaEtag != null));
    }
    // The page list moved: the locked pull lists everything itself, a first
    // listing here only doubled the biggest request of the pull.
    if (metaMoved) {
      _sync.pagePropfindCounter = 0;
      _sync.lastFullPropfindAt = now;
      _sync.forceFullListing = false;
      return (sync: syncService, notebookId: pullNotebookId);
    }
    // Read before the listing: a write landing in between only costs one
    // more listing.
    String? folderVersion;
    var listAll = mustDoSafetyNet || _sync.remoteMetaEtag == null;
    if (listAll && _sync.remoteMetaEtag != null) {
      folderVersion = await syncService.deltaFolderVersion(pullNotebookId);
      _alive();
      if (folderVersion != null &&
          folderVersion == _sync.listedFolderVersion &&
          now.difference(_sync.folderListedAt) < _folderVersionMaxAge &&
          !_sync.forceFullListing) {
        listAll = false;
        _sync.pagePropfindCounter = 0;
        _sync.lastFullPropfindAt = now;
      }
    }
    if (listAll) {
      try {
        remoteState = await syncService.getRemoteChangeState(pullNotebookId);
      } on RemoteStoreException catch (e) {
        // WebDAV and Drive alike
        if (e.statusCode == 404) {
          if (await _remoteNotebookGone(syncService)) {
            await _onRemoteNotebookGone();
            return null;
          }
          // Remote .sync/<id>/ doesn't exist yet — a freshly created
          // notebook that has never been pushed. Nothing to pull; the
          // first save() will create the folder. Count as an idle tick
          // so adaptive backoff engages instead of re-hitting the 404
          // at full cadence (which also spammed "Pull failed" forever).
          _alive();
          _sync.idlePullCount++;
          // The listing ran and answered: the safety net is satisfied too,
          // or it would rerun this same 404 fetch on every tick.
          _sync.pagePropfindCounter = 0;
          _sync.lastFullPropfindAt = now;
          _sync.forceFullListing = false;
          unawaited(CrashLogger.append(
            '[Pull] skip: remote delta folder missing (404) — '
            'notebook not pushed yet',
          ));
          return null;
        }
        rethrow;
      }
      _alive();
      _sync.forceFullListing = false;
      fastMetaEtag = remoteState.metaEtag;
      fullStateFetched = true;
      _sync.pagePropfindCounter = 0;
      _sync.lastFullPropfindAt = now;
    }
    if (_state == null || _state!.metadata.id != pullNotebookId) {
      print('[Canvas] Pull aborted — notebook switched during HEAD '
          '(expected $pullNotebookId, got ${_state?.metadata.id})');
      unawaited(CrashLogger.append('[Pull] abort: nb switched during HEAD'));
      return null;
    }
    // Detect server-side metadata/pages inconsistency. Three cases:
    //   1. pages/ folder has MORE files than our local document (another
    //      device added pages + page files but failed to commit metadata)
    //   2. pages/ contains fileNames we've never seen locally (same as
    //      #1 but count might match due to concurrent add+remove)
    //   3. An EXISTING page's ETag has moved but our cache still has the
    //      old one (another device saved a stroke and rewrote that page,
    //      but crashed before writing metadata.json) — THIS is the case
    //      the previous detector missed, causing iPad edits to existing
    //      pages to be invisible on PC forever when the iPad's save hit
    //      the ordered-commit race.
    // Skipped on the cheap path (no full PROPFIND) since meta-ETag is
    // matching our cache → the safety-net cycle every
    // [_propfindSafetyNetEvery] ticks will catch any rare divergence.
    final int remotePageCount = fullStateFetched
        ? remoteState!.pageEtags.length
        : _sync.lastPageEtags.length;
    final serverInconsistent = fullStateFetched &&
        (remoteState!.pageEtags.length > s0.document.pages.length ||
            (_sync.lastPageEtags.isNotEmpty &&
                remoteState.pageEtags.keys
                    .any((k) => !_sync.lastPageEtags.containsKey(k))) ||
            (_sync.lastPageEtags.isNotEmpty &&
                remoteState.pageEtags.entries.any((e) =>
                    _sync.lastPageEtags[e.key] != null &&
                    _sync.lastPageEtags[e.key] != e.value)));
    if (fastMetaEtag != null &&
        _sync.remoteMetaEtag != null &&
        fastMetaEtag == _sync.remoteMetaEtag &&
        !serverInconsistent) {
      if (fullStateFetched) {
        _sync.listedFolderVersion = folderVersion;
        _sync.folderListedAt = now;
      }
      // Server unchanged since last known etag AND no sign of a half-
      // committed upload from another device. Safe to skip the pull if
      // local state is also self-consistent. If `document.pages > pages`,
      // a previous partial pull left us with missing data and we need
      // to fetch regardless of what the server says.
      // Page residency: a page kept on disk counts as local data; the
      // length check alone would force the slow path forever. Flag off
      // (_pagesOnDisk empty) it degrades to the exact old comparison.
      final selfConsistent = _core.pagesOnDisk.isEmpty
          ? s0.pages.length >= s0.document.pages.length
          : s0.document.pages.every((e) => _core.hasPage(e.fileName));
      if (selfConsistent) {
        // ── Ghost-page detection (P1) ──
        //
        // The pull is about to skip because state is "self-consistent"
        // (pages == doc) and meta ETag is unchanged. But if the document
        // references pages whose ETag the server has NEVER acknowledged
        // (count(_sync.lastPageEtags) < count(document.pages)), those pages
        // exist locally without ever having been uploaded — typically
        // because a previous save() failed mid-upload and reopen rebuilt
        // _sync.lastSyncedPages from the local zip, hiding the ghost pages
        // from future dirty-page detection. Result: every subsequent
        // pull skips here, every save() considers the ghost pages
        // already-synced, and the notebook is permanently wedged with
        // local pages > remote pages.
        //
        // Repair: rebuild _sync.lastSyncedPages without those ghost entries
        // (so the next save() detects them as "new pages" via the
        // !_sync.lastSyncedPages.containsKey(key) branch in _saveInner) and
        // mark the notebook dirty so the next save cycle actually fires.
        if (_sync.lastPageEtags.isNotEmpty &&
            _sync.lastPageEtags.length < s0.document.pages.length) {
          final ghostFns = s0.document.pages
              .map((p) => p.fileName)
              .where((fn) => !_sync.lastPageEtags.containsKey(fn))
              .toList();
          if (ghostFns.isNotEmpty) {
            for (final fn in ghostFns) {
              _sync.lastSyncedPages.remove(fn);
              // Not in memory: the save reads it from the store.
              if (_core.pagesOnDisk.contains(fn)) _sync.neverSentPages.add(fn);
            }
            _sync.idlePullCount = 0;
            if (_state != null && _state!.metadata.id == pullNotebookId) {
              _state = _state!.copyWith(isDirty: true);
            }
            unawaited(CrashLogger.append(
              '[Pull] ghost pages detected: ${ghostFns.length} doc entries '
              'without server ETag (sample: '
              '${ghostFns.take(3).join(",")}'
              '${ghostFns.length > 3 ? "..." : ""}) — '
              'marked dirty so next save() uploads them',
            ));
            return null;
          }
        }
        unawaited(CrashLogger.append(
          '[Pull] skip: meta ETag unchanged (fast=$fastMetaEtag) '
          'and state is consistent (pages=${s0.pages.length}=doc=${s0.document.pages.length}, '
          'remote pages=$remotePageCount, fullPropfind=$fullStateFetched)',
        ));
        _sync.idlePullCount++;
        return null;
      }
      unawaited(CrashLogger.append(
        '[Pull] force slow-path despite matching ETag: state inconsistent '
        '(pages=${s0.pages.length} < doc=${s0.document.pages.length}) — '
        're-fetching to hydrate missing pages',
      ));
    } else if (serverInconsistent) {
      unawaited(CrashLogger.append(
        _sync.batchTotal > 0
            ? '[Pull] next batch: ${_sync.batchTotal - _sync.batchDone} pages left'
            : '[Pull] SERVER inconsistency detected: metaEtag unchanged but '
                'pages/ folder has $remotePageCount files vs '
                'local document.pages=${s0.document.pages.length}. '
                'Forcing slow path to hydrate orphan pages (broken commit from '
                'another device).',
      ));
    }
    unawaited(CrashLogger.append(
      '[Pull] proceed: fastEtag=${fastMetaEtag ?? "null"} '
      'cached=${_sync.remoteMetaEtag ?? "null"} → acquire lock + full fetch',
    ));
    return (sync: syncService, notebookId: pullNotebookId);
  }

  /// Stage 1: which pages to fetch, which the server dropped. Null when the
  /// listing looks like a transient failure, not a real mass delete.
  ({
    List<String> pagesToPull,
    List<String> preKnownCorrupt,
    Set<String> deletedRemotelyByEtag
  })? _planPull(CanvasState s, Map<String, String> remotePageEtags) {
    // Find pages whose WebDAV ETag changed since last pull, OR that exist
    // on the server but are missing from the local state.
    //
    // The second condition handles stale local caches: _initPageEtags may
    // have pre-populated _sync.lastPageEtags from the server, so a stale local
    // notebook (e.g. opened with 1 page when server has 100) would have
    // matching ETags for all 100 pages and download nothing. Checking
    // s.pages directly ensures every page the server has is materialised
    // locally, regardless of whether the ETag cache looks up-to-date.
    final pagesToPull = <String>[];
    final preKnownCorrupt = <String>[];
    for (final entry in remotePageEtags.entries) {
      final etagChanged = _sync.lastPageEtags[entry.key] != entry.value;
      // On disk counts too: an evicted page is not missing, not downloaded.
      final missingLocally = !_core.hasPage(entry.key);
      if (etagChanged || missingLocally) {
        // Dedup: if we've already confirmed the server bytes for this exact
        // ETag are corrupt, re-issuing the GET will hit the same bad bytes.
        // Skip the network round-trip and let the heal path handle it
        // directly — the upcoming save() will replace the corrupt server
        // file and produce a fresh ETag, at which point this skip no
        // longer matches and the next pull will re-fetch normally.
        if (_sync.knownCorruptEtags[entry.key] == entry.value) {
          // No copy here to heal it with: nothing to do until it changes.
          // Page residency: hasPage counts a store copy (healable, the save
          // loads it); flag off same result as before.
          if (_core.hasPage(entry.key)) preKnownCorrupt.add(entry.key);
          continue;
        }
        pagesToPull.add(entry.key);
      }
    }

    // ── Mass-delete sanity check ──
    //
    // If the server's pages/ listing came back with DRASTICALLY FEWER
    // entries than what we have cached, this is almost certainly a
    // network/PROPFIND issue (partial response, proxy error, server
    // glitch) rather than a user genuinely deleting every page at once.
    // A previous version interpreted the 0-count case as 'all 183 pages
    // deleted' and auto-removed them from local state (then filled the
    // gaps with blank placeholders on the next pull), wiping hours of
    // work. Bail out of the pull completely when this pattern matches.
    //
    // Heuristic: server returned 0 AND we had >=5 cached, OR server
    // returned <50% of what we had cached AND cached was >=20. Either
    // case is implausible as a genuine operation and more plausible
    // as a networking glitch.
    if (_sync.lastPageEtags.isNotEmpty) {
      final cachedCount = _sync.lastPageEtags.length;
      final remoteCount = remotePageEtags.length;
      final suspicious = (remoteCount == 0 && cachedCount >= 5) ||
          (cachedCount >= 20 && remoteCount < cachedCount ~/ 2);
      if (suspicious) {
        print('[Canvas] Pull: ABORTING — server listing returned $remoteCount '
            'pages vs $cachedCount cached; refusing to treat as mass-delete '
            '(likely a transient PROPFIND failure). Next pull will retry.');
        unawaited(CrashLogger.append(
          '[Pull] abort: mass-delete-protection '
          '(remote=$remoteCount, cached=$cachedCount)',
        ));
        _sync.pullHadFailures = true; // force retry next cycle
        return null;
      }
    }

    // Detect pages that were deleted remotely (in our ETag cache but gone
    // from the remote pages/ folder listing).
    final deletedRemotelyByEtag = _sync.lastPageEtags.keys
        .where((k) => !remotePageEtags.containsKey(k))
        .toSet();

    // ── Structure-based deletion detection ──
    // ETag-based deletion detection (_sync.lastPageEtags diff above) already
    // catches remote deletions when we had an ETag for the page; the loop
    // below is the backstop for the "cache was fetched AFTER the delete"
    // path.
    //
    // IMPORTANT: we gate on `_sync.lastPageEtags.containsKey(fn)`, NOT
    // `_sync.lastSyncedPages`. `_sync.lastSyncedPages` is re-populated from the
    // local .abelnote on every open — which means it also contains pages
    // the user added offline and that have NEVER been uploaded. Using
    // that signal would classify brand-new local pages as "deleted
    // remotely" and silently drop them the first time the canvas pulls
    // ("ho aggiunto pagina 2 offline, chiuso e riaperto, è sparita").
    //
    // `_sync.lastPageEtags` only contains pages the server has acknowledged,
    // so it cleanly distinguishes "was on server, now gone" (true remote
    // delete) from "never been on server, still pending upload" (local-
    // only page to preserve and upload on the next save).
    for (final pageEntry in s.document.pages) {
      final fn = pageEntry.fileName;
      if (remotePageEtags.containsKey(fn)) continue; // still exists on remote
      if (deletedRemotelyByEtag.contains(fn)) continue; // already detected
      // Page residency: hasPage counts pages kept on disk; flag off the
      // disk set is empty, same result as before.
      if (!_core.hasPage(fn)) continue; // no local data (nothing to delete)
      if (_sync.lastPageEtags.containsKey(fn)) {
        deletedRemotelyByEtag.add(fn);
      } else {
        print('[Canvas] Pull: page $fn exists locally but not on server — '
            'treating as pending upload (never synced), NOT a remote delete');
      }
    }
    return (
      pagesToPull: pagesToPull,
      preKnownCorrupt: preKnownCorrupt,
      deletedRemotelyByEtag: deletedRemotelyByEtag
    );
  }

  /// Stage 6a: which pulled pages merge silently and which clash with local edits.
  ({
    List<PageConflict> conflicts,
    Set<String> safePages,
    Set<String> autoMergeable
  }) _classifyPageChanges(_PullRun run, List<PageConflict> deletionConflicts) {
    final s = run.s;
    final pagesToPull = run.pagesToPull;
    final updatedPages = run.updatedPages;
    final remoteMeta = run.remoteMeta;
    // ── Detect conflicts: pages changed both locally AND remotely ──
    final conflicts = <PageConflict>[...deletionConflicts];
    final safePages = <String>{}; // non-conflicting remote pages
    // fileNames where both sides edited but the edits look disjoint
    // (element-level) → auto-merge at apply time instead of prompting.
    final autoMergeable = <String>{};
    for (final fileName in pagesToPull) {
      final remotePage = updatedPages[fileName];
      final localPage = s.pages[fileName];
      if (remotePage == null) continue;

      // Skip pages where local and remote have identical content —
      // no conflict and no change to report.
      // Compare without modifiedAt: a re-upload of identical content sets a
      // new modifiedAt timestamp, but that is NOT a real conflict.
      if (localPage != null &&
          localPage.copyWith(modifiedAt: null) ==
              remotePage.copyWith(modifiedAt: null)) {
        continue;
      }

      // Conflict: local page was edited since last sync AND remote ALSO
      // diverged from that same baseline. Classic 3-way merge: if only one
      // side moved, it's not a conflict.
      //
      // The remoteEdited check matters on flaky networks: when a save's
      // upload reaches the server but the response packet is dropped, the
      // iPad thinks the save failed and leaves lastSynced at the old
      // baseline. Subsequent local edits then look "edited locally", and
      // the next pull sees the server's new ETag (matching what the iPad
      // just uploaded) and pulls it back — without remoteEdited the user
      // gets a false conflict prompt for their own pending work.
      // Compare without modifiedAt so a sync-induced timestamp change on
      // otherwise-identical content doesn't register as edited.
      final remoteNorm = remotePage.copyWith(modifiedAt: null);
      // Our failed upload landed after all: its bytes are the real baseline.
      final echo = _sync.isOwnEcho(fileName, remotePage);
      if (echo) print('[Canvas] Pull: $fileName is our own lost-reply upload');
      final lastSynced = echo ? remotePage : _sync.lastSyncedPages[fileName];
      final lastSyncedNorm = lastSynced?.copyWith(modifiedAt: null);
      final locallyEdited = localPage != null &&
          lastSynced != null &&
          localPage.copyWith(modifiedAt: null) != lastSyncedNorm;
      final remoteEdited = lastSynced != null && remoteNorm != lastSyncedNorm;
      if (locallyEdited && remoteEdited) {
        // Before prompting, try an element-level 3-way merge: if the two
        // sides touched DIFFERENT strokes/images/shapes/text, we can fold
        // them together silently — no dialog, which keeps the experience
        // smooth (most "same page" edits on different devices are actually
        // disjoint). Only a genuine same-element clash surfaces a prompt.
        // acceptRemoteChanges re-runs this with the LIVE local page; here
        // we only DECIDE (against the snapshot) whether a prompt is needed.
        // lastSynced and localPage are both non-null here (locallyEdited
        // implies it), so Dart has already promoted them.
        final autoMerged = mergePageElements(
            base: lastSynced, local: localPage, remote: remotePage);
        if (autoMerged != null) {
          autoMergeable.add(fileName);
          safePages.add(fileName);
          print('[Canvas] Auto-mergeable (disjoint element edits): $fileName');
        } else {
          final pageIndex = remoteMeta.document.pages
              .indexWhere((e) => e.fileName == fileName);
          final pageEntry =
              pageIndex >= 0 ? remoteMeta.document.pages[pageIndex] : null;
          final chapterName =
              chapterNameForPage(pageEntry, remoteMeta.metadata);
          conflicts.add(PageConflict(
            fileName: fileName,
            pageNumber: remotePage.pageNumber,
            chapterName: chapterName,
            localPage: localPage,
            remotePage: remotePage,
            localImageCache: Map.of(_state!.imageCache),
            remoteImageCache: Map.of(_state!.imageCache),
          ));
          print('[Canvas] CONFLICT on $fileName — local + remote edits '
              'touch the same element(s)');
        }
      } else if (locallyEdited && !remoteEdited) {
        // Local has unsynced edits but remote is unchanged from baseline:
        // the server's "new" ETag is just our own pending upload echoing
        // back (or a touched mtime on identical bytes). Keep local content
        // by reverting the merge map; the next save will push local up.
        // Without this, the safePages branch would overwrite the user's
        // in-progress strokes with the older remote bytes — exactly the
        // data-loss bug behind the false-conflict UX on flaky links.
        //
        // `localPage != null` is already implied by `locallyEdited`.
        updatedPages[fileName] = localPage;
        print('[Canvas] Pull: $fileName changed remotely but matches '
            'baseline; preserving local edits');
      } else {
        safePages.add(fileName);
      }
    }

    return (
      conflicts: conflicts,
      safePages: safePages,
      autoMergeable: autoMergeable
    );
  }

  /// Stage 6b: the per-page change list the user is told about.
  ({List<PageChangeDetail> details, int newCount, int modCount})
      _describeChanges(_PullRun run, Set<String> safePages) {
    final s = run.s;
    final updatedPages = run.updatedPages;
    final remoteMeta = run.remoteMeta;
    // ── Build per-page change details for non-conflicting pages ──
    // Skip pages whose content is identical to local (same ETag ≠ same
    // content, but downloading gave us the actual data to compare).
    final details = <PageChangeDetail>[];
    var newCount = 0;
    var modCount = 0;
    for (final fileName in safePages) {
      final remotePage = updatedPages[fileName];
      final localPage = s.pages[fileName];
      if (remotePage == null) continue;
      final isNew = localPage == null;
      // Content-equality check: if the downloaded page has the same
      // data as local, don't report it as modified.
      if (!isNew && localPage == remotePage) {
        // Silently accept the identical page (keeps updatedPages in sync)
        continue;
      }
      if (isNew) {
        newCount++;
      } else {
        modCount++;
      }
      final pageIndex =
          remoteMeta.document.pages.indexWhere((e) => e.fileName == fileName);
      final pageEntry =
          pageIndex >= 0 ? remoteMeta.document.pages[pageIndex] : null;
      final chapterName = chapterNameForPage(pageEntry, remoteMeta.metadata);
      final localCounts = elementCounts(localPage);
      final remoteCounts = elementCounts(remotePage);
      details.add(PageChangeDetail(
        fileName: fileName,
        pageNumber: remotePage.pageNumber,
        pageIndex: pageIndex >= 0 ? pageIndex : 0,
        chapterName: chapterName,
        changeType: isNew ? PageChangeType.added : PageChangeType.modified,
        localStrokeCount: localCounts.$1,
        remoteStrokeCount: remoteCounts.$1,
        localImageCount: localCounts.$2,
        remoteImageCount: remoteCounts.$2,
        localShapeCount: localCounts.$3,
        remoteShapeCount: remoteCounts.$3,
        localTextCount: localCounts.$4,
        remoteTextCount: remoteCounts.$4,
      ));
    }

    return (details: details, newCount: newCount, modCount: modCount);
  }

  /// Stage 6c: the remote page list with local-only pages kept and orphans healed.
  ({DocumentStructure mergedDocument, List<PageEntry> orphanSynthEntries})
      _healedDocument(_PullRun run) {
    final s = run.s;
    final deletedRemotelyByEtag = run.deletedRemotelyByEtag;
    final updatedPages = run.updatedPages;
    final remoteMeta = run.remoteMeta;
    // ── Preserve locally-added pages that the server hasn't seen yet ──
    // remoteMeta.document only lists pages the server knows about.
    // Any pages added locally but not yet fully uploaded are absent from
    // that list. If we let auto-accept replace state.document with the
    // remote-only version, those page entries disappear even though their
    // data is still alive in updatedPages — they become unreachable and
    // appear to vanish (chapter mixing / "page loss after PDF import").
    //
    // Fix: append local-only entries after the remote list so they survive
    // the merge. Remote's ordering and chapter assignments win for shared
    // pages; local-only entries keep their original chapterId.
    final remoteFileNames =
        remoteMeta.document.pages.map((p) => p.fileName).toSet();
    // Exclude pages we just auto-deleted (server removed them) from the
    // local-only preservation set. Without this filter, a page deleted
    // on another device would be removed from `updatedPages` but its
    // stale PageEntry would survive in `localOnlyEntries` → document
    // ends up with N entries while pages map has N-1. The canvas then
    // reports 'Nessuna pagina' for the ghost entry and every subsequent
    // pull loops forever at 'pages=N-1 < doc=N, state still mismatch'.
    final localOnlyEntries = s.document.pages
        .where((p) =>
            !remoteFileNames.contains(p.fileName) &&
            !deletedRemotelyByEtag.contains(p.fileName))
        .toList();

    // ── Self-heal corrupted server document.json ──
    //
    // Observed on a production Nextcloud: every notebook's server-side
    // `_delta/<id>/document.json` contained only **one** PageEntry, while
    // `_delta/<id>/pages/` held dozens or hundreds of actual page files.
    // An earlier buggy client had overwritten the remote document with a
    // stale 1-entry local state.  Because the pull-then-save cycle now
    // propagates that 1-entry document back to disk, the bug was
    // self-perpetuating — every sync re-cemented the broken state.
    //
    // Detect the mismatch and rebuild PageEntries from the actual page
    // data we just downloaded.  chapterId is reconstructed from
    // `metadata.chapters[].pageIds` — the canonical chapter membership
    // list — so orphan pages keep their original chapter instead of
    // landing in "no chapter" (the bug that nuked chapter info on every
    // notebook during the previous heal cycle).  Sort uses the filename
    // numeric suffix (page_001 .. page_NNN) which is stable; the
    // `pageNumber` field inside PageData JSON has been observed
    // duplicated/corrupt so it can't be trusted.
    final allLocalFileNames = {
      ...remoteFileNames,
      ...localOnlyEntries.map((e) => e.fileName),
    };
    final orphanPageIdToChapter = _chapterByPageId(remoteMeta.metadata);
    // A page another device just added is an orphan here until its page
    // list lands, and is in no chapter list yet: without a chapter it fell
    // out of every chapter view. New pages go after the last one.
    final remoteChapters = remoteMeta.metadata.chapters;
    final orphanFallbackChapter = remoteMeta.document.pages.isNotEmpty
        ? remoteMeta.document.pages.last.chapterId
        : (remoteChapters.length == 1 ? remoteChapters.first.id : null);
    final orphanSynthEntries = <PageEntry>[];
    int orphanChRecovered = 0;
    int orphanChUnmapped = 0;
    final localEntryByFile = {
      for (final e in s.document.pages) e.fileName: e,
    };
    void synthesize(String key, String pid, int pageNumber, DateTime? mod) {
      // A page this device still lists (kept against a remote delete)
      // keeps its own entry, chapter included.
      final own = localEntryByFile[key];
      if (own != null) {
        orphanSynthEntries.add(own);
        orphanChRecovered++;
        return;
      }
      final ch = orphanPageIdToChapter[pid] ?? orphanFallbackChapter;
      if (ch != null) {
        orphanChRecovered++;
      } else {
        orphanChUnmapped++;
      }
      orphanSynthEntries.add(PageEntry(
        pageId: pid,
        pageNumber: pageNumber,
        fileName: key,
        lastModified: mod,
        chapterId: ch,
      ));
    }

    for (final entry in updatedPages.entries) {
      if (allLocalFileNames.contains(entry.key)) continue;
      synthesize(entry.key, entry.value.pageId, entry.value.pageNumber,
          entry.value.modifiedAt);
    }
    // Page residency: pages written straight to the store are not in
    // updatedPages; their metadata-only entries heal the same way.
    for (final entry in run.directWriteEntries.entries) {
      if (allLocalFileNames.contains(entry.key)) continue;
      synthesize(entry.key, entry.value.pageId, entry.value.pageNumber,
          entry.value.lastModified);
    }
    if (orphanSynthEntries.isNotEmpty) {
      print('[Canvas] HEAL: remote document.json references '
          '${remoteMeta.document.pages.length} pages but pages/ folder '
          'has ${updatedPages.length} — synthesising '
          '${orphanSynthEntries.length} PageEntries '
          '(chapter recovered: $orphanChRecovered, '
          'unmapped: $orphanChUnmapped). '
          'The next save() will push the repaired document to the server.');
    }

    // Assemble merged document: remote entries first (canonical order from
    // the server — preserves any page-manager reorder), then local-only,
    // then orphaned-and-healed.  Do NOT sort the combined list by filename
    // numeric suffix: filenames are minted sequentially at page-creation
    // time, so sorting by filename destroys a user-defined reorder
    // (page-manager drag) every time a heal or local-only branch fires
    // here. Only sort the orphan-synth set internally so its members
    // appear deterministically across devices when the heal actually
    // recovers something.
    orphanSynthEntries.sort(
        (a, b) => _filenameNum(a.fileName).compareTo(_filenameNum(b.fileName)));
    // Pages only this device lists go back where they were locally,
    // after their local predecessor; appending them moved a page added
    // or kept offline to the end of the notebook.
    final combinedEntries = placeByLocalOrder(
      [...remoteMeta.document.pages],
      [
        ...localOnlyEntries,
        ...orphanSynthEntries
            .where((e) => localEntryByFile.containsKey(e.fileName)),
      ],
      s.document.pages,
    )..addAll(orphanSynthEntries
        .where((e) => !localEntryByFile.containsKey(e.fileName)));
    // Renumber to guarantee sequential, unique pageNumbers after the heal.
    for (var i = 0; i < combinedEntries.length; i++) {
      combinedEntries[i] = combinedEntries[i].copyWith(pageNumber: i + 1);
    }
    final mergedDocument =
        (localOnlyEntries.isEmpty && orphanSynthEntries.isEmpty)
            ? remoteMeta.document
            : DocumentStructure(
                notebookId: remoteMeta.document.notebookId,
                formatVersion: remoteMeta.document.formatVersion,
                pages: combinedEntries,
              );

    return (
      mergedDocument: mergedDocument,
      orphanSynthEntries: orphanSynthEntries
    );
  }

  /// Builds the set of fileNames the merged document should KEEP, applying the
  /// ghost-prune policy. Starts from [withData] (pages that have page bytes)
  /// and walks every current [docPages] entry that lacks data, classifying it:
  ///   • a confirmed remote deletion ([remoteDeleted])  → drop (honour delete)
  ///   • still on the server ([serverFileNames])        → keep (will hydrate)
  ///   • otherwise a ghost → keep until it has accrued [_ghostPruneThreshold]
  ///     strikes, then drop so the state can finally converge.
  /// Ripe (pruned) ghosts are also evicted from the ETag cache so a later pull
  /// doesn't resurrect them.
  Set<String> survivingFileNames({
    required Iterable<String> withData,
    required List<PageEntry> docPages,
    required Set<String> serverFileNames,
    required Set<String> remoteDeleted,
  }) {
    final keep = <String>{...withData};
    final ghostCandidates = <String>{};
    for (final e in docPages) {
      final fn = e.fileName;
      if (keep.contains(fn)) continue;
      if (remoteDeleted.contains(fn)) continue; // honour confirmed deletion
      if (serverFileNames.contains(fn)) {
        keep.add(fn); // pending hydration — the page is on the server
      } else {
        ghostCandidates.add(fn);
      }
    }
    final ripe = _updateGhostStrikes(ghostCandidates);
    keep.addAll(ghostCandidates.where((fn) => !ripe.contains(fn)));
    if (ripe.isNotEmpty) {
      for (final fn in ripe) {
        _sync.lastPageEtags.remove(fn);
      }
      print('[Canvas] Pruning ${ripe.length} ghost document entr'
          '${ripe.length == 1 ? "y" : "ies"} (no data locally or on server '
          'for $_ghostPruneThreshold+ pulls): '
          '${ripe.take(3).join(", ")}${ripe.length > 3 ? "…" : ""}');
      unawaited(CrashLogger.append(
          '[Pull] pruned ${ripe.length} ghost entries → state can converge'));
    }
    return keep;
  }

  Duration pullIntervalForIdle() {
    if (_sync.consecutiveFailedPulls >= _failedPullsBackoff) {
      final shift =
          (_sync.consecutiveFailedPulls - _failedPullsBackoff).clamp(0, 10);
      final ms = AppConfig.deltaPullInterval.inMilliseconds * (2 << shift);
      return Duration(
          milliseconds: ms.clamp(0, _failedPullMaxInterval.inMilliseconds));
    }
    if (_sync.idlePullCount < idlePullThreshold) {
      return AppConfig.deltaPullInterval;
    }
    final maxIntervalMs = _sync.idlePullCount >= deepIdleThreshold
        ? (SyncThrift.thrifty ? _deepIdleThriftyInterval : _deepIdleMaxInterval)
            .inMilliseconds
        : _idlePullMaxInterval.inMilliseconds;
    // Exponential backoff: idle=3 → 4s, 4 → 8s, 5 → 16s, 6+ → 30s,
    // 30+ → 60s (5 min when thrifty).
    final shift = (_sync.idlePullCount - idlePullThreshold).clamp(0, 8);
    final ms = AppConfig.deltaPullInterval.inMilliseconds * (2 << shift);
    final capped = ms.clamp(
      AppConfig.deltaPullInterval.inMilliseconds,
      maxIntervalMs,
    );
    return Duration(milliseconds: capped);
  }

  /// Resolve chapter name for a page entry.
  static String? chapterNameForPage(
      PageEntry? pageEntry, NotebookMetadata meta) {
    if (pageEntry == null || pageEntry.chapterId == null) return null;
    final idx = meta.chapters.indexWhere((c) => c.id == pageEntry.chapterId);
    return idx >= 0 ? meta.chapters[idx].title : null;
  }

  /// Count elements by type in a page: (strokes, images, shapes, texts).
  static (int, int, int, int) elementCounts(PageData? page) {
    if (page == null) return (0, 0, 0, 0);
    var strokes = 0, images = 0, shapes = 0, texts = 0;
    for (final el in page.layers.content) {
      el.map(
        unknown: (_) => 0,
        stroke: (_) => strokes++,
        image: (_) => images++,
        shape: (_) => shapes++,
        text: (_) => texts++,
        math: (_) => 0,
      );
    }
    return (strokes, images, shapes, texts);
  }

  /// Image asset ids a page references (page residency: the ids of the
  /// assets of pages written straight to the store, so their download is
  /// not skipped and prune never sees them as orphans).
  static Set<String> _imageAssetPathsOf(PageData page) {
    final refs = <String>{};
    refs.addAll(page.assetReferences);
    for (final el in page.layers.content) {
      if (el is ImageElement && el.data.assetPath.isNotEmpty) {
        refs.add(el.data.assetPath);
      }
    }
    return refs;
  }
}

/// What one pull of the delta folder carries from one stage to the next.
class _PullRun {
  _PullRun(this.s, this.syncService, this.remotePageEtags, this.pagesToPull,
      this.deletedRemotelyByEtag, this.preKnownCorrupt)
      : updatedPages = Map<String, PageData>.from(s.pages),
        updatedAssets = Map<String, Uint8List>.from(s.assetBytes);

  final CanvasState s;
  final SyncService syncService;

  /// The server's page listing; shrinks to what arrived.
  Map<String, String> remotePageEtags;
  final List<String> pagesToPull;

  /// Pages this pull left for the next one because of batching (web).
  final List<String> deferred = [];
  final Set<String> deletedRemotelyByEtag;
  final List<String> preKnownCorrupt;
  final Map<String, PageData> updatedPages;
  final Map<String, Uint8List> updatedAssets;
  bool anyPageChanged = false;

  /// Page residency: pages this pull wrote straight to the store, never
  /// into [updatedPages]. A non-empty set forces the merge gate so the
  /// document catches up (new page) even with nothing to classify.
  final Set<String> directWrites = <String>{};

  /// Document entries of the directly written pages, so a server document
  /// missing one can still be healed. Metadata only: no PageData is kept.
  final Map<String, PageEntry> directWriteEntries = {};

  /// Store pages the server deleted while they were kept on disk (page
  /// residency); the pull removes them after the notebook-switch guard.
  final List<String> diskDeletions = [];

  /// Image asset ids referenced by the directly written pages.
  final Set<String> pulledAssetRefs = <String>{};

  late final Future<({NotebookMetadata metadata, DocumentStructure document})>
      metaFuture;
  late final ({
    NotebookMetadata metadata,
    DocumentStructure document
  }) remoteMeta;
  late final List<String> completed;
  late final List<String> failedPages;
  late final List<String> corruptedPages;
  late final List<String> cooledDown;
  late final Set<String> missingAssets;
}

/// Thrown inside a pull when the notifier went away under it.
class _PullAborted implements Exception {
  const _PullAborted();
}
