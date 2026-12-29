// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get csPdfTextCopied => 'Text kopiert';

  @override
  String csCopyFailed(String error) {
    return 'Kopieren fehlgeschlagen: $error';
  }

  @override
  String get csCopy => 'Kopieren';

  @override
  String get csSyncInProgress => 'Synchronisierung läuft…';

  @override
  String get csSaved => 'Gespeichert!';

  @override
  String csErrorGeneric(String error) {
    return 'Fehler: $error';
  }

  @override
  String get csSelectionCopied => 'Auswahl kopiert';

  @override
  String get csSelectionCut => 'Auswahl ausgeschnitten';

  @override
  String get csShortcutsTitle => 'Tastenkürzel';

  @override
  String get csShortcutGroupGeneral => 'Allgemein';

  @override
  String get csSaveNow => 'Jetzt speichern';

  @override
  String get csShortcutUndo => 'Rückgängig';

  @override
  String get csShortcutRedo => 'Wiederholen';

  @override
  String get csSelectAll => 'Alles auswählen';

  @override
  String get csShortcutResetZoom => 'Zoom zurücksetzen';

  @override
  String get csShortcutDeselect => 'Auswahl aufheben / abbrechen';

  @override
  String get csShortcutFullScreen => 'Vollbild';

  @override
  String get csShortcutThisGuide => 'Diese Übersicht';

  @override
  String get csShortcutGroupClipboard => 'Zwischenablage';

  @override
  String get csShortcutCopySelection => 'Auswahl kopieren';

  @override
  String get csShortcutCutSelection => 'Auswahl ausschneiden';

  @override
  String get csPaste => 'Einfügen';

  @override
  String get csShortcutDuplicateSelection => 'Auswahl duplizieren';

  @override
  String get csShortcutKeyDeleteBackspace => 'Entf / Rücktaste';

  @override
  String get csShortcutDeleteElementOrSelection =>
      'Element oder Auswahl löschen';

  @override
  String get csShortcutGroupTools => 'Werkzeuge';

  @override
  String get csToolPen => 'Stift';

  @override
  String get csToolBrush => 'Pinsel';

  @override
  String get csToolEraser => 'Radierer';

  @override
  String get csToolLasso => 'Lasso';

  @override
  String get csToolHand => 'Hand / Verschieben';

  @override
  String get csToolText => 'Text';

  @override
  String get csToolShape => 'Form';

  @override
  String get csClose => 'Schließen';

  @override
  String get csUnsavedChangesTitle => 'Nicht gespeicherte Änderungen';

  @override
  String get csLocalSaveFailed =>
      'Speichern auf diesem Gerät nicht möglich. Neuer Versuch läuft automatisch – App nicht schließen.';

  @override
  String get csLocalSaveFailedNoSpace =>
      'Kein Speicherplatz mehr auf diesem Gerät: Die letzten Änderungen sind nicht gespeichert. Gib Speicher frei, das Speichern wird automatisch wiederholt.';

  @override
  String get csUnsavedLocalBody =>
      'Deine letzten Änderungen sind auf diesem Gerät nicht gespeichert. Wenn du jetzt gehst, sind sie verloren.';

  @override
  String csPreviewBanner(String name) {
    return 'Vorschau von „$name“: nicht in deiner Bibliothek, es wird nichts gespeichert.';
  }

  @override
  String csPreviewBannerOwned(String name) {
    return 'Vorschau von „$name“: Eine Kopie ist schon in deiner Bibliothek, hier wird nichts gespeichert.';
  }

  @override
  String get csPreviewAdd => 'Zur Bibliothek hinzufügen';

  @override
  String get csPreviewAddCopy => 'Als Kopie hinzufügen';

  @override
  String get csPreviewOpenMine => 'Meine Kopie öffnen';

  @override
  String libOpenAfterClose(String name) {
    return 'Schließe das geöffnete Notizbuch, um „$name“ zu sehen.';
  }

  @override
  String get csRetrySave => 'Erneut versuchen';

  @override
  String get csDiscard => 'Verwerfen';

  @override
  String get csCancel => 'Abbrechen';

  @override
  String get csSave => 'Speichern';

  @override
  String get csOpeningLink => 'Link wird geöffnet…';

  @override
  String get csCannotOpenLink => 'Der Link kann nicht geöffnet werden';

  @override
  String get csPdfRasterizing => 'PDF wird gerastert…';

  @override
  String csPdfImportProgress(int done, int total) {
    return 'PDF wird importiert: $done/$total';
  }

  @override
  String get csPdfReadFailed =>
      'PDF kann nicht gelesen werden: keine Seiten gefunden';

  @override
  String csPdfImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return 'PDF importiert: $_temp0';
  }

  @override
  String get csNoNotebookOpen => 'Kein Notizbuch geöffnet';

  @override
  String get csNoPages => 'Keine Seiten';

  @override
  String get csRetrySync => 'Synchronisierung wiederholen';

  @override
  String csPagesRestoredBlank(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten durch leere Seiten ersetzt',
      one: '$count Seite durch eine leere ersetzt',
    );
    return '$_temp0';
  }

  @override
  String get csDeletePage => 'Seite löschen';

  @override
  String csMissingDownloadingTitle(int page) {
    return 'Seite $page wird heruntergeladen…';
  }

  @override
  String get csMissingDownloadingBody =>
      'Diese Seite ist noch nicht auf diesem Gerät. Der Server hat sie: Sie wird heruntergeladen und erscheint hier, sobald sie bereit ist.';

  @override
  String csMissingOfflineTitle(int page) {
    return 'Seite $page noch nicht heruntergeladen';
  }

  @override
  String get csMissingOfflineBody =>
      'Diese Seite ist noch nicht auf diesem Gerät und der Server antwortet gerade nicht. Es wird automatisch erneut versucht; die Seite erscheint, sobald die Verbindung zurück ist. Bis dahin wird nichts verändert.';

  @override
  String csMissingGoneTitle(int page) {
    return 'Seite $page fehlt';
  }

  @override
  String get csMissingGoneBody =>
      'Die Datei dieser Seite ist weder auf diesem Gerät noch auf dem Server. Wenn ein anderes Gerät die Seite noch zeigt, öffne sie dort: Sie wird erneut hochgeladen und erscheint auch hier wieder.';

  @override
  String get csMissingNoServerBody =>
      'Die Datei dieser Seite ist nicht auf diesem Gerät, und das Notizbuch wird mit keinem Server synchronisiert.';

  @override
  String get csMissingPreviousPage => 'Vorherige Seite';

  @override
  String get csMissingLastResort =>
      'Nur wenn du sicher bist, dass die Seite nirgends mehr existiert:';

  @override
  String get csMissingReplaceAction => 'Durch leere Seite ersetzen';

  @override
  String csMissingReplaceAll(int count) {
    return 'Alle ersetzen ($count)';
  }

  @override
  String csMissingReplaceConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten durch leere Seiten ersetzen?',
      one: 'Seite durch eine leere ersetzen?',
    );
    return '$_temp0';
  }

  @override
  String csMissingReplaceConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Die leeren Seiten werden auf alle Geräte synchronisiert. Existieren die Originale noch auf einem anderen Gerät, werden sie überschrieben.',
      one:
          'Die leere Seite wird auf alle Geräte synchronisiert. Existiert das Original noch auf einem anderen Gerät, wird es überschrieben.',
    );
    return '$_temp0';
  }

  @override
  String get csMissingDeleteConfirmTitle => 'Seite löschen?';

  @override
  String get csMissingDeleteConfirmBody =>
      'Die Seite wird auf allen synchronisierten Geräten aus dem Notizbuch entfernt.';

  @override
  String csSyncProgressCount(int done, int total) {
    return 'Synchronisierung $done/$total';
  }

  @override
  String get csSyncing => 'Synchronisierung…';

  @override
  String csShapeRecognizedLabel(String shape) {
    return 'Form: $shape';
  }

  @override
  String get csConfirmShapeSemantics => 'Erkannte Form bestätigen';

  @override
  String get csConfirm => 'Bestätigen';

  @override
  String get csCancelShapeSemantics => 'Erkannte Form verwerfen';

  @override
  String csTapToPlaceSymbol(String name) {
    return 'Zum Platzieren tippen: $name';
  }

  @override
  String get csCancelSymbolInsertSemantics => 'Einfügen des Symbols abbrechen';

  @override
  String get csTapToPlaceCopy => 'Zum Platzieren der Kopie tippen';

  @override
  String get csCancelPasteSemantics => 'Einfügen abbrechen';

  @override
  String get csNewPage => 'Neue Seite';

  @override
  String get csImageCopied => 'Bild kopiert';

  @override
  String get csImageCut => 'Bild ausgeschnitten';

  @override
  String get csImageCommentTitle => 'Bildkommentar';

  @override
  String get csAddCommentHint => 'Kommentar hinzufügen...';

  @override
  String get csRemove => 'Entfernen';

  @override
  String get csCut => 'Ausschneiden';

  @override
  String get csDuplicate => 'Duplizieren';

  @override
  String get csSelectionDuplicated => 'Auswahl dupliziert';

  @override
  String get csChangeColor => 'Farbe ändern';

  @override
  String get csThickness => 'Stärke';

  @override
  String get csDelete => 'Löschen';

  @override
  String get csFingerWrites => 'Finger schreibt';

  @override
  String get csMore => 'Mehr';

  @override
  String get csPresentationMode => 'Präsentationsmodus';

  @override
  String get csPresentationModeSub =>
      'Vollbild ohne Werkzeuge, ideal zum Zeigen von Seiten';

  @override
  String get csLaserSub => 'Zeigen, ohne Spuren zu hinterlassen';

  @override
  String get csDarkPage => 'Dunkle Seite';

  @override
  String get csDarkPageSub =>
      'Seite dunkel anzeigen; deine Notizen bleiben unverändert';

  @override
  String get csRecognizeHandwriting => 'Handschrift erkennen';

  @override
  String get csRecognizeHandwritingSub =>
      'Wandelt Tinte in durchsuchbaren Text um (auf dem Gerät)';

  @override
  String get csRecognizeInProgress => 'Erkennung läuft…';

  @override
  String get csRecognizeNothing => 'Kein Text erkannt.';

  @override
  String csRecognizeDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Zeilen erkannt',
      one: '$count Zeile erkannt',
    );
    return '$_temp0.';
  }

  @override
  String csRecognizeFailed(String error) {
    return 'Erkennung fehlgeschlagen: $error';
  }

  @override
  String get csShareLink => 'Per Link teilen';

  @override
  String get csShareLinkSub =>
      'Lädt ein PDF in deine Nextcloud hoch und erzeugt einen öffentlichen Link';

  @override
  String get csShareLinkInProgress => 'Link wird erstellt…';

  @override
  String get csShareLinkTitle => 'Öffentlicher Link';

  @override
  String get csShareLinkBody =>
      'Wer diesen Link hat, kann das PDF ansehen. Über deine Nextcloud widerrufbar.';

  @override
  String get csShareLinkCopied => 'Link in die Zwischenablage kopiert.';

  @override
  String csShareLinkFailed(String error) {
    return 'Teilen fehlgeschlagen: $error';
  }

  @override
  String get csCopyLink => 'Link kopieren';

  @override
  String get csShare => 'Teilen';

  @override
  String get csRevokeLink => 'Link widerrufen';

  @override
  String get csRevokeLinkDone => 'Link widerrufen.';

  @override
  String get csShareLinkUpdate => 'Geteiltes PDF aktualisieren';

  @override
  String get csShareLinkUpdated => 'PDF aktualisiert.';

  @override
  String get csChangeSelectionColor => 'Farbe der Auswahl ändern';

  @override
  String get csSelectionThickness => 'Stärke der Auswahl';

  @override
  String csWidthPx(String width) {
    return '$width px';
  }

  @override
  String get csFlipHorizontal => 'Horizontal spiegeln';

  @override
  String get csFlipVertical => 'Vertikal spiegeln';

  @override
  String get csCopyAsImage => 'Als Bild kopieren';

  @override
  String get csPasteInAnotherNotebook => 'In ein anderes Notizbuch einfügen…';

  @override
  String get csKeyDelete => 'Entf';

  @override
  String get csCreateSymbol => 'Symbol erstellen';

  @override
  String get csSelect => 'Auswählen';

  @override
  String get csImportFile => 'Datei importieren…';

  @override
  String get csInsertText => 'Text einfügen';

  @override
  String csInsertSymbolCount(int count) {
    return 'Symbol einfügen ($count)';
  }

  @override
  String get csClearPage => 'Seite leeren';

  @override
  String get csExportPng => 'PNG exportieren';

  @override
  String get csExportPdf => 'PDF exportieren';

  @override
  String get csClearPageConfirmBody =>
      'Alle Elemente auf dieser Seite werden gelöscht. Fortfahren?';

  @override
  String get csClear => 'Leeren';

  @override
  String get csCreateSymbolTitle => 'Wiederverwendbares Symbol erstellen';

  @override
  String get csSymbolNameLabel => 'Symbolname';

  @override
  String get csLibraryLabel => 'Bibliothek:';

  @override
  String get csNoLibraryNotice =>
      'Keine Bibliothek vorhanden. Es wird eine Bibliothek „Symbole“ erstellt.';

  @override
  String get csCreate => 'Erstellen';

  @override
  String csSymbolCreated(String name) {
    return 'Symbol „$name“ erstellt!';
  }

  @override
  String csSaveFileDialogTitle(String fileName) {
    return '$fileName speichern';
  }

  @override
  String get csExportCurrentPagePng => 'Aktuelle Seite (PNG)';

  @override
  String get csExportCurrentChapter => 'Aktuelles Kapitel';

  @override
  String get csExportEntireNotebook => 'Gesamtes Notizbuch';

  @override
  String csExportingPages(int count) {
    return '$count Seiten werden exportiert...';
  }

  @override
  String csChooseFolderForImages(int count) {
    return 'Ordner für die $count Bilder wählen';
  }

  @override
  String csPngExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return 'PNG exportiert ($_temp0)';
  }

  @override
  String csExportError(String error) {
    return 'Fehler beim Export: $error';
  }

  @override
  String get csExportCurrentPage => 'Aktuelle Seite';

  @override
  String csGeneratingPdf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return 'PDF wird erstellt ($_temp0)...';
  }

  @override
  String csPdfExportError(String error) {
    return 'Fehler beim PDF-Export: $error';
  }

  @override
  String csPdfExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return 'PDF exportiert: $_temp0';
  }

  @override
  String get csChapterSeparatorEyebrow => 'KAPITEL';

  @override
  String get csSelectionCopiedAsImage => 'Auswahl als Bild kopiert';

  @override
  String csCopyImageError(String error) {
    return 'Fehler beim Kopieren des Bildes: $error';
  }

  @override
  String get csExport => 'Exportieren';

  @override
  String csPageNumber(int number) {
    return 'Seite $number';
  }

  @override
  String csPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return '$_temp0';
  }

  @override
  String get csExportChapterTitle => 'Kapitel exportieren';

  @override
  String get csExportNotebookTitle => 'Gesamtes Notizbuch exportieren';

  @override
  String get csChapterSeparatorQuestion =>
      'Vor jedem Kapitel eine Trennseite einfügen?';

  @override
  String get csYesWithSeparators => 'Ja, mit Trennseiten';

  @override
  String get csNoPagesOnly => 'Nein, nur die Seiten';

  @override
  String csTotalPages(int count) {
    return 'Seiten insgesamt: $count';
  }

  @override
  String csFromPage(int page) {
    return 'Von Seite: $page';
  }

  @override
  String csToPage(int page) {
    return 'Bis Seite: $page';
  }

  @override
  String csWillExportPages(int count, int start, int end) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten werden exportiert ($start–$end)',
      one: '$count Seite wird exportiert ($start–$end)',
    );
    return '$_temp0';
  }

  @override
  String csChapterLabelWithCount(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return '$title ($_temp0)';
  }

  @override
  String get csGoToPage => 'Zu Seite springen';

  @override
  String get csDuplicatePage => 'Seite duplizieren';

  @override
  String get csNewPageAfter => 'Neue Seite danach';

  @override
  String get csDeletePageConfirmTitle => 'Seite löschen?';

  @override
  String csDeletePageConfirmBody(int number) {
    return 'Seite $number und ihr gesamter Inhalt werden gelöscht.';
  }

  @override
  String get csExportAsPdf => 'Als PDF exportieren';

  @override
  String get csExportAsPng => 'Als PNG exportieren';

  @override
  String get csExportAsLatex => 'Als LaTeX exportieren';

  @override
  String get csExportLatexSubtitle =>
      'Formeln, Text und Schaltungen aus deiner Handschrift. Bitte Ergebnis prüfen.';

  @override
  String csGeneratingLatex(int page, int total) {
    return 'Seite $page von $total wird gelesen…';
  }

  @override
  String get csLatexExported => 'LaTeX exportiert';

  @override
  String get csExportAsMarkdown => 'Als Markdown exportieren';

  @override
  String get csExportMarkdownSubtitle =>
      'Eine Notiz für Obsidian und andere Markdown-Apps, aus deiner Handschrift gelesen. Bitte Ergebnis prüfen.';

  @override
  String get csMarkdownExported => 'Markdown exportiert';

  @override
  String get csExportAsNotebook => 'Als .abelnote exportieren (nativ)';

  @override
  String get csExportNotebookSubtitle =>
      'Natives Format, volle Vektorqualität (für Backup oder Übertragung)';

  @override
  String get csGeneratingNotebook => '.abelnote wird erstellt…';

  @override
  String csNotebookExported(String size) {
    return '.abelnote exportiert ($size KB)';
  }

  @override
  String csNotebookExportError(String error) {
    return 'Fehler beim .abelnote-Export: $error';
  }

  @override
  String get csImageOrPdf => 'Bild oder PDF';

  @override
  String get csChangePaperType => 'Papierart ändern';

  @override
  String get csPenToMonitor => 'Stift → Monitor';

  @override
  String get csPenToMonitorSubtitle =>
      'Den Stift auf einen einzelnen Bildschirm beschränken';

  @override
  String get csPaperType => 'Papierart';

  @override
  String get csPaperBlank => 'Blanko';

  @override
  String get csPaperLinedNarrow => 'Enge Linien';

  @override
  String get csPaperLinedWide => 'Weite Linien';

  @override
  String get csPaperGrid => 'Karo';

  @override
  String get csPaperDotted => 'Punktraster';

  @override
  String get csPaperCornell => 'Cornell';

  @override
  String get csPaperIsometric => 'Isometrisch';

  @override
  String get csPaperMusic => 'Notenlinien';

  @override
  String get csPaperApplyTo => 'Anwenden auf';

  @override
  String get csPaperThisPage => 'Diese Seite';

  @override
  String get csPaperAllPages => 'Alle Seiten';

  @override
  String get csLineSpacing => 'Abstand';

  @override
  String csLineSpacingMm(String value) {
    return '$value mm';
  }

  @override
  String get csMapPenToMonitor => 'Stift einem Monitor zuordnen';

  @override
  String csPenMappedTo(String monitor) {
    return 'Stift zugeordnet zu $monitor';
  }

  @override
  String get csAllMonitors => 'Alle Monitore';

  @override
  String get csAllMonitorsSubtitle =>
      'Zurücksetzen (Stift über den ganzen Desktop)';

  @override
  String get csPenReset => 'Stift zurückgesetzt';

  @override
  String get csShapeLine => 'Linie';

  @override
  String get csShapeCircle => 'Kreis';

  @override
  String get csShapeRectangle => 'Rechteck';

  @override
  String get csShapeTriangle => 'Dreieck';

  @override
  String get csShapeArrow => 'Pfeil';

  @override
  String get csInvalidRangeError =>
      'Gib einen gültigen Bereich ein (z. B. 1–10).';

  @override
  String get csImportPdfTitle => 'PDF importieren';

  @override
  String csAllPagesWithCount(int count) {
    return 'Alle Seiten ($count)';
  }

  @override
  String get csAllPages => 'Alle Seiten';

  @override
  String get csCustomRange => 'Eigener Bereich';

  @override
  String get csFromLabel => 'Von';

  @override
  String get csToLabel => 'Bis';

  @override
  String get csImport => 'Importieren';

  @override
  String libErrorGeneric(String error) {
    return 'Fehler: $error';
  }

  @override
  String libErrorOpen(String error) {
    return 'Fehler beim Öffnen: $error';
  }

  @override
  String get libImportCannotReadFile => 'Die Datei kann nicht gelesen werden';

  @override
  String get libImportInProgress => 'Import läuft…';

  @override
  String get libServiceUnavailable => 'Dienst nicht verfügbar';

  @override
  String libImportedTitleSuffix(String title) {
    return '$title (importiert)';
  }

  @override
  String libImportSuccess(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return 'Importiert: „$title“ ($_temp0)';
  }

  @override
  String get libImportCorruptedFile =>
      'Diese Datei ist kein gültiges AbelNotes-Notizbuch. Sie ist möglicherweise unvollständig oder beschädigt.';

  @override
  String get libExport => 'Exportieren';

  @override
  String get libImportOneNoteUnreadable =>
      'AbelNotes kann diese OneNote-Datei nicht lesen. Sie verwendet möglicherweise ein noch nicht unterstütztes Format oder ist beschädigt.';

  @override
  String libErrorImport(String error) {
    return 'Fehler beim Import: $error';
  }

  @override
  String libErrorCreate(String error) {
    return 'Fehler beim Erstellen: $error';
  }

  @override
  String get libSketchDefaultTitle => 'Skizze';

  @override
  String libErrorCreateSketch(String error) {
    return 'Fehler beim Erstellen der Skizze: $error';
  }

  @override
  String get libRemoveFromFavorites => 'Aus Favoriten entfernen';

  @override
  String get libAddToFavorites => 'Zu Favoriten hinzufügen';

  @override
  String get libRename => 'Umbenennen';

  @override
  String get libChangeCover => 'Einband ändern';

  @override
  String get libCoverColor => 'Farbe';

  @override
  String get libCoverPattern => 'Muster';

  @override
  String get libCoverApply => 'Übernehmen';

  @override
  String get libCoverStyleAuto => 'Automatisch (nach Papiertyp)';

  @override
  String get libCoverStylePlain => 'Einfarbig';

  @override
  String get libCoverStylePinstripe => 'Nadelstreifen';

  @override
  String get libCoverStyleDiagonal => 'Diagonale Streifen';

  @override
  String get libCoverStylePolka => 'Punkte';

  @override
  String get libCoverStyleGingham => 'Vichy-Karo';

  @override
  String get libCoverStyleWaves => 'Wellen';

  @override
  String get libCoverStyleLabel => 'Etikett';

  @override
  String get libCoverStyleTwoTone => 'Zweifarbig';

  @override
  String get libCoverStyleSheen => 'Glanz';

  @override
  String get libMoveToFolder => 'In Ordner verschieben';

  @override
  String get libNoFolder => 'Kein Ordner';

  @override
  String get libNewFolder => 'Neuer Ordner';

  @override
  String get libRenameFolder => 'Ordner umbenennen';

  @override
  String get libFolderNameHint => 'Ordnername';

  @override
  String get libAllNotebooks => 'Alle';

  @override
  String get libDeleteFolder => 'Ordner löschen';

  @override
  String libDeleteFolderTitle(String name) {
    return 'Ordner „$name“ löschen?';
  }

  @override
  String get libDeleteFolderBody =>
      'Die enthaltenen Notizbücher werden nicht gelöscht. Sie bleiben ohne Ordner in der Bibliothek.';

  @override
  String get libDelete => 'Löschen';

  @override
  String get libDeleteNotebookTitle => 'Dieses Notizbuch löschen?';

  @override
  String get libDeleteNotebookBody =>
      'Es wird in den Papierkorb verschoben. Du kannst es unter Einstellungen > Speicher wiederherstellen.';

  @override
  String get libCancel => 'Abbrechen';

  @override
  String get libRenameNotebookTitle => 'Notizbuch umbenennen';

  @override
  String get libSave => 'Speichern';

  @override
  String get libSortTitle => 'Sortierung';

  @override
  String get libAppName => 'AbelNotes';

  @override
  String get libSearchHintShort => 'Suchen…';

  @override
  String get libSearchHintNotebooks => 'Notizbücher suchen…';

  @override
  String get libSettingsTooltip => 'Einstellungen';

  @override
  String get libMoreTooltip => 'Mehr';

  @override
  String get libViewAsList => 'Listenansicht';

  @override
  String get libViewAsGrid => 'Rasteransicht';

  @override
  String libSortWithLabel(String sortLabel) {
    return 'Sortierung: $sortLabel';
  }

  @override
  String get libImportNotebookMenu => 'Importieren…';

  @override
  String get libYourNotebooks => 'Deine Notizbücher';

  @override
  String libItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Elemente',
      one: '$count Element',
    );
    return '$_temp0';
  }

  @override
  String get libNewNotebook => 'Neues Notizbuch';

  @override
  String get libSketches => 'Skizzen';

  @override
  String get libInfiniteSpace => 'unendliche Fläche';

  @override
  String get libShowAll => 'Alle anzeigen';

  @override
  String get libShowLess => 'Weniger anzeigen';

  @override
  String get libNewSketch => 'Neue Skizze';

  @override
  String get libNew => 'Neu';

  @override
  String libPagesAbbrev(int count) {
    return '$count S.';
  }

  @override
  String libPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return '$_temp0';
  }

  @override
  String get libSyncingWithServer => 'Synchronisierung mit dem Server…';

  @override
  String libDownloadingProgress(int done, int total) {
    return '$done/$total Notizbücher werden geladen…';
  }

  @override
  String get libLoadingNotebooks => 'Notizbücher werden geladen…';

  @override
  String get libLoadingNotebooksFromServer =>
      'Notizbücher werden vom Server geladen…';

  @override
  String get libTimeNow => 'jetzt';

  @override
  String libTimeMinutesAgo(int count) {
    return 'vor $count Min.';
  }

  @override
  String libTimeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'vor $count Stunden',
      one: 'vor $count Stunde',
    );
    return '$_temp0';
  }

  @override
  String libTimeDaysAgo(int count) {
    return 'vor $count T.';
  }

  @override
  String libTimeWeeksAgo(int count) {
    return 'vor $count Wo.';
  }

  @override
  String libTimeMonthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'vor $count Monaten',
      one: 'vor $count Monat',
    );
    return '$_temp0';
  }

  @override
  String libTimeYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'vor $count Jahren',
      one: 'vor $count Jahr',
    );
    return '$_temp0';
  }

  @override
  String get libNotebookTitleLabel => 'Titel';

  @override
  String get libCoverLabel => 'Einband';

  @override
  String get libPaperLabel => 'Papier';

  @override
  String get libPaperBlank => 'Blanko';

  @override
  String get libPaperLined => 'Liniert';

  @override
  String get libPaperGrid => 'Karo';

  @override
  String get libPaperDotted => 'Punktraster';

  @override
  String get pageSizeLabel => 'Seitengröße';

  @override
  String get pageSizeLetter => 'Letter';

  @override
  String get pageSizeLegal => 'Legal';

  @override
  String get pageSizeSquare => 'Quadratisch';

  @override
  String get pageSizePortrait => 'Hochformat';

  @override
  String get pageSizeLandscape => 'Querformat';

  @override
  String get pageSizeCustom => 'Benutzerdefiniert';

  @override
  String get pageSizeWidthMm => 'Breite (mm)';

  @override
  String get pageSizeHeightMm => 'Höhe (mm)';

  @override
  String get pageSizeRange => 'Von 50 bis 600 mm';

  @override
  String get pageSizeApply => 'Übernehmen';

  @override
  String pageSizeCustomMm(String width, String height) {
    return '$width × $height mm';
  }

  @override
  String get libCreate => 'Erstellen';

  @override
  String get setSectionGeneral => 'Allgemein';

  @override
  String get setSectionInput => 'Stift & Eingabe';

  @override
  String get setSectionSync => 'Synchronisierung';

  @override
  String get setSectionStorage => 'Speicher';

  @override
  String get setSectionShortcuts => 'Tastenkürzel';

  @override
  String get setSectionAdvanced => 'Erweitert';

  @override
  String get setSectionAbout => 'Über';

  @override
  String get setBackToLibrary => 'Bibliothek';

  @override
  String get setSettingsTitle => 'Einstellungen';

  @override
  String get setThemeLabel => 'Design';

  @override
  String get setThemeLight => 'Hell';

  @override
  String get setThemePaper => 'Papier';

  @override
  String get setThemeDark => 'Dunkel';

  @override
  String get setEink => 'E-Ink-Display';

  @override
  String get setEinkSub =>
      'Schwarzweiß, ohne Animationen, Schatten oder Unschärfe. Auto schaltet es auf E-Ink-Tablets ein.';

  @override
  String get setEinkAuto => 'Auto';

  @override
  String get setEinkOn => 'An';

  @override
  String get setEinkOff => 'Aus';

  @override
  String get setLanguage => 'Sprache';

  @override
  String get setLanguageSub => 'Sprache der Benutzeroberfläche';

  @override
  String get setLanguageItalian => 'Italiano';

  @override
  String get setFavoritesFirst => 'Favoriten zuerst';

  @override
  String get setFavoritesFirstSub =>
      'Favorisierte Notizbücher oben in der Bibliothek anzeigen';

  @override
  String get setStylusOnly => 'Nur Stift';

  @override
  String get setStylusOnlySub =>
      'Ignoriert Fingerberührungen beim Schreiben. Zoomen und Verschieben mit zwei Fingern funktionieren weiterhin.';

  @override
  String get setStylusOnlyWaiting =>
      'Gilt, sobald du auf diesem Gerät zum ersten Mal einen Stift benutzt. Bis dahin schreibt der Finger.';

  @override
  String get setPressureThickness => 'Druck → Stärke';

  @override
  String get setPressureThicknessSub => 'Strichstärke abhängig vom Stiftdruck';

  @override
  String get setSpeedThickness => 'Tempo → Stärke';

  @override
  String get setSpeedThicknessSub =>
      'Schnelles Schreiben macht den Strich dünner';

  @override
  String get setStrokeContinuation => 'Strichfortsetzung';

  @override
  String get setStrokeContinuationSub =>
      'Gleicht kurze Aussetzer des Sensors aus (z. B. beim i-Punkt)';

  @override
  String get setPencilDoubleTap => 'Pencil-Doppeltippen';

  @override
  String get setPencilDoubleTapSub =>
      'Zweimal auf den Apple Pencil tippen wechselt zwischen Stift und Radierer';

  @override
  String get setFillShapes => 'Formen füllen';

  @override
  String get setFillShapesSub =>
      'Erkannte Kreise, Rechtecke und Dreiecke erhalten einen leichten Farbton der Tinte';

  @override
  String get setTapUndo => 'Tippen zum Rückgängigmachen';

  @override
  String get setTapUndoSub =>
      'Mit zwei Fingern tippen macht rückgängig, mit drei wiederholt';

  @override
  String get setLaserInDock => 'Laserpointer in der Werkzeugleiste';

  @override
  String get setLaserInDockSub => 'Den Laser neben dem Textmarker zeigen';

  @override
  String get setPenButton => 'Seitentaste des Stifts';

  @override
  String get setPenButtonSub =>
      'Was der Stift tut, während du die Taste hältst (die einzige des S Pen)';

  @override
  String get setPenButton2 => 'Zweite Seitentaste';

  @override
  String get setPenButton2Sub =>
      'Bei Stiften mit zwei Tasten die von der Spitze weiter entfernte';

  @override
  String get setPenButtonHand => 'Hand';

  @override
  String get setPenButtonNone => 'Keine';

  @override
  String get setPenDoubleTap => 'Doppeltippen auf den Stift';

  @override
  String get setPenSwipeUp => 'Auf dem Stift nach oben wischen';

  @override
  String get setPenSwipeDown => 'Auf dem Stift nach unten wischen';

  @override
  String get setHonorSwipeMode => 'HONOR-Seitenwechsel';

  @override
  String get setHonorSwipeEnabled =>
      'Der systemweite Seitenwechsel ist aktiviert.';

  @override
  String get setHonorSwipeDisabled =>
      'Der systemweite Seitenwechsel ist deaktiviert. Aktiviere ihn in den HONOR-Einstellungen für Wischgesten am Stift.';

  @override
  String get setHonorSwipeDisabledTitle =>
      'Wischgesten am Stift sind deaktiviert';

  @override
  String get setHonorSwipeOpenAction => 'HONOR-Einstellungen öffnen';

  @override
  String get setHonorSwipeUnknown =>
      'Systemeinstellung nicht verfügbar. Prüfe den Seitenwechsel in den HONOR-Einstellungen.';

  @override
  String get setHonorSwipeOpen => 'HONOR-Einstellungen';

  @override
  String get setHonorSwipeOpenFailed =>
      'HONOR-Einstellungen konnten nicht geöffnet werden. Öffne die Stifteinstellungen manuell.';

  @override
  String get setPenGestureEraser => 'Stift / Radierer';

  @override
  String get setPenGesturePrevious => 'Vorheriges Werkzeug';

  @override
  String get setPenGesturePanel => 'Werkzeug-Panel';

  @override
  String get setPenGestureThicker => 'Dickerer Strich';

  @override
  String get setPenGestureThinner => 'Dünnerer Strich';

  @override
  String get setSyncConnectedDesc =>
      'Mit einem WebDAV-Server verbunden. Notizbücher werden auf allen deinen Geräten synchronisiert.';

  @override
  String get setSyncDriveDesc =>
      'Mit Google Drive verbunden. Notizbücher werden auf all deinen Geräten synchronisiert.';

  @override
  String get setSyncLocalOnlyDesc =>
      'Nur-lokal-Modus: Notizbücher bleiben auf diesem Gerät. Verbinde einen WebDAV-Server, um von mehreren Geräten darauf zuzugreifen.';

  @override
  String get setSyncWebdav => 'Nextcloud / WebDAV';

  @override
  String setSyncAccountInfo(String host, String username) {
    return '$host · $username';
  }

  @override
  String get setSyncNoServer => 'Kein Server verbunden';

  @override
  String get setDisconnect => 'Trennen';

  @override
  String get setConnect => 'Verbinden';

  @override
  String get setDisconnectTitle => 'Verbindung zum Server trennen?';

  @override
  String get setDisconnectBody =>
      'Bereits heruntergeladene Notizbücher bleiben auf diesem Gerät. Die Synchronisierung pausiert, bis du dich wieder verbindest.';

  @override
  String get setCheckCert => 'Serverzertifikat prüfen';

  @override
  String get setCertCheckFailed =>
      'Das Zertifikat des Servers kann nicht überprüft werden.';

  @override
  String get setCertUnchanged =>
      'Das Zertifikat hat sich seit der letzten Verbindung nicht geändert.';

  @override
  String get setCertChangedTitle => 'Neues Zertifikat erkannt';

  @override
  String setCertChangedBody(String oldFingerprint, String newFingerprint) {
    return 'Der Server zeigt einen anderen Fingerabdruck als den gespeicherten. Wenn du das Zertifikat selbst erneuert hast, bestätige, um weiter zu synchronisieren. Falls nicht, BRICH AB und überprüfe dein Netzwerk, bevor du es erneut versuchst.\n\nGespeicherter Fingerabdruck: $oldFingerprint\nAktueller Fingerabdruck: $newFingerprint';
  }

  @override
  String get setCertConfirmNew => 'Neues Zertifikat bestätigen';

  @override
  String get setCancel => 'Abbrechen';

  @override
  String get setShortcutPen => 'Stift';

  @override
  String get setShortcutUndo => 'Rückgängig';

  @override
  String get setShortcutBrush => 'Pinsel';

  @override
  String get setShortcutRedo => 'Wiederholen';

  @override
  String get setShortcutEraser => 'Radierer';

  @override
  String get setShortcutSelectAll => 'Alles auswählen';

  @override
  String get setShortcutLasso => 'Lasso';

  @override
  String get setShortcutCopy => 'Kopieren';

  @override
  String get setShortcutHand => 'Hand';

  @override
  String get setShortcutCut => 'Ausschneiden';

  @override
  String get setShortcutText => 'Text';

  @override
  String get setShortcutPaste => 'Einfügen';

  @override
  String get setShortcutShape => 'Form';

  @override
  String get setShortcutDuplicate => 'Duplizieren';

  @override
  String get setShortcutChangePage => 'Seite wechseln';

  @override
  String get setShortcutSave => 'Speichern';

  @override
  String get setShortcutFit => 'Einpassen';

  @override
  String get setShortcutCheatSheet => 'Kurzübersicht';

  @override
  String get setKeyboardShortcutsTitle => 'Tastenkürzel';

  @override
  String get setClearCache => 'Cache leeren';

  @override
  String get setClearCacheSub =>
      'Entfernt temporäre Dateien. Notizbücher bleiben unberührt.';

  @override
  String get setClear => 'Leeren';

  @override
  String get setTrash => 'Papierkorb';

  @override
  String get setTrashSub => 'Gelöschte Notizbücher, wiederherstellbar';

  @override
  String get setOpenTrash => 'Papierkorb öffnen';

  @override
  String get setClearCacheDone => 'Cache geleert.';

  @override
  String get setExportLibrary => 'Bibliothek exportieren';

  @override
  String get setExportLibrarySub =>
      'Speichert alle Notizbücher in einem einzigen ZIP-Archiv.';

  @override
  String get setExport => 'Exportieren';

  @override
  String get setExportLibraryEmpty => 'Keine Notizbücher zum Exportieren.';

  @override
  String setExportLibraryDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Notizbücher exportiert',
      one: '$count Notizbuch exportiert',
    );
    return '$_temp0.';
  }

  @override
  String setExportLibraryFailed(String error) {
    return 'Export fehlgeschlagen: $error';
  }

  @override
  String setExportLibraryProgress(int done, int total) {
    return 'Export $done von $total…';
  }

  @override
  String get setExportLibraryCancelled => 'Export abgebrochen.';

  @override
  String setTrashPurgeTitle(String title) {
    return '„$title“ endgültig löschen?';
  }

  @override
  String get setTrashPurgeBody =>
      'Eine Wiederherstellung ist danach nicht mehr möglich.';

  @override
  String get setTrashPurge => 'Endgültig löschen';

  @override
  String get setTrashEmptyTitle => 'Papierkorb leeren?';

  @override
  String get setTrashEmptyBody =>
      'Alle Notizbücher im Papierkorb werden endgültig gelöscht.';

  @override
  String get setTrashEmpty => 'Papierkorb leeren';

  @override
  String get setTrashEmptyState => 'Der Papierkorb ist leer.';

  @override
  String get setTrashRestore => 'Wiederherstellen';

  @override
  String get setAdvancedIntro =>
      'Wiederherstellungswerkzeuge für die seltenen Fälle, in denen ein Notizbuch bei der Synchronisierung hängen bleibt. Nutze sie nur, wenn die Synchronisierung auch nach einem normalen „Sync erzwingen“ aus der Bibliothek weiter fehlschlägt.';

  @override
  String get setForceReloadTitle => 'Notizbuch vom Server neu laden';

  @override
  String get setForceReloadDesc =>
      'Lädt den gesamten Inhalt des Notizbuchs erneut aus dem Delta-Ordner des Servers und überschreibt die lokale Kopie. Nützlich, wenn die Seitenzahl falsch wirkt oder sich das Notizbuch nicht öffnen lässt. Auf dem Server gehen keine Daten verloren.';

  @override
  String setErrorGeneric(String error) {
    return 'Fehler: $error';
  }

  @override
  String setPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return '$_temp0';
  }

  @override
  String get setReload => 'Neu laden';

  @override
  String get setCloseNotebookFirst =>
      'Schließe das Notizbuch, bevor du es vom Server neu lädst.';

  @override
  String setReloadConfirmTitle(String title) {
    return '„$title“ neu laden?';
  }

  @override
  String get setReloadConfirmBody =>
      'Lädt Metadaten, Dokument, Seiten und Medien erneut aus dem Delta-Ordner des Servers. Die lokale Kopie wird ersetzt.\n\nNoch nicht synchronisierte lokale Änderungen gehen verloren. Fortfahren?';

  @override
  String setReloadInProgress(String title) {
    return '„$title“ wird neu geladen…';
  }

  @override
  String get setNotConnectedWebdav =>
      'Nicht mit einem WebDAV-Server verbunden.';

  @override
  String setReloadDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '$count Seite',
    );
    return '„$title“ neu geladen: $_temp0.';
  }

  @override
  String setReloadFailed(String error) {
    return 'Neu laden fehlgeschlagen: $error';
  }

  @override
  String get setAboutTagline => 'Eine Local-First-App für Handschrift.';

  @override
  String get setAboutOffline =>
      'Funktioniert offline; die Synchronisierung mit Nextcloud, Google Drive oder WebDAV ist optional.';

  @override
  String setAboutVersion(String version, String commit) {
    return 'Version $version · Build $commit';
  }

  @override
  String get setReportProblem => 'Problem melden';

  @override
  String get setReportProblemSub =>
      'Kopiert das Fehlerprotokoll in die Zwischenablage, damit du es der Meldung anhängen kannst.';

  @override
  String get setCopyLog => 'Protokoll kopieren';

  @override
  String get setReportProblemEmpty => 'Keine Fehler protokolliert.';

  @override
  String get setCopyLogDone => 'Protokoll in die Zwischenablage kopiert.';

  @override
  String get setDetailedLog => 'Ausführliches Protokoll';

  @override
  String get setDetailedLogSub =>
      'Zeichnet auch Synchronisierung und Stift im Detail auf, damit ein kopiertes Protokoll ein Problem besser erklärt. Lass es aus, wenn du es nicht brauchst.';

  @override
  String get setContribute => 'Hilf, die Erkennung zu verbessern';

  @override
  String get setContributeSub =>
      'Schreib ein paar Formeln und Schaltzeichen auf contribute.abelnotes.app. Die App sendet deine Notizen nie: Proben verlassen nur diese Seite, und nur wenn du sie absendest.';

  @override
  String get setContributeOpen => 'Seite öffnen';

  @override
  String get onbManagedServerTitle => 'Verwalteter AbelNotes-Server';

  @override
  String get driveSignInFailed =>
      'Die Google-Anmeldung wurde nicht abgeschlossen. Es wurde nichts geändert.';

  @override
  String get driveSignInCancelled => 'Anmeldung abgebrochen.';

  @override
  String get driveNotConfigured =>
      'Dieser Build enthält keine Google-Zugangsdaten, daher ist die Drive-Synchronisierung nicht verfügbar.';

  @override
  String get driveNoKeyring =>
      'Dieses System hat keinen sicheren Speicher, daher kann das Google-Konto nicht sicher abgelegt werden. Die Drive-Synchronisierung ist hier nicht verfügbar.';

  @override
  String get driveConnectedTitle => 'Google Drive verbunden';

  @override
  String get setSyncDriveTitle => 'Google Drive';

  @override
  String get setSyncDriveConnected =>
      'Notizbücher werden über dein Google Drive synchronisiert.';

  @override
  String get setSyncDriveNotConnected => 'Nicht verbunden.';

  @override
  String get setSyncDriveDesktopOnly => 'Vorerst nur am Computer verfügbar.';

  @override
  String get setDriveDisconnectTitle => 'Google Drive trennen?';

  @override
  String get setDriveDisconnectBody =>
      'Notizbücher, die bereits in deinem Drive liegen, bleiben dort. Die App hört nur auf, sie zu synchronisieren. Die Notizbücher auf diesem Gerät bleiben unberührt.';

  @override
  String get setDriveDisconnectConfirm => 'Trennen';

  @override
  String get setSyncOneBackendNote =>
      'Notizbücher werden immer nur an einen Ort synchronisiert: deinen eigenen Server oder dein Google Drive.';

  @override
  String get setSyncSwitchTitle =>
      'Synchronisierung auf Google Drive umstellen?';

  @override
  String get setSyncSwitchBody =>
      'Deine Notizbücher bleiben auf diesem Gerät und werden in dein Google Drive hochgeladen. Die Kopien auf deinem Server bleiben, wo sie sind, erhalten aber ab dann keine Aktualisierungen mehr. Es wird nichts gelöscht.';

  @override
  String get setSyncSwitchConfirm => 'Auf Drive umstellen';

  @override
  String get setSyncInactiveNote =>
      'Eingerichtet, aber nicht in Verwendung: Die Synchronisierung läuft über das andere Ziel.';

  @override
  String libPendingNewDrive(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Notizbücher sind noch nicht in Google Drive: $names',
      one: '„$names“ ist noch nicht in Google Drive',
    );
    return '$_temp0';
  }

  @override
  String libPendingNewServer(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Notizbücher sind noch nicht auf deinem Server: $names',
      one: '„$names“ ist noch nicht auf deinem Server',
    );
    return '$_temp0';
  }

  @override
  String libPendingChanges(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Änderungen an $count Notizbüchern noch nicht hochgeladen: $names',
      one: 'Änderungen an „$names“ noch nicht hochgeladen',
    );
    return '$_temp0';
  }

  @override
  String get libPendingUploadsHint =>
      'Solange bleiben sie auf diesem Gerät. Lass die App einen Moment geöffnet.';

  @override
  String get libDeleteRemotePending =>
      'Hier gelöscht. Entfernen aus der Cloud fehlgeschlagen: wird automatisch wiederholt.';

  @override
  String libPendingRemoteDeletes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Notizbücher hier gelöscht, noch aus der Cloud zu entfernen',
      one: '$count Notizbuch hier gelöscht, noch aus der Cloud zu entfernen',
    );
    return '$_temp0';
  }

  @override
  String get libPendingRemoteDeletesHint =>
      'Bis dahin sehen deine anderen Geräte es noch. Neuer Versuch, sobald die Verbindung wieder da ist.';

  @override
  String get libServerUnreachable => 'Server nicht erreichbar';

  @override
  String get libServerUnreachableHint =>
      'Änderungen bleiben auf diesem Gerät und werden hochgeladen, sobald die Verbindung wieder da ist.';

  @override
  String get libStorageFullDrive => 'Dein Google Drive ist voll';

  @override
  String get libStorageFullServer => 'Auf deinem Server ist kein Platz mehr';

  @override
  String get libStorageFullBody =>
      'Die Notizbücher bleiben auf diesem Gerät sicher, können aber erst hochgeladen werden, wenn du Platz schaffst. Google Drive teilt sich den Speicher mit Gmail und Fotos.';

  @override
  String get libStorageFullBodyServer =>
      'Die Notizbücher bleiben auf diesem Gerät sicher, können aber erst hochgeladen werden, wenn auf dem Server Platz frei wird.';

  @override
  String get libKeepOnDevice => 'Nur auf diesem Gerät behalten';

  @override
  String get libResumeSync => 'Dieses Notizbuch wieder synchronisieren';

  @override
  String get libKeepOnDeviceTitle =>
      'Dieses Notizbuch nur auf diesem Gerät behalten?';

  @override
  String get libKeepOnDeviceBody =>
      'Es wird nicht mehr hochgeladen, und andere Geräte erhalten es nicht mehr. Hier bleibt es voll nutzbar.';

  @override
  String get libKeepOnDeviceRemoveCopy =>
      'Auch die bereits hochgeladene Kopie löschen';

  @override
  String get libKeepOnDeviceConfirm => 'Nur hier behalten';

  @override
  String get libLocalOnlyDone => 'Nur auf diesem Gerät behalten.';

  @override
  String get syncLocalOnlyTooltip => 'Nur auf diesem Gerät behalten';

  @override
  String get libFreeSpace => 'Speicherplatz auf diesem Gerät freigeben';

  @override
  String get libKeepOnThisDevice => 'Auf dieses Gerät laden';

  @override
  String get libFreeSpaceTitle =>
      'Dieses Notizbuch von diesem Gerät entfernen?';

  @override
  String get libFreeSpaceBody =>
      'Das Notizbuch bleibt auf dem Remote-Speicher und auf deinen anderen Geräten. Hier wird es zu einer Karte, die du antippen kannst, um es wieder zu laden. Bis dahin lässt es sich offline nicht öffnen, und die Suche durchsucht es nicht.';

  @override
  String get libFreeSpaceConfirm => 'Speicher freigeben';

  @override
  String libFreeSpaceDone(String size) {
    return 'Von diesem Gerät entfernt. $size freigegeben.';
  }

  @override
  String get libFreeSpaceNotSynced =>
      'Dieses Notizbuch enthält Änderungen, die der Remote-Speicher noch nicht hat. Sobald sie hochgeladen sind, ist es möglich.';

  @override
  String get libFreeSpaceOpenNotebook => 'Schließe zuerst das Notizbuch.';

  @override
  String get libKeepOnThisDeviceDone =>
      'Es wird wieder auf dieses Gerät geladen.';

  @override
  String get syncNotOnDeviceTooltip =>
      'Auf dem Remote-Speicher, nicht auf diesem Gerät';

  @override
  String get onbDriveShort => 'Google Drive';

  @override
  String get onbDriveUnavailable => 'In diesem Build nicht verfügbar';

  @override
  String get onbLicenseNote =>
      'Freie Open-Source-Software (AGPL-3.0). „AbelNotes“ ist eine Marke des Projekts.';

  @override
  String logConnectionError(String error) {
    return 'Verbindungsfehler: $error';
  }

  @override
  String get logCertificateChanged =>
      'Das Zertifikat des Servers hat sich seit der letzten Verbindung geändert. Wenn das von dir kam (z. B. Zertifikatserneuerung), bestätige den neuen Fingerabdruck unter Einstellungen > Synchronisierung.';

  @override
  String get logCertConfirmTitle => 'Identität des Servers prüfen';

  @override
  String get logCertConfirmBody =>
      'Erste Verbindung zu diesem Server. Vergleiche diesen Fingerabdruck mit dem deines Servers (z. B. über die Kommandozeile), bevor du fortfährst:';

  @override
  String get logCertConfirmTrust => 'Ich vertraue ihm, fortfahren';

  @override
  String get logBackTooltip => 'Zurück';

  @override
  String get logTitle => 'Deine Nextcloud verbinden';

  @override
  String get logSubtitle =>
      'Jeder WebDAV-/Nextcloud-Server (VPS, selbst gehostet, LAN). Keine Cloud von Dritten.';

  @override
  String get logServerUrlLabel => 'Server-URL';

  @override
  String get logServerUrlHint => 'https://cloud.example.com';

  @override
  String get logServerUrlRequired => 'Gib die Server-URL ein';

  @override
  String get logServerUrlInvalid => 'Muss mit http:// oder https:// beginnen';

  @override
  String get logUsernameLabel => 'Benutzername';

  @override
  String get logUsernameRequired => 'Benutzername erforderlich';

  @override
  String get logPasswordLabel => 'Passwort / App-Passwort';

  @override
  String get logPasswordRequired => 'Passwort erforderlich';

  @override
  String get logAppPasswordHint =>
      'Empfohlen: ein App-Passwort, erzeugt in den Nextcloud-Einstellungen.';

  @override
  String get logServerTypeNextcloud => 'Nextcloud / ownCloud';

  @override
  String get logServerTypeWebdav => 'Anderes WebDAV';

  @override
  String get logServerUrlHintWebdav => 'https://dav.example.com/ordner';

  @override
  String get logWebdavExperimental =>
      'Generische WebDAV-Backends (Synology, Seafile, rclone…) sind experimentell: Nur Nextcloud ist vollständig getestet. Halte Sicherungen deiner Notizbücher bereit.';

  @override
  String get logWebdavUrlHint =>
      'Vollständige WebDAV-URL samt Pfad (z. B. Synology https://nas:5006/home, Seafile https://server/seafdav). Das Teilen per Link ist bei generischem WebDAV nicht verfügbar.';

  @override
  String get logConnectButton => 'Verbinden';

  @override
  String get chromeBackToLibraryTooltip => 'Zurück zur Bibliothek';

  @override
  String get chromeLibrary => 'Bibliothek';

  @override
  String get chromeUnsaved => 'Nicht gespeichert';

  @override
  String get chromeMouseDrawsTooltip =>
      'Maus zeichnet. Tippen, um sie zum Auswählen zu verwenden';

  @override
  String get chromeMouseSelectsTooltip =>
      'Maus wählt aus. Tippen, um mit der Maus zu zeichnen';

  @override
  String get chromeUndo => 'Rückgängig';

  @override
  String get chromeRedo => 'Wiederholen';

  @override
  String get chromeAllPages => 'Alle Seiten';

  @override
  String get chromePrevPage => 'Vorherige Seite';

  @override
  String get chromeNextPage => 'Nächste Seite';

  @override
  String get chromePinPages => 'Neben der Seite anheften';

  @override
  String get chromeUnpinPages => 'Seiten lösen';

  @override
  String chromePageIndicator(String current, int total) {
    return '$current / $total';
  }

  @override
  String get chromePageShort => 'Seite';

  @override
  String get chromeAddPage => 'Seite hinzufügen';

  @override
  String get chromeSymbols => 'Symbole';

  @override
  String get chromeExport => 'Exportieren';

  @override
  String get chromeMore => 'Mehr';

  @override
  String get chromeInsert => 'Einfügen';

  @override
  String get chromeToolPen => 'Stift · P';

  @override
  String get chromeToolHighlighter => 'Textmarker';

  @override
  String get chromeToolEraser => 'Radierer · E';

  @override
  String get chromeToolLasso => 'Lasso · L';

  @override
  String get chromeToolText => 'Text · T';

  @override
  String get chromeToolLaser => 'Laser';

  @override
  String get chromeToolPan => 'Hand · H';

  @override
  String get chromeDragToMoveBar =>
      'Ziehen, um die Werkzeugleiste zu verschieben';

  @override
  String get chromeHoldForOptions =>
      'Gedrückt halten oder Rechtsklick für Optionen';

  @override
  String chromeQuickPen(int n) {
    return 'Schnellstift $n';
  }

  @override
  String get chromeAutoShape => 'Auto-Form';

  @override
  String get chromeLabelPen => 'Stift';

  @override
  String get chromeLabelBallpoint => 'Kugelschreiber';

  @override
  String get chromeLabelBrush => 'Pinsel';

  @override
  String get chromeLabelCalligraphy => 'Kalligrafie';

  @override
  String get chromeLabelEraser => 'Radierer';

  @override
  String get chromeLabelLasso => 'Lasso';

  @override
  String get chromeLabelText => 'Text';

  @override
  String get chromeLabelShape => 'Form';

  @override
  String get chromeLabelImage => 'Bild';

  @override
  String get chromeLabelPan => 'Hand';

  @override
  String get chromeColorSection => 'Farbe';

  @override
  String get chromeColorEditHint => 'Eine Farbe lang drücken, um sie zu ändern';

  @override
  String get chromeRecentColors => 'Zuletzt verwendet';

  @override
  String get chromeThicknessSection => 'Stärke';

  @override
  String chromeThicknessPx(String value) {
    return '$value px';
  }

  @override
  String get chromePreview => 'Vorschau';

  @override
  String get chromeModeSection => 'Modus';

  @override
  String get chromeEraserPerArea => 'Nach Fläche';

  @override
  String get chromeEraserPerStroke => 'Nach Strich';

  @override
  String get chromeSizeSection => 'Größe';

  @override
  String get chromePresetOverwrite => 'Mit aktueller überschreiben';

  @override
  String get chromePresetReset => 'Auf Standard zurücksetzen';

  @override
  String get chromeNoPages => 'Keine Seiten';

  @override
  String chromePrevPageTooltip(int number) {
    return 'Vorherige Seite $number. Tippen, um zurückzugehen';
  }

  @override
  String chromePageOfChapterTooltip(int number, int globalNumber) {
    return 'Seite $number des Kapitels · Seite $globalNumber des Notizbuchs';
  }

  @override
  String chromePageTooltip(int number) {
    return 'Seite $number';
  }

  @override
  String get chromeHexLabel => 'Hexadezimal';

  @override
  String get chromeCancel => 'Abbrechen';

  @override
  String get chromeApply => 'Anwenden';

  @override
  String get pmCreateChapterFirst => 'Erstelle zuerst mindestens ein Kapitel.';

  @override
  String pmDeletePagesConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten löschen?',
      one: '1 Seite löschen?',
    );
    return '$_temp0';
  }

  @override
  String get pmActionCannotBeUndone =>
      'Diese Aktion kann nicht rückgängig gemacht werden.';

  @override
  String get pmCancel => 'Abbrechen';

  @override
  String get pmDelete => 'Löschen';

  @override
  String pmSelectedCount(int count) {
    return '$count ausgewählt';
  }

  @override
  String get pmGoToPageTooltip => 'Zu Seite springen…';

  @override
  String get pmAddPage => 'Seite hinzufügen';

  @override
  String get pmClose => 'Schließen';

  @override
  String get pmNewChapter => 'Neues Kapitel';

  @override
  String get pmChapterNameHint => 'Kapitelname';

  @override
  String pmPageDeleted(int number) {
    return 'Seite $number gelöscht';
  }

  @override
  String get pmUndo => 'Rückgängig';

  @override
  String get pmAssignChapter => 'Kapitel zuweisen';

  @override
  String get pmRename => 'Umbenennen';

  @override
  String get pmRenameChapter => 'Kapitel umbenennen';

  @override
  String get pmDeleteChapter => 'Kapitel löschen';

  @override
  String pmDeleteChapterConfirm(String title) {
    return '„$title“ löschen? Die enthaltenen Seiten bleiben erhalten, aber ohne Kapitel.';
  }

  @override
  String get pmGoToPage => 'Zu Seite springen';

  @override
  String pmPageRangeHint(int max) {
    return '1–$max';
  }

  @override
  String get pmGo => 'Los';

  @override
  String get pmOk => 'OK';

  @override
  String get pmInsertBefore => 'Davor einfügen';

  @override
  String get pmInsertAfter => 'Danach einfügen';

  @override
  String get pmDuplicate => 'Duplizieren';

  @override
  String get pmMoveTo => 'Auf Seite verschieben…';

  @override
  String get pmMove => 'Verschieben';

  @override
  String get pmMoveToPage => 'Auf Seite verschieben';

  @override
  String get pmChapterEllipsis => 'Kapitel…';

  @override
  String get pmCorruptAssetTooltip =>
      'Medium auf dem Server beschädigt (abgeschnitten). Importiere das ursprüngliche PDF erneut, um es wiederherzustellen';

  @override
  String get pmLoadingImageTooltip => 'Bild wird vom Server geladen…';

  @override
  String get tedInsertTextTitle => 'Text einfügen';

  @override
  String get tedEditTextTitle => 'Text bearbeiten';

  @override
  String get tedBoldTooltip => 'Fett (Strg+B)';

  @override
  String get tedItalicTooltip => 'Kursiv (Strg+I)';

  @override
  String get tedUnderlineTooltip => 'Unterstrichen (Strg+U)';

  @override
  String get tedStrikethroughTooltip => 'Durchgestrichen';

  @override
  String get tedAlignLeft => 'Links';

  @override
  String get tedAlignCenter => 'Zentriert';

  @override
  String get tedAlignRight => 'Rechts';

  @override
  String get tedWriteHereHint => 'Hier schreiben…';

  @override
  String get tedCancel => 'Abbrechen';

  @override
  String get tedInsert => 'Einfügen';

  @override
  String get cropTitle => 'Bild zuschneiden';

  @override
  String get cropCancel => 'Abbrechen';

  @override
  String get cropConfirm => 'Zuschneiden';

  @override
  String get imgFontSmaller => 'Kleinerer Text';

  @override
  String get imgFontLarger => 'Größerer Text';

  @override
  String get imgCrop => 'Zuschneiden';

  @override
  String get imgCopy => 'Kopieren';

  @override
  String get imgUnlock => 'Entsperren';

  @override
  String get imgLock => 'Sperren';

  @override
  String get imgDelete => 'Löschen';

  @override
  String get imgDeselect => 'Auswahl aufheben';

  @override
  String get imgMoreActions => 'Weitere Aktionen';

  @override
  String get imgBringToFront => 'In den Vordergrund';

  @override
  String get imgSendToBack => 'In den Hintergrund';

  @override
  String get imgComment => 'Kommentar';

  @override
  String get imgFlipHChecked => 'H spiegeln ✓';

  @override
  String get imgFlipH => 'H spiegeln';

  @override
  String get imgCut => 'Ausschneiden';

  @override
  String get syncOkTooltip => 'Synchronisiert';

  @override
  String get syncPendingTooltip => 'Synchronisierung…';

  @override
  String get syncOfflineTooltip => 'Offline';

  @override
  String get syncConflictTooltip => 'Konflikt';

  @override
  String get confDecideLater => 'Später entscheiden';

  @override
  String confTitlePageDeletedElsewhere(int pageNumber) {
    return 'Seite $pageNumber anderswo gelöscht';
  }

  @override
  String confTitleConflictPage(int pageNumber) {
    return 'Konflikt: Seite $pageNumber';
  }

  @override
  String get confDeletionExplainer =>
      'Du hast diese Seite bearbeitet, aber ein anderes Gerät hat sie gelöscht. Möchtest du sie behalten oder löschen?';

  @override
  String get confKeepPage => 'Seite behalten';

  @override
  String get confLocalYours => 'Lokal (deine)';

  @override
  String get confRemoteOtherDevice => 'Remote (anderes Gerät)';

  @override
  String get confKeepAllLocal => 'Alle lokalen behalten';

  @override
  String get confAcceptAllRemote => 'Alle Remote-Versionen übernehmen';

  @override
  String confProgressIndicator(int current, int total, num decided) {
    String _temp0 = intl.Intl.pluralLogic(
      decided,
      locale: localeName,
      other: '$decided entschieden',
      one: '$decided entschieden',
    );
    return '$current / $total  ($_temp0)';
  }

  @override
  String get confApplyChoices => 'Auswahl anwenden';

  @override
  String confDecidedProgress(int decided, num total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'entschieden',
      one: 'entschieden',
    );
    return '$decided/$total $_temp0';
  }

  @override
  String get confJumpToConflict => 'Zum Konflikt springen';

  @override
  String confJumpDecidedCount(int decided, int total) {
    return '$decided/$total entschieden';
  }

  @override
  String confJumpItemPage(int pageNumber) {
    return 'S. $pageNumber';
  }

  @override
  String confJumpItemPageWithChapter(int pageNumber, String chapterName) {
    return 'S. $pageNumber · $chapterName';
  }

  @override
  String get confDismissDialogTitle => 'Abbrechen?';

  @override
  String get confDismissDialogBody =>
      'Nicht angewendete Entscheidungen gehen verloren. Die lokale Version wird beibehalten.';

  @override
  String get confContinue => 'Weiter';

  @override
  String get confCancel => 'Abbrechen';

  @override
  String get confModifiedJustNow => 'Gerade eben';

  @override
  String confModifiedMinutesAgo(int minutes) {
    return 'vor $minutes Min.';
  }

  @override
  String confModifiedHoursAgo(num hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'vor $hours Stunden',
      one: 'vor $hours Stunde',
    );
    return '$_temp0';
  }

  @override
  String get confDeletePage => 'Seite löschen';

  @override
  String get confAsOnOtherDevice => 'Wie auf dem anderen Gerät';

  @override
  String get symNewLibraryTitle => 'Neue Bibliothek';

  @override
  String get symNewLibraryHint => 'Gib den Namen der Bibliothek ein';

  @override
  String get symRenameLibraryTitle => 'Bibliothek umbenennen';

  @override
  String get symNewNameHint => 'Neuer Name';

  @override
  String get symDeleteLibraryTitle => 'Bibliothek löschen';

  @override
  String symDeleteLibraryConfirm(String name) {
    return '„$name“ und alle enthaltenen Symbole löschen?';
  }

  @override
  String get symCancel => 'Abbrechen';

  @override
  String get symDelete => 'Löschen';

  @override
  String get symRenameSymbolTitle => 'Symbol umbenennen';

  @override
  String get symPanelTitle => 'Symbolbibliotheken';

  @override
  String get symNoLibraries => 'Keine Bibliotheken';

  @override
  String get symNew => 'Neu';

  @override
  String get symSelectLibrary => 'Bibliothek auswählen';

  @override
  String get symNoSymbolsHint =>
      'Keine Symbole\nWähle Elemente mit dem Lasso aus und drücke ✚';

  @override
  String get symLassoSaveHint =>
      'Elemente mit dem Lasso auswählen → ✚, um sie in der aktiven Bibliothek zu speichern';

  @override
  String get symRename => 'Umbenennen';

  @override
  String get symInsert => 'Einfügen';

  @override
  String get symOk => 'OK';

  @override
  String get rcbBannerTitle => 'Änderungen von einem anderen Gerät';

  @override
  String get rcbSeeDetails => 'Details ansehen';

  @override
  String get rcbDismiss => 'Ignorieren';

  @override
  String get rcbIncomingChanges => 'Eingehende Änderungen';

  @override
  String get rcbTapPageHint =>
      'Tippe auf eine Seite, um sie zu übernehmen und dorthin zu springen';

  @override
  String rcbNewImagesCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neue Bilder',
      one: '1 neues Bild',
    );
    return '$_temp0';
  }

  @override
  String get rcbKeepMine => 'Meine behalten';

  @override
  String get rcbApplyAll => 'Alle übernehmen';

  @override
  String get rcbBadgeNew => 'NEU';

  @override
  String get rcbBadgeModified => 'GEÄNDERT';

  @override
  String rcbPageTitle(int pageNumber) {
    return 'Seite $pageNumber';
  }

  @override
  String get rcbContentUpdated => 'Inhalt aktualisiert';

  @override
  String rcbSummaryModifiedPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten geändert',
      one: '$count Seite geändert',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryNewPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neue',
      one: '$count neue',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryImages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bilder',
      one: '$count Bild',
    );
    return '$_temp0';
  }

  @override
  String get rcbChangesDetected => 'Änderungen erkannt';

  @override
  String get nbUntitled => 'Ohne Titel';

  @override
  String get nbDefaultChapterTitle => 'Kapitel 1';

  @override
  String get nbOpeningNotebook => 'Notizbuch wird geöffnet…';

  @override
  String get nbDownloadingNotebook => 'Notizbuch wird heruntergeladen…';

  @override
  String get nbNotOnDeviceYet => 'Es ist noch nicht auf diesem Gerät.';

  @override
  String get nbNoLocalCopyOffline =>
      'Es gibt keine lokale Kopie dieses Notizbuchs, und du bist mit keinem Server verbunden, um es herunterzuladen.';

  @override
  String get nbServerDown =>
      'Der Server antwortet nicht, daher kann dieses Notizbuch gerade nicht heruntergeladen werden. Versuche es erneut, sobald er wieder erreichbar ist.';

  @override
  String nbHalfUploaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten dieses Notizbuchs sind noch nicht hochgeladen',
      one: 'Eine Seite dieses Notizbuchs ist noch nicht hochgeladen',
    );
    return '$_temp0. Öffne es auf dem Gerät, auf dem du es geschrieben hast, und warte, bis alles oben ist.';
  }

  @override
  String nbOpenFailed(String error) {
    return 'Öffnen nicht möglich: $error';
  }

  @override
  String get nbSortModifiedDesc => 'Geändert (neueste zuerst)';

  @override
  String get nbSortModifiedAsc => 'Geändert (älteste zuerst)';

  @override
  String get nbSortTitleAsc => 'Titel A→Z';

  @override
  String get nbSortTitleDesc => 'Titel Z→A';

  @override
  String get nbSortCreatedDesc => 'Erstellt (neueste zuerst)';

  @override
  String get nbSortCreatedAsc => 'Erstellt (älteste zuerst)';

  @override
  String get nbSortColorGroup => 'Einbandfarbe';

  @override
  String cvFormatTooNew(int fileVersion, int supportedVersion) {
    return 'Dieses Notizbuch verwendet ein neueres Format (v$fileVersion, unterstützt: v$supportedVersion). Aktualisiere AbelNotes, um es zu öffnen.';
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
  String get chromeLabelHighlighter => 'Textmarker';

  @override
  String get chromeLabelLaser => 'Laser';

  @override
  String get importSourceTitle => 'In die Bibliothek importieren';

  @override
  String get importSourceNotebook => '.abelnote-Notizbuch';

  @override
  String get importSourceObsidian => 'Obsidian-Vault';

  @override
  String get importSourceObsidianHint => 'Ordner mit Markdown-Dateien';

  @override
  String get importSourceNotion => 'Notion-Export';

  @override
  String get importSourceNotionHint => '.zip-Datei (Markdown und CSV)';

  @override
  String get importPhaseScanning => 'Quelle wird analysiert…';

  @override
  String importPhaseParsing(int current, int total) {
    return 'Datei $current von $total wird gelesen';
  }

  @override
  String importPhasePaginating(int current, int total) {
    return 'Kapitel $current von $total wird gesetzt';
  }

  @override
  String get importPhasePackaging => 'Notizbuch wird erstellt…';

  @override
  String get importCancel => 'Abbrechen';

  @override
  String get importCancelled => 'Import abgebrochen';

  @override
  String importReportTitle(int count) {
    return '$count Warnungen beim Import';
  }

  @override
  String get importReportCopy => 'Kopieren';

  @override
  String get importReportClose => 'Schließen';

  @override
  String get importSourceOneNote => 'OneNote-Datei';

  @override
  String get importSourceOneNoteHint =>
      '.one-Abschnitt oder .onetoc2-Notizbuch';

  @override
  String get importSourceSamsung => 'Samsung Notes-Datei';

  @override
  String get importSourceSamsungHint =>
      '.sdocx-Notiz (in Samsung Notes: Als Datei speichern)';

  @override
  String get importSourceSquid => 'Squid-Notes-Datei(en)';

  @override
  String get importSourceSquidHint =>
      '.squidnote-Notizen, mehrere auf einmal wählbar; notes.manifest dazunehmen, um die Ordner als Tags zu behalten';

  @override
  String get libImportInviteTitle => 'Notizen in einer anderen App?';

  @override
  String get libImportInviteBody =>
      'Hol sie hierher. Die Originale bleiben, wie sie sind.';

  @override
  String get libImportInviteLater => 'Nicht jetzt';

  @override
  String get setOpenSourceLicenses => 'Open-Source-Lizenzen';

  @override
  String get setOpenSourceLicensesSub =>
      'In der App enthaltene Komponenten von Dritten';

  @override
  String get csBackToContent => 'Zurück zum Inhalt';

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
  String get qlTrashDeletedNow => 'Gerade eben gelöscht';

  @override
  String qlTrashDeletedMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vor $count Minuten gelöscht',
      one: 'Vor $count Minute gelöscht',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vor $count Stunden gelöscht',
      one: 'Vor $count Stunde gelöscht',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vor $count Tagen gelöscht',
      one: 'Vor $count Tag gelöscht',
    );
    return '$_temp0';
  }

  @override
  String get qlAdvancedLocalOnly =>
      'Diese Wiederherstellungswerkzeuge gelten nur, wenn ein Server oder Google Drive verbunden ist.';

  @override
  String get qlNameRequired => 'Namen eingeben';

  @override
  String get qlDuplicate => 'Duplizieren';

  @override
  String qlDuplicateTitle(String title) {
    return '$title (Kopie)';
  }

  @override
  String get qlDuplicated => 'Notizbuch dupliziert';

  @override
  String get qlDuplicateNoLocalCopy =>
      'Dieses Notizbuch befindet sich nicht auf diesem Gerät. Öffne es einmal, um es herunterzuladen, und dupliziere es dann.';

  @override
  String get qlDeleteOrphanBody =>
      'Auf diesem Gerät ist keine Kopie dieses Notizbuchs mehr vorhanden, daher kann es nicht wiederhergestellt werden. Es wird aus der Bibliothek entfernt.';

  @override
  String get qlDeletedNoTrash =>
      'Entfernt. Auf diesem Gerät gab es keine Kopie, daher landete nichts im Papierkorb.';

  @override
  String get qlDeleteNeedsCopy =>
      'Dieses Notizbuch ist nicht auf diesem Gerät und konnte nicht heruntergeladen werden, um es im Papierkorb aufzubewahren. Es wurde nichts gelöscht: Versuche es erneut, wenn du online bist.';

  @override
  String get qlOpenCorrupt =>
      'Die Daten dieses Notizbuchs sind beschädigt und können nicht geöffnet werden.';

  @override
  String qlSearchNoResults(String query) {
    return 'Kein Notizbuch passt zu „$query“.';
  }

  @override
  String get qcMouseSelectHint =>
      'Die Maus wählt aus, solange ein Stift aktiv ist. Aktiviere das Zeichnen mit der Maus, um damit zu zeichnen.';

  @override
  String get qcMouseDrawEnable => 'Mit Maus zeichnen';

  @override
  String qiIssueRemoteImage(String arg) {
    return 'Entferntes Bild nicht heruntergeladen: $arg';
  }

  @override
  String qiIssueImageNotFound(String arg) {
    return 'Bild nicht gefunden: $arg';
  }

  @override
  String qiIssueImageUnreadable(String arg) {
    return 'Bild konnte nicht gelesen werden: $arg';
  }

  @override
  String qiIssueAttachmentUnsupported(String arg) {
    return 'Nicht unterstützter Anhang (nur Bilder): $arg';
  }

  @override
  String qiIssueAttachmentTooLarge(String arg) {
    return 'Anhang zu groß, übersprungen: $arg';
  }

  @override
  String qiIssueEmbedUnsupported(String arg) {
    return 'Eingebettete Datei nicht importiert (nur Bilder und Notizen): $arg';
  }

  @override
  String qiIssueNoteEmbedNotFound(String arg) {
    return 'Eingebettete Notiz nicht gefunden: $arg';
  }

  @override
  String qiIssueNoteEmbedSkipped(String arg) {
    return 'Eingebettete Notiz nicht aufgelöst (zirkulär oder zu tief verschachtelt): $arg';
  }

  @override
  String get qiIssueFileUnreadable => 'Datei konnte nicht gelesen werden';

  @override
  String qiIssueFileTooLarge(int count) {
    return 'Datei zu groß ($count MB), übersprungen';
  }

  @override
  String get qiIssueEncodingFallback =>
      'Text war kein gültiges UTF-8, als Latin-1 gelesen';

  @override
  String get qiIssueCsvUnreadable => 'Tabelle konnte nicht gelesen werden';

  @override
  String qiIssueZipEntryTooLarge(int count) {
    return 'Archiveintrag zu groß ($count MB), übersprungen';
  }

  @override
  String qiIssueZipTotalTooLarge(int count) {
    return 'Der Archivinhalt überschreitet $count MB, die übrigen Dateien wurden übersprungen';
  }

  @override
  String qiIssueHiddenFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Notizen in versteckten Ordnern wurden übersprungen',
      one: '1 Notiz in einem versteckten Ordner wurde übersprungen',
    );
    return '$_temp0';
  }

  @override
  String qiIssueTooManyChapters(int count) {
    return '$count Kapitel: Unterordner besser einzeln importieren';
  }

  @override
  String qiIssuePagesTruncated(int count) {
    return 'Notiz nach $count Seiten abgeschnitten';
  }

  @override
  String qiIssueOneNoteSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nicht unterstützte Elemente übersprungen',
      one: '1 nicht unterstütztes Element übersprungen',
    );
    return '$_temp0';
  }

  @override
  String get qiIssueSquidPageUnreadable =>
      'Eine Seite konnte nicht gelesen werden';

  @override
  String get qiIssueSquidPdfUnavailable =>
      'Das PDF konnte nicht geöffnet werden, seine Seiten bleiben auf leerem Papier';

  @override
  String get qiIssueSquidTemplateUnavailable =>
      'Die Vorlage konnte nicht gezeichnet werden, ihre Seiten bleiben auf leerem Papier';

  @override
  String qiIssueSquidSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nicht unterstützte Elemente (Formen) übersprungen',
      one: '1 nicht unterstütztes Element (Form) übersprungen',
    );
    return '$_temp0';
  }

  @override
  String get qiErrNoMarkdown =>
      'Keine Markdown-Dateien (.md) im gewählten Ordner';

  @override
  String get qiErrNoNotionContent =>
      'Die ZIP-Datei enthält keine .md- oder .csv-Dateien: Verwende einen Notion-Export „Markdown & CSV“';

  @override
  String get qiErrNothingImportable => 'Nichts Importierbares gefunden';

  @override
  String get qiErrZipUnreadable =>
      'Die ZIP-Datei ist beschädigt oder kein gültiges Archiv';

  @override
  String get qiErrNoOneNotePages =>
      'Keine importierbaren Seiten in dieser Datei';

  @override
  String get qiErrUnexpected => 'unerwarteter Fehler';

  @override
  String qiOneNoteSection(int n) {
    return 'Abschnitt $n';
  }

  @override
  String get qiOneNotePage => 'Seite';

  @override
  String get qiPdfNotPdf => 'Diese Datei ist kein gültiges PDF';

  @override
  String get qiPdfCorrupt =>
      'Dieses PDF ist beschädigt oder unvollständig und kann nicht gelesen werden';

  @override
  String get qiPdfEmpty => 'Dieses PDF enthält keine Seiten';

  @override
  String get qiPdfUnsupported =>
      'Dieses PDF verwendet einen nicht unterstützten Schutz oder eine nicht unterstützte Funktion';

  @override
  String get qiPdfPasswordCancelled =>
      'Import abgebrochen: kein Passwort eingegeben';

  @override
  String get qiPdfImportFailed => 'Das PDF konnte nicht importiert werden';

  @override
  String get qiPdfPasswordTitle => 'Passwortgeschütztes PDF';

  @override
  String get qiPdfPasswordBody =>
      'Gib das Passwort ein, um dieses PDF zu importieren.';

  @override
  String get qiPdfPasswordHint => 'Passwort';

  @override
  String get qiPdfPasswordWrong => 'Falsches Passwort, bitte erneut versuchen';

  @override
  String get qiPdfPasswordOpen => 'Öffnen';

  @override
  String qiPdfPageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Das PDF hat $count Seiten.',
      one: 'Das PDF hat 1 Seite.',
    );
    return '$_temp0';
  }

  @override
  String qiPdfStartOutOfRange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Das PDF hat $count Seiten. Der Start liegt außerhalb des Bereichs.',
      one: 'Das PDF hat 1 Seite. Der Start liegt außerhalb des Bereichs.',
    );
    return '$_temp0';
  }

  @override
  String get qsReauthBanner =>
      'Der Server akzeptiert deine Anmeldung nicht mehr. Deine Änderungen sind auf diesem Gerät sicher und werden nach erneuter Anmeldung synchronisiert.';

  @override
  String get qsDriveReauthBanner =>
      'Google Drive verlangt eine erneute Anmeldung. Deine Änderungen sind auf diesem Gerät sicher und werden synchronisiert, sobald du dich anmeldest.';

  @override
  String get qsBrowserStorageFull =>
      'Dieser Browser hat keinen Speicherplatz mehr: Deine letzten Änderungen könnten beim Neuladen der Seite verloren gehen. Exportiere deine Notizbücher oder gib Speicher frei.';

  @override
  String get qsReauthAction => 'Erneut anmelden';

  @override
  String qsDeletedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Notizbücher wurden auf einem anderen Gerät gelöscht. Deine Kopien bleiben nur hier.',
      one:
          '$count Notizbuch wurde auf einem anderen Gerät gelöscht. Deine Kopie bleibt nur hier.',
    );
    return '$_temp0';
  }

  @override
  String get qsDeletedElsewhereHint =>
      'Halte ein Notizbuch gedrückt und wähle \"Dieses Notizbuch wieder synchronisieren\", um es erneut hochzuladen.';

  @override
  String get qsRefreshTooltip => 'Vom Server aktualisieren';

  @override
  String get qsResumeSyncPending =>
      'Server nicht erreichbar. Dieses Notizbuch wird hochgeladen, sobald er wieder erreichbar ist.';

  @override
  String get qsResumeSyncUploaded =>
      'Hochgeladen. Dieses Notizbuch wird wieder synchronisiert.';

  @override
  String get qsNoServerConnected => 'Kein Server verbunden.';

  @override
  String get qsLoginWrongCredentials =>
      'Der Server hat Benutzername oder Passwort abgelehnt.';

  @override
  String get qsLoginNotAServer =>
      'Unter dieser Adresse wurde kein Nextcloud- oder WebDAV-Server gefunden. Prüfe die URL.';

  @override
  String get qsLoginUnreachable =>
      'Der Server ist nicht erreichbar. Prüfe die Adresse und deine Verbindung.';

  @override
  String get qsLoginThrottled =>
      'Zu viele Versuche. Der Server bittet dich, eine Weile zu warten.';

  @override
  String get qsLoginServerError =>
      'Der Server hat einen Fehler gemeldet. Versuche es später erneut.';

  @override
  String get quPenNoMonitor => 'Kein aktiver Monitor gefunden.';

  @override
  String get quPenNoDevice => 'Kein Stiftgerät gefunden.';

  @override
  String get quPenBadGeometry => 'Ungültige Desktop-Geometrie.';

  @override
  String quPenToolMissing(String tool) {
    return '$tool nicht gefunden.';
  }

  @override
  String quPenToolFailed(String tool) {
    return '$tool ist fehlgeschlagen.';
  }

  @override
  String get quDiffStrokes => 'Striche';

  @override
  String get quDiffImages => 'Bilder';

  @override
  String get quDiffShapes => 'Formen';

  @override
  String get quDiffTexts => 'Texte';

  @override
  String get quDefaultChapter => 'Kapitel 1';

  @override
  String qtNeedsOpenToUpload(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Notizbücher wurden auch anderswo geändert: $names',
      one: '„$names“ wurde auch anderswo geändert',
    );
    return '$_temp0';
  }

  @override
  String get qtNeedsOpenToUploadHint =>
      'Öffnen, um deine Änderungen zusammenzuführen und hochzuladen.';

  @override
  String get qtResumeSyncNeedsOpen =>
      'Dieses Notizbuch wird wieder synchronisiert. Öffne es, um Änderungen von einem anderen Gerät zusammenzuführen.';

  @override
  String libImportSuccessMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Notizbücher importiert',
      one: '$count Notizbuch importiert',
    );
    return '$_temp0';
  }

  @override
  String libImportBatchSummary(int imported, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: '$imported Notizbücher importiert',
      one: '1 Notizbuch importiert',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '$failed Dateien fehlgeschlagen',
      one: '1 Datei fehlgeschlagen',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get pgtTitlePages => 'Seiten';

  @override
  String pgtEyebrow(String notebook, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$notebook · $_temp0';
  }

  @override
  String get pgtSelect => 'Auswählen';

  @override
  String get pgtSelectPages => 'Seiten auswählen';

  @override
  String get pgtAll => 'Alle';

  @override
  String get pgtNone => 'Keine';

  @override
  String get pgtDone => 'Fertig';

  @override
  String get pgtNoChapter => 'Kein Kapitel';

  @override
  String get pgtCopy => 'Kopieren';

  @override
  String get pgtMove => 'Verschieben';

  @override
  String get pgtTagMoving => 'wird verschoben';

  @override
  String get pgtHintPlaceMove =>
      'Tippe auf eine Seite, um sie danach einzufügen, oder auf ihren linken Rand, um sie davor einzufügen. Es ändert sich nichts, bis du bestätigst.';

  @override
  String get pgtHintPlaceCopy =>
      'Tippe auf eine Seite, um die Seiten danach einzufügen, oder auf ihren linken Rand, um sie davor einzufügen.';

  @override
  String get pgtMoveHere => 'Hierher verschieben';

  @override
  String get pgtPasteHere => 'Hier einfügen';

  @override
  String get pgtMoveShort => 'Verschieben';

  @override
  String get pgtPasteShort => 'Einfügen';

  @override
  String pgtPasteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$_temp0 einfügen';
  }

  @override
  String pgtPasteCountShort(int count) {
    return '$count einfügen';
  }

  @override
  String get pgtThisNotebook => 'Dieses Notizbuch';

  @override
  String get pgtAnotherNotebook => 'Anderes Notizbuch …';

  @override
  String pgtMoveToNb(String notebook) {
    return 'Verschieben nach $notebook';
  }

  @override
  String pgtPasteIntoNb(String notebook) {
    return 'Einfügen in $notebook';
  }

  @override
  String get pgtPosStart => 'Am Anfang';

  @override
  String pgtPosAfter(int page) {
    return 'Nach Seite $page';
  }

  @override
  String get pgtPosEnd => 'Am Ende';

  @override
  String pgtPosChapterEnd(String chapter) {
    return 'Ende von $chapter';
  }

  @override
  String get pgtChapterMenuHead => 'Kapitel für die Seiten';

  @override
  String pgtTrayMoving(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten · werden verschoben',
      one: '1 Seite · wird verschoben',
    );
    return '$_temp0';
  }

  @override
  String pgtTrayCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten · kopiert',
      one: '1 Seite · kopiert',
    );
    return '$_temp0';
  }

  @override
  String get pgtSavedShort => 'Gespeichert';

  @override
  String get pgtSavedLong =>
      'Auf diesem Gerät gespeichert. Bleibt auch nach dem Schließen der App erhalten.';

  @override
  String pgtFrom(String notebook) {
    return 'aus $notebook';
  }

  @override
  String pgtFromChapter(String notebook, String chapter) {
    return 'aus $notebook › $chapter';
  }

  @override
  String pgtFromSeveral(String notebook) {
    return 'aus $notebook › mehrere Kapitel';
  }

  @override
  String pgtSourceDeleted(String notebook) {
    return '$notebook wurde gelöscht, diese Seiten sind jetzt eine Kopie';
  }

  @override
  String get pgtTrayOptions => 'Optionen der Seitenablage';

  @override
  String get pgtCancelMove => 'Verschieben abbrechen';

  @override
  String get pgtCancelMoveHint => 'Die Seiten wurden nie entfernt';

  @override
  String get pgtClearTray => 'Ablage leeren';

  @override
  String get pgtChooseWhere => 'Ziel in den Seiten wählen';

  @override
  String get pgtChooseWhereHint =>
      'Öffnet die Seiten dieses Notizbuchs mit bereiter Ablage';

  @override
  String pgtOpenSource(String notebook) {
    return '$notebook öffnen';
  }

  @override
  String get pgtOpenSourceHint => 'Woher diese Seiten stammen';

  @override
  String get pgtUndo => 'Rückgängig';

  @override
  String get pgtShow => 'Anzeigen';

  @override
  String pgtChooserTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$_temp0 verschieben nach …';
  }

  @override
  String get pgtRecent => 'Zuletzt';

  @override
  String get pgtChooserEmpty =>
      'Auf diesem Gerät gibt es keine anderen Notizbücher.';

  @override
  String get pgtBrowseLibrary => 'Bibliothek durchsuchen';

  @override
  String pgtNbPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$_temp0';
  }

  @override
  String pgtNbChapters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Kapitel',
      one: '1 Kapitel',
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
      other: '$count Seiten',
      one: '1 Seite',
    );
    return 'Wähle ein Notizbuch, in das $_temp0 verschoben werden. Tippe auf ein Cover oder nutze sein …-Menü.';
  }

  @override
  String pgtLibHintPaste(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return 'Wähle ein Notizbuch, in das $_temp0 eingefügt werden. Tippe auf ein Cover oder nutze sein …-Menü.';
  }

  @override
  String pgtBadgeMoving(int count) {
    return '$count werden verschoben';
  }

  @override
  String pgtCardMoveHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$_temp0 hierher verschieben';
  }

  @override
  String pgtCardPasteHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$_temp0 hier einfügen';
  }

  @override
  String get pgtWhereStart => 'am Anfang';

  @override
  String pgtWhereAfter(int page) {
    return 'nach Seite $page';
  }

  @override
  String get pgtWhereEnd => 'am Ende';

  @override
  String pgtWhereChapterEnd(String chapter) {
    return 'am Ende von $chapter';
  }

  @override
  String pgtToastCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten kopiert. Öffne ein Notizbuch zum Einfügen.',
      one: '1 Seite kopiert. Öffne ein Notizbuch zum Einfügen.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastCopiedSkipped(int count, int skipped) {
    return '$count Seiten kopiert; $skipped noch nicht geladene wurden übersprungen.';
  }

  @override
  String pgtToastMoveReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Seiten bereit zum Verschieben. Es ändert sich nichts, bis du bestätigst.',
      one:
          '1 Seite bereit zum Verschieben. Es ändert sich nichts, bis du bestätigst.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoveReadySkipped(int count, int skipped) {
    return '$count Seiten bereit zum Verschieben; $skipped noch nicht geladene wurden übersprungen. Es ändert sich nichts, bis du bestätigst.';
  }

  @override
  String pgtToastMoveCancelled(int count, String notebook) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Verschieben abgebrochen. $count Seiten bleiben in $notebook.',
      one: 'Verschieben abgebrochen. 1 Seite bleibt in $notebook.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastTrayCleared => 'Ablage geleert';

  @override
  String pgtToastPasted(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten in $notebook eingefügt, $where',
      one: '1 Seite in $notebook eingefügt, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoved(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten nach $notebook verschoben, $where',
      one: '1 Seite nach $notebook verschoben, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastDuplicated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten dupliziert',
      one: '1 Seite dupliziert',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndone => 'Rückgängig gemacht';

  @override
  String pgtToastTooMany(int max) {
    return 'Die Ablage fasst höchstens $max Seiten. Wähle weniger aus.';
  }

  @override
  String get pgtToastNothing =>
      'Diese Seiten sind noch nicht bereit (werden noch geladen). Versuche es gleich noch einmal.';

  @override
  String get pgtToastTrayNotSaved =>
      'Die Ablage konnte nicht auf diesem Gerät gespeichert werden. Sie geht beim Schließen der App verloren.';

  @override
  String get pgtToastPagesGone =>
      'Diese Seiten sind nicht mehr in diesem Notizbuch.';

  @override
  String get pgtToastTrayDamaged =>
      'Die gespeicherte Ablage ist unvollständig, es wurde nichts eingefügt.';

  @override
  String get pgtToastDestFailed =>
      'Die eingefügten Seiten konnten nicht gespeichert werden. Es wurde nichts geändert.';

  @override
  String get pgtToastDestUnavailable =>
      'Dieses Notizbuch kann gerade nicht bearbeitet werden. Es wurde nichts geändert.';

  @override
  String pgtToastSourceFailed(String notebook) {
    return 'Die Seiten wurden hinzugefügt, konnten aber nicht aus $notebook entfernt werden. Sie sind jetzt in beiden Notizbüchern; die Ablage ist nun eine Kopie.';
  }

  @override
  String pgtToastMoveResumed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Das unterbrochene Verschieben von $count Seiten wurde abgeschlossen.',
      one: 'Das unterbrochene Verschieben von 1 Seite wurde abgeschlossen.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndoFailed =>
      'Rückgängig machen nicht möglich. Prüfe beide Notizbücher.';

  @override
  String get csTapUndone => 'Rückgängig gemacht';

  @override
  String get csTapRedone => 'Wiederhergestellt';

  @override
  String get setSectionModules => 'Module';

  @override
  String get setModulesIntro =>
      'Optionale Funktionen. Eine abgeschaltete Funktion belegt keinen Speicher, und Seiten, die sie genutzt haben, bleiben unverändert.';

  @override
  String get modStatusReady => 'Bereit';

  @override
  String get modStatusLoading => 'Wird geladen…';

  @override
  String get modStatusUnavailable => 'Modell nicht installiert';

  @override
  String get modStatusDisabled => 'Aus';

  @override
  String modMeta(String version, String license) {
    return 'Version $version · Lizenz $license';
  }

  @override
  String modAssetLicense(String license) {
    return 'Modell: $license';
  }

  @override
  String get modBeta => 'Beta';

  @override
  String get modBetaHint => 'Kostenlos während der Testphase';

  @override
  String get modOnDevice =>
      'Ein kleines Modell, das auf deinem Gerät läuft. Es wird nichts gesendet.';

  @override
  String get modCircuitsName => 'Schaltungserkennung';

  @override
  String get modCircuitsDesc =>
      'Erkennt die ausgewählte handgezeichnete Schaltung und zeichnet sie mit sauberen Symbolen und Leitungen neu. Prüfe das Ergebnis: Einzelne Bauteile können falsch sein.';

  @override
  String get modMathInkName => 'Formelerkennung';

  @override
  String get modMathInkDesc =>
      'Erkennt die ausgewählte handgeschriebene Formel und wandelt sie in bearbeitbares LaTeX um. Prüfe das Ergebnis: Einzelne Symbole können falsch sein.';

  @override
  String get modTextInkName => 'Handschrift in Text';

  @override
  String get modTextInkDesc =>
      'Wandelt die ausgewählte Handschrift in getippten Text um und enthaltene Formeln in LaTeX. Nur lateinisches Alphabet. Prüfe das Ergebnis: Einzelne Wörter können falsch sein.';

  @override
  String get csRecognizeMathFailed => 'Keine Formel erkannt';

  @override
  String get mathEditTitle => 'Formel bearbeiten';

  @override
  String get mathCopyLatex => 'LaTeX kopieren';

  @override
  String get mathLatexCopied => 'LaTeX kopiert';

  @override
  String get mathEditHint => 'LaTeX-Code';

  @override
  String get mathEditInvalid => 'Ungültige Formel';

  @override
  String get csRecognizeCircuit => 'Schaltung erkennen';

  @override
  String get csRecognizeCircuitFailed => 'Keine Schaltung erkannt';

  @override
  String get csRecognizeBusy => 'Erkennung…';

  @override
  String get csRecognizeModelMissing => 'Erkennungsmodell nicht geladen';

  @override
  String get csRecognizeNoInk => 'Keine Striche in der Auswahl';

  @override
  String get csRecognizeError => 'Erkennung fehlgeschlagen';

  @override
  String get csRecognizeImageMissing => 'Bild noch nicht geladen';

  @override
  String get csRecognize => 'Erkennen';

  @override
  String get csRecognizedAsFormula => 'Als Formel erkannt';

  @override
  String get csRecognizedAsText => 'Als Text erkannt';

  @override
  String get csRecognizedAsCircuit => 'Als Schaltung erkannt';

  @override
  String get csRecognizeChange => 'Ändern';

  @override
  String get csRecognizeAs => 'Erkennen als';

  @override
  String get csRecognizeAsFormula => 'Formel';

  @override
  String get csRecognizeAsCircuit => 'Schaltung';

  @override
  String get csRecognizeAsText => 'Text';

  @override
  String get csRecognizeDrawing =>
      'Sieht nach einer Zeichnung aus: nichts zu erkennen';

  @override
  String csRecognizeModuleOff(String module) {
    return '$module ist aus: in Einstellungen > Module einschalten';
  }

  @override
  String get imgConvertToInk => 'In Striche umwandeln';

  @override
  String get csPhotoInkBusy => 'Handschrift wird gelesen…';

  @override
  String get csPhotoInkFailed => 'Keine Handschrift im Bild gefunden';

  @override
  String shareImportTitle(String name) {
    return '$name importieren';
  }

  @override
  String shareImportTitleMany(int count) {
    return '$count Dateien importieren';
  }

  @override
  String get shareImportNewNotebookHint => 'Jede PDF-Seite wird zu einer Seite';

  @override
  String get shareImportAddTo => 'Zu einem Notizbuch hinzufügen';

  @override
  String get shareImportDefaultTitle => 'Importiert';

  @override
  String shareImportWhere(String notebook) {
    return 'Wohin in „$notebook“?';
  }

  @override
  String shareImportEndOf(String chapter) {
    return 'Am Ende von „$chapter“';
  }

  @override
  String get shareImportNewChapterHint => 'Nach dem letzten Kapitel';

  @override
  String get shareImportAtEnd => 'Am Ende des Notizbuchs';

  @override
  String get csOpenBeside => 'Daneben öffnen';

  @override
  String get csOpenBesideSub =>
      'Ein anderes Notizbuch lesen, während du schreibst';

  @override
  String get csCloseBeside => 'Notizbuch daneben schließen';

  @override
  String get refPickTitle => 'Notizbuch, das daneben geöffnet wird';

  @override
  String get refNoOthers => 'Es gibt keine anderen Notizbücher.';

  @override
  String get refLoadFailed =>
      'Dieses Notizbuch konnte nicht geöffnet werden. Wenn es nicht auf diesem Gerät ist, musst du online sein.';

  @override
  String get refZoomIn => 'Vergrößern';

  @override
  String get refZoomOut => 'Verkleinern';

  @override
  String get refSwapSides => 'Seiten tauschen';

  @override
  String get winMirrorBanner =>
      'Nur lesen: Dieses Notizbuch ist auch im anderen Fenster geöffnet. Es aktualisiert sich von selbst.';

  @override
  String get winOpenElsewhere =>
      'Dieses Notizbuch ist in einem anderen Fenster geöffnet. Schließe es dort und versuche es erneut.';

  @override
  String get winOpenNewWindow => 'In neuem Fenster öffnen';

  @override
  String get winOpenNewWindowSub =>
      'Eine Seite auf einem anderen Bildschirm lesen, während du hier schreibst';

  @override
  String get libDropHint => 'Zum Importieren loslassen';

  @override
  String get libDropUnsupported =>
      'Diese Dateien können nicht importiert werden. Versuche PDFs, Bilder, Notizbücher, OneNote, Notion oder einen Obsidian-Ordner.';

  @override
  String get csDropHint => 'Zum Einfügen hier loslassen';

  @override
  String get csDropUnsupported =>
      'Hier können nur Bilder und PDFs eingefügt werden.';

  @override
  String get donScreenTitle => 'Beispiele zum Spenden';

  @override
  String get donScreenIntro =>
      'Tippe auf ein Beispiel, um es zu korrigieren oder zu verwerfen, wenn es nicht zu dem passt, was du geschrieben hast. Nichts verlässt diesen Browser, bevor du Senden drückst: Die AbelNotes-Apps senden nie Handschrift, nur diese Seite.';

  @override
  String get donPrivacy => 'Datenschutzerklärung';

  @override
  String get donSentHeader => 'Deine Spenden';

  @override
  String donAcceptedTotal(int count) {
    return 'Angenommene Beispiele: $count';
  }

  @override
  String get donKeepCode =>
      'Bewahre deine Belegcodes auf: Ohne sie kann eine Spende weder gefunden, geprüft noch gelöscht werden.';

  @override
  String donConsentGiven(String date) {
    return 'Einwilligung erteilt am $date.';
  }

  @override
  String donConsentGivenRepublish(String date) {
    return 'Einwilligung erteilt am $date, auch zur Veröffentlichung in einem Datensatz.';
  }

  @override
  String get donWithdraw => 'Widerrufen';

  @override
  String donWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Einwilligung widerrufen und $count Spenden gelöscht.',
      one: 'Einwilligung widerrufen und 1 Spende gelöscht.',
      zero: 'Einwilligung widerrufen.',
    );
    return '$_temp0';
  }

  @override
  String donWithdrawFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Einwilligung widerrufen, aber $count Spenden konnten noch nicht gelöscht werden. Versuch es noch einmal mit ihren Knöpfen Löschen.',
      one:
          'Einwilligung widerrufen, aber 1 Spende konnte noch nicht gelöscht werden. Versuch es noch einmal mit ihrem Knopf Löschen.',
    );
    return '$_temp0';
  }

  @override
  String get donWithdrawTitle => 'Einwilligung widerrufen?';

  @override
  String get donWithdrawBody =>
      'Jede hier aufgeführte Spende wird aus dem Speicher und aus künftigen Trainings gelöscht. Ein bereits damit trainiertes Modell bleibt, wie es ist. Vor dem nächsten Senden wirst du erneut gefragt.';

  @override
  String donQueueSummary(int toReview, int reviewed) {
    return 'Zu prüfen: $toReview · Geprüft: $reviewed';
  }

  @override
  String donSendCount(int count) {
    return 'Senden ($count)';
  }

  @override
  String donSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Beispiele gesendet',
      one: '1 Beispiel gesendet',
    );
    return '$_temp0';
  }

  @override
  String get donDeleteTitle => 'Diese Spende löschen?';

  @override
  String get donDeleteBody =>
      'Ihre Beispiele werden aus dem Archiv und aus künftigen Trainings entfernt. Ein bereits damit trainiertes Modell bleibt, wie es ist.';

  @override
  String get donDelete => 'Löschen';

  @override
  String get donDeleted => 'Spende gelöscht';

  @override
  String donParts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bauteile',
      one: '1 Bauteil',
    );
    return '$_temp0';
  }

  @override
  String get donReviewed => 'Geprüft';

  @override
  String get donToReviewShort => 'Zu prüfen';

  @override
  String donStatusAccepted(int count) {
    return '$count angenommen';
  }

  @override
  String get donStatusRejected => 'nicht angenommen';

  @override
  String get donStatusInReview => 'in Prüfung';

  @override
  String donSamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Beispiele',
      one: '1 Beispiel',
    );
    return '$_temp0';
  }

  @override
  String get donCopyCode => 'Code kopieren';

  @override
  String get donCodeCopied => 'Code kopiert';

  @override
  String get donErrOffline =>
      'Server nicht erreichbar. Versuche es später erneut.';

  @override
  String get donErrBusy =>
      'Gerade zu viele Sendungen. Versuche es in einer Minute erneut.';

  @override
  String get donErrFull =>
      'Das heutige Limit ist erreicht. Versuche es morgen erneut.';

  @override
  String get donErrRefused => 'Der Server hat die Beispiele abgelehnt.';

  @override
  String get donErrNotFound => 'Spende nicht gefunden.';

  @override
  String get donErrServer => 'Serverfehler. Versuche es später erneut.';

  @override
  String get donConsentTitle => 'Vor dem Senden';

  @override
  String get donConsentWhat =>
      'Was gesendet wird: die Stiftstriche jedes Beispiels (Positionen, relative Zeiten und Druck) und was es zeigt (die Bauteile der Schaltung oder die Formel). Kein Konto, kein Name, keine Gerätekennung und nichts aus deinen Notizen.';

  @override
  String get donConsentWhy =>
      'AbelNotes nutzt sie, um die Erkennung auf dem Gerät zu trainieren und zu testen, damit sie Handschrift wie deine lernt. Sie werden nur veröffentlicht, wenn du das letzte Kästchen ankreuzt. Schreib keine Unterschriften, Namen oder anderes, das dich oder andere Personen erkennbar macht.';

  @override
  String get donConsentReceipt =>
      'Jedes Senden ergibt einen Belegcode, der in diesem Browser gespeichert wird: Damit kannst du die Spende jederzeit löschen. Ein Widerruf hier löscht alle aufgeführten Spenden.';

  @override
  String get donConsentController =>
      'Wer für diese Daten verantwortlich ist, wie lange sie aufbewahrt werden und welche Rechte du hast: siehe Datenschutzerklärung.';

  @override
  String get donConsentTrain =>
      'Ich bin einverstanden, dass AbelNotes diese Beispiele zum Training seiner Erkennungsmodelle nutzt.';

  @override
  String get donConsentAge =>
      'Ich bin mindestens 16 und alt genug, um dort einzuwilligen, wo ich lebe (18 in Indien).';

  @override
  String get donConsentRepublish =>
      'AbelNotes darf sie auch in einem Datensatz veröffentlichen (optional).';

  @override
  String get donConsentRepublishNote =>
      'Ist ein Datensatz einmal veröffentlicht, lassen sich Kopien, die andere gemacht haben, nicht zurückholen: Ein Widerruf stoppt nur künftige Veröffentlichungen.';

  @override
  String get donReviewTitle => 'Beispiel prüfen';

  @override
  String get donReset => 'Zurücksetzen';

  @override
  String get donNoParts =>
      'Keine Bauteile mehr. Verwirf das Beispiel, oder füge ein Bauteil hinzu, indem du einen Rahmen ziehst.';

  @override
  String get donReviewHint =>
      'Tippe auf ein Bauteil, um es zu korrigieren oder zu entfernen. Ziehe einen Rahmen um ein fehlendes Bauteil, um es hinzuzufügen. Zum Vergrößern zwei Finger spreizen oder scrollen.';

  @override
  String get donDiscard => 'Verwerfen';

  @override
  String get donMarkReviewed => 'Stimmt so';

  @override
  String get donPickSymbol => 'Welches Bauteil ist das?';

  @override
  String get donRemovePart => 'Dieses Bauteil entfernen';

  @override
  String get donFitView => 'Ganz anzeigen';

  @override
  String get symResistor => 'Widerstand';

  @override
  String get symCapacitor => 'Kondensator';

  @override
  String get symCapacitorPolarized => 'Gepolter Kondensator';

  @override
  String get symInductor => 'Spule';

  @override
  String get symDiode => 'Diode';

  @override
  String get symVoltageDc => 'Gleichspannungsquelle';

  @override
  String get symVoltageAc => 'Wechselspannungsquelle';

  @override
  String get symBattery => 'Batterie';

  @override
  String get symCurrentSource => 'Stromquelle';

  @override
  String get symBjt => 'Bipolartransistor';

  @override
  String get symFet => 'Feldeffekttransistor';

  @override
  String get symOpamp => 'Operationsverstärker';

  @override
  String get symIc => 'Integrierte Schaltung';

  @override
  String get symTransformer => 'Transformator';

  @override
  String get symSwitch => 'Schalter';

  @override
  String get symGnd => 'Masse';

  @override
  String get symVss => 'Versorgung (VCC/VSS)';

  @override
  String get symJunction => 'Knoten';

  @override
  String get symCrossover => 'Kreuzung ohne Verbindung';

  @override
  String get symTerminal => 'Anschluss';

  @override
  String get symArrow => 'Pfeil';

  @override
  String get symText => 'Text';

  @override
  String get donEmptyGuided =>
      'Noch keine Beispiele. Schreib ein paar Formeln oder Symbole, dann erscheinen sie hier.';

  @override
  String get donFormulaHintGuided =>
      'Du hast diese Formel nach Vorlage geschrieben. Wenn du etwas anderes geschrieben hast, korrigiere das LaTeX oder verwirf das Beispiel.';

  @override
  String get donLatexLabel => 'LaTeX';

  @override
  String get donLatexEmpty => 'Kein LaTeX';

  @override
  String get donLatexTooLong => 'Zu lang: höchstens 1000 Zeichen';

  @override
  String get donLatexNotAscii =>
      'Nur einfache Zeichen: Verwende LaTeX-Befehle statt Umlauten oder Sonderzeichen';

  @override
  String get donLatexInvalid =>
      'Kein gültiges LaTeX: Prüfe die geschweiften Klammern und Befehle';

  @override
  String get donGuidedTitle => 'Schreib für AbelNotes';

  @override
  String get donGuidedIntro =>
      'Schreib, was du siehst, so wie in deinen Notizen, damit die Erkennung von AbelNotes Handschrift wie deine lernt. Die AbelNotes-Apps senden deine Handschrift nie: Spenden kommen nur von dieser Seite. Die Beispiele bleiben in diesem Browser, bis du sie prüfst und Senden drückst.';

  @override
  String get donGuidedFormulas => 'Formeln';

  @override
  String get donGuidedCircuits => 'Schaltzeichen';

  @override
  String get donGuidedWriteFormula => 'Schreib diese Formel';

  @override
  String get donGuidedDrawSymbol =>
      'Zeichne nur das Symbol, mit kurzen Anschlüssen';

  @override
  String get donGuidedWriteText => 'Schreib diese Beschriftung';

  @override
  String get donGuidedPadHint => 'Schreib hier mit Stift, Finger oder Maus';

  @override
  String get donGuidedUndo => 'Strich rückgängig';

  @override
  String get donGuidedClear => 'Löschen';

  @override
  String get donGuidedSkip => 'Überspringen';

  @override
  String get donGuidedNext => 'Weiter';

  @override
  String donGuidedReview(int count) {
    return 'Prüfen und senden ($count)';
  }

  @override
  String get donGuidedFull =>
      'Die Warteschlange ist voll: Sende oder verwirf zuerst ein paar Beispiele.';

  @override
  String get donGuidedTabTitle => 'Mitmachen · AbelNotes';

  @override
  String get srchSection => 'In deinen Notizen';

  @override
  String get srchLikely => 'Vielleicht hier, schwer lesbar';

  @override
  String srchHitsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Treffer in deinen Notizen',
      one: '$count Treffer in deinen Notizen',
    );
    return '$_temp0';
  }

  @override
  String srchPageN(int page) {
    return 'Seite $page';
  }

  @override
  String srchShowMore(int count) {
    return '$count weitere anzeigen';
  }

  @override
  String get srchIndexing => 'Notizen werden indexiert …';

  @override
  String srchNoMatch(String query) {
    return 'Keine Notiz enthält „$query“.';
  }

  @override
  String get findHint => 'Im Notizbuch suchen…';

  @override
  String get findInNotebook => 'Im Notizbuch suchen';

  @override
  String get findShort => 'Suchen';

  @override
  String get findInNotebookSub => 'Text, Formeln und PDFs';

  @override
  String findCount(int current, int total) {
    return '$current von $total';
  }

  @override
  String get findNone => 'Keine Treffer';

  @override
  String get findPrevious => 'Vorheriger Treffer (Umschalt+Eingabe)';

  @override
  String get findNext => 'Nächster Treffer (Eingabe)';

  @override
  String get findClose => 'Schließen (Esc)';

  @override
  String get scanNotes => 'Notizen scannen';

  @override
  String get scanNotesSub => 'Kamera oder Bild, Papier oder Tafel';

  @override
  String get scanSearching => 'Suche das Blatt';

  @override
  String get scanHoldStill => 'Ruhig halten';

  @override
  String get scanTooDark => 'Zu dunkel: Licht einschalten';

  @override
  String get scanGlare => 'Spiegelung: Telefon etwas neigen';

  @override
  String get scanReady => 'Blatt gefunden';

  @override
  String get scanReadyTap => 'Blatt gefunden: zum Aufnehmen tippen';

  @override
  String get scanBoardFills => 'Die Tafel füllt das Bild: zum Aufnehmen tippen';

  @override
  String get scanPaper => 'Papier';

  @override
  String get scanBoard => 'Tafel';

  @override
  String get scanAuto => 'Automatisch aufnehmen';

  @override
  String get scanAutoShort => 'Auto';

  @override
  String get scanAutoOn => 'an';

  @override
  String get scanAutoOff => 'aus';

  @override
  String get scanTorch => 'Licht';

  @override
  String get scanPickPicture => 'Bild auswählen';

  @override
  String get scanCapture => 'Aufnehmen';

  @override
  String get scanClose => 'Schließen';

  @override
  String get scanCameraDenied =>
      'Kamerazugriff verweigert. Du kannst ihn in den Einstellungen erlauben oder ein Bild auswählen.';

  @override
  String get scanCameraMissing =>
      'Keine Kamera verfügbar. Du kannst ein Bild auswählen.';

  @override
  String get scanEdges => 'Ränder';

  @override
  String get scanResult => 'Ergebnis';

  @override
  String get scanDragCorners => 'Ziehe die Ecken auf die Ränder des Blatts';

  @override
  String get scanNoSheet =>
      'Kein Blatt gefunden: Ziehe die Ecken auf seine Ränder';

  @override
  String get scanWholePicture => 'Ganzes Bild';

  @override
  String get scanFindSheet => 'Blatt finden';

  @override
  String get scanRotate => 'Drehen';

  @override
  String get scanLookScan => 'Scan';

  @override
  String get scanLookOriginal => 'Original';

  @override
  String get scanInsert => 'Bild einfügen';

  @override
  String get scanAsInk => 'In Striche umwandeln';

  @override
  String get scanRetake => 'Neu aufnehmen';

  @override
  String get scanNext => 'Weiter';

  @override
  String get scanWorking => 'Blatt wird begradigt…';

  @override
  String get scanReadFailed => 'Das Bild konnte nicht gelesen werden';

  @override
  String get qcHandHint =>
      'Im Hand-Modus bewegen Finger die Seite. Tippe auf den Stift, um mit dem Finger zu schreiben.';

  @override
  String get qcHandHintAction => 'Stift nehmen';

  @override
  String libDefaultNotebookTitle(int n) {
    return 'Notizbuch $n';
  }

  @override
  String get chromeFingerMovesTooltip => 'Der Finger bewegt die Seite';

  @override
  String get chromeFingerWritesTooltip => 'Der Finger schreibt';

  @override
  String get onbSubtitle => 'Formeln werden LaTeX, Schaltungen Schaltpläne.';

  @override
  String get onbStartWriting => 'Losschreiben';

  @override
  String get onbHaveCloud => 'Schon Notizen in der Cloud?';

  @override
  String get onbNextcloudPill => 'Nextcloud';

  @override
  String get libStarterNotebookTitle => 'Mein Notizbuch';

  @override
  String get backupNudgeTitle =>
      'Sichere deine Notizen: verbinde Drive oder Nextcloud';

  @override
  String get supportTitle => 'AbelNotes unterstützen';

  @override
  String get supportNudge => 'Gefällt dir AbelNotes?';

  @override
  String get supportNotNow => 'Nicht jetzt';

  @override
  String get supportNudgeHint => 'Ab 3 \$ im Monat oder einmalig';

  @override
  String get supportUsesTitle => 'Was dein Beitrag abdeckt';

  @override
  String get supportUseApple =>
      'Die jährliche Apple-Entwicklergebühr, um AbelNotes aufs iPad zu bringen';

  @override
  String get supportUseServers => 'Die Website, die Web-App und ihre Server';

  @override
  String get supportUseTime => 'Zeit für neue Funktionen und Fehlerbehebungen';

  @override
  String get supportNudgeOpen => 'Auf GitHub unterstützen';

  @override
  String get supportFactOpen => 'Open Source';

  @override
  String get supportFactYours => 'Deine Daten bleiben deine';

  @override
  String get supportFactNoAds => 'Keine Werbung';

  @override
  String get supportNudgeBody =>
      'Kostenlos, und das bleibt so. Ein unabhängiges Projekt, in der Freizeit entwickelt: ein kleiner Beitrag hält es am Laufen und hilft, es aufs iPad zu bringen.';

  @override
  String get supportAboutBody =>
      'Kostenlos, und das bleibt so. Ein unabhängiges Projekt, in der Freizeit entwickelt: ein kleiner Beitrag hält es am Laufen.';

  @override
  String get supportThanks => 'Danke, dass du AbelNotes unterstützt!';

  @override
  String get setRateOnPlay => 'Auf Google Play bewerten';

  @override
  String get setRateOnPlaySub =>
      'Eine Bewertung hilft anderen, AbelNotes zu finden.';

  @override
  String get setRateOnPlayAction => 'Bewerten';

  @override
  String get setAboutOfflineFoss =>
      'Funktioniert offline; die Synchronisierung mit Nextcloud oder WebDAV ist optional.';

  @override
  String get backupNudgeTitleFoss =>
      'Sichere deine Notizen: verbinde Nextcloud oder WebDAV';

  @override
  String get qlAdvancedLocalOnlyFoss =>
      'Diese Wiederherstellungswerkzeuge gelten nur, wenn ein Server verbunden ist.';

  @override
  String get qcStylusSwitched => 'Der Finger verschiebt jetzt die Seite';

  @override
  String get qcStylusOnlyHint =>
      'Der Finger verschiebt die Seite, nur der Stift schreibt';

  @override
  String get qcStylusKeepFinger => 'Mit Finger zeichnen';

  @override
  String get qcRecognizeHint =>
      'Kreise eine Formel oder Schaltung mit dem Lasso ein und tippe dann auf Erkennen.';

  @override
  String get csRecognizeNothingFound => 'In der Auswahl wurde nichts erkannt.';

  @override
  String get syncLocalOnlyExplain =>
      'Nur auf diesem Gerät gespeichert. Verbinde in den Einstellungen eine Cloud, um es zu synchronisieren.';

  @override
  String get syncKeptLocalExplain =>
      'Nur auf diesem Gerät behalten: Die Synchronisierung ist für dieses Notizbuch aus.';

  @override
  String get libNewNotebookSub => 'Seiten, wie ein Notizbuch aus Papier';

  @override
  String get libNewSketchSub => 'Eine endlose Fläche';

  @override
  String get e2eTitle => 'Ende-zu-Ende-Verschlüsselung';

  @override
  String get e2eOffDesc =>
      'Aus. Wer deinen Server betreibt, kann deine Notizen lesen.';

  @override
  String get e2eOnDesc =>
      'An. Notizen werden vor dem Hochladen auf deinen Geräten verschlüsselt: nur Geräte mit deiner Passphrase können sie lesen.';

  @override
  String get e2eCheckingDesc => 'Server wird geprüft…';

  @override
  String get e2eLockedDesc =>
      'Diese Bibliothek ist verschlüsselt. Entsperre sie auf diesem Gerät, um zu synchronisieren.';

  @override
  String e2eMigratingDesc(int done, int total) {
    return 'Bibliothek wird verschlüsselt: $done von $total Dateien';
  }

  @override
  String e2eDisablingDesc(int done, int total) {
    return 'Verschlüsselung wird entfernt: $done von $total Dateien';
  }

  @override
  String get e2ePendingDesc => 'Bibliothek wird verschlüsselt…';

  @override
  String get e2ePassHint =>
      'Du kannst weiterschreiben. Wenn du die App schließt, macht sie beim nächsten Öffnen dort weiter. Die Synchronisierung läuft danach wieder.';

  @override
  String get e2ePassWaiting =>
      'Pausiert: Einige Dateien konnten noch nicht kopiert werden. Es wird automatisch erneut versucht, nichts geht verloren.';

  @override
  String get e2eMissingDesc =>
      'Diese Bibliothek war verschlüsselt, aber die Schlüsseldatei ist nicht mehr auf dem Server. Die Synchronisierung ist pausiert, damit nichts lesbar hochgeladen wird.';

  @override
  String get e2eMissingGo => 'Ohne Verschlüsselung synchronisieren';

  @override
  String get e2eMissingBody =>
      'Nur fortfahren, wenn du die Verschlüsselung selbst ausgeschaltet oder die Bibliothek auf dem Server selbst gelöscht hast. Deine Notizen werden so hochgeladen, dass der Server sie lesen kann.';

  @override
  String get e2eShareNote =>
      'Die Verschlüsselung ist aktiv, aber dieses PDF bleibt auf deinem Server lesbar, bis du den Link widerrufst.';

  @override
  String get e2eTrashTitle =>
      'Die Bibliothek ist verschlüsselt. Ein Schritt bleibt dir.';

  @override
  String get e2eTrashBody =>
      'Die alten lesbaren Kopien können noch im Papierkorb des Servers liegen (Nextcloud behält ihn standardmäßig 30 Tage). Öffne zuerst ein paar Notizbücher auf einem anderen Gerät und leere dann den Papierkorb auf dem Server: Das lässt sich nicht rückgängig machen.';

  @override
  String get e2eTrashDone => 'Erledigt, ausblenden';

  @override
  String get e2eTurnOn => 'Einschalten';

  @override
  String get e2eUnlock => 'Entsperren';

  @override
  String get e2eChangePassphrase => 'Passphrase ändern';

  @override
  String get e2eNewRecovery => 'Neuer Wiederherstellungsschlüssel';

  @override
  String get e2eTurnOff => 'Ausschalten';

  @override
  String get e2eForget => 'Auf diesem Gerät vergessen';

  @override
  String get e2eIntroTitle => 'Bibliothek verschlüsseln?';

  @override
  String get e2eIntroBody =>
      'Notizbücher, Bilder, PDFs und Ordnernamen werden auf deinen Geräten verschlüsselt. Der Server speichert nur Dateien, die er nicht lesen kann.\n\nAktualisiere zuerst AbelNotes auf allen Geräten: ältere Versionen können eine verschlüsselte Bibliothek nicht öffnen.\n\nWenn du Passphrase und Wiederherstellungsschlüssel verlierst, kann niemand deine Notizen vom Server zurückholen.\n\nWährenddessen liegen beide Kopien auf dem Server: Er braucht noch einmal etwa so viel freien Platz wie die ganze Bibliothek.';

  @override
  String get e2eContinue => 'Weiter';

  @override
  String get e2ePassphraseTitle => 'Passphrase wählen';

  @override
  String get e2ePassphraseHint =>
      'Mindestens 10 Zeichen. Ein paar unzusammenhängende Wörter funktionieren gut.';

  @override
  String get e2ePassphrase => 'Passphrase';

  @override
  String get e2ePassphraseRepeat => 'Passphrase wiederholen';

  @override
  String get e2ePassphraseShort => 'Mindestens 10 Zeichen.';

  @override
  String get e2ePassphraseMismatch =>
      'Die beiden Passphrasen sind verschieden.';

  @override
  String get e2eRecoveryTitle => 'Dein Wiederherstellungsschlüssel';

  @override
  String get e2eRecoveryBody =>
      'Bewahre ihn sicher auf, nicht auf diesem Gerät. Er öffnet deine Bibliothek, wenn du die Passphrase vergisst. Er wird nur jetzt angezeigt.';

  @override
  String get e2eCopy => 'Kopieren';

  @override
  String get e2eCopied => 'Kopiert';

  @override
  String get e2eRecoveryConfirm =>
      'Gib die letzten 4 Zeichen ein, um zu bestätigen, dass du ihn gespeichert hast';

  @override
  String get e2eRecoveryWrong => 'Das sind nicht die letzten 4 Zeichen.';

  @override
  String get e2eStart => 'Verschlüsseln';

  @override
  String get e2eUnlockTitle => 'Verschlüsselte Bibliothek entsperren';

  @override
  String get e2eUnlockBody =>
      'Gib die Passphrase oder den Wiederherstellungsschlüssel ein, die beim Einschalten der Verschlüsselung festgelegt wurden.';

  @override
  String get e2eUseRecovery => 'Wiederherstellungsschlüssel verwenden';

  @override
  String get e2eUsePassphrase => 'Passphrase verwenden';

  @override
  String get e2eRecoveryKey => 'Wiederherstellungsschlüssel';

  @override
  String get e2eWrongSecret =>
      'Damit lässt sich diese Bibliothek nicht öffnen.';

  @override
  String get e2eTurnOffTitle => 'Verschlüsselung ausschalten?';

  @override
  String get e2eTurnOffBody =>
      'Alle Dateien auf dem Server werden wieder lesbar geschrieben, und dein Server kann deine Notizen lesen.';

  @override
  String get e2eForgetTitle => 'Schlüssel auf diesem Gerät vergessen?';

  @override
  String get e2eForgetBody =>
      'Dieses Gerät synchronisiert nicht mehr, bis du es wieder entsperrst. Die Bibliothek bleibt verschlüsselt.';

  @override
  String get e2eNewPassphraseTitle => 'Neue Passphrase';

  @override
  String get e2eDone => 'Fertig';

  @override
  String get e2eLockedBanner =>
      'Diese Bibliothek ist verschlüsselt: entsperre sie zum Synchronisieren.';

  @override
  String get e2eElsewhereMigratingDesc =>
      'Die Verschlüsselung wird auf einem anderen Gerät eingeschaltet. Die Synchronisierung pausiert bis zum Abschluss; danach dieses Gerät entsperren.';

  @override
  String get e2eElsewhereDisablingDesc =>
      'Die Verschlüsselung wird auf einem anderen Gerät ausgeschaltet. Die Synchronisierung pausiert bis zum Abschluss.';

  @override
  String get e2eDisablingPendingDesc => 'Verschlüsselung wird entfernt…';

  @override
  String e2eFailed(String error) {
    return 'Konnte nicht abgeschlossen werden: $error';
  }

  @override
  String get vaultOn => 'Auch die Notizen auf diesem Gerät sind verschlüsselt.';

  @override
  String vaultWorking(int done, int total) {
    return 'Notizen auf diesem Gerät werden verschlüsselt: $done von $total Dateien. Du kannst weiterarbeiten.';
  }

  @override
  String get vaultPending =>
      'Einige Dateien auf diesem Gerät sind noch nicht verschlüsselt. AbelNotes versucht es von selbst erneut.';

  @override
  String get vaultNoKeyring =>
      'Die Notizen auf diesem Gerät sind nicht verschlüsselt: Das System bietet keinen sicheren Ort für den Schlüssel.';

  @override
  String get vaultWeb => 'Die Kopie in diesem Browser ist nicht verschlüsselt.';

  @override
  String get vaultLockedTitle => 'Deine Notizen sind gesperrt';

  @override
  String get vaultLockedBody =>
      'Die Notizen auf diesem Gerät sind verschlüsselt, und das System hat AbelNotes den Schlüssel nicht gegeben. Gib die Passphrase deiner Bibliothek ein oder entsperre den Schlüsselbund des Systems und versuche es erneut.';

  @override
  String get vaultLockedNoCard =>
      'Die Notizen auf diesem Gerät sind verschlüsselt, und das System hat AbelNotes den Schlüssel nicht gegeben. Entsperre den Schlüsselbund des Systems und versuche es erneut.';

  @override
  String get vaultStillLocked => 'Der Schlüssel ist noch nicht verfügbar.';

  @override
  String get vaultRetry => 'Erneut versuchen';

  @override
  String get vaultSetAside => 'Ohne diese Notizen starten';

  @override
  String get vaultSetAsideBody =>
      'Die verschlüsselten Dateien bleiben in einem eigenen Ordner auf diesem Gerät, und AbelNotes startet leer. Was auf deinem Server liegt, kann erneut geladen werden. Nie hochgeladene Änderungen bleiben ohne den Schlüssel unlesbar.';

  @override
  String get updateGateTitle => 'Zum Fortfahren aktualisieren';

  @override
  String get updateGateBody =>
      'Dieses Update behebt ein wichtiges Problem. Deine Notizen bleiben, wo sie sind.';

  @override
  String get updateGateButton => 'Aktualisieren';

  @override
  String get updateNoticeReady => 'Eine neue Version von AbelNotes ist bereit.';

  @override
  String get updateNoticeRunning => 'AbelNotes wird aktualisiert…';

  @override
  String get flatpakUpdateInstalled =>
      'Update installiert. Starte AbelNotes neu, um es zu nutzen.';

  @override
  String get flatpakUpdateFailed =>
      'Das Update wurde nicht abgeschlossen. Versuche es in deinem App-Store oder mit flatpak update.';

  @override
  String get updateNoticeLater => 'Später';

  @override
  String get webUpdateReload => 'Neu laden';

  @override
  String csExportIncomplete(int done, int total) {
    return '$done von $total Seiten exportiert. Die übrigen sind auf diesem Gerät nicht lesbar.';
  }

  @override
  String csPdfImportIncomplete(int done, int total) {
    return '$done von $total PDF-Seiten importiert. Die übrigen waren nicht lesbar.';
  }

  @override
  String setExportLibraryPartial(int done, int total) {
    return '$done von $total Notizbüchern exportiert. Die übrigen sind nicht auf diesem Gerät und konnten nicht geladen werden.';
  }

  @override
  String setTrashRestored(String title) {
    return '\"$title\" ist wieder in der Bibliothek.';
  }

  @override
  String get setTrashActionFailed =>
      'Beim Papierkorb ist etwas schiefgelaufen. Versuche es noch einmal.';

  @override
  String get webTabTitle => 'AbelNotes ist in einem anderen Tab geöffnet';

  @override
  String get webTabBody =>
      'Deine Notizen liegen in diesem Browser, und nur ein Tab kann gleichzeitig damit arbeiten.';

  @override
  String get webTabUse => 'Hier verwenden';

  @override
  String get webTabSaving => 'Der andere Tab speichert…';

  @override
  String get webTabRefused =>
      'Der andere Tab enthält noch Notizen, die der Browser nicht speichern konnte. Geh dorthin zurück und schaffe zuerst Platz.';

  @override
  String whatsNewTitle(String version) {
    return 'Neu in AbelNotes $version';
  }

  @override
  String get whatsNewPages =>
      'Tippe in einem Notizbuch auf die Seitenzahl, um alle Seiten zu sehen. Auf einem breiten Bildschirm kannst du sie neben der Seite anheften.';

  @override
  String whatsNewDarkPage(String name) {
    return '„$name“ im Menü des Notizbuchs: hell auf dunkel schreiben. Deine Notizen ändern sich nicht.';
  }

  @override
  String get whatsNewBigNotebooks =>
      'Große Notizbücher brauchen viel weniger Speicher.';

  @override
  String get whatsNewEncryptedDevice =>
      'Mit Ende-zu-Ende-Verschlüsselung sind deine Notizen jetzt auch auf diesem Gerät verschlüsselt.';

  @override
  String get whatsNewSettings => 'Neuigkeiten';

  @override
  String get whatsNewShow => 'Anzeigen';

  @override
  String get rvIntro => 'Tippe auf eine Stelle, um sie zu korrigieren.';

  @override
  String get rvLeftOut => 'Weggelassen';

  @override
  String get rvAsPicture => 'Als Bild behalten';

  @override
  String get rvAsRead => 'Zurück zum Gelesenen';

  @override
  String get rvStaysPicture => 'Bleibt ein Bild';

  @override
  String get rvCircuitCode => 'Schaltung, als circuitikz-Code exportiert';

  @override
  String get rvLeaveBody =>
      'Wenn du jetzt gehst, gehen deine Korrekturen verloren.';

  @override
  String rvToCheck(int count) {
    return '$count zu prüfen';
  }
}
