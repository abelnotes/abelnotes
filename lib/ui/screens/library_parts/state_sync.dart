part of '../library_screen.dart';

extension _LibrarySync on _LibraryScreenV2State {
  void _scheduleBackgroundSync() {
    _bgSyncTimer?.cancel();
    // Encryption being switched elsewhere pauses sync: look again sooner,
    // a key-file version probe is all a paused tick costs.
    final e2e = ref.read(e2eControllerProvider).value;
    final paused = e2e.mode == E2eMode.locked ||
        e2e.mode == E2eMode.checking ||
        (e2e.mode == E2eMode.unlocked && e2e.state != E2eState.on);
    final interval = paused
        ? E2eController.recheckEvery
        : SyncThrift.thrifty
            ? _LibraryScreenV2State._bgSyncThriftyInterval
            : ref.read(notebookListProvider.notifier).serverUnreachable.value
                ? _LibraryScreenV2State._serverBackInterval
                : _LibraryScreenV2State._bgSyncInterval;
    _bgSyncTimer = Timer(interval, () async {
      await SyncThrift.refresh();
      await _backgroundSync();
      if (mounted && _bgSyncTimer != null) _scheduleBackgroundSync();
    });
  }

  /// One background sync tick. Skipped while a notebook is open (this screen
  /// stays mounted underneath the canvas route — syncing under the user's
  /// editing session is the canvas pull timer's job, not ours) and while
  /// local-only, where every server probe would just throw.
  Future<void> _backgroundSync() async {
    if (!mounted || _bgSyncInFlight) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    if (ref.read(remoteStoreProvider) == null) return;
    final notifier = ref.read(notebookListProvider.notifier);
    if (notifier.isSyncing.value) return; // a visible sync is already running
    _bgSyncInFlight = true;
    try {
      await notifier.refresh(showProgress: false);
      if (!mounted || notifier.serverUnreachable.value) return;
      await notifier.retryPendingUploads();
    } catch (e) {
      debugPrint('[Library] Background sync failed: $e');
    } finally {
      _bgSyncInFlight = false;
    }
  }

  /// Mirrors the cold-start sequence for a server connected mid-session:
  /// pull what's on the server, then push the local-only notebooks up.
  Future<void> _onServerConnected() async {
    final notifier = ref.read(notebookListProvider.notifier);
    await notifier.refresh();
    if (!mounted) return;
    try {
      await notifier.retryPendingUploads();
    } catch (_) {}
    if (!mounted) return;
    // The uploads flip sync_status/etag rows — reload so the cards drop
    // their "local only" badge without waiting for the next refresh.
    await notifier.refresh();
  }

  /// Runs a pending OS open request, if any, and clears it so a rebuild
  /// doesn't import the same notebook twice.
  void _consumePendingFileOpen() {
    if (!mounted) return;
    final pending = ref.read(fileOpenReceiverProvider);
    if (pending == null) return;
    // The editor owns the canvas while it is on top: opening the file now
    // would replace the notebook being edited. Wait until it is closed.
    if (ModalRoute.of(context)?.isCurrent != true) {
      if (!_fileOpenWaiting) {
        _fileOpenWaiting = true;
        _toast(AppLocalizations.of(context)
            .libOpenAfterClose(pending.path.split(RegExp(r'[\\/]')).last));
        _waitForLibraryThenOpen();
      }
      return;
    }
    ref.read(fileOpenReceiverProvider.notifier).consume();
    _openNotebookFilePath(pending.path);
  }

  /// A window opened from "Open in a new window" goes straight to its
  /// notebook.
  Future<void> _openLaunchNotebook() async {
    final id = await AppWindows.takeLaunchNotebook();
    if (id == null) return;
    final all = await _notebooksWhenLoaded();
    final entry = all.where((e) => e.metadata.id == id).firstOrNull;
    if (entry != null && mounted) await _openNotebook(entry);
  }

  Future<void> _waitForLibraryThenOpen() async {
    while (mounted && ModalRoute.of(context)?.isCurrent != true) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    _fileOpenWaiting = false;
    _consumePendingFileOpen();
  }

  /// Opens the notebook a tray action asked for (the editor takes it up from
  /// there and shows its Pages). Ignored while the editor is on top: it
  /// answers the request itself.
  Future<void> _consumeTrayNav(TrayNavRequest req) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final list = ref.read(notebookListProvider).valueOrNull ?? const [];
    final entry =
        list.where((e) => e.metadata.id == req.notebookId).firstOrNull;
    if (entry == null) {
      ref.read(pagesTrayNavProvider.notifier).state = null;
      return;
    }
    if (req.landing.isNotEmpty) {
      ref.read(pagesTrayProvider.notifier).landPages(req.landing);
    }
    await _openNotebook(entry);
    if (mounted && ref.read(pagesTrayNavProvider) == req) {
      ref.read(pagesTrayNavProvider.notifier).state = null;
    }
  }

  void _onSearchChanged(String v) {
    _set(() => _query = v);
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 200), _runSearch);
  }

  void _onIndexStatus() {
    if (mounted && _query.trim().length >= 2) _set(() {});
  }

  Future<void> _runSearch() async {
    final q = _query.trim();
    final seq = ++_searchSeq;
    if (q.length < 2) {
      if (_hits.isNotEmpty && mounted) _set(() => _hits = const []);
      return;
    }
    try {
      final service = ref.read(searchServiceProvider);
      bool stale() => !mounted || seq != _searchSeq;
      final hits = await service.search(q, limit: 200, titles: false);
      if (stale()) return;
      _set(() => _hits = hits);
      final likely = await service.likely(q, found: hits, stop: stale);
      if (likely != null && likely.isNotEmpty && !stale()) _set(() => _hits = [...hits, ...likely]);
    } catch (e) {
      debugPrint('[Library] search failed: $e');
    }
  }

  Future<void> _openHit(SearchHit h) async {
    final entry = (ref.read(notebookListProvider).valueOrNull ?? const [])
        .where((n) => n.metadata.id == h.notebookId)
        .firstOrNull;
    if (entry == null) return;
    final inPage = h.kind == SearchHitKind.text ||
        h.kind == SearchHitKind.math ||
        h.kind == SearchHitKind.pdf ||
        h.kind == SearchHitKind.ink;
    ref.read(pendingFindProvider.notifier).state =
        inPage ? (notebookId: h.notebookId, query: _query.trim()) : null;
    await _openNotebook(entry,
        startAt: (pageIndex: h.pageIndex, chapterId: h.chapterId));
  }

  Future<void> _openNotebook(NotebookEntry entry,
      {Rect? origin, ({int pageIndex, String? chapterId})? startAt}) async {
    ref.read(appSettingsProvider.notifier).markOpened(entry.metadata.id);
    try {
      await openNotebookAndNavigate(context, ref, entry,
          origin: origin, startAt: startAt);
      if (!mounted) return;
      // The 5-minute tick skips while a notebook is open, so a session spent
      // in the editor would otherwise never retry pending uploads.
      final notifier = ref.read(notebookListProvider.notifier);
      unawaited(notifier
          .refresh()
          .then((_) => notifier.retryPendingUploads())
          .catchError((Object _) {}));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                AppLocalizations.of(context)
                    .libErrorOpen(syncErrorText(AppLocalizations.of(context), e)))),
      );
    }
  }

  /// The library list, waiting for it on a cold start.
  Future<List<NotebookEntry>> _notebooksWhenLoaded() async {
    final now = ref.read(notebookListProvider).valueOrNull;
    if (now != null) return now;
    final done = Completer<List<NotebookEntry>>();
    final sub = ref.listenManual(notebookListProvider, (_, next) {
      if (done.isCompleted) return;
      if (next.hasValue) done.complete(next.value!);
      if (next.hasError) done.complete(const []);
    });
    try {
      return await done.future
          .timeout(const Duration(seconds: 10), onTimeout: () => const []);
    } finally {
      sub.close();
    }
  }

  /// A notebook handed to us by the OS (file association / command line).
  ///
  /// A notebook the user already has is OPENED, not imported: double-clicking
  /// your own file must not silently clone it. Importing stays the explicit
  /// in-app action, which always makes a copy.
  /// Shows a notebook file from outside read-only. Nothing reaches the
  /// library unless the user adds it: opening a file used to import it on
  /// the spot, a new copy every time the same file was opened.
  Future<void> _openNotebookFilePath(String path) async {
    final l10n = AppLocalizations.of(context);
    final name = path.split(RegExp(r'[\\/]')).last;
    final Uint8List bytes;
    final ({NotebookMetadata metadata, DocumentStructure document}) parsed;
    final NotebookContents contents;
    final syncService = ref.read(syncServiceProvider);
    try {
      bytes = await File(path).readAsBytes();
      SyncService.validateNotebookArchive(bytes, context: 'preview $name');
      if (syncService == null) throw StateError('no sync service');
      parsed = syncService.parseNotebookMetadata(bytes);
      contents = syncService.extractNotebookContents(bytes);
    } catch (e) {
      if (mounted) _toast(_notebookFileError(l10n, e));
      return;
    }
    final mine = await _findNotebookById(parsed.metadata.id);
    if (!mounted) return;

    // Its own id, so nothing keyed by notebook id can touch a library copy.
    final previewId = 'preview-${const Uuid().v4()}';
    try {
      await ref.read(canvasProvider.notifier).openNotebook(
            metadata: parsed.metadata.copyWith(id: previewId),
            document: parsed.document.copyWith(notebookId: previewId),
            pages: contents.pages,
            remotePath: '',
            assets: contents.assets,
            symbolLibraries: contents.symbolLibraries
                .map((j) => SymbolLibrary.fromJson(j))
                .toList(),
            preview: true,
          );
    } catch (e) {
      if (mounted) _toast(_notebookFileError(l10n, e));
      return;
    }
    if (!mounted) return;
    ref.read(notebookPreviewProvider.notifier).state =
        NotebookPreview(fileName: name, libraryCopyId: mine?.metadata.id);
    final choice = await Navigator.of(context).push<Object?>(
        MaterialPageRoute(builder: (_) => const EditorWithReference()));
    if (choice is EditorExit) await choice.save;
    if (!mounted) return;
    ref.read(notebookPreviewProvider.notifier).state = null;
    if (choice == PreviewChoice.addToLibrary) {
      await _importNotebookBytes(bytes, name);
    } else if (choice == PreviewChoice.openLibraryCopy && mine != null) {
      await _openNotebook(mine);
    }
  }

  /// Brings down a notebook that is only listed here, saying so meanwhile.
  /// False, with the reason shown, when it can't.
  Future<bool> _fetchForUse(NotebookEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(
        content: Text(l10n.setReloadInProgress(entry.metadata.title)),
        duration: const Duration(minutes: 10)));
    try {
      await ref.read(notebookListProvider.notifier).keepOnDevice(entry);
      messenger.clearSnackBars();
      return true;
    } catch (e) {
      messenger.clearSnackBars();
      messenger.showSnackBar(SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(e is NoLocalCopyOfflineException
              ? l10n.nbNoLocalCopyOffline
              : isServerUnreachable(e)
                  ? l10n.nbServerDown
                  : e is NotebookHalfUploadedException
                      ? l10n.nbHalfUploaded(e.missing)
                      : l10n.nbOpenFailed('$e'))));
      return false;
    }
  }
}
