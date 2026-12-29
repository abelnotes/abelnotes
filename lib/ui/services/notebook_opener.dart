import 'dart:async';
import 'package:abelnotes/core/services/app_windows.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:abelnotes/ui/primitives/hw_open_route.dart';
import 'package:abelnotes/ui/primitives/sync_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/services/server_reach.dart';
import 'package:abelnotes/core/providers/canvas/store_open.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/features/canvas/presentation/canvas_screen.dart';
import 'package:abelnotes/features/canvas/presentation/notebook_preview.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';
import 'package:abelnotes/ui/primitives/hw_progress.dart';
import 'package:abelnotes/features/review/review_prompt.dart';

/// True while an open is between "loader shown" and "CanvasScreen pushed".
///
/// Opening is slow enough to be tapped twice (loading + parsing, and on a
/// fresh notebook the create that precedes it), and every extra tap used to
/// push its own CanvasScreen. Two editors on the stack is how the user got
/// trapped: back popped the top one, `closeNotebook()` nulled the shared
/// canvasProvider, and the second editor underneath rebuilt into the
/// "no notebook open" fallback with nothing left to open.
///
/// Cancel releases it at once (the stale call may sit minutes in a download),
/// and a generation token keeps that stale call from touching the canvas or
/// navigator when it finally resumes.
///
/// An editor the user left keeps the canvas until its save lands, which can
/// take minutes on a slow server. A tap meanwhile is not dropped: the new
/// open takes over the guard and waits for [pendingLeave] first.
@visibleForTesting
class OpenGate {
  int _gen = 0;
  bool _busy = false;
  int? _leftToken;
  Future<void>? _leftSave;

  /// A token for the new open, or null when one is already in flight.
  int? begin() {
    if (_busy && _leftToken != _gen) return null;
    _busy = true;
    return ++_gen;
  }

  bool get inUse => _busy || _leftSave != null;

  /// The save of the editor last left, while it runs.
  Future<void>? get pendingLeave => _leftSave;

  /// The editor of [token] was left; [save] is its save, still running.
  void left(int token, Future<void> save) {
    if (token != _gen) return;
    _leftToken = token;
    final f = _leftSave = save.catchError((Object _) {});
    f.whenComplete(() {
      if (!identical(_leftSave, f)) return;
      _leftSave = null;
      _leftToken = null;
    });
  }

  /// True while [token] is the open the user is still waiting for.
  bool isCurrent(int token) => _busy && token == _gen;

  /// Releases the guard and invalidates [token].
  void cancel(int token) {
    if (token != _gen) return;
    _busy = false;
    _gen++;
  }

  /// True when [token] was cancelled and no newer open started since.
  bool cancelledWithoutSuccessor(int token) => !_busy && _gen == token + 1;

  void end(int token) {
    if (token == _gen) _busy = false;
  }
}

final _openGate = OpenGate();

/// A notebook is opening, open, or still saving after being left.
bool get notebookInUse => _openGate.inUse;

/// Opens a notebook: loads it (local first, server fallback), populates
/// canvasProvider, then pushes the editor screen. Mirrors the legacy
/// flow so the new UI inherits all the corruption-recovery logic.
/// With [origin] (the tapped cover, global coords) the editor grows out of
/// it and closes back into it. [startAt] opens on that page instead of the
/// one last left open (a search hit): the same saved position every open path
/// restores from.
Future<void> openNotebookAndNavigate(
  BuildContext context,
  WidgetRef ref,
  NotebookEntry entry, {
  Rect? origin,
  ({int pageIndex, String? chapterId})? startAt,
  void Function(Route<Object?> editor)? onEditorPushed,
}) async {
  final token = _openGate.begin();
  if (token == null) return;
  final id = entry.metadata.id;
  try {
    // Android multi-window: two editors on one notebook would overwrite each
    // other's saves, since their locks don't reach across windows.
    if (!await AppWindows.claim(id)) {
      // Shown read-only instead, kept up to date by the window writing it.
      if (context.mounted) await _openMirror(context, ref, entry);
      return;
    }
    try {
      if (startAt != null) await _saveStartPosition(id, startAt);
      if (!context.mounted) return;
      await _openNotebookAndNavigate(
          context, ref, entry, origin, token, onEditorPushed);
    } finally {
      // The editor has closed, or never opened.
      unawaited(AppWindows.release(id));
    }
  } finally {
    _openGate.end(token);
  }
}

/// Another window has [entry] open for writing: show it here read-only.
/// Its own id, so nothing keyed by the notebook's id touches the real one.
Future<void> _openMirror(
    BuildContext context, WidgetRef ref, NotebookEntry entry) async {
  final l10n = AppLocalizations.of(context);
  try {
    final c = await readNotebookReadOnly(ref.read(fileServiceProvider),
        ref.read(syncServiceProvider), entry.metadata.id);
    final mirrorId = 'mirror-${const Uuid().v4()}';
    await ref.read(canvasProvider.notifier).openNotebook(
          metadata: c.metadata.copyWith(id: mirrorId),
          document: c.document.copyWith(notebookId: mirrorId),
          pages: c.pages,
          remotePath: '',
          assets: c.assets,
          symbolLibraries:
              c.symbolLibraries.map((j) => SymbolLibrary.fromJson(j)).toList(),
          preview: true,
        );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.nbOpenFailed('$e'))));
    }
    return;
  }
  if (!context.mounted) return;
  ref.read(windowMirrorProvider.notifier).state = entry.metadata.id;
  try {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const EditorWithReference()));
  } finally {
    ref.read(windowMirrorProvider.notifier).state = null;
  }
}

Future<void> _saveStartPosition(
    String id, ({int pageIndex, String? chapterId}) at) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_page_$id', at.pageIndex);
    if (at.chapterId != null) {
      await prefs.setString('last_chapter_$id', at.chapterId!);
    } else {
      await prefs.remove('last_chapter_$id');
    }
  } catch (_) {}
}

Route<Object?> _editorRoute(Rect? origin, NotebookEntry entry) => origin == null
    ? MaterialPageRoute(builder: (_) => const EditorWithReference())
    : HwOpenRoute(
        builder: (_) => const EditorWithReference(),
        origin: origin,
        cover: NotebookCover(
          color: Color(entry.metadata.coverColor),
          title: entry.metadata.title,
          texture: coverTextureFor(entry.metadata.paperType),
          style: CoverStyle.fromKey(entry.metadata.coverStyle),
          width: origin.width,
          height: origin.height,
        ));

Future<void> _openNotebookAndNavigate(
  BuildContext context,
  WidgetRef ref,
  NotebookEntry entry,
  Rect? origin,
  int token,
  void Function(Route<Object?> editor)? onEditorPushed,
) async {
  final l10n = AppLocalizations.of(context);
  // A download from an unreachable server can take minutes: the user may
  // walk away from it. System back is blocked because the pop below would
  // then close the library instead of the loader.
  var loaderOpen = true;
  void dismissLoader() {
    if (!loaderOpen) return;
    loaderOpen = false;
    Navigator.of(context).pop();
  }

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (dctx) => PopScope(
      canPop: false,
      child: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              OpenProgress(
                  progress:
                      ref.read(notebookListProvider.notifier).fetchProgress,
                  id: entry.metadata.id),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  _openGate.cancel(token);
                  loaderOpen = false;
                  Navigator.of(dctx).pop();
                },
                child: Text(l10n.libCancel),
              ),
            ]),
          ),
        ),
      ),
    ),
  );

  /// After an await: true when the user cancelled. Only closes the canvas if
  /// no newer open took over, which would replace it itself.
  Future<bool> abandoned() async {
    if (_openGate.isCurrent(token)) return false;
    if (_openGate.cancelledWithoutSuccessor(token)) {
      await ref.read(canvasProvider.notifier).closeNotebook();
    }
    return true;
  }

  /// Shows the editor, until it is closed and its save has landed. Leaving
  /// it lets the next open start at once, queued behind that save.
  var left = false;
  Future<void> untilClosed(Route<Object?> editor) async {
    final canvas = ref.read(canvasProvider.notifier);
    final strokesBefore = canvas.strokesCommitted;
    final pushed = Navigator.of(context).push(editor);
    onEditorPushed?.call(editor);
    final result = await pushed;
    left = true;
    if (result is EditorExit) {
      _openGate.left(token, result.save);
      await result.save;
    }
    // Back in the library: the one calm moment for the Play review sheet.
    unawaited(ReviewPrompter.app
        ?.onEditorClosed(drewStrokes: canvas.strokesCommitted > strokesBefore));
  }

  try {
    // The notebook left just before still owns the canvas until it saved.
    final previous = _openGate.pendingLeave;
    if (previous != null) {
      await previous;
      if (!_openGate.isCurrent(token) || !context.mounted) return;
    }
    final syncService = ref.read(syncServiceProvider);
    final fileService = ref.read(fileServiceProvider);

    const kLazyThresholdBytes = 512 * 1024;
    const kLazyThresholdPages = 15;

    // ── Fast path: load straight from the loose store ──
    //
    // The loose store is the local source of truth after migration. Reading +
    // parsing it on a background isolate (with synchronous reads) avoids the
    // ~1700 sequential async file-read round-trips that, on the open-time
    // congested main event loop, took 10-20 s on 300-700 page notebooks — and
    // avoids the old "assemble the whole notebook into a ZIP then decode it
    // again" round trip entirely.
    // Page residency: only the pages around the start come into memory.
    // An unreadable store skips the whole-store load below and goes to the
    // legacy-file / server recovery.
    var windowedTried = false;
    if (syncService != null &&
        CanvasNotifier.pageResidency &&
        // An imported or restored notebook is unpacked first, so it too opens
        // with only the pages in view.
        await fileService.ensureLooseStore(entry.metadata.id)) {
      windowedTried = true;
      final id = entry.metadata.id;
      final prefs = await SharedPreferences.getInstance();
      if (await abandoned()) return;
      final ok = await openStoreWindowed(
          ref.read(canvasProvider.notifier), syncService, fileService, id,
          remotePath: entry.remotePath,
          savedChapter: prefs.getString('last_chapter_$id'),
          savedPage: prefs.getInt('last_page_$id') ?? 0);
      if (ok) {
        if (await abandoned() || !context.mounted) return;
        dismissLoader();
        await untilClosed(_editorRoute(origin, entry));
        return;
      }
    }

    if (syncService != null && !windowedTried) {
      final dir = fileService.notebookStoreDir(entry.metadata.id);
      final id = entry.metadata.id;
      // The whole notebook loads in the background; the page it opens on
      // comes first, so the editor appears on it while the rest arrives.
      final full = syncService.loadLooseStoreFromDisk(dir);
      LooseStoreStart? start;
      try {
        final prefs = await SharedPreferences.getInstance();
        start = await syncService.loadLooseStoreStart(dir,
            prefs.getString('last_chapter_$id'), prefs.getInt('last_page_$id') ?? 0);
      } catch (_) {}
      if (start != null) {
        if (await abandoned()) return;
        final notifier = ref.read(canvasProvider.notifier);
        await notifier.showLoadingSnapshot(
          metadata: start.metadata,
          document: start.document,
          pages: start.pages,
          assets: start.assets,
          chapterId: start.chapterId,
          pageIndex: start.pageIndex,
          remotePath: entry.remotePath,
        );
        if (await abandoned() || !context.mounted) return;
        dismissLoader();
        final editor = untilClosed(_editorRoute(origin, entry));
        final data = await full;
        // The user may have left the editor meanwhile.
        if (left || !notifier.isLoadingSnapshotOf(id)) {
          await editor;
          return;
        }
        if (data != null &&
            !(data.pages.isEmpty && data.document.pages.isNotEmpty)) {
          await notifier.openNotebook(
            metadata: data.metadata,
            document: data.document,
            pages: data.pages,
            remotePath: entry.remotePath,
            assets: data.assets,
            symbolLibraries: data.symbolLibraries.isNotEmpty
                ? data.symbolLibraries
                    .map((j) => SymbolLibrary.fromJson(j))
                    .toList()
                : null,
          );
          await editor;
          return;
        }
        // A page did not parse: leave the opening page and recover below,
        // as an open without it would.
        await notifier.closeNotebook();
        if (!left && context.mounted) Navigator.of(context).pop();
        await editor;
        if (!context.mounted) return;
      }
      final data = start == null ? await full : null;
      if (data != null) {
        final corrupted =
            data.pages.isEmpty && data.document.pages.isNotEmpty;
        if (!corrupted) {
          if (await abandoned()) return;
          await ref.read(canvasProvider.notifier).openNotebook(
                metadata: data.metadata,
                document: data.document,
                pages: data.pages,
                remotePath: entry.remotePath,
                assets: data.assets,
                symbolLibraries: data.symbolLibraries.isNotEmpty
                    ? data.symbolLibraries
                        .map((j) => SymbolLibrary.fromJson(j))
                        .toList()
                    : null,
              );

          if (await abandoned() || !context.mounted) return;
          dismissLoader();
          await untilClosed(_editorRoute(origin, entry));
          return;
        }
        // Corrupted loose store (no pages but document expects them) — fall
        // through to the legacy-file / server-download recovery below.
      }
    }

    Uint8List? localData = await fileService.readNotebookFile(entry.metadata.id);

    if (localData != null && syncService != null) {
      SyncService.validateNotebookArchive(localData,
          context: 'open ${entry.metadata.title}');
      final parsed = syncService.parseNotebookMetadata(localData);
      final isLarge = localData.lengthInBytes > kLazyThresholdBytes ||
          parsed.document.pages.length > kLazyThresholdPages;

      // Single-pass extraction: pages + assets + symbols in one ZIP walk
      // (and one isolate hop for large notebooks) instead of three
      // separate decodes / two isolate spawns of the same buffer.
      final contents = isLarge
          ? await syncService.extractNotebookContentsIsolated(localData)
          : syncService.extractNotebookContents(localData);
      final pages = contents.pages;
      final assets = contents.assets;
      final symbols = contents.symbolLibraries;

      final corrupted = pages.isEmpty && parsed.document.pages.isNotEmpty;
      if (!corrupted) {
        if (await abandoned()) return;
        await ref.read(canvasProvider.notifier).openNotebook(
              metadata: parsed.metadata,
              document: parsed.document,
              pages: pages,
              remotePath: entry.remotePath,
              assets: assets,
              symbolLibraries: symbols.isNotEmpty
                  ? symbols.map((j) => SymbolLibrary.fromJson(j)).toList()
                  : null,
            );

        if (await abandoned() || !context.mounted) return;
        dismissLoader();
        await untilClosed(_editorRoute(origin, entry));
        return;
      }
    }

    if (syncService == null || syncService.isOffline) {
      throw NoLocalCopyOfflineException();
    }

    // Opening it is the user asking for it back: fetchToDevice clears the
    // "not on this device" flag once it is stored.
    final result = await ref
        .read(notebookListProvider.notifier)
        .fetchToDevice(entry.metadata.id, entry.remotePath);

    if (await abandoned()) return;
    if (result.pages.isEmpty && result.document.pages.isNotEmpty) {
      // Page residency: the download went straight to disk.
      final prefs = await SharedPreferences.getInstance();
      final id = entry.metadata.id;
      final ok = await openStoreWindowed(
          ref.read(canvasProvider.notifier),
          syncService,
          fileService,
          id,
          remotePath: entry.remotePath,
          savedChapter: prefs.getString('last_chapter_$id'),
          savedPage: prefs.getInt('last_page_$id') ?? 0);
      if (!ok) throw const FormatException('downloaded store unreadable');
    } else {
      await ref.read(canvasProvider.notifier).openNotebook(
            metadata: result.metadata,
            document: result.document,
            pages: result.pages,
            remotePath: entry.remotePath,
            assets: result.assets,
            symbolLibraries: result.symbolLibraries.isNotEmpty
                ? result.symbolLibraries
                    .map((j) => SymbolLibrary.fromJson(j))
                    .toList()
                : null,
          );
    }

    if (await abandoned() || !context.mounted) return;
    dismissLoader();
    await untilClosed(_editorRoute(origin, entry));
  } catch (e) {
    if (!context.mounted || !_openGate.isCurrent(token)) return;
    dismissLoader();
    // Typed exceptions carry no user-facing text: localize them here, at the
    // point of display. Everything else falls back to the generic message.
    final String message;
    if (e is NoLocalCopyOfflineException) {
      message = l10n.nbNoLocalCopyOffline;
    } else if (isServerUnreachable(e)) {
      message = l10n.nbServerDown;
    } else if (e is FormatTooNewException) {
      message = l10n.cvFormatTooNew(e.fileVersion, e.supportedVersion);
    } else if (e is FormatException ||
        e is CorruptedArchiveException ||
        e is TypeError) {
      debugPrint('[NotebookOpener] corrupt notebook ${entry.metadata.id}: $e');
      message = l10n.qlOpenCorrupt;
    } else {
      message = l10n.nbOpenFailed('$e');
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 6)),
    );
  }
}

/// The spinner of an opening notebook, or a bar with how far its download is
/// when this device does not hold it yet.
@visibleForTesting
class OpenProgress extends StatelessWidget {
  const OpenProgress({super.key, required this.progress, required this.id});
  final ValueListenable<Map<String, ({int done, int total})>> progress;
  final String id;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder(
      valueListenable: progress,
      builder: (context, all, _) {
        final p = all[id];
        if (p == null) {
          return Column(mainAxisSize: MainAxisSize.min, children: [
            const HwSpinner(),
            const SizedBox(height: 16),
            Text(l10n.nbOpeningNotebook),
          ]);
        }
        final listed = p.total > 0;
        final small = Theme.of(context).textTheme.bodySmall;
        return SizedBox(
          width: 240,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(l10n.nbDownloadingNotebook, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(l10n.nbNotOnDeviceYet,
                textAlign: TextAlign.center, style: small),
            const SizedBox(height: 16),
            // Full but still storing: back to the moving one.
            HwProgressBar(
                minHeight: 6,
                value: listed && p.done < p.total ? p.done / p.total : null),
            const SizedBox(height: 8),
            // Always there, so the card keeps its size.
            Text(listed ? '${p.done} / ${p.total}' : '', style: small),
          ]),
        );
      },
    );
  }
}


