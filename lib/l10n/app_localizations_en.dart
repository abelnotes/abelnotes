// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get csPdfTextCopied => 'Text copied';

  @override
  String csCopyFailed(String error) {
    return 'Copy failed: $error';
  }

  @override
  String get csCopy => 'Copy';

  @override
  String get csSyncInProgress => 'Sync in progress…';

  @override
  String get csSaved => 'Saved!';

  @override
  String csErrorGeneric(String error) {
    return 'Error: $error';
  }

  @override
  String get csSelectionCopied => 'Selection copied';

  @override
  String get csSelectionCut => 'Selection cut';

  @override
  String get csShortcutsTitle => 'Keyboard shortcuts';

  @override
  String get csShortcutGroupGeneral => 'General';

  @override
  String get csSaveNow => 'Save now';

  @override
  String get csShortcutUndo => 'Undo';

  @override
  String get csShortcutRedo => 'Redo';

  @override
  String get csSelectAll => 'Select all';

  @override
  String get csShortcutResetZoom => 'Reset zoom';

  @override
  String get csShortcutDeselect => 'Deselect / cancel';

  @override
  String get csShortcutFullScreen => 'Full screen';

  @override
  String get csShortcutThisGuide => 'This guide';

  @override
  String get csShortcutGroupClipboard => 'Clipboard';

  @override
  String get csShortcutCopySelection => 'Copy selection';

  @override
  String get csShortcutCutSelection => 'Cut selection';

  @override
  String get csPaste => 'Paste';

  @override
  String get csShortcutDuplicateSelection => 'Duplicate selection';

  @override
  String get csShortcutKeyDeleteBackspace => 'Del / Backspace';

  @override
  String get csShortcutDeleteElementOrSelection =>
      'Delete element or selection';

  @override
  String get csShortcutGroupTools => 'Tools';

  @override
  String get csToolPen => 'Pen';

  @override
  String get csToolBrush => 'Brush';

  @override
  String get csToolEraser => 'Eraser';

  @override
  String get csToolLasso => 'Lasso';

  @override
  String get csToolHand => 'Hand / move';

  @override
  String get csToolText => 'Text';

  @override
  String get csToolShape => 'Shape';

  @override
  String get csClose => 'Close';

  @override
  String get csUnsavedChangesTitle => 'Unsaved changes';

  @override
  String get csLocalSaveFailed =>
      'Can\'t save on this device. Retrying on its own. Don\'t close the app.';

  @override
  String get csLocalSaveFailedNoSpace =>
      'This device is out of space: your latest changes aren\'t saved. Free some space; saving retries on its own.';

  @override
  String get csUnsavedLocalBody =>
      'Your latest changes aren\'t saved on this device. Leaving now loses them.';

  @override
  String csPreviewBanner(String name) {
    return 'Preview of “$name”: it isn\'t in your library and nothing is saved.';
  }

  @override
  String csPreviewBannerOwned(String name) {
    return 'Preview of “$name”: you already have a copy in your library; nothing here is saved.';
  }

  @override
  String get csPreviewAdd => 'Add to library';

  @override
  String get csPreviewAddCopy => 'Add as a copy';

  @override
  String get csPreviewOpenMine => 'Open my copy';

  @override
  String libOpenAfterClose(String name) {
    return 'Close the open notebook to see “$name”.';
  }

  @override
  String get csRetrySave => 'Retry';

  @override
  String get csDiscard => 'Discard';

  @override
  String get csCancel => 'Cancel';

  @override
  String get csSave => 'Save';

  @override
  String get csOpeningLink => 'Opening link…';

  @override
  String get csCannotOpenLink => 'Unable to open the link';

  @override
  String get csPdfRasterizing => 'Rasterizing PDF…';

  @override
  String csPdfImportProgress(int done, int total) {
    return 'Importing PDF: $done/$total';
  }

  @override
  String get csPdfReadFailed => 'Unable to read the PDF: no pages found';

  @override
  String csPdfImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'PDF imported: $_temp0';
  }

  @override
  String get csNoNotebookOpen => 'No notebook open';

  @override
  String get csNoPages => 'No pages';

  @override
  String get csRetrySync => 'Retry sync';

  @override
  String csPagesRestoredBlank(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages replaced with blank pages',
      one: '$count page replaced with a blank one',
    );
    return '$_temp0';
  }

  @override
  String get csDeletePage => 'Delete page';

  @override
  String csMissingDownloadingTitle(int page) {
    return 'Downloading page $page…';
  }

  @override
  String get csMissingDownloadingBody =>
      'This page isn\'t on this device yet. The server has it: it\'s downloading and will appear here when ready.';

  @override
  String csMissingOfflineTitle(int page) {
    return 'Page $page not downloaded yet';
  }

  @override
  String get csMissingOfflineBody =>
      'This page isn\'t on this device yet and the server isn\'t answering right now. It keeps retrying and the page will appear once you\'re back online. Nothing is changed in the meantime.';

  @override
  String csMissingGoneTitle(int page) {
    return 'Page $page is missing';
  }

  @override
  String get csMissingGoneBody =>
      'This page\'s file is neither on this device nor on the server. If another device still shows the page, open it there: it will be uploaded again and come back here too.';

  @override
  String get csMissingNoServerBody =>
      'This page\'s file isn\'t on this device, and the notebook doesn\'t sync with a server.';

  @override
  String get csMissingPreviousPage => 'Previous page';

  @override
  String get csMissingLastResort =>
      'Only if you\'re sure the page no longer exists anywhere:';

  @override
  String get csMissingReplaceAction => 'Replace with a blank page';

  @override
  String csMissingReplaceAll(int count) {
    return 'Replace all ($count)';
  }

  @override
  String csMissingReplaceConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Replace $count pages with blank pages?',
      one: 'Replace the page with a blank one?',
    );
    return '$_temp0';
  }

  @override
  String csMissingReplaceConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The blank pages sync to all your devices. If the originals still exist on another device, they will be overwritten.',
      one:
          'The blank page syncs to all your devices. If the original still exists on another device, it will be overwritten.',
    );
    return '$_temp0';
  }

  @override
  String get csMissingDeleteConfirmTitle => 'Delete the page?';

  @override
  String get csMissingDeleteConfirmBody =>
      'The page is removed from the notebook on all synced devices.';

  @override
  String csSyncProgressCount(int done, int total) {
    return 'Syncing $done/$total';
  }

  @override
  String get csSyncing => 'Syncing…';

  @override
  String csShapeRecognizedLabel(String shape) {
    return 'Shape: $shape';
  }

  @override
  String get csConfirmShapeSemantics => 'Confirm recognized shape';

  @override
  String get csConfirm => 'Confirm';

  @override
  String get csCancelShapeSemantics => 'Cancel recognized shape';

  @override
  String csTapToPlaceSymbol(String name) {
    return 'Tap to place: $name';
  }

  @override
  String get csCancelSymbolInsertSemantics => 'Cancel symbol insertion';

  @override
  String get csTapToPlaceCopy => 'Tap to place the copy';

  @override
  String get csCancelPasteSemantics => 'Cancel paste';

  @override
  String get csNewPage => 'New page';

  @override
  String get csImageCopied => 'Image copied';

  @override
  String get csImageCut => 'Image cut';

  @override
  String get csImageCommentTitle => 'Image comment';

  @override
  String get csAddCommentHint => 'Add a comment...';

  @override
  String get csRemove => 'Remove';

  @override
  String get csCut => 'Cut';

  @override
  String get csDuplicate => 'Duplicate';

  @override
  String get csSelectionDuplicated => 'Selection duplicated';

  @override
  String get csChangeColor => 'Change color';

  @override
  String get csThickness => 'Thickness';

  @override
  String get csDelete => 'Delete';

  @override
  String get csFingerWrites => 'Finger writes';

  @override
  String get csMore => 'More';

  @override
  String get csPresentationMode => 'Presentation mode';

  @override
  String get csPresentationModeSub =>
      'Fullscreen with no tools, great for showing pages';

  @override
  String get csLaserSub => 'Point at things without leaving a mark';

  @override
  String get csDarkPage => 'Dark page';

  @override
  String get csDarkPageSub => 'Show the page dark; your notes are not changed';

  @override
  String get csRecognizeHandwriting => 'Recognize handwriting';

  @override
  String get csRecognizeHandwritingSub =>
      'Turns ink into searchable text (on-device)';

  @override
  String get csRecognizeInProgress => 'Recognizing…';

  @override
  String get csRecognizeNothing => 'No text recognized.';

  @override
  String csRecognizeDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines recognized',
      one: '$count line recognized',
    );
    return '$_temp0.';
  }

  @override
  String csRecognizeFailed(String error) {
    return 'Recognition failed: $error';
  }

  @override
  String get csShareLink => 'Share via link';

  @override
  String get csShareLinkSub =>
      'Uploads a PDF to your Nextcloud and creates a public link';

  @override
  String get csShareLinkInProgress => 'Creating link…';

  @override
  String get csShareLinkTitle => 'Public link';

  @override
  String get csShareLinkBody =>
      'Anyone with this link can view the PDF. Revocable from your Nextcloud.';

  @override
  String get csShareLinkCopied => 'Link copied to clipboard.';

  @override
  String csShareLinkFailed(String error) {
    return 'Sharing failed: $error';
  }

  @override
  String get csCopyLink => 'Copy link';

  @override
  String get csShare => 'Share';

  @override
  String get csRevokeLink => 'Revoke link';

  @override
  String get csRevokeLinkDone => 'Link revoked.';

  @override
  String get csShareLinkUpdate => 'Update shared PDF';

  @override
  String get csShareLinkUpdated => 'PDF updated.';

  @override
  String get csChangeSelectionColor => 'Change selection color';

  @override
  String get csSelectionThickness => 'Selection thickness';

  @override
  String csWidthPx(String width) {
    return '$width px';
  }

  @override
  String get csFlipHorizontal => 'Flip horizontally';

  @override
  String get csFlipVertical => 'Flip vertically';

  @override
  String get csCopyAsImage => 'Copy as image';

  @override
  String get csPasteInAnotherNotebook => 'Paste into another notebook…';

  @override
  String get csKeyDelete => 'Del';

  @override
  String get csCreateSymbol => 'Create symbol';

  @override
  String get csSelect => 'Select';

  @override
  String get csImportFile => 'Import file…';

  @override
  String get csInsertText => 'Insert text';

  @override
  String csInsertSymbolCount(int count) {
    return 'Insert symbol ($count)';
  }

  @override
  String get csClearPage => 'Clear page';

  @override
  String get csExportPng => 'Export PNG';

  @override
  String get csExportPdf => 'Export PDF';

  @override
  String get csClearPageConfirmBody =>
      'All elements on this page will be deleted. Continue?';

  @override
  String get csClear => 'Clear';

  @override
  String get csCreateSymbolTitle => 'Create reusable symbol';

  @override
  String get csSymbolNameLabel => 'Symbol name';

  @override
  String get csLibraryLabel => 'Library:';

  @override
  String get csNoLibraryNotice =>
      'No existing library. A \"Symbols\" library will be created.';

  @override
  String get csCreate => 'Create';

  @override
  String csSymbolCreated(String name) {
    return 'Symbol \"$name\" created!';
  }

  @override
  String csSaveFileDialogTitle(String fileName) {
    return 'Save $fileName';
  }

  @override
  String get csExportCurrentPagePng => 'Current page (PNG)';

  @override
  String get csExportCurrentChapter => 'Current chapter';

  @override
  String get csExportEntireNotebook => 'Entire notebook';

  @override
  String csExportingPages(int count) {
    return 'Exporting $count pages...';
  }

  @override
  String csChooseFolderForImages(int count) {
    return 'Choose a folder for the $count images';
  }

  @override
  String csPngExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'PNG exported ($_temp0)';
  }

  @override
  String csExportError(String error) {
    return 'Export error: $error';
  }

  @override
  String get csExportCurrentPage => 'Current page';

  @override
  String csGeneratingPdf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'Generating PDF ($_temp0)...';
  }

  @override
  String csPdfExportError(String error) {
    return 'PDF export error: $error';
  }

  @override
  String csPdfExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'PDF exported: $_temp0';
  }

  @override
  String get csChapterSeparatorEyebrow => 'CHAPTER';

  @override
  String get csSelectionCopiedAsImage => 'Selection copied as image';

  @override
  String csCopyImageError(String error) {
    return 'Image copy error: $error';
  }

  @override
  String get csExport => 'Export';

  @override
  String csPageNumber(int number) {
    return 'Page $number';
  }

  @override
  String csPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return '$_temp0';
  }

  @override
  String get csExportChapterTitle => 'Export chapter';

  @override
  String get csExportNotebookTitle => 'Export entire notebook';

  @override
  String get csChapterSeparatorQuestion =>
      'Insert a separator page before each chapter?';

  @override
  String get csYesWithSeparators => 'Yes, with separators';

  @override
  String get csNoPagesOnly => 'No, pages only';

  @override
  String csTotalPages(int count) {
    return 'Total pages: $count';
  }

  @override
  String csFromPage(int page) {
    return 'From page: $page';
  }

  @override
  String csToPage(int page) {
    return 'To page: $page';
  }

  @override
  String csWillExportPages(int count, int start, int end) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages will be exported ($start–$end)',
      one: '$count page will be exported ($start–$end)',
    );
    return '$_temp0';
  }

  @override
  String csChapterLabelWithCount(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return '$title ($_temp0)';
  }

  @override
  String get csGoToPage => 'Go to page';

  @override
  String get csDuplicatePage => 'Duplicate page';

  @override
  String get csNewPageAfter => 'New page after';

  @override
  String get csDeletePageConfirmTitle => 'Delete the page?';

  @override
  String csDeletePageConfirmBody(int number) {
    return 'Page $number and all its content will be deleted.';
  }

  @override
  String get csExportAsPdf => 'Export as PDF';

  @override
  String get csExportAsPng => 'Export as PNG';

  @override
  String get csExportAsLatex => 'Export as LaTeX';

  @override
  String get csExportLatexSubtitle =>
      'Math, text and circuits read from your handwriting. Check the result.';

  @override
  String csGeneratingLatex(int page, int total) {
    return 'Reading page $page of $total…';
  }

  @override
  String get csLatexExported => 'LaTeX exported';

  @override
  String get csExportAsMarkdown => 'Export as Markdown';

  @override
  String get csExportMarkdownSubtitle =>
      'A note for Obsidian and other Markdown apps, read from your handwriting. Check the result.';

  @override
  String get csMarkdownExported => 'Markdown exported';

  @override
  String get csExportAsNotebook => 'Export as .abelnote (native)';

  @override
  String get csExportNotebookSubtitle =>
      'Native format, full vector quality (for backup or transfer)';

  @override
  String get csGeneratingNotebook => 'Generating .abelnote…';

  @override
  String csNotebookExported(String size) {
    return '.abelnote exported ($size KB)';
  }

  @override
  String csNotebookExportError(String error) {
    return '.abelnote export error: $error';
  }

  @override
  String get csImageOrPdf => 'Image or PDF';

  @override
  String get csChangePaperType => 'Change paper type';

  @override
  String get csPenToMonitor => 'Pen → Monitor';

  @override
  String get csPenToMonitorSubtitle => 'Restrict the pen to a single screen';

  @override
  String get csPaperType => 'Paper type';

  @override
  String get csPaperBlank => 'Blank';

  @override
  String get csPaperLinedNarrow => 'Narrow lines';

  @override
  String get csPaperLinedWide => 'Wide lines';

  @override
  String get csPaperGrid => 'Grid';

  @override
  String get csPaperDotted => 'Dotted';

  @override
  String get csPaperCornell => 'Cornell';

  @override
  String get csPaperIsometric => 'Isometric';

  @override
  String get csPaperMusic => 'Music staff';

  @override
  String get csPaperApplyTo => 'Apply to';

  @override
  String get csPaperThisPage => 'This page';

  @override
  String get csPaperAllPages => 'All pages';

  @override
  String get csLineSpacing => 'Spacing';

  @override
  String csLineSpacingMm(String value) {
    return '$value mm';
  }

  @override
  String get csMapPenToMonitor => 'Map pen to a monitor';

  @override
  String csPenMappedTo(String monitor) {
    return 'Pen mapped to $monitor';
  }

  @override
  String get csAllMonitors => 'All monitors';

  @override
  String get csAllMonitorsSubtitle => 'Reset (pen across the whole desktop)';

  @override
  String get csPenReset => 'Pen reset';

  @override
  String get csShapeLine => 'Line';

  @override
  String get csShapeCircle => 'Circle';

  @override
  String get csShapeRectangle => 'Rectangle';

  @override
  String get csShapeTriangle => 'Triangle';

  @override
  String get csShapeArrow => 'Arrow';

  @override
  String get csInvalidRangeError => 'Enter a valid range (e.g. 1–10).';

  @override
  String get csImportPdfTitle => 'Import PDF';

  @override
  String csAllPagesWithCount(int count) {
    return 'All pages ($count)';
  }

  @override
  String get csAllPages => 'All pages';

  @override
  String get csCustomRange => 'Custom range';

  @override
  String get csFromLabel => 'From';

  @override
  String get csToLabel => 'To';

  @override
  String get csImport => 'Import';

  @override
  String libErrorGeneric(String error) {
    return 'Error: $error';
  }

  @override
  String libErrorOpen(String error) {
    return 'Error opening: $error';
  }

  @override
  String get libImportCannotReadFile => 'Unable to read the file';

  @override
  String get libImportInProgress => 'Importing…';

  @override
  String get libServiceUnavailable => 'Service unavailable';

  @override
  String libImportedTitleSuffix(String title) {
    return '$title (imported)';
  }

  @override
  String libImportSuccess(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'Imported: \"$title\" ($_temp0)';
  }

  @override
  String get libImportCorruptedFile =>
      'This file isn\'t a valid AbelNotes notebook. It may be incomplete or damaged.';

  @override
  String get libExport => 'Export';

  @override
  String get libImportOneNoteUnreadable =>
      'AbelNotes can\'t read this OneNote file. It may use a format the importer doesn\'t support yet, or be damaged.';

  @override
  String libErrorImport(String error) {
    return 'Import error: $error';
  }

  @override
  String libErrorCreate(String error) {
    return 'Error creating: $error';
  }

  @override
  String get libSketchDefaultTitle => 'Sketch';

  @override
  String libErrorCreateSketch(String error) {
    return 'Error creating sketch: $error';
  }

  @override
  String get libRemoveFromFavorites => 'Remove from favorites';

  @override
  String get libAddToFavorites => 'Add to favorites';

  @override
  String get libRename => 'Rename';

  @override
  String get libChangeCover => 'Change cover';

  @override
  String get libCoverColor => 'Color';

  @override
  String get libCoverPattern => 'Pattern';

  @override
  String get libCoverApply => 'Apply';

  @override
  String get libCoverStyleAuto => 'Automatic (from paper type)';

  @override
  String get libCoverStylePlain => 'Solid';

  @override
  String get libCoverStylePinstripe => 'Pinstripe';

  @override
  String get libCoverStyleDiagonal => 'Diagonal stripes';

  @override
  String get libCoverStylePolka => 'Polka dots';

  @override
  String get libCoverStyleGingham => 'Gingham';

  @override
  String get libCoverStyleWaves => 'Waves';

  @override
  String get libCoverStyleLabel => 'Label';

  @override
  String get libCoverStyleTwoTone => 'Two-tone';

  @override
  String get libCoverStyleSheen => 'Sheen';

  @override
  String get libMoveToFolder => 'Move to folder';

  @override
  String get libNoFolder => 'No folder';

  @override
  String get libNewFolder => 'New folder';

  @override
  String get libRenameFolder => 'Rename folder';

  @override
  String get libFolderNameHint => 'Folder name';

  @override
  String get libAllNotebooks => 'All';

  @override
  String get libDeleteFolder => 'Delete folder';

  @override
  String libDeleteFolderTitle(String name) {
    return 'Delete folder \"$name\"?';
  }

  @override
  String get libDeleteFolderBody =>
      'Notebooks inside it aren\'t deleted. They stay in the library with no folder.';

  @override
  String get libDelete => 'Delete';

  @override
  String get libDeleteNotebookTitle => 'Delete this notebook?';

  @override
  String get libDeleteNotebookBody =>
      'It will be moved to the trash. You can restore it from Settings > Storage.';

  @override
  String get libCancel => 'Cancel';

  @override
  String get libRenameNotebookTitle => 'Rename notebook';

  @override
  String get libSave => 'Save';

  @override
  String get libSortTitle => 'Sort';

  @override
  String get libAppName => 'AbelNotes';

  @override
  String get libSearchHintShort => 'Search…';

  @override
  String get libSearchHintNotebooks => 'Search notebooks…';

  @override
  String get libSettingsTooltip => 'Settings';

  @override
  String get libMoreTooltip => 'More';

  @override
  String get libViewAsList => 'List view';

  @override
  String get libViewAsGrid => 'Grid view';

  @override
  String libSortWithLabel(String sortLabel) {
    return 'Sort: $sortLabel';
  }

  @override
  String get libImportNotebookMenu => 'Import…';

  @override
  String get libYourNotebooks => 'Your notebooks';

  @override
  String libItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '$count item',
    );
    return '$_temp0';
  }

  @override
  String get libNewNotebook => 'New notebook';

  @override
  String get libSketches => 'Sketches';

  @override
  String get libInfiniteSpace => 'infinite space';

  @override
  String get libShowAll => 'Show all';

  @override
  String get libShowLess => 'Show less';

  @override
  String get libNewSketch => 'New sketch';

  @override
  String get libNew => 'New';

  @override
  String libPagesAbbrev(int count) {
    return '$count pg.';
  }

  @override
  String libPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return '$_temp0';
  }

  @override
  String get libSyncingWithServer => 'Syncing with the server…';

  @override
  String libDownloadingProgress(int done, int total) {
    return 'Downloading $done/$total notebooks…';
  }

  @override
  String get libLoadingNotebooks => 'Loading notebooks…';

  @override
  String get libLoadingNotebooksFromServer =>
      'Loading notebooks from the server…';

  @override
  String get libTimeNow => 'now';

  @override
  String libTimeMinutesAgo(int count) {
    return '$count min ago';
  }

  @override
  String libTimeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '$count hour ago',
    );
    return '$_temp0';
  }

  @override
  String libTimeDaysAgo(int count) {
    return '${count}d ago';
  }

  @override
  String libTimeWeeksAgo(int count) {
    return '$count wk ago';
  }

  @override
  String libTimeMonthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months ago',
      one: '$count month ago',
    );
    return '$_temp0';
  }

  @override
  String libTimeYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years ago',
      one: '$count year ago',
    );
    return '$_temp0';
  }

  @override
  String get libNotebookTitleLabel => 'Title';

  @override
  String get libCoverLabel => 'Cover';

  @override
  String get libPaperLabel => 'Paper';

  @override
  String get libPaperBlank => 'Blank';

  @override
  String get libPaperLined => 'Lined';

  @override
  String get libPaperGrid => 'Grid';

  @override
  String get libPaperDotted => 'Dotted';

  @override
  String get pageSizeLabel => 'Page size';

  @override
  String get pageSizeLetter => 'Letter';

  @override
  String get pageSizeLegal => 'Legal';

  @override
  String get pageSizeSquare => 'Square';

  @override
  String get pageSizePortrait => 'Portrait';

  @override
  String get pageSizeLandscape => 'Landscape';

  @override
  String get pageSizeCustom => 'Custom';

  @override
  String get pageSizeWidthMm => 'Width (mm)';

  @override
  String get pageSizeHeightMm => 'Height (mm)';

  @override
  String get pageSizeRange => 'From 50 to 600 mm';

  @override
  String get pageSizeApply => 'Apply';

  @override
  String pageSizeCustomMm(String width, String height) {
    return '$width × $height mm';
  }

  @override
  String get libCreate => 'Create';

  @override
  String get setSectionGeneral => 'General';

  @override
  String get setSectionInput => 'Stylus & input';

  @override
  String get setSectionSync => 'Sync';

  @override
  String get setSectionStorage => 'Storage';

  @override
  String get setSectionShortcuts => 'Shortcuts';

  @override
  String get setSectionAdvanced => 'Advanced';

  @override
  String get setSectionAbout => 'About';

  @override
  String get setBackToLibrary => 'Library';

  @override
  String get setSettingsTitle => 'Settings';

  @override
  String get setThemeLabel => 'Theme';

  @override
  String get setThemeLight => 'Light';

  @override
  String get setThemePaper => 'Paper';

  @override
  String get setThemeDark => 'Dark';

  @override
  String get setEink => 'E-ink display';

  @override
  String get setEinkSub =>
      'Black and white, no animations, shadows or blur. Auto turns it on for e-ink tablets.';

  @override
  String get setEinkAuto => 'Auto';

  @override
  String get setEinkOn => 'On';

  @override
  String get setEinkOff => 'Off';

  @override
  String get setLanguage => 'Language';

  @override
  String get setLanguageSub => 'Interface language';

  @override
  String get setLanguageItalian => 'Italiano';

  @override
  String get setFavoritesFirst => 'Favorites first';

  @override
  String get setFavoritesFirstSub =>
      'Show favorite notebooks at the top of the library';

  @override
  String get setStylusOnly => 'Stylus only';

  @override
  String get setStylusOnlySub =>
      'Ignores finger touch while writing. Pinch and pan still work with two fingers.';

  @override
  String get setStylusOnlyWaiting =>
      'Starts the first time you use a stylus on this device. Until then your finger writes.';

  @override
  String get setPressureThickness => 'Pressure → thickness';

  @override
  String get setPressureThicknessSub =>
      'Stroke modulation based on stylus pressure';

  @override
  String get setSpeedThickness => 'Speed → thickness';

  @override
  String get setSpeedThicknessSub => 'Writing faster makes the stroke thinner';

  @override
  String get setStrokeContinuation => 'Stroke continuation';

  @override
  String get setStrokeContinuationSub =>
      'Compensates for brief sensor interruptions (e.g. the dot of an i)';

  @override
  String get setPencilDoubleTap => 'Pencil double-tap';

  @override
  String get setPencilDoubleTapSub =>
      'Double-tap the Apple Pencil to switch between pen and eraser';

  @override
  String get setFillShapes => 'Fill shapes';

  @override
  String get setFillShapesSub =>
      'Recognized circles, rectangles and triangles get a light tint of the ink color';

  @override
  String get setTapUndo => 'Finger tap to undo';

  @override
  String get setTapUndoSub => 'Tap with two fingers to undo, three to redo';

  @override
  String get setLaserInDock => 'Laser pointer in toolbar';

  @override
  String get setLaserInDockSub => 'Show the laser next to the highlighter';

  @override
  String get setPenButton => 'Pen side button';

  @override
  String get setPenButtonSub =>
      'What the pen does while you hold its button (the S Pen\'s only one)';

  @override
  String get setPenButton2 => 'Second side button';

  @override
  String get setPenButton2Sub =>
      'On pens with two buttons, the one further from the tip';

  @override
  String get setPenButtonHand => 'Hand';

  @override
  String get setPenButtonNone => 'None';

  @override
  String get setPenDoubleTap => 'Pen double tap';

  @override
  String get setPenSwipeUp => 'Pen swipe up';

  @override
  String get setPenSwipeDown => 'Pen swipe down';

  @override
  String get setHonorSwipeMode => 'HONOR page turning';

  @override
  String get setHonorSwipeEnabled => 'System page turning is enabled.';

  @override
  String get setHonorSwipeDisabled =>
      'System page turning is disabled. Enable it in HONOR settings to use pen swipes.';

  @override
  String get setHonorSwipeDisabledTitle => 'Pen swipes are disabled';

  @override
  String get setHonorSwipeOpenAction => 'Open HONOR settings';

  @override
  String get setHonorSwipeUnknown =>
      'System setting unavailable. Check that page turning is enabled in HONOR settings.';

  @override
  String get setHonorSwipeOpen => 'HONOR settings';

  @override
  String get setHonorSwipeOpenFailed =>
      'Could not open HONOR settings. Open the stylus settings manually.';

  @override
  String get setPenGestureEraser => 'Pen / eraser';

  @override
  String get setPenGesturePrevious => 'Previous tool';

  @override
  String get setPenGesturePanel => 'Tool panel';

  @override
  String get setPenGestureThicker => 'Thicker stroke';

  @override
  String get setPenGestureThinner => 'Thinner stroke';

  @override
  String get setSyncConnectedDesc =>
      'Connected to a WebDAV server. Notebooks sync across all your devices.';

  @override
  String get setSyncDriveDesc =>
      'Connected to Google Drive. Notebooks sync across all your devices.';

  @override
  String get setSyncLocalOnlyDesc =>
      'Local-only mode: notebooks stay on this device. Connect a WebDAV server to access them from multiple devices.';

  @override
  String get setSyncWebdav => 'Nextcloud / WebDAV';

  @override
  String setSyncAccountInfo(String host, String username) {
    return '$host · $username';
  }

  @override
  String get setSyncNoServer => 'No server connected';

  @override
  String get setDisconnect => 'Disconnect';

  @override
  String get setConnect => 'Connect';

  @override
  String get setDisconnectTitle => 'Disconnect the server?';

  @override
  String get setDisconnectBody =>
      'Notebooks already downloaded stay on this device. Syncing stops until you reconnect.';

  @override
  String get setCheckCert => 'Verify server certificate';

  @override
  String get setCertCheckFailed =>
      'Unable to verify the server\'s certificate.';

  @override
  String get setCertUnchanged =>
      'The certificate hasn\'t changed since the last connection.';

  @override
  String get setCertChangedTitle => 'New certificate detected';

  @override
  String setCertChangedBody(String oldFingerprint, String newFingerprint) {
    return 'The server is presenting a fingerprint different from the one saved. If you renewed the certificate yourself, confirm to keep syncing. If you didn\'t, CANCEL and check your network before retrying.\n\nSaved fingerprint: $oldFingerprint\nCurrent fingerprint: $newFingerprint';
  }

  @override
  String get setCertConfirmNew => 'Confirm new certificate';

  @override
  String get setCancel => 'Cancel';

  @override
  String get setShortcutPen => 'Pen';

  @override
  String get setShortcutUndo => 'Undo';

  @override
  String get setShortcutBrush => 'Brush';

  @override
  String get setShortcutRedo => 'Redo';

  @override
  String get setShortcutEraser => 'Eraser';

  @override
  String get setShortcutSelectAll => 'Select all';

  @override
  String get setShortcutLasso => 'Lasso';

  @override
  String get setShortcutCopy => 'Copy';

  @override
  String get setShortcutHand => 'Hand';

  @override
  String get setShortcutCut => 'Cut';

  @override
  String get setShortcutText => 'Text';

  @override
  String get setShortcutPaste => 'Paste';

  @override
  String get setShortcutShape => 'Shape';

  @override
  String get setShortcutDuplicate => 'Duplicate';

  @override
  String get setShortcutChangePage => 'Change page';

  @override
  String get setShortcutSave => 'Save';

  @override
  String get setShortcutFit => 'Fit';

  @override
  String get setShortcutCheatSheet => 'Cheat sheet';

  @override
  String get setKeyboardShortcutsTitle => 'Keyboard shortcuts';

  @override
  String get setClearCache => 'Clear cache';

  @override
  String get setClearCacheSub =>
      'Removes temporary files. Notebooks are not touched.';

  @override
  String get setClear => 'Clear';

  @override
  String get setTrash => 'Trash';

  @override
  String get setTrashSub => 'Deleted notebooks, restorable';

  @override
  String get setOpenTrash => 'Open trash';

  @override
  String get setClearCacheDone => 'Cache cleared.';

  @override
  String get setExportLibrary => 'Export library';

  @override
  String get setExportLibrarySub =>
      'Saves every notebook into a single zip archive.';

  @override
  String get setExport => 'Export';

  @override
  String get setExportLibraryEmpty => 'No notebooks to export.';

  @override
  String setExportLibraryDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Exported $count notebooks',
      one: 'Exported $count notebook',
    );
    return '$_temp0.';
  }

  @override
  String setExportLibraryFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String setExportLibraryProgress(int done, int total) {
    return 'Exporting $done of $total…';
  }

  @override
  String get setExportLibraryCancelled => 'Export cancelled.';

  @override
  String setTrashPurgeTitle(String title) {
    return 'Permanently delete \"$title\"?';
  }

  @override
  String get setTrashPurgeBody => 'You won\'t be able to recover it.';

  @override
  String get setTrashPurge => 'Delete forever';

  @override
  String get setTrashEmptyTitle => 'Empty trash?';

  @override
  String get setTrashEmptyBody =>
      'Every notebook in the trash will be permanently deleted.';

  @override
  String get setTrashEmpty => 'Empty trash';

  @override
  String get setTrashEmptyState => 'Trash is empty.';

  @override
  String get setTrashRestore => 'Restore';

  @override
  String get setAdvancedIntro =>
      'Recovery tools for rare cases of a notebook stuck in sync. Use them only if sync keeps failing after a normal \"Force sync\" from the library.';

  @override
  String get setForceReloadTitle => 'Force reload notebook from server';

  @override
  String get setForceReloadDesc =>
      'Re-downloads the entire notebook content from the server\'s delta folder and overwrites the local copy. Useful if the page count looks wrong or the notebook won\'t open. No server-side data is lost.';

  @override
  String setErrorGeneric(String error) {
    return 'Error: $error';
  }

  @override
  String setPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return '$_temp0';
  }

  @override
  String get setReload => 'Reload';

  @override
  String get setCloseNotebookFirst =>
      'Close the notebook before reloading it from the server.';

  @override
  String setReloadConfirmTitle(String title) {
    return 'Reload \"$title\"?';
  }

  @override
  String get setReloadConfirmBody =>
      'Re-downloads metadata, document, pages and assets from the server\'s delta folder. The local copy is replaced.\n\nLocal changes not yet synced will be lost. Continue?';

  @override
  String setReloadInProgress(String title) {
    return 'Reloading \"$title\"…';
  }

  @override
  String get setNotConnectedWebdav => 'Not connected to a WebDAV server.';

  @override
  String setReloadDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return '\"$title\" reloaded: $_temp0.';
  }

  @override
  String setReloadFailed(String error) {
    return 'Reload failed: $error';
  }

  @override
  String get setAboutTagline => 'A local-first handwriting app.';

  @override
  String get setAboutOffline =>
      'Works offline; syncing with Nextcloud, Google Drive or WebDAV is optional.';

  @override
  String setAboutVersion(String version, String commit) {
    return 'Version $version · build $commit';
  }

  @override
  String get setReportProblem => 'Report a problem';

  @override
  String get setReportProblemSub =>
      'Copies the error log to the clipboard to attach to your report.';

  @override
  String get setCopyLog => 'Copy log';

  @override
  String get setReportProblemEmpty => 'No errors logged.';

  @override
  String get setCopyLogDone => 'Log copied to clipboard.';

  @override
  String get setDetailedLog => 'Detailed log';

  @override
  String get setDetailedLogSub =>
      'Also records sync and pen details, so a copied log explains a problem better. Leave it off when you don\'t need it.';

  @override
  String get setContribute => 'Help improve recognition';

  @override
  String get setContributeSub =>
      'Write a few formulas and circuit symbols on contribute.abelnotes.app. The app never sends your notes: samples leave only from that page, when you choose to send them.';

  @override
  String get setContributeOpen => 'Open page';

  @override
  String get onbManagedServerTitle => 'AbelNotes managed server';

  @override
  String get driveSignInFailed =>
      'Google sign-in didn\'t complete. Nothing was changed.';

  @override
  String get driveSignInCancelled => 'Sign-in cancelled.';

  @override
  String get driveNotConfigured =>
      'This build has no Google credentials, so Drive sync is unavailable.';

  @override
  String get driveNoKeyring =>
      'This system has no secure storage, so the Google account can\'t be kept safely. Drive sync is unavailable here.';

  @override
  String get driveConnectedTitle => 'Google Drive connected';

  @override
  String get setSyncDriveTitle => 'Google Drive';

  @override
  String get setSyncDriveConnected =>
      'Notebooks sync through your Google Drive.';

  @override
  String get setSyncDriveNotConnected => 'Not connected.';

  @override
  String get setSyncDriveDesktopOnly => 'Available on computer for now.';

  @override
  String get setDriveDisconnectTitle => 'Disconnect Google Drive?';

  @override
  String get setDriveDisconnectBody =>
      'Notebooks already in your Drive stay there. This app only stops syncing to them. Notebooks on this device are untouched.';

  @override
  String get setDriveDisconnectConfirm => 'Disconnect';

  @override
  String get setSyncOneBackendNote =>
      'Notebooks sync to one place at a time: your own server or your Google Drive.';

  @override
  String get setSyncSwitchTitle => 'Move sync to Google Drive?';

  @override
  String get setSyncSwitchBody =>
      'Your notebooks stay on this device and are uploaded to your Google Drive. The copies already on your server stay where they are, but stop receiving updates from then on. Nothing is deleted.';

  @override
  String get setSyncSwitchConfirm => 'Move to Drive';

  @override
  String get setSyncInactiveNote =>
      'Configured, but not in use: sync is going to the other destination.';

  @override
  String libPendingNewDrive(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notebooks aren\'t on Google Drive yet: $names',
      one: '\"$names\" isn\'t on Google Drive yet',
    );
    return '$_temp0';
  }

  @override
  String libPendingNewServer(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notebooks aren\'t on your server yet: $names',
      one: '\"$names\" isn\'t on your server yet',
    );
    return '$_temp0';
  }

  @override
  String libPendingChanges(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Changes to $count notebooks not uploaded yet: $names',
      one: 'Changes to \"$names\" not uploaded yet',
    );
    return '$_temp0';
  }

  @override
  String get libPendingUploadsHint =>
      'They stay on this device meanwhile. Leave the app open a moment.';

  @override
  String get libDeleteRemotePending =>
      'Deleted here. Removing it from the cloud failed: it will be retried automatically.';

  @override
  String libPendingRemoteDeletes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notebooks deleted here, still to remove from the cloud',
      one: '$count notebook deleted here, still to remove from the cloud',
    );
    return '$_temp0';
  }

  @override
  String get libPendingRemoteDeletesHint =>
      'Until it\'s gone, your other devices can still see it. Retrying as soon as the connection is back.';

  @override
  String get libServerUnreachable => 'Server not reachable';

  @override
  String get libServerUnreachableHint =>
      'Changes stay on this device and upload as soon as the connection is back.';

  @override
  String get libStorageFullDrive => 'Your Google Drive is full';

  @override
  String get libStorageFullServer => 'Your server is out of space';

  @override
  String get libStorageFullBody =>
      'Notebooks stay safe on this device, but they can\'t be uploaded until you free some space. Google Drive is shared with Gmail and Photos.';

  @override
  String get libStorageFullBodyServer =>
      'Notebooks stay safe on this device, but they can\'t be uploaded until space is freed on the server.';

  @override
  String get libKeepOnDevice => 'Keep on this device only';

  @override
  String get libResumeSync => 'Sync this notebook again';

  @override
  String get libKeepOnDeviceTitle => 'Keep this notebook on this device?';

  @override
  String get libKeepOnDeviceBody =>
      'It stops being uploaded, and other devices won\'t receive it any more. It stays fully usable here.';

  @override
  String get libKeepOnDeviceRemoveCopy =>
      'Also delete the copy already uploaded';

  @override
  String get libKeepOnDeviceConfirm => 'Keep here only';

  @override
  String get libLocalOnlyDone => 'Kept on this device only.';

  @override
  String get syncLocalOnlyTooltip => 'Kept on this device only';

  @override
  String get libFreeSpace => 'Free up space on this device';

  @override
  String get libKeepOnThisDevice => 'Download to this device';

  @override
  String get libFreeSpaceTitle => 'Remove this notebook from this device?';

  @override
  String get libFreeSpaceBody =>
      'The notebook stays on the remote and on your other devices. Here it becomes a card you can tap to download it again. Until you do, it can\'t be opened offline and search won\'t look inside it.';

  @override
  String get libFreeSpaceConfirm => 'Free up space';

  @override
  String libFreeSpaceDone(String size) {
    return 'Removed from this device. $size freed.';
  }

  @override
  String get libFreeSpaceNotSynced =>
      'This notebook has changes the remote doesn\'t have yet. It will be possible once they\'re uploaded.';

  @override
  String get libFreeSpaceOpenNotebook => 'Close the notebook first.';

  @override
  String get libKeepOnThisDeviceDone =>
      'It will be downloaded to this device again.';

  @override
  String get syncNotOnDeviceTooltip => 'On the remote, not on this device';

  @override
  String get onbDriveShort => 'Google Drive';

  @override
  String get onbDriveUnavailable => 'Not available in this build';

  @override
  String get onbLicenseNote =>
      'Free and open-source software (AGPL-3.0). \"AbelNotes\" is a trademark of the project.';

  @override
  String logConnectionError(String error) {
    return 'Connection error: $error';
  }

  @override
  String get logCertificateChanged =>
      'The server\'s certificate changed since the last connection. If that was you (e.g. certificate renewal), go to Settings > Sync to confirm the new fingerprint.';

  @override
  String get logCertConfirmTitle => 'Verify server identity';

  @override
  String get logCertConfirmBody =>
      'First connection to this server. Compare this fingerprint with your server\'s (e.g. from the command line) before continuing:';

  @override
  String get logCertConfirmTrust => 'I trust it, continue';

  @override
  String get logBackTooltip => 'Back';

  @override
  String get logTitle => 'Connect your Nextcloud';

  @override
  String get logSubtitle =>
      'Any WebDAV / Nextcloud server (VPS, self-hosted, LAN). No third-party cloud.';

  @override
  String get logServerUrlLabel => 'Server URL';

  @override
  String get logServerUrlHint => 'https://cloud.example.com';

  @override
  String get logServerUrlRequired => 'Enter the server URL';

  @override
  String get logServerUrlInvalid => 'Must start with http:// or https://';

  @override
  String get logUsernameLabel => 'Username';

  @override
  String get logUsernameRequired => 'Username required';

  @override
  String get logPasswordLabel => 'Password / App Password';

  @override
  String get logPasswordRequired => 'Password required';

  @override
  String get logAppPasswordHint =>
      'Recommended: an App Password generated from Nextcloud settings.';

  @override
  String get logServerTypeNextcloud => 'Nextcloud / ownCloud';

  @override
  String get logServerTypeWebdav => 'Other WebDAV';

  @override
  String get logServerUrlHintWebdav => 'https://dav.example.com/folder';

  @override
  String get logWebdavExperimental =>
      'Generic WebDAV backends (Synology, Seafile, rclone…) are experimental: only Nextcloud is fully tested. Keep backups of your notebooks.';

  @override
  String get logWebdavUrlHint =>
      'Full WebDAV URL, path included (e.g. Synology https://nas:5006/home, Seafile https://server/seafdav). Link sharing is unavailable on generic WebDAV.';

  @override
  String get logConnectButton => 'Connect';

  @override
  String get chromeBackToLibraryTooltip => 'Back to library';

  @override
  String get chromeLibrary => 'Library';

  @override
  String get chromeUnsaved => 'Unsaved';

  @override
  String get chromeMouseDrawsTooltip =>
      'Mouse draws. Tap to use it for selection';

  @override
  String get chromeMouseSelectsTooltip =>
      'Mouse selects. Tap to draw with the mouse';

  @override
  String get chromeUndo => 'Undo';

  @override
  String get chromeRedo => 'Redo';

  @override
  String get chromeAllPages => 'All pages';

  @override
  String get chromePrevPage => 'Previous page';

  @override
  String get chromeNextPage => 'Next page';

  @override
  String get chromePinPages => 'Pin beside the page';

  @override
  String get chromeUnpinPages => 'Unpin pages';

  @override
  String chromePageIndicator(String current, int total) {
    return '$current / $total';
  }

  @override
  String get chromePageShort => 'Page';

  @override
  String get chromeAddPage => 'Add page';

  @override
  String get chromeSymbols => 'Symbols';

  @override
  String get chromeExport => 'Export';

  @override
  String get chromeMore => 'More';

  @override
  String get chromeInsert => 'Insert';

  @override
  String get chromeToolPen => 'Pen · P';

  @override
  String get chromeToolHighlighter => 'Highlighter';

  @override
  String get chromeToolEraser => 'Eraser · E';

  @override
  String get chromeToolLasso => 'Lasso · L';

  @override
  String get chromeToolText => 'Text · T';

  @override
  String get chromeToolLaser => 'Laser';

  @override
  String get chromeToolPan => 'Hand · H';

  @override
  String get chromeDragToMoveBar => 'Drag to move the toolbar';

  @override
  String get chromeHoldForOptions => 'Hold or right-click for options';

  @override
  String chromeQuickPen(int n) {
    return 'Quick pen $n';
  }

  @override
  String get chromeAutoShape => 'Auto-shape';

  @override
  String get chromeLabelPen => 'Pen';

  @override
  String get chromeLabelBallpoint => 'Ballpoint';

  @override
  String get chromeLabelBrush => 'Brush';

  @override
  String get chromeLabelCalligraphy => 'Calligraphy';

  @override
  String get chromeLabelEraser => 'Eraser';

  @override
  String get chromeLabelLasso => 'Lasso';

  @override
  String get chromeLabelText => 'Text';

  @override
  String get chromeLabelShape => 'Shape';

  @override
  String get chromeLabelImage => 'Image';

  @override
  String get chromeLabelPan => 'Hand';

  @override
  String get chromeColorSection => 'Color';

  @override
  String get chromeColorEditHint => 'Long-press a color to change it';

  @override
  String get chromeRecentColors => 'Recent';

  @override
  String get chromeThicknessSection => 'Thickness';

  @override
  String chromeThicknessPx(String value) {
    return '$value px';
  }

  @override
  String get chromePreview => 'Preview';

  @override
  String get chromeModeSection => 'Mode';

  @override
  String get chromeEraserPerArea => 'By area';

  @override
  String get chromeEraserPerStroke => 'By stroke';

  @override
  String get chromeSizeSection => 'Size';

  @override
  String get chromePresetOverwrite => 'Overwrite with current';

  @override
  String get chromePresetReset => 'Reset to default';

  @override
  String get chromeNoPages => 'No pages';

  @override
  String chromePrevPageTooltip(int number) {
    return 'Previous page $number. Tap to go back';
  }

  @override
  String chromePageOfChapterTooltip(int number, int globalNumber) {
    return 'Page $number of the chapter · page $globalNumber of the notebook';
  }

  @override
  String chromePageTooltip(int number) {
    return 'Page $number';
  }

  @override
  String get chromeHexLabel => 'Hexadecimal';

  @override
  String get chromeCancel => 'Cancel';

  @override
  String get chromeApply => 'Apply';

  @override
  String get pmCreateChapterFirst => 'Create at least one chapter first.';

  @override
  String pmDeletePagesConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count pages?',
      one: 'Delete 1 page?',
    );
    return '$_temp0';
  }

  @override
  String get pmActionCannotBeUndone => 'This action cannot be undone.';

  @override
  String get pmCancel => 'Cancel';

  @override
  String get pmDelete => 'Delete';

  @override
  String pmSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get pmGoToPageTooltip => 'Go to page…';

  @override
  String get pmAddPage => 'Add page';

  @override
  String get pmClose => 'Close';

  @override
  String get pmNewChapter => 'New chapter';

  @override
  String get pmChapterNameHint => 'Chapter name';

  @override
  String pmPageDeleted(int number) {
    return 'Page $number deleted';
  }

  @override
  String get pmUndo => 'Undo';

  @override
  String get pmAssignChapter => 'Assign chapter';

  @override
  String get pmRename => 'Rename';

  @override
  String get pmRenameChapter => 'Rename chapter';

  @override
  String get pmDeleteChapter => 'Delete chapter';

  @override
  String pmDeleteChapterConfirm(String title) {
    return 'Delete \"$title\"? Its pages will remain, but without a chapter.';
  }

  @override
  String get pmGoToPage => 'Go to page';

  @override
  String pmPageRangeHint(int max) {
    return '1–$max';
  }

  @override
  String get pmGo => 'Go';

  @override
  String get pmOk => 'OK';

  @override
  String get pmInsertBefore => 'Insert before';

  @override
  String get pmInsertAfter => 'Insert after';

  @override
  String get pmDuplicate => 'Duplicate';

  @override
  String get pmMoveTo => 'Move to page…';

  @override
  String get pmMove => 'Move';

  @override
  String get pmMoveToPage => 'Move to page';

  @override
  String get pmChapterEllipsis => 'Chapter…';

  @override
  String get pmCorruptAssetTooltip =>
      'Asset corrupted on the server (truncated). Re-import the original PDF to recover';

  @override
  String get pmLoadingImageTooltip => 'Loading image from the server…';

  @override
  String get tedInsertTextTitle => 'Insert text';

  @override
  String get tedEditTextTitle => 'Edit text';

  @override
  String get tedBoldTooltip => 'Bold (Ctrl+B)';

  @override
  String get tedItalicTooltip => 'Italic (Ctrl+I)';

  @override
  String get tedUnderlineTooltip => 'Underline (Ctrl+U)';

  @override
  String get tedStrikethroughTooltip => 'Strikethrough';

  @override
  String get tedAlignLeft => 'Left';

  @override
  String get tedAlignCenter => 'Center';

  @override
  String get tedAlignRight => 'Right';

  @override
  String get tedWriteHereHint => 'Write here…';

  @override
  String get tedCancel => 'Cancel';

  @override
  String get tedInsert => 'Insert';

  @override
  String get cropTitle => 'Crop image';

  @override
  String get cropCancel => 'Cancel';

  @override
  String get cropConfirm => 'Crop';

  @override
  String get imgFontSmaller => 'Smaller text';

  @override
  String get imgFontLarger => 'Larger text';

  @override
  String get imgCrop => 'Crop';

  @override
  String get imgCopy => 'Copy';

  @override
  String get imgUnlock => 'Unlock';

  @override
  String get imgLock => 'Lock';

  @override
  String get imgDelete => 'Delete';

  @override
  String get imgDeselect => 'Deselect';

  @override
  String get imgMoreActions => 'More actions';

  @override
  String get imgBringToFront => 'Bring to front';

  @override
  String get imgSendToBack => 'Send to back';

  @override
  String get imgComment => 'Comment';

  @override
  String get imgFlipHChecked => 'Flip H ✓';

  @override
  String get imgFlipH => 'Flip H';

  @override
  String get imgCut => 'Cut';

  @override
  String get syncOkTooltip => 'Synced';

  @override
  String get syncPendingTooltip => 'Syncing…';

  @override
  String get syncOfflineTooltip => 'Offline';

  @override
  String get syncConflictTooltip => 'Conflict';

  @override
  String get confDecideLater => 'Decide later';

  @override
  String confTitlePageDeletedElsewhere(int pageNumber) {
    return 'Page $pageNumber deleted elsewhere';
  }

  @override
  String confTitleConflictPage(int pageNumber) {
    return 'Conflict: page $pageNumber';
  }

  @override
  String get confDeletionExplainer =>
      'You edited this page, but another device deleted it. Do you want to keep it or delete it?';

  @override
  String get confKeepPage => 'Keep the page';

  @override
  String get confLocalYours => 'Local (yours)';

  @override
  String get confRemoteOtherDevice => 'Remote (other device)';

  @override
  String get confKeepAllLocal => 'Keep all local';

  @override
  String get confAcceptAllRemote => 'Accept all remote';

  @override
  String confProgressIndicator(int current, int total, num decided) {
    String _temp0 = intl.Intl.pluralLogic(
      decided,
      locale: localeName,
      other: '$decided decided',
      one: '$decided decided',
    );
    return '$current / $total  ($_temp0)';
  }

  @override
  String get confApplyChoices => 'Apply choices';

  @override
  String confDecidedProgress(int decided, num total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'decided',
      one: 'decided',
    );
    return '$decided/$total $_temp0';
  }

  @override
  String get confJumpToConflict => 'Go to conflict';

  @override
  String confJumpDecidedCount(int decided, int total) {
    return '$decided/$total decided';
  }

  @override
  String confJumpItemPage(int pageNumber) {
    return 'Pg. $pageNumber';
  }

  @override
  String confJumpItemPageWithChapter(int pageNumber, String chapterName) {
    return 'Pg. $pageNumber · $chapterName';
  }

  @override
  String get confDismissDialogTitle => 'Cancel?';

  @override
  String get confDismissDialogBody =>
      'Unapplied choices will be lost. The local version will be kept.';

  @override
  String get confContinue => 'Continue';

  @override
  String get confCancel => 'Cancel';

  @override
  String get confModifiedJustNow => 'Just now';

  @override
  String confModifiedMinutesAgo(int minutes) {
    return '$minutes min ago';
  }

  @override
  String confModifiedHoursAgo(num hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours hours ago',
      one: '$hours hour ago',
    );
    return '$_temp0';
  }

  @override
  String get confDeletePage => 'Delete the page';

  @override
  String get confAsOnOtherDevice => 'As on the other device';

  @override
  String get symNewLibraryTitle => 'New library';

  @override
  String get symNewLibraryHint => 'Enter the library name';

  @override
  String get symRenameLibraryTitle => 'Rename library';

  @override
  String get symNewNameHint => 'New name';

  @override
  String get symDeleteLibraryTitle => 'Delete library';

  @override
  String symDeleteLibraryConfirm(String name) {
    return 'Delete \"$name\" and all its symbols?';
  }

  @override
  String get symCancel => 'Cancel';

  @override
  String get symDelete => 'Delete';

  @override
  String get symRenameSymbolTitle => 'Rename symbol';

  @override
  String get symPanelTitle => 'Symbol libraries';

  @override
  String get symNoLibraries => 'No libraries';

  @override
  String get symNew => 'New';

  @override
  String get symSelectLibrary => 'Select a library';

  @override
  String get symNoSymbolsHint =>
      'No symbols\nSelect elements with the lasso and press ✚';

  @override
  String get symLassoSaveHint =>
      'Select elements with the lasso → ✚ to save into the active library';

  @override
  String get symRename => 'Rename';

  @override
  String get symInsert => 'Insert';

  @override
  String get symOk => 'OK';

  @override
  String get rcbBannerTitle => 'Changes from another device';

  @override
  String get rcbSeeDetails => 'View details';

  @override
  String get rcbDismiss => 'Dismiss';

  @override
  String get rcbIncomingChanges => 'Incoming changes';

  @override
  String get rcbTapPageHint => 'Tap a page to apply and jump there';

  @override
  String rcbNewImagesCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new images',
      one: '1 new image',
    );
    return '$_temp0';
  }

  @override
  String get rcbKeepMine => 'Keep mine';

  @override
  String get rcbApplyAll => 'Apply all';

  @override
  String get rcbBadgeNew => 'NEW';

  @override
  String get rcbBadgeModified => 'MODIFIED';

  @override
  String rcbPageTitle(int pageNumber) {
    return 'Page $pageNumber';
  }

  @override
  String get rcbContentUpdated => 'Content updated';

  @override
  String rcbSummaryModifiedPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages modified',
      one: '$count page modified',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryNewPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new',
      one: '$count new',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryImages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images',
      one: '$count image',
    );
    return '$_temp0';
  }

  @override
  String get rcbChangesDetected => 'Changes detected';

  @override
  String get nbUntitled => 'Untitled';

  @override
  String get nbDefaultChapterTitle => 'Chapter 1';

  @override
  String get nbOpeningNotebook => 'Opening notebook…';

  @override
  String get nbDownloadingNotebook => 'Downloading notebook…';

  @override
  String get nbNotOnDeviceYet => 'It is not on this device yet.';

  @override
  String get nbNoLocalCopyOffline =>
      'No local copy of this notebook, and you are not connected to a server to download it.';

  @override
  String get nbServerDown =>
      'The server isn\'t answering, so this notebook can\'t be downloaded now. Try again when it is back.';

  @override
  String nbHalfUploaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages of this notebook are not uploaded yet',
      one: 'One page of this notebook is not uploaded yet',
    );
    return '$_temp0. Open it on the device where you wrote it and let it finish.';
  }

  @override
  String nbOpenFailed(String error) {
    return 'Could not open: $error';
  }

  @override
  String get nbSortModifiedDesc => 'Modified (newest first)';

  @override
  String get nbSortModifiedAsc => 'Modified (oldest first)';

  @override
  String get nbSortTitleAsc => 'Title A→Z';

  @override
  String get nbSortTitleDesc => 'Title Z→A';

  @override
  String get nbSortCreatedDesc => 'Created (newest first)';

  @override
  String get nbSortCreatedAsc => 'Created (oldest first)';

  @override
  String get nbSortColorGroup => 'Cover color';

  @override
  String cvFormatTooNew(int fileVersion, int supportedVersion) {
    return 'This notebook uses a newer format (v$fileVersion, supported: v$supportedVersion). Update AbelNotes to open it.';
  }

  @override
  String get setLanguageSystem => 'System';

  @override
  String get setLanguageEnglish => 'English';

  @override
  String get setLanguageSpanish => 'Español';

  @override
  String get onbAppName => 'AbelNotes';

  @override
  String get setAboutAppName => 'AbelNotes';

  @override
  String get chromeLabelHighlighter => 'Highlighter';

  @override
  String get chromeLabelLaser => 'Laser';

  @override
  String get importSourceTitle => 'Import into library';

  @override
  String get importSourceNotebook => '.abelnote notebook';

  @override
  String get importSourceObsidian => 'Obsidian vault';

  @override
  String get importSourceObsidianHint => 'Folder of Markdown files';

  @override
  String get importSourceNotion => 'Notion export';

  @override
  String get importSourceNotionHint => '.zip file (Markdown & CSV)';

  @override
  String get importPhaseScanning => 'Scanning source…';

  @override
  String importPhaseParsing(int current, int total) {
    return 'Reading file $current of $total';
  }

  @override
  String importPhasePaginating(int current, int total) {
    return 'Laying out chapter $current of $total';
  }

  @override
  String get importPhasePackaging => 'Creating notebook…';

  @override
  String get importCancel => 'Cancel';

  @override
  String get importCancelled => 'Import cancelled';

  @override
  String importReportTitle(int count) {
    return '$count import warnings';
  }

  @override
  String get importReportCopy => 'Copy';

  @override
  String get importReportClose => 'Close';

  @override
  String get importSourceOneNote => 'OneNote file';

  @override
  String get importSourceOneNoteHint => '.one section or .onetoc2 notebook';

  @override
  String get importSourceSamsung => 'Samsung Notes file';

  @override
  String get importSourceSamsungHint =>
      '.sdocx note (in Samsung Notes: Save as file)';

  @override
  String get importSourceSquid => 'Squid Notes file(s)';

  @override
  String get importSourceSquidHint =>
      '.squidnote notes, pick several at once; add notes.manifest to keep the folders as tags';

  @override
  String get libImportInviteTitle => 'Notes in another app?';

  @override
  String get libImportInviteBody =>
      'Bring them in. The originals stay as they are.';

  @override
  String get libImportInviteLater => 'Not now';

  @override
  String get setOpenSourceLicenses => 'Open-source licenses';

  @override
  String get setOpenSourceLicensesSub =>
      'Third-party components bundled with the app';

  @override
  String get csBackToContent => 'Back to content';

  @override
  String get setLanguageGerman => 'Deutsch';

  @override
  String get setLanguageFrench => 'Français';

  @override
  String get setLanguagePortuguese => 'Português';

  @override
  String get setLanguageJapanese => '日本語';

  @override
  String get setLanguageRussian => 'Русский';

  @override
  String get setLanguageChinese => '中文';

  @override
  String get qlTrashDeletedNow => 'Deleted just now';

  @override
  String qlTrashDeletedMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count minutes ago',
      one: 'Deleted $count minute ago',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count hours ago',
      one: 'Deleted $count hour ago',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count days ago',
      one: 'Deleted $count day ago',
    );
    return '$_temp0';
  }

  @override
  String get qlAdvancedLocalOnly =>
      'These recovery tools only apply when a server or Google Drive is connected.';

  @override
  String get qlNameRequired => 'Enter a name';

  @override
  String get qlDuplicate => 'Duplicate';

  @override
  String qlDuplicateTitle(String title) {
    return '$title (copy)';
  }

  @override
  String get qlDuplicated => 'Notebook duplicated';

  @override
  String get qlDuplicateNoLocalCopy =>
      'This notebook is not on this device. Open it once to download it, then duplicate it.';

  @override
  String get qlDeleteOrphanBody =>
      'No copy of this notebook is left on this device, so there is nothing to restore. It will be removed from the library.';

  @override
  String get qlDeletedNoTrash =>
      'Removed. There was no copy on this device, so nothing went to the trash.';

  @override
  String get qlDeleteNeedsCopy =>
      'This notebook isn\'t on this device and couldn\'t be downloaded to keep it in the trash. Nothing was deleted: try again when you\'re online.';

  @override
  String get qlOpenCorrupt =>
      'This notebook\'s data is damaged and can\'t be opened.';

  @override
  String qlSearchNoResults(String query) {
    return 'No notebooks match “$query”.';
  }

  @override
  String get qcMouseSelectHint =>
      'The mouse selects while a pen tool is active. Turn on mouse drawing to draw with it.';

  @override
  String get qcMouseDrawEnable => 'Draw with mouse';

  @override
  String qiIssueRemoteImage(String arg) {
    return 'Remote image not downloaded: $arg';
  }

  @override
  String qiIssueImageNotFound(String arg) {
    return 'Image not found: $arg';
  }

  @override
  String qiIssueImageUnreadable(String arg) {
    return 'Image could not be read: $arg';
  }

  @override
  String qiIssueAttachmentUnsupported(String arg) {
    return 'Unsupported attachment (images only): $arg';
  }

  @override
  String qiIssueAttachmentTooLarge(String arg) {
    return 'Attachment too large, skipped: $arg';
  }

  @override
  String qiIssueEmbedUnsupported(String arg) {
    return 'Embedded file not imported (images and notes only): $arg';
  }

  @override
  String qiIssueNoteEmbedNotFound(String arg) {
    return 'Embedded note not found: $arg';
  }

  @override
  String qiIssueNoteEmbedSkipped(String arg) {
    return 'Embedded note not expanded (circular or nested too deeply): $arg';
  }

  @override
  String get qiIssueFileUnreadable => 'File could not be read';

  @override
  String qiIssueFileTooLarge(int count) {
    return 'File too large ($count MB), skipped';
  }

  @override
  String get qiIssueEncodingFallback =>
      'Text was not valid UTF-8, read as Latin-1';

  @override
  String get qiIssueCsvUnreadable => 'Table could not be read';

  @override
  String qiIssueZipEntryTooLarge(int count) {
    return 'Archive entry too large ($count MB), skipped';
  }

  @override
  String qiIssueZipTotalTooLarge(int count) {
    return 'Archive contents exceed $count MB, the remaining files were skipped';
  }

  @override
  String qiIssueHiddenFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes in hidden folders were skipped',
      one: '1 note in a hidden folder was skipped',
    );
    return '$_temp0';
  }

  @override
  String qiIssueTooManyChapters(int count) {
    return '$count chapters: consider importing subfolders separately';
  }

  @override
  String qiIssuePagesTruncated(int count) {
    return 'Note cut off after $count pages';
  }

  @override
  String qiIssueOneNoteSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unsupported elements skipped',
      one: '1 unsupported element skipped',
    );
    return '$_temp0';
  }

  @override
  String get qiIssueSquidPageUnreadable => 'A page could not be read';

  @override
  String get qiIssueSquidPdfUnavailable =>
      'The PDF could not be opened, its pages are kept on blank paper';

  @override
  String get qiIssueSquidTemplateUnavailable =>
      'The template could not be drawn, its pages are kept on blank paper';

  @override
  String qiIssueSquidSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unsupported elements (shapes) skipped',
      one: '1 unsupported element (shape) skipped',
    );
    return '$_temp0';
  }

  @override
  String get qiErrNoMarkdown => 'No Markdown (.md) files in the chosen folder';

  @override
  String get qiErrNoNotionContent =>
      'The zip contains no .md or .csv files: use a Notion \"Markdown & CSV\" export';

  @override
  String get qiErrNothingImportable => 'Nothing importable found';

  @override
  String get qiErrZipUnreadable =>
      'The zip file is damaged or not a valid archive';

  @override
  String get qiErrNoOneNotePages => 'No importable pages in this file';

  @override
  String get qiErrUnexpected => 'unexpected error';

  @override
  String qiOneNoteSection(int n) {
    return 'Section $n';
  }

  @override
  String get qiOneNotePage => 'Page';

  @override
  String get qiPdfNotPdf => 'This file is not a valid PDF';

  @override
  String get qiPdfCorrupt =>
      'This PDF is damaged or incomplete and cannot be read';

  @override
  String get qiPdfEmpty => 'This PDF has no pages';

  @override
  String get qiPdfUnsupported =>
      'This PDF uses a protection or feature that is not supported';

  @override
  String get qiPdfPasswordCancelled => 'Import cancelled: no password given';

  @override
  String get qiPdfImportFailed => 'The PDF could not be imported';

  @override
  String get qiPdfPasswordTitle => 'Password-protected PDF';

  @override
  String get qiPdfPasswordBody => 'Enter the password to import this PDF.';

  @override
  String get qiPdfPasswordHint => 'Password';

  @override
  String get qiPdfPasswordWrong => 'Wrong password, try again';

  @override
  String get qiPdfPasswordOpen => 'Open';

  @override
  String qiPdfPageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The PDF has $count pages.',
      one: 'The PDF has 1 page.',
    );
    return '$_temp0';
  }

  @override
  String qiPdfStartOutOfRange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The PDF has $count pages. Start is out of range.',
      one: 'The PDF has 1 page. Start is out of range.',
    );
    return '$_temp0';
  }

  @override
  String get qsReauthBanner =>
      'The server no longer accepts your sign-in. Your changes are safe on this device and will sync once you sign in again.';

  @override
  String get qsDriveReauthBanner =>
      'Google Drive needs you to sign in again. Your changes are safe on this device and sync as soon as you do.';

  @override
  String get qsBrowserStorageFull =>
      'This browser has no room left to save: your latest changes may be lost if the page reloads. Export your notebooks or free up space.';

  @override
  String get qsReauthAction => 'Sign in again';

  @override
  String qsDeletedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count notebooks were deleted on another device. Your copies stay here only.',
      one:
          '$count notebook was deleted on another device. Your copy stays here only.',
    );
    return '$_temp0';
  }

  @override
  String get qsDeletedElsewhereHint =>
      'Long-press a notebook and choose \"Sync this notebook again\" to upload it back.';

  @override
  String get qsRefreshTooltip => 'Refresh from server';

  @override
  String get qsResumeSyncPending =>
      'Server not reachable. This notebook will upload as soon as it is back.';

  @override
  String get qsResumeSyncUploaded => 'Uploaded. This notebook syncs again.';

  @override
  String get qsNoServerConnected => 'No server is connected.';

  @override
  String get qsLoginWrongCredentials =>
      'The server rejected the username or password.';

  @override
  String get qsLoginNotAServer =>
      'No Nextcloud or WebDAV server found at this address. Check the URL.';

  @override
  String get qsLoginUnreachable =>
      'Cannot reach the server. Check the address and your connection.';

  @override
  String get qsLoginThrottled =>
      'Too many attempts. The server asks you to wait a while before trying again.';

  @override
  String get qsLoginServerError =>
      'The server returned an error. Try again later.';

  @override
  String get quPenNoMonitor => 'No active monitor found.';

  @override
  String get quPenNoDevice => 'No pen device found.';

  @override
  String get quPenBadGeometry => 'Invalid desktop geometry.';

  @override
  String quPenToolMissing(String tool) {
    return '$tool not found.';
  }

  @override
  String quPenToolFailed(String tool) {
    return '$tool failed.';
  }

  @override
  String get quDiffStrokes => 'Strokes';

  @override
  String get quDiffImages => 'Images';

  @override
  String get quDiffShapes => 'Shapes';

  @override
  String get quDiffTexts => 'Texts';

  @override
  String get quDefaultChapter => 'Chapter 1';

  @override
  String qtNeedsOpenToUpload(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notebooks also changed elsewhere: $names',
      one: '“$names” also changed elsewhere',
    );
    return '$_temp0';
  }

  @override
  String get qtNeedsOpenToUploadHint =>
      'Open to merge and upload your changes.';

  @override
  String get qtResumeSyncNeedsOpen =>
      'This notebook syncs again. Open it to merge changes made on another device.';

  @override
  String libImportSuccessMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count notebooks',
      one: 'Imported $count notebook',
    );
    return '$_temp0';
  }

  @override
  String libImportBatchSummary(int imported, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: '$imported notebooks imported',
      one: '1 notebook imported',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '$failed files failed',
      one: '1 file failed',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get pgtTitlePages => 'Pages';

  @override
  String pgtEyebrow(String notebook, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$notebook · $_temp0';
  }

  @override
  String get pgtSelect => 'Select';

  @override
  String get pgtSelectPages => 'Select pages';

  @override
  String get pgtAll => 'All';

  @override
  String get pgtNone => 'None';

  @override
  String get pgtDone => 'Done';

  @override
  String get pgtNoChapter => 'No chapter';

  @override
  String get pgtCopy => 'Copy';

  @override
  String get pgtMove => 'Move';

  @override
  String get pgtTagMoving => 'moving';

  @override
  String get pgtHintPlaceMove =>
      'Tap a page to place them after it, or its left edge to place before. Nothing changes until you confirm.';

  @override
  String get pgtHintPlaceCopy =>
      'Tap a page to place the pages after it, or its left edge to place before.';

  @override
  String get pgtMoveHere => 'Move here';

  @override
  String get pgtPasteHere => 'Paste here';

  @override
  String get pgtMoveShort => 'Move';

  @override
  String get pgtPasteShort => 'Paste';

  @override
  String pgtPasteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Paste $_temp0';
  }

  @override
  String pgtPasteCountShort(int count) {
    return 'Paste $count';
  }

  @override
  String get pgtThisNotebook => 'This notebook';

  @override
  String get pgtAnotherNotebook => 'Another notebook…';

  @override
  String pgtMoveToNb(String notebook) {
    return 'Move to $notebook';
  }

  @override
  String pgtPasteIntoNb(String notebook) {
    return 'Paste into $notebook';
  }

  @override
  String get pgtPosStart => 'At the start';

  @override
  String pgtPosAfter(int page) {
    return 'After page $page';
  }

  @override
  String get pgtPosEnd => 'At the end';

  @override
  String pgtPosChapterEnd(String chapter) {
    return 'End of $chapter';
  }

  @override
  String get pgtChapterMenuHead => 'Chapter for the pages';

  @override
  String pgtTrayMoving(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages · moving',
      one: '1 page · moving',
    );
    return '$_temp0';
  }

  @override
  String pgtTrayCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages · copied',
      one: '1 page · copied',
    );
    return '$_temp0';
  }

  @override
  String get pgtSavedShort => 'Saved';

  @override
  String get pgtSavedLong => 'Saved on this device. Survives closing the app.';

  @override
  String pgtFrom(String notebook) {
    return 'from $notebook';
  }

  @override
  String pgtFromChapter(String notebook, String chapter) {
    return 'from $notebook › $chapter';
  }

  @override
  String pgtFromSeveral(String notebook) {
    return 'from $notebook › several chapters';
  }

  @override
  String pgtSourceDeleted(String notebook) {
    return '$notebook was deleted, these pages are now a copy';
  }

  @override
  String get pgtTrayOptions => 'Pages tray options';

  @override
  String get pgtCancelMove => 'Cancel move';

  @override
  String get pgtCancelMoveHint => 'Pages were never removed';

  @override
  String get pgtClearTray => 'Clear tray';

  @override
  String get pgtChooseWhere => 'Choose where in Pages';

  @override
  String get pgtChooseWhereHint =>
      'Opens this notebook\'s pages with the tray ready';

  @override
  String pgtOpenSource(String notebook) {
    return 'Open $notebook';
  }

  @override
  String get pgtOpenSourceHint => 'Where these pages came from';

  @override
  String get pgtUndo => 'Undo';

  @override
  String get pgtShow => 'Show';

  @override
  String pgtChooserTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Move $_temp0 to…';
  }

  @override
  String get pgtRecent => 'Recent';

  @override
  String get pgtChooserEmpty => 'There are no other notebooks on this device.';

  @override
  String get pgtBrowseLibrary => 'Browse library';

  @override
  String pgtNbPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String pgtNbChapters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters',
      one: '1 chapter',
    );
    return '$_temp0';
  }

  @override
  String pgtNbPagesChapters(String pages, String chapters) {
    return '$pages · $chapters';
  }

  @override
  String pgtLibHintMove(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Choose a notebook to move $_temp0 into. Tap a cover, or use its … menu.';
  }

  @override
  String pgtLibHintPaste(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Choose a notebook to paste $_temp0 into. Tap a cover, or use its … menu.';
  }

  @override
  String pgtBadgeMoving(int count) {
    return '$count moving';
  }

  @override
  String pgtCardMoveHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Move $_temp0 here';
  }

  @override
  String pgtCardPasteHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Paste $_temp0 here';
  }

  @override
  String get pgtWhereStart => 'at the start';

  @override
  String pgtWhereAfter(int page) {
    return 'after page $page';
  }

  @override
  String get pgtWhereEnd => 'at the end';

  @override
  String pgtWhereChapterEnd(String chapter) {
    return 'at the end of $chapter';
  }

  @override
  String pgtToastCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copied $count pages. Open any notebook to paste.',
      one: 'Copied 1 page. Open any notebook to paste.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastCopiedSkipped(int count, int skipped) {
    return 'Copied $count pages; $skipped not loaded yet were skipped.';
  }

  @override
  String pgtToastMoveReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages ready to move. Nothing changes until you confirm.',
      one: '1 page ready to move. Nothing changes until you confirm.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoveReadySkipped(int count, int skipped) {
    return '$count pages ready to move; $skipped not loaded yet were skipped. Nothing changes until you confirm.';
  }

  @override
  String pgtToastMoveCancelled(int count, String notebook) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move cancelled. $count pages stay in $notebook.',
      one: 'Move cancelled. 1 page stays in $notebook.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastTrayCleared => 'Tray cleared';

  @override
  String pgtToastPasted(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pasted $count pages into $notebook, $where',
      one: 'Pasted 1 page into $notebook, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoved(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Moved $count pages to $notebook, $where',
      one: 'Moved 1 page to $notebook, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastDuplicated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Duplicated $count pages',
      one: 'Duplicated 1 page',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndone => 'Undone';

  @override
  String pgtToastTooMany(int max) {
    return 'A tray holds up to $max pages. Select fewer.';
  }

  @override
  String get pgtToastNothing =>
      'These pages are not ready yet (still loading). Try again in a moment.';

  @override
  String get pgtToastTrayNotSaved =>
      'Could not save the tray on this device. It will be lost when the app closes.';

  @override
  String get pgtToastPagesGone => 'Those pages are no longer in this notebook.';

  @override
  String get pgtToastTrayDamaged =>
      'The saved tray is incomplete, nothing was pasted.';

  @override
  String get pgtToastDestFailed =>
      'Could not save the pasted pages. Nothing was changed.';

  @override
  String get pgtToastDestUnavailable =>
      'That notebook cannot be edited right now. Nothing was changed.';

  @override
  String pgtToastSourceFailed(String notebook) {
    return 'Pages were added, but could not be removed from $notebook. They are in both notebooks; the tray is now a copy.';
  }

  @override
  String pgtToastMoveResumed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Finished moving $count pages that an interrupted move left behind.',
      one: 'Finished moving 1 page that an interrupted move left behind.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndoFailed => 'Could not undo. Check both notebooks.';

  @override
  String get csTapUndone => 'Undone';

  @override
  String get csTapRedone => 'Redone';

  @override
  String get setSectionModules => 'Modules';

  @override
  String get setModulesIntro =>
      'Optional features. A switched-off feature uses no memory, and pages that used it stay as they are.';

  @override
  String get modStatusReady => 'Ready';

  @override
  String get modStatusLoading => 'Loading…';

  @override
  String get modStatusUnavailable => 'Model not installed';

  @override
  String get modStatusDisabled => 'Off';

  @override
  String modMeta(String version, String license) {
    return 'Version $version · license $license';
  }

  @override
  String modAssetLicense(String license) {
    return 'Model: $license';
  }

  @override
  String get modBeta => 'Beta';

  @override
  String get modBetaHint => 'Free while in testing';

  @override
  String get modOnDevice =>
      'A small model that runs on your device. Nothing is sent.';

  @override
  String get modCircuitsName => 'Circuit recognition';

  @override
  String get modCircuitsDesc =>
      'Recognizes the selected hand-drawn circuit and redraws it with clean symbols and wires. Check the result: some parts may be wrong.';

  @override
  String get modMathInkName => 'Formula recognition';

  @override
  String get modMathInkDesc =>
      'Recognizes the selected handwritten formula and turns it into editable LaTeX. Check the result: some symbols may be wrong.';

  @override
  String get modTextInkName => 'Handwriting to text';

  @override
  String get modTextInkDesc =>
      'Turns the selected handwriting into typed text, and the formulas in it into LaTeX. Latin alphabet only. Check the result: some words may be wrong.';

  @override
  String get csRecognizeMathFailed => 'No formula recognised';

  @override
  String get mathEditTitle => 'Edit formula';

  @override
  String get mathCopyLatex => 'Copy LaTeX';

  @override
  String get mathLatexCopied => 'LaTeX copied';

  @override
  String get mathEditHint => 'LaTeX source';

  @override
  String get mathEditInvalid => 'Invalid formula';

  @override
  String get csRecognizeCircuit => 'Recognize circuit';

  @override
  String get csRecognizeCircuitFailed => 'No circuit recognised';

  @override
  String get csRecognizeBusy => 'Recognising…';

  @override
  String get csRecognizeModelMissing => 'Recognition model not loaded';

  @override
  String get csRecognizeNoInk => 'No ink in the selection';

  @override
  String get csRecognizeError => 'Recognition failed';

  @override
  String get csRecognizeImageMissing => 'Image not loaded yet';

  @override
  String get csRecognize => 'Recognize';

  @override
  String get csRecognizedAsFormula => 'Recognized as a formula';

  @override
  String get csRecognizedAsText => 'Recognized as text';

  @override
  String get csRecognizedAsCircuit => 'Recognized as a circuit';

  @override
  String get csRecognizeChange => 'Change';

  @override
  String get csRecognizeAs => 'Recognize as';

  @override
  String get csRecognizeAsFormula => 'Formula';

  @override
  String get csRecognizeAsCircuit => 'Circuit';

  @override
  String get csRecognizeAsText => 'Text';

  @override
  String get csRecognizeDrawing => 'Looks like a drawing: nothing to recognize';

  @override
  String csRecognizeModuleOff(String module) {
    return '$module is off: turn it on in Settings > Modules';
  }

  @override
  String get imgConvertToInk => 'Convert to ink';

  @override
  String get csPhotoInkBusy => 'Reading the handwriting…';

  @override
  String get csPhotoInkFailed => 'No handwriting found in this picture';

  @override
  String shareImportTitle(String name) {
    return 'Import $name';
  }

  @override
  String shareImportTitleMany(int count) {
    return 'Import $count files';
  }

  @override
  String get shareImportNewNotebookHint => 'Each PDF page becomes a page';

  @override
  String get shareImportAddTo => 'Add to a notebook';

  @override
  String get shareImportDefaultTitle => 'Imported';

  @override
  String shareImportWhere(String notebook) {
    return 'Where in “$notebook”?';
  }

  @override
  String shareImportEndOf(String chapter) {
    return 'At the end of “$chapter”';
  }

  @override
  String get shareImportNewChapterHint => 'After the last chapter';

  @override
  String get shareImportAtEnd => 'At the end of the notebook';

  @override
  String get csOpenBeside => 'Open beside';

  @override
  String get csOpenBesideSub => 'Read another notebook while you write';

  @override
  String get csCloseBeside => 'Close the notebook beside';

  @override
  String get refPickTitle => 'Notebook to open beside';

  @override
  String get refNoOthers => 'There are no other notebooks.';

  @override
  String get refLoadFailed =>
      'Couldn\'t open this notebook. If it isn\'t on this device, you need to be online.';

  @override
  String get refZoomIn => 'Zoom in';

  @override
  String get refZoomOut => 'Zoom out';

  @override
  String get refSwapSides => 'Swap sides';

  @override
  String get winMirrorBanner =>
      'Read-only: this notebook is also open in the other window. It updates by itself.';

  @override
  String get winOpenElsewhere =>
      'This notebook is open in another window. Close it there and try again.';

  @override
  String get winOpenNewWindow => 'Open in a new window';

  @override
  String get winOpenNewWindowSub =>
      'Read a page on another screen while you write here';

  @override
  String get libDropHint => 'Drop to import';

  @override
  String get libDropUnsupported =>
      'These files can\'t be imported. Try PDFs, images, notebooks, OneNote, Notion or an Obsidian folder.';

  @override
  String get csDropHint => 'Drop to insert here';

  @override
  String get csDropUnsupported => 'Only images and PDFs can be inserted here.';

  @override
  String get donScreenTitle => 'Samples to donate';

  @override
  String get donScreenIntro =>
      'Tap a sample to fix or discard it if it does not match what you wrote. Nothing leaves this browser until you press Send: the AbelNotes apps never send handwriting, only this page does.';

  @override
  String get donPrivacy => 'Privacy policy';

  @override
  String get donSentHeader => 'Your donations';

  @override
  String donAcceptedTotal(int count) {
    return 'Accepted samples: $count';
  }

  @override
  String get donKeepCode =>
      'Keep your receipt codes: without them a donation cannot be found, checked or deleted.';

  @override
  String donConsentGiven(String date) {
    return 'Consent given on $date.';
  }

  @override
  String donConsentGivenRepublish(String date) {
    return 'Consent given on $date, including publication in a dataset.';
  }

  @override
  String get donWithdraw => 'Withdraw';

  @override
  String donWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Consent withdrawn and $count donations deleted.',
      one: 'Consent withdrawn and 1 donation deleted.',
      zero: 'Consent withdrawn.',
    );
    return '$_temp0';
  }

  @override
  String donWithdrawFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Consent withdrawn, but $count donations could not be deleted yet. Try again with their Delete buttons.',
      one:
          'Consent withdrawn, but 1 donation could not be deleted yet. Try again with its Delete button.',
    );
    return '$_temp0';
  }

  @override
  String get donWithdrawTitle => 'Withdraw consent?';

  @override
  String get donWithdrawBody =>
      'Every donation listed here is deleted from storage and from future training. A model already trained with them stays as it is. You will be asked again before the next send.';

  @override
  String donQueueSummary(int toReview, int reviewed) {
    return 'To review: $toReview · Reviewed: $reviewed';
  }

  @override
  String donSendCount(int count) {
    return 'Send ($count)';
  }

  @override
  String donSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count samples sent',
      one: '1 sample sent',
    );
    return '$_temp0';
  }

  @override
  String get donDeleteTitle => 'Delete this donation?';

  @override
  String get donDeleteBody =>
      'Its samples are removed from the archive and from future training. A model already trained with them stays as it is.';

  @override
  String get donDelete => 'Delete';

  @override
  String get donDeleted => 'Donation deleted';

  @override
  String donParts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count parts',
      one: '1 part',
    );
    return '$_temp0';
  }

  @override
  String get donReviewed => 'Reviewed';

  @override
  String get donToReviewShort => 'To review';

  @override
  String donStatusAccepted(int count) {
    return '$count accepted';
  }

  @override
  String get donStatusRejected => 'not accepted';

  @override
  String get donStatusInReview => 'in review';

  @override
  String donSamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count samples',
      one: '1 sample',
    );
    return '$_temp0';
  }

  @override
  String get donCopyCode => 'Copy code';

  @override
  String get donCodeCopied => 'Code copied';

  @override
  String get donErrOffline => 'Could not reach the server. Try again later.';

  @override
  String get donErrBusy => 'Too many sends right now. Try again in a minute.';

  @override
  String get donErrFull => 'Today\'s limit is reached. Try again tomorrow.';

  @override
  String get donErrRefused => 'The server refused the samples.';

  @override
  String get donErrNotFound => 'Donation not found.';

  @override
  String get donErrServer => 'Server error. Try again later.';

  @override
  String get donConsentTitle => 'Before sending';

  @override
  String get donConsentWhat =>
      'What is sent: the pen strokes of each sample (positions, relative times and pressure) and what it shows (the circuit parts or the formula). No account, name or device identifier, and nothing from your notes.';

  @override
  String get donConsentWhy =>
      'AbelNotes uses them to train and test its on-device recognition, so it learns handwriting like yours. They are not made public unless you tick the last box. Do not write signatures, names or anything else that identifies you or other people.';

  @override
  String get donConsentReceipt =>
      'Each send gives a receipt code, saved in this browser: with it you can delete the donation at any time. Withdrawing consent here deletes every donation listed.';

  @override
  String get donConsentController =>
      'Who is responsible for this data, how long it is kept and your rights: see the privacy policy.';

  @override
  String get donConsentTrain =>
      'I agree that AbelNotes uses these samples to train its recognition models.';

  @override
  String get donConsentAge =>
      'I am at least 16, and old enough to consent where I live (18 in India).';

  @override
  String get donConsentRepublish =>
      'AbelNotes may also publish them in a dataset (optional).';

  @override
  String get donConsentRepublishNote =>
      'Once a dataset is published, copies others have made cannot be recalled: withdrawing stops only future publication.';

  @override
  String get donReviewTitle => 'Review sample';

  @override
  String get donReset => 'Reset';

  @override
  String get donNoParts =>
      'No parts left. Discard the sample, or add a part by dragging a box.';

  @override
  String get donReviewHint =>
      'Tap a part to correct or remove it. Drag a box around a missed part to add it. Pinch or scroll to zoom.';

  @override
  String get donDiscard => 'Discard';

  @override
  String get donMarkReviewed => 'Looks right';

  @override
  String get donPickSymbol => 'Which part is this?';

  @override
  String get donRemovePart => 'Remove this part';

  @override
  String get donFitView => 'Fit to view';

  @override
  String get symResistor => 'Resistor';

  @override
  String get symCapacitor => 'Capacitor';

  @override
  String get symCapacitorPolarized => 'Polarized capacitor';

  @override
  String get symInductor => 'Inductor';

  @override
  String get symDiode => 'Diode';

  @override
  String get symVoltageDc => 'DC voltage source';

  @override
  String get symVoltageAc => 'AC voltage source';

  @override
  String get symBattery => 'Battery';

  @override
  String get symCurrentSource => 'Current source';

  @override
  String get symBjt => 'BJT transistor';

  @override
  String get symFet => 'FET transistor';

  @override
  String get symOpamp => 'Op-amp';

  @override
  String get symIc => 'Integrated circuit';

  @override
  String get symTransformer => 'Transformer';

  @override
  String get symSwitch => 'Switch';

  @override
  String get symGnd => 'Ground';

  @override
  String get symVss => 'Supply rail (VCC/VSS)';

  @override
  String get symJunction => 'Junction';

  @override
  String get symCrossover => 'Crossing, not connected';

  @override
  String get symTerminal => 'Terminal';

  @override
  String get symArrow => 'Arrow';

  @override
  String get symText => 'Text';

  @override
  String get donEmptyGuided =>
      'No samples yet. Write a few formulas or symbols and they appear here.';

  @override
  String get donFormulaHintGuided =>
      'You wrote this formula to a prompt. If you wrote something else, fix the LaTeX or discard the sample.';

  @override
  String get donLatexLabel => 'LaTeX';

  @override
  String get donLatexEmpty => 'No LaTeX yet';

  @override
  String get donLatexTooLong => 'Too long: 1000 characters at most';

  @override
  String get donLatexNotAscii =>
      'Plain characters only: use LaTeX commands instead of accented letters or symbols';

  @override
  String get donLatexInvalid =>
      'Not valid LaTeX: check the braces and commands';

  @override
  String get donGuidedTitle => 'Write for AbelNotes';

  @override
  String get donGuidedIntro =>
      'Write what you see, the way you would in your notes, to help AbelNotes\' recognition learn handwriting like yours. The AbelNotes apps never send your handwriting: donations come only from this page. Samples stay in this browser until you review them and press Send.';

  @override
  String get donGuidedFormulas => 'Formulas';

  @override
  String get donGuidedCircuits => 'Circuit symbols';

  @override
  String get donGuidedWriteFormula => 'Write this formula';

  @override
  String get donGuidedDrawSymbol => 'Draw just the symbol, with short leads';

  @override
  String get donGuidedWriteText => 'Write this label';

  @override
  String get donGuidedPadHint => 'Write here with a pen, a finger or the mouse';

  @override
  String get donGuidedUndo => 'Undo stroke';

  @override
  String get donGuidedClear => 'Clear';

  @override
  String get donGuidedSkip => 'Skip';

  @override
  String get donGuidedNext => 'Next';

  @override
  String donGuidedReview(int count) {
    return 'Review and send ($count)';
  }

  @override
  String get donGuidedFull =>
      'The queue is full: send or discard some samples first.';

  @override
  String get donGuidedTabTitle => 'Contribute · AbelNotes';

  @override
  String get srchSection => 'In your notes';

  @override
  String get srchLikely => 'Maybe here, hard to read';

  @override
  String srchHitsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches in your notes',
      one: '$count match in your notes',
    );
    return '$_temp0';
  }

  @override
  String srchPageN(int page) {
    return 'Page $page';
  }

  @override
  String srchShowMore(int count) {
    return 'Show $count more';
  }

  @override
  String get srchIndexing => 'Indexing notes…';

  @override
  String srchNoMatch(String query) {
    return 'No notes contain “$query”.';
  }

  @override
  String get findHint => 'Find in notebook…';

  @override
  String get findInNotebook => 'Find in notebook';

  @override
  String get findShort => 'Find';

  @override
  String get findInNotebookSub => 'Typed text, formulas and PDFs';

  @override
  String findCount(int current, int total) {
    return '$current of $total';
  }

  @override
  String get findNone => 'No matches';

  @override
  String get findPrevious => 'Previous match (Shift+Enter)';

  @override
  String get findNext => 'Next match (Enter)';

  @override
  String get findClose => 'Close (Esc)';

  @override
  String get scanNotes => 'Scan notes';

  @override
  String get scanNotesSub => 'Camera or picture, paper or blackboard';

  @override
  String get scanSearching => 'Looking for the sheet';

  @override
  String get scanHoldStill => 'Hold still';

  @override
  String get scanTooDark => 'Too dark: turn on the light';

  @override
  String get scanGlare => 'Glare: tilt the phone a little';

  @override
  String get scanReady => 'Sheet found';

  @override
  String get scanReadyTap => 'Sheet found: tap to capture';

  @override
  String get scanBoardFills => 'The board fills the view: tap to capture';

  @override
  String get scanPaper => 'Paper';

  @override
  String get scanBoard => 'Board';

  @override
  String get scanAuto => 'Auto capture';

  @override
  String get scanAutoShort => 'Auto';

  @override
  String get scanAutoOn => 'on';

  @override
  String get scanAutoOff => 'off';

  @override
  String get scanTorch => 'Light';

  @override
  String get scanPickPicture => 'Pick a picture';

  @override
  String get scanCapture => 'Capture';

  @override
  String get scanClose => 'Close';

  @override
  String get scanCameraDenied =>
      'Camera access was denied. You can allow it in the settings or pick a picture.';

  @override
  String get scanCameraMissing =>
      'No camera is available. You can pick a picture.';

  @override
  String get scanEdges => 'Edges';

  @override
  String get scanResult => 'Result';

  @override
  String get scanDragCorners => 'Drag the corners onto the edges of the sheet';

  @override
  String get scanNoSheet => 'No sheet found: drag the corners onto its edges';

  @override
  String get scanWholePicture => 'Whole picture';

  @override
  String get scanFindSheet => 'Find the sheet';

  @override
  String get scanRotate => 'Rotate';

  @override
  String get scanLookScan => 'Scan';

  @override
  String get scanLookOriginal => 'Original';

  @override
  String get scanInsert => 'Insert picture';

  @override
  String get scanAsInk => 'Convert to ink';

  @override
  String get scanRetake => 'Retake';

  @override
  String get scanNext => 'Next';

  @override
  String get scanWorking => 'Straightening the sheet…';

  @override
  String get scanReadFailed => 'The picture could not be read';

  @override
  String get qcHandHint =>
      'In Hand mode your fingers move the page. Tap the pen to write with your finger.';

  @override
  String get qcHandHintAction => 'Use pen';

  @override
  String libDefaultNotebookTitle(int n) {
    return 'Notebook $n';
  }

  @override
  String get chromeFingerMovesTooltip => 'Finger moves the page';

  @override
  String get chromeFingerWritesTooltip => 'Finger writes';

  @override
  String get onbSubtitle =>
      'Formulas into clean LaTeX, circuits into schematics.';

  @override
  String get onbStartWriting => 'Start writing';

  @override
  String get onbHaveCloud => 'Already have notes in the cloud?';

  @override
  String get onbNextcloudPill => 'Nextcloud';

  @override
  String get libStarterNotebookTitle => 'My notebook';

  @override
  String get backupNudgeTitle =>
      'Keep your notes safe: connect Drive or Nextcloud';

  @override
  String get supportTitle => 'Support AbelNotes';

  @override
  String get supportNudge => 'Enjoying AbelNotes?';

  @override
  String get supportNotNow => 'Not now';

  @override
  String get supportNudgeHint => 'From \$3 a month, or just once';

  @override
  String get supportUsesTitle => 'What your contribution covers';

  @override
  String get supportUseApple =>
      'Apple\'s yearly developer fee, to publish AbelNotes on iPad';

  @override
  String get supportUseServers => 'The website, the web app and its servers';

  @override
  String get supportUseTime => 'Time for new features and fixes';

  @override
  String get supportNudgeOpen => 'Support on GitHub';

  @override
  String get supportFactOpen => 'Open source';

  @override
  String get supportFactYours => 'Your data stays yours';

  @override
  String get supportFactNoAds => 'No ads';

  @override
  String get supportNudgeBody =>
      'It is free and will stay free. An independent project, built in spare time: a small contribution keeps it going and helps bring it to iPad.';

  @override
  String get supportAboutBody =>
      'It is free and will stay free. An independent project, built in spare time: a small contribution keeps it going.';

  @override
  String get supportThanks => 'Thank you for supporting AbelNotes!';

  @override
  String get setRateOnPlay => 'Rate on Google Play';

  @override
  String get setRateOnPlaySub => 'A review helps other people find AbelNotes.';

  @override
  String get setRateOnPlayAction => 'Rate';

  @override
  String get setAboutOfflineFoss =>
      'Works offline; syncing with Nextcloud or WebDAV is optional.';

  @override
  String get backupNudgeTitleFoss =>
      'Keep your notes safe: connect Nextcloud or WebDAV';

  @override
  String get qlAdvancedLocalOnlyFoss =>
      'These recovery tools only apply when a server is connected.';

  @override
  String get qcStylusSwitched => 'Your finger now moves the page';

  @override
  String get qcStylusOnlyHint =>
      'Your finger moves the page, only the stylus writes';

  @override
  String get qcStylusKeepFinger => 'Draw with finger';

  @override
  String get qcRecognizeHint =>
      'Circle a formula or circuit with the lasso, then tap Recognize.';

  @override
  String get csRecognizeNothingFound => 'Nothing recognized in the selection.';

  @override
  String get syncLocalOnlyExplain =>
      'Saved on this device only. Connect a cloud in Settings to sync it.';

  @override
  String get syncKeptLocalExplain =>
      'Kept on this device only: sync is off for this notebook.';

  @override
  String get libNewNotebookSub => 'Pages, like a paper notebook';

  @override
  String get libNewSketchSub => 'One endless canvas';

  @override
  String get e2eTitle => 'End-to-end encryption';

  @override
  String get e2eOffDesc => 'Off. Whoever runs your server can read your notes.';

  @override
  String get e2eOnDesc =>
      'On. Notes are encrypted on your devices before upload: only devices with your passphrase can read them.';

  @override
  String get e2eCheckingDesc => 'Checking the server…';

  @override
  String get e2eLockedDesc =>
      'This library is encrypted. Unlock it on this device to sync.';

  @override
  String e2eMigratingDesc(int done, int total) {
    return 'Encrypting your library: $done of $total files';
  }

  @override
  String e2eDisablingDesc(int done, int total) {
    return 'Removing encryption: $done of $total files';
  }

  @override
  String get e2ePendingDesc => 'Encrypting your library…';

  @override
  String get e2ePassHint =>
      'You can keep writing. If you close the app, it picks up where it left off next time you open it. Sync resumes when it is done.';

  @override
  String get e2ePassWaiting =>
      'Paused: some files could not be copied yet. It tries again by itself; nothing is lost.';

  @override
  String get e2eMissingDesc =>
      'This library was encrypted, but its key file is no longer on the server. Sync is paused, so nothing goes up readable.';

  @override
  String get e2eMissingGo => 'Sync without encryption';

  @override
  String get e2eMissingBody =>
      'Continue only if you turned encryption off or deleted the library on the server yourself. Your notes will be uploaded in a form the server can read.';

  @override
  String get e2eShareNote =>
      'Encryption is on, but this PDF stays readable on your server until you revoke the link.';

  @override
  String get e2eTrashTitle =>
      'The library is encrypted. One step is left for you.';

  @override
  String get e2eTrashBody =>
      'The old readable copies may still be in your server\'s trash (Nextcloud keeps it for 30 days by default). Open a few notebooks on another device first, then empty the trash on the server: that cannot be undone.';

  @override
  String get e2eTrashDone => 'Done, hide this';

  @override
  String get e2eTurnOn => 'Turn on';

  @override
  String get e2eUnlock => 'Unlock';

  @override
  String get e2eChangePassphrase => 'Change passphrase';

  @override
  String get e2eNewRecovery => 'New recovery key';

  @override
  String get e2eTurnOff => 'Turn off';

  @override
  String get e2eForget => 'Forget on this device';

  @override
  String get e2eIntroTitle => 'Encrypt your library?';

  @override
  String get e2eIntroBody =>
      'Notebooks, pictures, PDFs and folder names are encrypted on your devices. The server only keeps files it cannot read.\n\nFirst update AbelNotes on every device you use: older versions cannot open an encrypted library.\n\nIf you lose both the passphrase and the recovery key, nobody can get your notes back from the server.\n\nWhile it runs the server holds both copies, so it needs free space for about the whole library once more.';

  @override
  String get e2eContinue => 'Continue';

  @override
  String get e2ePassphraseTitle => 'Choose a passphrase';

  @override
  String get e2ePassphraseHint =>
      'At least 10 characters. A few unrelated words work well.';

  @override
  String get e2ePassphrase => 'Passphrase';

  @override
  String get e2ePassphraseRepeat => 'Repeat passphrase';

  @override
  String get e2ePassphraseShort => 'At least 10 characters.';

  @override
  String get e2ePassphraseMismatch => 'The two passphrases differ.';

  @override
  String get e2eRecoveryTitle => 'Your recovery key';

  @override
  String get e2eRecoveryBody =>
      'Keep it somewhere safe, away from this device. It opens your library if you forget the passphrase. It is shown only now.';

  @override
  String get e2eCopy => 'Copy';

  @override
  String get e2eCopied => 'Copied';

  @override
  String get e2eRecoveryConfirm =>
      'Type its last 4 characters to confirm you saved it';

  @override
  String get e2eRecoveryWrong => 'Those are not its last 4 characters.';

  @override
  String get e2eStart => 'Encrypt';

  @override
  String get e2eUnlockTitle => 'Unlock the encrypted library';

  @override
  String get e2eUnlockBody =>
      'Enter the passphrase, or the recovery key, chosen when encryption was turned on.';

  @override
  String get e2eUseRecovery => 'Use the recovery key';

  @override
  String get e2eUsePassphrase => 'Use the passphrase';

  @override
  String get e2eRecoveryKey => 'Recovery key';

  @override
  String get e2eWrongSecret => 'That does not open this library.';

  @override
  String get e2eTurnOffTitle => 'Turn off encryption?';

  @override
  String get e2eTurnOffBody =>
      'Every file on the server is rewritten readable again, and your server will be able to read your notes.';

  @override
  String get e2eForgetTitle => 'Forget the key on this device?';

  @override
  String get e2eForgetBody =>
      'This device stops syncing until you unlock it again. The library stays encrypted.';

  @override
  String get e2eNewPassphraseTitle => 'New passphrase';

  @override
  String get e2eDone => 'Done';

  @override
  String get e2eLockedBanner => 'This library is encrypted: unlock it to sync.';

  @override
  String get e2eElsewhereMigratingDesc =>
      'Encryption is being turned on from another device. Sync is paused until it finishes; then unlock this device.';

  @override
  String get e2eElsewhereDisablingDesc =>
      'Encryption is being turned off from another device. Sync is paused until it finishes.';

  @override
  String get e2eDisablingPendingDesc => 'Removing encryption…';

  @override
  String e2eFailed(String error) {
    return 'Could not finish: $error';
  }

  @override
  String get vaultOn => 'The notes on this device are encrypted too.';

  @override
  String vaultWorking(int done, int total) {
    return 'Encrypting the notes on this device: $done of $total files. You can keep working.';
  }

  @override
  String get vaultPending =>
      'Some files on this device are not encrypted yet. AbelNotes will try again on its own.';

  @override
  String get vaultNoKeyring =>
      'The notes on this device are not encrypted: this system offers no secure place for the key.';

  @override
  String get vaultWeb => 'The copy kept in this browser is not encrypted.';

  @override
  String get vaultLockedTitle => 'Your notes are locked';

  @override
  String get vaultLockedBody =>
      'The notes on this device are encrypted, and the system did not give AbelNotes their key. Enter the passphrase of your library, or try again after unlocking the system keyring.';

  @override
  String get vaultLockedNoCard =>
      'The notes on this device are encrypted, and the system did not give AbelNotes their key. Unlock the system keyring and try again.';

  @override
  String get vaultStillLocked => 'The key is still not available.';

  @override
  String get vaultRetry => 'Try again';

  @override
  String get vaultSetAside => 'Start without these notes';

  @override
  String get vaultSetAsideBody =>
      'The encrypted files are kept in a separate folder on this device, and AbelNotes starts empty. What is on your server can be downloaded again. Changes never uploaded stay unreadable without the key.';

  @override
  String get updateGateTitle => 'Update to continue';

  @override
  String get updateGateBody =>
      'This update fixes an important problem. Your notes stay where they are.';

  @override
  String get updateGateButton => 'Update';

  @override
  String get updateNoticeReady => 'A new version of AbelNotes is ready.';

  @override
  String get updateNoticeRunning => 'Updating AbelNotes…';

  @override
  String get flatpakUpdateInstalled =>
      'Update installed. Restart AbelNotes to use it.';

  @override
  String get flatpakUpdateFailed =>
      'The update did not finish. Try from your app store or with flatpak update.';

  @override
  String get updateNoticeLater => 'Later';

  @override
  String get webUpdateReload => 'Reload';

  @override
  String csExportIncomplete(int done, int total) {
    return '$done of $total pages exported. The others can\'t be read on this device.';
  }

  @override
  String csPdfImportIncomplete(int done, int total) {
    return '$done of $total PDF pages imported. The others couldn\'t be read.';
  }

  @override
  String setExportLibraryPartial(int done, int total) {
    return '$done of $total notebooks exported. The others aren\'t on this device and couldn\'t be downloaded.';
  }

  @override
  String setTrashRestored(String title) {
    return '\"$title\" is back in the library.';
  }

  @override
  String get setTrashActionFailed =>
      'Something went wrong with the trash. Try again.';

  @override
  String get webTabTitle => 'AbelNotes is open in another tab';

  @override
  String get webTabBody =>
      'Your notes are kept in this browser, and only one tab at a time can work on them.';

  @override
  String get webTabUse => 'Use it here';

  @override
  String get webTabSaving => 'Saving in the other tab…';

  @override
  String get webTabRefused =>
      'The other tab still has notes this browser couldn\'t store. Go back to it and free some space first.';

  @override
  String whatsNewTitle(String version) {
    return 'What\'s new in AbelNotes $version';
  }

  @override
  String get whatsNewPages =>
      'Tap the page number in a notebook to see all its pages. On a wide screen you can pin them beside the page.';

  @override
  String whatsNewDarkPage(String name) {
    return '“$name” in the notebook menu: write light on dark. Your notes do not change.';
  }

  @override
  String get whatsNewBigNotebooks => 'Big notebooks use much less memory.';

  @override
  String get whatsNewEncryptedDevice =>
      'With end-to-end encryption on, your notes are now encrypted on this device too.';

  @override
  String get whatsNewSettings => 'What\'s new';

  @override
  String get whatsNewShow => 'Show';

  @override
  String get rvIntro => 'Tap anything to correct it.';

  @override
  String get rvLeftOut => 'Left out';

  @override
  String get rvAsPicture => 'Keep as picture';

  @override
  String get rvAsRead => 'Back to what was read';

  @override
  String get rvStaysPicture => 'Stays a picture';

  @override
  String get rvCircuitCode => 'Circuit, exported as circuitikz code';

  @override
  String get rvLeaveBody => 'Your corrections are lost if you leave now.';

  @override
  String rvToCheck(int count) {
    return '$count to check';
  }
}
