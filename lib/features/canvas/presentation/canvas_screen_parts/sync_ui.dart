part of '../canvas_screen.dart';

extension _CanvasScreenSyncUi on _CanvasScreenState {
  void _watchForLassoCleared() {
    _lassoClearedSub = ref.listenManual<LassoSelection?>(
      canvasProvider.select((s) => s?.lassoSelection),
      (prev, next) {
        if (prev == null || next != null) return;
        // The barrel-driven lasso intentionally stays active while a selection
        // is visible (see the barrel-up handlers). When the user finally
        // deselects, fall back to the tool they had before the barrel press.
        // Two independent barrel mechanisms: the native (Windows) bridge and
        // the event-buttons (Linux/desktop) override.
        if (_ptr.activeNativeBarrel == null &&
            _ptr.nativeBarrelPreviousTool != null) {
          final tool = _ptr.nativeBarrelPreviousTool!;
          _ptr.nativeBarrelPreviousTool = null;
          ref.read(canvasProvider.notifier).setTool(tool);
        } else if (!_ptr.barrelButtonOverride &&
            _ptr.barrelButtonPreviousTool != null) {
          final tool = _ptr.barrelButtonPreviousTool!;
          _ptr.barrelButtonPreviousTool = null;
          ref.read(canvasProvider.notifier).setTool(tool);
        }
      },
    );
  }

  /// Waits for the notebook to finish loading, then runs any pending share
  /// import (files dropped in via the Android/iOS share sheet). Fires once.
  ///
  /// Listens to a narrow select instead of the full state so the callback
  /// doesn't run 60×/s during pan/zoom.
  void _watchForPendingImport() {
    bool handled = false;
    // The id of the loaded notebook, null until its current page is there:
    // canvasProvider is global and may still hold the previous notebook.
    _pendingImportSub = ref.listenManual<String?>(
      canvasProvider
          .select((s) => s?.currentPage == null ? null : s!.metadata.id),
      (_, loadedId) {
        if (handled || loadedId == null) return;
        final pending = ref.read(pendingImportProvider);
        if (pending == null) return;
        if (pending.notebookId != null && pending.notebookId != loadedId) {
          return;
        }
        handled = true;
        // After the frame: this can fire from initState, where a provider
        // must not be written.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ref.read(pendingImportProvider.notifier).state = null;
          if (ref.read(canvasProvider)?.metadata.id != loadedId) return;
          _runPendingImport(pending);
        });
      },
      // The notebook is often loaded before this screen is pushed.
      fireImmediately: true,
    );
  }

  Future<void> _runPendingImport(PendingImport pending) async {
    if (!mounted) return;
    final notifier = ref.read(canvasProvider.notifier);
    if (pending.newChapterTitle != null &&
        pending.newChapterTitle!.isNotEmpty) {
      notifier.addChapter(pending.newChapterTitle!);
      // The chapter switch rebuilds the page view; let it settle before the
      // import opens its dialog.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    } else if (pending.targetChapterId != null) {
      await notifier.setActiveChapter(pending.targetChapterId);
      if (!mounted) return;
      // Imported pages follow the chapter's last page.
      final last = ref
              .read(canvasProvider)
              ?.document
              .pages
              .lastIndexWhere((p) => p.chapterId == pending.targetChapterId) ??
          -1;
      if (pending.atEnd && last >= 0) await notifier.goToPage(last);
    } else if (pending.atEnd) {
      final count = ref.read(canvasProvider)?.pageCount ?? 0;
      if (count > 0) await notifier.goToPage(count - 1);
    }
    for (final path in pending.filePaths) {
      if (!mounted) break;
      try {
        final file = io.File(path);
        if (!await file.exists()) {
          debugPrint('[Canvas] Pending import: no file at $path');
          continue;
        }
        final bytes = await file.readAsBytes();
        if (!mounted) break;
        final name = path.split(io.Platform.pathSeparator).last;
        final state = ref.read(canvasProvider);
        final pg = state?.currentPage;
        final center = pg == null
            ? const Offset(100, 100)
            : Offset(pg.width / 2, pg.height / 2);
        if (name.toLowerCase().endsWith('.pdf')) {
          await _pdfImport.insertPdf(bytes, name, center);
        } else {
          _insertImage(bytes, name, center);
          // For multiple shared images, give each its own page.
          if (pending.filePaths.length > 1 && path != pending.filePaths.last) {
            notifier.addPage();
          }
        }
      } catch (e) {
        debugPrint('[Canvas] Pending import failed for $path: $e');
      }
    }
  }

  /// The window writing the mirrored notebook saved: show its new state.
  void _onOtherWindowSaved(String id) {
    if (ref.read(windowMirrorProvider) != id) return;
    _mirrorReload?.cancel();
    _mirrorReload =
        Timer(const Duration(milliseconds: 400), () => _reloadMirror(id));
  }

  Future<void> _reloadMirror(String id) async {
    if (!mounted) return;
    final st = ref.read(canvasProvider);
    if (st == null) return;
    final notifier = ref.read(canvasProvider.notifier);
    try {
      if (await notifier.refreshMirror()) return;
      if (!mounted || ref.read(windowMirrorProvider) != id) return;
      await showMirror(notifier, ref.read(fileServiceProvider),
          ref.read(syncServiceProvider), id,
          as: st.metadata.id,
          page: st.currentPageIndex,
          chapter: st.activeChapterId);
    } catch (e) {
      debugPrint('[Canvas] mirror reload failed: $e');
    }
  }

  void _startAutoSave() {
    // Listen to canvas state: every transition into `isDirty=true` bumps the
    // debounce timer. This saves after [_CanvasScreenState._autoSaveIdle] of inactivity, with a
    // cap of [_CanvasScreenState._autoSaveMaxDelay] per burst.
    //
    // Subscribes to `isDirty` only — not the whole state — so the callback
    // doesn't get invoked 60×/s during pan/zoom (each panOffset state.copyWith
    // would otherwise fire the listener even though dirty was unchanged,
    // costing real CPU on a 215-page notebook just to cancel + recreate
    // Timers that nobody needed touched).
    _autoSaveSub = ref.listenManual<bool>(
      canvasProvider.select((s) => s?.isDirty ?? false),
      (_, isDirty) {
        if (!isDirty) {
          // Clean state; cancel any pending save.
          _wasDirty = false;
          _autoSaveDebounce?.cancel();
          _autoSaveMaxWait?.cancel();
          return;
        }
        // Dirty: restart idle timer, start max-wait on first dirty of burst.
        _autoSaveDebounce?.cancel();
        _autoSaveDebounce = Timer(_CanvasScreenState._autoSaveIdle, _triggerAutoSave);
        if (!_wasDirty) {
          _autoSaveMaxWait?.cancel();
          _autoSaveMaxWait = Timer(_CanvasScreenState._autoSaveMaxDelay, _triggerAutoSave);
        }
        _wasDirty = true;
      },
    );
  }

  void _triggerAutoSave() {
    final state = ref.read(canvasProvider);
    if (state == null || !state.isDirty) return;
    // Defer the save while a stroke is mid-flight OR an eraser drag is
    // in progress. _saveInner does enough sync work (state.copyWith,
    // setState in the canvas chrome) plus a 50 MB ZIP rebuild via
    // compute() to drop many frames — a >1.2 s eraser drag would
    // otherwise stall mid-gesture. eraserCursorPos is non-null only
    // between pointer-down and pointer-up on an eraser tool, so it's
    // the right signal. Save fires the moment the pen/eraser lifts,
    // when the next dirty transition re-arms the debounce.
    if (_ptr.activeStroke.isActive || state.eraserCursorPos != null) {
      _autoSaveDebounce?.cancel();
      _autoSaveDebounce =
          Timer(const Duration(milliseconds: 600), _triggerAutoSave);
      return;
    }
    if (_isSaving) {
      // The running save may wait minutes on the network: keep the disk
      // current meanwhile and come back, instead of dropping this tick.
      unawaited(ref.read(canvasProvider.notifier).persistLocalNow());
      _autoSaveDebounce?.cancel();
      _autoSaveDebounce =
          Timer(const Duration(milliseconds: 1500), _triggerAutoSave);
      return;
    }
    _save(silent: true);
  }

  /// A save that leaves the notebook dirty (a guard held it back, the lock
  /// timed out) produces no clean-to-dirty edge, so nothing would ever
  /// autosave again: schedule the next attempt here.
  void _rearmAutoSaveIfStillDirty() {
    if (!mounted || _closing) return;
    final dirty = ref.read(canvasProvider)?.isDirty ?? false;
    if (!dirty) {
      _stuckSaves = 0;
      return;
    }
    _stuckSaves++;
    final secs = (2 * (1 << (_stuckSaves - 1).clamp(0, 4))).clamp(2, 30);
    _autoSaveDebounce?.cancel();
    _autoSaveDebounce = Timer(Duration(seconds: secs), _triggerAutoSave);
  }

  void _onLocalSaveError() {
    if (!mounted) return;
    final err = _localErrorSource?.value;
    if (err == null) {
      _localErrorBar?.close();
      _localErrorBar = null;
      return;
    }
    if (_localErrorBar != null) return;
    final l10n = AppLocalizations.of(context);
    final bar = ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isOutOfSpace(err)
          ? l10n.csLocalSaveFailedNoSpace
          : l10n.csLocalSaveFailed),
      duration: const Duration(days: 1),
      showCloseIcon: true,
    ));
    _localErrorBar = bar;
    bar.closed.then((_) {
      if (identical(_localErrorBar, bar)) _localErrorBar = null;
    });
  }

  Future<void> _save({bool silent = false}) async {
    if (_isSaving) {
      // Coalesce: let the caller await the already-running save so guards
      // like _onWillPop don't race ahead and prompt while a save is still
      // in flight.
      final inFlight = _saveInFlight;
      if (inFlight != null) await inFlight;
      return;
    }
    _isSaving = true;
    final completer = Completer<void>();
    _saveInFlight = completer.future;
    try {
      await ref.read(canvasProvider.notifier).save();
      // Only say 'Salvato!' if the save actually cleared the dirty flag.
      // If state.isDirty is still true, _saveInner aborted silently (most
      // often: pre-save guard #2 fired because document references pages
      // whose data isn't in memory — a pull is now healing that). Tell
      // the user the truth so they don't think their work was saved when
      // it's still pending.
      if (!mounted) return;
      final stillDirty = ref.read(canvasProvider)?.isDirty ?? false;
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(stillDirty
                ? AppLocalizations.of(context).csSyncInProgress
                : AppLocalizations.of(context).csSaved),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted && !silent) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                AppLocalizations.of(context).csErrorGeneric(e.toString()))));
      }
    } finally {
      _isSaving = false;
      _saveInFlight = null;
      completer.complete();
      _rearmAutoSaveIfStillDirty();
    }
  }

  void _leavePreview(PreviewChoice choice) {
    _closing = true;
    final notifier = ref.read(canvasProvider.notifier);
    Navigator.of(context).pop(choice);
    unawaited(notifier.closeNotebook());
  }

  Future<bool> _onWillPop() async {
    if (_leaving) return false;
    _leaving = true;
    try {
      return await _leave();
    } finally {
      if (!_popped) _leaving = false;
    }
  }

  /// A moved or resized selection reaches the page only when dropped: write it
  /// before the page goes to disk. Not while a finger still drags it.
  void _bakeSelection() {
    if (_ptr.lassoTransform.isActive) return;
    ref.read(canvasProvider.notifier).applySelectionTransform();
  }

  /// The window's close button. False when the disk refused the changes: the
  /// window stays and asks, as on the way back to the library.
  Future<bool> _saveForWindowClose() async {
    final editor = ref.read(canvasProvider.notifier);
    if (!mounted || ref.read(canvasProvider) == null || editor.isPreview) {
      return true;
    }
    if (_closing) {
      // Left already: its last save may still be running.
      await editor.persistLocalNow();
      return true;
    }
    _ptr.flushDeferredCommit();
    _bakeSelection();
    if (!await editor.persistLocalNow()) {
      unawaited(_onWillPop());
      return false;
    }
    // Nobody sees the window any more, so the upload gets a moment. What does
    // not make it goes up from the other window or at the next start.
    await editor
        .flushPendingWork(abandonPull: true)
        .timeout(const Duration(seconds: 5), onTimeout: () {})
        .catchError((Object e) => debugPrint('[Canvas] closing: $e'));
    return true;
  }

  Future<bool> _leave() async {
    // Mark closing so didChangeAppLifecycleState doesn't fire a parallel
    // save if the OS backgrounds the app during the pop dialog.
    _closing = true;
    // A save in flight is not waited for: it may sit behind the network for
    // minutes, and the disk write below answers the only question here.
    if (!mounted) return false;
    _ptr.flushDeferredCommit();
    _bakeSelection();
    final editor = ref.read(canvasProvider.notifier);
    // Checked even when nothing is dirty: a write that failed after the
    // upload went through leaves the notebook clean but the disk behind.
    // A preview writes nothing, so it has nothing to lose.
    if (ref.read(canvasProvider) != null && !editor.isPreview) {
      // On disk already: the upload finishes in the background flush below,
      // so there is nothing to ask. Ask only when the disk refused it.
      var onDisk = await editor.persistLocalNow();
      while (!onDisk) {
        if (!mounted) return false;
        final result = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(AppLocalizations.of(ctx).csUnsavedChangesTitle),
            content: Text(AppLocalizations.of(ctx).csUnsavedLocalBody),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, 'discard'),
                  child: Text(AppLocalizations.of(ctx).csDiscard)),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, 'cancel'),
                  child: Text(AppLocalizations.of(ctx).csCancel)),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, 'retry'),
                  child: Text(AppLocalizations.of(ctx).csRetrySave)),
            ],
          ),
        );
        // Tapping outside the dialog chose nothing: stay, like Cancel.
        if (result == null || result == 'cancel') {
          _closing = false;
          return false;
        }
        if (result == 'discard') {
          editor.discardUnsavedEdits();
          break;
        }
        onDisk = await editor.persistLocalNow();
      }
      if (!mounted) return false;
    }
    // Fast-close flow: closeNotebook() drains pending pulls, pulled saves
    // and uploads, then tears the canvas down. It is NOT awaited before
    // popping: on a slow network that takes seconds or more, and back must
    // not wait on a spinner. Its future goes to the route, wrapped in
    // [EditorExit]: the opener awaits it before the library refreshes (no
    // stale "1 pagina" card), and the next notebook opens after it.
    final notifier = ref.read(canvasProvider.notifier);
    final closing = notifier.closeNotebook();
    if (mounted) {
      _popped = true;
      Navigator.of(context).pop(EditorExit(closing));
    }
    return false; // already popped above — don't pop again
  }

  void _toast(String message,
      {Duration duration = const Duration(milliseconds: 1400)}) {
    if (!mounted) return;
    _busySnack = null;
    // Clear, not hide: a queued busy line would show after this result.
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: duration,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// A result worth reading (why nothing changed): stays a little longer.
  void _note(String message) =>
      _toast(message, duration: const Duration(seconds: 4));

  void _busy(String message) {
    // One busy line per run: replacing it queued the next behind its exit.
    if (!mounted || _busySnack != null) return;
    final messenger = ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..removeCurrentSnackBar();
    final c =
        _busySnack = messenger.showSnackBar(busySnackBar(context, message));
    c.closed.then((_) {
      if (identical(_busySnack, c)) _busySnack = null;
    });
  }

  void _endBusy() {
    if (_busySnack == null || !mounted) return;
    _busySnack = null;
    ScaffoldMessenger.of(context).clearSnackBars();
  }
}
