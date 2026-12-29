import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/notebook/page_transfer.dart';
import 'package:abelnotes/core/providers/canvas/asset_cache.dart';
import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/disk_pages.dart';
import 'package:abelnotes/core/providers/canvas/notebook_save.dart';
import 'package:abelnotes/core/providers/canvas/page_encoder.dart';
import 'package:abelnotes/core/providers/canvas/pages_and_chapters.dart';
import 'package:abelnotes/core/providers/canvas/sync_records.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/core/providers/canvas/thumbnails.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/core/providers/offline_providers.dart'
    show fileServiceProvider;
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/sync/page_merge.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:abelnotes/shared/utils/stamp.dart';

/// What a pull brought, taken into the open notebook: the merge with what the
/// user did meanwhile, the answers to conflicts, and the write to the store.
class RemoteMerge {
  RemoteMerge(this._core, this._sync, this._records, this._save, this._disk,
      this._encoder, this._assets, this._thumbnails,
      {required Future<void> Function() requestSave})
      : _requestSave = requestSave;

  final CanvasCore _core;
  final SyncSession _sync;
  final SyncRecords _records;
  final NotebookSave _save;
  final DiskPages _disk;
  final PageEncoder _encoder;
  final AssetCache _assets;
  final Thumbnails _thumbnails;
  final Future<void> Function() _requestSave;

  static const int _ghostPruneThreshold = 3;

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

  /// Records a strike for each ghost [candidates] fileName this pull and
  /// returns those confirmed dead for [_ghostPruneThreshold] consecutive pulls
  /// (i.e. safe to prune from the document). Candidates absent this cycle have
  /// their strike count reset, so a page that reappears on the server before
  /// ripening is never pruned.
  Set<String> _updateGhostStrikes(Set<String> candidates) {
    _sync.ghostEntryStrikes.removeWhere((fn, _) => !candidates.contains(fn));
    final ripe = <String>{};
    for (final fn in candidates) {
      final n = (_sync.ghostEntryStrikes[fn] ?? 0) + 1;
      _sync.ghostEntryStrikes[fn] = n;
      if (n >= _ghostPruneThreshold) ripe.add(fn);
    }
    return ripe;
  }

  /// User accepted the incoming remote changes — apply them to the canvas.
  void acceptRemoteChanges() {
    final s = _core.state;
    final pending = s?.pendingRemoteChanges;
    if (s == null || pending == null) return;

    // Safety net: never apply remote changes belonging to a different
    // notebook than the one currently open (shouldn't happen with the
    // pull-path guards in place, but cheap to double-check).
    if (s.metadata.id != pending.metadata.id) {
      print('[Canvas] Dropping stale pendingRemoteChanges '
          '(pending=${pending.metadata.id}, open=${s.metadata.id})');
      _core.state = s.copyWith(clearPendingRemoteChanges: true);
      return;
    }

    // ── Self-healing: repair duplicate fileNames introduced by the merge ──
    final repaired = repairDuplicateFileNames(
        pending.document, pending.pages);

    // ── Merge page DATA: preserve strokes drawn during the pull window ──
    // pending.pages was captured at pull-start. If the user kept drawing
    // while the pull was in flight (slow Tailscale: 30-90s), state.pages[k]
    // is now a NEW PageData instance while repaired.pages[k] is the pre-pull
    // snapshot. Identity vs _sync.lastSyncedPages tells us whether the user
    // touched this page since last sync; if yes keep live local, else take
    // remote. Plus: keep truly local-only pages, drop remote-deleted ones.
    final mergedPages = <String, PageData>{};
    final newLastSynced = <String, PageData>{};
    final pulledFileNames = {
      for (final d in pending.changedPages) d.fileName,
    };
    var anyAutoMerged = false;
    for (final entry in repaired.pages.entries) {
      final k = entry.key;
      // Deletion-conflicted page whose delete the user has since accepted
      // in resolveConflicts (purged from pages, document and tracking):
      // the pull snapshot still carries its data, and without this guard a
      // later banner-tap resurrects a page the user explicitly chose to
      // delete — undoing the deletion on every other device at next save.
      if (pending.remoteDeletedFileNames.contains(k) &&
          !s.pages.containsKey(k) &&
          !s.document.pages.any((p) => p.fileName == k)) {
        continue;
      }
      final live = s.pages[k];
      final lastSynced = _sync.lastSyncedPages[k];
      // Server page newer than ours while local edits exist (the pull saw
      // disjoint edits, or the user drew during the download): merge,
      // never pick a side. Keeping only live dropped the other device's
      // strokes at the next push, since the pull had already recorded the
      // server's ETag. Pages not pulled this cycle carry local bytes here.
      final userTouchedDuringPull =
          live != null && !identical(live, lastSynced);
      final pulledNow =
          pending.autoMergeable.contains(k) || pulledFileNames.contains(k);
      if (pulledNow &&
          live != null &&
          (pending.autoMergeable.contains(k) || userTouchedDuringPull)) {
        // A same-element clash keeps both sides: an erased stroke may come
        // back, but nothing drawn is lost.
        final reMerged = (lastSynced == null
                ? null
                : mergePageElements(
                    base: lastSynced, local: live, remote: entry.value)) ??
            unionPageElements(local: live, remote: entry.value);
        mergedPages[k] = reMerged;
        // Base = the server page this merge contains. Dropping the base
        // (the old code) made the next pull see "no local edits".
        newLastSynced[k] = entry.value;
        if (reMerged != entry.value) anyAutoMerged = true;
        continue;
      }
      if (userTouchedDuringPull) {
        mergedPages[k] = live;
        if (lastSynced != null) newLastSynced[k] = lastSynced;
      } else {
        mergedPages[k] = entry.value;
        newLastSynced[k] = entry.value;
      }
    }
    for (final entry in s.pages.entries) {
      if (mergedPages.containsKey(entry.key)) continue;
      // Local-only, or it entered memory while the pull ran and is not in the
      // pull's snapshot: only a page the server deleted may go, and not with
      // ink written meanwhile.
      final base = _sync.lastSyncedPages[entry.key];
      final deleted = pending.remoteDeletedFileNames.contains(entry.key);
      if (deleted && identical(base, entry.value)) continue;
      mergedPages[entry.key] = entry.value;
      if (base != null && !deleted) newLastSynced[entry.key] = base;
    }
    // A page deleted here, offline, that another device has since edited
    // came back with this pull: the newer edit wins. Draining the queued
    // DELETE afterwards removed the file under a page list still naming it,
    // losing that edit on the server.
    final revived = _sync.pendingPageDeletes
        .where((fn) =>
            repaired.pages.containsKey(fn) ||
            pending.pagesWrittenToDisk.contains(fn))
        .toList();
    if (revived.isNotEmpty) {
      _sync.pendingPageDeletes.removeAll(revived);
      unawaited(_records.savePendingDeletes(s.metadata.id));
      print('[Canvas] Dropped queued delete for remotely edited page(s): '
          '${revived.join(", ")}');
    }

    // ── 3-way merge of STRUCTURE (page order + per-page chapter) and
    //    METADATA (title/chapters/paper/cover) against the LIVE local state ──
    // This is the fix for the structural-race data-loss bug: the old code
    // applied `repaired.document` (the remote snapshot's order) wholesale,
    // silently discarding any reorder / chapter-move / rename the user made
    // DURING the download window. Feeding the LIVE s.document/s.metadata as
    // the "local" side, with _lastSynced* as the common ancestor, preserves
    // one-sided edits on BOTH sides and only tie-breaks true same-field
    // conflicts. survivingFileNames is the authoritative page set.
    // Keep pages with data, plus data-less entries still pending hydration on
    // the server; prune only ghosts confirmed dead for _ghostPruneThreshold
    // pulls. Without keeping pending-hydration entries, a page whose download
    // merely failed this cycle on a flaky link would be wrongly dropped.
    // Page residency: a page kept on disk HAS its data (in the store), so a
    // pull that wrote a brand-new page straight to the store must keep its
    // document entry here too, or the merge drops it and the save then
    // deletes the fresh store copy. Flag off the disk set is empty.
    final surviving = survivingFileNames(
      withData: {...mergedPages.keys, ..._disk.onDisk},
      docPages: s.document.pages,
      serverFileNames: pending.remotePageFileNames,
      remoteDeleted: pending.remoteDeletedFileNames,
    );
    final merged = merge3Way(
      baseMeta: _sync.lastSyncedMetadata,
      localMeta: s.metadata,
      remoteMeta: pending.metadata,
      baseDoc: _sync.lastSyncedDocument,
      localDoc: s.document,
      remoteDoc: repaired.document,
      survivingFileNames: surviving,
    );
    final finalDoc = merged.document;
    _disk.unlisted.removeAll(finalDoc.pages.map((e) => e.fileName));
    final finalMeta =
        merged.metadata.copyWith(pageCount: finalDoc.pages.length);

    final landing = PagesAndChapters.landAfterMerge(s, finalMeta, finalDoc,
        (fn) => mergedPages.containsKey(fn) || _disk.onDisk.contains(fn));

    // ── Preserve locally-added assets that haven't been uploaded yet ──
    // pending.assets contains only what the server currently has; merge any
    // local-only assets back so save() can still find their bytes.
    final mergedAssets = Map<String, Uint8List>.from(pending.assets);
    for (final entry in s.assetBytes.entries) {
      mergedAssets.putIfAbsent(entry.key, () => entry.value);
    }
    _sync.uploadedAssetKeys.addAll(pending.assets.keys);

    _core.state = s.copyWith(
      undoStack: sealForMerge(s.undoStack, s.pages),
      redoStack: sealForMerge(s.redoStack, s.pages),
      metadata: finalMeta,
      document: finalDoc,
      pages: mergedPages,
      assetBytes: mergedAssets,
      currentPageIndex: landing.pageIndex,
      previousPageIndex: landing.previous,
      clearPreviousPage: landing.previous == null,
      activeChapterId: landing.chapterId,
      clearActiveChapter: landing.chapterId == null,
      clearPendingRemoteChanges: true,
    );
    // Page residency: baselines of pages kept on disk (a pull wrote them
    // straight to the store; they never enter the merge) must survive this
    // rebuild, or eviction/dirty-pin checks would treat them as dirty.
    final diskBaselines = <String, PageData>{
      for (final fn in _disk.onDisk)
        if (_sync.lastSyncedPages[fn] case final p?) fn: p,
    };
    _sync.lastSyncedPages = {...newLastSynced, ...diskBaselines};
    // Baselines track SERVER TRUTH (what this pull observed), NOT the merged
    // result — the merge isn't on the server until we push it. Setting the
    // baseline to `merged` would let a pull during the push window read
    // local's own unpushed contributions as "remote reverted them" and drop
    // them. save() advances these to the merged doc once the upload commits.
    _sync.lastSyncedDocument = repaired.document;
    _sync.remoteDocVersion = _sync.pendingDocVersion;
    _sync.lastSyncedMetadata = pending.metadata;

    // If our local structural / metadata edits made the merged result differ
    // from what the server has, mark dirty so the next save pushes the merge
    // up. This is what makes two devices CONVERGE instead of ping-ponging.
    //
    // BUT only when the merged document is internally consistent (every entry
    // has page data). If data-less entries remain (pages still hydrating, or
    // ghosts not yet ripe for prune), a triggered save would hit PRE-SAVE
    // GUARD #2, abort, and fire another pull — a hot CPU loop. Defer the push
    // until the state converges; the ghost-prune / hydration will get us there
    // and the NEXT consistent pull marks dirty then.
    // Page residency: a page kept on disk backs its entry too.
    final docConsistent = finalDoc.pages
        .every((e) => mergedPages.containsKey(e.fileName) || _disk.onDisk.contains(e.fileName));
    final needsPush = docConsistent &&
        (anyAutoMerged ||
            documentStructurallyDiffers(finalDoc, repaired.document) ||
            metadataStructurallyDiffers(finalMeta, pending.metadata));
    if (needsPush && _core.state != null) {
      _core.state = _core.state!.copyWith(isDirty: true);
    }
    print(
        '[Canvas] User accepted remote changes (landed on page ${landing.pageIndex}, '
        'chapter ${landing.chapterId}, needsPush=$needsPush, consistent=$docConsistent)');

    // The pull may have placed us on a different page than the pre-pull
    // one (new pages added, landing shifted). The decode priority loop
    // inside _pullFromDeltaDownload runs against the BEFORE-landing
    // current page, so the AFTER-landing page's images can still be
    // blank bytes-only in state.assetBytes with no ui.Image cached.
    // Without this call the user sees blank images/PDFs until they flip
    // to the next page and back (which triggers decode via goToPage).
    _assets.ensureForCurrentWindow();

    // Persist the merged state locally. Tracked so closeNotebook() can
    // await it — otherwise exiting immediately after an auto-accept loses
    // the pulled pages (they're in memory but the .abelnote wasn't rewritten
    // in time).
    //
    // Validate BEFORE kicking off the save: the merged state already lives
    // in the notifier's state, so if we let savePulledLocally's own
    // skip conditions trigger later, the in-memory merge survives but disk
    // never catches up → first re-open reverts to pre-merge .abelnote and
    // the pulled pages silently vanish.
    // Validate against the MERGED document + `mergedPages` (what we actually
    // applied to state and are about to persist), NOT the pull-start snapshot.
    // Persisting the snapshot dropped any strokes/structure the user changed
    // DURING the pull window — they survived in memory but the on-disk
    // .abelnote was written from the older snapshot, so a cold reopen lost them.
    // Page residency: disk-backed entries have their data (in the store);
    // counting them here would skip the persist and leave document.json
    // stale → a later save would delete those pages on the server.
    final missingCount = finalDoc.pages
        .where((e) => !mergedPages.containsKey(e.fileName) &&
            !_disk.onDisk.contains(e.fileName))
        .length;
    if (mergedPages.isEmpty && finalDoc.pages.isNotEmpty) {
      print('[Canvas] acceptRemoteChanges: merged pages empty — '
          'skipping .abelnote persist but refreshing DB metadata');
      // Still refresh the library-visible metadata so the card reflects the
      // (partial) pull — otherwise after a failed pull the notebook is stuck
      // showing the install-time pageCount (e.g. "1 pagina") until the user
      // opens it again and a retry succeeds.
      _sync.pendingPulledLocalSave = _persistPulledMetaOnly(finalMeta);
      return;
    }
    if (missingCount > 0) {
      print('[Canvas] acceptRemoteChanges: $missingCount merged page entries '
          'have no data — skipping .abelnote persist but refreshing DB metadata');
      _sync.pendingPulledLocalSave = _persistPulledMetaOnly(finalMeta);
      return;
    }
    // Two callers reach this point:
    //   a) auto-accept from inside _pullFromDeltaDownload (sync lock ALREADY
    //      held by the enclosing _pullRemoteChanges call), and
    //   b) user tap on the "accept" button in the remote-changes banner
    //      (no lock held — pull already released it long ago).
    //
    // Only (b) can race a concurrent save(): the in-memory state has just
    // been replaced with `repaired.pages`, but the rebuilt ZIP hasn't hit
    // disk yet.  If save() fires first it writes the CORRECT state, then
    // savePulledLocally lands later with an older snapshot and
    // silently truncates the user's latest edits ("accepted, drew, exited,
    // on re-open stroke is gone").
    //
    // The sync lock already serialises save() / pull correctly for case (a),
    // so all we need in (b) is to hold the lock while this pulled-save
    // actually writes.  `_sync.isPulling` tells us which case we're in.
    if (_sync.isPulling) {
      _sync.pendingPulledLocalSave = savePulledLocally(
        finalMeta,
        finalDoc,
        mergedPages,
        mergedAssets,
      );
    } else {
      _sync.pendingPulledLocalSave = _runPulledSaveLocked(
        finalMeta,
        finalDoc,
        mergedPages,
        mergedAssets,
      );
    }
  }

  /// Refresh just the SQLite metadata row for a notebook whose pulled
  /// content couldn't be fully materialised on disk (partial pull, missing
  /// page data). Keeps the library card in sync with what the user sees
  /// in memory even when the .abelnote rewrite has to be deferred to a
  /// retry, so a notebook doesn't stay pinned at "1 pagina" after a flaky
  /// first-sync.
  Future<void> _persistPulledMetaOnly(NotebookMetadata metadata) async {
    try {
      final fileService = _core.ref.read(fileServiceProvider);
      final s = _core.state;
      final existingSize =
          s == null ? 0 : await fileService.looseStoreSize(metadata.id);
      await fileService.upsertNotebookMeta(
        id: metadata.id,
        title: metadata.title,
        remotePath: s?.remotePath ?? '',
        // Leave syncStatus as 'modified' so the next sync cycle will retry
        // the missing pages (synced would mask the incomplete state).
        etag: _sync.remoteMetaEtag,
        // Use now() — see savePulledLocally for the rationale:
        // the library's overwrite guard compares local_modified_at against
        // the root .abelnote's server mtime. If we stamp a server timestamp
        // here, the next library refresh sees "server newer" and trample
        // our pulled state.
        localModifiedAt: stampNow(),
        syncStatus: 'modified',
        fileSize: existingSize,
        coverColor: metadata.coverColor,
        coverStyle: metadata.coverStyle,
        paperType: metadata.paperType,
        pageCount: metadata.pageCount,
        createdAt: metadata.createdAt,
      );
      print('[Canvas] Refreshed DB meta for partial pull '
          '(pageCount=${metadata.pageCount})');
    } catch (e) {
      print('[Canvas] Could not refresh DB meta after partial pull: $e');
    }
  }

  /// Runs [savePulledLocally] while holding the sync lock so a
  /// concurrent `save()` can't land a newer ZIP on disk before the pulled
  /// state has been persisted (or vice-versa — either ordering loses data
  /// when they run in parallel).
  Future<void> _runPulledSaveLocked(
    NotebookMetadata metadata,
    DocumentStructure document,
    Map<String, PageData> pages,
    Map<String, Uint8List> assets,
  ) async {
    final pulledSaveToken = await _sync.acquireLock();
    if (pulledSaveToken == null) return;
    try {
      await savePulledLocally(metadata, document, pages, assets);
    } finally {
      _sync.releaseLock(pulledSaveToken);
    }
  }

  /// User dismissed the incoming remote changes — keep local state.
  /// The changes are discarded; they won't re-appear until the remote
  /// side is modified again (ETags already updated).
  void dismissRemoteChanges() {
    if (_core.state == null) return;
    _core.state = _core.state!.copyWith(clearPendingRemoteChanges: true);
    print('[Canvas] User dismissed remote changes');
  }

  /// User resolved per-page conflicts via visual diff screen.
  /// [resolutions]: fileName → true=keep local, false=accept remote.
  void resolveConflicts(Map<String, bool> resolutions) {
    if (_core.state == null || _core.state!.pendingConflicts.isEmpty) return;
    final s = _core.state!;
    final updatedPages = Map<String, PageData>.from(s.pages);
    // fileNames whose remote DELETION the user accepted — these get purged
    // locally (and from the document) instead of copied back from remote.
    final removedByDeletion = <String>{};
    var anyRemoteAccepted = false;
    var anyLocalKept = false;

    for (final conflict in s.pendingConflicts) {
      final keepLocal = resolutions[conflict.fileName] ?? true;
      if (conflict.isDeletion) {
        // Edit-vs-delete conflict: `remotePage` is a placeholder (== local),
        // so the old code's `updatedPages[fn] = remotePage` was a no-op that
        // resurrected the page on BOTH choices → the delete could never win
        // and the two devices ping-ponged forever.
        if (keepLocal) {
          // Reject the deletion: keep + re-upload so the page comes back on
          // the server for the device that deleted it. The re-upload is
          // forced by dropping the page's baseline entry below.
          anyLocalKept = true;
          print('[Canvas] Deletion conflict → KEEP LOCAL (resurrect): '
              '${conflict.fileName}');
        } else {
          // Honour the deletion: drop locally. The server already removed it,
          // so no upload is needed — just purge local traces so the page is
          // not re-detected as a change on the next pull.
          updatedPages.remove(conflict.fileName);
          removedByDeletion.add(conflict.fileName);
          anyRemoteAccepted = true;
          print('[Canvas] Deletion conflict → ACCEPT REMOTE (delete): '
              '${conflict.fileName}');
        }
      } else if (!keepLocal) {
        updatedPages[conflict.fileName] = conflict.remotePage;
        anyRemoteAccepted = true;
        print('[Canvas] Conflict resolved → REMOTE: ${conflict.fileName}');
      } else {
        anyLocalKept = true;
        // The page must be re-uploaded (the server still holds the rejected
        // remote version) — forced by dropping its baseline entry below.
        print('[Canvas] Conflict resolved → LOCAL: ${conflict.fileName}');
      }
    }

    // Rebuild the document without pages whose remote deletion was accepted,
    // so the document never points at missing page data (the "Nessuna
    // pagina" ghost-entry bug). Renumber to keep pageNumbers sequential.
    DocumentStructure updatedDoc = s.document;
    if (removedByDeletion.isNotEmpty) {
      final kept = s.document.pages
          .where((e) => !removedByDeletion.contains(e.fileName))
          .toList();
      for (var i = 0; i < kept.length; i++) {
        kept[i] = kept[i].copyWith(pageNumber: i + 1);
      }
      updatedDoc = DocumentStructure(
        notebookId: s.document.notebookId,
        formatVersion: s.document.formatVersion,
        pages: kept,
      );
    }

    // For pages whose LOCAL version won the conflict, DROP the baseline
    // entry so _saveInner's identity diff flags the page as changed and the
    // triggered save actually re-uploads it. (Setting baseline to the live
    // object here made keep-local a silent no-op: the diff saw no change,
    // nothing was uploaded, and the server kept the rejected version
    // forever.) For pages where remote won, baseline is the new (remote)
    // content — already on the server, nothing to upload. Pages whose
    // deletion we accepted are purged from every tracking map so they can't
    // be resurrected by a later diff.
    //
    // IMPORTANT: pages NOT involved in the conflict keep their previous
    // _sync.lastSyncedPages entry intact — overwriting with the current in-memory
    // page would hide legitimate local edits on unrelated pages.
    final newBaseline = Map<String, PageData>.from(_sync.lastSyncedPages);
    for (final conflict in s.pendingConflicts) {
      if (removedByDeletion.contains(conflict.fileName)) {
        newBaseline.remove(conflict.fileName);
        _sync.lastPageEtags.remove(conflict.fileName);
      } else if (resolutions[conflict.fileName] ?? true) {
        newBaseline.remove(conflict.fileName);
      } else {
        newBaseline[conflict.fileName] = updatedPages[conflict.fileName]!;
      }
    }
    _sync.lastSyncedPages = newBaseline;

    // A removed page shifts the ones after it.
    final landing = PagesAndChapters.landAfterMerge(s, s.metadata, updatedDoc,
        (fn) => updatedPages.containsKey(fn) || _disk.onDisk.contains(fn));

    _core.state = s.copyWith(
      undoStack: sealForMerge(s.undoStack, s.pages),
      redoStack: sealForMerge(s.redoStack, s.pages),
      pages: updatedPages,
      document: updatedDoc,
      currentPageIndex: landing.pageIndex,
      previousPageIndex: landing.previous,
      clearPreviousPage: landing.previous == null,
      activeChapterId: landing.chapterId,
      clearActiveChapter: landing.chapterId == null,
      isDirty: anyRemoteAccepted || anyLocalKept || s.isDirty,
      clearPendingConflicts: true,
    );

    // Save merged result locally + trigger sync whenever the user touched
    // the conflict set, regardless of direction — keep-local still needs an
    // upload so the server reflects the user's chosen version.
    if (anyRemoteAccepted || anyLocalKept) {
      _triggerSaveAfterConflictResolution();
    }
    // The rest of that pull (pages that didn't conflict, the repaired page
    // list) would have been applied silently without the conflict; leaving
    // it pending re-prompted "changes from another device" right after.
    if (_core.state?.pendingRemoteChanges != null) acceptRemoteChanges();
  }

  /// Keep all local versions, discard conflicts.
  void dismissConflicts() {
    if (_core.state == null) return;
    final s = _core.state!;
    // Update the baseline ONLY for the conflicted pages so the next pull
    // doesn't re-detect the same edits. Unrelated pages keep their previous
    // baseline entry — overwriting the whole map with `s.pages` made every
    // unsaved local edit on non-conflicted pages look already-synced,
    // silently excluding it from all future saves.
    final newBaseline = Map<String, PageData>.from(_sync.lastSyncedPages);
    for (final conflict in s.pendingConflicts) {
      final live = s.pages[conflict.fileName];
      if (live != null) {
        newBaseline[conflict.fileName] = live;
        _sync.localBaselines[conflict.fileName] = live;
      }
    }
    _sync.lastSyncedPages = newBaseline;
    _core.state = s.copyWith(clearPendingConflicts: true);
    print('[Canvas] User dismissed all conflicts (kept local)');
  }

  /// After conflict resolution, save merged state.
  Future<void> _triggerSaveAfterConflictResolution() async {
    if (_core.state == null) return;
    // Mark dirty so save() picks it up
    _core.state = _core.state!.copyWith(isDirty: true);
    await _requestSave();
  }

  /// Build a ZIP from the pulled state and save it locally so changes
  /// survive close/reopen without re-downloading.
  ///
  /// PARTIAL saves are allowed: if the document references pages whose data
  /// hasn't been pulled yet, they're silently dropped from the stored ZIP
  /// AND from the stored document, so the library card stays accurate and
  /// the next pull will re-request them via the "missingLocally" branch of
  /// `_pullFromDelta`.  This replaces the old behaviour that REFUSED
  /// to save on any missing page — that guard was meant to prevent a
  /// "Nessuna pagina" state but in practice it meant that on a 100-page
  /// first-time pull a single transient failure threw away every already-
  /// downloaded page, forcing the whole thing to restart from zero on every
  /// app launch.
  Future<void> savePulledLocally(
    NotebookMetadata metadata,
    DocumentStructure document,
    Map<String, PageData> pages,
    Map<String, Uint8List> assets,
  ) async {
    // Total abort only when we'd save a wholly empty notebook on top of a
    // non-empty one — that's a sign the call chain is broken, not a
    // recoverable missing-page scenario.
    if (pages.isEmpty && document.pages.isNotEmpty) {
      print('[Canvas] savePulledLocally: refusing to save — '
          'pages map is empty but document has ${document.pages.length} entries');
      return;
    }

    // Drop document entries whose page data is missing so the saved ZIP is
    // internally consistent (every PageEntry has matching page bytes).  The
    // server's canonical document structure is preserved via the delta
    // folder; the next pull re-discovers the dropped entries as new pages
    // and merges them in.
    // Page residency: an entry kept on disk HAS its data (in the store);
    // dropping it would shrink document.json to the window, and a later
    // save would delete those pages on the server.
    DocumentStructure persistedDoc = document;
    NotebookMetadata persistedMeta = metadata;
    bool backed(String fn) =>
        pages.containsKey(fn) || _disk.onDisk.contains(fn);
    final missingEntries =
        document.pages.where((e) => !backed(e.fileName)).toList();
    if (missingEntries.isNotEmpty) {
      print('[Canvas] savePulledLocally: saving PARTIAL snapshot — '
          '${missingEntries.length} / ${document.pages.length} entries have '
          'no data yet, deferred to next pull');
      persistedDoc = DocumentStructure(
        notebookId: document.notebookId,
        formatVersion: document.formatVersion,
        pages: document.pages.where((e) => backed(e.fileName)).toList(),
      );
      persistedMeta = metadata.copyWith(
        pageCount: persistedDoc.pages.length,
      );
    }

    // Only what the store lacks, like save(): rebuilding and rewriting the
    // whole notebook on every pull cost hundreds of MB of disk writes on a
    // large one. Queued with the editor's own local writes.
    await _save.withLocalLock(() =>
        _savePulledIncremental(persistedMeta, persistedDoc, pages, assets));
    // Edits made after the merge are newer than what was just written.
    _save.persistLocalIfBehind();
  }

  /// Writes only the pulled pages and assets the local store doesn't hold yet,
  /// the same way save() persists edits.
  Future<void> _savePulledIncremental(
    NotebookMetadata metadata,
    DocumentStructure document,
    Map<String, PageData> pages,
    Map<String, Uint8List> assets,
  ) async {
    try {
      final fileService = _core.ref.read(fileServiceProvider);
      final id = metadata.id;
      final hasStore = await fileService.hasLooseStore(id);
      final toWrite = <String, PageData>{
        for (final e in pages.entries)
          if (!hasStore || !identical(_save.storedPages[e.key], e.value))
            e.key: e.value,
      };
      final newAssets = <String, Uint8List>{
        for (final e in assets.entries)
          if (!hasStore || !_save.storedAssets.contains(e.key)) e.key: e.value,
      };
      final docFiles = document.pages.map((e) => e.fileName).toSet();
      final deleted = [
        for (final fn in _save.storedPages.keys)
          if (!pages.containsKey(fn) &&
              !docFiles.contains(fn) &&
              !_disk.unlisted.contains(fn))
            fn,
      ];
      final symbols = _core.state?.symbolLibraries ?? const <SymbolLibrary>[];
      final encoded = await _encoder.encode(toWrite, evictMissing: false);
      await fileService.saveNotebookIncremental(
        id,
        metadataJson:
            Uint8List.fromList(utf8.encode(jsonEncode(metadata.toJson()))),
        documentJson:
            Uint8List.fromList(utf8.encode(jsonEncode(document.toJson()))),
        changedPages: encoded,
        changedAssets: newAssets,
        deletedPages: deleted,
        symbolsJson: symbols.isNotEmpty
            ? Uint8List.fromList(utf8
                .encode(jsonEncode(symbols.map((l) => l.toJson()).toList())))
            : null,
      );
      if (_core.state?.metadata.id == id) {
        if (!hasStore) {
          _save.storedPages = {};
          _save.storedAssets = {};
        }
        _save.storedPages.addAll(toWrite);
        for (final fn in deleted) {
          _save.storedPages.remove(fn);
        }
        _save.storedAssets.addAll(newAssets.keys);
        _save.storedDoc = document;
        _save.storedMeta = metadata;
        _save.storedSymbols = _core.state?.symbolLibraries;
      }
      await fileService.upsertNotebookMeta(
        id: id,
        title: metadata.title,
        remotePath: _core.state?.remotePath ?? '',
        etag: _sync.remoteMetaEtag,
        localModifiedAt: stampNow(),
        syncStatus: 'synced',
        fileSize: await fileService.looseStoreSize(id),
        coverColor: metadata.coverColor,
        coverStyle: metadata.coverStyle,
        paperType: metadata.paperType,
        pageCount: metadata.pageCount,
        createdAt: metadata.createdAt,
      );
      // A sketch edited elsewhere: its library preview shows this device's copy.
      final live = _core.state;
      if (!kIsWeb &&
          live != null &&
          live.metadata.id == id &&
          metadata.paperType == AppConfig.infinitePaperType &&
          document.pages.isNotEmpty &&
          toWrite.containsKey(document.pages.first.fileName)) {
        _thumbnails.refresh(live, id);
      }
      print('[Canvas] Saved pulled changes locally (incremental): '
          '${encoded.length} pages, ${newAssets.length} assets, '
          '${deleted.length} deleted');
    } catch (e) {
      print('[Canvas] Failed to save pulled changes locally: $e');
      unawaited(
          CrashLogger.append('[Pull] local save of pulled pages FAILED: $e'));
      if (_core.state?.metadata.id == metadata.id) _save.pulledWriteFailed(e);
    }
  }
}
