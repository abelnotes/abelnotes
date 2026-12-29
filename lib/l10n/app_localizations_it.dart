// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get csPdfTextCopied => 'Testo copiato';

  @override
  String csCopyFailed(String error) {
    return 'Copia non riuscita: $error';
  }

  @override
  String get csCopy => 'Copia';

  @override
  String get csSyncInProgress => 'Sincronizzazione in corso…';

  @override
  String get csSaved => 'Salvato!';

  @override
  String csErrorGeneric(String error) {
    return 'Errore: $error';
  }

  @override
  String get csSelectionCopied => 'Selezione copiata';

  @override
  String get csSelectionCut => 'Selezione tagliata';

  @override
  String get csShortcutsTitle => 'Scorciatoie tastiera';

  @override
  String get csShortcutGroupGeneral => 'Generale';

  @override
  String get csSaveNow => 'Salva ora';

  @override
  String get csShortcutUndo => 'Annulla';

  @override
  String get csShortcutRedo => 'Ripeti';

  @override
  String get csSelectAll => 'Seleziona tutto';

  @override
  String get csShortcutResetZoom => 'Azzera zoom';

  @override
  String get csShortcutDeselect => 'Deseleziona / annulla';

  @override
  String get csShortcutFullScreen => 'Schermo intero';

  @override
  String get csShortcutThisGuide => 'Questa guida';

  @override
  String get csShortcutGroupClipboard => 'Appunti';

  @override
  String get csShortcutCopySelection => 'Copia selezione';

  @override
  String get csShortcutCutSelection => 'Taglia selezione';

  @override
  String get csPaste => 'Incolla';

  @override
  String get csShortcutDuplicateSelection => 'Duplica selezione';

  @override
  String get csShortcutKeyDeleteBackspace => 'Canc / Backspace';

  @override
  String get csShortcutDeleteElementOrSelection =>
      'Elimina elemento o selezione';

  @override
  String get csShortcutGroupTools => 'Strumenti';

  @override
  String get csToolPen => 'Penna';

  @override
  String get csToolBrush => 'Pennello';

  @override
  String get csToolEraser => 'Gomma';

  @override
  String get csToolLasso => 'Lasso';

  @override
  String get csToolHand => 'Mano / sposta';

  @override
  String get csToolText => 'Testo';

  @override
  String get csToolShape => 'Forma';

  @override
  String get csClose => 'Chiudi';

  @override
  String get csUnsavedChangesTitle => 'Modifiche non salvate';

  @override
  String get csLocalSaveFailed =>
      'Non riesco a salvare su questo dispositivo. Riprovo da solo: non chiudere l\'app.';

  @override
  String get csLocalSaveFailedNoSpace =>
      'Spazio esaurito su questo dispositivo: le ultime modifiche non sono salvate. Libera spazio, riprovo da solo.';

  @override
  String get csUnsavedLocalBody =>
      'Le ultime modifiche non sono salvate su questo dispositivo. Se esci ora le perdi.';

  @override
  String csPreviewBanner(String name) {
    return 'Anteprima di «$name»: non è nella tua libreria e niente viene salvato.';
  }

  @override
  String csPreviewBannerOwned(String name) {
    return 'Anteprima di «$name»: ne hai già una copia in libreria, qui non viene salvato niente.';
  }

  @override
  String get csPreviewAdd => 'Aggiungi alla libreria';

  @override
  String get csPreviewAddCopy => 'Aggiungi come copia';

  @override
  String get csPreviewOpenMine => 'Apri la mia copia';

  @override
  String libOpenAfterClose(String name) {
    return 'Chiudi il taccuino aperto per vedere «$name».';
  }

  @override
  String get csRetrySave => 'Riprova';

  @override
  String get csDiscard => 'Scarta';

  @override
  String get csCancel => 'Annulla';

  @override
  String get csSave => 'Salva';

  @override
  String get csOpeningLink => 'Apertura link…';

  @override
  String get csCannotOpenLink => 'Impossibile aprire il link';

  @override
  String get csPdfRasterizing => 'Rasterizzazione PDF in corso…';

  @override
  String csPdfImportProgress(int done, int total) {
    return 'Importazione PDF: $done/$total';
  }

  @override
  String get csPdfReadFailed =>
      'Impossibile leggere il PDF: nessuna pagina trovata';

  @override
  String csPdfImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return 'PDF importato: $_temp0';
  }

  @override
  String get csNoNotebookOpen => 'Nessun taccuino aperto';

  @override
  String get csNoPages => 'Nessuna pagina';

  @override
  String get csRetrySync => 'Riprova sync';

  @override
  String csPagesRestoredBlank(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine sostituite con pagine vuote',
      one: '$count pagina sostituita con una vuota',
    );
    return '$_temp0';
  }

  @override
  String get csDeletePage => 'Elimina pagina';

  @override
  String csMissingDownloadingTitle(int page) {
    return 'Scarico la pagina $page…';
  }

  @override
  String get csMissingDownloadingBody =>
      'Questa pagina non è ancora su questo dispositivo. È sul server: la sto scaricando e apparirà qui appena pronta.';

  @override
  String csMissingOfflineTitle(int page) {
    return 'Pagina $page non ancora scaricata';
  }

  @override
  String get csMissingOfflineBody =>
      'Questa pagina non è ancora su questo dispositivo e il server ora non risponde. Riprovo da solo: apparirà appena torna la connessione. Nel frattempo non viene modificato niente.';

  @override
  String csMissingGoneTitle(int page) {
    return 'Pagina $page mancante';
  }

  @override
  String get csMissingGoneBody =>
      'Il file di questa pagina non c\'è né su questo dispositivo né sul server. Se un altro dispositivo mostra ancora la pagina, aprila lì: verrà ricaricata sul server e tornerà anche qui.';

  @override
  String get csMissingNoServerBody =>
      'Il file di questa pagina non c\'è su questo dispositivo e il taccuino non è sincronizzato con un server.';

  @override
  String get csMissingPreviousPage => 'Pagina precedente';

  @override
  String get csMissingLastResort =>
      'Solo se sei sicuro che la pagina non esiste più da nessuna parte:';

  @override
  String get csMissingReplaceAction => 'Sostituisci con pagina vuota';

  @override
  String csMissingReplaceAll(int count) {
    return 'Sostituisci tutte ($count)';
  }

  @override
  String csMissingReplaceConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sostituire $count pagine con pagine vuote?',
      one: 'Sostituire la pagina con una vuota?',
    );
    return '$_temp0';
  }

  @override
  String csMissingReplaceConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Le pagine vuote vengono sincronizzate su tutti i dispositivi. Se gli originali esistono ancora su un altro dispositivo, verranno sovrascritti.',
      one:
          'La pagina vuota viene sincronizzata su tutti i dispositivi. Se l\'originale esiste ancora su un altro dispositivo, verrà sovrascritta.',
    );
    return '$_temp0';
  }

  @override
  String get csMissingDeleteConfirmTitle => 'Eliminare la pagina?';

  @override
  String get csMissingDeleteConfirmBody =>
      'La pagina viene tolta dal taccuino su tutti i dispositivi sincronizzati.';

  @override
  String csSyncProgressCount(int done, int total) {
    return 'Sincronizzazione $done/$total';
  }

  @override
  String get csSyncing => 'Sincronizzazione…';

  @override
  String csShapeRecognizedLabel(String shape) {
    return 'Forma: $shape';
  }

  @override
  String get csConfirmShapeSemantics => 'Conferma forma riconosciuta';

  @override
  String get csConfirm => 'Conferma';

  @override
  String get csCancelShapeSemantics => 'Annulla forma riconosciuta';

  @override
  String csTapToPlaceSymbol(String name) {
    return 'Tocca per posizionare: $name';
  }

  @override
  String get csCancelSymbolInsertSemantics => 'Annulla inserimento simbolo';

  @override
  String get csTapToPlaceCopy => 'Tocca per posizionare la copia';

  @override
  String get csCancelPasteSemantics => 'Annulla incolla';

  @override
  String get csNewPage => 'Nuova pagina';

  @override
  String get csImageCopied => 'Immagine copiata';

  @override
  String get csImageCut => 'Immagine tagliata';

  @override
  String get csImageCommentTitle => 'Commento immagine';

  @override
  String get csAddCommentHint => 'Aggiungi un commento...';

  @override
  String get csRemove => 'Rimuovi';

  @override
  String get csCut => 'Taglia';

  @override
  String get csDuplicate => 'Duplica';

  @override
  String get csSelectionDuplicated => 'Selezione duplicata';

  @override
  String get csChangeColor => 'Cambia colore';

  @override
  String get csThickness => 'Spessore';

  @override
  String get csDelete => 'Elimina';

  @override
  String get csFingerWrites => 'Scrivi col dito';

  @override
  String get csMore => 'Altro';

  @override
  String get csPresentationMode => 'Modalità presentazione';

  @override
  String get csPresentationModeSub =>
      'Schermo intero senza strumenti, ideale per mostrare le pagine';

  @override
  String get csLaserSub => 'Indica senza lasciare segni';

  @override
  String get csDarkPage => 'Pagina scura';

  @override
  String get csDarkPageSub => 'Mostra la pagina scura; le note non cambiano';

  @override
  String get csRecognizeHandwriting => 'Riconosci calligrafia';

  @override
  String get csRecognizeHandwritingSub =>
      'Converte l\'inchiostro in testo cercabile (sul dispositivo)';

  @override
  String get csRecognizeInProgress => 'Riconoscimento in corso…';

  @override
  String get csRecognizeNothing => 'Nessun testo riconosciuto.';

  @override
  String csRecognizeDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count righe riconosciute',
      one: '$count riga riconosciuta',
    );
    return '$_temp0.';
  }

  @override
  String csRecognizeFailed(String error) {
    return 'Riconoscimento fallito: $error';
  }

  @override
  String get csShareLink => 'Condividi con link';

  @override
  String get csShareLinkSub =>
      'Carica un PDF sul tuo Nextcloud e genera un link pubblico';

  @override
  String get csShareLinkInProgress => 'Creazione link in corso…';

  @override
  String get csShareLinkTitle => 'Link pubblico';

  @override
  String get csShareLinkBody =>
      'Chiunque abbia questo link può vedere il PDF. Revocabile dal tuo Nextcloud.';

  @override
  String get csShareLinkCopied => 'Link copiato negli appunti.';

  @override
  String csShareLinkFailed(String error) {
    return 'Condivisione fallita: $error';
  }

  @override
  String get csCopyLink => 'Copia link';

  @override
  String get csShare => 'Condividi';

  @override
  String get csRevokeLink => 'Revoca link';

  @override
  String get csRevokeLinkDone => 'Link revocato.';

  @override
  String get csShareLinkUpdate => 'Aggiorna PDF condiviso';

  @override
  String get csShareLinkUpdated => 'PDF aggiornato.';

  @override
  String get csChangeSelectionColor => 'Cambia colore selezione';

  @override
  String get csSelectionThickness => 'Spessore selezione';

  @override
  String csWidthPx(String width) {
    return '$width px';
  }

  @override
  String get csFlipHorizontal => 'Rifletti orizzontalmente';

  @override
  String get csFlipVertical => 'Rifletti verticalmente';

  @override
  String get csCopyAsImage => 'Copia come immagine';

  @override
  String get csPasteInAnotherNotebook => 'Incolla in un altro taccuino…';

  @override
  String get csKeyDelete => 'Canc';

  @override
  String get csCreateSymbol => 'Crea simbolo';

  @override
  String get csSelect => 'Seleziona';

  @override
  String get csImportFile => 'Importa file…';

  @override
  String get csInsertText => 'Inserisci testo';

  @override
  String csInsertSymbolCount(int count) {
    return 'Inserisci simbolo ($count)';
  }

  @override
  String get csClearPage => 'Cancella pagina';

  @override
  String get csExportPng => 'Esporta PNG';

  @override
  String get csExportPdf => 'Esporta PDF';

  @override
  String get csClearPageConfirmBody =>
      'Tutti gli elementi di questa pagina saranno eliminati. Continuare?';

  @override
  String get csClear => 'Cancella';

  @override
  String get csCreateSymbolTitle => 'Crea simbolo riutilizzabile';

  @override
  String get csSymbolNameLabel => 'Nome simbolo';

  @override
  String get csLibraryLabel => 'Libreria:';

  @override
  String get csNoLibraryNotice =>
      'Nessuna libreria esistente. Verrà creata una libreria \"Simboli\".';

  @override
  String get csCreate => 'Crea';

  @override
  String csSymbolCreated(String name) {
    return 'Simbolo \"$name\" creato!';
  }

  @override
  String csSaveFileDialogTitle(String fileName) {
    return 'Salva $fileName';
  }

  @override
  String get csExportCurrentPagePng => 'Pagina corrente (PNG)';

  @override
  String get csExportCurrentChapter => 'Capitolo corrente';

  @override
  String get csExportEntireNotebook => 'Taccuino intero';

  @override
  String csExportingPages(int count) {
    return 'Esportazione $count pagine...';
  }

  @override
  String csChooseFolderForImages(int count) {
    return 'Scegli cartella per le $count immagini';
  }

  @override
  String csPngExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return 'PNG esportato ($_temp0)';
  }

  @override
  String csExportError(String error) {
    return 'Errore export: $error';
  }

  @override
  String get csExportCurrentPage => 'Pagina corrente';

  @override
  String csGeneratingPdf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return 'Generazione PDF ($_temp0)...';
  }

  @override
  String csPdfExportError(String error) {
    return 'Errore export PDF: $error';
  }

  @override
  String csPdfExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return 'PDF esportato: $_temp0';
  }

  @override
  String get csChapterSeparatorEyebrow => 'CAPITOLO';

  @override
  String get csSelectionCopiedAsImage => 'Selezione copiata come immagine';

  @override
  String csCopyImageError(String error) {
    return 'Errore copia immagine: $error';
  }

  @override
  String get csExport => 'Esporta';

  @override
  String csPageNumber(int number) {
    return 'Pagina $number';
  }

  @override
  String csPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return '$_temp0';
  }

  @override
  String get csExportChapterTitle => 'Esporta capitolo';

  @override
  String get csExportNotebookTitle => 'Esporta taccuino intero';

  @override
  String get csChapterSeparatorQuestion =>
      'Inserire una pagina separatore prima di ogni capitolo?';

  @override
  String get csYesWithSeparators => 'Sì, con separatori';

  @override
  String get csNoPagesOnly => 'No, solo le pagine';

  @override
  String csTotalPages(int count) {
    return 'Pagine totali: $count';
  }

  @override
  String csFromPage(int page) {
    return 'Da pagina: $page';
  }

  @override
  String csToPage(int page) {
    return 'A pagina: $page';
  }

  @override
  String csWillExportPages(int count, int start, int end) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Saranno esportate $count pagine ($start–$end)',
      one: 'Sarà esportata $count pagina ($start–$end)',
    );
    return '$_temp0';
  }

  @override
  String csChapterLabelWithCount(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return '$title ($_temp0)';
  }

  @override
  String get csGoToPage => 'Vai alla pagina';

  @override
  String get csDuplicatePage => 'Duplica pagina';

  @override
  String get csNewPageAfter => 'Nuova pagina dopo';

  @override
  String get csDeletePageConfirmTitle => 'Eliminare la pagina?';

  @override
  String csDeletePageConfirmBody(int number) {
    return 'La pagina $number e tutto il suo contenuto verranno eliminati.';
  }

  @override
  String get csExportAsPdf => 'Esporta come PDF';

  @override
  String get csExportAsPng => 'Esporta come PNG';

  @override
  String get csExportAsLatex => 'Esporta come LaTeX';

  @override
  String get csExportLatexSubtitle =>
      'Formule, testo e circuiti letti dalla scrittura. Controlla il risultato.';

  @override
  String csGeneratingLatex(int page, int total) {
    return 'Leggo pagina $page di $total…';
  }

  @override
  String get csLatexExported => 'LaTeX esportato';

  @override
  String get csExportAsMarkdown => 'Esporta come Markdown';

  @override
  String get csExportMarkdownSubtitle =>
      'Una nota per Obsidian e altre app Markdown, letta dalla scrittura. Controlla il risultato.';

  @override
  String get csMarkdownExported => 'Markdown esportato';

  @override
  String get csExportAsNotebook => 'Esporta come .abelnote (nativo)';

  @override
  String get csExportNotebookSubtitle =>
      'Formato nativo, qualità vettoriale piena (per backup o trasferimento)';

  @override
  String get csGeneratingNotebook => 'Generazione .abelnote in corso…';

  @override
  String csNotebookExported(String size) {
    return '.abelnote esportato ($size KB)';
  }

  @override
  String csNotebookExportError(String error) {
    return 'Errore export .abelnote: $error';
  }

  @override
  String get csImageOrPdf => 'Immagine o PDF';

  @override
  String get csChangePaperType => 'Cambia tipo di carta';

  @override
  String get csPenToMonitor => 'Penna → Monitor';

  @override
  String get csPenToMonitorSubtitle => 'Limita la penna a un singolo schermo';

  @override
  String get csPaperType => 'Tipo di carta';

  @override
  String get csPaperBlank => 'Bianco';

  @override
  String get csPaperLinedNarrow => 'Righe strette';

  @override
  String get csPaperLinedWide => 'Righe larghe';

  @override
  String get csPaperGrid => 'Quadretti';

  @override
  String get csPaperDotted => 'Puntinato';

  @override
  String get csPaperCornell => 'Cornell';

  @override
  String get csPaperIsometric => 'Isometrico';

  @override
  String get csPaperMusic => 'Pentagramma';

  @override
  String get csPaperApplyTo => 'Applica a';

  @override
  String get csPaperThisPage => 'Questa pagina';

  @override
  String get csPaperAllPages => 'Tutte le pagine';

  @override
  String get csLineSpacing => 'Spaziatura';

  @override
  String csLineSpacingMm(String value) {
    return '$value mm';
  }

  @override
  String get csMapPenToMonitor => 'Mappa penna su monitor';

  @override
  String csPenMappedTo(String monitor) {
    return 'Penna mappata su $monitor';
  }

  @override
  String get csAllMonitors => 'Tutti i monitor';

  @override
  String get csAllMonitorsSubtitle => 'Ripristina (penna su tutto il desktop)';

  @override
  String get csPenReset => 'Penna ripristinata';

  @override
  String get csShapeLine => 'Linea';

  @override
  String get csShapeCircle => 'Cerchio';

  @override
  String get csShapeRectangle => 'Rettangolo';

  @override
  String get csShapeTriangle => 'Triangolo';

  @override
  String get csShapeArrow => 'Freccia';

  @override
  String get csInvalidRangeError =>
      'Inserisci un intervallo valido (es. 1–10).';

  @override
  String get csImportPdfTitle => 'Importa PDF';

  @override
  String csAllPagesWithCount(int count) {
    return 'Tutte le pagine ($count)';
  }

  @override
  String get csAllPages => 'Tutte le pagine';

  @override
  String get csCustomRange => 'Intervallo personalizzato';

  @override
  String get csFromLabel => 'Da';

  @override
  String get csToLabel => 'A';

  @override
  String get csImport => 'Importa';

  @override
  String libErrorGeneric(String error) {
    return 'Errore: $error';
  }

  @override
  String libErrorOpen(String error) {
    return 'Errore apertura: $error';
  }

  @override
  String get libImportCannotReadFile => 'Impossibile leggere il file';

  @override
  String get libImportInProgress => 'Importazione in corso…';

  @override
  String get libServiceUnavailable => 'Servizio non disponibile';

  @override
  String libImportedTitleSuffix(String title) {
    return '$title (importato)';
  }

  @override
  String libImportSuccess(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return 'Importato: \"$title\" ($_temp0)';
  }

  @override
  String get libImportCorruptedFile =>
      'Questo file non è un taccuino AbelNotes valido: potrebbe essere incompleto o danneggiato.';

  @override
  String get libExport => 'Esporta';

  @override
  String get libImportOneNoteUnreadable =>
      'AbelNotes non riesce a leggere questo file OneNote: potrebbe usare un formato non ancora supportato, o essere danneggiato.';

  @override
  String libErrorImport(String error) {
    return 'Errore importazione: $error';
  }

  @override
  String libErrorCreate(String error) {
    return 'Errore creazione: $error';
  }

  @override
  String get libSketchDefaultTitle => 'Schizzo';

  @override
  String libErrorCreateSketch(String error) {
    return 'Errore creazione schizzo: $error';
  }

  @override
  String get libRemoveFromFavorites => 'Rimuovi dai preferiti';

  @override
  String get libAddToFavorites => 'Aggiungi ai preferiti';

  @override
  String get libRename => 'Rinomina';

  @override
  String get libChangeCover => 'Cambia copertina';

  @override
  String get libCoverColor => 'Colore';

  @override
  String get libCoverPattern => 'Motivo';

  @override
  String get libCoverApply => 'Applica';

  @override
  String get libCoverStyleAuto => 'Automatico (dal tipo di carta)';

  @override
  String get libCoverStylePlain => 'Tinta unita';

  @override
  String get libCoverStylePinstripe => 'Gessato';

  @override
  String get libCoverStyleDiagonal => 'Righe diagonali';

  @override
  String get libCoverStylePolka => 'Pois';

  @override
  String get libCoverStyleGingham => 'Quadretti vichy';

  @override
  String get libCoverStyleWaves => 'Onde';

  @override
  String get libCoverStyleLabel => 'Etichetta';

  @override
  String get libCoverStyleTwoTone => 'Bicolore';

  @override
  String get libCoverStyleSheen => 'Lucido';

  @override
  String get libMoveToFolder => 'Sposta in cartella';

  @override
  String get libNoFolder => 'Nessuna cartella';

  @override
  String get libNewFolder => 'Nuova cartella';

  @override
  String get libRenameFolder => 'Rinomina cartella';

  @override
  String get libFolderNameHint => 'Nome cartella';

  @override
  String get libAllNotebooks => 'Tutti';

  @override
  String get libDeleteFolder => 'Elimina cartella';

  @override
  String libDeleteFolderTitle(String name) {
    return 'Eliminare la cartella \"$name\"?';
  }

  @override
  String get libDeleteFolderBody =>
      'I taccuini al suo interno non vengono eliminati, restano nella libreria senza cartella.';

  @override
  String get libDelete => 'Elimina';

  @override
  String get libDeleteNotebookTitle => 'Eliminare il taccuino?';

  @override
  String get libDeleteNotebookBody =>
      'Verrà spostato nel cestino. Potrai ripristinarlo da Impostazioni > Spazio.';

  @override
  String get libCancel => 'Annulla';

  @override
  String get libRenameNotebookTitle => 'Rinomina taccuino';

  @override
  String get libSave => 'Salva';

  @override
  String get libSortTitle => 'Ordinamento';

  @override
  String get libAppName => 'AbelNotes';

  @override
  String get libSearchHintShort => 'Cerca…';

  @override
  String get libSearchHintNotebooks => 'Cerca taccuini…';

  @override
  String get libSettingsTooltip => 'Impostazioni';

  @override
  String get libMoreTooltip => 'Altro';

  @override
  String get libViewAsList => 'Vista a lista';

  @override
  String get libViewAsGrid => 'Vista a griglia';

  @override
  String libSortWithLabel(String sortLabel) {
    return 'Ordinamento: $sortLabel';
  }

  @override
  String get libImportNotebookMenu => 'Importa…';

  @override
  String get libYourNotebooks => 'I tuoi taccuini';

  @override
  String libItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementi',
      one: '$count elemento',
    );
    return '$_temp0';
  }

  @override
  String get libNewNotebook => 'Nuovo taccuino';

  @override
  String get libSketches => 'Schizzi';

  @override
  String get libInfiniteSpace => 'spazio infinito';

  @override
  String get libShowAll => 'Mostra tutti';

  @override
  String get libShowLess => 'Mostra meno';

  @override
  String get libNewSketch => 'Nuovo schizzo';

  @override
  String get libNew => 'Nuovo';

  @override
  String libPagesAbbrev(int count) {
    return '$count pag.';
  }

  @override
  String libPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return '$_temp0';
  }

  @override
  String get libSyncingWithServer => 'Sincronizzazione con il server…';

  @override
  String libDownloadingProgress(int done, int total) {
    return 'Scaricamento $done/$total taccuini…';
  }

  @override
  String get libLoadingNotebooks => 'Caricamento taccuini…';

  @override
  String get libLoadingNotebooksFromServer =>
      'Caricamento taccuini dal server…';

  @override
  String get libTimeNow => 'ora';

  @override
  String libTimeMinutesAgo(int count) {
    return '$count min fa';
  }

  @override
  String libTimeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ore fa',
      one: '$count ora fa',
    );
    return '$_temp0';
  }

  @override
  String libTimeDaysAgo(int count) {
    return '$count g fa';
  }

  @override
  String libTimeWeeksAgo(int count) {
    return '$count sett. fa';
  }

  @override
  String libTimeMonthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mesi fa',
      one: '$count mese fa',
    );
    return '$_temp0';
  }

  @override
  String libTimeYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count anni fa',
      one: '$count anno fa',
    );
    return '$_temp0';
  }

  @override
  String get libNotebookTitleLabel => 'Titolo';

  @override
  String get libCoverLabel => 'Copertina';

  @override
  String get libPaperLabel => 'Carta';

  @override
  String get libPaperBlank => 'Bianco';

  @override
  String get libPaperLined => 'Righe';

  @override
  String get libPaperGrid => 'Griglia';

  @override
  String get libPaperDotted => 'Puntinato';

  @override
  String get pageSizeLabel => 'Formato pagina';

  @override
  String get pageSizeLetter => 'Lettera';

  @override
  String get pageSizeLegal => 'Legale';

  @override
  String get pageSizeSquare => 'Quadrato';

  @override
  String get pageSizePortrait => 'Verticale';

  @override
  String get pageSizeLandscape => 'Orizzontale';

  @override
  String get pageSizeCustom => 'Personalizzato';

  @override
  String get pageSizeWidthMm => 'Larghezza (mm)';

  @override
  String get pageSizeHeightMm => 'Altezza (mm)';

  @override
  String get pageSizeRange => 'Da 50 a 600 mm';

  @override
  String get pageSizeApply => 'Applica';

  @override
  String pageSizeCustomMm(String width, String height) {
    return '$width × $height mm';
  }

  @override
  String get libCreate => 'Crea';

  @override
  String get setSectionGeneral => 'Generale';

  @override
  String get setSectionInput => 'Stylus e input';

  @override
  String get setSectionSync => 'Sincronia';

  @override
  String get setSectionStorage => 'Spazio';

  @override
  String get setSectionShortcuts => 'Scorciatoie';

  @override
  String get setSectionAdvanced => 'Avanzate';

  @override
  String get setSectionAbout => 'Informazioni';

  @override
  String get setBackToLibrary => 'Libreria';

  @override
  String get setSettingsTitle => 'Impostazioni';

  @override
  String get setThemeLabel => 'Tema';

  @override
  String get setThemeLight => 'Chiaro';

  @override
  String get setThemePaper => 'Carta';

  @override
  String get setThemeDark => 'Scuro';

  @override
  String get setEink => 'Schermo e-ink';

  @override
  String get setEinkSub =>
      'Bianco e nero, senza animazioni, ombre o sfocature. Auto lo attiva sui tablet e-ink.';

  @override
  String get setEinkAuto => 'Auto';

  @override
  String get setEinkOn => 'Sì';

  @override
  String get setEinkOff => 'No';

  @override
  String get setLanguage => 'Lingua';

  @override
  String get setLanguageSub => 'Lingua dell\'interfaccia';

  @override
  String get setLanguageItalian => 'Italiano';

  @override
  String get setFavoritesFirst => 'Preferiti per primi';

  @override
  String get setFavoritesFirstSub =>
      'Mostra i taccuini preferiti in cima alla libreria';

  @override
  String get setStylusOnly => 'Solo stylus';

  @override
  String get setStylusOnlySub =>
      'Ignora il tocco del dito durante la scrittura. Pinch e pan continuano a funzionare con due dita.';

  @override
  String get setStylusOnlyWaiting =>
      'Parte dalla prima volta che usi una penna su questo dispositivo. Fino ad allora scrivi col dito.';

  @override
  String get setPressureThickness => 'Pressione → spessore';

  @override
  String get setPressureThicknessSub =>
      'Modulazione di tratto in base alla pressione dello stylus';

  @override
  String get setSpeedThickness => 'Velocità → spessore';

  @override
  String get setSpeedThicknessSub =>
      'Scrivere più veloce assottiglia il tratto';

  @override
  String get setStrokeContinuation => 'Continuazione tratto';

  @override
  String get setStrokeContinuationSub =>
      'Compensa brevi interruzioni del sensore (es. punto della i)';

  @override
  String get setPencilDoubleTap => 'Doppio tocco Pencil';

  @override
  String get setPencilDoubleTapSub =>
      'Tocca due volte l\'Apple Pencil per passare tra penna e gomma';

  @override
  String get setFillShapes => 'Riempi le forme';

  @override
  String get setFillShapesSub =>
      'Cerchi, rettangoli e triangoli riconosciuti prendono una tinta leggera del colore dell\'inchiostro';

  @override
  String get setTapUndo => 'Tocco per annullare';

  @override
  String get setTapUndoSub =>
      'Tocca con due dita per annullare, con tre per ripristinare';

  @override
  String get setLaserInDock => 'Puntatore laser nella barra';

  @override
  String get setLaserInDockSub => 'Mostra il laser accanto all\'evidenziatore';

  @override
  String get setPenButton => 'Tasto laterale della penna';

  @override
  String get setPenButtonSub =>
      'Cosa fa la penna mentre tieni premuto il tasto (l\'unico della S Pen)';

  @override
  String get setPenButton2 => 'Secondo tasto laterale';

  @override
  String get setPenButton2Sub =>
      'Sulle penne con due tasti, quello più lontano dalla punta';

  @override
  String get setPenButtonHand => 'Mano';

  @override
  String get setPenButtonNone => 'Nessuna';

  @override
  String get setPenDoubleTap => 'Doppio tocco sulla penna';

  @override
  String get setPenSwipeUp => 'Scorrimento in su sulla penna';

  @override
  String get setPenSwipeDown => 'Scorrimento in giù sulla penna';

  @override
  String get setHonorSwipeMode => 'Cambio pagina HONOR';

  @override
  String get setHonorSwipeEnabled => 'Il cambio pagina di sistema è attivo.';

  @override
  String get setHonorSwipeDisabled =>
      'Il cambio pagina di sistema è disattivato. Attivalo nelle impostazioni HONOR per usare i gesti della penna.';

  @override
  String get setHonorSwipeDisabledTitle =>
      'I gesti di scorrimento della penna sono disattivati';

  @override
  String get setHonorSwipeOpenAction => 'Apri le impostazioni HONOR';

  @override
  String get setHonorSwipeUnknown =>
      'Impostazione di sistema non disponibile. Controlla il cambio pagina nelle impostazioni HONOR.';

  @override
  String get setHonorSwipeOpen => 'Impostazioni HONOR';

  @override
  String get setHonorSwipeOpenFailed =>
      'Impossibile aprire le impostazioni HONOR. Apri manualmente le impostazioni della penna.';

  @override
  String get setPenGestureEraser => 'Penna / gomma';

  @override
  String get setPenGesturePrevious => 'Strumento precedente';

  @override
  String get setPenGesturePanel => 'Pannello dello strumento';

  @override
  String get setPenGestureThicker => 'Tratto più spesso';

  @override
  String get setPenGestureThinner => 'Tratto più sottile';

  @override
  String get setSyncConnectedDesc =>
      'Connesso a un server WebDAV. I taccuini si sincronizzano su tutti i tuoi dispositivi.';

  @override
  String get setSyncDriveDesc =>
      'Connesso a Google Drive. I taccuini si sincronizzano su tutti i tuoi dispositivi.';

  @override
  String get setSyncLocalOnlyDesc =>
      'Modalità solo-locale: i taccuini restano su questo dispositivo. Connetti un server WebDAV per accedervi da più dispositivi.';

  @override
  String get setSyncWebdav => 'Nextcloud / WebDAV';

  @override
  String setSyncAccountInfo(String host, String username) {
    return '$host · $username';
  }

  @override
  String get setSyncNoServer => 'Nessun server connesso';

  @override
  String get setDisconnect => 'Disconnetti';

  @override
  String get setConnect => 'Connetti';

  @override
  String get setDisconnectTitle => 'Disconnettere il server?';

  @override
  String get setDisconnectBody =>
      'I taccuini già scaricati restano su questo dispositivo. La sincronizzazione si interrompe finché non riconnetti.';

  @override
  String get setCheckCert => 'Verifica certificato server';

  @override
  String get setCertCheckFailed =>
      'Impossibile verificare il certificato del server.';

  @override
  String get setCertUnchanged =>
      'Il certificato non è cambiato dall\'ultima connessione.';

  @override
  String get setCertChangedTitle => 'Nuovo certificato rilevato';

  @override
  String setCertChangedBody(String oldFingerprint, String newFingerprint) {
    return 'Il server presenta un\'impronta diversa da quella salvata. Se hai rinnovato tu il certificato, conferma per continuare a sincronizzare. Se non sei stato tu, ANNULLA e controlla la tua rete prima di riprovare.\n\nImpronta salvata: $oldFingerprint\nImpronta attuale: $newFingerprint';
  }

  @override
  String get setCertConfirmNew => 'Conferma nuovo certificato';

  @override
  String get setCancel => 'Annulla';

  @override
  String get setShortcutPen => 'Penna';

  @override
  String get setShortcutUndo => 'Annulla';

  @override
  String get setShortcutBrush => 'Pennello';

  @override
  String get setShortcutRedo => 'Ripeti';

  @override
  String get setShortcutEraser => 'Gomma';

  @override
  String get setShortcutSelectAll => 'Seleziona tutto';

  @override
  String get setShortcutLasso => 'Lasso';

  @override
  String get setShortcutCopy => 'Copia';

  @override
  String get setShortcutHand => 'Mano';

  @override
  String get setShortcutCut => 'Taglia';

  @override
  String get setShortcutText => 'Testo';

  @override
  String get setShortcutPaste => 'Incolla';

  @override
  String get setShortcutShape => 'Forma';

  @override
  String get setShortcutDuplicate => 'Duplica';

  @override
  String get setShortcutChangePage => 'Cambia pagina';

  @override
  String get setShortcutSave => 'Salva';

  @override
  String get setShortcutFit => 'Adatta';

  @override
  String get setShortcutCheatSheet => 'Promemoria';

  @override
  String get setKeyboardShortcutsTitle => 'Scorciatoie da tastiera';

  @override
  String get setClearCache => 'Pulisci cache';

  @override
  String get setClearCacheSub =>
      'Rimuove i file temporanei. I taccuini non vengono toccati.';

  @override
  String get setClear => 'Pulisci';

  @override
  String get setTrash => 'Cestino';

  @override
  String get setTrashSub => 'Taccuini eliminati, ripristinabili';

  @override
  String get setOpenTrash => 'Apri cestino';

  @override
  String get setClearCacheDone => 'Cache pulita.';

  @override
  String get setExportLibrary => 'Esporta libreria';

  @override
  String get setExportLibrarySub =>
      'Salva tutti i taccuini in un unico archivio zip.';

  @override
  String get setExport => 'Esporta';

  @override
  String get setExportLibraryEmpty => 'Nessun taccuino da esportare.';

  @override
  String setExportLibraryDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Esportati $count taccuini',
      one: 'Esportato $count taccuino',
    );
    return '$_temp0.';
  }

  @override
  String setExportLibraryFailed(String error) {
    return 'Esportazione fallita: $error';
  }

  @override
  String setExportLibraryProgress(int done, int total) {
    return 'Esportazione $done di $total…';
  }

  @override
  String get setExportLibraryCancelled => 'Esportazione annullata.';

  @override
  String setTrashPurgeTitle(String title) {
    return 'Eliminare definitivamente \"$title\"?';
  }

  @override
  String get setTrashPurgeBody => 'Non potrai più recuperarlo.';

  @override
  String get setTrashPurge => 'Elimina definitivamente';

  @override
  String get setTrashEmptyTitle => 'Svuotare il cestino?';

  @override
  String get setTrashEmptyBody =>
      'Tutti i taccuini nel cestino verranno eliminati definitivamente.';

  @override
  String get setTrashEmpty => 'Svuota cestino';

  @override
  String get setTrashEmptyState => 'Il cestino è vuoto.';

  @override
  String get setTrashRestore => 'Ripristina';

  @override
  String get setAdvancedIntro =>
      'Strumenti di recupero per casi rari di taccuino bloccato in sincronia. Usali solo se il sync continua a fallire dopo un normale \"Forza sync\" dalla libreria.';

  @override
  String get setForceReloadTitle => 'Forza ricarica taccuino dal server';

  @override
  String get setForceReloadDesc =>
      'Riscarica tutto il contenuto del taccuino dalla cartella delta del server e sovrascrive la copia locale. Utile se il count pagine sembra sbagliato o il taccuino non si apre. Non perde dati lato server.';

  @override
  String setErrorGeneric(String error) {
    return 'Errore: $error';
  }

  @override
  String setPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return '$_temp0';
  }

  @override
  String get setReload => 'Ricarica';

  @override
  String get setCloseNotebookFirst =>
      'Chiudi il taccuino prima di ricaricarlo dal server.';

  @override
  String setReloadConfirmTitle(String title) {
    return 'Ricaricare \"$title\"?';
  }

  @override
  String get setReloadConfirmBody =>
      'Riscarica metadata, document, pagine e asset dalla cartella delta del server. La copia locale viene sostituita.\n\nModifiche locali non ancora sincronizzate verranno perse. Continuare?';

  @override
  String setReloadInProgress(String title) {
    return 'Ricarica \"$title\" in corso…';
  }

  @override
  String get setNotConnectedWebdav => 'Non connesso a un server WebDAV.';

  @override
  String setReloadDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '$count pagina',
    );
    return '\"$title\" ricaricato: $_temp0.';
  }

  @override
  String setReloadFailed(String error) {
    return 'Ricarica fallita: $error';
  }

  @override
  String get setAboutTagline => 'App di scrittura a mano, local-first.';

  @override
  String get setAboutOffline =>
      'Funziona offline; la sincronia con Nextcloud, Google Drive o WebDAV è facoltativa.';

  @override
  String setAboutVersion(String version, String commit) {
    return 'Versione $version · build $commit';
  }

  @override
  String get setReportProblem => 'Segnala un problema';

  @override
  String get setReportProblemSub =>
      'Copia il log errori negli appunti da allegare alla segnalazione.';

  @override
  String get setCopyLog => 'Copia log';

  @override
  String get setReportProblemEmpty => 'Nessun errore registrato.';

  @override
  String get setCopyLogDone => 'Log copiato negli appunti.';

  @override
  String get setDetailedLog => 'Log dettagliato';

  @override
  String get setDetailedLogSub =>
      'Registra anche sincronizzazione e penna nei dettagli, così il log copiato spiega meglio un problema. Lascialo spento se non ti serve.';

  @override
  String get setContribute => 'Aiuta a migliorare il riconoscimento';

  @override
  String get setContributeSub =>
      'Scrivi qualche formula e simbolo di circuito su contribute.abelnotes.app. L\'app non invia mai i tuoi appunti: i campioni partono solo da quella pagina, quando decidi tu di inviarli.';

  @override
  String get setContributeOpen => 'Apri pagina';

  @override
  String get onbManagedServerTitle => 'Server gestito AbelNotes';

  @override
  String get driveSignInFailed =>
      'L\'accesso a Google non è andato a buon fine. Non è stato cambiato nulla.';

  @override
  String get driveSignInCancelled => 'Accesso annullato.';

  @override
  String get driveNotConfigured =>
      'Questa build non ha le credenziali Google, quindi la sincronizzazione con Drive non è disponibile.';

  @override
  String get driveNoKeyring =>
      'Questo sistema non ha un archivio sicuro, quindi l\'account Google non può essere conservato in sicurezza. Qui la sincronizzazione con Drive non è disponibile.';

  @override
  String get driveConnectedTitle => 'Google Drive collegato';

  @override
  String get setSyncDriveTitle => 'Google Drive';

  @override
  String get setSyncDriveConnected =>
      'I taccuini si sincronizzano nel tuo Google Drive.';

  @override
  String get setSyncDriveNotConnected => 'Non collegato.';

  @override
  String get setSyncDriveDesktopOnly => 'Per ora disponibile su computer.';

  @override
  String get setDriveDisconnectTitle => 'Scollegare Google Drive?';

  @override
  String get setDriveDisconnectBody =>
      'I taccuini già presenti nel tuo Drive restano dove sono: l\'app smette solo di sincronizzarli. I taccuini su questo dispositivo non vengono toccati.';

  @override
  String get setDriveDisconnectConfirm => 'Scollega';

  @override
  String get setSyncOneBackendNote =>
      'I taccuini si sincronizzano in un posto alla volta: il tuo server oppure il tuo Google Drive.';

  @override
  String get setSyncSwitchTitle =>
      'Spostare la sincronizzazione su Google Drive?';

  @override
  String get setSyncSwitchBody =>
      'I tuoi taccuini restano su questo dispositivo e vengono caricati sul tuo Google Drive. Le copie già presenti sul tuo server restano dove sono, ma da quel momento non ricevono più aggiornamenti. Non viene cancellato nulla.';

  @override
  String get setSyncSwitchConfirm => 'Sposta su Drive';

  @override
  String get setSyncInactiveNote =>
      'Configurato, ma non in uso: la sincronizzazione va sull\'altra destinazione.';

  @override
  String libPendingNewDrive(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count taccuini non sono ancora su Google Drive: $names',
      one: '«$names» non è ancora su Google Drive',
    );
    return '$_temp0';
  }

  @override
  String libPendingNewServer(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count taccuini non sono ancora sul tuo server: $names',
      one: '«$names» non è ancora sul tuo server',
    );
    return '$_temp0';
  }

  @override
  String libPendingChanges(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Modifiche a $count taccuini non ancora caricate: $names',
      one: 'Modifiche a «$names» non ancora caricate',
    );
    return '$_temp0';
  }

  @override
  String get libPendingUploadsHint =>
      'Intanto restano su questo dispositivo. Lascia l\'app aperta un momento.';

  @override
  String get libDeleteRemotePending =>
      'Eliminato qui. Rimozione dal cloud non riuscita: verrà ritentata in automatico.';

  @override
  String libPendingRemoteDeletes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count taccuini eliminati qui, ancora da togliere dal cloud',
      one: '$count taccuino eliminato qui, ancora da togliere dal cloud',
    );
    return '$_temp0';
  }

  @override
  String get libPendingRemoteDeletesHint =>
      'Finché non va via, gli altri dispositivi possono ancora vederlo. Nuovo tentativo appena la connessione torna.';

  @override
  String get libServerUnreachable => 'Server non raggiungibile';

  @override
  String get libServerUnreachableHint =>
      'Le modifiche restano su questo dispositivo e si caricano appena torna la connessione.';

  @override
  String get libStorageFullDrive => 'Il tuo Google Drive è pieno';

  @override
  String get libStorageFullServer => 'Il tuo server non ha più spazio';

  @override
  String get libStorageFullBody =>
      'I taccuini restano al sicuro su questo dispositivo, ma non possono essere caricati finché non liberi spazio. Lo spazio di Google Drive è condiviso con Gmail e Foto.';

  @override
  String get libStorageFullBodyServer =>
      'I taccuini restano al sicuro su questo dispositivo, ma non possono essere caricati finché non viene liberato spazio sul server.';

  @override
  String get libKeepOnDevice => 'Tieni solo su questo dispositivo';

  @override
  String get libResumeSync => 'Torna a sincronizzare questo taccuino';

  @override
  String get libKeepOnDeviceTitle => 'Tenere questo taccuino solo qui?';

  @override
  String get libKeepOnDeviceBody =>
      'Smette di essere caricato e gli altri dispositivi non lo riceveranno più. Su questo dispositivo resta pienamente utilizzabile.';

  @override
  String get libKeepOnDeviceRemoveCopy => 'Elimina anche la copia già caricata';

  @override
  String get libKeepOnDeviceConfirm => 'Tieni solo qui';

  @override
  String get libLocalOnlyDone => 'Tenuto solo su questo dispositivo.';

  @override
  String get syncLocalOnlyTooltip => 'Tenuto solo su questo dispositivo';

  @override
  String get libFreeSpace => 'Libera spazio su questo dispositivo';

  @override
  String get libKeepOnThisDevice => 'Scarica su questo dispositivo';

  @override
  String get libFreeSpaceTitle =>
      'Togliere questo taccuino da questo dispositivo?';

  @override
  String get libFreeSpaceBody =>
      'Il taccuino resta sul remoto e sugli altri dispositivi. Qui diventa una scheda da toccare per riscaricarlo. Fino ad allora non si apre offline e la ricerca non guarda al suo interno.';

  @override
  String get libFreeSpaceConfirm => 'Libera spazio';

  @override
  String libFreeSpaceDone(String size) {
    return 'Tolto da questo dispositivo. Liberati $size.';
  }

  @override
  String get libFreeSpaceNotSynced =>
      'Questo taccuino ha modifiche che il remoto non ha ancora. Sarà possibile una volta caricate.';

  @override
  String get libFreeSpaceOpenNotebook => 'Chiudi prima il taccuino.';

  @override
  String get libKeepOnThisDeviceDone =>
      'Verrà di nuovo scaricato su questo dispositivo.';

  @override
  String get syncNotOnDeviceTooltip => 'Sul remoto, non su questo dispositivo';

  @override
  String get onbDriveShort => 'Google Drive';

  @override
  String get onbDriveUnavailable => 'Non disponibile in questa build';

  @override
  String get onbLicenseNote =>
      'Software libero e open source (AGPL-3.0). \"AbelNotes\" è un marchio del progetto.';

  @override
  String logConnectionError(String error) {
    return 'Errore di connessione: $error';
  }

  @override
  String get logCertificateChanged =>
      'Il certificato del server è cambiato rispetto all\'ultima connessione. Se sei stato tu (es. rinnovo certificato), vai in Impostazioni > Sincronizzazione per confermare la nuova impronta.';

  @override
  String get logCertConfirmTitle => 'Verifica identità del server';

  @override
  String get logCertConfirmBody =>
      'Prima connessione a questo server. Confronta questa impronta con quella del tuo server (es. da riga di comando) prima di continuare:';

  @override
  String get logCertConfirmTrust => 'Mi fido, continua';

  @override
  String get logBackTooltip => 'Indietro';

  @override
  String get logTitle => 'Connetti il tuo Nextcloud';

  @override
  String get logSubtitle =>
      'Qualsiasi server WebDAV / Nextcloud (VPS, self-hosted, LAN). Nessun cloud di terze parti.';

  @override
  String get logServerUrlLabel => 'URL Server';

  @override
  String get logServerUrlHint => 'https://cloud.example.com';

  @override
  String get logServerUrlRequired => 'Inserisci l\'URL del server';

  @override
  String get logServerUrlInvalid => 'Deve iniziare con http:// o https://';

  @override
  String get logUsernameLabel => 'Nome utente';

  @override
  String get logUsernameRequired => 'Nome utente richiesto';

  @override
  String get logPasswordLabel => 'Password / App Password';

  @override
  String get logPasswordRequired => 'Password richiesta';

  @override
  String get logAppPasswordHint =>
      'Consigliato: una App Password generata dalle impostazioni di Nextcloud.';

  @override
  String get logServerTypeNextcloud => 'Nextcloud / ownCloud';

  @override
  String get logServerTypeWebdav => 'Altro WebDAV';

  @override
  String get logServerUrlHintWebdav => 'https://dav.example.com/cartella';

  @override
  String get logWebdavExperimental =>
      'I backend WebDAV generici (Synology, Seafile, rclone…) sono sperimentali: solo Nextcloud è testato a fondo. Tieni un backup dei tuoi taccuini.';

  @override
  String get logWebdavUrlHint =>
      'URL WebDAV completo, percorso incluso (es. Synology https://nas:5006/home, Seafile https://server/seafdav). La condivisione link non è disponibile su WebDAV generico.';

  @override
  String get logConnectButton => 'Connetti';

  @override
  String get chromeBackToLibraryTooltip => 'Torna alla libreria';

  @override
  String get chromeLibrary => 'Libreria';

  @override
  String get chromeUnsaved => 'Non salvato';

  @override
  String get chromeMouseDrawsTooltip =>
      'Il mouse disegna. Tocca per usarlo come selezione';

  @override
  String get chromeMouseSelectsTooltip =>
      'Il mouse seleziona. Tocca per disegnare col mouse';

  @override
  String get chromeUndo => 'Annulla';

  @override
  String get chromeRedo => 'Ripeti';

  @override
  String get chromeAllPages => 'Tutte le pagine';

  @override
  String get chromePrevPage => 'Pagina precedente';

  @override
  String get chromeNextPage => 'Pagina successiva';

  @override
  String get chromePinPages => 'Fissa accanto alla pagina';

  @override
  String get chromeUnpinPages => 'Sblocca le pagine';

  @override
  String chromePageIndicator(String current, int total) {
    return '$current / $total';
  }

  @override
  String get chromePageShort => 'Pagina';

  @override
  String get chromeAddPage => 'Aggiungi pagina';

  @override
  String get chromeSymbols => 'Simboli';

  @override
  String get chromeExport => 'Esporta';

  @override
  String get chromeMore => 'Altro';

  @override
  String get chromeInsert => 'Inserisci';

  @override
  String get chromeToolPen => 'Penna · P';

  @override
  String get chromeToolHighlighter => 'Evidenziatore';

  @override
  String get chromeToolEraser => 'Gomma · E';

  @override
  String get chromeToolLasso => 'Lasso · L';

  @override
  String get chromeToolText => 'Testo · T';

  @override
  String get chromeToolLaser => 'Laser';

  @override
  String get chromeToolPan => 'Mano · H';

  @override
  String get chromeDragToMoveBar => 'Trascina per spostare la barra';

  @override
  String get chromeHoldForOptions =>
      'Tieni premuto o clic destro per le opzioni';

  @override
  String chromeQuickPen(int n) {
    return 'Penna rapida $n';
  }

  @override
  String get chromeAutoShape => 'Auto-forma';

  @override
  String get chromeLabelPen => 'Penna';

  @override
  String get chromeLabelBallpoint => 'Penna a sfera';

  @override
  String get chromeLabelBrush => 'Pennello';

  @override
  String get chromeLabelCalligraphy => 'Calligrafia';

  @override
  String get chromeLabelEraser => 'Gomma';

  @override
  String get chromeLabelLasso => 'Lasso';

  @override
  String get chromeLabelText => 'Testo';

  @override
  String get chromeLabelShape => 'Forma';

  @override
  String get chromeLabelImage => 'Immagine';

  @override
  String get chromeLabelPan => 'Mano';

  @override
  String get chromeColorSection => 'Colore';

  @override
  String get chromeColorEditHint => 'Tieni premuto un colore per cambiarlo';

  @override
  String get chromeRecentColors => 'Recenti';

  @override
  String get chromeThicknessSection => 'Spessore';

  @override
  String chromeThicknessPx(String value) {
    return '$value px';
  }

  @override
  String get chromePreview => 'Anteprima';

  @override
  String get chromeModeSection => 'Modalità';

  @override
  String get chromeEraserPerArea => 'Per area';

  @override
  String get chromeEraserPerStroke => 'Per tratto';

  @override
  String get chromeSizeSection => 'Dimensione';

  @override
  String get chromePresetOverwrite => 'Sovrascrivi con corrente';

  @override
  String get chromePresetReset => 'Ripristina predefinita';

  @override
  String get chromeNoPages => 'Nessuna pagina';

  @override
  String chromePrevPageTooltip(int number) {
    return 'Pagina precedente $number. Tocca per tornare indietro';
  }

  @override
  String chromePageOfChapterTooltip(int number, int globalNumber) {
    return 'Pagina $number del capitolo · pagina $globalNumber del taccuino';
  }

  @override
  String chromePageTooltip(int number) {
    return 'Pagina $number';
  }

  @override
  String get chromeHexLabel => 'Esadecimale';

  @override
  String get chromeCancel => 'Annulla';

  @override
  String get chromeApply => 'Applica';

  @override
  String get pmCreateChapterFirst => 'Crea prima almeno un capitolo.';

  @override
  String pmDeletePagesConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminare $count pagine?',
      one: 'Eliminare 1 pagina?',
    );
    return '$_temp0';
  }

  @override
  String get pmActionCannotBeUndone =>
      'Questa azione non può essere annullata.';

  @override
  String get pmCancel => 'Annulla';

  @override
  String get pmDelete => 'Elimina';

  @override
  String pmSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selezionate',
      one: '1 selezionata',
    );
    return '$_temp0';
  }

  @override
  String get pmGoToPageTooltip => 'Vai alla pagina…';

  @override
  String get pmAddPage => 'Aggiungi pagina';

  @override
  String get pmClose => 'Chiudi';

  @override
  String get pmNewChapter => 'Nuovo capitolo';

  @override
  String get pmChapterNameHint => 'Nome capitolo';

  @override
  String pmPageDeleted(int number) {
    return 'Pagina $number eliminata';
  }

  @override
  String get pmUndo => 'Annulla';

  @override
  String get pmAssignChapter => 'Assegna capitolo';

  @override
  String get pmRename => 'Rinomina';

  @override
  String get pmRenameChapter => 'Rinomina capitolo';

  @override
  String get pmDeleteChapter => 'Elimina capitolo';

  @override
  String pmDeleteChapterConfirm(String title) {
    return 'Eliminare \"$title\"? Le pagine al suo interno resteranno ma senza capitolo.';
  }

  @override
  String get pmGoToPage => 'Vai alla pagina';

  @override
  String pmPageRangeHint(int max) {
    return '1–$max';
  }

  @override
  String get pmGo => 'Vai';

  @override
  String get pmOk => 'OK';

  @override
  String get pmInsertBefore => 'Inserisci prima';

  @override
  String get pmInsertAfter => 'Inserisci dopo';

  @override
  String get pmDuplicate => 'Duplica';

  @override
  String get pmMoveTo => 'Sposta a pagina…';

  @override
  String get pmMove => 'Sposta';

  @override
  String get pmMoveToPage => 'Sposta a pagina';

  @override
  String get pmChapterEllipsis => 'Capitolo…';

  @override
  String get pmCorruptAssetTooltip =>
      'Asset corrotto sul server (troncato). Ri-importa il PDF originale per recuperare';

  @override
  String get pmLoadingImageTooltip => 'Caricamento immagine dal server…';

  @override
  String get tedInsertTextTitle => 'Inserisci testo';

  @override
  String get tedEditTextTitle => 'Modifica testo';

  @override
  String get tedBoldTooltip => 'Grassetto (Ctrl+B)';

  @override
  String get tedItalicTooltip => 'Corsivo (Ctrl+I)';

  @override
  String get tedUnderlineTooltip => 'Sottolineato (Ctrl+U)';

  @override
  String get tedStrikethroughTooltip => 'Barrato';

  @override
  String get tedAlignLeft => 'Sinistra';

  @override
  String get tedAlignCenter => 'Centro';

  @override
  String get tedAlignRight => 'Destra';

  @override
  String get tedWriteHereHint => 'Scrivi qui…';

  @override
  String get tedCancel => 'Annulla';

  @override
  String get tedInsert => 'Inserisci';

  @override
  String get cropTitle => 'Ritaglia immagine';

  @override
  String get cropCancel => 'Annulla';

  @override
  String get cropConfirm => 'Ritaglia';

  @override
  String get imgFontSmaller => 'Testo più piccolo';

  @override
  String get imgFontLarger => 'Testo più grande';

  @override
  String get imgCrop => 'Ritaglia';

  @override
  String get imgCopy => 'Copia';

  @override
  String get imgUnlock => 'Sblocca';

  @override
  String get imgLock => 'Blocca';

  @override
  String get imgDelete => 'Elimina';

  @override
  String get imgDeselect => 'Deseleziona';

  @override
  String get imgMoreActions => 'Altre azioni';

  @override
  String get imgBringToFront => 'In primo piano';

  @override
  String get imgSendToBack => 'Dietro a tutto';

  @override
  String get imgComment => 'Commento';

  @override
  String get imgFlipHChecked => 'Rifletti H ✓';

  @override
  String get imgFlipH => 'Rifletti H';

  @override
  String get imgCut => 'Taglia';

  @override
  String get syncOkTooltip => 'Sincronizzato';

  @override
  String get syncPendingTooltip => 'In sincronia…';

  @override
  String get syncOfflineTooltip => 'Offline';

  @override
  String get syncConflictTooltip => 'Conflitto';

  @override
  String get confDecideLater => 'Decidi più tardi';

  @override
  String confTitlePageDeletedElsewhere(int pageNumber) {
    return 'Pagina $pageNumber eliminata altrove';
  }

  @override
  String confTitleConflictPage(int pageNumber) {
    return 'Conflitto: pagina $pageNumber';
  }

  @override
  String get confDeletionExplainer =>
      'Hai modificato questa pagina, ma un altro dispositivo l\'ha eliminata. Vuoi mantenerla o eliminarla?';

  @override
  String get confKeepPage => 'Mantieni la pagina';

  @override
  String get confLocalYours => 'Locale (tuo)';

  @override
  String get confRemoteOtherDevice => 'Remoto (altro dispositivo)';

  @override
  String get confKeepAllLocal => 'Tieni tutti locali';

  @override
  String get confAcceptAllRemote => 'Accetta tutti remoti';

  @override
  String confProgressIndicator(int current, int total, num decided) {
    String _temp0 = intl.Intl.pluralLogic(
      decided,
      locale: localeName,
      other: '$decided decisi',
      one: '$decided deciso',
    );
    return '$current / $total  ($_temp0)';
  }

  @override
  String get confApplyChoices => 'Applica scelte';

  @override
  String confDecidedProgress(int decided, num total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'decisi',
      one: 'deciso',
    );
    return '$decided/$total $_temp0';
  }

  @override
  String get confJumpToConflict => 'Vai al conflitto';

  @override
  String confJumpDecidedCount(int decided, int total) {
    return '$decided/$total decisi';
  }

  @override
  String confJumpItemPage(int pageNumber) {
    return 'Pag. $pageNumber';
  }

  @override
  String confJumpItemPageWithChapter(int pageNumber, String chapterName) {
    return 'Pag. $pageNumber · $chapterName';
  }

  @override
  String get confDismissDialogTitle => 'Annullare?';

  @override
  String get confDismissDialogBody =>
      'Le scelte non applicate verranno perse. La versione locale verrà mantenuta.';

  @override
  String get confContinue => 'Continua';

  @override
  String get confCancel => 'Annulla';

  @override
  String get confModifiedJustNow => 'Adesso';

  @override
  String confModifiedMinutesAgo(int minutes) {
    return '$minutes min fa';
  }

  @override
  String confModifiedHoursAgo(num hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours ore fa',
      one: '$hours ora fa',
    );
    return '$_temp0';
  }

  @override
  String get confDeletePage => 'Elimina la pagina';

  @override
  String get confAsOnOtherDevice => 'Come sull\'altro dispositivo';

  @override
  String get symNewLibraryTitle => 'Nuova libreria';

  @override
  String get symNewLibraryHint => 'Inserisci il nome della libreria';

  @override
  String get symRenameLibraryTitle => 'Rinomina libreria';

  @override
  String get symNewNameHint => 'Nuovo nome';

  @override
  String get symDeleteLibraryTitle => 'Elimina libreria';

  @override
  String symDeleteLibraryConfirm(String name) {
    return 'Elimina \"$name\" e tutti i suoi simboli?';
  }

  @override
  String get symCancel => 'Annulla';

  @override
  String get symDelete => 'Elimina';

  @override
  String get symRenameSymbolTitle => 'Rinomina simbolo';

  @override
  String get symPanelTitle => 'Librerie simboli';

  @override
  String get symNoLibraries => 'Nessuna libreria';

  @override
  String get symNew => 'Nuova';

  @override
  String get symSelectLibrary => 'Seleziona una libreria';

  @override
  String get symNoSymbolsHint =>
      'Nessun simbolo\nSeleziona elementi con il lazo e premi ✚';

  @override
  String get symLassoSaveHint =>
      'Seleziona elementi con il lazo → ✚ per salvare nella libreria attiva';

  @override
  String get symRename => 'Rinomina';

  @override
  String get symInsert => 'Inserisci';

  @override
  String get symOk => 'OK';

  @override
  String get rcbBannerTitle => 'Modifiche da un altro dispositivo';

  @override
  String get rcbSeeDetails => 'Vedi dettagli';

  @override
  String get rcbDismiss => 'Ignora';

  @override
  String get rcbIncomingChanges => 'Modifiche in arrivo';

  @override
  String get rcbTapPageHint => 'Tocca una pagina per applicare e andare lì';

  @override
  String rcbNewImagesCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nuove immagini',
      one: '1 nuova immagine',
    );
    return '$_temp0';
  }

  @override
  String get rcbKeepMine => 'Mantieni i miei';

  @override
  String get rcbApplyAll => 'Applica tutto';

  @override
  String get rcbBadgeNew => 'NUOVA';

  @override
  String get rcbBadgeModified => 'MODIFICATA';

  @override
  String rcbPageTitle(int pageNumber) {
    return 'Pagina $pageNumber';
  }

  @override
  String get rcbContentUpdated => 'Contenuto aggiornato';

  @override
  String rcbSummaryModifiedPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pag. modificate',
      one: '$count pag. modificata',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryNewPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nuove',
      one: '$count nuova',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryImages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count immagini',
      one: '$count immagine',
    );
    return '$_temp0';
  }

  @override
  String get rcbChangesDetected => 'Cambiamenti rilevati';

  @override
  String get nbUntitled => 'Senza titolo';

  @override
  String get nbDefaultChapterTitle => 'Capitolo 1';

  @override
  String get nbOpeningNotebook => 'Apertura taccuino…';

  @override
  String get nbDownloadingNotebook => 'Scaricamento taccuino…';

  @override
  String get nbNotOnDeviceYet => 'Non è ancora su questo dispositivo.';

  @override
  String get nbNoLocalCopyOffline =>
      'Nessuna copia locale di questo taccuino, e non sei connesso a un server per scaricarlo.';

  @override
  String get nbServerDown =>
      'Il server non risponde: questo taccuino non si può scaricare adesso. Riprova quando torna raggiungibile.';

  @override
  String nbHalfUploaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine di questo taccuino non sono ancora caricate',
      one: 'Una pagina di questo taccuino non è ancora caricata',
    );
    return '$_temp0. Aprilo sul dispositivo dove lo hai scritto e lascialo finire.';
  }

  @override
  String nbOpenFailed(String error) {
    return 'Impossibile aprire: $error';
  }

  @override
  String get nbSortModifiedDesc => 'Modificati (più recenti)';

  @override
  String get nbSortModifiedAsc => 'Modificati (meno recenti)';

  @override
  String get nbSortTitleAsc => 'Titolo A→Z';

  @override
  String get nbSortTitleDesc => 'Titolo Z→A';

  @override
  String get nbSortCreatedDesc => 'Creati (più recenti)';

  @override
  String get nbSortCreatedAsc => 'Creati (meno recenti)';

  @override
  String get nbSortColorGroup => 'Colore copertina';

  @override
  String cvFormatTooNew(int fileVersion, int supportedVersion) {
    return 'Questo taccuino usa un formato più recente (v$fileVersion, supportato: v$supportedVersion). Aggiorna AbelNotes per aprirlo.';
  }

  @override
  String get setLanguageSystem => 'Sistema';

  @override
  String get setLanguageEnglish => 'English';

  @override
  String get setLanguageSpanish => 'Español';

  @override
  String get onbAppName => 'AbelNotes';

  @override
  String get setAboutAppName => 'AbelNotes';

  @override
  String get chromeLabelHighlighter => 'Evidenziatore';

  @override
  String get chromeLabelLaser => 'Laser';

  @override
  String get importSourceTitle => 'Importa nella libreria';

  @override
  String get importSourceNotebook => 'Taccuino .abelnote';

  @override
  String get importSourceObsidian => 'Vault Obsidian';

  @override
  String get importSourceObsidianHint => 'Cartella con file Markdown';

  @override
  String get importSourceNotion => 'Export Notion';

  @override
  String get importSourceNotionHint => 'File .zip (Markdown e CSV)';

  @override
  String get importPhaseScanning => 'Analisi sorgente…';

  @override
  String importPhaseParsing(int current, int total) {
    return 'Lettura file $current di $total';
  }

  @override
  String importPhasePaginating(int current, int total) {
    return 'Impaginazione capitolo $current di $total';
  }

  @override
  String get importPhasePackaging => 'Creazione taccuino…';

  @override
  String get importCancel => 'Annulla';

  @override
  String get importCancelled => 'Importazione annullata';

  @override
  String importReportTitle(int count) {
    return '$count avvisi durante l\'import';
  }

  @override
  String get importReportCopy => 'Copia';

  @override
  String get importReportClose => 'Chiudi';

  @override
  String get importSourceOneNote => 'File OneNote';

  @override
  String get importSourceOneNoteHint => 'Sezione .one o taccuino .onetoc2';

  @override
  String get importSourceSamsung => 'File Samsung Notes';

  @override
  String get importSourceSamsungHint =>
      'Nota .sdocx (in Samsung Notes: Salva come file)';

  @override
  String get importSourceSquid => 'File di Squid Notes';

  @override
  String get importSourceSquidHint =>
      'Note .squidnote, anche più di una insieme; aggiungi notes.manifest per tenere le cartelle come tag';

  @override
  String get libImportInviteTitle => 'Hai appunti in un\'altra app?';

  @override
  String get libImportInviteBody =>
      'Portali qui. Gli originali restano come sono.';

  @override
  String get libImportInviteLater => 'Non ora';

  @override
  String get setOpenSourceLicenses => 'Licenze open source';

  @override
  String get setOpenSourceLicensesSub =>
      'Componenti di terze parti inclusi nell\'app';

  @override
  String get csBackToContent => 'Torna al contenuto';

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
  String get qlTrashDeletedNow => 'Eliminato adesso';

  @override
  String qlTrashDeletedMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminato $count minuti fa',
      one: 'Eliminato $count minuto fa',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminato $count ore fa',
      one: 'Eliminato $count ora fa',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminato $count giorni fa',
      one: 'Eliminato $count giorno fa',
    );
    return '$_temp0';
  }

  @override
  String get qlAdvancedLocalOnly =>
      'Questi strumenti di recupero servono solo quando è collegato un server o Google Drive.';

  @override
  String get qlNameRequired => 'Inserisci un nome';

  @override
  String get qlDuplicate => 'Duplica';

  @override
  String qlDuplicateTitle(String title) {
    return '$title (copia)';
  }

  @override
  String get qlDuplicated => 'Taccuino duplicato';

  @override
  String get qlDuplicateNoLocalCopy =>
      'Questo taccuino non è su questo dispositivo. Aprilo una volta per scaricarlo, poi duplicalo.';

  @override
  String get qlDeleteOrphanBody =>
      'Su questo dispositivo non resta nessuna copia di questo taccuino, quindi non si potrà ripristinare. Verrà rimosso dalla libreria.';

  @override
  String get qlDeletedNoTrash =>
      'Rimosso. Su questo dispositivo non c\'era nessuna copia, quindi nulla è finito nel cestino.';

  @override
  String get qlDeleteNeedsCopy =>
      'Questo taccuino non è su questo dispositivo e non è stato possibile scaricarlo per metterlo nel cestino. Non è stato eliminato nulla: riprova quando sei connesso.';

  @override
  String get qlOpenCorrupt =>
      'I dati di questo taccuino sono danneggiati e non si possono aprire.';

  @override
  String qlSearchNoResults(String query) {
    return 'Nessun taccuino corrisponde a “$query”.';
  }

  @override
  String get qcMouseSelectHint =>
      'Il mouse seleziona mentre è attiva una penna: per disegnare col mouse attivalo.';

  @override
  String get qcMouseDrawEnable => 'Disegna col mouse';

  @override
  String qiIssueRemoteImage(String arg) {
    return 'Immagine remota non scaricata: $arg';
  }

  @override
  String qiIssueImageNotFound(String arg) {
    return 'Immagine non trovata: $arg';
  }

  @override
  String qiIssueImageUnreadable(String arg) {
    return 'Immagine illeggibile: $arg';
  }

  @override
  String qiIssueAttachmentUnsupported(String arg) {
    return 'Allegato non supportato (solo immagini): $arg';
  }

  @override
  String qiIssueAttachmentTooLarge(String arg) {
    return 'Allegato troppo grande, saltato: $arg';
  }

  @override
  String qiIssueEmbedUnsupported(String arg) {
    return 'Incorporamento non importato (solo immagini e note): $arg';
  }

  @override
  String qiIssueNoteEmbedNotFound(String arg) {
    return 'Nota incorporata non trovata: $arg';
  }

  @override
  String qiIssueNoteEmbedSkipped(String arg) {
    return 'Nota incorporata non espansa (circolare o troppo annidata): $arg';
  }

  @override
  String get qiIssueFileUnreadable => 'File illeggibile';

  @override
  String qiIssueFileTooLarge(int count) {
    return 'File troppo grande ($count MB), saltato';
  }

  @override
  String get qiIssueEncodingFallback =>
      'Il testo non era UTF-8 valido: letto come Latin-1';

  @override
  String get qiIssueCsvUnreadable => 'Tabella illeggibile';

  @override
  String qiIssueZipEntryTooLarge(int count) {
    return 'Elemento dell\'archivio troppo grande ($count MB), saltato';
  }

  @override
  String qiIssueZipTotalTooLarge(int count) {
    return 'Il contenuto dell\'archivio supera $count MB: i file restanti sono stati saltati';
  }

  @override
  String qiIssueHiddenFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count note in cartelle nascoste sono state saltate',
      one: '1 nota in una cartella nascosta è stata saltata',
    );
    return '$_temp0';
  }

  @override
  String qiIssueTooManyChapters(int count) {
    return '$count capitoli: valuta di importare le sottocartelle separatamente';
  }

  @override
  String qiIssuePagesTruncated(int count) {
    return 'Nota troncata dopo $count pagine';
  }

  @override
  String qiIssueOneNoteSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementi non supportati saltati',
      one: '1 elemento non supportato saltato',
    );
    return '$_temp0';
  }

  @override
  String get qiIssueSquidPageUnreadable => 'Impossibile leggere una pagina';

  @override
  String get qiIssueSquidPdfUnavailable =>
      'Impossibile aprire il PDF, le sue pagine restano su carta bianca';

  @override
  String get qiIssueSquidTemplateUnavailable =>
      'Impossibile disegnare il modello, le sue pagine restano su carta bianca';

  @override
  String qiIssueSquidSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementi non supportati (forme) saltati',
      one: '1 elemento non supportato (forma) saltato',
    );
    return '$_temp0';
  }

  @override
  String get qiErrNoMarkdown =>
      'Nessun file Markdown (.md) nella cartella scelta';

  @override
  String get qiErrNoNotionContent =>
      'Lo zip non contiene file .md o .csv: serve un export Notion «Markdown e CSV»';

  @override
  String get qiErrNothingImportable => 'Nessun contenuto importabile';

  @override
  String get qiErrZipUnreadable =>
      'Il file zip è danneggiato o non è un archivio valido';

  @override
  String get qiErrNoOneNotePages => 'Nessuna pagina importabile in questo file';

  @override
  String get qiErrUnexpected => 'errore imprevisto';

  @override
  String qiOneNoteSection(int n) {
    return 'Sezione $n';
  }

  @override
  String get qiOneNotePage => 'Pagina';

  @override
  String get qiPdfNotPdf => 'Questo file non è un PDF valido';

  @override
  String get qiPdfCorrupt =>
      'Questo PDF è danneggiato o incompleto e non può essere letto';

  @override
  String get qiPdfEmpty => 'Questo PDF non contiene pagine';

  @override
  String get qiPdfUnsupported =>
      'Questo PDF usa una protezione o una funzione non supportata';

  @override
  String get qiPdfPasswordCancelled =>
      'Importazione annullata: password non fornita';

  @override
  String get qiPdfImportFailed => 'Impossibile importare il PDF';

  @override
  String get qiPdfPasswordTitle => 'PDF protetto da password';

  @override
  String get qiPdfPasswordBody =>
      'Inserisci la password per importare questo PDF.';

  @override
  String get qiPdfPasswordHint => 'Password';

  @override
  String get qiPdfPasswordWrong => 'Password errata, riprova';

  @override
  String get qiPdfPasswordOpen => 'Apri';

  @override
  String qiPdfPageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Il PDF ha $count pagine.',
      one: 'Il PDF ha 1 pagina.',
    );
    return '$_temp0';
  }

  @override
  String qiPdfStartOutOfRange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Il PDF ha $count pagine. Inizio fuori range.',
      one: 'Il PDF ha 1 pagina. Inizio fuori range.',
    );
    return '$_temp0';
  }

  @override
  String get qsReauthBanner =>
      'Il server non accetta più il tuo accesso. Le modifiche restano al sicuro su questo dispositivo e si sincronizzeranno dopo il nuovo accesso.';

  @override
  String get qsDriveReauthBanner =>
      'Google Drive chiede di accedere di nuovo. Le modifiche sono al sicuro su questo dispositivo e si sincronizzano appena accedi.';

  @override
  String get qsBrowserStorageFull =>
      'Il browser non ha più spazio per salvare: le ultime modifiche potrebbero andare perse ricaricando la pagina. Esporta i taccuini o libera spazio.';

  @override
  String get qsReauthAction => 'Accedi di nuovo';

  @override
  String qsDeletedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count taccuini sono stati eliminati su un altro dispositivo. Le tue copie restano solo qui.',
      one:
          '$count taccuino è stato eliminato su un altro dispositivo. La tua copia resta solo qui.',
    );
    return '$_temp0';
  }

  @override
  String get qsDeletedElsewhereHint =>
      'Tieni premuto un taccuino e scegli \"Torna a sincronizzare questo taccuino\" per caricarlo di nuovo.';

  @override
  String get qsRefreshTooltip => 'Aggiorna dal server';

  @override
  String get qsResumeSyncPending =>
      'Server non raggiungibile. Questo taccuino verrà caricato appena torna disponibile.';

  @override
  String get qsResumeSyncUploaded =>
      'Caricato. Questo taccuino si sincronizza di nuovo.';

  @override
  String get qsNoServerConnected => 'Nessun server collegato.';

  @override
  String get qsLoginWrongCredentials =>
      'Il server ha rifiutato nome utente o password.';

  @override
  String get qsLoginNotAServer =>
      'Nessun server Nextcloud o WebDAV trovato a questo indirizzo. Controlla l\'URL.';

  @override
  String get qsLoginUnreachable =>
      'Impossibile raggiungere il server. Controlla l\'indirizzo e la connessione.';

  @override
  String get qsLoginThrottled =>
      'Troppi tentativi. Il server chiede di attendere un po\' prima di riprovare.';

  @override
  String get qsLoginServerError =>
      'Il server ha restituito un errore. Riprova più tardi.';

  @override
  String get quPenNoMonitor => 'Nessun monitor attivo rilevato.';

  @override
  String get quPenNoDevice => 'Nessun dispositivo penna trovato.';

  @override
  String get quPenBadGeometry => 'Geometria del desktop non valida.';

  @override
  String quPenToolMissing(String tool) {
    return '$tool non trovato.';
  }

  @override
  String quPenToolFailed(String tool) {
    return '$tool ha restituito un errore.';
  }

  @override
  String get quDiffStrokes => 'Tratti';

  @override
  String get quDiffImages => 'Immagini';

  @override
  String get quDiffShapes => 'Forme';

  @override
  String get quDiffTexts => 'Testi';

  @override
  String get quDefaultChapter => 'Capitolo 1';

  @override
  String qtNeedsOpenToUpload(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count taccuini sono cambiati anche altrove: $names',
      one: '«$names» è cambiato anche altrove',
    );
    return '$_temp0';
  }

  @override
  String get qtNeedsOpenToUploadHint =>
      'Apri per unire e caricare le tue modifiche.';

  @override
  String get qtResumeSyncNeedsOpen =>
      'Il taccuino si sincronizza di nuovo. Aprilo per unire le modifiche fatte su un altro dispositivo.';

  @override
  String libImportSuccessMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Importati $count taccuini',
      one: 'Importato $count taccuino',
    );
    return '$_temp0';
  }

  @override
  String libImportBatchSummary(int imported, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: '$imported taccuini importati',
      one: '1 taccuino importato',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '$failed file non riusciti',
      one: '1 file non riuscito',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get pgtTitlePages => 'Pagine';

  @override
  String pgtEyebrow(String notebook, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '1 pagina',
    );
    return '$notebook · $_temp0';
  }

  @override
  String get pgtSelect => 'Seleziona';

  @override
  String get pgtSelectPages => 'Seleziona pagine';

  @override
  String get pgtAll => 'Tutte';

  @override
  String get pgtNone => 'Nessuna';

  @override
  String get pgtDone => 'Fine';

  @override
  String get pgtNoChapter => 'Nessun capitolo';

  @override
  String get pgtCopy => 'Copia';

  @override
  String get pgtMove => 'Sposta';

  @override
  String get pgtTagMoving => 'in spostamento';

  @override
  String get pgtHintPlaceMove =>
      'Tocca una pagina per metterle dopo di essa, o il suo bordo sinistro per metterle prima. Non cambia nulla finché non confermi.';

  @override
  String get pgtHintPlaceCopy =>
      'Tocca una pagina per incollare dopo di essa, o il suo bordo sinistro per incollare prima.';

  @override
  String get pgtMoveHere => 'Sposta qui';

  @override
  String get pgtPasteHere => 'Incolla qui';

  @override
  String get pgtMoveShort => 'Sposta';

  @override
  String get pgtPasteShort => 'Incolla';

  @override
  String pgtPasteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '1 pagina',
    );
    return 'Incolla $_temp0';
  }

  @override
  String pgtPasteCountShort(int count) {
    return 'Incolla $count';
  }

  @override
  String get pgtThisNotebook => 'Questo taccuino';

  @override
  String get pgtAnotherNotebook => 'Altro taccuino…';

  @override
  String pgtMoveToNb(String notebook) {
    return 'Sposta in $notebook';
  }

  @override
  String pgtPasteIntoNb(String notebook) {
    return 'Incolla in $notebook';
  }

  @override
  String get pgtPosStart => 'All\'inizio';

  @override
  String pgtPosAfter(int page) {
    return 'Dopo la pagina $page';
  }

  @override
  String get pgtPosEnd => 'In fondo';

  @override
  String pgtPosChapterEnd(String chapter) {
    return 'Fine di $chapter';
  }

  @override
  String get pgtChapterMenuHead => 'Capitolo per le pagine';

  @override
  String pgtTrayMoving(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine · in spostamento',
      one: '1 pagina · in spostamento',
    );
    return '$_temp0';
  }

  @override
  String pgtTrayCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine · copiate',
      one: '1 pagina · copiata',
    );
    return '$_temp0';
  }

  @override
  String get pgtSavedShort => 'Salvato';

  @override
  String get pgtSavedLong =>
      'Salvato su questo dispositivo. Resta anche dopo la chiusura dell\'app.';

  @override
  String pgtFrom(String notebook) {
    return 'da $notebook';
  }

  @override
  String pgtFromChapter(String notebook, String chapter) {
    return 'da $notebook › $chapter';
  }

  @override
  String pgtFromSeveral(String notebook) {
    return 'da $notebook › più capitoli';
  }

  @override
  String pgtSourceDeleted(String notebook) {
    return '$notebook è stato eliminato, queste pagine ora sono una copia';
  }

  @override
  String get pgtTrayOptions => 'Opzioni degli appunti';

  @override
  String get pgtCancelMove => 'Annulla spostamento';

  @override
  String get pgtCancelMoveHint => 'Le pagine non sono mai state rimosse';

  @override
  String get pgtClearTray => 'Svuota gli appunti';

  @override
  String get pgtChooseWhere => 'Scegli dove, in Pagine';

  @override
  String get pgtChooseWhereHint =>
      'Apre le pagine di questo taccuino, pronte per incollare gli appunti';

  @override
  String pgtOpenSource(String notebook) {
    return 'Apri $notebook';
  }

  @override
  String get pgtOpenSourceHint => 'Da dove vengono queste pagine';

  @override
  String get pgtUndo => 'Annulla';

  @override
  String get pgtShow => 'Mostra';

  @override
  String pgtChooserTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '1 pagina',
    );
    return 'Sposta $_temp0 in…';
  }

  @override
  String get pgtRecent => 'Recenti';

  @override
  String get pgtChooserEmpty =>
      'Non ci sono altri taccuini su questo dispositivo.';

  @override
  String get pgtBrowseLibrary => 'Sfoglia la libreria';

  @override
  String pgtNbPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '1 pagina',
    );
    return '$_temp0';
  }

  @override
  String pgtNbChapters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capitoli',
      one: '1 capitolo',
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
      other: '$count pagine',
      one: '1 pagina',
    );
    return 'Scegli un taccuino in cui spostare $_temp0. Tocca una copertina o usa il suo menu …';
  }

  @override
  String pgtLibHintPaste(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '1 pagina',
    );
    return 'Scegli un taccuino in cui incollare $_temp0. Tocca una copertina o usa il suo menu …';
  }

  @override
  String pgtBadgeMoving(int count) {
    return '$count in spostamento';
  }

  @override
  String pgtCardMoveHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '1 pagina',
    );
    return 'Sposta qui $_temp0';
  }

  @override
  String pgtCardPasteHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '1 pagina',
    );
    return 'Incolla qui $_temp0';
  }

  @override
  String get pgtWhereStart => 'all\'inizio';

  @override
  String pgtWhereAfter(int page) {
    return 'dopo la pagina $page';
  }

  @override
  String get pgtWhereEnd => 'in fondo';

  @override
  String pgtWhereChapterEnd(String chapter) {
    return 'in fondo a $chapter';
  }

  @override
  String pgtToastCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copiate $count pagine. Apri un taccuino per incollare.',
      one: 'Copiata 1 pagina. Apri un taccuino per incollare.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastCopiedSkipped(int count, int skipped) {
    return 'Copiate $count pagine; $skipped non ancora caricate sono state saltate.';
  }

  @override
  String pgtToastMoveReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count pagine pronte da spostare. Non cambia nulla finché non confermi.',
      one: '1 pagina pronta da spostare. Non cambia nulla finché non confermi.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoveReadySkipped(int count, int skipped) {
    return '$count pagine pronte da spostare; $skipped non ancora caricate sono state saltate. Non cambia nulla finché non confermi.';
  }

  @override
  String pgtToastMoveCancelled(int count, String notebook) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Spostamento annullato. $count pagine restano in $notebook.',
      one: 'Spostamento annullato. 1 pagina resta in $notebook.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastTrayCleared => 'Appunti svuotati';

  @override
  String pgtToastPasted(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Incollate $count pagine in $notebook, $where',
      one: 'Incollata 1 pagina in $notebook, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoved(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Spostate $count pagine in $notebook, $where',
      one: 'Spostata 1 pagina in $notebook, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastDuplicated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Duplicate $count pagine',
      one: 'Duplicata 1 pagina',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndone => 'Annullato';

  @override
  String pgtToastTooMany(int max) {
    return 'Negli appunti ci stanno al massimo $max pagine. Selezionane di meno.';
  }

  @override
  String get pgtToastNothing =>
      'Queste pagine non sono ancora pronte (in caricamento). Riprova tra un momento.';

  @override
  String get pgtToastTrayNotSaved =>
      'Impossibile salvare gli appunti su questo dispositivo. Andranno persi alla chiusura dell\'app.';

  @override
  String get pgtToastPagesGone =>
      'Queste pagine non sono più in questo taccuino.';

  @override
  String get pgtToastTrayDamaged =>
      'Gli appunti salvati sono incompleti, non è stato incollato nulla.';

  @override
  String get pgtToastDestFailed =>
      'Impossibile salvare le pagine incollate. Non è cambiato nulla.';

  @override
  String get pgtToastDestUnavailable =>
      'Questo taccuino non si può modificare ora. Non è cambiato nulla.';

  @override
  String pgtToastSourceFailed(String notebook) {
    return 'Le pagine sono state aggiunte, ma non si sono potute rimuovere da $notebook. Ora sono in entrambi i taccuini; le pagine negli appunti sono diventate una copia.';
  }

  @override
  String pgtToastMoveResumed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Completato lo spostamento di $count pagine rimasto a metà.',
      one: 'Completato lo spostamento di 1 pagina rimasto a metà.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndoFailed =>
      'Impossibile annullare. Controlla i due taccuini.';

  @override
  String get csTapUndone => 'Annullato';

  @override
  String get csTapRedone => 'Ripristinato';

  @override
  String get setSectionModules => 'Moduli';

  @override
  String get setModulesIntro =>
      'Funzioni opzionali. Una funzione spenta non occupa memoria, e le pagine che l\'hanno usata restano intatte.';

  @override
  String get modStatusReady => 'Pronto';

  @override
  String get modStatusLoading => 'Caricamento…';

  @override
  String get modStatusUnavailable => 'Modello non installato';

  @override
  String get modStatusDisabled => 'Disattivato';

  @override
  String modMeta(String version, String license) {
    return 'Versione $version · licenza $license';
  }

  @override
  String modAssetLicense(String license) {
    return 'Modello: $license';
  }

  @override
  String get modBeta => 'Beta';

  @override
  String get modBetaHint => 'Gratis finché è in prova';

  @override
  String get modOnDevice =>
      'Un piccolo modello che gira sul tuo dispositivo. Non viene inviato nulla.';

  @override
  String get modCircuitsName => 'Riconoscimento circuiti';

  @override
  String get modCircuitsDesc =>
      'Riconosce il circuito disegnato a mano selezionato e lo ridisegna con simboli e fili puliti. Controlla il risultato: qualche componente può essere sbagliato.';

  @override
  String get modMathInkName => 'Riconoscimento formule';

  @override
  String get modMathInkDesc =>
      'Riconosce la formula scritta a mano selezionata e la trasforma in LaTeX modificabile. Controlla il risultato: qualche simbolo può essere sbagliato.';

  @override
  String get modTextInkName => 'Scrittura a mano in testo';

  @override
  String get modTextInkDesc =>
      'Trasforma la scrittura a mano selezionata in testo digitato, e le formule che contiene in LaTeX. Solo alfabeto latino. Controlla il risultato: qualche parola può essere sbagliata.';

  @override
  String get csRecognizeMathFailed => 'Nessuna formula riconosciuta';

  @override
  String get mathEditTitle => 'Modifica formula';

  @override
  String get mathCopyLatex => 'Copia LaTeX';

  @override
  String get mathLatexCopied => 'LaTeX copiato';

  @override
  String get mathEditHint => 'Codice LaTeX';

  @override
  String get mathEditInvalid => 'Formula non valida';

  @override
  String get csRecognizeCircuit => 'Riconosci circuito';

  @override
  String get csRecognizeCircuitFailed => 'Nessun circuito riconosciuto';

  @override
  String get csRecognizeBusy => 'Riconoscimento…';

  @override
  String get csRecognizeModelMissing =>
      'Modello di riconoscimento non caricato';

  @override
  String get csRecognizeNoInk => 'Nessun tratto nella selezione';

  @override
  String get csRecognizeError => 'Errore nel riconoscimento';

  @override
  String get csRecognizeImageMissing => 'Immagine non ancora caricata';

  @override
  String get csRecognize => 'Riconosci';

  @override
  String get csRecognizedAsFormula => 'Riconosciuto come formula';

  @override
  String get csRecognizedAsText => 'Riconosciuto come testo';

  @override
  String get csRecognizedAsCircuit => 'Riconosciuto come circuito';

  @override
  String get csRecognizeChange => 'Cambia';

  @override
  String get csRecognizeAs => 'Riconosci come';

  @override
  String get csRecognizeAsFormula => 'Formula';

  @override
  String get csRecognizeAsCircuit => 'Circuito';

  @override
  String get csRecognizeAsText => 'Testo';

  @override
  String get csRecognizeDrawing => 'Sembra un disegno: niente da riconoscere';

  @override
  String csRecognizeModuleOff(String module) {
    return '$module è disattivato: attivalo in Impostazioni > Moduli';
  }

  @override
  String get imgConvertToInk => 'Converti in tratti';

  @override
  String get csPhotoInkBusy => 'Lettura della scrittura…';

  @override
  String get csPhotoInkFailed => 'Nessuna scrittura trovata nell\'immagine';

  @override
  String shareImportTitle(String name) {
    return 'Importa $name';
  }

  @override
  String shareImportTitleMany(int count) {
    return 'Importa $count file';
  }

  @override
  String get shareImportNewNotebookHint =>
      'Ogni pagina del PDF diventa una pagina';

  @override
  String get shareImportAddTo => 'Aggiungi a un taccuino';

  @override
  String get shareImportDefaultTitle => 'Importato';

  @override
  String shareImportWhere(String notebook) {
    return 'Dove in «$notebook»?';
  }

  @override
  String shareImportEndOf(String chapter) {
    return 'In fondo a «$chapter»';
  }

  @override
  String get shareImportNewChapterHint => 'Dopo l\'ultimo capitolo';

  @override
  String get shareImportAtEnd => 'In fondo al taccuino';

  @override
  String get csOpenBeside => 'Apri accanto';

  @override
  String get csOpenBesideSub => 'Consulta un altro taccuino mentre scrivi';

  @override
  String get csCloseBeside => 'Chiudi il taccuino accanto';

  @override
  String get refPickTitle => 'Taccuino da aprire accanto';

  @override
  String get refNoOthers => 'Non ci sono altri taccuini.';

  @override
  String get refLoadFailed =>
      'Impossibile aprire questo taccuino. Se non è su questo dispositivo serve la connessione.';

  @override
  String get refZoomIn => 'Ingrandisci';

  @override
  String get refZoomOut => 'Riduci';

  @override
  String get refSwapSides => 'Scambia i lati';

  @override
  String get winMirrorBanner =>
      'Sola lettura: questo taccuino è aperto anche nell\'altra finestra. Si aggiorna da solo.';

  @override
  String get winOpenElsewhere =>
      'Questo taccuino è aperto in un\'altra finestra. Chiudilo lì e riprova.';

  @override
  String get winOpenNewWindow => 'Apri in una nuova finestra';

  @override
  String get winOpenNewWindowSub =>
      'Leggi una pagina su un altro schermo mentre scrivi qui';

  @override
  String get libDropHint => 'Rilascia per importare';

  @override
  String get libDropUnsupported =>
      'Questi file non si possono importare. Prova con PDF, immagini, taccuini, OneNote, Notion o una cartella Obsidian.';

  @override
  String get csDropHint => 'Rilascia per inserire qui';

  @override
  String get csDropUnsupported =>
      'Qui si possono inserire solo immagini e PDF.';

  @override
  String get donScreenTitle => 'Campioni da donare';

  @override
  String get donScreenIntro =>
      'Tocca un campione per correggerlo o scartarlo se non corrisponde a quello che hai scritto. Niente lascia questo browser finché non premi Invia: le app AbelNotes non inviano mai la scrittura, solo questa pagina.';

  @override
  String get donPrivacy => 'Informativa sulla privacy';

  @override
  String get donSentHeader => 'Le tue donazioni';

  @override
  String donAcceptedTotal(int count) {
    return 'Campioni accettati: $count';
  }

  @override
  String get donKeepCode =>
      'Conserva i codici di ricevuta: senza, una donazione non si può trovare, controllare né cancellare.';

  @override
  String donConsentGiven(String date) {
    return 'Consenso dato il $date.';
  }

  @override
  String donConsentGivenRepublish(String date) {
    return 'Consenso dato il $date, anche alla pubblicazione in un dataset.';
  }

  @override
  String get donWithdraw => 'Revoca';

  @override
  String donWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Consenso revocato e $count donazioni cancellate.',
      one: 'Consenso revocato e 1 donazione cancellata.',
      zero: 'Consenso revocato.',
    );
    return '$_temp0';
  }

  @override
  String donWithdrawFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Consenso revocato, ma $count donazioni non sono ancora state cancellate. Riprova con i loro pulsanti Cancella.',
      one:
          'Consenso revocato, ma 1 donazione non è ancora stata cancellata. Riprova con il suo pulsante Cancella.',
    );
    return '$_temp0';
  }

  @override
  String get donWithdrawTitle => 'Revocare il consenso?';

  @override
  String get donWithdrawBody =>
      'Ogni donazione elencata qui viene cancellata dall\'archivio e dai prossimi addestramenti. Un modello già addestrato con esse resta com\'è. Prima del prossimo invio il consenso ti verrà chiesto di nuovo.';

  @override
  String donQueueSummary(int toReview, int reviewed) {
    return 'Da controllare: $toReview · Controllati: $reviewed';
  }

  @override
  String donSendCount(int count) {
    return 'Invia ($count)';
  }

  @override
  String donSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count campioni inviati',
      one: '1 campione inviato',
    );
    return '$_temp0';
  }

  @override
  String get donDeleteTitle => 'Cancellare questa donazione?';

  @override
  String get donDeleteBody =>
      'I suoi campioni vengono tolti dall\'archivio e dai prossimi addestramenti. Un modello già addestrato con essi resta com\'è.';

  @override
  String get donDelete => 'Cancella';

  @override
  String get donDeleted => 'Donazione cancellata';

  @override
  String donParts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count componenti',
      one: '1 componente',
    );
    return '$_temp0';
  }

  @override
  String get donReviewed => 'Controllato';

  @override
  String get donToReviewShort => 'Da controllare';

  @override
  String donStatusAccepted(int count) {
    return '$count accettati';
  }

  @override
  String get donStatusRejected => 'non accettata';

  @override
  String get donStatusInReview => 'in revisione';

  @override
  String donSamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count campioni',
      one: '1 campione',
    );
    return '$_temp0';
  }

  @override
  String get donCopyCode => 'Copia codice';

  @override
  String get donCodeCopied => 'Codice copiato';

  @override
  String get donErrOffline => 'Server non raggiungibile. Riprova più tardi.';

  @override
  String get donErrBusy =>
      'Troppi invii in questo momento. Riprova tra un minuto.';

  @override
  String get donErrFull => 'Limite di oggi raggiunto. Riprova domani.';

  @override
  String get donErrRefused => 'Il server ha rifiutato i campioni.';

  @override
  String get donErrNotFound => 'Donazione non trovata.';

  @override
  String get donErrServer => 'Errore del server. Riprova più tardi.';

  @override
  String get donConsentTitle => 'Prima di inviare';

  @override
  String get donConsentWhat =>
      'Cosa viene inviato: i tratti di penna di ogni campione (posizioni, tempi relativi e pressione) e cosa rappresenta (i componenti del circuito o la formula). Nessun account, nome o identificativo del dispositivo, e niente dai tuoi appunti.';

  @override
  String get donConsentWhy =>
      'AbelNotes li usa per addestrare e valutare il riconoscimento sul dispositivo, perché impari una scrittura come la tua. Non vengono resi pubblici se non spunti l\'ultima casella. Non scrivere firme, nomi o altro che identifichi te o altre persone.';

  @override
  String get donConsentReceipt =>
      'Ogni invio dà un codice di ricevuta, salvato in questo browser: con quel codice puoi cancellare la donazione quando vuoi. Revocare il consenso qui cancella tutte le donazioni elencate.';

  @override
  String get donConsentController =>
      'Chi è responsabile di questi dati, per quanto tempo sono conservati e quali sono i tuoi diritti: vedi l\'informativa sulla privacy.';

  @override
  String get donConsentTrain =>
      'Acconsento che AbelNotes usi questi campioni per addestrare i suoi modelli di riconoscimento.';

  @override
  String get donConsentAge =>
      'Ho almeno 16 anni e l\'età per dare il consenso nel mio paese (18 in India).';

  @override
  String get donConsentRepublish =>
      'AbelNotes può anche pubblicarli in un dataset (facoltativo).';

  @override
  String get donConsentRepublishNote =>
      'Una volta pubblicato un dataset, le copie fatte da altri non si possono ritirare: la revoca ferma solo le pubblicazioni future.';

  @override
  String get donReviewTitle => 'Controlla il campione';

  @override
  String get donReset => 'Ripristina';

  @override
  String get donNoParts =>
      'Nessun componente rimasto. Scarta il campione, o aggiungi un componente trascinando un riquadro.';

  @override
  String get donReviewHint =>
      'Tocca un componente per correggerlo o toglierlo. Trascina un riquadro attorno a un componente mancante per aggiungerlo. Pizzica o usa la rotella per ingrandire.';

  @override
  String get donDiscard => 'Scarta';

  @override
  String get donMarkReviewed => 'È corretto';

  @override
  String get donPickSymbol => 'Che componente è?';

  @override
  String get donRemovePart => 'Togli questo componente';

  @override
  String get donFitView => 'Adatta alla vista';

  @override
  String get symResistor => 'Resistore';

  @override
  String get symCapacitor => 'Condensatore';

  @override
  String get symCapacitorPolarized => 'Condensatore polarizzato';

  @override
  String get symInductor => 'Induttore';

  @override
  String get symDiode => 'Diodo';

  @override
  String get symVoltageDc => 'Generatore di tensione continua';

  @override
  String get symVoltageAc => 'Generatore di tensione alternata';

  @override
  String get symBattery => 'Batteria';

  @override
  String get symCurrentSource => 'Generatore di corrente';

  @override
  String get symBjt => 'Transistor BJT';

  @override
  String get symFet => 'Transistor FET';

  @override
  String get symOpamp => 'Amplificatore operazionale';

  @override
  String get symIc => 'Circuito integrato';

  @override
  String get symTransformer => 'Trasformatore';

  @override
  String get symSwitch => 'Interruttore';

  @override
  String get symGnd => 'Massa';

  @override
  String get symVss => 'Alimentazione (VCC/VSS)';

  @override
  String get symJunction => 'Nodo';

  @override
  String get symCrossover => 'Incrocio senza contatto';

  @override
  String get symTerminal => 'Terminale';

  @override
  String get symArrow => 'Freccia';

  @override
  String get symText => 'Testo';

  @override
  String get donEmptyGuided =>
      'Ancora nessun campione. Scrivi qualche formula o simbolo e li ritrovi qui.';

  @override
  String get donFormulaHintGuided =>
      'Hai scritto questa formula su richiesta. Se hai scritto altro, correggi il LaTeX o scarta il campione.';

  @override
  String get donLatexLabel => 'LaTeX';

  @override
  String get donLatexEmpty => 'Manca il LaTeX';

  @override
  String get donLatexTooLong => 'Troppo lungo: al massimo 1000 caratteri';

  @override
  String get donLatexNotAscii =>
      'Solo caratteri semplici: al posto di lettere accentate o simboli usa i comandi LaTeX';

  @override
  String get donLatexInvalid =>
      'Non è LaTeX valido: controlla le parentesi graffe e i comandi';

  @override
  String get donGuidedTitle => 'Scrivi per AbelNotes';

  @override
  String get donGuidedIntro =>
      'Scrivi quello che vedi, come lo scriveresti nei tuoi appunti, per aiutare il riconoscimento di AbelNotes a imparare una scrittura come la tua. Le app AbelNotes non inviano mai la tua scrittura: le donazioni partono solo da questa pagina. I campioni restano in questo browser finché non li controlli e premi Invia.';

  @override
  String get donGuidedFormulas => 'Formule';

  @override
  String get donGuidedCircuits => 'Simboli di circuito';

  @override
  String get donGuidedWriteFormula => 'Scrivi questa formula';

  @override
  String get donGuidedDrawSymbol => 'Disegna solo il simbolo, con fili corti';

  @override
  String get donGuidedWriteText => 'Scrivi questa etichetta';

  @override
  String get donGuidedPadHint => 'Scrivi qui con la penna, il dito o il mouse';

  @override
  String get donGuidedUndo => 'Annulla tratto';

  @override
  String get donGuidedClear => 'Cancella tutto';

  @override
  String get donGuidedSkip => 'Salta';

  @override
  String get donGuidedNext => 'Avanti';

  @override
  String donGuidedReview(int count) {
    return 'Rivedi e invia ($count)';
  }

  @override
  String get donGuidedFull =>
      'La coda è piena: invia o scarta qualche campione prima.';

  @override
  String get donGuidedTabTitle => 'Contribuisci · AbelNotes';

  @override
  String get srchSection => 'Nelle tue note';

  @override
  String get srchLikely => 'Forse qui, scrittura poco chiara';

  @override
  String srchHitsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count risultati nelle note',
      one: '$count risultato nelle note',
    );
    return '$_temp0';
  }

  @override
  String srchPageN(int page) {
    return 'Pagina $page';
  }

  @override
  String srchShowMore(int count) {
    return 'Mostra altri $count';
  }

  @override
  String get srchIndexing => 'Indicizzazione delle note…';

  @override
  String srchNoMatch(String query) {
    return 'Nessuna nota contiene “$query”.';
  }

  @override
  String get findHint => 'Trova nel taccuino…';

  @override
  String get findInNotebook => 'Trova nel taccuino';

  @override
  String get findShort => 'Trova';

  @override
  String get findInNotebookSub => 'Testo, formule e PDF';

  @override
  String findCount(int current, int total) {
    return '$current di $total';
  }

  @override
  String get findNone => 'Nessun risultato';

  @override
  String get findPrevious => 'Risultato precedente (Maiusc+Invio)';

  @override
  String get findNext => 'Risultato successivo (Invio)';

  @override
  String get findClose => 'Chiudi (Esc)';

  @override
  String get scanNotes => 'Scansiona appunti';

  @override
  String get scanNotesSub => 'Fotocamera o immagine, carta o lavagna';

  @override
  String get scanSearching => 'Cerco il foglio';

  @override
  String get scanHoldStill => 'Tieni fermo';

  @override
  String get scanTooDark => 'Troppo buio: accendi la luce';

  @override
  String get scanGlare => 'Riflesso: inclina un po\' il telefono';

  @override
  String get scanReady => 'Foglio trovato';

  @override
  String get scanReadyTap => 'Foglio trovato: tocca per scattare';

  @override
  String get scanBoardFills =>
      'La lavagna riempie la vista: tocca per scattare';

  @override
  String get scanPaper => 'Carta';

  @override
  String get scanBoard => 'Lavagna';

  @override
  String get scanAuto => 'Scatto automatico';

  @override
  String get scanAutoShort => 'Auto';

  @override
  String get scanAutoOn => 'sì';

  @override
  String get scanAutoOff => 'no';

  @override
  String get scanTorch => 'Luce';

  @override
  String get scanPickPicture => 'Scegli un\'immagine';

  @override
  String get scanCapture => 'Scatta';

  @override
  String get scanClose => 'Chiudi';

  @override
  String get scanCameraDenied =>
      'Accesso alla fotocamera negato. Puoi consentirlo nelle impostazioni o scegliere un\'immagine.';

  @override
  String get scanCameraMissing =>
      'Nessuna fotocamera disponibile. Puoi scegliere un\'immagine.';

  @override
  String get scanEdges => 'Bordi';

  @override
  String get scanResult => 'Risultato';

  @override
  String get scanDragCorners => 'Trascina gli angoli sui bordi del foglio';

  @override
  String get scanNoSheet =>
      'Nessun foglio trovato: trascina gli angoli sui suoi bordi';

  @override
  String get scanWholePicture => 'Immagine intera';

  @override
  String get scanFindSheet => 'Trova il foglio';

  @override
  String get scanRotate => 'Ruota';

  @override
  String get scanLookScan => 'Scansione';

  @override
  String get scanLookOriginal => 'Originale';

  @override
  String get scanInsert => 'Inserisci immagine';

  @override
  String get scanAsInk => 'Converti in tratti';

  @override
  String get scanRetake => 'Rifai';

  @override
  String get scanNext => 'Avanti';

  @override
  String get scanWorking => 'Raddrizzo il foglio…';

  @override
  String get scanReadFailed => 'Impossibile leggere l\'immagine';

  @override
  String get qcHandHint =>
      'Con la Mano le dita spostano la pagina. Tocca la penna per scrivere col dito.';

  @override
  String get qcHandHintAction => 'Usa la penna';

  @override
  String libDefaultNotebookTitle(int n) {
    return 'Taccuino $n';
  }

  @override
  String get chromeFingerMovesTooltip => 'Il dito sposta la pagina';

  @override
  String get chromeFingerWritesTooltip => 'Il dito scrive';

  @override
  String get onbSubtitle =>
      'Formule in LaTeX pulito, circuiti in schemi ordinati.';

  @override
  String get onbStartWriting => 'Inizia a scrivere';

  @override
  String get onbHaveCloud => 'Hai già appunti nel cloud?';

  @override
  String get onbNextcloudPill => 'Nextcloud';

  @override
  String get libStarterNotebookTitle => 'Il mio taccuino';

  @override
  String get backupNudgeTitle =>
      'Metti al sicuro i tuoi appunti: collega Drive o Nextcloud';

  @override
  String get supportTitle => 'Sostieni AbelNotes';

  @override
  String get supportNudge => 'Ti piace AbelNotes?';

  @override
  String get supportNotNow => 'Non ora';

  @override
  String get supportNudgeHint => 'Da 3 \$ al mese, o una volta sola';

  @override
  String get supportUsesTitle => 'Cosa copre il tuo contributo';

  @override
  String get supportUseApple =>
      'L\'iscrizione annuale ad Apple, per pubblicare AbelNotes su iPad';

  @override
  String get supportUseServers => 'Il sito, la web app e i suoi server';

  @override
  String get supportUseTime => 'Il tempo per nuove funzioni e correzioni';

  @override
  String get supportNudgeOpen => 'Sostieni su GitHub';

  @override
  String get supportFactOpen => 'Open source';

  @override
  String get supportFactYours => 'I tuoi dati restano tuoi';

  @override
  String get supportFactNoAds => 'Nessuna pubblicità';

  @override
  String get supportNudgeBody =>
      'È gratis e lo resterà. Un progetto indipendente, sviluppato nel tempo libero: un piccolo contributo aiuta a continuare e a portarlo su iPad.';

  @override
  String get supportAboutBody =>
      'È gratis e lo resterà. Un progetto indipendente, sviluppato nel tempo libero: un piccolo contributo aiuta a continuare.';

  @override
  String get supportThanks => 'Grazie per il tuo sostegno ad AbelNotes!';

  @override
  String get setRateOnPlay => 'Valuta su Google Play';

  @override
  String get setRateOnPlaySub =>
      'Una recensione aiuta altre persone a trovare AbelNotes.';

  @override
  String get setRateOnPlayAction => 'Valuta';

  @override
  String get setAboutOfflineFoss =>
      'Funziona offline; la sincronia con Nextcloud o WebDAV è facoltativa.';

  @override
  String get backupNudgeTitleFoss =>
      'Metti al sicuro i tuoi appunti: collega Nextcloud o WebDAV';

  @override
  String get qlAdvancedLocalOnlyFoss =>
      'Questi strumenti di recupero servono solo quando è collegato un server.';

  @override
  String get qcStylusSwitched => 'Ora il dito sposta la pagina';

  @override
  String get qcStylusOnlyHint =>
      'Il dito sposta la pagina, scrive solo la penna';

  @override
  String get qcStylusKeepFinger => 'Scrivi col dito';

  @override
  String get qcRecognizeHint =>
      'Cerchia una formula o un circuito con il lazo, poi tocca Riconosci.';

  @override
  String get csRecognizeNothingFound =>
      'Niente da riconoscere nella selezione.';

  @override
  String get syncLocalOnlyExplain =>
      'Salvato solo su questo dispositivo. Collega un cloud nelle Impostazioni per sincronizzarlo.';

  @override
  String get syncKeptLocalExplain =>
      'Tenuto solo su questo dispositivo: la sincronizzazione è spenta per questo taccuino.';

  @override
  String get libNewNotebookSub => 'Pagine, come un quaderno';

  @override
  String get libNewSketchSub => 'Un foglio senza fine';

  @override
  String get e2eTitle => 'Crittografia end-to-end';

  @override
  String get e2eOffDesc =>
      'Disattivata. Chi gestisce il server può leggere i tuoi appunti.';

  @override
  String get e2eOnDesc =>
      'Attiva. Gli appunti vengono cifrati sui tuoi dispositivi prima dell\'invio: solo chi ha la passphrase può leggerli.';

  @override
  String get e2eCheckingDesc => 'Controllo del server…';

  @override
  String get e2eLockedDesc =>
      'Questa libreria è cifrata. Sbloccala su questo dispositivo per sincronizzare.';

  @override
  String e2eMigratingDesc(int done, int total) {
    return 'Cifratura della libreria: $done di $total file';
  }

  @override
  String e2eDisablingDesc(int done, int total) {
    return 'Rimozione della cifratura: $done di $total file';
  }

  @override
  String get e2ePendingDesc => 'Cifratura della libreria…';

  @override
  String get e2ePassHint =>
      'Puoi continuare a scrivere. Se chiudi l\'app, alla riapertura riprende da dove era arrivata. La sincronizzazione riparte alla fine.';

  @override
  String get e2ePassWaiting =>
      'In pausa: alcuni file non sono ancora stati copiati. Riprova da sola, non si perde niente.';

  @override
  String get e2eMissingDesc =>
      'Questa libreria era crittografata, ma il file delle chiavi non è più sul server. La sincronizzazione è in pausa, così niente viene caricato in chiaro.';

  @override
  String get e2eMissingGo => 'Sincronizza senza crittografia';

  @override
  String get e2eMissingBody =>
      'Continua solo se hai disattivato tu la crittografia o cancellato tu la libreria sul server. Le note verranno caricate in una forma che il server può leggere.';

  @override
  String get e2eShareNote =>
      'La crittografia è attiva, ma questo PDF resta leggibile sul tuo server finché non revochi il link.';

  @override
  String get e2eTrashTitle =>
      'La libreria è cifrata. Manca un passo, tocca a te.';

  @override
  String get e2eTrashBody =>
      'Le vecchie copie leggibili possono essere ancora nel cestino del server (Nextcloud lo conserva 30 giorni, se non cambiato). Prima apri qualche taccuino su un altro dispositivo, poi svuota il cestino sul server: non si può annullare.';

  @override
  String get e2eTrashDone => 'Fatto, nascondi';

  @override
  String get e2eTurnOn => 'Attiva';

  @override
  String get e2eUnlock => 'Sblocca';

  @override
  String get e2eChangePassphrase => 'Cambia passphrase';

  @override
  String get e2eNewRecovery => 'Nuova chiave di recupero';

  @override
  String get e2eTurnOff => 'Disattiva';

  @override
  String get e2eForget => 'Dimentica su questo dispositivo';

  @override
  String get e2eIntroTitle => 'Cifrare la libreria?';

  @override
  String get e2eIntroBody =>
      'Taccuini, immagini, PDF e nomi delle cartelle vengono cifrati sui tuoi dispositivi. Il server conserva solo file che non può leggere.\n\nPrima aggiorna AbelNotes su tutti i dispositivi che usi: le versioni precedenti non aprono una libreria cifrata.\n\nSe perdi sia la passphrase sia la chiave di recupero, nessuno potrà recuperare i tuoi appunti dal server.\n\nDurante la cifratura il server tiene entrambe le copie: serve spazio libero pari a circa tutta la libreria.';

  @override
  String get e2eContinue => 'Continua';

  @override
  String get e2ePassphraseTitle => 'Scegli una passphrase';

  @override
  String get e2ePassphraseHint =>
      'Almeno 10 caratteri. Qualche parola scollegata funziona bene.';

  @override
  String get e2ePassphrase => 'Passphrase';

  @override
  String get e2ePassphraseRepeat => 'Ripeti la passphrase';

  @override
  String get e2ePassphraseShort => 'Almeno 10 caratteri.';

  @override
  String get e2ePassphraseMismatch => 'Le due passphrase sono diverse.';

  @override
  String get e2eRecoveryTitle => 'La tua chiave di recupero';

  @override
  String get e2eRecoveryBody =>
      'Conservala in un posto sicuro, lontano da questo dispositivo. Apre la libreria se dimentichi la passphrase. Viene mostrata solo ora.';

  @override
  String get e2eCopy => 'Copia';

  @override
  String get e2eCopied => 'Copiata';

  @override
  String get e2eRecoveryConfirm =>
      'Scrivi gli ultimi 4 caratteri per confermare che l\'hai salvata';

  @override
  String get e2eRecoveryWrong => 'Non sono gli ultimi 4 caratteri.';

  @override
  String get e2eStart => 'Cifra';

  @override
  String get e2eUnlockTitle => 'Sblocca la libreria cifrata';

  @override
  String get e2eUnlockBody =>
      'Inserisci la passphrase, o la chiave di recupero, scelta quando è stata attivata la cifratura.';

  @override
  String get e2eUseRecovery => 'Usa la chiave di recupero';

  @override
  String get e2eUsePassphrase => 'Usa la passphrase';

  @override
  String get e2eRecoveryKey => 'Chiave di recupero';

  @override
  String get e2eWrongSecret => 'Non apre questa libreria.';

  @override
  String get e2eTurnOffTitle => 'Disattivare la cifratura?';

  @override
  String get e2eTurnOffBody =>
      'Ogni file sul server viene riscritto in chiaro e il server potrà di nuovo leggere i tuoi appunti.';

  @override
  String get e2eForgetTitle => 'Dimenticare la chiave su questo dispositivo?';

  @override
  String get e2eForgetBody =>
      'Questo dispositivo smette di sincronizzare finché non lo sblocchi di nuovo. La libreria resta cifrata.';

  @override
  String get e2eNewPassphraseTitle => 'Nuova passphrase';

  @override
  String get e2eDone => 'Fatto';

  @override
  String get e2eLockedBanner =>
      'Questa libreria è cifrata: sbloccala per sincronizzare.';

  @override
  String get e2eElsewhereMigratingDesc =>
      'La crittografia viene attivata da un altro dispositivo. La sincronizzazione è in pausa finché non termina, poi sblocca questo dispositivo.';

  @override
  String get e2eElsewhereDisablingDesc =>
      'La crittografia viene disattivata da un altro dispositivo. La sincronizzazione è in pausa finché non termina.';

  @override
  String get e2eDisablingPendingDesc => 'Rimozione della crittografia…';

  @override
  String e2eFailed(String error) {
    return 'Impossibile completare: $error';
  }

  @override
  String get vaultOn => 'Anche le note su questo dispositivo sono cifrate.';

  @override
  String vaultWorking(int done, int total) {
    return 'Cifratura delle note su questo dispositivo: $done file su $total. Puoi continuare a lavorare.';
  }

  @override
  String get vaultPending =>
      'Alcuni file su questo dispositivo non sono ancora cifrati. AbelNotes riproverà da solo.';

  @override
  String get vaultNoKeyring =>
      'Le note su questo dispositivo non sono cifrate: il sistema non offre un posto sicuro per la chiave.';

  @override
  String get vaultWeb => 'La copia tenuta in questo browser non è cifrata.';

  @override
  String get vaultLockedTitle => 'Le tue note sono bloccate';

  @override
  String get vaultLockedBody =>
      'Le note su questo dispositivo sono cifrate e il sistema non ha dato la chiave ad AbelNotes. Inserisci la passphrase della libreria, oppure sblocca il portachiavi di sistema e riprova.';

  @override
  String get vaultLockedNoCard =>
      'Le note su questo dispositivo sono cifrate e il sistema non ha dato la chiave ad AbelNotes. Sblocca il portachiavi di sistema e riprova.';

  @override
  String get vaultStillLocked => 'La chiave non è ancora disponibile.';

  @override
  String get vaultRetry => 'Riprova';

  @override
  String get vaultSetAside => 'Inizia senza queste note';

  @override
  String get vaultSetAsideBody =>
      'I file cifrati restano in una cartella separata su questo dispositivo e AbelNotes parte vuoto. Ciò che è sul server si può scaricare di nuovo. Le modifiche mai caricate restano illeggibili senza la chiave.';

  @override
  String get updateGateTitle => 'Aggiorna per continuare';

  @override
  String get updateGateBody =>
      'Questo aggiornamento risolve un problema importante. Le tue note restano dove sono.';

  @override
  String get updateGateButton => 'Aggiorna';

  @override
  String get updateNoticeReady => 'È pronta una nuova versione di AbelNotes.';

  @override
  String get updateNoticeRunning => 'Aggiornamento di AbelNotes…';

  @override
  String get flatpakUpdateInstalled =>
      'Aggiornamento installato. Riavvia AbelNotes per usarlo.';

  @override
  String get flatpakUpdateFailed =>
      'L\'aggiornamento non è riuscito. Prova dal gestore delle app o con flatpak update.';

  @override
  String get updateNoticeLater => 'Più tardi';

  @override
  String get webUpdateReload => 'Ricarica';

  @override
  String csExportIncomplete(int done, int total) {
    return 'Esportate $done pagine su $total. Le altre non si riescono a leggere su questo dispositivo.';
  }

  @override
  String csPdfImportIncomplete(int done, int total) {
    return 'Importate $done pagine del PDF su $total. Le altre non si riescono a leggere.';
  }

  @override
  String setExportLibraryPartial(int done, int total) {
    return 'Esportati $done taccuini su $total. Gli altri non sono su questo dispositivo e non si riescono a scaricare.';
  }

  @override
  String setTrashRestored(String title) {
    return '\"$title\" è di nuovo nella libreria.';
  }

  @override
  String get setTrashActionFailed =>
      'Qualcosa non ha funzionato con il cestino. Riprova.';

  @override
  String get webTabTitle => 'AbelNotes è aperto in un\'altra scheda';

  @override
  String get webTabBody =>
      'I tuoi appunti sono conservati in questo browser e ci può lavorare una scheda alla volta.';

  @override
  String get webTabUse => 'Usa qui';

  @override
  String get webTabSaving => 'Salvataggio nell\'altra scheda…';

  @override
  String get webTabRefused =>
      'L\'altra scheda ha ancora appunti che il browser non è riuscito a salvare. Torna lì e libera prima un po\' di spazio.';

  @override
  String whatsNewTitle(String version) {
    return 'Novità di AbelNotes $version';
  }

  @override
  String get whatsNewPages =>
      'Tocca il numero di pagina in un taccuino per vedere tutte le pagine. Su uno schermo largo puoi fissarle accanto alla pagina.';

  @override
  String whatsNewDarkPage(String name) {
    return '«$name» nel menu del taccuino: scrivi chiaro su scuro. Le note non cambiano.';
  }

  @override
  String get whatsNewBigNotebooks =>
      'I taccuini grandi usano molta meno memoria.';

  @override
  String get whatsNewEncryptedDevice =>
      'Con la crittografia end-to-end attiva, ora gli appunti sono cifrati anche su questo dispositivo.';

  @override
  String get whatsNewSettings => 'Novità';

  @override
  String get whatsNewShow => 'Mostra';

  @override
  String get rvIntro => 'Tocca qualsiasi punto per correggerlo.';

  @override
  String get rvLeftOut => 'Tolto dal documento';

  @override
  String get rvAsPicture => 'Tieni come immagine';

  @override
  String get rvAsRead => 'Torna a quanto letto';

  @override
  String get rvStaysPicture => 'Resta un\'immagine';

  @override
  String get rvCircuitCode => 'Circuito, esportato come codice circuitikz';

  @override
  String get rvLeaveBody => 'Se esci ora perdi le correzioni.';

  @override
  String rvToCheck(int count) {
    return '$count da controllare';
  }
}
