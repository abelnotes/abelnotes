part of '../library_screen.dart';

extension _LibraryMenus on _LibraryScreenV2State {
  Future<void> _createFolder() async {
    final name = await _newFolderDialog(context);
    if (name != null && name.isNotEmpty && mounted) {
      ref.read(appSettingsProvider.notifier).createFolder(name);
    }
  }

  Future<void> _renameFolder(NotebookFolder folder) async {
    final name = await _newFolderDialog(context, initial: folder.name);
    if (name != null && name.isNotEmpty && mounted) {
      ref.read(appSettingsProvider.notifier).renameFolder(folder.id, name);
    }
  }

  Future<void> _deleteFolder(NotebookFolder folder) async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(l10n.libDeleteFolderTitle(folder.name)),
        content: Text(l10n.libDeleteFolderBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(l10n.libCancel)),
          FilledButton(
              onPressed: () => Navigator.pop(dCtx, true),
              child: Text(l10n.libDelete)),
        ],
      ),
    );
    if (confirm == true && mounted) {
      if (_selectedFolderId == folder.id) {
        _set(() => _selectedFolderId = null);
      }
      ref.read(appSettingsProvider.notifier).deleteFolder(folder.id);
    }
  }

  void _openSettings() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const SettingsScreenV2(),
    ));
  }

  /// A PDF or image opened with / shared to the app: ask where it goes,
  /// then open that notebook; the canvas inserts the files once loaded.
  Future<void> _importSharedFiles(SharedImport shared) async {
    ref.read(shareReceiverProvider.notifier).consume();
    await _importFilePaths(shared.files.map((f) => f.path).toList());
  }

  /// PDFs or images, shared, opened with or dropped on the library.
  Future<void> _importFilePaths(List<String> paths) async {
    final all = await _notebooksWhenLoaded();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final firstName = paths.first.split(RegExp(r'[\\/]+')).last;
    final target = await showSharedImportSheet(
      context,
      title: paths.length == 1
          ? l10n.shareImportTitle(firstName)
          : l10n.shareImportTitleMany(paths.length),
      // Pages cannot go into an infinite sketch.
      notebooks: all
          .where((n) => n.metadata.paperType != AppConfig.infinitePaperType)
          .toList(),
    );
    if (target == null || !mounted) return;
    final base = firstName.replaceAll(RegExp(r'\.[^.]+$'), '');
    var entry = target.notebook;
    if (entry == null) {
      try {
        entry = await ref.read(notebookListProvider.notifier).createNotebook(
              title: base.isEmpty ? l10n.shareImportDefaultTitle : base,
              paperType: 'blank',
              coverColor: HwTheme.cover1.toARGB32(),
              chapterTitle: l10n.quDefaultChapter,
            );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(l10n.libErrorCreate(syncErrorText(l10n, e)))));
        return;
      }
      if (!mounted) return;
    }
    final id = entry.metadata.id;
    var pending = PendingImport(filePaths: paths, notebookId: id);
    if (target.notebook != null) {
      final place = await showSharedImportPlaceSheet(context, notebook: entry);
      if (place == null || !mounted) return;
      pending = PendingImport(
        filePaths: paths,
        notebookId: id,
        atEnd: true,
        targetChapterId: place.chapterId,
        newChapterTitle: place.newChapter
            ? (base.isEmpty ? l10n.shareImportDefaultTitle : base)
            : null,
      );
    }
    ref.read(pendingImportProvider.notifier).state = pending;
    _openNotebook(entry);
  }

  /// Files dropped on the library, each kind down its usual import path.
  Future<void> _onFilesDropped(List<String> paths) async {
    String ext(String p) => p.toLowerCase().split('.').last;
    const media = {'pdf', 'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'};
    final notebooks = paths
        .where((p) => ext(p) == 'abelnote')
        .toList();
    final files = paths.where((p) => media.contains(ext(p))).toList();
    final onenote = paths.where((p) => ext(p) == 'one' || ext(p) == 'onetoc2');
    final samsung = paths.where((p) => ext(p) == 'sdocx');
    final zips = paths.where((p) => ext(p) == 'zip');
    final folders = paths.where((p) => Directory(p).existsSync());
    // Squid notes are zips too: tell them apart before the Notion rule.
    final squid =
        notebooks.isEmpty && files.isEmpty && onenote.isEmpty && samsung.isEmpty
            ? await _droppedSquidFiles(paths)
            : const <String>[];
    if (notebooks.isNotEmpty) {
      await _openNotebookFilePath(notebooks.first);
    } else if (files.isNotEmpty) {
      await _importFilePaths(files);
    } else if (onenote.isNotEmpty) {
      await _importOneNote(onenote.first);
    } else if (samsung.isNotEmpty) {
      await _importSamsungNotes(samsung.first);
    } else if (squid.isNotEmpty) {
      await _importSquidNotes(squid);
    } else if (zips.isNotEmpty) {
      await _importForeign(ImportSourceType.notionExport, dropped: zips.first);
    } else if (folders.isNotEmpty) {
      await _importForeign(ImportSourceType.obsidianVault,
          dropped: folders.first);
    } else if (mounted) {
      _toast(AppLocalizations.of(context).libDropUnsupported);
    }
  }

  /// The dropped Squid notes, named `.squidnote` or recognised by content,
  /// plus any `notes.manifest` dropped with them; empty when there is none.
  Future<List<String>> _droppedSquidFiles(List<String> paths) async {
    String name(String p) => p.split(RegExp(r'[\\/]')).last.toLowerCase();
    final notes = <String>[];
    for (final p in paths) {
      if (name(p).contains('.squidnote')) {
        notes.add(p);
      } else if (name(p).endsWith('.zip')) {
        try {
          // Sniffing reads the whole file: leave big zips to other importers.
          if (await File(p).length() <= 32 * 1024 * 1024 &&
              looksLikeSquidNote(await File(p).readAsBytes())) {
            notes.add(p);
          }
        } catch (e) {
          // An unreadable zip is not a Squid note; the other rules decide.
          debugPrint('[Import] sniffing $p failed: $e');
        }
      }
    }
    if (notes.isEmpty) return notes;
    return [
      ...notes,
      ...paths.where((p) => name(p).startsWith('notes.manifest')),
    ];
  }

  /// Entry point of the import flow: source chooser first, then the
  /// format-specific pipeline (.abelnote archive, Obsidian vault, Notion zip).
  Future<void> _importFlow() async {
    final type = await showImportSourceSheet(context);
    if (type == null || !mounted) return;
    await _importFrom(type);
  }

  Future<void> _importFrom(ImportSourceType type) async {
    switch (type) {
      case ImportSourceType.abelnote:
        await _importNotebookFile();
      case ImportSourceType.obsidianVault:
      case ImportSourceType.notionExport:
        await _importForeign(type);
      case ImportSourceType.onenote:
        await _importOneNote();
      case ImportSourceType.samsungNotes:
        await _importSamsungNotes();
      case ImportSourceType.squidNotes:
        await _importSquidNotes();
      case ImportSourceType.goodnotes:
        break; // not reachable from the sheet yet
    }
  }

  /// OneNote import (desktop-only, via the Rust FFI bridge). Freeform pages
  /// become infinite-canvas pages, sections become chapters.
  Future<void> _importOneNote([String? dropped]) async {
    final l10n = AppLocalizations.of(context);
    final fileService = ref.read(fileServiceProvider);
    final path = dropped ??
        (await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['one', 'onetoc2'],
        ))
            ?.files
            .firstOrNull
            ?.path;
    if (path == null) return;
    if (!mounted) return;

    final controller = ImportRunController();
    showImportProgressDialog(context, controller);
    final ctx = context;
    try {
      final parsed = await OneNoteImporter().parse(
        path,
        onProgress: controller.update,
        isCancelled: () => controller.cancelled,
        sectionLabel: l10n.qiOneNoteSection,
        pageLabel: l10n.qiOneNotePage,
      );
      if (controller.cancelled) {
        if (!mounted) return;
        // ignore: use_build_context_synchronously
        Navigator.of(ctx).pop();
        _toast(l10n.importCancelled);
        return;
      }

      final existingTitles =
          (ref.read(notebookListProvider).valueOrNull ?? const [])
              .map((e) => e.metadata.title.toLowerCase())
              .toSet();
      var title = parsed.title;
      if (existingTitles.contains(title.toLowerCase())) {
        title = l10n.libImportedTitleSuffix(title);
      }

      final report = await ImportService(fileService).importOneNote(
        parsed,
        resolvedTitle: title,
        onProgress: controller.update,
        isCancelled: () => controller.cancelled,
      );

      if (!mounted) return;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop();
      if (report == null) {
        _toast(l10n.importCancelled);
        return;
      }
      // Push it now: refresh() only pulls, the upload would wait for the retry.
      ref.read(notebookListProvider.notifier).syncNow(showProgress: false);
      _toast(l10n.libImportSuccess(report.notebookTitle, report.pageCount));
      if (report.issues.isNotEmpty && mounted) {
        // ignore: use_build_context_synchronously
        await showImportReportDialog(ctx, report);
      }
    } catch (e) {
      if (!mounted) return;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop();
      debugPrint('[Import] OneNote import failed: $e');
      _toast(_oneNoteErrorMessage(l10n, e));
    } finally {
      controller.dispose();
    }
  }

  /// Samsung Notes (.sdocx): pure Dart, so it works on every platform.
  /// Pages stay pages (A4), the note becomes one chapter.
  Future<void> _importSamsungNotes([String? dropped]) async {
    final l10n = AppLocalizations.of(context);
    final fileService = ref.read(fileServiceProvider);
    Uint8List? bytes;
    String name;
    if (dropped != null) {
      try {
        bytes = await File(dropped).readAsBytes();
      } catch (_) {
        _toast(l10n.libImportCannotReadFile);
        return;
      }
      name = dropped.split(RegExp(r'[\\/]')).last;
    } else {
      // Android/iOS pickers filter by MIME type and know none for .sdocx.
      final mobile = !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS);
      final picked = (await pickFilesInMemory(
        type: mobile ? FileType.any : FileType.custom,
        allowedExtensions: mobile ? null : ['sdocx'],
      ))
          .firstOrNull;
      if (picked == null) return;
      bytes = picked.bytes;
      name = picked.name;
      if (bytes == null) {
        _toast(l10n.libImportCannotReadFile);
        return;
      }
    }
    if (!mounted) return;
    final stem = name.toLowerCase().endsWith('.sdocx')
        ? name.substring(0, name.length - 6)
        : name;

    final controller = ImportRunController();
    showImportProgressDialog(context, controller);
    final ctx = context;
    try {
      final listed = ref.read(notebookListProvider).valueOrNull ?? const [];
      final parsed = await compute(parseSamsungNotes, (bytes, stem));
      final existingTitles =
          listed
              .map((e) => e.metadata.title.toLowerCase())
              .toSet();
      var title = parsed.title;
      if (existingTitles.contains(title.toLowerCase())) {
        title = l10n.libImportedTitleSuffix(title);
      }
      final report = await ImportService(fileService).importOneNote(
        parsed,
        resolvedTitle: title,
        onProgress: controller.update,
        isCancelled: () => controller.cancelled,
      );
      if (!mounted) return;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop();
      if (report == null) {
        _toast(l10n.importCancelled);
        return;
      }
      ref.read(notebookListProvider.notifier).syncNow(showProgress: false);
      _toast(l10n.libImportSuccess(report.notebookTitle, report.pageCount));
      if (report.issues.isNotEmpty && mounted) {
        // ignore: use_build_context_synchronously
        await showImportReportDialog(ctx, report);
      }
    } catch (e) {
      if (!mounted) return;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop();
      debugPrint('[Import] Samsung Notes import failed: $e');
      _toast(importErrorText(l10n, e));
    } finally {
      controller.dispose();
    }
  }

  /// Squid Notes: one notebook per `.squidnote`, several picked or dropped at
  /// once; a `notes.manifest` among them turns its folders into tags.
  Future<void> _importSquidNotes([List<String>? dropped]) async {
    final l10n = AppLocalizations.of(context);
    final fileService = ref.read(fileServiceProvider);
    final files = <({String name, Uint8List bytes})>[];
    if (dropped != null) {
      for (final path in dropped) {
        try {
          files.add((
            name: path.split(RegExp(r'[\\/]')).last,
            bytes: await File(path).readAsBytes(),
          ));
        } catch (_) {
          _toast(l10n.libImportCannotReadFile);
          return;
        }
      }
    } else {
      // Android/iOS pickers filter by MIME type and know none for .squidnote.
      final mobile = !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS);
      final picked = await pickFilesInMemory(
        type: mobile ? FileType.any : FileType.custom,
        allowedExtensions: mobile ? null : ['squidnote', 'zip', 'manifest'],
        allowMultiple: true,
      );
      if (picked.isEmpty) return;
      for (final f in picked) {
        final bytes = f.bytes;
        if (bytes == null) {
          _toast(l10n.libImportCannotReadFile);
          return;
        }
        files.add((name: f.name, bytes: bytes));
      }
    }
    if (!mounted) return;

    final controller = ImportRunController();
    showImportProgressDialog(context, controller);
    final ctx = context;
    try {
      final existingTitles =
          (ref.read(notebookListProvider).valueOrNull ?? const [])
              .map((e) => e.metadata.title.toLowerCase())
              .toSet();
      final results = await importSquidFiles(
        files,
        service: ImportService(fileService),
        existingTitles: existingTitles,
        dedupe: l10n.libImportedTitleSuffix,
        onProgress: controller.update,
        isCancelled: () => controller.cancelled,
      );
      if (!mounted) return;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop();
      final reports = [
        for (final r in results)
          if (r.report != null) r.report!,
      ];
      final failed = [
        for (final r in results)
          if (r.error != null) r,
      ];
      if (reports.isNotEmpty) {
        ref.read(notebookListProvider.notifier).syncNow(showProgress: false);
      }
      if (controller.cancelled) {
        _toast(l10n.importCancelled);
        return;
      }
      if (reports.isEmpty && failed.length < 2) {
        // A lone failure says why; a manifest alone imports nothing.
        _toast(importErrorText(
            l10n,
            ImportException(failed.singleOrNull?.error ??
                ImportErrorCode.nothingImportable)));
        return;
      }
      if (failed.isNotEmpty) {
        _toast(l10n.libImportBatchSummary(reports.length, failed.length));
      } else if (reports.length == 1) {
        _toast(l10n.libImportSuccess(
            reports.single.notebookTitle, reports.single.pageCount));
      } else {
        _toast(l10n.libImportSuccessMany(reports.length));
      }
      final issues = [
        for (final r in reports) ...r.issues,
        for (final f in failed)
          ImportIssue(
              source: f.name,
              code: ImportIssueCode.fileUnreadable,
              arg: f.error!.name),
      ];
      if (issues.isNotEmpty && mounted) {
        // One dialog for the whole batch: it only lists the issues.
        final batch = ImportReport(
            notebookTitle: l10n.importSourceSquid,
            notebookId: '',
            chapterCount: reports.length,
            pageCount: reports.fold(0, (n, r) => n + r.pageCount),
            issues: issues);
        // ignore: use_build_context_synchronously
        await showImportReportDialog(ctx, batch);
      }
    } catch (e) {
      if (!mounted) return;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop();
      debugPrint('[Import] Squid Notes import failed: $e');
      _toast(importErrorText(l10n, e));
    } finally {
      controller.dispose();
    }
  }

  /// Bridge failures read like `parse_section: <diagnosis>`: log-only text,
  /// so any bridge FormatException maps to the generic unreadable message.
  String _oneNoteErrorMessage(AppLocalizations l10n, Object error) {
    if (error is ImportException) return importErrorText(l10n, error);
    if (error is FormatException) return l10n.libImportOneNoteUnreadable;
    return importErrorText(l10n, error);
  }

  /// Foreign-format import (Obsidian / Notion): pick the source, parse it to
  /// a draft, paginate and register. Cancellable at every stage; leaves no
  /// residue when cancelled before packaging.
  Future<void> _importForeign(ImportSourceType type, {String? dropped}) async {
    final l10n = AppLocalizations.of(context);
    final fileService = ref.read(fileServiceProvider);

    String? vaultPath;
    Uint8List? zipBytes;
    String zipName = '';
    if (type == ImportSourceType.obsidianVault) {
      vaultPath = dropped ?? await FilePicker.platform.getDirectoryPath();
      if (vaultPath == null) return;
    } else if (dropped != null) {
      try {
        zipBytes = await File(dropped).readAsBytes();
      } catch (_) {
        _toast(l10n.libImportCannotReadFile);
        return;
      }
      zipName = dropped.split(RegExp(r'[\\/]')).last;
    } else {
      final file =
          (await pickFilesInMemory(allowedExtensions: ['zip'])).firstOrNull;
      if (file == null) return;
      zipBytes = file.bytes;
      if (zipBytes == null) {
        _toast(l10n.libImportCannotReadFile);
        return;
      }
      zipName = file.name;
    }
    if (!mounted) return;

    final controller = ImportRunController();
    showImportProgressDialog(context, controller);
    final ctx = context;
    try {
      final draft = type == ImportSourceType.obsidianVault
          ? await ObsidianImporter().parse(
              vaultPath!,
              onProgress: controller.update,
              isCancelled: () => controller.cancelled,
            )
          : await NotionImporter().parse(
              zipBytes!,
              exportName: zipName,
              onProgress: controller.update,
              isCancelled: () => controller.cancelled,
            );

      if (controller.cancelled) {
        if (!mounted) return;
        // ignore: use_build_context_synchronously
        Navigator.of(ctx).pop();
        _toast(l10n.importCancelled);
        return;
      }

      // Same title-collision policy as the .abelnote import.
      final existingTitles =
          (ref.read(notebookListProvider).valueOrNull ?? const [])
              .map((e) => e.metadata.title.toLowerCase())
              .toSet();
      var title = draft.title;
      if (existingTitles.contains(title.toLowerCase())) {
        title = l10n.libImportedTitleSuffix(title);
      }

      final report = await ImportService(fileService).importDraft(
        draft,
        resolvedTitle: title,
        onProgress: controller.update,
        isCancelled: () => controller.cancelled,
      );

      if (!mounted) return;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop(); // dismiss progress
      if (report == null) {
        _toast(l10n.importCancelled);
        return;
      }
      ref.read(notebookListProvider.notifier).syncNow(showProgress: false);
      _toast(l10n.libImportSuccess(report.notebookTitle, report.pageCount));
      if (report.issues.isNotEmpty && mounted) {
        // ignore: use_build_context_synchronously
        await showImportReportDialog(ctx, report);
      }
    } catch (e) {
      if (!mounted) return;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop();
      debugPrint('[Import] foreign import failed: $e');
      _toast(importErrorText(l10n, e));
    } finally {
      controller.dispose();
    }
  }

  /// Import a .abelnote archive from disk: validates, optionally renames on
  /// title collision, registers a new notebook and refreshes the library.
  Future<void> _importNotebookFile() async {
    final l10n = AppLocalizations.of(context);
    final files = await pickFilesInMemory(
      // Legacy spelling stays selectable: exports made before the rename.
      allowedExtensions: ['abelnote', 'zip'],
      allowMultiple: true,
    );
    if (files.isEmpty) return;
    final single = files.length == 1;
    var imported = 0;
    for (final file in files) {
      final bytes = file.bytes;
      if (bytes == null) {
        _toast(l10n.libImportCannotReadFile);
        continue;
      }
      if (!mounted) return;
      if (await _importNotebookBytes(bytes, file.name, announce: single)) imported++;
    }
    if (!single && imported > 0) _toast(l10n.libImportSuccessMany(imported));
  }

  /// Export straight from the library — the same .abelnote package the in-canvas
  /// export produces, read from disk instead of from live canvas state.
  Future<void> _exportNotebook(NotebookEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (entry.notOnDevice) {
      if (!await _fetchForUse(entry)) return;
      await ref.read(notebookListProvider.notifier).reloadFromLocal();
      if (!mounted) return;
    }
    try {
      messenger.showSnackBar(SnackBar(content: Text(l10n.csGeneratingNotebook)));
      final bytes =
          await ref.read(fileServiceProvider).readNotebookFile(entry.metadata.id);
      messenger.clearSnackBars();
      if (!mounted) return;
      if (bytes == null) {
        _toast(l10n.libImportCannotReadFile);
        return;
      }
      final saved = await saveOrShareFile(
        context,
        fileName:
            '${sanitiseForFilename(entry.metadata.title)}${AppConfig.fileExtension}',
        data: bytes,
        mimeType: 'application/zip',
      );
      if (!mounted || !saved) return;
      messenger.showSnackBar(SnackBar(
          content: Text(
              l10n.csNotebookExported((bytes.length / 1024).toStringAsFixed(1)))));
    } catch (e) {
      messenger.clearSnackBars();
      if (!mounted) return;
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.csNotebookExportError(e.toString()))));
    }
  }

  String _notebookFileError(AppLocalizations l10n, Object e) =>
      e is CorruptedArchiveException
          ? l10n.libImportCorruptedFile
          : l10n.libErrorImport(e.toString());

  /// Returns whether the notebook was imported. [announce] shows the
  /// per-notebook success toast; a batch shows one summary instead.
  Future<bool> _importNotebookBytes(Uint8List bytes, String name, {bool announce = true}) async {
    final l10n = AppLocalizations.of(context);

    // Show progress
    final ctx = context;
    showDialog(
      // ignore: use_build_context_synchronously
      context: ctx,
      barrierDismissible: false,
      builder: (_) => Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const HwSpinner(),
                const SizedBox(height: 16),
                Text(l10n.libImportInProgress),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      // Validate ZIP integrity first
      SyncService.validateNotebookArchive(bytes, context: 'import $name');

      final syncService = ref.read(syncServiceProvider);
      final fileService = ref.read(fileServiceProvider);
      if (syncService == null) {
        throw Exception(l10n.libServiceUnavailable);
      }

      // Parse to read metadata, document, pages, assets, symbols.
      // Contents come from a single ZIP walk (was 3 separate decodes).
      final parsed = syncService.parseNotebookMetadata(bytes);
      final contents = syncService.extractNotebookContents(bytes);
      final pages = contents.pages;
      final assets = contents.assets;
      final symbols = contents.symbolLibraries;

      // Always assign a fresh ID so two devices/users importing the same
      // .abelnote don't end up sharing/colliding the notebook id (and so
      // the importer can keep their original alongside).
      final newId = const Uuid().v4();
      final originalTitle = parsed.metadata.title;
      // If a notebook with the same title already exists locally, mark
      // the import with a "(importato)" suffix so they're distinguishable
      // in the library list.
      final existingTitles = (ref.read(notebookListProvider).valueOrNull ?? const [])
          .map((e) => e.metadata.title.toLowerCase())
          .toSet();
      String newTitle = originalTitle;
      if (existingTitles.contains(originalTitle.toLowerCase())) {
        newTitle = l10n.libImportedTitleSuffix(originalTitle);
      }

      final newMeta = parsed.metadata.copyWith(
        id: newId,
        title: newTitle,
        modifiedAt: stampNow(),
      );

      // Re-pack with the new id/title and register via the shared importer
      // back-end (zip encode runs in an isolate; same path the foreign-format
      // importers use).
      await ImportService(fileService).registerNotebook(
        metadata: newMeta,
        document: parsed.document,
        pages: pages,
        assets: assets,
        symbolLibraries: symbols,
        // Same asset keys, so imported PDF pages stay sharp when zoomed.
        pdfSources: contents.pdfSources,
      );

      if (!mounted) return true;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop(); // dismiss spinner
      ref.read(notebookListProvider.notifier).syncNow(showProgress: false);
      if (announce) _toast(l10n.libImportSuccess(newTitle, pages.length));
      return true;
    } catch (e) {
      if (!mounted) return false;
      // ignore: use_build_context_synchronously
      Navigator.of(ctx).pop();
      // A corrupt archive is a normal thing for a user to hit — a truncated
      // download, a half-synced file, a double-click on the wrong .abelnote — so
      // it gets a sentence they can act on. The exception text stays in the
      // log for diagnosis.
      debugPrint('[Import] .abelnote import failed: $e');
      final msg = _notebookFileError(l10n, e);
      // Named, so in a batch it's clear which file it was.
      _toast('$name: $msg');
      return false;
    }
  }

  Future<void> _createNotebook() async {
    final folderId = _selectedFolderId;
    final l10n = AppLocalizations.of(context);
    final chapterTitle = l10n.quDefaultChapter;
    final defaultTitle = nextNumberedTitle(
        l10n.libDefaultNotebookTitle,
        (ref.read(notebookListProvider).valueOrNull ?? const [])
            .map((e) => e.metadata.title));
    final res = await showDialog<_NewNotebookResult>(
      context: context,
      builder: (_) => _NewNotebookDialog(defaultTitle: defaultTitle),
    );
    if (res == null) return;
    await _createFrom(res, folderId, chapterTitle);
  }

  Future<void> _createFrom(
      _NewNotebookResult res, String? folderId, String chapterTitle) async {
    try {
      final argb = (res.coverColor.a * 255).round() << 24 |
          (res.coverColor.r * 255).round() << 16 |
          (res.coverColor.g * 255).round() << 8 |
          (res.coverColor.b * 255).round();
      final entry =
          await ref.read(notebookListProvider.notifier).createNotebook(
                title: res.title,
                paperType: res.paperType,
                coverColor: argb,
                coverStyle: res.coverStyle.key,
                chapterTitle: chapterTitle,
                pageWidth: res.pageSize.width,
                pageHeight: res.pageSize.height,
              );
      _fileCreatedNotebook(entry, folderId);
      if (mounted) _openNotebook(entry);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                AppLocalizations.of(context)
                    .libErrorCreate(syncErrorText(AppLocalizations.of(context), e)))),
      );
    }
  }

  /// Create a free-sketch (infinite canvas) notebook and open it straight
  /// away — a quick-sketch flow with no dialog friction. Background/texture
  /// is picked later from the editor toolbar.
  Future<void> _createSketch() async {
    final folderId = _selectedFolderId;
    try {
      final entry =
          await ref.read(notebookListProvider.notifier).createNotebook(
                title: AppLocalizations.of(context).libSketchDefaultTitle,
                infinite: true,
                backgroundType: 'dotted',
                coverColor: HwTheme.cover4.toARGB32(),
                chapterTitle: AppLocalizations.of(context).quDefaultChapter,
              );
      _fileCreatedNotebook(entry, folderId);
      if (mounted) _openNotebook(entry);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.of(context)
                .libErrorCreateSketch(syncErrorText(AppLocalizations.of(context), e)))),
      );
    }
  }

  void _fileCreatedNotebook(NotebookEntry entry, String? folderId) {
    if (!mounted || folderId == null) return;
    if (!ref.read(appSettingsProvider).folders.any((f) => f.id == folderId)) {
      return;
    }
    ref
        .read(appSettingsProvider.notifier)
        .setNotebookFolder(entry.metadata.id, folderId);
  }

  /// One-click favorite toggle from the cover star overlay. Avoids the
  /// long-press → bottom-sheet → tap → close round-trip for what is
  /// almost always the single most frequent library action.
  void _toggleFavorite(NotebookEntry entry) {
    HapticFeedback.selectionClick();
    ref.read(appSettingsProvider.notifier).toggleFavorite(entry.metadata.id);
  }

  /// Takes a notebook off the remote, or puts it back on.
  ///
  /// Turning it off asks first, because of the copy that may already be
  /// uploaded: deleting someone's file is not something to do as a side
  /// effect of a preference, so the checkbox offering it starts unticked and
  /// the default is to leave that copy alone.
  Future<void> _toggleLocalOnly(NotebookEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final files = ref.read(fileServiceProvider);
    final canvas = ref.read(canvasProvider.notifier);
    final list = ref.read(notebookListProvider.notifier);

    if (entry.localOnly) {
      final notifier = ref.read(notebookListProvider.notifier);
      final uploaded = await notifier.resumeSync(entry);
      canvas.forgetLocalOnly(entry.metadata.id);
      await notifier.refresh(showProgress: false);
      messenger.showSnackBar(SnackBar(
          content: Text(uploaded
              ? l10n.qsResumeSyncUploaded
              : notifier.needsOpenToUpload.value.contains(entry.metadata.id)
                  ? l10n.qtResumeSyncNeedsOpen
                  : l10n.qsResumeSyncPending)));
      return;
    }

    var removeRemote = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setLocal) => AlertDialog(
          title: Text(l10n.libKeepOnDeviceTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.libKeepOnDeviceBody),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: removeRemote,
                onChanged: (v) => setLocal(() => removeRemote = v ?? false),
                title: Text(l10n.libKeepOnDeviceRemoveCopy,
                    style: const TextStyle(fontSize: 13)),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dCtx, false),
                child: Text(l10n.libCancel)),
            TextButton(
                onPressed: () => Navigator.pop(dCtx, true),
                child: Text(l10n.libKeepOnDeviceConfirm)),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    // The server may hold the only copy, about to be removed.
    if (!await files.hasLocalCopy(entry.metadata.id) &&
        !await _fetchForUse(entry)) {
      return;
    }
    await files.setNotebookLocalOnly(entry.metadata.id, true);
    canvas.forgetLocalOnly(entry.metadata.id);
    if (removeRemote) {
      // Best effort: the local setting is what the user asked for and must
      // stick even if the remote is unreachable right now.
      try {
        await list.deleteRemoteCopy(entry);
      } catch (_) {}
    }
    await list.refresh(showProgress: false);
    messenger.showSnackBar(SnackBar(content: Text(l10n.libLocalOnlyDone)));
  }

  /// Frees this device's copy of a notebook, or asks for it back.
  ///
  /// The opposite trade from [_toggleLocalOnly]: there the notebook stays
  /// here and leaves the cloud, here it stays in the cloud and leaves the
  /// device. Only offered for notebooks the remote is known to hold, because
  /// the remote copy is the one the user gets back.
  Future<void> _toggleOnDevice(NotebookEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(notebookListProvider.notifier);

    if (entry.notOnDevice) {
      if (!await _fetchForUse(entry)) return;
      await notifier.reloadFromLocal();
      messenger.showSnackBar(SnackBar(content: Text(l10n.libKeepOnThisDeviceDone)));
      return;
    }

    // Evicting the notebook the canvas is holding would pull the files out
    // from under a live editor.
    if (ref.read(canvasProvider)?.metadata.id == entry.metadata.id) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.libFreeSpaceOpenNotebook)));
      return;
    }
    if (await AppWindows.heldElsewhere(entry.metadata.id)) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.winOpenElsewhere)));
      return;
    }
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(l10n.libFreeSpaceTitle),
        content: Text(l10n.libFreeSpaceBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(l10n.libCancel)),
          TextButton(
              onPressed: () => Navigator.pop(dCtx, true),
              child: Text(l10n.libFreeSpaceConfirm)),
        ],
      ),
    );
    if (confirmed != true) return;

    final int freed;
    try {
      freed = await notifier.evictLocalCopy(entry);
    } on StateError {
      // The guards in FileService: unsynced changes, or a notebook the
      // remote never had. Both mean there is nothing to come back from.
      messenger.showSnackBar(SnackBar(content: Text(l10n.libFreeSpaceNotSynced)));
      return;
    }
    await notifier.refresh(showProgress: false);
    messenger.showSnackBar(
        SnackBar(content: Text(l10n.libFreeSpaceDone(_formatFreedSize(freed)))));
  }

  Future<void> _showNotebookMenu(NotebookEntry entry) async {
    // Long-press is a hidden affordance; the bottom sheet feels more
    // intentional with a confirmatory haptic.
    HapticFeedback.lightImpact();
    final l10n = AppLocalizations.of(context);
    final settings = ref.read(appSettingsProvider);
    final isFav = settings.favoriteNotebookIds.contains(entry.metadata.id);
    final tray = ref.read(pagesTrayProvider).tray;

    final action = await showScrollableSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = HwThemeScope.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.paper0,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.paper3,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(entry.metadata.title,
                  style: TextStyle(
                      color: p.ink0,
                      fontWeight: FontWeight.w600,
                      fontSize: 16)),
              const SizedBox(height: 16),
              if (tray != null && !(tray.isMove && tray.sourceNotebookId == entry.metadata.id))
                _menuItem(
                    ctx,
                    tray.isMove ? 'move' : 'paste',
                    tray.isMove
                        ? l10n.pgtCardMoveHere(tray.count)
                        : l10n.pgtCardPasteHere(tray.count),
                    'trayPaste'),
              if (AppWindows.supported)
                _menuItem(ctx, 'pages', l10n.winOpenNewWindow, 'newWindow'),
              _menuItem(
                  ctx,
                  'star',
                  isFav
                      ? l10n.libRemoveFromFavorites
                      : l10n.libAddToFavorites,
                  'fav'),
              _menuItem(ctx, 'pen', l10n.libRename, 'rename'),
              _menuItem(ctx, 'duplicate', l10n.qlDuplicate, 'duplicate'),
              _menuItem(ctx, 'palette', l10n.libChangeCover, 'cover'),
              _menuItem(ctx, 'folder', l10n.libMoveToFolder, 'move'),
              _menuItem(ctx, 'export', l10n.libExport, 'export'),
              // Only offered when there is a remote to withhold it from.
              if (ref.read(remoteStoreProvider) != null)
                _menuItem(
                    ctx,
                    entry.localOnly ? 'cloud' : 'cloud-off',
                    entry.localOnly ? l10n.libResumeSync : l10n.libKeepOnDevice,
                    'localOnly'),
              // The remote copy is what the user gets back, so this is only
              // offered for notebooks it already holds.
              if (ref.read(remoteStoreProvider) != null &&
                  !entry.localOnly &&
                  (entry.notOnDevice || !entry.isLocal))
                _menuItem(
                    ctx,
                    entry.notOnDevice ? 'cloud-download' : 'trash',
                    entry.notOnDevice
                        ? l10n.libKeepOnThisDevice
                        : l10n.libFreeSpace,
                    'onDevice'),
              _menuItem(ctx, 'trash', l10n.libDelete, 'delete', danger: true),
            ],
          ),
        );
      },
    );
    if (!mounted) return;
    try {
      switch (action) {
        case 'trayPaste':
          await ref
              .read(pagesTrayProvider.notifier)
              .pasteIntoClosed(entry.metadata.id);
          break;
        case 'newWindow':
          await AppWindows.openInNewWindow(entry.metadata.id);
          break;
        case 'fav':
          ref
              .read(appSettingsProvider.notifier)
              .toggleFavorite(entry.metadata.id);
          break;
        case 'localOnly':
          await _toggleLocalOnly(entry);
          break;
        case 'onDevice':
          await _toggleOnDevice(entry);
          break;
        case 'rename':
          final t = await _renameDialog(entry.metadata.title);
          if (t != null && t.isNotEmpty && mounted) {
            await ref
                .read(notebookListProvider.notifier)
                .renameNotebook(entry, t);
          }
          break;
        case 'duplicate':
          if (entry.notOnDevice && !await _fetchForUse(entry)) return;
          final copy = await ref
              .read(notebookListProvider.notifier)
              .duplicateNotebook(
                  entry, l10n.qlDuplicateTitle(entry.metadata.title));
          if (copy != null && mounted) {
            final folderId = ref
                .read(appSettingsProvider)
                .notebookFolderId[entry.metadata.id];
            if (folderId != null) {
              ref
                  .read(appSettingsProvider.notifier)
                  .setNotebookFolder(copy.metadata.id, folderId);
            }
          }
          _toast(copy == null ? l10n.qlDuplicateNoLocalCopy : l10n.qlDuplicated);
          break;
        case 'move':
          await _showMoveToFolderSheet(entry);
          break;
        case 'export':
          await _exportNotebook(entry);
          break;
        case 'cover':
          final picked = await _pickCover(entry);
          if (picked != null && mounted) {
            final c = picked.color;
            final argb = (c.a * 255).round() << 24 |
                (c.r * 255).round() << 16 |
                (c.g * 255).round() << 8 |
                (c.b * 255).round();
            await ref
                .read(notebookListProvider.notifier)
                .updateNotebookCover(entry, argb, picked.style.key);
          }
          break;
        case 'delete':
          if (await AppWindows.heldElsewhere(entry.metadata.id)) {
            _toast(l10n.winOpenElsewhere);
            break;
          }
          if (!mounted) return;
          // No copy left on this device and nobody to ask for one: there is
          // nothing to put in the trash, so the dialog must not promise it.
          final orphan = ref.read(remoteStoreProvider) == null &&
              !await ref
                  .read(fileServiceProvider)
                  .hasLocalCopy(entry.metadata.id);
          if (!mounted) return;
          final confirm = await showDialog<bool>(
            context: context,
            builder: (_) => AlertDialog(
              title: Text(l10n.libDeleteNotebookTitle),
              content: Text(orphan
                  ? l10n.qlDeleteOrphanBody
                  : l10n.libDeleteNotebookBody),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l10n.libCancel)),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l10n.libDelete)),
              ],
            ),
          );
          if (confirm == true && mounted) {
            final messenger = ScaffoldMessenger.of(context);
            final result = await ref
                .read(notebookListProvider.notifier)
                .deleteNotebook(entry);
            if (result.trashId == null) _toast(l10n.qlDeletedNoTrash);
            if (result.remotePending) {
              messenger.showSnackBar(
                  SnackBar(content: Text(l10n.libDeleteRemotePending)));
            }
          }
          break;
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(e is NoCopyForTrashException
                ? l10n.qlDeleteNeedsCopy
                : e is NotebookOpenElsewhereException
                    ? l10n.winOpenElsewhere
                    : l10n.libErrorGeneric(e.toString()))),
      );
    }
  }

  /// Reassigns [AppSettings.notebookFolderId]; no notebook file I/O, the
  /// change syncs through folders.json.
  Future<void> _showMoveToFolderSheet(NotebookEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final settingsNotifier = ref.read(appSettingsProvider.notifier);
    final currentFolderId =
        ref.read(appSettingsProvider).notebookFolderId[entry.metadata.id];

    await showScrollableSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setSheetState) {
          final folders = ref.watch(appSettingsProvider).folders;
          final p = HwThemeScope.of(ctx);
          return Container(
            decoration: BoxDecoration(
              color: p.paper0,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.paper3,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(l10n.libMoveToFolder,
                    style: TextStyle(
                        color: p.ink0, fontWeight: FontWeight.w600, fontSize: 16)),
                const SizedBox(height: 16),
                InkWell(
                  onTap: () {
                    settingsNotifier.setNotebookFolder(entry.metadata.id, null);
                    Navigator.of(ctx).pop();
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                    child: Row(
                      children: [
                        HwIcon('folder', size: 18, color: p.ink1),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Text(l10n.libNoFolder,
                                style: TextStyle(color: p.ink0, fontSize: 14))),
                        if (currentFolderId == null)
                          HwIcon('check', size: 16, color: p.accent),
                      ],
                    ),
                  ),
                ),
                for (final folder in folders)
                  InkWell(
                    onTap: () {
                      settingsNotifier.setNotebookFolder(
                          entry.metadata.id, folder.id);
                      Navigator.of(ctx).pop();
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                      child: Row(
                        children: [
                          HwIcon('folder', size: 18, color: p.ink1),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text(folder.name,
                                  style:
                                      TextStyle(color: p.ink0, fontSize: 14))),
                          if (currentFolderId == folder.id)
                            HwIcon('check', size: 16, color: p.accent),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () async {
                    final name = await _newFolderDialog(ctx);
                    if (name != null && name.isNotEmpty) {
                      settingsNotifier.createFolder(name);
                      setSheetState(() {});
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                    child: Row(
                      children: [
                        HwIcon('plus', size: 18, color: p.ink1),
                        const SizedBox(width: 12),
                        Text(l10n.libNewFolder,
                            style: TextStyle(color: p.ink0, fontSize: 14)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  Future<String?> _newFolderDialog(BuildContext ctx, {String? initial}) {
    final l10n = AppLocalizations.of(ctx);
    return showDialog<String>(
      context: ctx,
      builder: (_) => _NameDialog(
        title: initial == null ? l10n.libNewFolder : l10n.libRenameFolder,
        hint: l10n.libFolderNameHint,
        initial: initial ?? '',
        confirmLabel: initial == null ? l10n.libCreate : l10n.libSave,
      ),
    );
  }

  Widget _menuItem(BuildContext ctx, String icon, String label, String action,
      {bool danger = false}) {
    final p = HwThemeScope.of(ctx);
    return InkWell(
      onTap: () => Navigator.of(ctx).pop(action),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Row(
          children: [
            HwIcon(icon,
                size: 18, color: danger ? HwTheme.syncConflict : p.ink1),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      color: danger ? HwTheme.syncConflict : p.ink0,
                      fontSize: 14)),
            ),
          ],
        ),
      ),
    );
  }

  /// Bottom sheet to pick one of the 8 preset cover colours.
  Future<({Color color, CoverStyle style})?> _pickCover(
      NotebookEntry entry) async {
    var color = Color(entry.metadata.coverColor);
    var style = CoverStyle.fromKey(entry.metadata.coverStyle);
    final texture = coverTextureFor(entry.metadata.paperType);
    return showModalBottomSheet<({Color color, CoverStyle style})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HwThemeScope.of(context).paper0,
      shape: hwEinkShape(context, const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      )),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final p = HwThemeScope.of(ctx);
        final l10n = AppLocalizations.of(ctx);
        const sectionStyle =
            TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.libChangeCover,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 16),
                Center(
                  child: NotebookCover(
                    color: color,
                    title: entry.metadata.title,
                    texture: texture,
                    style: style,
                    width: 150,
                    height: 195,
                  ),
                ),
                const SizedBox(height: 20),
                Text(l10n.libCoverColor, style: sectionStyle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (i, c) in HwTheme.covers.indexed)
                      Semantics(
                        button: true,
                        selected: color.toARGB32() == c.toARGB32(),
                        label: '${l10n.libCoverColor} ${i + 1}',
                        child: GestureDetector(
                        onTap: () => setSheet(() => color = c),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: BorderRadius.circular(8),
                            border: color.toARGB32() == c.toARGB32()
                                ? Border.all(color: p.ink0, width: 2)
                                : null,
                          ),
                        ),
                      )),
                  ],
                ),
                const SizedBox(height: 20),
                Text(l10n.libCoverPattern, style: sectionStyle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final st in CoverStyle.values)
                      Tooltip(
                        message: _coverStyleName(l10n, st),
                        child: Semantics(
                          button: true,
                          selected: st == style,
                          label: _coverStyleName(l10n, st),
                          child: GestureDetector(
                            onTap: () => setSheet(() => style = st),
                            child: _CoverStyleSwatch(
                              color: color,
                              style: st,
                              texture: texture,
                              selected: st == style,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(_coverStyleName(l10n, style),
                    style: TextStyle(fontSize: 12, color: p.ink2)),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(l10n.libCancel)),
                    const SizedBox(width: 8),
                    FilledButton(
                        onPressed: () => Navigator.of(ctx)
                            .pop((color: color, style: style)),
                        child: Text(l10n.libCoverApply)),
                  ],
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Future<String?> _renameDialog(String old) {
    final l10n = AppLocalizations.of(context);
    return showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(
        title: l10n.libRenameNotebookTitle,
        initial: old,
        confirmLabel: l10n.libSave,
      ),
    );
  }

  Future<void> _showSortSheet() async {
    final l10n = AppLocalizations.of(context);
    final current = ref.read(appSettingsProvider).sortMode;
    final p = HwThemeScope.of(context);
    try {
      final picked = await showScrollableSheet<LibrarySortMode>(
        context: context,
        backgroundColor: p.paper0,
        shape: hwEinkShape(context, const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)))),
        builder: (ctx) {
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Text(l10n.libSortTitle,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.ink0)),
                const SizedBox(height: 8),
                for (final m in LibrarySortMode.values)
                  ListTile(
                    leading: Icon(m.icon, size: 18, color: p.ink2),
                    title: Text(m.labelOf(l10n),
                        style: TextStyle(color: p.ink0, fontSize: 14)),
                    trailing: m == current
                        ? HwIcon('check', size: 16, color: p.accent)
                        : null,
                    onTap: () => Navigator.of(ctx).pop(m),
                  ),
              ],
            ),
          );
        },
      );
      if (!mounted) return;
      if (picked != null) {
        ref.read(appSettingsProvider.notifier).setSortMode(picked);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.libErrorGeneric(e.toString()))),
      );
    }
  }
}
