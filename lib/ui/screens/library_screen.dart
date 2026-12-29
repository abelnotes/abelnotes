import 'dart:async';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:abelnotes/features/search/search_providers.dart';
import 'package:abelnotes/ui/services/pick_files.dart';
import 'package:flutter/foundation.dart'
    show compute, debugPrint, kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/features/e2e/e2e_ui.dart';
import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/ui/screens/backup_nudge.dart';
import 'package:abelnotes/ui/screens/support_nudge.dart';
import 'package:abelnotes/ui/screens/default_notebook_title.dart';
import 'package:abelnotes/features/reference/reference_pane.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/app_mode_provider.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/providers/auth_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/services/thumbnail_service.dart';
import 'package:abelnotes/core/services/file_open_receiver.dart';
import 'package:abelnotes/core/services/server_reach.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/shared/models/notebook_format.dart'
    show DocumentStructure, NotebookMetadata;
import 'package:abelnotes/features/canvas/presentation/canvas_screen.dart';
import 'package:abelnotes/features/canvas/presentation/notebook_preview.dart';
import 'package:abelnotes/core/services/sync_thrift.dart';
import 'package:abelnotes/core/platform/io.dart';
import 'package:abelnotes/core/services/app_windows.dart';

import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/data/import_service.dart';
import 'package:abelnotes/features/import/data/notion_importer.dart';
import 'package:abelnotes/features/import/data/obsidian_importer.dart';
import 'package:abelnotes/features/import/data/onenote_importer.dart';
import 'package:abelnotes/features/import/data/samsung_notes_importer.dart';
import 'package:abelnotes/features/import/data/squid/squid_batch.dart';
import 'package:abelnotes/features/import/data/squid/squid_note_reader.dart';
import 'package:abelnotes/features/import/presentation/import_messages.dart';
import 'package:abelnotes/features/import/presentation/import_progress_dialog.dart';
import 'package:abelnotes/features/import/presentation/import_report_dialog.dart';
import 'package:abelnotes/core/platform/touch_platform.dart';
import 'package:abelnotes/features/import/presentation/import_source_sheet.dart';
import 'package:abelnotes/features/import/presentation/shared_import_sheet.dart';
import 'package:abelnotes/core/providers/pending_import_provider.dart';
import 'package:abelnotes/core/services/share_receiver.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/screens/settings_screen.dart';
import 'package:abelnotes/ui/screens/trash_screen.dart';
import 'package:abelnotes/shared/utils/relative_time.dart';
import 'package:abelnotes/shared/utils/text_fold.dart';
import 'package:abelnotes/ui/services/file_export.dart';
import 'package:abelnotes/ui/services/notebook_opener.dart';
import 'package:abelnotes/ui/primitives/page_size_picker.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/features/pages_tray/application/pages_tray_provider.dart';
import 'package:abelnotes/core/notebook/pages_tray.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:abelnotes/ui/screens/library_search_results.dart';
import 'package:abelnotes/core/search/search_service.dart';
import 'package:abelnotes/features/search/search_indexer.dart';
import 'package:abelnotes/features/search/notebook_find_bar.dart' show pendingFindProvider;
import 'package:abelnotes/ui/primitives/file_drop_zone.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/primitives/hw_notice.dart';
import 'package:abelnotes/ui/primitives/hw_glass.dart';
import 'package:abelnotes/ui/primitives/hw_motion_widgets.dart';
import 'package:abelnotes/ui/primitives/scrollable_sheet.dart';
import 'package:abelnotes/ui/primitives/sync_badge.dart';
import 'package:abelnotes/ui/screens/local_only_explainer.dart';
import 'package:uuid/uuid.dart';
import 'package:abelnotes/ui/primitives/hw_progress.dart';
import 'package:abelnotes/core/vault/local_vault.dart';
import 'package:abelnotes/shared/utils/stamp.dart';

part 'library_parts/chrome.dart';
part 'library_parts/body.dart';
part 'library_parts/notices.dart';
part 'library_parts/dialogs.dart';
part 'library_parts/state_menus.dart';
part 'library_parts/state_sync.dart';

/// HandWriter library screen, "warm paper" redesign.
class LibraryScreenV2 extends ConsumerStatefulWidget {
  const LibraryScreenV2({super.key});

  @override
  ConsumerState<LibraryScreenV2> createState() => _LibraryScreenV2State();
}

class _LibraryScreenV2State extends ConsumerState<LibraryScreenV2>
    with WidgetsBindingObserver {
  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  String _query = '';

  /// Matches inside notebooks for [_query], from the search index.
  List<SearchHit> _hits = const [];
  Timer? _searchTimer;
  int _searchSeq = 0;
  late final SearchIndexer _indexer;
  Timer? _bgSyncTimer;
  String? _selectedFolderId;

  /// How often the library re-syncs while it's the visible route; the slow
  /// one applies on metered data or battery saver.
  static const _bgSyncInterval = Duration(seconds: 60);
  static const _bgSyncThriftyInterval = Duration(minutes: 5);

  /// While the server is silent: one small question, to notice its return.
  static const _serverBackInterval = Duration(seconds: 15);
  bool _bgSyncInFlight = false;
  bool _fileOpenWaiting = false;

  // setState is @protected; the part-file extensions call it through this.
  void _set(VoidCallback fn) => setState(fn);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _indexer = ref.read(searchIndexerProvider)..start();
    _indexer.revision.addListener(_runSearch);
    _indexer.status.addListener(_onIndexStatus);
    // fireImmediately: a file that launched the app is already waiting.
    ref.listenManual<SharedImport?>(shareReceiverProvider, (_, next) {
      if (next != null && next.files.isNotEmpty) _importSharedFiles(next);
    }, fireImmediately: true);
    Future.microtask(() async {
      ref.read(notebookListProvider.notifier).loadDeletedElsewhere();
      ref.read(notebookListProvider.notifier).refresh();
      // A cold start opened via file association already has its request
      // queued; ref.listen only reports later changes.
      _consumePendingFileOpen();
      unawaited(_openLaunchNotebook());
      // Best-effort retry of pending uploads on cold boot.
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      try {
        await ref.read(notebookListProvider.notifier).retryPendingUploads();
      } catch (_) {}
    });
    // Periodic re-sync. `_bgSyncTimer` existed but was never started, so the
    // library only ever synced at cold boot: notebooks another device created
    // stayed invisible, and an upload that failed while the network was down
    // sat pending until the app was restarted.
    _scheduleBackgroundSync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // No polling from the background; catch up the moment the app is back.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _bgSyncTimer?.cancel();
      _bgSyncTimer = null;
    } else if (state == AppLifecycleState.resumed && _bgSyncTimer == null) {
      _scheduleBackgroundSync();
      unawaited(_backgroundSync());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bgSyncTimer?.cancel();
    _bgSyncTimer = null;
    _searchTimer?.cancel();
    _indexer.revision.removeListener(_runSearch);
    _indexer.status.removeListener(_onIndexStatus);
    _searchCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<NextcloudCredentials?>(credentialsProvider, (prev, next) {
      if (prev != null || next == null) return;
      unawaited(_onServerConnected());
    });
    final p = HwThemeScope.of(context);
    final settings = ref.watch(appSettingsProvider);
    final asyncList = ref.watch(notebookListProvider);

    // A .abelnote double-click while the app is already running.
    ref.listen<PendingFileOpen?>(fileOpenReceiverProvider, (_, next) {
      if (next != null) _consumePendingFileOpen();
    });

    ref.listen<TrayNavRequest?>(pagesTrayNavProvider, (_, next) {
      if (next != null) _consumeTrayNav(next);
    });
    final tray = ref.watch(pagesTrayProvider.select((s) => s.tray));

    // The selected folder may have been deleted on another device.
    if (_selectedFolderId != null &&
        !settings.folders.any((f) => f.id == _selectedFolderId)) {
      _selectedFolderId = null;
    }
    final entries = asyncList.valueOrNull ?? const <NotebookEntry>[];
    final filtered =
        _filterAndSort(entries, settings, _query, _selectedFolderId);
    // Matches inside notebooks, within the folder being viewed.
    final searchHits = _query.trim().length < 2
        ? const <SearchHit>[]
        : [
            for (final h in _hits)
              if (_selectedFolderId == null ||
                  settings.notebookFolderId[h.notebookId] == _selectedFolderId)
                h
          ];
    // Free-sketch notebooks (infinite canvas) live in their own home
    // section; keep them out of the A4 "taccuini" grid.
    final sketches = filtered
        .where((n) => n.metadata.paperType == AppConfig.infinitePaperType)
        .toList();
    final notebooks = filtered
        .where((n) => n.metadata.paperType != AppConfig.infinitePaperType)
        .toList();

    final notebookNotifier = ref.read(notebookListProvider.notifier);
    final l10n = AppLocalizations.of(context);
    final folderName = settings.folders
            .where((f) => f.id == _selectedFolderId)
            .map((f) => f.name)
            .firstOrNull ??
        l10n.libAllNotebooks;
    return Scaffold(
      backgroundColor: p.paper1,
      body: FileDropZone(
        hint: l10n.libDropHint,
        onDrop: (paths, _) => _onFilesDropped(paths),
        child: SafeArea(
        child: LayoutBuilder(builder: (context, c) {
          // Wide windows get a sidebar; phones keep the folder chip row.
          final wide = c.maxWidth >= 900;
          final phone = isPhoneLayout(context);
          final headerSlivers = <Widget>[
            // The selected chip already names the folder on a phone.
            if (!phone)
              SliverToBoxAdapter(
                child: _LargeTitle(
                  title: folderName,
                  // Same total as the sidebar: sketches count too.
                  subtitle: searchHits.isEmpty
                      ? l10n.libItemsCount(filtered.length)
                      : '${l10n.libItemsCount(filtered.length)} · '
                          '${l10n.srchHitsCount(searchHits.length)}',
                  scroll: _scroll,
                  hPad: wide ? 32 : 16,
                ),
              ),
            if (tray != null)
              SliverToBoxAdapter(
                child: _TrayHint(tray: tray, hPad: wide ? 32 : 16),
              ),
            if (!wide)
              SliverToBoxAdapter(
                child: _FolderChipRow(
                  folders: settings.folders,
                  selectedFolderId: _selectedFolderId,
                  onSelect: (id) => setState(() => _selectedFolderId = id),
                  onCreate: _createFolder,
                  onRename: _renameFolder,
                  onDelete: _deleteFolder,
                ),
              ),
            // Sync and storage notices; each collapses to nothing when idle.
            SliverToBoxAdapter(
              child: ReauthGate(
                builder: (context, signInNeeded) =>
                    Column(mainAxisSize: MainAxisSize.min, children: [
                  // The sign-in banner on top already says the changes wait
                  // here: no spinner, "unreachable" or pending list under it.
                  if (!signInNeeded)
                    _UnlessUnreachable(
                      notifier: notebookNotifier,
                      child: _SyncBanner(notifier: notebookNotifier),
                    ),
                  const BackupNudge(),
                  const SupportNudge(),
                  const DeletedElsewhereNotice(),
                  const E2eLockedNotice(),
                  _StorageFullNotice(notifier: notebookNotifier),
                  if (!signInNeeded)
                    _ServerUnreachableNotice(notifier: notebookNotifier),
                  if (!signInNeeded)
                    _UnlessUnreachable(
                      notifier: notebookNotifier,
                      // Everything waiting, whatever folder or search is on.
                      child: _PendingUploadsNotice(
                          entries: asyncList.valueOrNull ?? const []),
                    ),
                  _PendingRemoteDeletesNotice(notifier: notebookNotifier),
                ]),
              ),
            ),
          ];
          final body = asyncList.when(
            data: (_) => _Body(
              controller: _scroll,
              headerSlivers: headerSlivers,
              hPad: wide ? 32 : 16,
              entries: notebooks,
              sketches: sketches,
              gridView: settings.libraryGridView,
              searchQuery: _query.trim(),
              hits: searchHits,
              indexing: _indexer.status.value.busy,
              allNotebooks: {for (final n in entries) n.metadata.id: n},
              onOpenHit: _openHit,
              favoriteIds: settings.favoriteNotebookIds,
              onOpen: _openNotebook,
              onCreate: _createNotebook,
              onLongPress: _showNotebookMenu,
              onToggleFavorite: _toggleFavorite,
              movingFromId: tray != null && tray.isMove ? tray.sourceNotebookId : null,
              movingCount: tray?.count ?? 0,
              // Only on a library with nothing in it yet, not an empty folder.
              importInvite: entries.length <= 1 &&
                      _query.trim().isEmpty &&
                      !ref.watch(importInviteDismissedProvider)
                  ? ImportInvite(
                      onPick: _importFrom,
                      onDismiss: () => ref
                          .read(importInviteDismissedProvider.notifier)
                          .dismiss(),
                    )
                  : null,
            ),
            loading: () => Padding(
              padding: const EdgeInsets.only(top: _TopBar.height),
              child: _LoadingState(notifier: notebookNotifier),
            ),
            error: (e, _) => Center(
                child: Text(l10n.libErrorGeneric(e.toString()),
                    style: TextStyle(color: p.ink2))),
          );
          final main = Column(children: [
            Expanded(
              child: Stack(children: [
                // Boundaries keep a scroll frame from repainting the bar,
                // the sidebar and everything else on the page.
                Positioned.fill(
                  child: RepaintBoundary(
                    child: RefreshIndicator(
                      edgeOffset: _TopBar.height,
                      onRefresh: () =>
                          notebookNotifier.syncNow(showProgress: false),
                      child: body,
                    ),
                  ),
                ),
                // Floats over the list so content scrolls under its glass.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: RepaintBoundary(child: _TopBar(
                    scroll: _scroll,
                    title: folderName,
                    wide: wide,
                    searchController: _searchCtrl,
                    onSearchChanged: _onSearchChanged,
                    gridView: settings.libraryGridView,
                    onViewToggle: ref
                        .read(appSettingsProvider.notifier)
                        .setLibraryGridView,
                    onSortTap: _showSortSheet,
                    onSettingsTap: _openSettings,
                    onImportTap: _importFlow,
                    onNewNotebook: _createNotebook,
                    onNewSketch: _createSketch,
                    sortLabel: settings.sortMode.labelOf(l10n),
                  )),
                ),
              ]),
            ),
            if (!wide) _FooterBar(),
          ]);
          // One tree at every width: moving `main` in and out of the row
          // rebuilt the list, which lost its scroll and briefly shared it.
          return Row(children: [
            if (wide) RepaintBoundary(child: _Sidebar(
              folders: settings.folders,
              entries: entries,
              folderOf: settings.notebookFolderId,
              selectedFolderId: _selectedFolderId,
              onSelect: (id) => setState(() => _selectedFolderId = id),
              onCreateFolder: _createFolder,
              onRenameFolder: _renameFolder,
              onDeleteFolder: _deleteFolder,
              onTrash: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TrashScreen())),
              onSettings: _openSettings,
            )),
            Expanded(child: main),
          ]);
        }),
      ),
      ),
    );
  }

  List<NotebookEntry> _filterAndSort(
      List<NotebookEntry> all, AppSettings s, String query, String? folderId) {
    final q = foldForSearch(query.trim());
    var list = q.isEmpty
        ? List<NotebookEntry>.from(all)
        : all
            .where((n) => foldForSearch(n.metadata.title).contains(q))
            .toList();
    if (folderId != null) {
      list = list
          .where((n) => s.notebookFolderId[n.metadata.id] == folderId)
          .toList();
    }

    int compare(NotebookEntry a, NotebookEntry b) {
      switch (s.sortMode) {
        case LibrarySortMode.modifiedDesc:
          return b.metadata.modifiedAt.compareTo(a.metadata.modifiedAt);
        case LibrarySortMode.modifiedAsc:
          return a.metadata.modifiedAt.compareTo(b.metadata.modifiedAt);
        case LibrarySortMode.titleAsc:
          return _compareTitles(a.metadata.title, b.metadata.title);
        case LibrarySortMode.titleDesc:
          return _compareTitles(b.metadata.title, a.metadata.title);
        case LibrarySortMode.createdDesc:
          return b.metadata.createdAt.compareTo(a.metadata.createdAt);
        case LibrarySortMode.createdAsc:
          return a.metadata.createdAt.compareTo(b.metadata.createdAt);
        case LibrarySortMode.colorGroup:
          return a.metadata.coverColor.compareTo(b.metadata.coverColor);
      }
    }

    list.sort((a, b) {
      if (s.favoritesFirst) {
        final fa = s.favoriteNotebookIds.contains(a.metadata.id);
        final fb = s.favoriteNotebookIds.contains(b.metadata.id);
        if (fa != fb) return fa ? -1 : 1;
      }
      return compare(a, b);
    });
    return list;
  }

  static int _compareTitles(String a, String b) {
    final c = foldForSearch(a).compareTo(foldForSearch(b));
    return c != 0 ? c : a.compareTo(b);
  }

  /// The library loads asynchronously, so on a cold start the list can still
  /// be empty when the OS request arrives — deciding "do I already have this?"
  /// against it would import a duplicate. Waits for the first real value.
  Future<NotebookEntry?> _findNotebookById(String id) async {
    var list = ref.read(notebookListProvider);
    if (!list.hasValue) {
      final completer = Completer<AsyncValue<List<NotebookEntry>>>();
      final sub = ref.listenManual<AsyncValue<List<NotebookEntry>>>(
        notebookListProvider,
        (_, next) {
          if (next.hasValue && !completer.isCompleted) completer.complete(next);
        },
      );
      try {
        list = await completer.future
            .timeout(const Duration(seconds: 10), onTimeout: () => list);
      } finally {
        sub.close();
      }
    }
    for (final entry in list.valueOrNull ?? const <NotebookEntry>[]) {
      if (entry.metadata.id == id) return entry;
    }
    return null;
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _formatFreedSize(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
