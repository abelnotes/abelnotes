import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('ja'),
    Locale('pt'),
    Locale('ru'),
    Locale('zh')
  ];

  /// No description provided for @csPdfTextCopied.
  ///
  /// In it, this message translates to:
  /// **'Testo copiato'**
  String get csPdfTextCopied;

  /// No description provided for @csCopyFailed.
  ///
  /// In it, this message translates to:
  /// **'Copia non riuscita: {error}'**
  String csCopyFailed(String error);

  /// No description provided for @csCopy.
  ///
  /// In it, this message translates to:
  /// **'Copia'**
  String get csCopy;

  /// No description provided for @csSyncInProgress.
  ///
  /// In it, this message translates to:
  /// **'Sincronizzazione in corso…'**
  String get csSyncInProgress;

  /// No description provided for @csSaved.
  ///
  /// In it, this message translates to:
  /// **'Salvato!'**
  String get csSaved;

  /// No description provided for @csErrorGeneric.
  ///
  /// In it, this message translates to:
  /// **'Errore: {error}'**
  String csErrorGeneric(String error);

  /// No description provided for @csSelectionCopied.
  ///
  /// In it, this message translates to:
  /// **'Selezione copiata'**
  String get csSelectionCopied;

  /// No description provided for @csSelectionCut.
  ///
  /// In it, this message translates to:
  /// **'Selezione tagliata'**
  String get csSelectionCut;

  /// No description provided for @csShortcutsTitle.
  ///
  /// In it, this message translates to:
  /// **'Scorciatoie tastiera'**
  String get csShortcutsTitle;

  /// No description provided for @csShortcutGroupGeneral.
  ///
  /// In it, this message translates to:
  /// **'Generale'**
  String get csShortcutGroupGeneral;

  /// No description provided for @csSaveNow.
  ///
  /// In it, this message translates to:
  /// **'Salva ora'**
  String get csSaveNow;

  /// No description provided for @csShortcutUndo.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get csShortcutUndo;

  /// No description provided for @csShortcutRedo.
  ///
  /// In it, this message translates to:
  /// **'Ripeti'**
  String get csShortcutRedo;

  /// No description provided for @csSelectAll.
  ///
  /// In it, this message translates to:
  /// **'Seleziona tutto'**
  String get csSelectAll;

  /// No description provided for @csShortcutResetZoom.
  ///
  /// In it, this message translates to:
  /// **'Azzera zoom'**
  String get csShortcutResetZoom;

  /// No description provided for @csShortcutDeselect.
  ///
  /// In it, this message translates to:
  /// **'Deseleziona / annulla'**
  String get csShortcutDeselect;

  /// No description provided for @csShortcutFullScreen.
  ///
  /// In it, this message translates to:
  /// **'Schermo intero'**
  String get csShortcutFullScreen;

  /// No description provided for @csShortcutThisGuide.
  ///
  /// In it, this message translates to:
  /// **'Questa guida'**
  String get csShortcutThisGuide;

  /// No description provided for @csShortcutGroupClipboard.
  ///
  /// In it, this message translates to:
  /// **'Appunti'**
  String get csShortcutGroupClipboard;

  /// No description provided for @csShortcutCopySelection.
  ///
  /// In it, this message translates to:
  /// **'Copia selezione'**
  String get csShortcutCopySelection;

  /// No description provided for @csShortcutCutSelection.
  ///
  /// In it, this message translates to:
  /// **'Taglia selezione'**
  String get csShortcutCutSelection;

  /// No description provided for @csPaste.
  ///
  /// In it, this message translates to:
  /// **'Incolla'**
  String get csPaste;

  /// No description provided for @csShortcutDuplicateSelection.
  ///
  /// In it, this message translates to:
  /// **'Duplica selezione'**
  String get csShortcutDuplicateSelection;

  /// No description provided for @csShortcutKeyDeleteBackspace.
  ///
  /// In it, this message translates to:
  /// **'Canc / Backspace'**
  String get csShortcutKeyDeleteBackspace;

  /// No description provided for @csShortcutDeleteElementOrSelection.
  ///
  /// In it, this message translates to:
  /// **'Elimina elemento o selezione'**
  String get csShortcutDeleteElementOrSelection;

  /// No description provided for @csShortcutGroupTools.
  ///
  /// In it, this message translates to:
  /// **'Strumenti'**
  String get csShortcutGroupTools;

  /// No description provided for @csToolPen.
  ///
  /// In it, this message translates to:
  /// **'Penna'**
  String get csToolPen;

  /// No description provided for @csToolBrush.
  ///
  /// In it, this message translates to:
  /// **'Pennello'**
  String get csToolBrush;

  /// No description provided for @csToolEraser.
  ///
  /// In it, this message translates to:
  /// **'Gomma'**
  String get csToolEraser;

  /// No description provided for @csToolLasso.
  ///
  /// In it, this message translates to:
  /// **'Lasso'**
  String get csToolLasso;

  /// No description provided for @csToolHand.
  ///
  /// In it, this message translates to:
  /// **'Mano / sposta'**
  String get csToolHand;

  /// No description provided for @csToolText.
  ///
  /// In it, this message translates to:
  /// **'Testo'**
  String get csToolText;

  /// No description provided for @csToolShape.
  ///
  /// In it, this message translates to:
  /// **'Forma'**
  String get csToolShape;

  /// No description provided for @csClose.
  ///
  /// In it, this message translates to:
  /// **'Chiudi'**
  String get csClose;

  /// No description provided for @csUnsavedChangesTitle.
  ///
  /// In it, this message translates to:
  /// **'Modifiche non salvate'**
  String get csUnsavedChangesTitle;

  /// No description provided for @csLocalSaveFailed.
  ///
  /// In it, this message translates to:
  /// **'Non riesco a salvare su questo dispositivo. Riprovo da solo: non chiudere l\'app.'**
  String get csLocalSaveFailed;

  /// No description provided for @csLocalSaveFailedNoSpace.
  ///
  /// In it, this message translates to:
  /// **'Spazio esaurito su questo dispositivo: le ultime modifiche non sono salvate. Libera spazio, riprovo da solo.'**
  String get csLocalSaveFailedNoSpace;

  /// No description provided for @csUnsavedLocalBody.
  ///
  /// In it, this message translates to:
  /// **'Le ultime modifiche non sono salvate su questo dispositivo. Se esci ora le perdi.'**
  String get csUnsavedLocalBody;

  /// No description provided for @csPreviewBanner.
  ///
  /// In it, this message translates to:
  /// **'Anteprima di «{name}»: non è nella tua libreria e niente viene salvato.'**
  String csPreviewBanner(String name);

  /// No description provided for @csPreviewBannerOwned.
  ///
  /// In it, this message translates to:
  /// **'Anteprima di «{name}»: ne hai già una copia in libreria, qui non viene salvato niente.'**
  String csPreviewBannerOwned(String name);

  /// No description provided for @csPreviewAdd.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi alla libreria'**
  String get csPreviewAdd;

  /// No description provided for @csPreviewAddCopy.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi come copia'**
  String get csPreviewAddCopy;

  /// No description provided for @csPreviewOpenMine.
  ///
  /// In it, this message translates to:
  /// **'Apri la mia copia'**
  String get csPreviewOpenMine;

  /// No description provided for @libOpenAfterClose.
  ///
  /// In it, this message translates to:
  /// **'Chiudi il taccuino aperto per vedere «{name}».'**
  String libOpenAfterClose(String name);

  /// No description provided for @csRetrySave.
  ///
  /// In it, this message translates to:
  /// **'Riprova'**
  String get csRetrySave;

  /// No description provided for @csDiscard.
  ///
  /// In it, this message translates to:
  /// **'Scarta'**
  String get csDiscard;

  /// No description provided for @csCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get csCancel;

  /// No description provided for @csSave.
  ///
  /// In it, this message translates to:
  /// **'Salva'**
  String get csSave;

  /// No description provided for @csOpeningLink.
  ///
  /// In it, this message translates to:
  /// **'Apertura link…'**
  String get csOpeningLink;

  /// No description provided for @csCannotOpenLink.
  ///
  /// In it, this message translates to:
  /// **'Impossibile aprire il link'**
  String get csCannotOpenLink;

  /// No description provided for @csPdfRasterizing.
  ///
  /// In it, this message translates to:
  /// **'Rasterizzazione PDF in corso…'**
  String get csPdfRasterizing;

  /// No description provided for @csPdfImportProgress.
  ///
  /// In it, this message translates to:
  /// **'Importazione PDF: {done}/{total}'**
  String csPdfImportProgress(int done, int total);

  /// No description provided for @csPdfReadFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile leggere il PDF: nessuna pagina trovata'**
  String get csPdfReadFailed;

  /// No description provided for @csPdfImported.
  ///
  /// In it, this message translates to:
  /// **'PDF importato: {count, plural, one{{count} pagina} other{{count} pagine}}'**
  String csPdfImported(int count);

  /// No description provided for @csNoNotebookOpen.
  ///
  /// In it, this message translates to:
  /// **'Nessun taccuino aperto'**
  String get csNoNotebookOpen;

  /// No description provided for @csNoPages.
  ///
  /// In it, this message translates to:
  /// **'Nessuna pagina'**
  String get csNoPages;

  /// No description provided for @csRetrySync.
  ///
  /// In it, this message translates to:
  /// **'Riprova sync'**
  String get csRetrySync;

  /// No description provided for @csPagesRestoredBlank.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} pagina sostituita con una vuota} other{{count} pagine sostituite con pagine vuote}}'**
  String csPagesRestoredBlank(int count);

  /// No description provided for @csDeletePage.
  ///
  /// In it, this message translates to:
  /// **'Elimina pagina'**
  String get csDeletePage;

  /// No description provided for @csMissingDownloadingTitle.
  ///
  /// In it, this message translates to:
  /// **'Scarico la pagina {page}…'**
  String csMissingDownloadingTitle(int page);

  /// No description provided for @csMissingDownloadingBody.
  ///
  /// In it, this message translates to:
  /// **'Questa pagina non è ancora su questo dispositivo. È sul server: la sto scaricando e apparirà qui appena pronta.'**
  String get csMissingDownloadingBody;

  /// No description provided for @csMissingOfflineTitle.
  ///
  /// In it, this message translates to:
  /// **'Pagina {page} non ancora scaricata'**
  String csMissingOfflineTitle(int page);

  /// No description provided for @csMissingOfflineBody.
  ///
  /// In it, this message translates to:
  /// **'Questa pagina non è ancora su questo dispositivo e il server ora non risponde. Riprovo da solo: apparirà appena torna la connessione. Nel frattempo non viene modificato niente.'**
  String get csMissingOfflineBody;

  /// No description provided for @csMissingGoneTitle.
  ///
  /// In it, this message translates to:
  /// **'Pagina {page} mancante'**
  String csMissingGoneTitle(int page);

  /// No description provided for @csMissingGoneBody.
  ///
  /// In it, this message translates to:
  /// **'Il file di questa pagina non c\'è né su questo dispositivo né sul server. Se un altro dispositivo mostra ancora la pagina, aprila lì: verrà ricaricata sul server e tornerà anche qui.'**
  String get csMissingGoneBody;

  /// No description provided for @csMissingNoServerBody.
  ///
  /// In it, this message translates to:
  /// **'Il file di questa pagina non c\'è su questo dispositivo e il taccuino non è sincronizzato con un server.'**
  String get csMissingNoServerBody;

  /// No description provided for @csMissingPreviousPage.
  ///
  /// In it, this message translates to:
  /// **'Pagina precedente'**
  String get csMissingPreviousPage;

  /// No description provided for @csMissingLastResort.
  ///
  /// In it, this message translates to:
  /// **'Solo se sei sicuro che la pagina non esiste più da nessuna parte:'**
  String get csMissingLastResort;

  /// No description provided for @csMissingReplaceAction.
  ///
  /// In it, this message translates to:
  /// **'Sostituisci con pagina vuota'**
  String get csMissingReplaceAction;

  /// No description provided for @csMissingReplaceAll.
  ///
  /// In it, this message translates to:
  /// **'Sostituisci tutte ({count})'**
  String csMissingReplaceAll(int count);

  /// No description provided for @csMissingReplaceConfirmTitle.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Sostituire la pagina con una vuota?} other{Sostituire {count} pagine con pagine vuote?}}'**
  String csMissingReplaceConfirmTitle(int count);

  /// No description provided for @csMissingReplaceConfirmBody.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{La pagina vuota viene sincronizzata su tutti i dispositivi. Se l\'originale esiste ancora su un altro dispositivo, verrà sovrascritta.} other{Le pagine vuote vengono sincronizzate su tutti i dispositivi. Se gli originali esistono ancora su un altro dispositivo, verranno sovrascritti.}}'**
  String csMissingReplaceConfirmBody(int count);

  /// No description provided for @csMissingDeleteConfirmTitle.
  ///
  /// In it, this message translates to:
  /// **'Eliminare la pagina?'**
  String get csMissingDeleteConfirmTitle;

  /// No description provided for @csMissingDeleteConfirmBody.
  ///
  /// In it, this message translates to:
  /// **'La pagina viene tolta dal taccuino su tutti i dispositivi sincronizzati.'**
  String get csMissingDeleteConfirmBody;

  /// No description provided for @csSyncProgressCount.
  ///
  /// In it, this message translates to:
  /// **'Sincronizzazione {done}/{total}'**
  String csSyncProgressCount(int done, int total);

  /// No description provided for @csSyncing.
  ///
  /// In it, this message translates to:
  /// **'Sincronizzazione…'**
  String get csSyncing;

  /// No description provided for @csShapeRecognizedLabel.
  ///
  /// In it, this message translates to:
  /// **'Forma: {shape}'**
  String csShapeRecognizedLabel(String shape);

  /// No description provided for @csConfirmShapeSemantics.
  ///
  /// In it, this message translates to:
  /// **'Conferma forma riconosciuta'**
  String get csConfirmShapeSemantics;

  /// No description provided for @csConfirm.
  ///
  /// In it, this message translates to:
  /// **'Conferma'**
  String get csConfirm;

  /// No description provided for @csCancelShapeSemantics.
  ///
  /// In it, this message translates to:
  /// **'Annulla forma riconosciuta'**
  String get csCancelShapeSemantics;

  /// No description provided for @csTapToPlaceSymbol.
  ///
  /// In it, this message translates to:
  /// **'Tocca per posizionare: {name}'**
  String csTapToPlaceSymbol(String name);

  /// No description provided for @csCancelSymbolInsertSemantics.
  ///
  /// In it, this message translates to:
  /// **'Annulla inserimento simbolo'**
  String get csCancelSymbolInsertSemantics;

  /// No description provided for @csTapToPlaceCopy.
  ///
  /// In it, this message translates to:
  /// **'Tocca per posizionare la copia'**
  String get csTapToPlaceCopy;

  /// No description provided for @csCancelPasteSemantics.
  ///
  /// In it, this message translates to:
  /// **'Annulla incolla'**
  String get csCancelPasteSemantics;

  /// No description provided for @csNewPage.
  ///
  /// In it, this message translates to:
  /// **'Nuova pagina'**
  String get csNewPage;

  /// No description provided for @csImageCopied.
  ///
  /// In it, this message translates to:
  /// **'Immagine copiata'**
  String get csImageCopied;

  /// No description provided for @csImageCut.
  ///
  /// In it, this message translates to:
  /// **'Immagine tagliata'**
  String get csImageCut;

  /// No description provided for @csImageCommentTitle.
  ///
  /// In it, this message translates to:
  /// **'Commento immagine'**
  String get csImageCommentTitle;

  /// No description provided for @csAddCommentHint.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi un commento...'**
  String get csAddCommentHint;

  /// No description provided for @csRemove.
  ///
  /// In it, this message translates to:
  /// **'Rimuovi'**
  String get csRemove;

  /// No description provided for @csCut.
  ///
  /// In it, this message translates to:
  /// **'Taglia'**
  String get csCut;

  /// No description provided for @csDuplicate.
  ///
  /// In it, this message translates to:
  /// **'Duplica'**
  String get csDuplicate;

  /// No description provided for @csSelectionDuplicated.
  ///
  /// In it, this message translates to:
  /// **'Selezione duplicata'**
  String get csSelectionDuplicated;

  /// No description provided for @csChangeColor.
  ///
  /// In it, this message translates to:
  /// **'Cambia colore'**
  String get csChangeColor;

  /// No description provided for @csThickness.
  ///
  /// In it, this message translates to:
  /// **'Spessore'**
  String get csThickness;

  /// No description provided for @csDelete.
  ///
  /// In it, this message translates to:
  /// **'Elimina'**
  String get csDelete;

  /// No description provided for @csFingerWrites.
  ///
  /// In it, this message translates to:
  /// **'Scrivi col dito'**
  String get csFingerWrites;

  /// No description provided for @csMore.
  ///
  /// In it, this message translates to:
  /// **'Altro'**
  String get csMore;

  /// No description provided for @csPresentationMode.
  ///
  /// In it, this message translates to:
  /// **'Modalità presentazione'**
  String get csPresentationMode;

  /// No description provided for @csPresentationModeSub.
  ///
  /// In it, this message translates to:
  /// **'Schermo intero senza strumenti, ideale per mostrare le pagine'**
  String get csPresentationModeSub;

  /// No description provided for @csLaserSub.
  ///
  /// In it, this message translates to:
  /// **'Indica senza lasciare segni'**
  String get csLaserSub;

  /// No description provided for @csDarkPage.
  ///
  /// In it, this message translates to:
  /// **'Pagina scura'**
  String get csDarkPage;

  /// No description provided for @csDarkPageSub.
  ///
  /// In it, this message translates to:
  /// **'Mostra la pagina scura; le note non cambiano'**
  String get csDarkPageSub;

  /// No description provided for @csRecognizeHandwriting.
  ///
  /// In it, this message translates to:
  /// **'Riconosci calligrafia'**
  String get csRecognizeHandwriting;

  /// No description provided for @csRecognizeHandwritingSub.
  ///
  /// In it, this message translates to:
  /// **'Converte l\'inchiostro in testo cercabile (sul dispositivo)'**
  String get csRecognizeHandwritingSub;

  /// No description provided for @csRecognizeInProgress.
  ///
  /// In it, this message translates to:
  /// **'Riconoscimento in corso…'**
  String get csRecognizeInProgress;

  /// No description provided for @csRecognizeNothing.
  ///
  /// In it, this message translates to:
  /// **'Nessun testo riconosciuto.'**
  String get csRecognizeNothing;

  /// No description provided for @csRecognizeDone.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} riga riconosciuta} other{{count} righe riconosciute}}.'**
  String csRecognizeDone(int count);

  /// No description provided for @csRecognizeFailed.
  ///
  /// In it, this message translates to:
  /// **'Riconoscimento fallito: {error}'**
  String csRecognizeFailed(String error);

  /// No description provided for @csShareLink.
  ///
  /// In it, this message translates to:
  /// **'Condividi con link'**
  String get csShareLink;

  /// No description provided for @csShareLinkSub.
  ///
  /// In it, this message translates to:
  /// **'Carica un PDF sul tuo Nextcloud e genera un link pubblico'**
  String get csShareLinkSub;

  /// No description provided for @csShareLinkInProgress.
  ///
  /// In it, this message translates to:
  /// **'Creazione link in corso…'**
  String get csShareLinkInProgress;

  /// No description provided for @csShareLinkTitle.
  ///
  /// In it, this message translates to:
  /// **'Link pubblico'**
  String get csShareLinkTitle;

  /// No description provided for @csShareLinkBody.
  ///
  /// In it, this message translates to:
  /// **'Chiunque abbia questo link può vedere il PDF. Revocabile dal tuo Nextcloud.'**
  String get csShareLinkBody;

  /// No description provided for @csShareLinkCopied.
  ///
  /// In it, this message translates to:
  /// **'Link copiato negli appunti.'**
  String get csShareLinkCopied;

  /// No description provided for @csShareLinkFailed.
  ///
  /// In it, this message translates to:
  /// **'Condivisione fallita: {error}'**
  String csShareLinkFailed(String error);

  /// No description provided for @csCopyLink.
  ///
  /// In it, this message translates to:
  /// **'Copia link'**
  String get csCopyLink;

  /// No description provided for @csShare.
  ///
  /// In it, this message translates to:
  /// **'Condividi'**
  String get csShare;

  /// No description provided for @csRevokeLink.
  ///
  /// In it, this message translates to:
  /// **'Revoca link'**
  String get csRevokeLink;

  /// No description provided for @csRevokeLinkDone.
  ///
  /// In it, this message translates to:
  /// **'Link revocato.'**
  String get csRevokeLinkDone;

  /// No description provided for @csShareLinkUpdate.
  ///
  /// In it, this message translates to:
  /// **'Aggiorna PDF condiviso'**
  String get csShareLinkUpdate;

  /// No description provided for @csShareLinkUpdated.
  ///
  /// In it, this message translates to:
  /// **'PDF aggiornato.'**
  String get csShareLinkUpdated;

  /// No description provided for @csChangeSelectionColor.
  ///
  /// In it, this message translates to:
  /// **'Cambia colore selezione'**
  String get csChangeSelectionColor;

  /// No description provided for @csSelectionThickness.
  ///
  /// In it, this message translates to:
  /// **'Spessore selezione'**
  String get csSelectionThickness;

  /// No description provided for @csWidthPx.
  ///
  /// In it, this message translates to:
  /// **'{width} px'**
  String csWidthPx(String width);

  /// No description provided for @csFlipHorizontal.
  ///
  /// In it, this message translates to:
  /// **'Rifletti orizzontalmente'**
  String get csFlipHorizontal;

  /// No description provided for @csFlipVertical.
  ///
  /// In it, this message translates to:
  /// **'Rifletti verticalmente'**
  String get csFlipVertical;

  /// No description provided for @csCopyAsImage.
  ///
  /// In it, this message translates to:
  /// **'Copia come immagine'**
  String get csCopyAsImage;

  /// No description provided for @csPasteInAnotherNotebook.
  ///
  /// In it, this message translates to:
  /// **'Incolla in un altro taccuino…'**
  String get csPasteInAnotherNotebook;

  /// No description provided for @csKeyDelete.
  ///
  /// In it, this message translates to:
  /// **'Canc'**
  String get csKeyDelete;

  /// No description provided for @csCreateSymbol.
  ///
  /// In it, this message translates to:
  /// **'Crea simbolo'**
  String get csCreateSymbol;

  /// No description provided for @csSelect.
  ///
  /// In it, this message translates to:
  /// **'Seleziona'**
  String get csSelect;

  /// No description provided for @csImportFile.
  ///
  /// In it, this message translates to:
  /// **'Importa file…'**
  String get csImportFile;

  /// No description provided for @csInsertText.
  ///
  /// In it, this message translates to:
  /// **'Inserisci testo'**
  String get csInsertText;

  /// No description provided for @csInsertSymbolCount.
  ///
  /// In it, this message translates to:
  /// **'Inserisci simbolo ({count})'**
  String csInsertSymbolCount(int count);

  /// No description provided for @csClearPage.
  ///
  /// In it, this message translates to:
  /// **'Cancella pagina'**
  String get csClearPage;

  /// No description provided for @csExportPng.
  ///
  /// In it, this message translates to:
  /// **'Esporta PNG'**
  String get csExportPng;

  /// No description provided for @csExportPdf.
  ///
  /// In it, this message translates to:
  /// **'Esporta PDF'**
  String get csExportPdf;

  /// No description provided for @csClearPageConfirmBody.
  ///
  /// In it, this message translates to:
  /// **'Tutti gli elementi di questa pagina saranno eliminati. Continuare?'**
  String get csClearPageConfirmBody;

  /// No description provided for @csClear.
  ///
  /// In it, this message translates to:
  /// **'Cancella'**
  String get csClear;

  /// No description provided for @csCreateSymbolTitle.
  ///
  /// In it, this message translates to:
  /// **'Crea simbolo riutilizzabile'**
  String get csCreateSymbolTitle;

  /// No description provided for @csSymbolNameLabel.
  ///
  /// In it, this message translates to:
  /// **'Nome simbolo'**
  String get csSymbolNameLabel;

  /// No description provided for @csLibraryLabel.
  ///
  /// In it, this message translates to:
  /// **'Libreria:'**
  String get csLibraryLabel;

  /// No description provided for @csNoLibraryNotice.
  ///
  /// In it, this message translates to:
  /// **'Nessuna libreria esistente. Verrà creata una libreria \"Simboli\".'**
  String get csNoLibraryNotice;

  /// No description provided for @csCreate.
  ///
  /// In it, this message translates to:
  /// **'Crea'**
  String get csCreate;

  /// No description provided for @csSymbolCreated.
  ///
  /// In it, this message translates to:
  /// **'Simbolo \"{name}\" creato!'**
  String csSymbolCreated(String name);

  /// No description provided for @csSaveFileDialogTitle.
  ///
  /// In it, this message translates to:
  /// **'Salva {fileName}'**
  String csSaveFileDialogTitle(String fileName);

  /// No description provided for @csExportCurrentPagePng.
  ///
  /// In it, this message translates to:
  /// **'Pagina corrente (PNG)'**
  String get csExportCurrentPagePng;

  /// No description provided for @csExportCurrentChapter.
  ///
  /// In it, this message translates to:
  /// **'Capitolo corrente'**
  String get csExportCurrentChapter;

  /// No description provided for @csExportEntireNotebook.
  ///
  /// In it, this message translates to:
  /// **'Taccuino intero'**
  String get csExportEntireNotebook;

  /// No description provided for @csExportingPages.
  ///
  /// In it, this message translates to:
  /// **'Esportazione {count} pagine...'**
  String csExportingPages(int count);

  /// No description provided for @csChooseFolderForImages.
  ///
  /// In it, this message translates to:
  /// **'Scegli cartella per le {count} immagini'**
  String csChooseFolderForImages(int count);

  /// No description provided for @csPngExported.
  ///
  /// In it, this message translates to:
  /// **'PNG esportato ({count, plural, one{{count} pagina} other{{count} pagine}})'**
  String csPngExported(int count);

  /// No description provided for @csExportError.
  ///
  /// In it, this message translates to:
  /// **'Errore export: {error}'**
  String csExportError(String error);

  /// No description provided for @csExportCurrentPage.
  ///
  /// In it, this message translates to:
  /// **'Pagina corrente'**
  String get csExportCurrentPage;

  /// No description provided for @csGeneratingPdf.
  ///
  /// In it, this message translates to:
  /// **'Generazione PDF ({count, plural, one{{count} pagina} other{{count} pagine}})...'**
  String csGeneratingPdf(int count);

  /// No description provided for @csPdfExportError.
  ///
  /// In it, this message translates to:
  /// **'Errore export PDF: {error}'**
  String csPdfExportError(String error);

  /// No description provided for @csPdfExported.
  ///
  /// In it, this message translates to:
  /// **'PDF esportato: {count, plural, one{{count} pagina} other{{count} pagine}}'**
  String csPdfExported(int count);

  /// No description provided for @csChapterSeparatorEyebrow.
  ///
  /// In it, this message translates to:
  /// **'CAPITOLO'**
  String get csChapterSeparatorEyebrow;

  /// No description provided for @csSelectionCopiedAsImage.
  ///
  /// In it, this message translates to:
  /// **'Selezione copiata come immagine'**
  String get csSelectionCopiedAsImage;

  /// No description provided for @csCopyImageError.
  ///
  /// In it, this message translates to:
  /// **'Errore copia immagine: {error}'**
  String csCopyImageError(String error);

  /// No description provided for @csExport.
  ///
  /// In it, this message translates to:
  /// **'Esporta'**
  String get csExport;

  /// No description provided for @csPageNumber.
  ///
  /// In it, this message translates to:
  /// **'Pagina {number}'**
  String csPageNumber(int number);

  /// No description provided for @csPagesCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} pagina} other{{count} pagine}}'**
  String csPagesCount(int count);

  /// No description provided for @csExportChapterTitle.
  ///
  /// In it, this message translates to:
  /// **'Esporta capitolo'**
  String get csExportChapterTitle;

  /// No description provided for @csExportNotebookTitle.
  ///
  /// In it, this message translates to:
  /// **'Esporta taccuino intero'**
  String get csExportNotebookTitle;

  /// No description provided for @csChapterSeparatorQuestion.
  ///
  /// In it, this message translates to:
  /// **'Inserire una pagina separatore prima di ogni capitolo?'**
  String get csChapterSeparatorQuestion;

  /// No description provided for @csYesWithSeparators.
  ///
  /// In it, this message translates to:
  /// **'Sì, con separatori'**
  String get csYesWithSeparators;

  /// No description provided for @csNoPagesOnly.
  ///
  /// In it, this message translates to:
  /// **'No, solo le pagine'**
  String get csNoPagesOnly;

  /// No description provided for @csTotalPages.
  ///
  /// In it, this message translates to:
  /// **'Pagine totali: {count}'**
  String csTotalPages(int count);

  /// No description provided for @csFromPage.
  ///
  /// In it, this message translates to:
  /// **'Da pagina: {page}'**
  String csFromPage(int page);

  /// No description provided for @csToPage.
  ///
  /// In it, this message translates to:
  /// **'A pagina: {page}'**
  String csToPage(int page);

  /// No description provided for @csWillExportPages.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Sarà esportata {count} pagina ({start}–{end})} other{Saranno esportate {count} pagine ({start}–{end})}}'**
  String csWillExportPages(int count, int start, int end);

  /// No description provided for @csChapterLabelWithCount.
  ///
  /// In it, this message translates to:
  /// **'{title} ({count, plural, one{{count} pagina} other{{count} pagine}})'**
  String csChapterLabelWithCount(String title, int count);

  /// No description provided for @csGoToPage.
  ///
  /// In it, this message translates to:
  /// **'Vai alla pagina'**
  String get csGoToPage;

  /// No description provided for @csDuplicatePage.
  ///
  /// In it, this message translates to:
  /// **'Duplica pagina'**
  String get csDuplicatePage;

  /// No description provided for @csNewPageAfter.
  ///
  /// In it, this message translates to:
  /// **'Nuova pagina dopo'**
  String get csNewPageAfter;

  /// No description provided for @csDeletePageConfirmTitle.
  ///
  /// In it, this message translates to:
  /// **'Eliminare la pagina?'**
  String get csDeletePageConfirmTitle;

  /// No description provided for @csDeletePageConfirmBody.
  ///
  /// In it, this message translates to:
  /// **'La pagina {number} e tutto il suo contenuto verranno eliminati.'**
  String csDeletePageConfirmBody(int number);

  /// No description provided for @csExportAsPdf.
  ///
  /// In it, this message translates to:
  /// **'Esporta come PDF'**
  String get csExportAsPdf;

  /// No description provided for @csExportAsPng.
  ///
  /// In it, this message translates to:
  /// **'Esporta come PNG'**
  String get csExportAsPng;

  /// No description provided for @csExportAsLatex.
  ///
  /// In it, this message translates to:
  /// **'Esporta come LaTeX'**
  String get csExportAsLatex;

  /// No description provided for @csExportLatexSubtitle.
  ///
  /// In it, this message translates to:
  /// **'Formule, testo e circuiti letti dalla scrittura. Controlla il risultato.'**
  String get csExportLatexSubtitle;

  /// No description provided for @csGeneratingLatex.
  ///
  /// In it, this message translates to:
  /// **'Leggo pagina {page} di {total}…'**
  String csGeneratingLatex(int page, int total);

  /// No description provided for @csLatexExported.
  ///
  /// In it, this message translates to:
  /// **'LaTeX esportato'**
  String get csLatexExported;

  /// No description provided for @csExportAsMarkdown.
  ///
  /// In it, this message translates to:
  /// **'Esporta come Markdown'**
  String get csExportAsMarkdown;

  /// No description provided for @csExportMarkdownSubtitle.
  ///
  /// In it, this message translates to:
  /// **'Una nota per Obsidian e altre app Markdown, letta dalla scrittura. Controlla il risultato.'**
  String get csExportMarkdownSubtitle;

  /// No description provided for @csMarkdownExported.
  ///
  /// In it, this message translates to:
  /// **'Markdown esportato'**
  String get csMarkdownExported;

  /// No description provided for @csExportAsNotebook.
  ///
  /// In it, this message translates to:
  /// **'Esporta come .abelnote (nativo)'**
  String get csExportAsNotebook;

  /// No description provided for @csExportNotebookSubtitle.
  ///
  /// In it, this message translates to:
  /// **'Formato nativo, qualità vettoriale piena (per backup o trasferimento)'**
  String get csExportNotebookSubtitle;

  /// No description provided for @csGeneratingNotebook.
  ///
  /// In it, this message translates to:
  /// **'Generazione .abelnote in corso…'**
  String get csGeneratingNotebook;

  /// No description provided for @csNotebookExported.
  ///
  /// In it, this message translates to:
  /// **'.abelnote esportato ({size} KB)'**
  String csNotebookExported(String size);

  /// No description provided for @csNotebookExportError.
  ///
  /// In it, this message translates to:
  /// **'Errore export .abelnote: {error}'**
  String csNotebookExportError(String error);

  /// No description provided for @csImageOrPdf.
  ///
  /// In it, this message translates to:
  /// **'Immagine o PDF'**
  String get csImageOrPdf;

  /// No description provided for @csChangePaperType.
  ///
  /// In it, this message translates to:
  /// **'Cambia tipo di carta'**
  String get csChangePaperType;

  /// No description provided for @csPenToMonitor.
  ///
  /// In it, this message translates to:
  /// **'Penna → Monitor'**
  String get csPenToMonitor;

  /// No description provided for @csPenToMonitorSubtitle.
  ///
  /// In it, this message translates to:
  /// **'Limita la penna a un singolo schermo'**
  String get csPenToMonitorSubtitle;

  /// No description provided for @csPaperType.
  ///
  /// In it, this message translates to:
  /// **'Tipo di carta'**
  String get csPaperType;

  /// No description provided for @csPaperBlank.
  ///
  /// In it, this message translates to:
  /// **'Bianco'**
  String get csPaperBlank;

  /// No description provided for @csPaperLinedNarrow.
  ///
  /// In it, this message translates to:
  /// **'Righe strette'**
  String get csPaperLinedNarrow;

  /// No description provided for @csPaperLinedWide.
  ///
  /// In it, this message translates to:
  /// **'Righe larghe'**
  String get csPaperLinedWide;

  /// No description provided for @csPaperGrid.
  ///
  /// In it, this message translates to:
  /// **'Quadretti'**
  String get csPaperGrid;

  /// No description provided for @csPaperDotted.
  ///
  /// In it, this message translates to:
  /// **'Puntinato'**
  String get csPaperDotted;

  /// No description provided for @csPaperCornell.
  ///
  /// In it, this message translates to:
  /// **'Cornell'**
  String get csPaperCornell;

  /// No description provided for @csPaperIsometric.
  ///
  /// In it, this message translates to:
  /// **'Isometrico'**
  String get csPaperIsometric;

  /// No description provided for @csPaperMusic.
  ///
  /// In it, this message translates to:
  /// **'Pentagramma'**
  String get csPaperMusic;

  /// No description provided for @csPaperApplyTo.
  ///
  /// In it, this message translates to:
  /// **'Applica a'**
  String get csPaperApplyTo;

  /// No description provided for @csPaperThisPage.
  ///
  /// In it, this message translates to:
  /// **'Questa pagina'**
  String get csPaperThisPage;

  /// No description provided for @csPaperAllPages.
  ///
  /// In it, this message translates to:
  /// **'Tutte le pagine'**
  String get csPaperAllPages;

  /// No description provided for @csLineSpacing.
  ///
  /// In it, this message translates to:
  /// **'Spaziatura'**
  String get csLineSpacing;

  /// No description provided for @csLineSpacingMm.
  ///
  /// In it, this message translates to:
  /// **'{value} mm'**
  String csLineSpacingMm(String value);

  /// No description provided for @csMapPenToMonitor.
  ///
  /// In it, this message translates to:
  /// **'Mappa penna su monitor'**
  String get csMapPenToMonitor;

  /// No description provided for @csPenMappedTo.
  ///
  /// In it, this message translates to:
  /// **'Penna mappata su {monitor}'**
  String csPenMappedTo(String monitor);

  /// No description provided for @csAllMonitors.
  ///
  /// In it, this message translates to:
  /// **'Tutti i monitor'**
  String get csAllMonitors;

  /// No description provided for @csAllMonitorsSubtitle.
  ///
  /// In it, this message translates to:
  /// **'Ripristina (penna su tutto il desktop)'**
  String get csAllMonitorsSubtitle;

  /// No description provided for @csPenReset.
  ///
  /// In it, this message translates to:
  /// **'Penna ripristinata'**
  String get csPenReset;

  /// No description provided for @csShapeLine.
  ///
  /// In it, this message translates to:
  /// **'Linea'**
  String get csShapeLine;

  /// No description provided for @csShapeCircle.
  ///
  /// In it, this message translates to:
  /// **'Cerchio'**
  String get csShapeCircle;

  /// No description provided for @csShapeRectangle.
  ///
  /// In it, this message translates to:
  /// **'Rettangolo'**
  String get csShapeRectangle;

  /// No description provided for @csShapeTriangle.
  ///
  /// In it, this message translates to:
  /// **'Triangolo'**
  String get csShapeTriangle;

  /// No description provided for @csShapeArrow.
  ///
  /// In it, this message translates to:
  /// **'Freccia'**
  String get csShapeArrow;

  /// No description provided for @csInvalidRangeError.
  ///
  /// In it, this message translates to:
  /// **'Inserisci un intervallo valido (es. 1–10).'**
  String get csInvalidRangeError;

  /// No description provided for @csImportPdfTitle.
  ///
  /// In it, this message translates to:
  /// **'Importa PDF'**
  String get csImportPdfTitle;

  /// No description provided for @csAllPagesWithCount.
  ///
  /// In it, this message translates to:
  /// **'Tutte le pagine ({count})'**
  String csAllPagesWithCount(int count);

  /// No description provided for @csAllPages.
  ///
  /// In it, this message translates to:
  /// **'Tutte le pagine'**
  String get csAllPages;

  /// No description provided for @csCustomRange.
  ///
  /// In it, this message translates to:
  /// **'Intervallo personalizzato'**
  String get csCustomRange;

  /// No description provided for @csFromLabel.
  ///
  /// In it, this message translates to:
  /// **'Da'**
  String get csFromLabel;

  /// No description provided for @csToLabel.
  ///
  /// In it, this message translates to:
  /// **'A'**
  String get csToLabel;

  /// No description provided for @csImport.
  ///
  /// In it, this message translates to:
  /// **'Importa'**
  String get csImport;

  /// No description provided for @libErrorGeneric.
  ///
  /// In it, this message translates to:
  /// **'Errore: {error}'**
  String libErrorGeneric(String error);

  /// No description provided for @libErrorOpen.
  ///
  /// In it, this message translates to:
  /// **'Errore apertura: {error}'**
  String libErrorOpen(String error);

  /// No description provided for @libImportCannotReadFile.
  ///
  /// In it, this message translates to:
  /// **'Impossibile leggere il file'**
  String get libImportCannotReadFile;

  /// No description provided for @libImportInProgress.
  ///
  /// In it, this message translates to:
  /// **'Importazione in corso…'**
  String get libImportInProgress;

  /// No description provided for @libServiceUnavailable.
  ///
  /// In it, this message translates to:
  /// **'Servizio non disponibile'**
  String get libServiceUnavailable;

  /// No description provided for @libImportedTitleSuffix.
  ///
  /// In it, this message translates to:
  /// **'{title} (importato)'**
  String libImportedTitleSuffix(String title);

  /// No description provided for @libImportSuccess.
  ///
  /// In it, this message translates to:
  /// **'Importato: \"{title}\" ({count, plural, one{{count} pagina} other{{count} pagine}})'**
  String libImportSuccess(String title, int count);

  /// No description provided for @libImportCorruptedFile.
  ///
  /// In it, this message translates to:
  /// **'Questo file non è un taccuino AbelNotes valido: potrebbe essere incompleto o danneggiato.'**
  String get libImportCorruptedFile;

  /// No description provided for @libExport.
  ///
  /// In it, this message translates to:
  /// **'Esporta'**
  String get libExport;

  /// No description provided for @libImportOneNoteUnreadable.
  ///
  /// In it, this message translates to:
  /// **'AbelNotes non riesce a leggere questo file OneNote: potrebbe usare un formato non ancora supportato, o essere danneggiato.'**
  String get libImportOneNoteUnreadable;

  /// No description provided for @libErrorImport.
  ///
  /// In it, this message translates to:
  /// **'Errore importazione: {error}'**
  String libErrorImport(String error);

  /// No description provided for @libErrorCreate.
  ///
  /// In it, this message translates to:
  /// **'Errore creazione: {error}'**
  String libErrorCreate(String error);

  /// No description provided for @libSketchDefaultTitle.
  ///
  /// In it, this message translates to:
  /// **'Schizzo'**
  String get libSketchDefaultTitle;

  /// No description provided for @libErrorCreateSketch.
  ///
  /// In it, this message translates to:
  /// **'Errore creazione schizzo: {error}'**
  String libErrorCreateSketch(String error);

  /// No description provided for @libRemoveFromFavorites.
  ///
  /// In it, this message translates to:
  /// **'Rimuovi dai preferiti'**
  String get libRemoveFromFavorites;

  /// No description provided for @libAddToFavorites.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi ai preferiti'**
  String get libAddToFavorites;

  /// No description provided for @libRename.
  ///
  /// In it, this message translates to:
  /// **'Rinomina'**
  String get libRename;

  /// No description provided for @libChangeCover.
  ///
  /// In it, this message translates to:
  /// **'Cambia copertina'**
  String get libChangeCover;

  /// No description provided for @libCoverColor.
  ///
  /// In it, this message translates to:
  /// **'Colore'**
  String get libCoverColor;

  /// No description provided for @libCoverPattern.
  ///
  /// In it, this message translates to:
  /// **'Motivo'**
  String get libCoverPattern;

  /// No description provided for @libCoverApply.
  ///
  /// In it, this message translates to:
  /// **'Applica'**
  String get libCoverApply;

  /// No description provided for @libCoverStyleAuto.
  ///
  /// In it, this message translates to:
  /// **'Automatico (dal tipo di carta)'**
  String get libCoverStyleAuto;

  /// No description provided for @libCoverStylePlain.
  ///
  /// In it, this message translates to:
  /// **'Tinta unita'**
  String get libCoverStylePlain;

  /// No description provided for @libCoverStylePinstripe.
  ///
  /// In it, this message translates to:
  /// **'Gessato'**
  String get libCoverStylePinstripe;

  /// No description provided for @libCoverStyleDiagonal.
  ///
  /// In it, this message translates to:
  /// **'Righe diagonali'**
  String get libCoverStyleDiagonal;

  /// No description provided for @libCoverStylePolka.
  ///
  /// In it, this message translates to:
  /// **'Pois'**
  String get libCoverStylePolka;

  /// No description provided for @libCoverStyleGingham.
  ///
  /// In it, this message translates to:
  /// **'Quadretti vichy'**
  String get libCoverStyleGingham;

  /// No description provided for @libCoverStyleWaves.
  ///
  /// In it, this message translates to:
  /// **'Onde'**
  String get libCoverStyleWaves;

  /// No description provided for @libCoverStyleLabel.
  ///
  /// In it, this message translates to:
  /// **'Etichetta'**
  String get libCoverStyleLabel;

  /// No description provided for @libCoverStyleTwoTone.
  ///
  /// In it, this message translates to:
  /// **'Bicolore'**
  String get libCoverStyleTwoTone;

  /// No description provided for @libCoverStyleSheen.
  ///
  /// In it, this message translates to:
  /// **'Lucido'**
  String get libCoverStyleSheen;

  /// No description provided for @libMoveToFolder.
  ///
  /// In it, this message translates to:
  /// **'Sposta in cartella'**
  String get libMoveToFolder;

  /// No description provided for @libNoFolder.
  ///
  /// In it, this message translates to:
  /// **'Nessuna cartella'**
  String get libNoFolder;

  /// No description provided for @libNewFolder.
  ///
  /// In it, this message translates to:
  /// **'Nuova cartella'**
  String get libNewFolder;

  /// No description provided for @libRenameFolder.
  ///
  /// In it, this message translates to:
  /// **'Rinomina cartella'**
  String get libRenameFolder;

  /// No description provided for @libFolderNameHint.
  ///
  /// In it, this message translates to:
  /// **'Nome cartella'**
  String get libFolderNameHint;

  /// No description provided for @libAllNotebooks.
  ///
  /// In it, this message translates to:
  /// **'Tutti'**
  String get libAllNotebooks;

  /// No description provided for @libDeleteFolder.
  ///
  /// In it, this message translates to:
  /// **'Elimina cartella'**
  String get libDeleteFolder;

  /// No description provided for @libDeleteFolderTitle.
  ///
  /// In it, this message translates to:
  /// **'Eliminare la cartella \"{name}\"?'**
  String libDeleteFolderTitle(String name);

  /// No description provided for @libDeleteFolderBody.
  ///
  /// In it, this message translates to:
  /// **'I taccuini al suo interno non vengono eliminati, restano nella libreria senza cartella.'**
  String get libDeleteFolderBody;

  /// No description provided for @libDelete.
  ///
  /// In it, this message translates to:
  /// **'Elimina'**
  String get libDelete;

  /// No description provided for @libDeleteNotebookTitle.
  ///
  /// In it, this message translates to:
  /// **'Eliminare il taccuino?'**
  String get libDeleteNotebookTitle;

  /// No description provided for @libDeleteNotebookBody.
  ///
  /// In it, this message translates to:
  /// **'Verrà spostato nel cestino. Potrai ripristinarlo da Impostazioni > Spazio.'**
  String get libDeleteNotebookBody;

  /// No description provided for @libCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get libCancel;

  /// No description provided for @libRenameNotebookTitle.
  ///
  /// In it, this message translates to:
  /// **'Rinomina taccuino'**
  String get libRenameNotebookTitle;

  /// No description provided for @libSave.
  ///
  /// In it, this message translates to:
  /// **'Salva'**
  String get libSave;

  /// No description provided for @libSortTitle.
  ///
  /// In it, this message translates to:
  /// **'Ordinamento'**
  String get libSortTitle;

  /// No description provided for @libAppName.
  ///
  /// In it, this message translates to:
  /// **'AbelNotes'**
  String get libAppName;

  /// No description provided for @libSearchHintShort.
  ///
  /// In it, this message translates to:
  /// **'Cerca…'**
  String get libSearchHintShort;

  /// No description provided for @libSearchHintNotebooks.
  ///
  /// In it, this message translates to:
  /// **'Cerca taccuini…'**
  String get libSearchHintNotebooks;

  /// No description provided for @libSettingsTooltip.
  ///
  /// In it, this message translates to:
  /// **'Impostazioni'**
  String get libSettingsTooltip;

  /// No description provided for @libMoreTooltip.
  ///
  /// In it, this message translates to:
  /// **'Altro'**
  String get libMoreTooltip;

  /// No description provided for @libViewAsList.
  ///
  /// In it, this message translates to:
  /// **'Vista a lista'**
  String get libViewAsList;

  /// No description provided for @libViewAsGrid.
  ///
  /// In it, this message translates to:
  /// **'Vista a griglia'**
  String get libViewAsGrid;

  /// No description provided for @libSortWithLabel.
  ///
  /// In it, this message translates to:
  /// **'Ordinamento: {sortLabel}'**
  String libSortWithLabel(String sortLabel);

  /// No description provided for @libImportNotebookMenu.
  ///
  /// In it, this message translates to:
  /// **'Importa…'**
  String get libImportNotebookMenu;

  /// No description provided for @libYourNotebooks.
  ///
  /// In it, this message translates to:
  /// **'I tuoi taccuini'**
  String get libYourNotebooks;

  /// No description provided for @libItemsCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} elemento} other{{count} elementi}}'**
  String libItemsCount(int count);

  /// No description provided for @libNewNotebook.
  ///
  /// In it, this message translates to:
  /// **'Nuovo taccuino'**
  String get libNewNotebook;

  /// No description provided for @libSketches.
  ///
  /// In it, this message translates to:
  /// **'Schizzi'**
  String get libSketches;

  /// No description provided for @libInfiniteSpace.
  ///
  /// In it, this message translates to:
  /// **'spazio infinito'**
  String get libInfiniteSpace;

  /// No description provided for @libShowAll.
  ///
  /// In it, this message translates to:
  /// **'Mostra tutti'**
  String get libShowAll;

  /// No description provided for @libShowLess.
  ///
  /// In it, this message translates to:
  /// **'Mostra meno'**
  String get libShowLess;

  /// No description provided for @libNewSketch.
  ///
  /// In it, this message translates to:
  /// **'Nuovo schizzo'**
  String get libNewSketch;

  /// No description provided for @libNew.
  ///
  /// In it, this message translates to:
  /// **'Nuovo'**
  String get libNew;

  /// No description provided for @libPagesAbbrev.
  ///
  /// In it, this message translates to:
  /// **'{count} pag.'**
  String libPagesAbbrev(int count);

  /// No description provided for @libPagesCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} pagina} other{{count} pagine}}'**
  String libPagesCount(int count);

  /// No description provided for @libSyncingWithServer.
  ///
  /// In it, this message translates to:
  /// **'Sincronizzazione con il server…'**
  String get libSyncingWithServer;

  /// No description provided for @libDownloadingProgress.
  ///
  /// In it, this message translates to:
  /// **'Scaricamento {done}/{total} taccuini…'**
  String libDownloadingProgress(int done, int total);

  /// No description provided for @libLoadingNotebooks.
  ///
  /// In it, this message translates to:
  /// **'Caricamento taccuini…'**
  String get libLoadingNotebooks;

  /// No description provided for @libLoadingNotebooksFromServer.
  ///
  /// In it, this message translates to:
  /// **'Caricamento taccuini dal server…'**
  String get libLoadingNotebooksFromServer;

  /// No description provided for @libTimeNow.
  ///
  /// In it, this message translates to:
  /// **'ora'**
  String get libTimeNow;

  /// No description provided for @libTimeMinutesAgo.
  ///
  /// In it, this message translates to:
  /// **'{count} min fa'**
  String libTimeMinutesAgo(int count);

  /// No description provided for @libTimeHoursAgo.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} ora fa} other{{count} ore fa}}'**
  String libTimeHoursAgo(int count);

  /// No description provided for @libTimeDaysAgo.
  ///
  /// In it, this message translates to:
  /// **'{count} g fa'**
  String libTimeDaysAgo(int count);

  /// No description provided for @libTimeWeeksAgo.
  ///
  /// In it, this message translates to:
  /// **'{count} sett. fa'**
  String libTimeWeeksAgo(int count);

  /// No description provided for @libTimeMonthsAgo.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} mese fa} other{{count} mesi fa}}'**
  String libTimeMonthsAgo(int count);

  /// No description provided for @libTimeYearsAgo.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} anno fa} other{{count} anni fa}}'**
  String libTimeYearsAgo(int count);

  /// No description provided for @libNotebookTitleLabel.
  ///
  /// In it, this message translates to:
  /// **'Titolo'**
  String get libNotebookTitleLabel;

  /// No description provided for @libCoverLabel.
  ///
  /// In it, this message translates to:
  /// **'Copertina'**
  String get libCoverLabel;

  /// No description provided for @libPaperLabel.
  ///
  /// In it, this message translates to:
  /// **'Carta'**
  String get libPaperLabel;

  /// No description provided for @libPaperBlank.
  ///
  /// In it, this message translates to:
  /// **'Bianco'**
  String get libPaperBlank;

  /// No description provided for @libPaperLined.
  ///
  /// In it, this message translates to:
  /// **'Righe'**
  String get libPaperLined;

  /// No description provided for @libPaperGrid.
  ///
  /// In it, this message translates to:
  /// **'Griglia'**
  String get libPaperGrid;

  /// No description provided for @libPaperDotted.
  ///
  /// In it, this message translates to:
  /// **'Puntinato'**
  String get libPaperDotted;

  /// No description provided for @pageSizeLabel.
  ///
  /// In it, this message translates to:
  /// **'Formato pagina'**
  String get pageSizeLabel;

  /// No description provided for @pageSizeLetter.
  ///
  /// In it, this message translates to:
  /// **'Lettera'**
  String get pageSizeLetter;

  /// No description provided for @pageSizeLegal.
  ///
  /// In it, this message translates to:
  /// **'Legale'**
  String get pageSizeLegal;

  /// No description provided for @pageSizeSquare.
  ///
  /// In it, this message translates to:
  /// **'Quadrato'**
  String get pageSizeSquare;

  /// No description provided for @pageSizePortrait.
  ///
  /// In it, this message translates to:
  /// **'Verticale'**
  String get pageSizePortrait;

  /// No description provided for @pageSizeLandscape.
  ///
  /// In it, this message translates to:
  /// **'Orizzontale'**
  String get pageSizeLandscape;

  /// No description provided for @pageSizeCustom.
  ///
  /// In it, this message translates to:
  /// **'Personalizzato'**
  String get pageSizeCustom;

  /// No description provided for @pageSizeWidthMm.
  ///
  /// In it, this message translates to:
  /// **'Larghezza (mm)'**
  String get pageSizeWidthMm;

  /// No description provided for @pageSizeHeightMm.
  ///
  /// In it, this message translates to:
  /// **'Altezza (mm)'**
  String get pageSizeHeightMm;

  /// No description provided for @pageSizeRange.
  ///
  /// In it, this message translates to:
  /// **'Da 50 a 600 mm'**
  String get pageSizeRange;

  /// No description provided for @pageSizeApply.
  ///
  /// In it, this message translates to:
  /// **'Applica'**
  String get pageSizeApply;

  /// No description provided for @pageSizeCustomMm.
  ///
  /// In it, this message translates to:
  /// **'{width} × {height} mm'**
  String pageSizeCustomMm(String width, String height);

  /// No description provided for @libCreate.
  ///
  /// In it, this message translates to:
  /// **'Crea'**
  String get libCreate;

  /// No description provided for @setSectionGeneral.
  ///
  /// In it, this message translates to:
  /// **'Generale'**
  String get setSectionGeneral;

  /// No description provided for @setSectionInput.
  ///
  /// In it, this message translates to:
  /// **'Stylus e input'**
  String get setSectionInput;

  /// No description provided for @setSectionSync.
  ///
  /// In it, this message translates to:
  /// **'Sincronia'**
  String get setSectionSync;

  /// No description provided for @setSectionStorage.
  ///
  /// In it, this message translates to:
  /// **'Spazio'**
  String get setSectionStorage;

  /// No description provided for @setSectionShortcuts.
  ///
  /// In it, this message translates to:
  /// **'Scorciatoie'**
  String get setSectionShortcuts;

  /// No description provided for @setSectionAdvanced.
  ///
  /// In it, this message translates to:
  /// **'Avanzate'**
  String get setSectionAdvanced;

  /// No description provided for @setSectionAbout.
  ///
  /// In it, this message translates to:
  /// **'Informazioni'**
  String get setSectionAbout;

  /// No description provided for @setBackToLibrary.
  ///
  /// In it, this message translates to:
  /// **'Libreria'**
  String get setBackToLibrary;

  /// No description provided for @setSettingsTitle.
  ///
  /// In it, this message translates to:
  /// **'Impostazioni'**
  String get setSettingsTitle;

  /// No description provided for @setThemeLabel.
  ///
  /// In it, this message translates to:
  /// **'Tema'**
  String get setThemeLabel;

  /// No description provided for @setThemeLight.
  ///
  /// In it, this message translates to:
  /// **'Chiaro'**
  String get setThemeLight;

  /// No description provided for @setThemePaper.
  ///
  /// In it, this message translates to:
  /// **'Carta'**
  String get setThemePaper;

  /// No description provided for @setThemeDark.
  ///
  /// In it, this message translates to:
  /// **'Scuro'**
  String get setThemeDark;

  /// No description provided for @setEink.
  ///
  /// In it, this message translates to:
  /// **'Schermo e-ink'**
  String get setEink;

  /// No description provided for @setEinkSub.
  ///
  /// In it, this message translates to:
  /// **'Bianco e nero, senza animazioni, ombre o sfocature. Auto lo attiva sui tablet e-ink.'**
  String get setEinkSub;

  /// No description provided for @setEinkAuto.
  ///
  /// In it, this message translates to:
  /// **'Auto'**
  String get setEinkAuto;

  /// No description provided for @setEinkOn.
  ///
  /// In it, this message translates to:
  /// **'Sì'**
  String get setEinkOn;

  /// No description provided for @setEinkOff.
  ///
  /// In it, this message translates to:
  /// **'No'**
  String get setEinkOff;

  /// No description provided for @setLanguage.
  ///
  /// In it, this message translates to:
  /// **'Lingua'**
  String get setLanguage;

  /// No description provided for @setLanguageSub.
  ///
  /// In it, this message translates to:
  /// **'Lingua dell\'interfaccia'**
  String get setLanguageSub;

  /// No description provided for @setLanguageItalian.
  ///
  /// In it, this message translates to:
  /// **'Italiano'**
  String get setLanguageItalian;

  /// No description provided for @setFavoritesFirst.
  ///
  /// In it, this message translates to:
  /// **'Preferiti per primi'**
  String get setFavoritesFirst;

  /// No description provided for @setFavoritesFirstSub.
  ///
  /// In it, this message translates to:
  /// **'Mostra i taccuini preferiti in cima alla libreria'**
  String get setFavoritesFirstSub;

  /// No description provided for @setStylusOnly.
  ///
  /// In it, this message translates to:
  /// **'Solo stylus'**
  String get setStylusOnly;

  /// No description provided for @setStylusOnlySub.
  ///
  /// In it, this message translates to:
  /// **'Ignora il tocco del dito durante la scrittura. Pinch e pan continuano a funzionare con due dita.'**
  String get setStylusOnlySub;

  /// No description provided for @setStylusOnlyWaiting.
  ///
  /// In it, this message translates to:
  /// **'Parte dalla prima volta che usi una penna su questo dispositivo. Fino ad allora scrivi col dito.'**
  String get setStylusOnlyWaiting;

  /// No description provided for @setPressureThickness.
  ///
  /// In it, this message translates to:
  /// **'Pressione → spessore'**
  String get setPressureThickness;

  /// No description provided for @setPressureThicknessSub.
  ///
  /// In it, this message translates to:
  /// **'Modulazione di tratto in base alla pressione dello stylus'**
  String get setPressureThicknessSub;

  /// No description provided for @setSpeedThickness.
  ///
  /// In it, this message translates to:
  /// **'Velocità → spessore'**
  String get setSpeedThickness;

  /// No description provided for @setSpeedThicknessSub.
  ///
  /// In it, this message translates to:
  /// **'Scrivere più veloce assottiglia il tratto'**
  String get setSpeedThicknessSub;

  /// No description provided for @setStrokeContinuation.
  ///
  /// In it, this message translates to:
  /// **'Continuazione tratto'**
  String get setStrokeContinuation;

  /// No description provided for @setStrokeContinuationSub.
  ///
  /// In it, this message translates to:
  /// **'Compensa brevi interruzioni del sensore (es. punto della i)'**
  String get setStrokeContinuationSub;

  /// No description provided for @setPencilDoubleTap.
  ///
  /// In it, this message translates to:
  /// **'Doppio tocco Pencil'**
  String get setPencilDoubleTap;

  /// No description provided for @setPencilDoubleTapSub.
  ///
  /// In it, this message translates to:
  /// **'Tocca due volte l\'Apple Pencil per passare tra penna e gomma'**
  String get setPencilDoubleTapSub;

  /// No description provided for @setFillShapes.
  ///
  /// In it, this message translates to:
  /// **'Riempi le forme'**
  String get setFillShapes;

  /// No description provided for @setFillShapesSub.
  ///
  /// In it, this message translates to:
  /// **'Cerchi, rettangoli e triangoli riconosciuti prendono una tinta leggera del colore dell\'inchiostro'**
  String get setFillShapesSub;

  /// No description provided for @setTapUndo.
  ///
  /// In it, this message translates to:
  /// **'Tocco per annullare'**
  String get setTapUndo;

  /// No description provided for @setTapUndoSub.
  ///
  /// In it, this message translates to:
  /// **'Tocca con due dita per annullare, con tre per ripristinare'**
  String get setTapUndoSub;

  /// No description provided for @setLaserInDock.
  ///
  /// In it, this message translates to:
  /// **'Puntatore laser nella barra'**
  String get setLaserInDock;

  /// No description provided for @setLaserInDockSub.
  ///
  /// In it, this message translates to:
  /// **'Mostra il laser accanto all\'evidenziatore'**
  String get setLaserInDockSub;

  /// No description provided for @setPenButton.
  ///
  /// In it, this message translates to:
  /// **'Tasto laterale della penna'**
  String get setPenButton;

  /// No description provided for @setPenButtonSub.
  ///
  /// In it, this message translates to:
  /// **'Cosa fa la penna mentre tieni premuto il tasto (l\'unico della S Pen)'**
  String get setPenButtonSub;

  /// No description provided for @setPenButton2.
  ///
  /// In it, this message translates to:
  /// **'Secondo tasto laterale'**
  String get setPenButton2;

  /// No description provided for @setPenButton2Sub.
  ///
  /// In it, this message translates to:
  /// **'Sulle penne con due tasti, quello più lontano dalla punta'**
  String get setPenButton2Sub;

  /// No description provided for @setPenButtonHand.
  ///
  /// In it, this message translates to:
  /// **'Mano'**
  String get setPenButtonHand;

  /// No description provided for @setPenButtonNone.
  ///
  /// In it, this message translates to:
  /// **'Nessuna'**
  String get setPenButtonNone;

  /// No description provided for @setPenDoubleTap.
  ///
  /// In it, this message translates to:
  /// **'Doppio tocco sulla penna'**
  String get setPenDoubleTap;

  /// No description provided for @setPenSwipeUp.
  ///
  /// In it, this message translates to:
  /// **'Scorrimento in su sulla penna'**
  String get setPenSwipeUp;

  /// No description provided for @setPenSwipeDown.
  ///
  /// In it, this message translates to:
  /// **'Scorrimento in giù sulla penna'**
  String get setPenSwipeDown;

  /// No description provided for @setHonorSwipeMode.
  ///
  /// In it, this message translates to:
  /// **'Cambio pagina HONOR'**
  String get setHonorSwipeMode;

  /// No description provided for @setHonorSwipeEnabled.
  ///
  /// In it, this message translates to:
  /// **'Il cambio pagina di sistema è attivo.'**
  String get setHonorSwipeEnabled;

  /// No description provided for @setHonorSwipeDisabled.
  ///
  /// In it, this message translates to:
  /// **'Il cambio pagina di sistema è disattivato. Attivalo nelle impostazioni HONOR per usare i gesti della penna.'**
  String get setHonorSwipeDisabled;

  /// No description provided for @setHonorSwipeDisabledTitle.
  ///
  /// In it, this message translates to:
  /// **'I gesti di scorrimento della penna sono disattivati'**
  String get setHonorSwipeDisabledTitle;

  /// No description provided for @setHonorSwipeOpenAction.
  ///
  /// In it, this message translates to:
  /// **'Apri le impostazioni HONOR'**
  String get setHonorSwipeOpenAction;

  /// No description provided for @setHonorSwipeUnknown.
  ///
  /// In it, this message translates to:
  /// **'Impostazione di sistema non disponibile. Controlla il cambio pagina nelle impostazioni HONOR.'**
  String get setHonorSwipeUnknown;

  /// No description provided for @setHonorSwipeOpen.
  ///
  /// In it, this message translates to:
  /// **'Impostazioni HONOR'**
  String get setHonorSwipeOpen;

  /// No description provided for @setHonorSwipeOpenFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile aprire le impostazioni HONOR. Apri manualmente le impostazioni della penna.'**
  String get setHonorSwipeOpenFailed;

  /// No description provided for @setPenGestureEraser.
  ///
  /// In it, this message translates to:
  /// **'Penna / gomma'**
  String get setPenGestureEraser;

  /// No description provided for @setPenGesturePrevious.
  ///
  /// In it, this message translates to:
  /// **'Strumento precedente'**
  String get setPenGesturePrevious;

  /// No description provided for @setPenGesturePanel.
  ///
  /// In it, this message translates to:
  /// **'Pannello dello strumento'**
  String get setPenGesturePanel;

  /// No description provided for @setPenGestureThicker.
  ///
  /// In it, this message translates to:
  /// **'Tratto più spesso'**
  String get setPenGestureThicker;

  /// No description provided for @setPenGestureThinner.
  ///
  /// In it, this message translates to:
  /// **'Tratto più sottile'**
  String get setPenGestureThinner;

  /// No description provided for @setSyncConnectedDesc.
  ///
  /// In it, this message translates to:
  /// **'Connesso a un server WebDAV. I taccuini si sincronizzano su tutti i tuoi dispositivi.'**
  String get setSyncConnectedDesc;

  /// No description provided for @setSyncDriveDesc.
  ///
  /// In it, this message translates to:
  /// **'Connesso a Google Drive. I taccuini si sincronizzano su tutti i tuoi dispositivi.'**
  String get setSyncDriveDesc;

  /// No description provided for @setSyncLocalOnlyDesc.
  ///
  /// In it, this message translates to:
  /// **'Modalità solo-locale: i taccuini restano su questo dispositivo. Connetti un server WebDAV per accedervi da più dispositivi.'**
  String get setSyncLocalOnlyDesc;

  /// No description provided for @setSyncWebdav.
  ///
  /// In it, this message translates to:
  /// **'Nextcloud / WebDAV'**
  String get setSyncWebdav;

  /// No description provided for @setSyncAccountInfo.
  ///
  /// In it, this message translates to:
  /// **'{host} · {username}'**
  String setSyncAccountInfo(String host, String username);

  /// No description provided for @setSyncNoServer.
  ///
  /// In it, this message translates to:
  /// **'Nessun server connesso'**
  String get setSyncNoServer;

  /// No description provided for @setDisconnect.
  ///
  /// In it, this message translates to:
  /// **'Disconnetti'**
  String get setDisconnect;

  /// No description provided for @setConnect.
  ///
  /// In it, this message translates to:
  /// **'Connetti'**
  String get setConnect;

  /// No description provided for @setDisconnectTitle.
  ///
  /// In it, this message translates to:
  /// **'Disconnettere il server?'**
  String get setDisconnectTitle;

  /// No description provided for @setDisconnectBody.
  ///
  /// In it, this message translates to:
  /// **'I taccuini già scaricati restano su questo dispositivo. La sincronizzazione si interrompe finché non riconnetti.'**
  String get setDisconnectBody;

  /// No description provided for @setCheckCert.
  ///
  /// In it, this message translates to:
  /// **'Verifica certificato server'**
  String get setCheckCert;

  /// No description provided for @setCertCheckFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile verificare il certificato del server.'**
  String get setCertCheckFailed;

  /// No description provided for @setCertUnchanged.
  ///
  /// In it, this message translates to:
  /// **'Il certificato non è cambiato dall\'ultima connessione.'**
  String get setCertUnchanged;

  /// No description provided for @setCertChangedTitle.
  ///
  /// In it, this message translates to:
  /// **'Nuovo certificato rilevato'**
  String get setCertChangedTitle;

  /// No description provided for @setCertChangedBody.
  ///
  /// In it, this message translates to:
  /// **'Il server presenta un\'impronta diversa da quella salvata. Se hai rinnovato tu il certificato, conferma per continuare a sincronizzare. Se non sei stato tu, ANNULLA e controlla la tua rete prima di riprovare.\n\nImpronta salvata: {oldFingerprint}\nImpronta attuale: {newFingerprint}'**
  String setCertChangedBody(String oldFingerprint, String newFingerprint);

  /// No description provided for @setCertConfirmNew.
  ///
  /// In it, this message translates to:
  /// **'Conferma nuovo certificato'**
  String get setCertConfirmNew;

  /// No description provided for @setCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get setCancel;

  /// No description provided for @setShortcutPen.
  ///
  /// In it, this message translates to:
  /// **'Penna'**
  String get setShortcutPen;

  /// No description provided for @setShortcutUndo.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get setShortcutUndo;

  /// No description provided for @setShortcutBrush.
  ///
  /// In it, this message translates to:
  /// **'Pennello'**
  String get setShortcutBrush;

  /// No description provided for @setShortcutRedo.
  ///
  /// In it, this message translates to:
  /// **'Ripeti'**
  String get setShortcutRedo;

  /// No description provided for @setShortcutEraser.
  ///
  /// In it, this message translates to:
  /// **'Gomma'**
  String get setShortcutEraser;

  /// No description provided for @setShortcutSelectAll.
  ///
  /// In it, this message translates to:
  /// **'Seleziona tutto'**
  String get setShortcutSelectAll;

  /// No description provided for @setShortcutLasso.
  ///
  /// In it, this message translates to:
  /// **'Lasso'**
  String get setShortcutLasso;

  /// No description provided for @setShortcutCopy.
  ///
  /// In it, this message translates to:
  /// **'Copia'**
  String get setShortcutCopy;

  /// No description provided for @setShortcutHand.
  ///
  /// In it, this message translates to:
  /// **'Mano'**
  String get setShortcutHand;

  /// No description provided for @setShortcutCut.
  ///
  /// In it, this message translates to:
  /// **'Taglia'**
  String get setShortcutCut;

  /// No description provided for @setShortcutText.
  ///
  /// In it, this message translates to:
  /// **'Testo'**
  String get setShortcutText;

  /// No description provided for @setShortcutPaste.
  ///
  /// In it, this message translates to:
  /// **'Incolla'**
  String get setShortcutPaste;

  /// No description provided for @setShortcutShape.
  ///
  /// In it, this message translates to:
  /// **'Forma'**
  String get setShortcutShape;

  /// No description provided for @setShortcutDuplicate.
  ///
  /// In it, this message translates to:
  /// **'Duplica'**
  String get setShortcutDuplicate;

  /// No description provided for @setShortcutChangePage.
  ///
  /// In it, this message translates to:
  /// **'Cambia pagina'**
  String get setShortcutChangePage;

  /// No description provided for @setShortcutSave.
  ///
  /// In it, this message translates to:
  /// **'Salva'**
  String get setShortcutSave;

  /// No description provided for @setShortcutFit.
  ///
  /// In it, this message translates to:
  /// **'Adatta'**
  String get setShortcutFit;

  /// No description provided for @setShortcutCheatSheet.
  ///
  /// In it, this message translates to:
  /// **'Promemoria'**
  String get setShortcutCheatSheet;

  /// No description provided for @setKeyboardShortcutsTitle.
  ///
  /// In it, this message translates to:
  /// **'Scorciatoie da tastiera'**
  String get setKeyboardShortcutsTitle;

  /// No description provided for @setClearCache.
  ///
  /// In it, this message translates to:
  /// **'Pulisci cache'**
  String get setClearCache;

  /// No description provided for @setClearCacheSub.
  ///
  /// In it, this message translates to:
  /// **'Rimuove i file temporanei. I taccuini non vengono toccati.'**
  String get setClearCacheSub;

  /// No description provided for @setClear.
  ///
  /// In it, this message translates to:
  /// **'Pulisci'**
  String get setClear;

  /// No description provided for @setTrash.
  ///
  /// In it, this message translates to:
  /// **'Cestino'**
  String get setTrash;

  /// No description provided for @setTrashSub.
  ///
  /// In it, this message translates to:
  /// **'Taccuini eliminati, ripristinabili'**
  String get setTrashSub;

  /// No description provided for @setOpenTrash.
  ///
  /// In it, this message translates to:
  /// **'Apri cestino'**
  String get setOpenTrash;

  /// No description provided for @setClearCacheDone.
  ///
  /// In it, this message translates to:
  /// **'Cache pulita.'**
  String get setClearCacheDone;

  /// No description provided for @setExportLibrary.
  ///
  /// In it, this message translates to:
  /// **'Esporta libreria'**
  String get setExportLibrary;

  /// No description provided for @setExportLibrarySub.
  ///
  /// In it, this message translates to:
  /// **'Salva tutti i taccuini in un unico archivio zip.'**
  String get setExportLibrarySub;

  /// No description provided for @setExport.
  ///
  /// In it, this message translates to:
  /// **'Esporta'**
  String get setExport;

  /// No description provided for @setExportLibraryEmpty.
  ///
  /// In it, this message translates to:
  /// **'Nessun taccuino da esportare.'**
  String get setExportLibraryEmpty;

  /// No description provided for @setExportLibraryDone.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Esportato {count} taccuino} other{Esportati {count} taccuini}}.'**
  String setExportLibraryDone(int count);

  /// No description provided for @setExportLibraryFailed.
  ///
  /// In it, this message translates to:
  /// **'Esportazione fallita: {error}'**
  String setExportLibraryFailed(String error);

  /// No description provided for @setExportLibraryProgress.
  ///
  /// In it, this message translates to:
  /// **'Esportazione {done} di {total}…'**
  String setExportLibraryProgress(int done, int total);

  /// No description provided for @setExportLibraryCancelled.
  ///
  /// In it, this message translates to:
  /// **'Esportazione annullata.'**
  String get setExportLibraryCancelled;

  /// No description provided for @setTrashPurgeTitle.
  ///
  /// In it, this message translates to:
  /// **'Eliminare definitivamente \"{title}\"?'**
  String setTrashPurgeTitle(String title);

  /// No description provided for @setTrashPurgeBody.
  ///
  /// In it, this message translates to:
  /// **'Non potrai più recuperarlo.'**
  String get setTrashPurgeBody;

  /// No description provided for @setTrashPurge.
  ///
  /// In it, this message translates to:
  /// **'Elimina definitivamente'**
  String get setTrashPurge;

  /// No description provided for @setTrashEmptyTitle.
  ///
  /// In it, this message translates to:
  /// **'Svuotare il cestino?'**
  String get setTrashEmptyTitle;

  /// No description provided for @setTrashEmptyBody.
  ///
  /// In it, this message translates to:
  /// **'Tutti i taccuini nel cestino verranno eliminati definitivamente.'**
  String get setTrashEmptyBody;

  /// No description provided for @setTrashEmpty.
  ///
  /// In it, this message translates to:
  /// **'Svuota cestino'**
  String get setTrashEmpty;

  /// No description provided for @setTrashEmptyState.
  ///
  /// In it, this message translates to:
  /// **'Il cestino è vuoto.'**
  String get setTrashEmptyState;

  /// No description provided for @setTrashRestore.
  ///
  /// In it, this message translates to:
  /// **'Ripristina'**
  String get setTrashRestore;

  /// No description provided for @setAdvancedIntro.
  ///
  /// In it, this message translates to:
  /// **'Strumenti di recupero per casi rari di taccuino bloccato in sincronia. Usali solo se il sync continua a fallire dopo un normale \"Forza sync\" dalla libreria.'**
  String get setAdvancedIntro;

  /// No description provided for @setForceReloadTitle.
  ///
  /// In it, this message translates to:
  /// **'Forza ricarica taccuino dal server'**
  String get setForceReloadTitle;

  /// No description provided for @setForceReloadDesc.
  ///
  /// In it, this message translates to:
  /// **'Riscarica tutto il contenuto del taccuino dalla cartella delta del server e sovrascrive la copia locale. Utile se il count pagine sembra sbagliato o il taccuino non si apre. Non perde dati lato server.'**
  String get setForceReloadDesc;

  /// No description provided for @setErrorGeneric.
  ///
  /// In it, this message translates to:
  /// **'Errore: {error}'**
  String setErrorGeneric(String error);

  /// No description provided for @setPagesCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} pagina} other{{count} pagine}}'**
  String setPagesCount(int count);

  /// No description provided for @setReload.
  ///
  /// In it, this message translates to:
  /// **'Ricarica'**
  String get setReload;

  /// No description provided for @setCloseNotebookFirst.
  ///
  /// In it, this message translates to:
  /// **'Chiudi il taccuino prima di ricaricarlo dal server.'**
  String get setCloseNotebookFirst;

  /// No description provided for @setReloadConfirmTitle.
  ///
  /// In it, this message translates to:
  /// **'Ricaricare \"{title}\"?'**
  String setReloadConfirmTitle(String title);

  /// No description provided for @setReloadConfirmBody.
  ///
  /// In it, this message translates to:
  /// **'Riscarica metadata, document, pagine e asset dalla cartella delta del server. La copia locale viene sostituita.\n\nModifiche locali non ancora sincronizzate verranno perse. Continuare?'**
  String get setReloadConfirmBody;

  /// No description provided for @setReloadInProgress.
  ///
  /// In it, this message translates to:
  /// **'Ricarica \"{title}\" in corso…'**
  String setReloadInProgress(String title);

  /// No description provided for @setNotConnectedWebdav.
  ///
  /// In it, this message translates to:
  /// **'Non connesso a un server WebDAV.'**
  String get setNotConnectedWebdav;

  /// No description provided for @setReloadDone.
  ///
  /// In it, this message translates to:
  /// **'\"{title}\" ricaricato: {count, plural, one{{count} pagina} other{{count} pagine}}.'**
  String setReloadDone(String title, int count);

  /// No description provided for @setReloadFailed.
  ///
  /// In it, this message translates to:
  /// **'Ricarica fallita: {error}'**
  String setReloadFailed(String error);

  /// No description provided for @setAboutTagline.
  ///
  /// In it, this message translates to:
  /// **'App di scrittura a mano, local-first.'**
  String get setAboutTagline;

  /// No description provided for @setAboutOffline.
  ///
  /// In it, this message translates to:
  /// **'Funziona offline; la sincronia con Nextcloud, Google Drive o WebDAV è facoltativa.'**
  String get setAboutOffline;

  /// No description provided for @setAboutVersion.
  ///
  /// In it, this message translates to:
  /// **'Versione {version} · build {commit}'**
  String setAboutVersion(String version, String commit);

  /// No description provided for @setReportProblem.
  ///
  /// In it, this message translates to:
  /// **'Segnala un problema'**
  String get setReportProblem;

  /// No description provided for @setReportProblemSub.
  ///
  /// In it, this message translates to:
  /// **'Copia il log errori negli appunti da allegare alla segnalazione.'**
  String get setReportProblemSub;

  /// No description provided for @setCopyLog.
  ///
  /// In it, this message translates to:
  /// **'Copia log'**
  String get setCopyLog;

  /// No description provided for @setReportProblemEmpty.
  ///
  /// In it, this message translates to:
  /// **'Nessun errore registrato.'**
  String get setReportProblemEmpty;

  /// No description provided for @setCopyLogDone.
  ///
  /// In it, this message translates to:
  /// **'Log copiato negli appunti.'**
  String get setCopyLogDone;

  /// No description provided for @setDetailedLog.
  ///
  /// In it, this message translates to:
  /// **'Log dettagliato'**
  String get setDetailedLog;

  /// No description provided for @setDetailedLogSub.
  ///
  /// In it, this message translates to:
  /// **'Registra anche sincronizzazione e penna nei dettagli, così il log copiato spiega meglio un problema. Lascialo spento se non ti serve.'**
  String get setDetailedLogSub;

  /// No description provided for @setContribute.
  ///
  /// In it, this message translates to:
  /// **'Aiuta a migliorare il riconoscimento'**
  String get setContribute;

  /// No description provided for @setContributeSub.
  ///
  /// In it, this message translates to:
  /// **'Scrivi qualche formula e simbolo di circuito su contribute.abelnotes.app. L\'app non invia mai i tuoi appunti: i campioni partono solo da quella pagina, quando decidi tu di inviarli.'**
  String get setContributeSub;

  /// No description provided for @setContributeOpen.
  ///
  /// In it, this message translates to:
  /// **'Apri pagina'**
  String get setContributeOpen;

  /// No description provided for @onbManagedServerTitle.
  ///
  /// In it, this message translates to:
  /// **'Server gestito AbelNotes'**
  String get onbManagedServerTitle;

  /// No description provided for @driveSignInFailed.
  ///
  /// In it, this message translates to:
  /// **'L\'accesso a Google non è andato a buon fine. Non è stato cambiato nulla.'**
  String get driveSignInFailed;

  /// No description provided for @driveSignInCancelled.
  ///
  /// In it, this message translates to:
  /// **'Accesso annullato.'**
  String get driveSignInCancelled;

  /// No description provided for @driveNotConfigured.
  ///
  /// In it, this message translates to:
  /// **'Questa build non ha le credenziali Google, quindi la sincronizzazione con Drive non è disponibile.'**
  String get driveNotConfigured;

  /// No description provided for @driveNoKeyring.
  ///
  /// In it, this message translates to:
  /// **'Questo sistema non ha un archivio sicuro, quindi l\'account Google non può essere conservato in sicurezza. Qui la sincronizzazione con Drive non è disponibile.'**
  String get driveNoKeyring;

  /// No description provided for @driveConnectedTitle.
  ///
  /// In it, this message translates to:
  /// **'Google Drive collegato'**
  String get driveConnectedTitle;

  /// No description provided for @setSyncDriveTitle.
  ///
  /// In it, this message translates to:
  /// **'Google Drive'**
  String get setSyncDriveTitle;

  /// No description provided for @setSyncDriveConnected.
  ///
  /// In it, this message translates to:
  /// **'I taccuini si sincronizzano nel tuo Google Drive.'**
  String get setSyncDriveConnected;

  /// No description provided for @setSyncDriveNotConnected.
  ///
  /// In it, this message translates to:
  /// **'Non collegato.'**
  String get setSyncDriveNotConnected;

  /// No description provided for @setSyncDriveDesktopOnly.
  ///
  /// In it, this message translates to:
  /// **'Per ora disponibile su computer.'**
  String get setSyncDriveDesktopOnly;

  /// No description provided for @setDriveDisconnectTitle.
  ///
  /// In it, this message translates to:
  /// **'Scollegare Google Drive?'**
  String get setDriveDisconnectTitle;

  /// No description provided for @setDriveDisconnectBody.
  ///
  /// In it, this message translates to:
  /// **'I taccuini già presenti nel tuo Drive restano dove sono: l\'app smette solo di sincronizzarli. I taccuini su questo dispositivo non vengono toccati.'**
  String get setDriveDisconnectBody;

  /// No description provided for @setDriveDisconnectConfirm.
  ///
  /// In it, this message translates to:
  /// **'Scollega'**
  String get setDriveDisconnectConfirm;

  /// No description provided for @setSyncOneBackendNote.
  ///
  /// In it, this message translates to:
  /// **'I taccuini si sincronizzano in un posto alla volta: il tuo server oppure il tuo Google Drive.'**
  String get setSyncOneBackendNote;

  /// No description provided for @setSyncSwitchTitle.
  ///
  /// In it, this message translates to:
  /// **'Spostare la sincronizzazione su Google Drive?'**
  String get setSyncSwitchTitle;

  /// No description provided for @setSyncSwitchBody.
  ///
  /// In it, this message translates to:
  /// **'I tuoi taccuini restano su questo dispositivo e vengono caricati sul tuo Google Drive. Le copie già presenti sul tuo server restano dove sono, ma da quel momento non ricevono più aggiornamenti. Non viene cancellato nulla.'**
  String get setSyncSwitchBody;

  /// No description provided for @setSyncSwitchConfirm.
  ///
  /// In it, this message translates to:
  /// **'Sposta su Drive'**
  String get setSyncSwitchConfirm;

  /// No description provided for @setSyncInactiveNote.
  ///
  /// In it, this message translates to:
  /// **'Configurato, ma non in uso: la sincronizzazione va sull\'altra destinazione.'**
  String get setSyncInactiveNote;

  /// No description provided for @libPendingNewDrive.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{«{names}» non è ancora su Google Drive} other{{count} taccuini non sono ancora su Google Drive: {names}}}'**
  String libPendingNewDrive(int count, String names);

  /// No description provided for @libPendingNewServer.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{«{names}» non è ancora sul tuo server} other{{count} taccuini non sono ancora sul tuo server: {names}}}'**
  String libPendingNewServer(int count, String names);

  /// No description provided for @libPendingChanges.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Modifiche a «{names}» non ancora caricate} other{Modifiche a {count} taccuini non ancora caricate: {names}}}'**
  String libPendingChanges(int count, String names);

  /// No description provided for @libPendingUploadsHint.
  ///
  /// In it, this message translates to:
  /// **'Intanto restano su questo dispositivo. Lascia l\'app aperta un momento.'**
  String get libPendingUploadsHint;

  /// No description provided for @libDeleteRemotePending.
  ///
  /// In it, this message translates to:
  /// **'Eliminato qui. Rimozione dal cloud non riuscita: verrà ritentata in automatico.'**
  String get libDeleteRemotePending;

  /// No description provided for @libPendingRemoteDeletes.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} taccuino eliminato qui, ancora da togliere dal cloud} other{{count} taccuini eliminati qui, ancora da togliere dal cloud}}'**
  String libPendingRemoteDeletes(int count);

  /// No description provided for @libPendingRemoteDeletesHint.
  ///
  /// In it, this message translates to:
  /// **'Finché non va via, gli altri dispositivi possono ancora vederlo. Nuovo tentativo appena la connessione torna.'**
  String get libPendingRemoteDeletesHint;

  /// No description provided for @libServerUnreachable.
  ///
  /// In it, this message translates to:
  /// **'Server non raggiungibile'**
  String get libServerUnreachable;

  /// No description provided for @libServerUnreachableHint.
  ///
  /// In it, this message translates to:
  /// **'Le modifiche restano su questo dispositivo e si caricano appena torna la connessione.'**
  String get libServerUnreachableHint;

  /// No description provided for @libStorageFullDrive.
  ///
  /// In it, this message translates to:
  /// **'Il tuo Google Drive è pieno'**
  String get libStorageFullDrive;

  /// No description provided for @libStorageFullServer.
  ///
  /// In it, this message translates to:
  /// **'Il tuo server non ha più spazio'**
  String get libStorageFullServer;

  /// No description provided for @libStorageFullBody.
  ///
  /// In it, this message translates to:
  /// **'I taccuini restano al sicuro su questo dispositivo, ma non possono essere caricati finché non liberi spazio. Lo spazio di Google Drive è condiviso con Gmail e Foto.'**
  String get libStorageFullBody;

  /// No description provided for @libStorageFullBodyServer.
  ///
  /// In it, this message translates to:
  /// **'I taccuini restano al sicuro su questo dispositivo, ma non possono essere caricati finché non viene liberato spazio sul server.'**
  String get libStorageFullBodyServer;

  /// No description provided for @libKeepOnDevice.
  ///
  /// In it, this message translates to:
  /// **'Tieni solo su questo dispositivo'**
  String get libKeepOnDevice;

  /// No description provided for @libResumeSync.
  ///
  /// In it, this message translates to:
  /// **'Torna a sincronizzare questo taccuino'**
  String get libResumeSync;

  /// No description provided for @libKeepOnDeviceTitle.
  ///
  /// In it, this message translates to:
  /// **'Tenere questo taccuino solo qui?'**
  String get libKeepOnDeviceTitle;

  /// No description provided for @libKeepOnDeviceBody.
  ///
  /// In it, this message translates to:
  /// **'Smette di essere caricato e gli altri dispositivi non lo riceveranno più. Su questo dispositivo resta pienamente utilizzabile.'**
  String get libKeepOnDeviceBody;

  /// No description provided for @libKeepOnDeviceRemoveCopy.
  ///
  /// In it, this message translates to:
  /// **'Elimina anche la copia già caricata'**
  String get libKeepOnDeviceRemoveCopy;

  /// No description provided for @libKeepOnDeviceConfirm.
  ///
  /// In it, this message translates to:
  /// **'Tieni solo qui'**
  String get libKeepOnDeviceConfirm;

  /// No description provided for @libLocalOnlyDone.
  ///
  /// In it, this message translates to:
  /// **'Tenuto solo su questo dispositivo.'**
  String get libLocalOnlyDone;

  /// No description provided for @syncLocalOnlyTooltip.
  ///
  /// In it, this message translates to:
  /// **'Tenuto solo su questo dispositivo'**
  String get syncLocalOnlyTooltip;

  /// No description provided for @libFreeSpace.
  ///
  /// In it, this message translates to:
  /// **'Libera spazio su questo dispositivo'**
  String get libFreeSpace;

  /// No description provided for @libKeepOnThisDevice.
  ///
  /// In it, this message translates to:
  /// **'Scarica su questo dispositivo'**
  String get libKeepOnThisDevice;

  /// No description provided for @libFreeSpaceTitle.
  ///
  /// In it, this message translates to:
  /// **'Togliere questo taccuino da questo dispositivo?'**
  String get libFreeSpaceTitle;

  /// No description provided for @libFreeSpaceBody.
  ///
  /// In it, this message translates to:
  /// **'Il taccuino resta sul remoto e sugli altri dispositivi. Qui diventa una scheda da toccare per riscaricarlo. Fino ad allora non si apre offline e la ricerca non guarda al suo interno.'**
  String get libFreeSpaceBody;

  /// No description provided for @libFreeSpaceConfirm.
  ///
  /// In it, this message translates to:
  /// **'Libera spazio'**
  String get libFreeSpaceConfirm;

  /// No description provided for @libFreeSpaceDone.
  ///
  /// In it, this message translates to:
  /// **'Tolto da questo dispositivo. Liberati {size}.'**
  String libFreeSpaceDone(String size);

  /// No description provided for @libFreeSpaceNotSynced.
  ///
  /// In it, this message translates to:
  /// **'Questo taccuino ha modifiche che il remoto non ha ancora. Sarà possibile una volta caricate.'**
  String get libFreeSpaceNotSynced;

  /// No description provided for @libFreeSpaceOpenNotebook.
  ///
  /// In it, this message translates to:
  /// **'Chiudi prima il taccuino.'**
  String get libFreeSpaceOpenNotebook;

  /// No description provided for @libKeepOnThisDeviceDone.
  ///
  /// In it, this message translates to:
  /// **'Verrà di nuovo scaricato su questo dispositivo.'**
  String get libKeepOnThisDeviceDone;

  /// No description provided for @syncNotOnDeviceTooltip.
  ///
  /// In it, this message translates to:
  /// **'Sul remoto, non su questo dispositivo'**
  String get syncNotOnDeviceTooltip;

  /// No description provided for @onbDriveShort.
  ///
  /// In it, this message translates to:
  /// **'Google Drive'**
  String get onbDriveShort;

  /// No description provided for @onbDriveUnavailable.
  ///
  /// In it, this message translates to:
  /// **'Non disponibile in questa build'**
  String get onbDriveUnavailable;

  /// No description provided for @onbLicenseNote.
  ///
  /// In it, this message translates to:
  /// **'Software libero e open source (AGPL-3.0). \"AbelNotes\" è un marchio del progetto.'**
  String get onbLicenseNote;

  /// No description provided for @logConnectionError.
  ///
  /// In it, this message translates to:
  /// **'Errore di connessione: {error}'**
  String logConnectionError(String error);

  /// No description provided for @logCertificateChanged.
  ///
  /// In it, this message translates to:
  /// **'Il certificato del server è cambiato rispetto all\'ultima connessione. Se sei stato tu (es. rinnovo certificato), vai in Impostazioni > Sincronizzazione per confermare la nuova impronta.'**
  String get logCertificateChanged;

  /// No description provided for @logCertConfirmTitle.
  ///
  /// In it, this message translates to:
  /// **'Verifica identità del server'**
  String get logCertConfirmTitle;

  /// No description provided for @logCertConfirmBody.
  ///
  /// In it, this message translates to:
  /// **'Prima connessione a questo server. Confronta questa impronta con quella del tuo server (es. da riga di comando) prima di continuare:'**
  String get logCertConfirmBody;

  /// No description provided for @logCertConfirmTrust.
  ///
  /// In it, this message translates to:
  /// **'Mi fido, continua'**
  String get logCertConfirmTrust;

  /// No description provided for @logBackTooltip.
  ///
  /// In it, this message translates to:
  /// **'Indietro'**
  String get logBackTooltip;

  /// No description provided for @logTitle.
  ///
  /// In it, this message translates to:
  /// **'Connetti il tuo Nextcloud'**
  String get logTitle;

  /// No description provided for @logSubtitle.
  ///
  /// In it, this message translates to:
  /// **'Qualsiasi server WebDAV / Nextcloud (VPS, self-hosted, LAN). Nessun cloud di terze parti.'**
  String get logSubtitle;

  /// No description provided for @logServerUrlLabel.
  ///
  /// In it, this message translates to:
  /// **'URL Server'**
  String get logServerUrlLabel;

  /// No description provided for @logServerUrlHint.
  ///
  /// In it, this message translates to:
  /// **'https://cloud.example.com'**
  String get logServerUrlHint;

  /// No description provided for @logServerUrlRequired.
  ///
  /// In it, this message translates to:
  /// **'Inserisci l\'URL del server'**
  String get logServerUrlRequired;

  /// No description provided for @logServerUrlInvalid.
  ///
  /// In it, this message translates to:
  /// **'Deve iniziare con http:// o https://'**
  String get logServerUrlInvalid;

  /// No description provided for @logUsernameLabel.
  ///
  /// In it, this message translates to:
  /// **'Nome utente'**
  String get logUsernameLabel;

  /// No description provided for @logUsernameRequired.
  ///
  /// In it, this message translates to:
  /// **'Nome utente richiesto'**
  String get logUsernameRequired;

  /// No description provided for @logPasswordLabel.
  ///
  /// In it, this message translates to:
  /// **'Password / App Password'**
  String get logPasswordLabel;

  /// No description provided for @logPasswordRequired.
  ///
  /// In it, this message translates to:
  /// **'Password richiesta'**
  String get logPasswordRequired;

  /// No description provided for @logAppPasswordHint.
  ///
  /// In it, this message translates to:
  /// **'Consigliato: una App Password generata dalle impostazioni di Nextcloud.'**
  String get logAppPasswordHint;

  /// No description provided for @logServerTypeNextcloud.
  ///
  /// In it, this message translates to:
  /// **'Nextcloud / ownCloud'**
  String get logServerTypeNextcloud;

  /// No description provided for @logServerTypeWebdav.
  ///
  /// In it, this message translates to:
  /// **'Altro WebDAV'**
  String get logServerTypeWebdav;

  /// No description provided for @logServerUrlHintWebdav.
  ///
  /// In it, this message translates to:
  /// **'https://dav.example.com/cartella'**
  String get logServerUrlHintWebdav;

  /// No description provided for @logWebdavExperimental.
  ///
  /// In it, this message translates to:
  /// **'I backend WebDAV generici (Synology, Seafile, rclone…) sono sperimentali: solo Nextcloud è testato a fondo. Tieni un backup dei tuoi taccuini.'**
  String get logWebdavExperimental;

  /// No description provided for @logWebdavUrlHint.
  ///
  /// In it, this message translates to:
  /// **'URL WebDAV completo, percorso incluso (es. Synology https://nas:5006/home, Seafile https://server/seafdav). La condivisione link non è disponibile su WebDAV generico.'**
  String get logWebdavUrlHint;

  /// No description provided for @logConnectButton.
  ///
  /// In it, this message translates to:
  /// **'Connetti'**
  String get logConnectButton;

  /// No description provided for @chromeBackToLibraryTooltip.
  ///
  /// In it, this message translates to:
  /// **'Torna alla libreria'**
  String get chromeBackToLibraryTooltip;

  /// No description provided for @chromeLibrary.
  ///
  /// In it, this message translates to:
  /// **'Libreria'**
  String get chromeLibrary;

  /// No description provided for @chromeUnsaved.
  ///
  /// In it, this message translates to:
  /// **'Non salvato'**
  String get chromeUnsaved;

  /// No description provided for @chromeMouseDrawsTooltip.
  ///
  /// In it, this message translates to:
  /// **'Il mouse disegna. Tocca per usarlo come selezione'**
  String get chromeMouseDrawsTooltip;

  /// No description provided for @chromeMouseSelectsTooltip.
  ///
  /// In it, this message translates to:
  /// **'Il mouse seleziona. Tocca per disegnare col mouse'**
  String get chromeMouseSelectsTooltip;

  /// No description provided for @chromeUndo.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get chromeUndo;

  /// No description provided for @chromeRedo.
  ///
  /// In it, this message translates to:
  /// **'Ripeti'**
  String get chromeRedo;

  /// No description provided for @chromeAllPages.
  ///
  /// In it, this message translates to:
  /// **'Tutte le pagine'**
  String get chromeAllPages;

  /// No description provided for @chromePrevPage.
  ///
  /// In it, this message translates to:
  /// **'Pagina precedente'**
  String get chromePrevPage;

  /// No description provided for @chromeNextPage.
  ///
  /// In it, this message translates to:
  /// **'Pagina successiva'**
  String get chromeNextPage;

  /// No description provided for @chromePinPages.
  ///
  /// In it, this message translates to:
  /// **'Fissa accanto alla pagina'**
  String get chromePinPages;

  /// No description provided for @chromeUnpinPages.
  ///
  /// In it, this message translates to:
  /// **'Sblocca le pagine'**
  String get chromeUnpinPages;

  /// No description provided for @chromePageIndicator.
  ///
  /// In it, this message translates to:
  /// **'{current} / {total}'**
  String chromePageIndicator(String current, int total);

  /// No description provided for @chromePageShort.
  ///
  /// In it, this message translates to:
  /// **'Pagina'**
  String get chromePageShort;

  /// No description provided for @chromeAddPage.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi pagina'**
  String get chromeAddPage;

  /// No description provided for @chromeSymbols.
  ///
  /// In it, this message translates to:
  /// **'Simboli'**
  String get chromeSymbols;

  /// No description provided for @chromeExport.
  ///
  /// In it, this message translates to:
  /// **'Esporta'**
  String get chromeExport;

  /// No description provided for @chromeMore.
  ///
  /// In it, this message translates to:
  /// **'Altro'**
  String get chromeMore;

  /// No description provided for @chromeInsert.
  ///
  /// In it, this message translates to:
  /// **'Inserisci'**
  String get chromeInsert;

  /// No description provided for @chromeToolPen.
  ///
  /// In it, this message translates to:
  /// **'Penna · P'**
  String get chromeToolPen;

  /// No description provided for @chromeToolHighlighter.
  ///
  /// In it, this message translates to:
  /// **'Evidenziatore'**
  String get chromeToolHighlighter;

  /// No description provided for @chromeToolEraser.
  ///
  /// In it, this message translates to:
  /// **'Gomma · E'**
  String get chromeToolEraser;

  /// No description provided for @chromeToolLasso.
  ///
  /// In it, this message translates to:
  /// **'Lasso · L'**
  String get chromeToolLasso;

  /// No description provided for @chromeToolText.
  ///
  /// In it, this message translates to:
  /// **'Testo · T'**
  String get chromeToolText;

  /// No description provided for @chromeToolLaser.
  ///
  /// In it, this message translates to:
  /// **'Laser'**
  String get chromeToolLaser;

  /// No description provided for @chromeToolPan.
  ///
  /// In it, this message translates to:
  /// **'Mano · H'**
  String get chromeToolPan;

  /// No description provided for @chromeDragToMoveBar.
  ///
  /// In it, this message translates to:
  /// **'Trascina per spostare la barra'**
  String get chromeDragToMoveBar;

  /// No description provided for @chromeHoldForOptions.
  ///
  /// In it, this message translates to:
  /// **'Tieni premuto o clic destro per le opzioni'**
  String get chromeHoldForOptions;

  /// No description provided for @chromeQuickPen.
  ///
  /// In it, this message translates to:
  /// **'Penna rapida {n}'**
  String chromeQuickPen(int n);

  /// No description provided for @chromeAutoShape.
  ///
  /// In it, this message translates to:
  /// **'Auto-forma'**
  String get chromeAutoShape;

  /// No description provided for @chromeLabelPen.
  ///
  /// In it, this message translates to:
  /// **'Penna'**
  String get chromeLabelPen;

  /// No description provided for @chromeLabelBallpoint.
  ///
  /// In it, this message translates to:
  /// **'Penna a sfera'**
  String get chromeLabelBallpoint;

  /// No description provided for @chromeLabelBrush.
  ///
  /// In it, this message translates to:
  /// **'Pennello'**
  String get chromeLabelBrush;

  /// No description provided for @chromeLabelCalligraphy.
  ///
  /// In it, this message translates to:
  /// **'Calligrafia'**
  String get chromeLabelCalligraphy;

  /// No description provided for @chromeLabelEraser.
  ///
  /// In it, this message translates to:
  /// **'Gomma'**
  String get chromeLabelEraser;

  /// No description provided for @chromeLabelLasso.
  ///
  /// In it, this message translates to:
  /// **'Lasso'**
  String get chromeLabelLasso;

  /// No description provided for @chromeLabelText.
  ///
  /// In it, this message translates to:
  /// **'Testo'**
  String get chromeLabelText;

  /// No description provided for @chromeLabelShape.
  ///
  /// In it, this message translates to:
  /// **'Forma'**
  String get chromeLabelShape;

  /// No description provided for @chromeLabelImage.
  ///
  /// In it, this message translates to:
  /// **'Immagine'**
  String get chromeLabelImage;

  /// No description provided for @chromeLabelPan.
  ///
  /// In it, this message translates to:
  /// **'Mano'**
  String get chromeLabelPan;

  /// No description provided for @chromeColorSection.
  ///
  /// In it, this message translates to:
  /// **'Colore'**
  String get chromeColorSection;

  /// No description provided for @chromeColorEditHint.
  ///
  /// In it, this message translates to:
  /// **'Tieni premuto un colore per cambiarlo'**
  String get chromeColorEditHint;

  /// No description provided for @chromeRecentColors.
  ///
  /// In it, this message translates to:
  /// **'Recenti'**
  String get chromeRecentColors;

  /// No description provided for @chromeThicknessSection.
  ///
  /// In it, this message translates to:
  /// **'Spessore'**
  String get chromeThicknessSection;

  /// No description provided for @chromeThicknessPx.
  ///
  /// In it, this message translates to:
  /// **'{value} px'**
  String chromeThicknessPx(String value);

  /// No description provided for @chromePreview.
  ///
  /// In it, this message translates to:
  /// **'Anteprima'**
  String get chromePreview;

  /// No description provided for @chromeModeSection.
  ///
  /// In it, this message translates to:
  /// **'Modalità'**
  String get chromeModeSection;

  /// No description provided for @chromeEraserPerArea.
  ///
  /// In it, this message translates to:
  /// **'Per area'**
  String get chromeEraserPerArea;

  /// No description provided for @chromeEraserPerStroke.
  ///
  /// In it, this message translates to:
  /// **'Per tratto'**
  String get chromeEraserPerStroke;

  /// No description provided for @chromeSizeSection.
  ///
  /// In it, this message translates to:
  /// **'Dimensione'**
  String get chromeSizeSection;

  /// No description provided for @chromePresetOverwrite.
  ///
  /// In it, this message translates to:
  /// **'Sovrascrivi con corrente'**
  String get chromePresetOverwrite;

  /// No description provided for @chromePresetReset.
  ///
  /// In it, this message translates to:
  /// **'Ripristina predefinita'**
  String get chromePresetReset;

  /// No description provided for @chromeNoPages.
  ///
  /// In it, this message translates to:
  /// **'Nessuna pagina'**
  String get chromeNoPages;

  /// No description provided for @chromePrevPageTooltip.
  ///
  /// In it, this message translates to:
  /// **'Pagina precedente {number}. Tocca per tornare indietro'**
  String chromePrevPageTooltip(int number);

  /// No description provided for @chromePageOfChapterTooltip.
  ///
  /// In it, this message translates to:
  /// **'Pagina {number} del capitolo · pagina {globalNumber} del taccuino'**
  String chromePageOfChapterTooltip(int number, int globalNumber);

  /// No description provided for @chromePageTooltip.
  ///
  /// In it, this message translates to:
  /// **'Pagina {number}'**
  String chromePageTooltip(int number);

  /// No description provided for @chromeHexLabel.
  ///
  /// In it, this message translates to:
  /// **'Esadecimale'**
  String get chromeHexLabel;

  /// No description provided for @chromeCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get chromeCancel;

  /// No description provided for @chromeApply.
  ///
  /// In it, this message translates to:
  /// **'Applica'**
  String get chromeApply;

  /// No description provided for @pmCreateChapterFirst.
  ///
  /// In it, this message translates to:
  /// **'Crea prima almeno un capitolo.'**
  String get pmCreateChapterFirst;

  /// No description provided for @pmDeletePagesConfirm.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Eliminare 1 pagina?} other{Eliminare {count} pagine?}}'**
  String pmDeletePagesConfirm(int count);

  /// No description provided for @pmActionCannotBeUndone.
  ///
  /// In it, this message translates to:
  /// **'Questa azione non può essere annullata.'**
  String get pmActionCannotBeUndone;

  /// No description provided for @pmCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get pmCancel;

  /// No description provided for @pmDelete.
  ///
  /// In it, this message translates to:
  /// **'Elimina'**
  String get pmDelete;

  /// No description provided for @pmSelectedCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 selezionata} other{{count} selezionate}}'**
  String pmSelectedCount(int count);

  /// No description provided for @pmGoToPageTooltip.
  ///
  /// In it, this message translates to:
  /// **'Vai alla pagina…'**
  String get pmGoToPageTooltip;

  /// No description provided for @pmAddPage.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi pagina'**
  String get pmAddPage;

  /// No description provided for @pmClose.
  ///
  /// In it, this message translates to:
  /// **'Chiudi'**
  String get pmClose;

  /// No description provided for @pmNewChapter.
  ///
  /// In it, this message translates to:
  /// **'Nuovo capitolo'**
  String get pmNewChapter;

  /// No description provided for @pmChapterNameHint.
  ///
  /// In it, this message translates to:
  /// **'Nome capitolo'**
  String get pmChapterNameHint;

  /// No description provided for @pmPageDeleted.
  ///
  /// In it, this message translates to:
  /// **'Pagina {number} eliminata'**
  String pmPageDeleted(int number);

  /// No description provided for @pmUndo.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get pmUndo;

  /// No description provided for @pmAssignChapter.
  ///
  /// In it, this message translates to:
  /// **'Assegna capitolo'**
  String get pmAssignChapter;

  /// No description provided for @pmRename.
  ///
  /// In it, this message translates to:
  /// **'Rinomina'**
  String get pmRename;

  /// No description provided for @pmRenameChapter.
  ///
  /// In it, this message translates to:
  /// **'Rinomina capitolo'**
  String get pmRenameChapter;

  /// No description provided for @pmDeleteChapter.
  ///
  /// In it, this message translates to:
  /// **'Elimina capitolo'**
  String get pmDeleteChapter;

  /// No description provided for @pmDeleteChapterConfirm.
  ///
  /// In it, this message translates to:
  /// **'Eliminare \"{title}\"? Le pagine al suo interno resteranno ma senza capitolo.'**
  String pmDeleteChapterConfirm(String title);

  /// No description provided for @pmGoToPage.
  ///
  /// In it, this message translates to:
  /// **'Vai alla pagina'**
  String get pmGoToPage;

  /// No description provided for @pmPageRangeHint.
  ///
  /// In it, this message translates to:
  /// **'1–{max}'**
  String pmPageRangeHint(int max);

  /// No description provided for @pmGo.
  ///
  /// In it, this message translates to:
  /// **'Vai'**
  String get pmGo;

  /// No description provided for @pmOk.
  ///
  /// In it, this message translates to:
  /// **'OK'**
  String get pmOk;

  /// No description provided for @pmInsertBefore.
  ///
  /// In it, this message translates to:
  /// **'Inserisci prima'**
  String get pmInsertBefore;

  /// No description provided for @pmInsertAfter.
  ///
  /// In it, this message translates to:
  /// **'Inserisci dopo'**
  String get pmInsertAfter;

  /// No description provided for @pmDuplicate.
  ///
  /// In it, this message translates to:
  /// **'Duplica'**
  String get pmDuplicate;

  /// No description provided for @pmMoveTo.
  ///
  /// In it, this message translates to:
  /// **'Sposta a pagina…'**
  String get pmMoveTo;

  /// No description provided for @pmMove.
  ///
  /// In it, this message translates to:
  /// **'Sposta'**
  String get pmMove;

  /// No description provided for @pmMoveToPage.
  ///
  /// In it, this message translates to:
  /// **'Sposta a pagina'**
  String get pmMoveToPage;

  /// No description provided for @pmChapterEllipsis.
  ///
  /// In it, this message translates to:
  /// **'Capitolo…'**
  String get pmChapterEllipsis;

  /// No description provided for @pmCorruptAssetTooltip.
  ///
  /// In it, this message translates to:
  /// **'Asset corrotto sul server (troncato). Ri-importa il PDF originale per recuperare'**
  String get pmCorruptAssetTooltip;

  /// No description provided for @pmLoadingImageTooltip.
  ///
  /// In it, this message translates to:
  /// **'Caricamento immagine dal server…'**
  String get pmLoadingImageTooltip;

  /// No description provided for @tedInsertTextTitle.
  ///
  /// In it, this message translates to:
  /// **'Inserisci testo'**
  String get tedInsertTextTitle;

  /// No description provided for @tedEditTextTitle.
  ///
  /// In it, this message translates to:
  /// **'Modifica testo'**
  String get tedEditTextTitle;

  /// No description provided for @tedBoldTooltip.
  ///
  /// In it, this message translates to:
  /// **'Grassetto (Ctrl+B)'**
  String get tedBoldTooltip;

  /// No description provided for @tedItalicTooltip.
  ///
  /// In it, this message translates to:
  /// **'Corsivo (Ctrl+I)'**
  String get tedItalicTooltip;

  /// No description provided for @tedUnderlineTooltip.
  ///
  /// In it, this message translates to:
  /// **'Sottolineato (Ctrl+U)'**
  String get tedUnderlineTooltip;

  /// No description provided for @tedStrikethroughTooltip.
  ///
  /// In it, this message translates to:
  /// **'Barrato'**
  String get tedStrikethroughTooltip;

  /// No description provided for @tedAlignLeft.
  ///
  /// In it, this message translates to:
  /// **'Sinistra'**
  String get tedAlignLeft;

  /// No description provided for @tedAlignCenter.
  ///
  /// In it, this message translates to:
  /// **'Centro'**
  String get tedAlignCenter;

  /// No description provided for @tedAlignRight.
  ///
  /// In it, this message translates to:
  /// **'Destra'**
  String get tedAlignRight;

  /// No description provided for @tedWriteHereHint.
  ///
  /// In it, this message translates to:
  /// **'Scrivi qui…'**
  String get tedWriteHereHint;

  /// No description provided for @tedCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get tedCancel;

  /// No description provided for @tedInsert.
  ///
  /// In it, this message translates to:
  /// **'Inserisci'**
  String get tedInsert;

  /// No description provided for @cropTitle.
  ///
  /// In it, this message translates to:
  /// **'Ritaglia immagine'**
  String get cropTitle;

  /// No description provided for @cropCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get cropCancel;

  /// No description provided for @cropConfirm.
  ///
  /// In it, this message translates to:
  /// **'Ritaglia'**
  String get cropConfirm;

  /// No description provided for @imgFontSmaller.
  ///
  /// In it, this message translates to:
  /// **'Testo più piccolo'**
  String get imgFontSmaller;

  /// No description provided for @imgFontLarger.
  ///
  /// In it, this message translates to:
  /// **'Testo più grande'**
  String get imgFontLarger;

  /// No description provided for @imgCrop.
  ///
  /// In it, this message translates to:
  /// **'Ritaglia'**
  String get imgCrop;

  /// No description provided for @imgCopy.
  ///
  /// In it, this message translates to:
  /// **'Copia'**
  String get imgCopy;

  /// No description provided for @imgUnlock.
  ///
  /// In it, this message translates to:
  /// **'Sblocca'**
  String get imgUnlock;

  /// No description provided for @imgLock.
  ///
  /// In it, this message translates to:
  /// **'Blocca'**
  String get imgLock;

  /// No description provided for @imgDelete.
  ///
  /// In it, this message translates to:
  /// **'Elimina'**
  String get imgDelete;

  /// No description provided for @imgDeselect.
  ///
  /// In it, this message translates to:
  /// **'Deseleziona'**
  String get imgDeselect;

  /// No description provided for @imgMoreActions.
  ///
  /// In it, this message translates to:
  /// **'Altre azioni'**
  String get imgMoreActions;

  /// No description provided for @imgBringToFront.
  ///
  /// In it, this message translates to:
  /// **'In primo piano'**
  String get imgBringToFront;

  /// No description provided for @imgSendToBack.
  ///
  /// In it, this message translates to:
  /// **'Dietro a tutto'**
  String get imgSendToBack;

  /// No description provided for @imgComment.
  ///
  /// In it, this message translates to:
  /// **'Commento'**
  String get imgComment;

  /// No description provided for @imgFlipHChecked.
  ///
  /// In it, this message translates to:
  /// **'Rifletti H ✓'**
  String get imgFlipHChecked;

  /// No description provided for @imgFlipH.
  ///
  /// In it, this message translates to:
  /// **'Rifletti H'**
  String get imgFlipH;

  /// No description provided for @imgCut.
  ///
  /// In it, this message translates to:
  /// **'Taglia'**
  String get imgCut;

  /// No description provided for @syncOkTooltip.
  ///
  /// In it, this message translates to:
  /// **'Sincronizzato'**
  String get syncOkTooltip;

  /// No description provided for @syncPendingTooltip.
  ///
  /// In it, this message translates to:
  /// **'In sincronia…'**
  String get syncPendingTooltip;

  /// No description provided for @syncOfflineTooltip.
  ///
  /// In it, this message translates to:
  /// **'Offline'**
  String get syncOfflineTooltip;

  /// No description provided for @syncConflictTooltip.
  ///
  /// In it, this message translates to:
  /// **'Conflitto'**
  String get syncConflictTooltip;

  /// No description provided for @confDecideLater.
  ///
  /// In it, this message translates to:
  /// **'Decidi più tardi'**
  String get confDecideLater;

  /// No description provided for @confTitlePageDeletedElsewhere.
  ///
  /// In it, this message translates to:
  /// **'Pagina {pageNumber} eliminata altrove'**
  String confTitlePageDeletedElsewhere(int pageNumber);

  /// No description provided for @confTitleConflictPage.
  ///
  /// In it, this message translates to:
  /// **'Conflitto: pagina {pageNumber}'**
  String confTitleConflictPage(int pageNumber);

  /// No description provided for @confDeletionExplainer.
  ///
  /// In it, this message translates to:
  /// **'Hai modificato questa pagina, ma un altro dispositivo l\'ha eliminata. Vuoi mantenerla o eliminarla?'**
  String get confDeletionExplainer;

  /// No description provided for @confKeepPage.
  ///
  /// In it, this message translates to:
  /// **'Mantieni la pagina'**
  String get confKeepPage;

  /// No description provided for @confLocalYours.
  ///
  /// In it, this message translates to:
  /// **'Locale (tuo)'**
  String get confLocalYours;

  /// No description provided for @confRemoteOtherDevice.
  ///
  /// In it, this message translates to:
  /// **'Remoto (altro dispositivo)'**
  String get confRemoteOtherDevice;

  /// No description provided for @confKeepAllLocal.
  ///
  /// In it, this message translates to:
  /// **'Tieni tutti locali'**
  String get confKeepAllLocal;

  /// No description provided for @confAcceptAllRemote.
  ///
  /// In it, this message translates to:
  /// **'Accetta tutti remoti'**
  String get confAcceptAllRemote;

  /// No description provided for @confProgressIndicator.
  ///
  /// In it, this message translates to:
  /// **'{current} / {total}  ({decided, plural, one{{decided} deciso} other{{decided} decisi}})'**
  String confProgressIndicator(int current, int total, num decided);

  /// No description provided for @confApplyChoices.
  ///
  /// In it, this message translates to:
  /// **'Applica scelte'**
  String get confApplyChoices;

  /// No description provided for @confDecidedProgress.
  ///
  /// In it, this message translates to:
  /// **'{decided}/{total} {total, plural, one{deciso} other{decisi}}'**
  String confDecidedProgress(int decided, num total);

  /// No description provided for @confJumpToConflict.
  ///
  /// In it, this message translates to:
  /// **'Vai al conflitto'**
  String get confJumpToConflict;

  /// No description provided for @confJumpDecidedCount.
  ///
  /// In it, this message translates to:
  /// **'{decided}/{total} decisi'**
  String confJumpDecidedCount(int decided, int total);

  /// No description provided for @confJumpItemPage.
  ///
  /// In it, this message translates to:
  /// **'Pag. {pageNumber}'**
  String confJumpItemPage(int pageNumber);

  /// No description provided for @confJumpItemPageWithChapter.
  ///
  /// In it, this message translates to:
  /// **'Pag. {pageNumber} · {chapterName}'**
  String confJumpItemPageWithChapter(int pageNumber, String chapterName);

  /// No description provided for @confDismissDialogTitle.
  ///
  /// In it, this message translates to:
  /// **'Annullare?'**
  String get confDismissDialogTitle;

  /// No description provided for @confDismissDialogBody.
  ///
  /// In it, this message translates to:
  /// **'Le scelte non applicate verranno perse. La versione locale verrà mantenuta.'**
  String get confDismissDialogBody;

  /// No description provided for @confContinue.
  ///
  /// In it, this message translates to:
  /// **'Continua'**
  String get confContinue;

  /// No description provided for @confCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get confCancel;

  /// No description provided for @confModifiedJustNow.
  ///
  /// In it, this message translates to:
  /// **'Adesso'**
  String get confModifiedJustNow;

  /// No description provided for @confModifiedMinutesAgo.
  ///
  /// In it, this message translates to:
  /// **'{minutes} min fa'**
  String confModifiedMinutesAgo(int minutes);

  /// No description provided for @confModifiedHoursAgo.
  ///
  /// In it, this message translates to:
  /// **'{hours, plural, one{{hours} ora fa} other{{hours} ore fa}}'**
  String confModifiedHoursAgo(num hours);

  /// No description provided for @confDeletePage.
  ///
  /// In it, this message translates to:
  /// **'Elimina la pagina'**
  String get confDeletePage;

  /// No description provided for @confAsOnOtherDevice.
  ///
  /// In it, this message translates to:
  /// **'Come sull\'altro dispositivo'**
  String get confAsOnOtherDevice;

  /// No description provided for @symNewLibraryTitle.
  ///
  /// In it, this message translates to:
  /// **'Nuova libreria'**
  String get symNewLibraryTitle;

  /// No description provided for @symNewLibraryHint.
  ///
  /// In it, this message translates to:
  /// **'Inserisci il nome della libreria'**
  String get symNewLibraryHint;

  /// No description provided for @symRenameLibraryTitle.
  ///
  /// In it, this message translates to:
  /// **'Rinomina libreria'**
  String get symRenameLibraryTitle;

  /// No description provided for @symNewNameHint.
  ///
  /// In it, this message translates to:
  /// **'Nuovo nome'**
  String get symNewNameHint;

  /// No description provided for @symDeleteLibraryTitle.
  ///
  /// In it, this message translates to:
  /// **'Elimina libreria'**
  String get symDeleteLibraryTitle;

  /// No description provided for @symDeleteLibraryConfirm.
  ///
  /// In it, this message translates to:
  /// **'Elimina \"{name}\" e tutti i suoi simboli?'**
  String symDeleteLibraryConfirm(String name);

  /// No description provided for @symCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get symCancel;

  /// No description provided for @symDelete.
  ///
  /// In it, this message translates to:
  /// **'Elimina'**
  String get symDelete;

  /// No description provided for @symRenameSymbolTitle.
  ///
  /// In it, this message translates to:
  /// **'Rinomina simbolo'**
  String get symRenameSymbolTitle;

  /// No description provided for @symPanelTitle.
  ///
  /// In it, this message translates to:
  /// **'Librerie simboli'**
  String get symPanelTitle;

  /// No description provided for @symNoLibraries.
  ///
  /// In it, this message translates to:
  /// **'Nessuna libreria'**
  String get symNoLibraries;

  /// No description provided for @symNew.
  ///
  /// In it, this message translates to:
  /// **'Nuova'**
  String get symNew;

  /// No description provided for @symSelectLibrary.
  ///
  /// In it, this message translates to:
  /// **'Seleziona una libreria'**
  String get symSelectLibrary;

  /// No description provided for @symNoSymbolsHint.
  ///
  /// In it, this message translates to:
  /// **'Nessun simbolo\nSeleziona elementi con il lazo e premi ✚'**
  String get symNoSymbolsHint;

  /// No description provided for @symLassoSaveHint.
  ///
  /// In it, this message translates to:
  /// **'Seleziona elementi con il lazo → ✚ per salvare nella libreria attiva'**
  String get symLassoSaveHint;

  /// No description provided for @symRename.
  ///
  /// In it, this message translates to:
  /// **'Rinomina'**
  String get symRename;

  /// No description provided for @symInsert.
  ///
  /// In it, this message translates to:
  /// **'Inserisci'**
  String get symInsert;

  /// No description provided for @symOk.
  ///
  /// In it, this message translates to:
  /// **'OK'**
  String get symOk;

  /// No description provided for @rcbBannerTitle.
  ///
  /// In it, this message translates to:
  /// **'Modifiche da un altro dispositivo'**
  String get rcbBannerTitle;

  /// No description provided for @rcbSeeDetails.
  ///
  /// In it, this message translates to:
  /// **'Vedi dettagli'**
  String get rcbSeeDetails;

  /// No description provided for @rcbDismiss.
  ///
  /// In it, this message translates to:
  /// **'Ignora'**
  String get rcbDismiss;

  /// No description provided for @rcbIncomingChanges.
  ///
  /// In it, this message translates to:
  /// **'Modifiche in arrivo'**
  String get rcbIncomingChanges;

  /// No description provided for @rcbTapPageHint.
  ///
  /// In it, this message translates to:
  /// **'Tocca una pagina per applicare e andare lì'**
  String get rcbTapPageHint;

  /// No description provided for @rcbNewImagesCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 nuova immagine} other{{count} nuove immagini}}'**
  String rcbNewImagesCount(num count);

  /// No description provided for @rcbKeepMine.
  ///
  /// In it, this message translates to:
  /// **'Mantieni i miei'**
  String get rcbKeepMine;

  /// No description provided for @rcbApplyAll.
  ///
  /// In it, this message translates to:
  /// **'Applica tutto'**
  String get rcbApplyAll;

  /// No description provided for @rcbBadgeNew.
  ///
  /// In it, this message translates to:
  /// **'NUOVA'**
  String get rcbBadgeNew;

  /// No description provided for @rcbBadgeModified.
  ///
  /// In it, this message translates to:
  /// **'MODIFICATA'**
  String get rcbBadgeModified;

  /// No description provided for @rcbPageTitle.
  ///
  /// In it, this message translates to:
  /// **'Pagina {pageNumber}'**
  String rcbPageTitle(int pageNumber);

  /// No description provided for @rcbContentUpdated.
  ///
  /// In it, this message translates to:
  /// **'Contenuto aggiornato'**
  String get rcbContentUpdated;

  /// No description provided for @rcbSummaryModifiedPages.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} pag. modificata} other{{count} pag. modificate}}'**
  String rcbSummaryModifiedPages(num count);

  /// No description provided for @rcbSummaryNewPages.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} nuova} other{{count} nuove}}'**
  String rcbSummaryNewPages(num count);

  /// No description provided for @rcbSummaryImages.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} immagine} other{{count} immagini}}'**
  String rcbSummaryImages(num count);

  /// No description provided for @rcbChangesDetected.
  ///
  /// In it, this message translates to:
  /// **'Cambiamenti rilevati'**
  String get rcbChangesDetected;

  /// No description provided for @nbUntitled.
  ///
  /// In it, this message translates to:
  /// **'Senza titolo'**
  String get nbUntitled;

  /// No description provided for @nbDefaultChapterTitle.
  ///
  /// In it, this message translates to:
  /// **'Capitolo 1'**
  String get nbDefaultChapterTitle;

  /// No description provided for @nbOpeningNotebook.
  ///
  /// In it, this message translates to:
  /// **'Apertura taccuino…'**
  String get nbOpeningNotebook;

  /// No description provided for @nbDownloadingNotebook.
  ///
  /// In it, this message translates to:
  /// **'Scaricamento taccuino…'**
  String get nbDownloadingNotebook;

  /// No description provided for @nbNotOnDeviceYet.
  ///
  /// In it, this message translates to:
  /// **'Non è ancora su questo dispositivo.'**
  String get nbNotOnDeviceYet;

  /// No description provided for @nbNoLocalCopyOffline.
  ///
  /// In it, this message translates to:
  /// **'Nessuna copia locale di questo taccuino, e non sei connesso a un server per scaricarlo.'**
  String get nbNoLocalCopyOffline;

  /// No description provided for @nbServerDown.
  ///
  /// In it, this message translates to:
  /// **'Il server non risponde: questo taccuino non si può scaricare adesso. Riprova quando torna raggiungibile.'**
  String get nbServerDown;

  /// No description provided for @nbHalfUploaded.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Una pagina di questo taccuino non è ancora caricata} other{{count} pagine di questo taccuino non sono ancora caricate}}. Aprilo sul dispositivo dove lo hai scritto e lascialo finire.'**
  String nbHalfUploaded(int count);

  /// No description provided for @nbOpenFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile aprire: {error}'**
  String nbOpenFailed(String error);

  /// No description provided for @nbSortModifiedDesc.
  ///
  /// In it, this message translates to:
  /// **'Modificati (più recenti)'**
  String get nbSortModifiedDesc;

  /// No description provided for @nbSortModifiedAsc.
  ///
  /// In it, this message translates to:
  /// **'Modificati (meno recenti)'**
  String get nbSortModifiedAsc;

  /// No description provided for @nbSortTitleAsc.
  ///
  /// In it, this message translates to:
  /// **'Titolo A→Z'**
  String get nbSortTitleAsc;

  /// No description provided for @nbSortTitleDesc.
  ///
  /// In it, this message translates to:
  /// **'Titolo Z→A'**
  String get nbSortTitleDesc;

  /// No description provided for @nbSortCreatedDesc.
  ///
  /// In it, this message translates to:
  /// **'Creati (più recenti)'**
  String get nbSortCreatedDesc;

  /// No description provided for @nbSortCreatedAsc.
  ///
  /// In it, this message translates to:
  /// **'Creati (meno recenti)'**
  String get nbSortCreatedAsc;

  /// No description provided for @nbSortColorGroup.
  ///
  /// In it, this message translates to:
  /// **'Colore copertina'**
  String get nbSortColorGroup;

  /// No description provided for @cvFormatTooNew.
  ///
  /// In it, this message translates to:
  /// **'Questo taccuino usa un formato più recente (v{fileVersion}, supportato: v{supportedVersion}). Aggiorna AbelNotes per aprirlo.'**
  String cvFormatTooNew(int fileVersion, int supportedVersion);

  /// No description provided for @setLanguageSystem.
  ///
  /// In it, this message translates to:
  /// **'Sistema'**
  String get setLanguageSystem;

  /// No description provided for @setLanguageEnglish.
  ///
  /// In it, this message translates to:
  /// **'English'**
  String get setLanguageEnglish;

  /// No description provided for @setLanguageSpanish.
  ///
  /// In it, this message translates to:
  /// **'Español'**
  String get setLanguageSpanish;

  /// No description provided for @onbAppName.
  ///
  /// In it, this message translates to:
  /// **'AbelNotes'**
  String get onbAppName;

  /// No description provided for @setAboutAppName.
  ///
  /// In it, this message translates to:
  /// **'AbelNotes'**
  String get setAboutAppName;

  /// No description provided for @chromeLabelHighlighter.
  ///
  /// In it, this message translates to:
  /// **'Evidenziatore'**
  String get chromeLabelHighlighter;

  /// No description provided for @chromeLabelLaser.
  ///
  /// In it, this message translates to:
  /// **'Laser'**
  String get chromeLabelLaser;

  /// No description provided for @importSourceTitle.
  ///
  /// In it, this message translates to:
  /// **'Importa nella libreria'**
  String get importSourceTitle;

  /// No description provided for @importSourceNotebook.
  ///
  /// In it, this message translates to:
  /// **'Taccuino .abelnote'**
  String get importSourceNotebook;

  /// No description provided for @importSourceObsidian.
  ///
  /// In it, this message translates to:
  /// **'Vault Obsidian'**
  String get importSourceObsidian;

  /// No description provided for @importSourceObsidianHint.
  ///
  /// In it, this message translates to:
  /// **'Cartella con file Markdown'**
  String get importSourceObsidianHint;

  /// No description provided for @importSourceNotion.
  ///
  /// In it, this message translates to:
  /// **'Export Notion'**
  String get importSourceNotion;

  /// No description provided for @importSourceNotionHint.
  ///
  /// In it, this message translates to:
  /// **'File .zip (Markdown e CSV)'**
  String get importSourceNotionHint;

  /// No description provided for @importPhaseScanning.
  ///
  /// In it, this message translates to:
  /// **'Analisi sorgente…'**
  String get importPhaseScanning;

  /// No description provided for @importPhaseParsing.
  ///
  /// In it, this message translates to:
  /// **'Lettura file {current} di {total}'**
  String importPhaseParsing(int current, int total);

  /// No description provided for @importPhasePaginating.
  ///
  /// In it, this message translates to:
  /// **'Impaginazione capitolo {current} di {total}'**
  String importPhasePaginating(int current, int total);

  /// No description provided for @importPhasePackaging.
  ///
  /// In it, this message translates to:
  /// **'Creazione taccuino…'**
  String get importPhasePackaging;

  /// No description provided for @importCancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get importCancel;

  /// No description provided for @importCancelled.
  ///
  /// In it, this message translates to:
  /// **'Importazione annullata'**
  String get importCancelled;

  /// No description provided for @importReportTitle.
  ///
  /// In it, this message translates to:
  /// **'{count} avvisi durante l\'import'**
  String importReportTitle(int count);

  /// No description provided for @importReportCopy.
  ///
  /// In it, this message translates to:
  /// **'Copia'**
  String get importReportCopy;

  /// No description provided for @importReportClose.
  ///
  /// In it, this message translates to:
  /// **'Chiudi'**
  String get importReportClose;

  /// No description provided for @importSourceOneNote.
  ///
  /// In it, this message translates to:
  /// **'File OneNote'**
  String get importSourceOneNote;

  /// No description provided for @importSourceOneNoteHint.
  ///
  /// In it, this message translates to:
  /// **'Sezione .one o taccuino .onetoc2'**
  String get importSourceOneNoteHint;

  /// No description provided for @importSourceSamsung.
  ///
  /// In it, this message translates to:
  /// **'File Samsung Notes'**
  String get importSourceSamsung;

  /// No description provided for @importSourceSamsungHint.
  ///
  /// In it, this message translates to:
  /// **'Nota .sdocx (in Samsung Notes: Salva come file)'**
  String get importSourceSamsungHint;

  /// No description provided for @importSourceSquid.
  ///
  /// In it, this message translates to:
  /// **'File di Squid Notes'**
  String get importSourceSquid;

  /// No description provided for @importSourceSquidHint.
  ///
  /// In it, this message translates to:
  /// **'Note .squidnote, anche più di una insieme; aggiungi notes.manifest per tenere le cartelle come tag'**
  String get importSourceSquidHint;

  /// No description provided for @libImportInviteTitle.
  ///
  /// In it, this message translates to:
  /// **'Hai appunti in un\'altra app?'**
  String get libImportInviteTitle;

  /// No description provided for @libImportInviteBody.
  ///
  /// In it, this message translates to:
  /// **'Portali qui. Gli originali restano come sono.'**
  String get libImportInviteBody;

  /// No description provided for @libImportInviteLater.
  ///
  /// In it, this message translates to:
  /// **'Non ora'**
  String get libImportInviteLater;

  /// No description provided for @setOpenSourceLicenses.
  ///
  /// In it, this message translates to:
  /// **'Licenze open source'**
  String get setOpenSourceLicenses;

  /// No description provided for @setOpenSourceLicensesSub.
  ///
  /// In it, this message translates to:
  /// **'Componenti di terze parti inclusi nell\'app'**
  String get setOpenSourceLicensesSub;

  /// No description provided for @csBackToContent.
  ///
  /// In it, this message translates to:
  /// **'Torna al contenuto'**
  String get csBackToContent;

  /// No description provided for @setLanguageGerman.
  ///
  /// In it, this message translates to:
  /// **'Deutsch'**
  String get setLanguageGerman;

  /// No description provided for @setLanguageFrench.
  ///
  /// In it, this message translates to:
  /// **'Français'**
  String get setLanguageFrench;

  /// No description provided for @setLanguagePortuguese.
  ///
  /// In it, this message translates to:
  /// **'Português'**
  String get setLanguagePortuguese;

  /// No description provided for @setLanguageJapanese.
  ///
  /// In it, this message translates to:
  /// **'日本語'**
  String get setLanguageJapanese;

  /// No description provided for @setLanguageRussian.
  ///
  /// In it, this message translates to:
  /// **'Русский'**
  String get setLanguageRussian;

  /// No description provided for @setLanguageChinese.
  ///
  /// In it, this message translates to:
  /// **'中文'**
  String get setLanguageChinese;

  /// No description provided for @qlTrashDeletedNow.
  ///
  /// In it, this message translates to:
  /// **'Eliminato adesso'**
  String get qlTrashDeletedNow;

  /// No description provided for @qlTrashDeletedMinutes.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Eliminato {count} minuto fa} other{Eliminato {count} minuti fa}}'**
  String qlTrashDeletedMinutes(int count);

  /// No description provided for @qlTrashDeletedHours.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Eliminato {count} ora fa} other{Eliminato {count} ore fa}}'**
  String qlTrashDeletedHours(int count);

  /// No description provided for @qlTrashDeletedDays.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Eliminato {count} giorno fa} other{Eliminato {count} giorni fa}}'**
  String qlTrashDeletedDays(int count);

  /// No description provided for @qlAdvancedLocalOnly.
  ///
  /// In it, this message translates to:
  /// **'Questi strumenti di recupero servono solo quando è collegato un server o Google Drive.'**
  String get qlAdvancedLocalOnly;

  /// No description provided for @qlNameRequired.
  ///
  /// In it, this message translates to:
  /// **'Inserisci un nome'**
  String get qlNameRequired;

  /// No description provided for @qlDuplicate.
  ///
  /// In it, this message translates to:
  /// **'Duplica'**
  String get qlDuplicate;

  /// No description provided for @qlDuplicateTitle.
  ///
  /// In it, this message translates to:
  /// **'{title} (copia)'**
  String qlDuplicateTitle(String title);

  /// No description provided for @qlDuplicated.
  ///
  /// In it, this message translates to:
  /// **'Taccuino duplicato'**
  String get qlDuplicated;

  /// No description provided for @qlDuplicateNoLocalCopy.
  ///
  /// In it, this message translates to:
  /// **'Questo taccuino non è su questo dispositivo. Aprilo una volta per scaricarlo, poi duplicalo.'**
  String get qlDuplicateNoLocalCopy;

  /// No description provided for @qlDeleteOrphanBody.
  ///
  /// In it, this message translates to:
  /// **'Su questo dispositivo non resta nessuna copia di questo taccuino, quindi non si potrà ripristinare. Verrà rimosso dalla libreria.'**
  String get qlDeleteOrphanBody;

  /// No description provided for @qlDeletedNoTrash.
  ///
  /// In it, this message translates to:
  /// **'Rimosso. Su questo dispositivo non c\'era nessuna copia, quindi nulla è finito nel cestino.'**
  String get qlDeletedNoTrash;

  /// No description provided for @qlDeleteNeedsCopy.
  ///
  /// In it, this message translates to:
  /// **'Questo taccuino non è su questo dispositivo e non è stato possibile scaricarlo per metterlo nel cestino. Non è stato eliminato nulla: riprova quando sei connesso.'**
  String get qlDeleteNeedsCopy;

  /// No description provided for @qlOpenCorrupt.
  ///
  /// In it, this message translates to:
  /// **'I dati di questo taccuino sono danneggiati e non si possono aprire.'**
  String get qlOpenCorrupt;

  /// No description provided for @qlSearchNoResults.
  ///
  /// In it, this message translates to:
  /// **'Nessun taccuino corrisponde a “{query}”.'**
  String qlSearchNoResults(String query);

  /// No description provided for @qcMouseSelectHint.
  ///
  /// In it, this message translates to:
  /// **'Il mouse seleziona mentre è attiva una penna: per disegnare col mouse attivalo.'**
  String get qcMouseSelectHint;

  /// No description provided for @qcMouseDrawEnable.
  ///
  /// In it, this message translates to:
  /// **'Disegna col mouse'**
  String get qcMouseDrawEnable;

  /// No description provided for @qiIssueRemoteImage.
  ///
  /// In it, this message translates to:
  /// **'Immagine remota non scaricata: {arg}'**
  String qiIssueRemoteImage(String arg);

  /// No description provided for @qiIssueImageNotFound.
  ///
  /// In it, this message translates to:
  /// **'Immagine non trovata: {arg}'**
  String qiIssueImageNotFound(String arg);

  /// No description provided for @qiIssueImageUnreadable.
  ///
  /// In it, this message translates to:
  /// **'Immagine illeggibile: {arg}'**
  String qiIssueImageUnreadable(String arg);

  /// No description provided for @qiIssueAttachmentUnsupported.
  ///
  /// In it, this message translates to:
  /// **'Allegato non supportato (solo immagini): {arg}'**
  String qiIssueAttachmentUnsupported(String arg);

  /// No description provided for @qiIssueAttachmentTooLarge.
  ///
  /// In it, this message translates to:
  /// **'Allegato troppo grande, saltato: {arg}'**
  String qiIssueAttachmentTooLarge(String arg);

  /// No description provided for @qiIssueEmbedUnsupported.
  ///
  /// In it, this message translates to:
  /// **'Incorporamento non importato (solo immagini e note): {arg}'**
  String qiIssueEmbedUnsupported(String arg);

  /// No description provided for @qiIssueNoteEmbedNotFound.
  ///
  /// In it, this message translates to:
  /// **'Nota incorporata non trovata: {arg}'**
  String qiIssueNoteEmbedNotFound(String arg);

  /// No description provided for @qiIssueNoteEmbedSkipped.
  ///
  /// In it, this message translates to:
  /// **'Nota incorporata non espansa (circolare o troppo annidata): {arg}'**
  String qiIssueNoteEmbedSkipped(String arg);

  /// No description provided for @qiIssueFileUnreadable.
  ///
  /// In it, this message translates to:
  /// **'File illeggibile'**
  String get qiIssueFileUnreadable;

  /// No description provided for @qiIssueFileTooLarge.
  ///
  /// In it, this message translates to:
  /// **'File troppo grande ({count} MB), saltato'**
  String qiIssueFileTooLarge(int count);

  /// No description provided for @qiIssueEncodingFallback.
  ///
  /// In it, this message translates to:
  /// **'Il testo non era UTF-8 valido: letto come Latin-1'**
  String get qiIssueEncodingFallback;

  /// No description provided for @qiIssueCsvUnreadable.
  ///
  /// In it, this message translates to:
  /// **'Tabella illeggibile'**
  String get qiIssueCsvUnreadable;

  /// No description provided for @qiIssueZipEntryTooLarge.
  ///
  /// In it, this message translates to:
  /// **'Elemento dell\'archivio troppo grande ({count} MB), saltato'**
  String qiIssueZipEntryTooLarge(int count);

  /// No description provided for @qiIssueZipTotalTooLarge.
  ///
  /// In it, this message translates to:
  /// **'Il contenuto dell\'archivio supera {count} MB: i file restanti sono stati saltati'**
  String qiIssueZipTotalTooLarge(int count);

  /// No description provided for @qiIssueHiddenFolders.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 nota in una cartella nascosta è stata saltata} other{{count} note in cartelle nascoste sono state saltate}}'**
  String qiIssueHiddenFolders(int count);

  /// No description provided for @qiIssueTooManyChapters.
  ///
  /// In it, this message translates to:
  /// **'{count} capitoli: valuta di importare le sottocartelle separatamente'**
  String qiIssueTooManyChapters(int count);

  /// No description provided for @qiIssuePagesTruncated.
  ///
  /// In it, this message translates to:
  /// **'Nota troncata dopo {count} pagine'**
  String qiIssuePagesTruncated(int count);

  /// No description provided for @qiIssueOneNoteSkipped.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 elemento non supportato saltato} other{{count} elementi non supportati saltati}}'**
  String qiIssueOneNoteSkipped(int count);

  /// No description provided for @qiIssueSquidPageUnreadable.
  ///
  /// In it, this message translates to:
  /// **'Impossibile leggere una pagina'**
  String get qiIssueSquidPageUnreadable;

  /// No description provided for @qiIssueSquidPdfUnavailable.
  ///
  /// In it, this message translates to:
  /// **'Impossibile aprire il PDF, le sue pagine restano su carta bianca'**
  String get qiIssueSquidPdfUnavailable;

  /// No description provided for @qiIssueSquidTemplateUnavailable.
  ///
  /// In it, this message translates to:
  /// **'Impossibile disegnare il modello, le sue pagine restano su carta bianca'**
  String get qiIssueSquidTemplateUnavailable;

  /// No description provided for @qiIssueSquidSkipped.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 elemento non supportato (forma) saltato} other{{count} elementi non supportati (forme) saltati}}'**
  String qiIssueSquidSkipped(int count);

  /// No description provided for @qiErrNoMarkdown.
  ///
  /// In it, this message translates to:
  /// **'Nessun file Markdown (.md) nella cartella scelta'**
  String get qiErrNoMarkdown;

  /// No description provided for @qiErrNoNotionContent.
  ///
  /// In it, this message translates to:
  /// **'Lo zip non contiene file .md o .csv: serve un export Notion «Markdown e CSV»'**
  String get qiErrNoNotionContent;

  /// No description provided for @qiErrNothingImportable.
  ///
  /// In it, this message translates to:
  /// **'Nessun contenuto importabile'**
  String get qiErrNothingImportable;

  /// No description provided for @qiErrZipUnreadable.
  ///
  /// In it, this message translates to:
  /// **'Il file zip è danneggiato o non è un archivio valido'**
  String get qiErrZipUnreadable;

  /// No description provided for @qiErrNoOneNotePages.
  ///
  /// In it, this message translates to:
  /// **'Nessuna pagina importabile in questo file'**
  String get qiErrNoOneNotePages;

  /// No description provided for @qiErrUnexpected.
  ///
  /// In it, this message translates to:
  /// **'errore imprevisto'**
  String get qiErrUnexpected;

  /// No description provided for @qiOneNoteSection.
  ///
  /// In it, this message translates to:
  /// **'Sezione {n}'**
  String qiOneNoteSection(int n);

  /// No description provided for @qiOneNotePage.
  ///
  /// In it, this message translates to:
  /// **'Pagina'**
  String get qiOneNotePage;

  /// No description provided for @qiPdfNotPdf.
  ///
  /// In it, this message translates to:
  /// **'Questo file non è un PDF valido'**
  String get qiPdfNotPdf;

  /// No description provided for @qiPdfCorrupt.
  ///
  /// In it, this message translates to:
  /// **'Questo PDF è danneggiato o incompleto e non può essere letto'**
  String get qiPdfCorrupt;

  /// No description provided for @qiPdfEmpty.
  ///
  /// In it, this message translates to:
  /// **'Questo PDF non contiene pagine'**
  String get qiPdfEmpty;

  /// No description provided for @qiPdfUnsupported.
  ///
  /// In it, this message translates to:
  /// **'Questo PDF usa una protezione o una funzione non supportata'**
  String get qiPdfUnsupported;

  /// No description provided for @qiPdfPasswordCancelled.
  ///
  /// In it, this message translates to:
  /// **'Importazione annullata: password non fornita'**
  String get qiPdfPasswordCancelled;

  /// No description provided for @qiPdfImportFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile importare il PDF'**
  String get qiPdfImportFailed;

  /// No description provided for @qiPdfPasswordTitle.
  ///
  /// In it, this message translates to:
  /// **'PDF protetto da password'**
  String get qiPdfPasswordTitle;

  /// No description provided for @qiPdfPasswordBody.
  ///
  /// In it, this message translates to:
  /// **'Inserisci la password per importare questo PDF.'**
  String get qiPdfPasswordBody;

  /// No description provided for @qiPdfPasswordHint.
  ///
  /// In it, this message translates to:
  /// **'Password'**
  String get qiPdfPasswordHint;

  /// No description provided for @qiPdfPasswordWrong.
  ///
  /// In it, this message translates to:
  /// **'Password errata, riprova'**
  String get qiPdfPasswordWrong;

  /// No description provided for @qiPdfPasswordOpen.
  ///
  /// In it, this message translates to:
  /// **'Apri'**
  String get qiPdfPasswordOpen;

  /// No description provided for @qiPdfPageCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Il PDF ha 1 pagina.} other{Il PDF ha {count} pagine.}}'**
  String qiPdfPageCount(int count);

  /// No description provided for @qiPdfStartOutOfRange.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Il PDF ha 1 pagina. Inizio fuori range.} other{Il PDF ha {count} pagine. Inizio fuori range.}}'**
  String qiPdfStartOutOfRange(int count);

  /// No description provided for @qsReauthBanner.
  ///
  /// In it, this message translates to:
  /// **'Il server non accetta più il tuo accesso. Le modifiche restano al sicuro su questo dispositivo e si sincronizzeranno dopo il nuovo accesso.'**
  String get qsReauthBanner;

  /// No description provided for @qsDriveReauthBanner.
  ///
  /// In it, this message translates to:
  /// **'Google Drive chiede di accedere di nuovo. Le modifiche sono al sicuro su questo dispositivo e si sincronizzano appena accedi.'**
  String get qsDriveReauthBanner;

  /// No description provided for @qsBrowserStorageFull.
  ///
  /// In it, this message translates to:
  /// **'Il browser non ha più spazio per salvare: le ultime modifiche potrebbero andare perse ricaricando la pagina. Esporta i taccuini o libera spazio.'**
  String get qsBrowserStorageFull;

  /// No description provided for @qsReauthAction.
  ///
  /// In it, this message translates to:
  /// **'Accedi di nuovo'**
  String get qsReauthAction;

  /// No description provided for @qsDeletedElsewhere.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} taccuino è stato eliminato su un altro dispositivo. La tua copia resta solo qui.} other{{count} taccuini sono stati eliminati su un altro dispositivo. Le tue copie restano solo qui.}}'**
  String qsDeletedElsewhere(int count);

  /// No description provided for @qsDeletedElsewhereHint.
  ///
  /// In it, this message translates to:
  /// **'Tieni premuto un taccuino e scegli \"Torna a sincronizzare questo taccuino\" per caricarlo di nuovo.'**
  String get qsDeletedElsewhereHint;

  /// No description provided for @qsRefreshTooltip.
  ///
  /// In it, this message translates to:
  /// **'Aggiorna dal server'**
  String get qsRefreshTooltip;

  /// No description provided for @qsResumeSyncPending.
  ///
  /// In it, this message translates to:
  /// **'Server non raggiungibile. Questo taccuino verrà caricato appena torna disponibile.'**
  String get qsResumeSyncPending;

  /// No description provided for @qsResumeSyncUploaded.
  ///
  /// In it, this message translates to:
  /// **'Caricato. Questo taccuino si sincronizza di nuovo.'**
  String get qsResumeSyncUploaded;

  /// No description provided for @qsNoServerConnected.
  ///
  /// In it, this message translates to:
  /// **'Nessun server collegato.'**
  String get qsNoServerConnected;

  /// No description provided for @qsLoginWrongCredentials.
  ///
  /// In it, this message translates to:
  /// **'Il server ha rifiutato nome utente o password.'**
  String get qsLoginWrongCredentials;

  /// No description provided for @qsLoginNotAServer.
  ///
  /// In it, this message translates to:
  /// **'Nessun server Nextcloud o WebDAV trovato a questo indirizzo. Controlla l\'URL.'**
  String get qsLoginNotAServer;

  /// No description provided for @qsLoginUnreachable.
  ///
  /// In it, this message translates to:
  /// **'Impossibile raggiungere il server. Controlla l\'indirizzo e la connessione.'**
  String get qsLoginUnreachable;

  /// No description provided for @qsLoginThrottled.
  ///
  /// In it, this message translates to:
  /// **'Troppi tentativi. Il server chiede di attendere un po\' prima di riprovare.'**
  String get qsLoginThrottled;

  /// No description provided for @qsLoginServerError.
  ///
  /// In it, this message translates to:
  /// **'Il server ha restituito un errore. Riprova più tardi.'**
  String get qsLoginServerError;

  /// No description provided for @quPenNoMonitor.
  ///
  /// In it, this message translates to:
  /// **'Nessun monitor attivo rilevato.'**
  String get quPenNoMonitor;

  /// No description provided for @quPenNoDevice.
  ///
  /// In it, this message translates to:
  /// **'Nessun dispositivo penna trovato.'**
  String get quPenNoDevice;

  /// No description provided for @quPenBadGeometry.
  ///
  /// In it, this message translates to:
  /// **'Geometria del desktop non valida.'**
  String get quPenBadGeometry;

  /// No description provided for @quPenToolMissing.
  ///
  /// In it, this message translates to:
  /// **'{tool} non trovato.'**
  String quPenToolMissing(String tool);

  /// No description provided for @quPenToolFailed.
  ///
  /// In it, this message translates to:
  /// **'{tool} ha restituito un errore.'**
  String quPenToolFailed(String tool);

  /// No description provided for @quDiffStrokes.
  ///
  /// In it, this message translates to:
  /// **'Tratti'**
  String get quDiffStrokes;

  /// No description provided for @quDiffImages.
  ///
  /// In it, this message translates to:
  /// **'Immagini'**
  String get quDiffImages;

  /// No description provided for @quDiffShapes.
  ///
  /// In it, this message translates to:
  /// **'Forme'**
  String get quDiffShapes;

  /// No description provided for @quDiffTexts.
  ///
  /// In it, this message translates to:
  /// **'Testi'**
  String get quDiffTexts;

  /// No description provided for @quDefaultChapter.
  ///
  /// In it, this message translates to:
  /// **'Capitolo 1'**
  String get quDefaultChapter;

  /// No description provided for @qtNeedsOpenToUpload.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{«{names}» è cambiato anche altrove} other{{count} taccuini sono cambiati anche altrove: {names}}}'**
  String qtNeedsOpenToUpload(int count, String names);

  /// No description provided for @qtNeedsOpenToUploadHint.
  ///
  /// In it, this message translates to:
  /// **'Apri per unire e caricare le tue modifiche.'**
  String get qtNeedsOpenToUploadHint;

  /// No description provided for @qtResumeSyncNeedsOpen.
  ///
  /// In it, this message translates to:
  /// **'Il taccuino si sincronizza di nuovo. Aprilo per unire le modifiche fatte su un altro dispositivo.'**
  String get qtResumeSyncNeedsOpen;

  /// No description provided for @libImportSuccessMany.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Importato {count} taccuino} other{Importati {count} taccuini}}'**
  String libImportSuccessMany(int count);

  /// No description provided for @libImportBatchSummary.
  ///
  /// In it, this message translates to:
  /// **'{imported, plural, one{1 taccuino importato} other{{imported} taccuini importati}}, {failed, plural, one{1 file non riuscito} other{{failed} file non riusciti}}'**
  String libImportBatchSummary(int imported, int failed);

  /// No description provided for @pgtTitlePages.
  ///
  /// In it, this message translates to:
  /// **'Pagine'**
  String get pgtTitlePages;

  /// No description provided for @pgtEyebrow.
  ///
  /// In it, this message translates to:
  /// **'{notebook} · {count, plural, one{1 pagina} other{{count} pagine}}'**
  String pgtEyebrow(String notebook, int count);

  /// No description provided for @pgtSelect.
  ///
  /// In it, this message translates to:
  /// **'Seleziona'**
  String get pgtSelect;

  /// No description provided for @pgtSelectPages.
  ///
  /// In it, this message translates to:
  /// **'Seleziona pagine'**
  String get pgtSelectPages;

  /// No description provided for @pgtAll.
  ///
  /// In it, this message translates to:
  /// **'Tutte'**
  String get pgtAll;

  /// No description provided for @pgtNone.
  ///
  /// In it, this message translates to:
  /// **'Nessuna'**
  String get pgtNone;

  /// No description provided for @pgtDone.
  ///
  /// In it, this message translates to:
  /// **'Fine'**
  String get pgtDone;

  /// No description provided for @pgtNoChapter.
  ///
  /// In it, this message translates to:
  /// **'Nessun capitolo'**
  String get pgtNoChapter;

  /// No description provided for @pgtCopy.
  ///
  /// In it, this message translates to:
  /// **'Copia'**
  String get pgtCopy;

  /// No description provided for @pgtMove.
  ///
  /// In it, this message translates to:
  /// **'Sposta'**
  String get pgtMove;

  /// No description provided for @pgtTagMoving.
  ///
  /// In it, this message translates to:
  /// **'in spostamento'**
  String get pgtTagMoving;

  /// No description provided for @pgtHintPlaceMove.
  ///
  /// In it, this message translates to:
  /// **'Tocca una pagina per metterle dopo di essa, o il suo bordo sinistro per metterle prima. Non cambia nulla finché non confermi.'**
  String get pgtHintPlaceMove;

  /// No description provided for @pgtHintPlaceCopy.
  ///
  /// In it, this message translates to:
  /// **'Tocca una pagina per incollare dopo di essa, o il suo bordo sinistro per incollare prima.'**
  String get pgtHintPlaceCopy;

  /// No description provided for @pgtMoveHere.
  ///
  /// In it, this message translates to:
  /// **'Sposta qui'**
  String get pgtMoveHere;

  /// No description provided for @pgtPasteHere.
  ///
  /// In it, this message translates to:
  /// **'Incolla qui'**
  String get pgtPasteHere;

  /// No description provided for @pgtMoveShort.
  ///
  /// In it, this message translates to:
  /// **'Sposta'**
  String get pgtMoveShort;

  /// No description provided for @pgtPasteShort.
  ///
  /// In it, this message translates to:
  /// **'Incolla'**
  String get pgtPasteShort;

  /// No description provided for @pgtPasteCount.
  ///
  /// In it, this message translates to:
  /// **'Incolla {count, plural, one{1 pagina} other{{count} pagine}}'**
  String pgtPasteCount(int count);

  /// No description provided for @pgtPasteCountShort.
  ///
  /// In it, this message translates to:
  /// **'Incolla {count}'**
  String pgtPasteCountShort(int count);

  /// No description provided for @pgtThisNotebook.
  ///
  /// In it, this message translates to:
  /// **'Questo taccuino'**
  String get pgtThisNotebook;

  /// No description provided for @pgtAnotherNotebook.
  ///
  /// In it, this message translates to:
  /// **'Altro taccuino…'**
  String get pgtAnotherNotebook;

  /// No description provided for @pgtMoveToNb.
  ///
  /// In it, this message translates to:
  /// **'Sposta in {notebook}'**
  String pgtMoveToNb(String notebook);

  /// No description provided for @pgtPasteIntoNb.
  ///
  /// In it, this message translates to:
  /// **'Incolla in {notebook}'**
  String pgtPasteIntoNb(String notebook);

  /// No description provided for @pgtPosStart.
  ///
  /// In it, this message translates to:
  /// **'All\'inizio'**
  String get pgtPosStart;

  /// No description provided for @pgtPosAfter.
  ///
  /// In it, this message translates to:
  /// **'Dopo la pagina {page}'**
  String pgtPosAfter(int page);

  /// No description provided for @pgtPosEnd.
  ///
  /// In it, this message translates to:
  /// **'In fondo'**
  String get pgtPosEnd;

  /// No description provided for @pgtPosChapterEnd.
  ///
  /// In it, this message translates to:
  /// **'Fine di {chapter}'**
  String pgtPosChapterEnd(String chapter);

  /// No description provided for @pgtChapterMenuHead.
  ///
  /// In it, this message translates to:
  /// **'Capitolo per le pagine'**
  String get pgtChapterMenuHead;

  /// No description provided for @pgtTrayMoving.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 pagina · in spostamento} other{{count} pagine · in spostamento}}'**
  String pgtTrayMoving(int count);

  /// No description provided for @pgtTrayCopied.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 pagina · copiata} other{{count} pagine · copiate}}'**
  String pgtTrayCopied(int count);

  /// No description provided for @pgtSavedShort.
  ///
  /// In it, this message translates to:
  /// **'Salvato'**
  String get pgtSavedShort;

  /// No description provided for @pgtSavedLong.
  ///
  /// In it, this message translates to:
  /// **'Salvato su questo dispositivo. Resta anche dopo la chiusura dell\'app.'**
  String get pgtSavedLong;

  /// No description provided for @pgtFrom.
  ///
  /// In it, this message translates to:
  /// **'da {notebook}'**
  String pgtFrom(String notebook);

  /// No description provided for @pgtFromChapter.
  ///
  /// In it, this message translates to:
  /// **'da {notebook} › {chapter}'**
  String pgtFromChapter(String notebook, String chapter);

  /// No description provided for @pgtFromSeveral.
  ///
  /// In it, this message translates to:
  /// **'da {notebook} › più capitoli'**
  String pgtFromSeveral(String notebook);

  /// No description provided for @pgtSourceDeleted.
  ///
  /// In it, this message translates to:
  /// **'{notebook} è stato eliminato, queste pagine ora sono una copia'**
  String pgtSourceDeleted(String notebook);

  /// No description provided for @pgtTrayOptions.
  ///
  /// In it, this message translates to:
  /// **'Opzioni degli appunti'**
  String get pgtTrayOptions;

  /// No description provided for @pgtCancelMove.
  ///
  /// In it, this message translates to:
  /// **'Annulla spostamento'**
  String get pgtCancelMove;

  /// No description provided for @pgtCancelMoveHint.
  ///
  /// In it, this message translates to:
  /// **'Le pagine non sono mai state rimosse'**
  String get pgtCancelMoveHint;

  /// No description provided for @pgtClearTray.
  ///
  /// In it, this message translates to:
  /// **'Svuota gli appunti'**
  String get pgtClearTray;

  /// No description provided for @pgtChooseWhere.
  ///
  /// In it, this message translates to:
  /// **'Scegli dove, in Pagine'**
  String get pgtChooseWhere;

  /// No description provided for @pgtChooseWhereHint.
  ///
  /// In it, this message translates to:
  /// **'Apre le pagine di questo taccuino, pronte per incollare gli appunti'**
  String get pgtChooseWhereHint;

  /// No description provided for @pgtOpenSource.
  ///
  /// In it, this message translates to:
  /// **'Apri {notebook}'**
  String pgtOpenSource(String notebook);

  /// No description provided for @pgtOpenSourceHint.
  ///
  /// In it, this message translates to:
  /// **'Da dove vengono queste pagine'**
  String get pgtOpenSourceHint;

  /// No description provided for @pgtUndo.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get pgtUndo;

  /// No description provided for @pgtShow.
  ///
  /// In it, this message translates to:
  /// **'Mostra'**
  String get pgtShow;

  /// No description provided for @pgtChooserTitle.
  ///
  /// In it, this message translates to:
  /// **'Sposta {count, plural, one{1 pagina} other{{count} pagine}} in…'**
  String pgtChooserTitle(int count);

  /// No description provided for @pgtRecent.
  ///
  /// In it, this message translates to:
  /// **'Recenti'**
  String get pgtRecent;

  /// No description provided for @pgtChooserEmpty.
  ///
  /// In it, this message translates to:
  /// **'Non ci sono altri taccuini su questo dispositivo.'**
  String get pgtChooserEmpty;

  /// No description provided for @pgtBrowseLibrary.
  ///
  /// In it, this message translates to:
  /// **'Sfoglia la libreria'**
  String get pgtBrowseLibrary;

  /// No description provided for @pgtNbPages.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 pagina} other{{count} pagine}}'**
  String pgtNbPages(int count);

  /// No description provided for @pgtNbChapters.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 capitolo} other{{count} capitoli}}'**
  String pgtNbChapters(int count);

  /// No description provided for @pgtNbPagesChapters.
  ///
  /// In it, this message translates to:
  /// **'{pages} · {chapters}'**
  String pgtNbPagesChapters(String pages, String chapters);

  /// No description provided for @pgtLibHintMove.
  ///
  /// In it, this message translates to:
  /// **'Scegli un taccuino in cui spostare {count, plural, one{1 pagina} other{{count} pagine}}. Tocca una copertina o usa il suo menu …'**
  String pgtLibHintMove(int count);

  /// No description provided for @pgtLibHintPaste.
  ///
  /// In it, this message translates to:
  /// **'Scegli un taccuino in cui incollare {count, plural, one{1 pagina} other{{count} pagine}}. Tocca una copertina o usa il suo menu …'**
  String pgtLibHintPaste(int count);

  /// No description provided for @pgtBadgeMoving.
  ///
  /// In it, this message translates to:
  /// **'{count} in spostamento'**
  String pgtBadgeMoving(int count);

  /// No description provided for @pgtCardMoveHere.
  ///
  /// In it, this message translates to:
  /// **'Sposta qui {count, plural, one{1 pagina} other{{count} pagine}}'**
  String pgtCardMoveHere(int count);

  /// No description provided for @pgtCardPasteHere.
  ///
  /// In it, this message translates to:
  /// **'Incolla qui {count, plural, one{1 pagina} other{{count} pagine}}'**
  String pgtCardPasteHere(int count);

  /// No description provided for @pgtWhereStart.
  ///
  /// In it, this message translates to:
  /// **'all\'inizio'**
  String get pgtWhereStart;

  /// No description provided for @pgtWhereAfter.
  ///
  /// In it, this message translates to:
  /// **'dopo la pagina {page}'**
  String pgtWhereAfter(int page);

  /// No description provided for @pgtWhereEnd.
  ///
  /// In it, this message translates to:
  /// **'in fondo'**
  String get pgtWhereEnd;

  /// No description provided for @pgtWhereChapterEnd.
  ///
  /// In it, this message translates to:
  /// **'in fondo a {chapter}'**
  String pgtWhereChapterEnd(String chapter);

  /// No description provided for @pgtToastCopied.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Copiata 1 pagina. Apri un taccuino per incollare.} other{Copiate {count} pagine. Apri un taccuino per incollare.}}'**
  String pgtToastCopied(int count);

  /// No description provided for @pgtToastCopiedSkipped.
  ///
  /// In it, this message translates to:
  /// **'Copiate {count} pagine; {skipped} non ancora caricate sono state saltate.'**
  String pgtToastCopiedSkipped(int count, int skipped);

  /// No description provided for @pgtToastMoveReady.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 pagina pronta da spostare. Non cambia nulla finché non confermi.} other{{count} pagine pronte da spostare. Non cambia nulla finché non confermi.}}'**
  String pgtToastMoveReady(int count);

  /// No description provided for @pgtToastMoveReadySkipped.
  ///
  /// In it, this message translates to:
  /// **'{count} pagine pronte da spostare; {skipped} non ancora caricate sono state saltate. Non cambia nulla finché non confermi.'**
  String pgtToastMoveReadySkipped(int count, int skipped);

  /// No description provided for @pgtToastMoveCancelled.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Spostamento annullato. 1 pagina resta in {notebook}.} other{Spostamento annullato. {count} pagine restano in {notebook}.}}'**
  String pgtToastMoveCancelled(int count, String notebook);

  /// No description provided for @pgtToastTrayCleared.
  ///
  /// In it, this message translates to:
  /// **'Appunti svuotati'**
  String get pgtToastTrayCleared;

  /// No description provided for @pgtToastPasted.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Incollata 1 pagina in {notebook}, {where}} other{Incollate {count} pagine in {notebook}, {where}}}'**
  String pgtToastPasted(int count, String notebook, String where);

  /// No description provided for @pgtToastMoved.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Spostata 1 pagina in {notebook}, {where}} other{Spostate {count} pagine in {notebook}, {where}}}'**
  String pgtToastMoved(int count, String notebook, String where);

  /// No description provided for @pgtToastDuplicated.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Duplicata 1 pagina} other{Duplicate {count} pagine}}'**
  String pgtToastDuplicated(int count);

  /// No description provided for @pgtToastUndone.
  ///
  /// In it, this message translates to:
  /// **'Annullato'**
  String get pgtToastUndone;

  /// No description provided for @pgtToastTooMany.
  ///
  /// In it, this message translates to:
  /// **'Negli appunti ci stanno al massimo {max} pagine. Selezionane di meno.'**
  String pgtToastTooMany(int max);

  /// No description provided for @pgtToastNothing.
  ///
  /// In it, this message translates to:
  /// **'Queste pagine non sono ancora pronte (in caricamento). Riprova tra un momento.'**
  String get pgtToastNothing;

  /// No description provided for @pgtToastTrayNotSaved.
  ///
  /// In it, this message translates to:
  /// **'Impossibile salvare gli appunti su questo dispositivo. Andranno persi alla chiusura dell\'app.'**
  String get pgtToastTrayNotSaved;

  /// No description provided for @pgtToastPagesGone.
  ///
  /// In it, this message translates to:
  /// **'Queste pagine non sono più in questo taccuino.'**
  String get pgtToastPagesGone;

  /// No description provided for @pgtToastTrayDamaged.
  ///
  /// In it, this message translates to:
  /// **'Gli appunti salvati sono incompleti, non è stato incollato nulla.'**
  String get pgtToastTrayDamaged;

  /// No description provided for @pgtToastDestFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile salvare le pagine incollate. Non è cambiato nulla.'**
  String get pgtToastDestFailed;

  /// No description provided for @pgtToastDestUnavailable.
  ///
  /// In it, this message translates to:
  /// **'Questo taccuino non si può modificare ora. Non è cambiato nulla.'**
  String get pgtToastDestUnavailable;

  /// No description provided for @pgtToastSourceFailed.
  ///
  /// In it, this message translates to:
  /// **'Le pagine sono state aggiunte, ma non si sono potute rimuovere da {notebook}. Ora sono in entrambi i taccuini; le pagine negli appunti sono diventate una copia.'**
  String pgtToastSourceFailed(String notebook);

  /// No description provided for @pgtToastMoveResumed.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Completato lo spostamento di 1 pagina rimasto a metà.} other{Completato lo spostamento di {count} pagine rimasto a metà.}}'**
  String pgtToastMoveResumed(int count);

  /// No description provided for @pgtToastUndoFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile annullare. Controlla i due taccuini.'**
  String get pgtToastUndoFailed;

  /// No description provided for @csTapUndone.
  ///
  /// In it, this message translates to:
  /// **'Annullato'**
  String get csTapUndone;

  /// No description provided for @csTapRedone.
  ///
  /// In it, this message translates to:
  /// **'Ripristinato'**
  String get csTapRedone;

  /// No description provided for @setSectionModules.
  ///
  /// In it, this message translates to:
  /// **'Moduli'**
  String get setSectionModules;

  /// No description provided for @setModulesIntro.
  ///
  /// In it, this message translates to:
  /// **'Funzioni opzionali. Una funzione spenta non occupa memoria, e le pagine che l\'hanno usata restano intatte.'**
  String get setModulesIntro;

  /// No description provided for @modStatusReady.
  ///
  /// In it, this message translates to:
  /// **'Pronto'**
  String get modStatusReady;

  /// No description provided for @modStatusLoading.
  ///
  /// In it, this message translates to:
  /// **'Caricamento…'**
  String get modStatusLoading;

  /// No description provided for @modStatusUnavailable.
  ///
  /// In it, this message translates to:
  /// **'Modello non installato'**
  String get modStatusUnavailable;

  /// No description provided for @modStatusDisabled.
  ///
  /// In it, this message translates to:
  /// **'Disattivato'**
  String get modStatusDisabled;

  /// No description provided for @modMeta.
  ///
  /// In it, this message translates to:
  /// **'Versione {version} · licenza {license}'**
  String modMeta(String version, String license);

  /// No description provided for @modAssetLicense.
  ///
  /// In it, this message translates to:
  /// **'Modello: {license}'**
  String modAssetLicense(String license);

  /// No description provided for @modBeta.
  ///
  /// In it, this message translates to:
  /// **'Beta'**
  String get modBeta;

  /// No description provided for @modBetaHint.
  ///
  /// In it, this message translates to:
  /// **'Gratis finché è in prova'**
  String get modBetaHint;

  /// No description provided for @modOnDevice.
  ///
  /// In it, this message translates to:
  /// **'Un piccolo modello che gira sul tuo dispositivo. Non viene inviato nulla.'**
  String get modOnDevice;

  /// No description provided for @modCircuitsName.
  ///
  /// In it, this message translates to:
  /// **'Riconoscimento circuiti'**
  String get modCircuitsName;

  /// No description provided for @modCircuitsDesc.
  ///
  /// In it, this message translates to:
  /// **'Riconosce il circuito disegnato a mano selezionato e lo ridisegna con simboli e fili puliti. Controlla il risultato: qualche componente può essere sbagliato.'**
  String get modCircuitsDesc;

  /// No description provided for @modMathInkName.
  ///
  /// In it, this message translates to:
  /// **'Riconoscimento formule'**
  String get modMathInkName;

  /// No description provided for @modMathInkDesc.
  ///
  /// In it, this message translates to:
  /// **'Riconosce la formula scritta a mano selezionata e la trasforma in LaTeX modificabile. Controlla il risultato: qualche simbolo può essere sbagliato.'**
  String get modMathInkDesc;

  /// No description provided for @modTextInkName.
  ///
  /// In it, this message translates to:
  /// **'Scrittura a mano in testo'**
  String get modTextInkName;

  /// No description provided for @modTextInkDesc.
  ///
  /// In it, this message translates to:
  /// **'Trasforma la scrittura a mano selezionata in testo digitato, e le formule che contiene in LaTeX. Solo alfabeto latino. Controlla il risultato: qualche parola può essere sbagliata.'**
  String get modTextInkDesc;

  /// No description provided for @csRecognizeMathFailed.
  ///
  /// In it, this message translates to:
  /// **'Nessuna formula riconosciuta'**
  String get csRecognizeMathFailed;

  /// No description provided for @mathEditTitle.
  ///
  /// In it, this message translates to:
  /// **'Modifica formula'**
  String get mathEditTitle;

  /// No description provided for @mathCopyLatex.
  ///
  /// In it, this message translates to:
  /// **'Copia LaTeX'**
  String get mathCopyLatex;

  /// No description provided for @mathLatexCopied.
  ///
  /// In it, this message translates to:
  /// **'LaTeX copiato'**
  String get mathLatexCopied;

  /// No description provided for @mathEditHint.
  ///
  /// In it, this message translates to:
  /// **'Codice LaTeX'**
  String get mathEditHint;

  /// No description provided for @mathEditInvalid.
  ///
  /// In it, this message translates to:
  /// **'Formula non valida'**
  String get mathEditInvalid;

  /// No description provided for @csRecognizeCircuit.
  ///
  /// In it, this message translates to:
  /// **'Riconosci circuito'**
  String get csRecognizeCircuit;

  /// No description provided for @csRecognizeCircuitFailed.
  ///
  /// In it, this message translates to:
  /// **'Nessun circuito riconosciuto'**
  String get csRecognizeCircuitFailed;

  /// No description provided for @csRecognizeBusy.
  ///
  /// In it, this message translates to:
  /// **'Riconoscimento…'**
  String get csRecognizeBusy;

  /// No description provided for @csRecognizeModelMissing.
  ///
  /// In it, this message translates to:
  /// **'Modello di riconoscimento non caricato'**
  String get csRecognizeModelMissing;

  /// No description provided for @csRecognizeNoInk.
  ///
  /// In it, this message translates to:
  /// **'Nessun tratto nella selezione'**
  String get csRecognizeNoInk;

  /// No description provided for @csRecognizeError.
  ///
  /// In it, this message translates to:
  /// **'Errore nel riconoscimento'**
  String get csRecognizeError;

  /// No description provided for @csRecognizeImageMissing.
  ///
  /// In it, this message translates to:
  /// **'Immagine non ancora caricata'**
  String get csRecognizeImageMissing;

  /// No description provided for @csRecognize.
  ///
  /// In it, this message translates to:
  /// **'Riconosci'**
  String get csRecognize;

  /// No description provided for @csRecognizedAsFormula.
  ///
  /// In it, this message translates to:
  /// **'Riconosciuto come formula'**
  String get csRecognizedAsFormula;

  /// No description provided for @csRecognizedAsText.
  ///
  /// In it, this message translates to:
  /// **'Riconosciuto come testo'**
  String get csRecognizedAsText;

  /// No description provided for @csRecognizedAsCircuit.
  ///
  /// In it, this message translates to:
  /// **'Riconosciuto come circuito'**
  String get csRecognizedAsCircuit;

  /// No description provided for @csRecognizeChange.
  ///
  /// In it, this message translates to:
  /// **'Cambia'**
  String get csRecognizeChange;

  /// No description provided for @csRecognizeAs.
  ///
  /// In it, this message translates to:
  /// **'Riconosci come'**
  String get csRecognizeAs;

  /// No description provided for @csRecognizeAsFormula.
  ///
  /// In it, this message translates to:
  /// **'Formula'**
  String get csRecognizeAsFormula;

  /// No description provided for @csRecognizeAsCircuit.
  ///
  /// In it, this message translates to:
  /// **'Circuito'**
  String get csRecognizeAsCircuit;

  /// No description provided for @csRecognizeAsText.
  ///
  /// In it, this message translates to:
  /// **'Testo'**
  String get csRecognizeAsText;

  /// No description provided for @csRecognizeDrawing.
  ///
  /// In it, this message translates to:
  /// **'Sembra un disegno: niente da riconoscere'**
  String get csRecognizeDrawing;

  /// No description provided for @csRecognizeModuleOff.
  ///
  /// In it, this message translates to:
  /// **'{module} è disattivato: attivalo in Impostazioni > Moduli'**
  String csRecognizeModuleOff(String module);

  /// No description provided for @imgConvertToInk.
  ///
  /// In it, this message translates to:
  /// **'Converti in tratti'**
  String get imgConvertToInk;

  /// No description provided for @csPhotoInkBusy.
  ///
  /// In it, this message translates to:
  /// **'Lettura della scrittura…'**
  String get csPhotoInkBusy;

  /// No description provided for @csPhotoInkFailed.
  ///
  /// In it, this message translates to:
  /// **'Nessuna scrittura trovata nell\'immagine'**
  String get csPhotoInkFailed;

  /// No description provided for @shareImportTitle.
  ///
  /// In it, this message translates to:
  /// **'Importa {name}'**
  String shareImportTitle(String name);

  /// No description provided for @shareImportTitleMany.
  ///
  /// In it, this message translates to:
  /// **'Importa {count} file'**
  String shareImportTitleMany(int count);

  /// No description provided for @shareImportNewNotebookHint.
  ///
  /// In it, this message translates to:
  /// **'Ogni pagina del PDF diventa una pagina'**
  String get shareImportNewNotebookHint;

  /// No description provided for @shareImportAddTo.
  ///
  /// In it, this message translates to:
  /// **'Aggiungi a un taccuino'**
  String get shareImportAddTo;

  /// No description provided for @shareImportDefaultTitle.
  ///
  /// In it, this message translates to:
  /// **'Importato'**
  String get shareImportDefaultTitle;

  /// No description provided for @shareImportWhere.
  ///
  /// In it, this message translates to:
  /// **'Dove in «{notebook}»?'**
  String shareImportWhere(String notebook);

  /// No description provided for @shareImportEndOf.
  ///
  /// In it, this message translates to:
  /// **'In fondo a «{chapter}»'**
  String shareImportEndOf(String chapter);

  /// No description provided for @shareImportNewChapterHint.
  ///
  /// In it, this message translates to:
  /// **'Dopo l\'ultimo capitolo'**
  String get shareImportNewChapterHint;

  /// No description provided for @shareImportAtEnd.
  ///
  /// In it, this message translates to:
  /// **'In fondo al taccuino'**
  String get shareImportAtEnd;

  /// No description provided for @csOpenBeside.
  ///
  /// In it, this message translates to:
  /// **'Apri accanto'**
  String get csOpenBeside;

  /// No description provided for @csOpenBesideSub.
  ///
  /// In it, this message translates to:
  /// **'Consulta un altro taccuino mentre scrivi'**
  String get csOpenBesideSub;

  /// No description provided for @csCloseBeside.
  ///
  /// In it, this message translates to:
  /// **'Chiudi il taccuino accanto'**
  String get csCloseBeside;

  /// No description provided for @refPickTitle.
  ///
  /// In it, this message translates to:
  /// **'Taccuino da aprire accanto'**
  String get refPickTitle;

  /// No description provided for @refNoOthers.
  ///
  /// In it, this message translates to:
  /// **'Non ci sono altri taccuini.'**
  String get refNoOthers;

  /// No description provided for @refLoadFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile aprire questo taccuino. Se non è su questo dispositivo serve la connessione.'**
  String get refLoadFailed;

  /// No description provided for @refZoomIn.
  ///
  /// In it, this message translates to:
  /// **'Ingrandisci'**
  String get refZoomIn;

  /// No description provided for @refZoomOut.
  ///
  /// In it, this message translates to:
  /// **'Riduci'**
  String get refZoomOut;

  /// Open beside: moves the side notebook to the other side of the editor (left/right, or top/bottom when stacked)
  ///
  /// In it, this message translates to:
  /// **'Scambia i lati'**
  String get refSwapSides;

  /// No description provided for @winMirrorBanner.
  ///
  /// In it, this message translates to:
  /// **'Sola lettura: questo taccuino è aperto anche nell\'altra finestra. Si aggiorna da solo.'**
  String get winMirrorBanner;

  /// No description provided for @winOpenElsewhere.
  ///
  /// In it, this message translates to:
  /// **'Questo taccuino è aperto in un\'altra finestra. Chiudilo lì e riprova.'**
  String get winOpenElsewhere;

  /// No description provided for @winOpenNewWindow.
  ///
  /// In it, this message translates to:
  /// **'Apri in una nuova finestra'**
  String get winOpenNewWindow;

  /// No description provided for @winOpenNewWindowSub.
  ///
  /// In it, this message translates to:
  /// **'Leggi una pagina su un altro schermo mentre scrivi qui'**
  String get winOpenNewWindowSub;

  /// No description provided for @libDropHint.
  ///
  /// In it, this message translates to:
  /// **'Rilascia per importare'**
  String get libDropHint;

  /// No description provided for @libDropUnsupported.
  ///
  /// In it, this message translates to:
  /// **'Questi file non si possono importare. Prova con PDF, immagini, taccuini, OneNote, Notion o una cartella Obsidian.'**
  String get libDropUnsupported;

  /// No description provided for @csDropHint.
  ///
  /// In it, this message translates to:
  /// **'Rilascia per inserire qui'**
  String get csDropHint;

  /// No description provided for @csDropUnsupported.
  ///
  /// In it, this message translates to:
  /// **'Qui si possono inserire solo immagini e PDF.'**
  String get csDropUnsupported;

  /// No description provided for @donScreenTitle.
  ///
  /// In it, this message translates to:
  /// **'Campioni da donare'**
  String get donScreenTitle;

  /// No description provided for @donScreenIntro.
  ///
  /// In it, this message translates to:
  /// **'Tocca un campione per correggerlo o scartarlo se non corrisponde a quello che hai scritto. Niente lascia questo browser finché non premi Invia: le app AbelNotes non inviano mai la scrittura, solo questa pagina.'**
  String get donScreenIntro;

  /// No description provided for @donPrivacy.
  ///
  /// In it, this message translates to:
  /// **'Informativa sulla privacy'**
  String get donPrivacy;

  /// No description provided for @donSentHeader.
  ///
  /// In it, this message translates to:
  /// **'Le tue donazioni'**
  String get donSentHeader;

  /// No description provided for @donAcceptedTotal.
  ///
  /// In it, this message translates to:
  /// **'Campioni accettati: {count}'**
  String donAcceptedTotal(int count);

  /// No description provided for @donKeepCode.
  ///
  /// In it, this message translates to:
  /// **'Conserva i codici di ricevuta: senza, una donazione non si può trovare, controllare né cancellare.'**
  String get donKeepCode;

  /// No description provided for @donConsentGiven.
  ///
  /// In it, this message translates to:
  /// **'Consenso dato il {date}.'**
  String donConsentGiven(String date);

  /// No description provided for @donConsentGivenRepublish.
  ///
  /// In it, this message translates to:
  /// **'Consenso dato il {date}, anche alla pubblicazione in un dataset.'**
  String donConsentGivenRepublish(String date);

  /// No description provided for @donWithdraw.
  ///
  /// In it, this message translates to:
  /// **'Revoca'**
  String get donWithdraw;

  /// No description provided for @donWithdrawn.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, =0{Consenso revocato.} one{Consenso revocato e 1 donazione cancellata.} other{Consenso revocato e {count} donazioni cancellate.}}'**
  String donWithdrawn(int count);

  /// No description provided for @donWithdrawFailed.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{Consenso revocato, ma 1 donazione non è ancora stata cancellata. Riprova con il suo pulsante Cancella.} other{Consenso revocato, ma {count} donazioni non sono ancora state cancellate. Riprova con i loro pulsanti Cancella.}}'**
  String donWithdrawFailed(int count);

  /// No description provided for @donWithdrawTitle.
  ///
  /// In it, this message translates to:
  /// **'Revocare il consenso?'**
  String get donWithdrawTitle;

  /// No description provided for @donWithdrawBody.
  ///
  /// In it, this message translates to:
  /// **'Ogni donazione elencata qui viene cancellata dall\'archivio e dai prossimi addestramenti. Un modello già addestrato con esse resta com\'è. Prima del prossimo invio il consenso ti verrà chiesto di nuovo.'**
  String get donWithdrawBody;

  /// No description provided for @donQueueSummary.
  ///
  /// In it, this message translates to:
  /// **'Da controllare: {toReview} · Controllati: {reviewed}'**
  String donQueueSummary(int toReview, int reviewed);

  /// No description provided for @donSendCount.
  ///
  /// In it, this message translates to:
  /// **'Invia ({count})'**
  String donSendCount(int count);

  /// No description provided for @donSent.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 campione inviato} other{{count} campioni inviati}}'**
  String donSent(int count);

  /// No description provided for @donDeleteTitle.
  ///
  /// In it, this message translates to:
  /// **'Cancellare questa donazione?'**
  String get donDeleteTitle;

  /// No description provided for @donDeleteBody.
  ///
  /// In it, this message translates to:
  /// **'I suoi campioni vengono tolti dall\'archivio e dai prossimi addestramenti. Un modello già addestrato con essi resta com\'è.'**
  String get donDeleteBody;

  /// No description provided for @donDelete.
  ///
  /// In it, this message translates to:
  /// **'Cancella'**
  String get donDelete;

  /// No description provided for @donDeleted.
  ///
  /// In it, this message translates to:
  /// **'Donazione cancellata'**
  String get donDeleted;

  /// No description provided for @donParts.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 componente} other{{count} componenti}}'**
  String donParts(int count);

  /// No description provided for @donReviewed.
  ///
  /// In it, this message translates to:
  /// **'Controllato'**
  String get donReviewed;

  /// No description provided for @donToReviewShort.
  ///
  /// In it, this message translates to:
  /// **'Da controllare'**
  String get donToReviewShort;

  /// No description provided for @donStatusAccepted.
  ///
  /// In it, this message translates to:
  /// **'{count} accettati'**
  String donStatusAccepted(int count);

  /// No description provided for @donStatusRejected.
  ///
  /// In it, this message translates to:
  /// **'non accettata'**
  String get donStatusRejected;

  /// No description provided for @donStatusInReview.
  ///
  /// In it, this message translates to:
  /// **'in revisione'**
  String get donStatusInReview;

  /// No description provided for @donSamples.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{1 campione} other{{count} campioni}}'**
  String donSamples(int count);

  /// No description provided for @donCopyCode.
  ///
  /// In it, this message translates to:
  /// **'Copia codice'**
  String get donCopyCode;

  /// No description provided for @donCodeCopied.
  ///
  /// In it, this message translates to:
  /// **'Codice copiato'**
  String get donCodeCopied;

  /// No description provided for @donErrOffline.
  ///
  /// In it, this message translates to:
  /// **'Server non raggiungibile. Riprova più tardi.'**
  String get donErrOffline;

  /// No description provided for @donErrBusy.
  ///
  /// In it, this message translates to:
  /// **'Troppi invii in questo momento. Riprova tra un minuto.'**
  String get donErrBusy;

  /// No description provided for @donErrFull.
  ///
  /// In it, this message translates to:
  /// **'Limite di oggi raggiunto. Riprova domani.'**
  String get donErrFull;

  /// No description provided for @donErrRefused.
  ///
  /// In it, this message translates to:
  /// **'Il server ha rifiutato i campioni.'**
  String get donErrRefused;

  /// No description provided for @donErrNotFound.
  ///
  /// In it, this message translates to:
  /// **'Donazione non trovata.'**
  String get donErrNotFound;

  /// No description provided for @donErrServer.
  ///
  /// In it, this message translates to:
  /// **'Errore del server. Riprova più tardi.'**
  String get donErrServer;

  /// No description provided for @donConsentTitle.
  ///
  /// In it, this message translates to:
  /// **'Prima di inviare'**
  String get donConsentTitle;

  /// No description provided for @donConsentWhat.
  ///
  /// In it, this message translates to:
  /// **'Cosa viene inviato: i tratti di penna di ogni campione (posizioni, tempi relativi e pressione) e cosa rappresenta (i componenti del circuito o la formula). Nessun account, nome o identificativo del dispositivo, e niente dai tuoi appunti.'**
  String get donConsentWhat;

  /// No description provided for @donConsentWhy.
  ///
  /// In it, this message translates to:
  /// **'AbelNotes li usa per addestrare e valutare il riconoscimento sul dispositivo, perché impari una scrittura come la tua. Non vengono resi pubblici se non spunti l\'ultima casella. Non scrivere firme, nomi o altro che identifichi te o altre persone.'**
  String get donConsentWhy;

  /// No description provided for @donConsentReceipt.
  ///
  /// In it, this message translates to:
  /// **'Ogni invio dà un codice di ricevuta, salvato in questo browser: con quel codice puoi cancellare la donazione quando vuoi. Revocare il consenso qui cancella tutte le donazioni elencate.'**
  String get donConsentReceipt;

  /// No description provided for @donConsentController.
  ///
  /// In it, this message translates to:
  /// **'Chi è responsabile di questi dati, per quanto tempo sono conservati e quali sono i tuoi diritti: vedi l\'informativa sulla privacy.'**
  String get donConsentController;

  /// No description provided for @donConsentTrain.
  ///
  /// In it, this message translates to:
  /// **'Acconsento che AbelNotes usi questi campioni per addestrare i suoi modelli di riconoscimento.'**
  String get donConsentTrain;

  /// No description provided for @donConsentAge.
  ///
  /// In it, this message translates to:
  /// **'Ho almeno 16 anni e l\'età per dare il consenso nel mio paese (18 in India).'**
  String get donConsentAge;

  /// No description provided for @donConsentRepublish.
  ///
  /// In it, this message translates to:
  /// **'AbelNotes può anche pubblicarli in un dataset (facoltativo).'**
  String get donConsentRepublish;

  /// No description provided for @donConsentRepublishNote.
  ///
  /// In it, this message translates to:
  /// **'Una volta pubblicato un dataset, le copie fatte da altri non si possono ritirare: la revoca ferma solo le pubblicazioni future.'**
  String get donConsentRepublishNote;

  /// No description provided for @donReviewTitle.
  ///
  /// In it, this message translates to:
  /// **'Controlla il campione'**
  String get donReviewTitle;

  /// No description provided for @donReset.
  ///
  /// In it, this message translates to:
  /// **'Ripristina'**
  String get donReset;

  /// No description provided for @donNoParts.
  ///
  /// In it, this message translates to:
  /// **'Nessun componente rimasto. Scarta il campione, o aggiungi un componente trascinando un riquadro.'**
  String get donNoParts;

  /// No description provided for @donReviewHint.
  ///
  /// In it, this message translates to:
  /// **'Tocca un componente per correggerlo o toglierlo. Trascina un riquadro attorno a un componente mancante per aggiungerlo. Pizzica o usa la rotella per ingrandire.'**
  String get donReviewHint;

  /// No description provided for @donDiscard.
  ///
  /// In it, this message translates to:
  /// **'Scarta'**
  String get donDiscard;

  /// No description provided for @donMarkReviewed.
  ///
  /// In it, this message translates to:
  /// **'È corretto'**
  String get donMarkReviewed;

  /// No description provided for @donPickSymbol.
  ///
  /// In it, this message translates to:
  /// **'Che componente è?'**
  String get donPickSymbol;

  /// No description provided for @donRemovePart.
  ///
  /// In it, this message translates to:
  /// **'Togli questo componente'**
  String get donRemovePart;

  /// No description provided for @donFitView.
  ///
  /// In it, this message translates to:
  /// **'Adatta alla vista'**
  String get donFitView;

  /// No description provided for @symResistor.
  ///
  /// In it, this message translates to:
  /// **'Resistore'**
  String get symResistor;

  /// No description provided for @symCapacitor.
  ///
  /// In it, this message translates to:
  /// **'Condensatore'**
  String get symCapacitor;

  /// No description provided for @symCapacitorPolarized.
  ///
  /// In it, this message translates to:
  /// **'Condensatore polarizzato'**
  String get symCapacitorPolarized;

  /// No description provided for @symInductor.
  ///
  /// In it, this message translates to:
  /// **'Induttore'**
  String get symInductor;

  /// No description provided for @symDiode.
  ///
  /// In it, this message translates to:
  /// **'Diodo'**
  String get symDiode;

  /// No description provided for @symVoltageDc.
  ///
  /// In it, this message translates to:
  /// **'Generatore di tensione continua'**
  String get symVoltageDc;

  /// No description provided for @symVoltageAc.
  ///
  /// In it, this message translates to:
  /// **'Generatore di tensione alternata'**
  String get symVoltageAc;

  /// No description provided for @symBattery.
  ///
  /// In it, this message translates to:
  /// **'Batteria'**
  String get symBattery;

  /// No description provided for @symCurrentSource.
  ///
  /// In it, this message translates to:
  /// **'Generatore di corrente'**
  String get symCurrentSource;

  /// No description provided for @symBjt.
  ///
  /// In it, this message translates to:
  /// **'Transistor BJT'**
  String get symBjt;

  /// No description provided for @symFet.
  ///
  /// In it, this message translates to:
  /// **'Transistor FET'**
  String get symFet;

  /// No description provided for @symOpamp.
  ///
  /// In it, this message translates to:
  /// **'Amplificatore operazionale'**
  String get symOpamp;

  /// No description provided for @symIc.
  ///
  /// In it, this message translates to:
  /// **'Circuito integrato'**
  String get symIc;

  /// No description provided for @symTransformer.
  ///
  /// In it, this message translates to:
  /// **'Trasformatore'**
  String get symTransformer;

  /// No description provided for @symSwitch.
  ///
  /// In it, this message translates to:
  /// **'Interruttore'**
  String get symSwitch;

  /// No description provided for @symGnd.
  ///
  /// In it, this message translates to:
  /// **'Massa'**
  String get symGnd;

  /// No description provided for @symVss.
  ///
  /// In it, this message translates to:
  /// **'Alimentazione (VCC/VSS)'**
  String get symVss;

  /// No description provided for @symJunction.
  ///
  /// In it, this message translates to:
  /// **'Nodo'**
  String get symJunction;

  /// No description provided for @symCrossover.
  ///
  /// In it, this message translates to:
  /// **'Incrocio senza contatto'**
  String get symCrossover;

  /// No description provided for @symTerminal.
  ///
  /// In it, this message translates to:
  /// **'Terminale'**
  String get symTerminal;

  /// No description provided for @symArrow.
  ///
  /// In it, this message translates to:
  /// **'Freccia'**
  String get symArrow;

  /// No description provided for @symText.
  ///
  /// In it, this message translates to:
  /// **'Testo'**
  String get symText;

  /// No description provided for @donEmptyGuided.
  ///
  /// In it, this message translates to:
  /// **'Ancora nessun campione. Scrivi qualche formula o simbolo e li ritrovi qui.'**
  String get donEmptyGuided;

  /// No description provided for @donFormulaHintGuided.
  ///
  /// In it, this message translates to:
  /// **'Hai scritto questa formula su richiesta. Se hai scritto altro, correggi il LaTeX o scarta il campione.'**
  String get donFormulaHintGuided;

  /// No description provided for @donLatexLabel.
  ///
  /// In it, this message translates to:
  /// **'LaTeX'**
  String get donLatexLabel;

  /// No description provided for @donLatexEmpty.
  ///
  /// In it, this message translates to:
  /// **'Manca il LaTeX'**
  String get donLatexEmpty;

  /// No description provided for @donLatexTooLong.
  ///
  /// In it, this message translates to:
  /// **'Troppo lungo: al massimo 1000 caratteri'**
  String get donLatexTooLong;

  /// No description provided for @donLatexNotAscii.
  ///
  /// In it, this message translates to:
  /// **'Solo caratteri semplici: al posto di lettere accentate o simboli usa i comandi LaTeX'**
  String get donLatexNotAscii;

  /// No description provided for @donLatexInvalid.
  ///
  /// In it, this message translates to:
  /// **'Non è LaTeX valido: controlla le parentesi graffe e i comandi'**
  String get donLatexInvalid;

  /// No description provided for @donGuidedTitle.
  ///
  /// In it, this message translates to:
  /// **'Scrivi per AbelNotes'**
  String get donGuidedTitle;

  /// No description provided for @donGuidedIntro.
  ///
  /// In it, this message translates to:
  /// **'Scrivi quello che vedi, come lo scriveresti nei tuoi appunti, per aiutare il riconoscimento di AbelNotes a imparare una scrittura come la tua. Le app AbelNotes non inviano mai la tua scrittura: le donazioni partono solo da questa pagina. I campioni restano in questo browser finché non li controlli e premi Invia.'**
  String get donGuidedIntro;

  /// No description provided for @donGuidedFormulas.
  ///
  /// In it, this message translates to:
  /// **'Formule'**
  String get donGuidedFormulas;

  /// No description provided for @donGuidedCircuits.
  ///
  /// In it, this message translates to:
  /// **'Simboli di circuito'**
  String get donGuidedCircuits;

  /// No description provided for @donGuidedWriteFormula.
  ///
  /// In it, this message translates to:
  /// **'Scrivi questa formula'**
  String get donGuidedWriteFormula;

  /// No description provided for @donGuidedDrawSymbol.
  ///
  /// In it, this message translates to:
  /// **'Disegna solo il simbolo, con fili corti'**
  String get donGuidedDrawSymbol;

  /// No description provided for @donGuidedWriteText.
  ///
  /// In it, this message translates to:
  /// **'Scrivi questa etichetta'**
  String get donGuidedWriteText;

  /// No description provided for @donGuidedPadHint.
  ///
  /// In it, this message translates to:
  /// **'Scrivi qui con la penna, il dito o il mouse'**
  String get donGuidedPadHint;

  /// No description provided for @donGuidedUndo.
  ///
  /// In it, this message translates to:
  /// **'Annulla tratto'**
  String get donGuidedUndo;

  /// No description provided for @donGuidedClear.
  ///
  /// In it, this message translates to:
  /// **'Cancella tutto'**
  String get donGuidedClear;

  /// No description provided for @donGuidedSkip.
  ///
  /// In it, this message translates to:
  /// **'Salta'**
  String get donGuidedSkip;

  /// No description provided for @donGuidedNext.
  ///
  /// In it, this message translates to:
  /// **'Avanti'**
  String get donGuidedNext;

  /// No description provided for @donGuidedReview.
  ///
  /// In it, this message translates to:
  /// **'Rivedi e invia ({count})'**
  String donGuidedReview(int count);

  /// No description provided for @donGuidedFull.
  ///
  /// In it, this message translates to:
  /// **'La coda è piena: invia o scarta qualche campione prima.'**
  String get donGuidedFull;

  /// No description provided for @donGuidedTabTitle.
  ///
  /// In it, this message translates to:
  /// **'Contribuisci · AbelNotes'**
  String get donGuidedTabTitle;

  /// No description provided for @srchSection.
  ///
  /// In it, this message translates to:
  /// **'Nelle tue note'**
  String get srchSection;

  /// No description provided for @srchLikely.
  ///
  /// In it, this message translates to:
  /// **'Forse qui, scrittura poco chiara'**
  String get srchLikely;

  /// No description provided for @srchHitsCount.
  ///
  /// In it, this message translates to:
  /// **'{count, plural, one{{count} risultato nelle note} other{{count} risultati nelle note}}'**
  String srchHitsCount(int count);

  /// No description provided for @srchPageN.
  ///
  /// In it, this message translates to:
  /// **'Pagina {page}'**
  String srchPageN(int page);

  /// No description provided for @srchShowMore.
  ///
  /// In it, this message translates to:
  /// **'Mostra altri {count}'**
  String srchShowMore(int count);

  /// No description provided for @srchIndexing.
  ///
  /// In it, this message translates to:
  /// **'Indicizzazione delle note…'**
  String get srchIndexing;

  /// No description provided for @srchNoMatch.
  ///
  /// In it, this message translates to:
  /// **'Nessuna nota contiene “{query}”.'**
  String srchNoMatch(String query);

  /// No description provided for @findHint.
  ///
  /// In it, this message translates to:
  /// **'Trova nel taccuino…'**
  String get findHint;

  /// No description provided for @findInNotebook.
  ///
  /// In it, this message translates to:
  /// **'Trova nel taccuino'**
  String get findInNotebook;

  /// No description provided for @findShort.
  ///
  /// In it, this message translates to:
  /// **'Trova'**
  String get findShort;

  /// No description provided for @findInNotebookSub.
  ///
  /// In it, this message translates to:
  /// **'Testo, formule e PDF'**
  String get findInNotebookSub;

  /// No description provided for @findCount.
  ///
  /// In it, this message translates to:
  /// **'{current} di {total}'**
  String findCount(int current, int total);

  /// No description provided for @findNone.
  ///
  /// In it, this message translates to:
  /// **'Nessun risultato'**
  String get findNone;

  /// No description provided for @findPrevious.
  ///
  /// In it, this message translates to:
  /// **'Risultato precedente (Maiusc+Invio)'**
  String get findPrevious;

  /// No description provided for @findNext.
  ///
  /// In it, this message translates to:
  /// **'Risultato successivo (Invio)'**
  String get findNext;

  /// No description provided for @findClose.
  ///
  /// In it, this message translates to:
  /// **'Chiudi (Esc)'**
  String get findClose;

  /// No description provided for @scanNotes.
  ///
  /// In it, this message translates to:
  /// **'Scansiona appunti'**
  String get scanNotes;

  /// No description provided for @scanNotesSub.
  ///
  /// In it, this message translates to:
  /// **'Fotocamera o immagine, carta o lavagna'**
  String get scanNotesSub;

  /// No description provided for @scanSearching.
  ///
  /// In it, this message translates to:
  /// **'Cerco il foglio'**
  String get scanSearching;

  /// No description provided for @scanHoldStill.
  ///
  /// In it, this message translates to:
  /// **'Tieni fermo'**
  String get scanHoldStill;

  /// No description provided for @scanTooDark.
  ///
  /// In it, this message translates to:
  /// **'Troppo buio: accendi la luce'**
  String get scanTooDark;

  /// No description provided for @scanGlare.
  ///
  /// In it, this message translates to:
  /// **'Riflesso: inclina un po\' il telefono'**
  String get scanGlare;

  /// No description provided for @scanReady.
  ///
  /// In it, this message translates to:
  /// **'Foglio trovato'**
  String get scanReady;

  /// No description provided for @scanReadyTap.
  ///
  /// In it, this message translates to:
  /// **'Foglio trovato: tocca per scattare'**
  String get scanReadyTap;

  /// No description provided for @scanBoardFills.
  ///
  /// In it, this message translates to:
  /// **'La lavagna riempie la vista: tocca per scattare'**
  String get scanBoardFills;

  /// No description provided for @scanPaper.
  ///
  /// In it, this message translates to:
  /// **'Carta'**
  String get scanPaper;

  /// No description provided for @scanBoard.
  ///
  /// In it, this message translates to:
  /// **'Lavagna'**
  String get scanBoard;

  /// No description provided for @scanAuto.
  ///
  /// In it, this message translates to:
  /// **'Scatto automatico'**
  String get scanAuto;

  /// Word under the auto-capture toggle in the scanner; keep it to one short word
  ///
  /// In it, this message translates to:
  /// **'Auto'**
  String get scanAutoShort;

  /// Auto capture is on
  ///
  /// In it, this message translates to:
  /// **'sì'**
  String get scanAutoOn;

  /// Auto capture is off
  ///
  /// In it, this message translates to:
  /// **'no'**
  String get scanAutoOff;

  /// No description provided for @scanTorch.
  ///
  /// In it, this message translates to:
  /// **'Luce'**
  String get scanTorch;

  /// No description provided for @scanPickPicture.
  ///
  /// In it, this message translates to:
  /// **'Scegli un\'immagine'**
  String get scanPickPicture;

  /// No description provided for @scanCapture.
  ///
  /// In it, this message translates to:
  /// **'Scatta'**
  String get scanCapture;

  /// No description provided for @scanClose.
  ///
  /// In it, this message translates to:
  /// **'Chiudi'**
  String get scanClose;

  /// No description provided for @scanCameraDenied.
  ///
  /// In it, this message translates to:
  /// **'Accesso alla fotocamera negato. Puoi consentirlo nelle impostazioni o scegliere un\'immagine.'**
  String get scanCameraDenied;

  /// No description provided for @scanCameraMissing.
  ///
  /// In it, this message translates to:
  /// **'Nessuna fotocamera disponibile. Puoi scegliere un\'immagine.'**
  String get scanCameraMissing;

  /// No description provided for @scanEdges.
  ///
  /// In it, this message translates to:
  /// **'Bordi'**
  String get scanEdges;

  /// No description provided for @scanResult.
  ///
  /// In it, this message translates to:
  /// **'Risultato'**
  String get scanResult;

  /// No description provided for @scanDragCorners.
  ///
  /// In it, this message translates to:
  /// **'Trascina gli angoli sui bordi del foglio'**
  String get scanDragCorners;

  /// No description provided for @scanNoSheet.
  ///
  /// In it, this message translates to:
  /// **'Nessun foglio trovato: trascina gli angoli sui suoi bordi'**
  String get scanNoSheet;

  /// No description provided for @scanWholePicture.
  ///
  /// In it, this message translates to:
  /// **'Immagine intera'**
  String get scanWholePicture;

  /// No description provided for @scanFindSheet.
  ///
  /// In it, this message translates to:
  /// **'Trova il foglio'**
  String get scanFindSheet;

  /// No description provided for @scanRotate.
  ///
  /// In it, this message translates to:
  /// **'Ruota'**
  String get scanRotate;

  /// No description provided for @scanLookScan.
  ///
  /// In it, this message translates to:
  /// **'Scansione'**
  String get scanLookScan;

  /// No description provided for @scanLookOriginal.
  ///
  /// In it, this message translates to:
  /// **'Originale'**
  String get scanLookOriginal;

  /// No description provided for @scanInsert.
  ///
  /// In it, this message translates to:
  /// **'Inserisci immagine'**
  String get scanInsert;

  /// No description provided for @scanAsInk.
  ///
  /// In it, this message translates to:
  /// **'Converti in tratti'**
  String get scanAsInk;

  /// No description provided for @scanRetake.
  ///
  /// In it, this message translates to:
  /// **'Rifai'**
  String get scanRetake;

  /// No description provided for @scanNext.
  ///
  /// In it, this message translates to:
  /// **'Avanti'**
  String get scanNext;

  /// No description provided for @scanWorking.
  ///
  /// In it, this message translates to:
  /// **'Raddrizzo il foglio…'**
  String get scanWorking;

  /// No description provided for @scanReadFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile leggere l\'immagine'**
  String get scanReadFailed;

  /// No description provided for @qcHandHint.
  ///
  /// In it, this message translates to:
  /// **'Con la Mano le dita spostano la pagina. Tocca la penna per scrivere col dito.'**
  String get qcHandHint;

  /// No description provided for @qcHandHintAction.
  ///
  /// In it, this message translates to:
  /// **'Usa la penna'**
  String get qcHandHintAction;

  /// No description provided for @libDefaultNotebookTitle.
  ///
  /// In it, this message translates to:
  /// **'Taccuino {n}'**
  String libDefaultNotebookTitle(int n);

  /// No description provided for @chromeFingerMovesTooltip.
  ///
  /// In it, this message translates to:
  /// **'Il dito sposta la pagina'**
  String get chromeFingerMovesTooltip;

  /// No description provided for @chromeFingerWritesTooltip.
  ///
  /// In it, this message translates to:
  /// **'Il dito scrive'**
  String get chromeFingerWritesTooltip;

  /// No description provided for @onbSubtitle.
  ///
  /// In it, this message translates to:
  /// **'Formule in LaTeX pulito, circuiti in schemi ordinati.'**
  String get onbSubtitle;

  /// No description provided for @onbStartWriting.
  ///
  /// In it, this message translates to:
  /// **'Inizia a scrivere'**
  String get onbStartWriting;

  /// No description provided for @onbHaveCloud.
  ///
  /// In it, this message translates to:
  /// **'Hai già appunti nel cloud?'**
  String get onbHaveCloud;

  /// No description provided for @onbNextcloudPill.
  ///
  /// In it, this message translates to:
  /// **'Nextcloud'**
  String get onbNextcloudPill;

  /// No description provided for @libStarterNotebookTitle.
  ///
  /// In it, this message translates to:
  /// **'Il mio taccuino'**
  String get libStarterNotebookTitle;

  /// No description provided for @backupNudgeTitle.
  ///
  /// In it, this message translates to:
  /// **'Metti al sicuro i tuoi appunti: collega Drive o Nextcloud'**
  String get backupNudgeTitle;

  /// No description provided for @supportTitle.
  ///
  /// In it, this message translates to:
  /// **'Sostieni AbelNotes'**
  String get supportTitle;

  /// No description provided for @supportNudge.
  ///
  /// In it, this message translates to:
  /// **'Ti piace AbelNotes?'**
  String get supportNudge;

  /// No description provided for @supportNotNow.
  ///
  /// In it, this message translates to:
  /// **'Non ora'**
  String get supportNotNow;

  /// No description provided for @supportNudgeHint.
  ///
  /// In it, this message translates to:
  /// **'Da 3 \$ al mese, o una volta sola'**
  String get supportNudgeHint;

  /// No description provided for @supportUsesTitle.
  ///
  /// In it, this message translates to:
  /// **'Cosa copre il tuo contributo'**
  String get supportUsesTitle;

  /// No description provided for @supportUseApple.
  ///
  /// In it, this message translates to:
  /// **'L\'iscrizione annuale ad Apple, per pubblicare AbelNotes su iPad'**
  String get supportUseApple;

  /// No description provided for @supportUseServers.
  ///
  /// In it, this message translates to:
  /// **'Il sito, la web app e i suoi server'**
  String get supportUseServers;

  /// No description provided for @supportUseTime.
  ///
  /// In it, this message translates to:
  /// **'Il tempo per nuove funzioni e correzioni'**
  String get supportUseTime;

  /// No description provided for @supportNudgeOpen.
  ///
  /// In it, this message translates to:
  /// **'Sostieni su GitHub'**
  String get supportNudgeOpen;

  /// No description provided for @supportFactOpen.
  ///
  /// In it, this message translates to:
  /// **'Open source'**
  String get supportFactOpen;

  /// No description provided for @supportFactYours.
  ///
  /// In it, this message translates to:
  /// **'I tuoi dati restano tuoi'**
  String get supportFactYours;

  /// No description provided for @supportFactNoAds.
  ///
  /// In it, this message translates to:
  /// **'Nessuna pubblicità'**
  String get supportFactNoAds;

  /// No description provided for @supportNudgeBody.
  ///
  /// In it, this message translates to:
  /// **'È gratis e lo resterà. Un progetto indipendente, sviluppato nel tempo libero: un piccolo contributo aiuta a continuare e a portarlo su iPad.'**
  String get supportNudgeBody;

  /// No description provided for @supportAboutBody.
  ///
  /// In it, this message translates to:
  /// **'È gratis e lo resterà. Un progetto indipendente, sviluppato nel tempo libero: un piccolo contributo aiuta a continuare.'**
  String get supportAboutBody;

  /// No description provided for @supportThanks.
  ///
  /// In it, this message translates to:
  /// **'Grazie per il tuo sostegno ad AbelNotes!'**
  String get supportThanks;

  /// No description provided for @setRateOnPlay.
  ///
  /// In it, this message translates to:
  /// **'Valuta su Google Play'**
  String get setRateOnPlay;

  /// No description provided for @setRateOnPlaySub.
  ///
  /// In it, this message translates to:
  /// **'Una recensione aiuta altre persone a trovare AbelNotes.'**
  String get setRateOnPlaySub;

  /// No description provided for @setRateOnPlayAction.
  ///
  /// In it, this message translates to:
  /// **'Valuta'**
  String get setRateOnPlayAction;

  /// No description provided for @setAboutOfflineFoss.
  ///
  /// In it, this message translates to:
  /// **'Funziona offline; la sincronia con Nextcloud o WebDAV è facoltativa.'**
  String get setAboutOfflineFoss;

  /// No description provided for @backupNudgeTitleFoss.
  ///
  /// In it, this message translates to:
  /// **'Metti al sicuro i tuoi appunti: collega Nextcloud o WebDAV'**
  String get backupNudgeTitleFoss;

  /// No description provided for @qlAdvancedLocalOnlyFoss.
  ///
  /// In it, this message translates to:
  /// **'Questi strumenti di recupero servono solo quando è collegato un server.'**
  String get qlAdvancedLocalOnlyFoss;

  /// No description provided for @qcStylusSwitched.
  ///
  /// In it, this message translates to:
  /// **'Ora il dito sposta la pagina'**
  String get qcStylusSwitched;

  /// No description provided for @qcStylusOnlyHint.
  ///
  /// In it, this message translates to:
  /// **'Il dito sposta la pagina, scrive solo la penna'**
  String get qcStylusOnlyHint;

  /// No description provided for @qcStylusKeepFinger.
  ///
  /// In it, this message translates to:
  /// **'Scrivi col dito'**
  String get qcStylusKeepFinger;

  /// No description provided for @qcRecognizeHint.
  ///
  /// In it, this message translates to:
  /// **'Cerchia una formula o un circuito con il lazo, poi tocca Riconosci.'**
  String get qcRecognizeHint;

  /// No description provided for @csRecognizeNothingFound.
  ///
  /// In it, this message translates to:
  /// **'Niente da riconoscere nella selezione.'**
  String get csRecognizeNothingFound;

  /// No description provided for @syncLocalOnlyExplain.
  ///
  /// In it, this message translates to:
  /// **'Salvato solo su questo dispositivo. Collega un cloud nelle Impostazioni per sincronizzarlo.'**
  String get syncLocalOnlyExplain;

  /// No description provided for @syncKeptLocalExplain.
  ///
  /// In it, this message translates to:
  /// **'Tenuto solo su questo dispositivo: la sincronizzazione è spenta per questo taccuino.'**
  String get syncKeptLocalExplain;

  /// No description provided for @libNewNotebookSub.
  ///
  /// In it, this message translates to:
  /// **'Pagine, come un quaderno'**
  String get libNewNotebookSub;

  /// No description provided for @libNewSketchSub.
  ///
  /// In it, this message translates to:
  /// **'Un foglio senza fine'**
  String get libNewSketchSub;

  /// No description provided for @e2eTitle.
  ///
  /// In it, this message translates to:
  /// **'Crittografia end-to-end'**
  String get e2eTitle;

  /// No description provided for @e2eOffDesc.
  ///
  /// In it, this message translates to:
  /// **'Disattivata. Chi gestisce il server può leggere i tuoi appunti.'**
  String get e2eOffDesc;

  /// No description provided for @e2eOnDesc.
  ///
  /// In it, this message translates to:
  /// **'Attiva. Gli appunti vengono cifrati sui tuoi dispositivi prima dell\'invio: solo chi ha la passphrase può leggerli.'**
  String get e2eOnDesc;

  /// No description provided for @e2eCheckingDesc.
  ///
  /// In it, this message translates to:
  /// **'Controllo del server…'**
  String get e2eCheckingDesc;

  /// No description provided for @e2eLockedDesc.
  ///
  /// In it, this message translates to:
  /// **'Questa libreria è cifrata. Sbloccala su questo dispositivo per sincronizzare.'**
  String get e2eLockedDesc;

  /// No description provided for @e2eMigratingDesc.
  ///
  /// In it, this message translates to:
  /// **'Cifratura della libreria: {done} di {total} file'**
  String e2eMigratingDesc(int done, int total);

  /// No description provided for @e2eDisablingDesc.
  ///
  /// In it, this message translates to:
  /// **'Rimozione della cifratura: {done} di {total} file'**
  String e2eDisablingDesc(int done, int total);

  /// No description provided for @e2ePendingDesc.
  ///
  /// In it, this message translates to:
  /// **'Cifratura della libreria…'**
  String get e2ePendingDesc;

  /// No description provided for @e2ePassHint.
  ///
  /// In it, this message translates to:
  /// **'Puoi continuare a scrivere. Se chiudi l\'app, alla riapertura riprende da dove era arrivata. La sincronizzazione riparte alla fine.'**
  String get e2ePassHint;

  /// No description provided for @e2ePassWaiting.
  ///
  /// In it, this message translates to:
  /// **'In pausa: alcuni file non sono ancora stati copiati. Riprova da sola, non si perde niente.'**
  String get e2ePassWaiting;

  /// No description provided for @e2eMissingDesc.
  ///
  /// In it, this message translates to:
  /// **'Questa libreria era crittografata, ma il file delle chiavi non è più sul server. La sincronizzazione è in pausa, così niente viene caricato in chiaro.'**
  String get e2eMissingDesc;

  /// No description provided for @e2eMissingGo.
  ///
  /// In it, this message translates to:
  /// **'Sincronizza senza crittografia'**
  String get e2eMissingGo;

  /// No description provided for @e2eMissingBody.
  ///
  /// In it, this message translates to:
  /// **'Continua solo se hai disattivato tu la crittografia o cancellato tu la libreria sul server. Le note verranno caricate in una forma che il server può leggere.'**
  String get e2eMissingBody;

  /// No description provided for @e2eShareNote.
  ///
  /// In it, this message translates to:
  /// **'La crittografia è attiva, ma questo PDF resta leggibile sul tuo server finché non revochi il link.'**
  String get e2eShareNote;

  /// No description provided for @e2eTrashTitle.
  ///
  /// In it, this message translates to:
  /// **'La libreria è cifrata. Manca un passo, tocca a te.'**
  String get e2eTrashTitle;

  /// No description provided for @e2eTrashBody.
  ///
  /// In it, this message translates to:
  /// **'Le vecchie copie leggibili possono essere ancora nel cestino del server (Nextcloud lo conserva 30 giorni, se non cambiato). Prima apri qualche taccuino su un altro dispositivo, poi svuota il cestino sul server: non si può annullare.'**
  String get e2eTrashBody;

  /// No description provided for @e2eTrashDone.
  ///
  /// In it, this message translates to:
  /// **'Fatto, nascondi'**
  String get e2eTrashDone;

  /// No description provided for @e2eTurnOn.
  ///
  /// In it, this message translates to:
  /// **'Attiva'**
  String get e2eTurnOn;

  /// No description provided for @e2eUnlock.
  ///
  /// In it, this message translates to:
  /// **'Sblocca'**
  String get e2eUnlock;

  /// No description provided for @e2eChangePassphrase.
  ///
  /// In it, this message translates to:
  /// **'Cambia passphrase'**
  String get e2eChangePassphrase;

  /// No description provided for @e2eNewRecovery.
  ///
  /// In it, this message translates to:
  /// **'Nuova chiave di recupero'**
  String get e2eNewRecovery;

  /// No description provided for @e2eTurnOff.
  ///
  /// In it, this message translates to:
  /// **'Disattiva'**
  String get e2eTurnOff;

  /// No description provided for @e2eForget.
  ///
  /// In it, this message translates to:
  /// **'Dimentica su questo dispositivo'**
  String get e2eForget;

  /// No description provided for @e2eIntroTitle.
  ///
  /// In it, this message translates to:
  /// **'Cifrare la libreria?'**
  String get e2eIntroTitle;

  /// No description provided for @e2eIntroBody.
  ///
  /// In it, this message translates to:
  /// **'Taccuini, immagini, PDF e nomi delle cartelle vengono cifrati sui tuoi dispositivi. Il server conserva solo file che non può leggere.\n\nPrima aggiorna AbelNotes su tutti i dispositivi che usi: le versioni precedenti non aprono una libreria cifrata.\n\nSe perdi sia la passphrase sia la chiave di recupero, nessuno potrà recuperare i tuoi appunti dal server.\n\nDurante la cifratura il server tiene entrambe le copie: serve spazio libero pari a circa tutta la libreria.'**
  String get e2eIntroBody;

  /// No description provided for @e2eContinue.
  ///
  /// In it, this message translates to:
  /// **'Continua'**
  String get e2eContinue;

  /// No description provided for @e2ePassphraseTitle.
  ///
  /// In it, this message translates to:
  /// **'Scegli una passphrase'**
  String get e2ePassphraseTitle;

  /// No description provided for @e2ePassphraseHint.
  ///
  /// In it, this message translates to:
  /// **'Almeno 10 caratteri. Qualche parola scollegata funziona bene.'**
  String get e2ePassphraseHint;

  /// No description provided for @e2ePassphrase.
  ///
  /// In it, this message translates to:
  /// **'Passphrase'**
  String get e2ePassphrase;

  /// No description provided for @e2ePassphraseRepeat.
  ///
  /// In it, this message translates to:
  /// **'Ripeti la passphrase'**
  String get e2ePassphraseRepeat;

  /// No description provided for @e2ePassphraseShort.
  ///
  /// In it, this message translates to:
  /// **'Almeno 10 caratteri.'**
  String get e2ePassphraseShort;

  /// No description provided for @e2ePassphraseMismatch.
  ///
  /// In it, this message translates to:
  /// **'Le due passphrase sono diverse.'**
  String get e2ePassphraseMismatch;

  /// No description provided for @e2eRecoveryTitle.
  ///
  /// In it, this message translates to:
  /// **'La tua chiave di recupero'**
  String get e2eRecoveryTitle;

  /// No description provided for @e2eRecoveryBody.
  ///
  /// In it, this message translates to:
  /// **'Conservala in un posto sicuro, lontano da questo dispositivo. Apre la libreria se dimentichi la passphrase. Viene mostrata solo ora.'**
  String get e2eRecoveryBody;

  /// No description provided for @e2eCopy.
  ///
  /// In it, this message translates to:
  /// **'Copia'**
  String get e2eCopy;

  /// No description provided for @e2eCopied.
  ///
  /// In it, this message translates to:
  /// **'Copiata'**
  String get e2eCopied;

  /// No description provided for @e2eRecoveryConfirm.
  ///
  /// In it, this message translates to:
  /// **'Scrivi gli ultimi 4 caratteri per confermare che l\'hai salvata'**
  String get e2eRecoveryConfirm;

  /// No description provided for @e2eRecoveryWrong.
  ///
  /// In it, this message translates to:
  /// **'Non sono gli ultimi 4 caratteri.'**
  String get e2eRecoveryWrong;

  /// No description provided for @e2eStart.
  ///
  /// In it, this message translates to:
  /// **'Cifra'**
  String get e2eStart;

  /// No description provided for @e2eUnlockTitle.
  ///
  /// In it, this message translates to:
  /// **'Sblocca la libreria cifrata'**
  String get e2eUnlockTitle;

  /// No description provided for @e2eUnlockBody.
  ///
  /// In it, this message translates to:
  /// **'Inserisci la passphrase, o la chiave di recupero, scelta quando è stata attivata la cifratura.'**
  String get e2eUnlockBody;

  /// No description provided for @e2eUseRecovery.
  ///
  /// In it, this message translates to:
  /// **'Usa la chiave di recupero'**
  String get e2eUseRecovery;

  /// No description provided for @e2eUsePassphrase.
  ///
  /// In it, this message translates to:
  /// **'Usa la passphrase'**
  String get e2eUsePassphrase;

  /// No description provided for @e2eRecoveryKey.
  ///
  /// In it, this message translates to:
  /// **'Chiave di recupero'**
  String get e2eRecoveryKey;

  /// No description provided for @e2eWrongSecret.
  ///
  /// In it, this message translates to:
  /// **'Non apre questa libreria.'**
  String get e2eWrongSecret;

  /// No description provided for @e2eTurnOffTitle.
  ///
  /// In it, this message translates to:
  /// **'Disattivare la cifratura?'**
  String get e2eTurnOffTitle;

  /// No description provided for @e2eTurnOffBody.
  ///
  /// In it, this message translates to:
  /// **'Ogni file sul server viene riscritto in chiaro e il server potrà di nuovo leggere i tuoi appunti.'**
  String get e2eTurnOffBody;

  /// No description provided for @e2eForgetTitle.
  ///
  /// In it, this message translates to:
  /// **'Dimenticare la chiave su questo dispositivo?'**
  String get e2eForgetTitle;

  /// No description provided for @e2eForgetBody.
  ///
  /// In it, this message translates to:
  /// **'Questo dispositivo smette di sincronizzare finché non lo sblocchi di nuovo. La libreria resta cifrata.'**
  String get e2eForgetBody;

  /// No description provided for @e2eNewPassphraseTitle.
  ///
  /// In it, this message translates to:
  /// **'Nuova passphrase'**
  String get e2eNewPassphraseTitle;

  /// No description provided for @e2eDone.
  ///
  /// In it, this message translates to:
  /// **'Fatto'**
  String get e2eDone;

  /// No description provided for @e2eLockedBanner.
  ///
  /// In it, this message translates to:
  /// **'Questa libreria è cifrata: sbloccala per sincronizzare.'**
  String get e2eLockedBanner;

  /// No description provided for @e2eElsewhereMigratingDesc.
  ///
  /// In it, this message translates to:
  /// **'La crittografia viene attivata da un altro dispositivo. La sincronizzazione è in pausa finché non termina, poi sblocca questo dispositivo.'**
  String get e2eElsewhereMigratingDesc;

  /// No description provided for @e2eElsewhereDisablingDesc.
  ///
  /// In it, this message translates to:
  /// **'La crittografia viene disattivata da un altro dispositivo. La sincronizzazione è in pausa finché non termina.'**
  String get e2eElsewhereDisablingDesc;

  /// No description provided for @e2eDisablingPendingDesc.
  ///
  /// In it, this message translates to:
  /// **'Rimozione della crittografia…'**
  String get e2eDisablingPendingDesc;

  /// No description provided for @e2eFailed.
  ///
  /// In it, this message translates to:
  /// **'Impossibile completare: {error}'**
  String e2eFailed(String error);

  /// No description provided for @vaultOn.
  ///
  /// In it, this message translates to:
  /// **'Anche le note su questo dispositivo sono cifrate.'**
  String get vaultOn;

  /// No description provided for @vaultWorking.
  ///
  /// In it, this message translates to:
  /// **'Cifratura delle note su questo dispositivo: {done} file su {total}. Puoi continuare a lavorare.'**
  String vaultWorking(int done, int total);

  /// No description provided for @vaultPending.
  ///
  /// In it, this message translates to:
  /// **'Alcuni file su questo dispositivo non sono ancora cifrati. AbelNotes riproverà da solo.'**
  String get vaultPending;

  /// No description provided for @vaultNoKeyring.
  ///
  /// In it, this message translates to:
  /// **'Le note su questo dispositivo non sono cifrate: il sistema non offre un posto sicuro per la chiave.'**
  String get vaultNoKeyring;

  /// No description provided for @vaultWeb.
  ///
  /// In it, this message translates to:
  /// **'La copia tenuta in questo browser non è cifrata.'**
  String get vaultWeb;

  /// No description provided for @vaultLockedTitle.
  ///
  /// In it, this message translates to:
  /// **'Le tue note sono bloccate'**
  String get vaultLockedTitle;

  /// No description provided for @vaultLockedBody.
  ///
  /// In it, this message translates to:
  /// **'Le note su questo dispositivo sono cifrate e il sistema non ha dato la chiave ad AbelNotes. Inserisci la passphrase della libreria, oppure sblocca il portachiavi di sistema e riprova.'**
  String get vaultLockedBody;

  /// No description provided for @vaultLockedNoCard.
  ///
  /// In it, this message translates to:
  /// **'Le note su questo dispositivo sono cifrate e il sistema non ha dato la chiave ad AbelNotes. Sblocca il portachiavi di sistema e riprova.'**
  String get vaultLockedNoCard;

  /// No description provided for @vaultStillLocked.
  ///
  /// In it, this message translates to:
  /// **'La chiave non è ancora disponibile.'**
  String get vaultStillLocked;

  /// No description provided for @vaultRetry.
  ///
  /// In it, this message translates to:
  /// **'Riprova'**
  String get vaultRetry;

  /// No description provided for @vaultSetAside.
  ///
  /// In it, this message translates to:
  /// **'Inizia senza queste note'**
  String get vaultSetAside;

  /// No description provided for @vaultSetAsideBody.
  ///
  /// In it, this message translates to:
  /// **'I file cifrati restano in una cartella separata su questo dispositivo e AbelNotes parte vuoto. Ciò che è sul server si può scaricare di nuovo. Le modifiche mai caricate restano illeggibili senza la chiave.'**
  String get vaultSetAsideBody;

  /// No description provided for @updateGateTitle.
  ///
  /// In it, this message translates to:
  /// **'Aggiorna per continuare'**
  String get updateGateTitle;

  /// No description provided for @updateGateBody.
  ///
  /// In it, this message translates to:
  /// **'Questo aggiornamento risolve un problema importante. Le tue note restano dove sono.'**
  String get updateGateBody;

  /// No description provided for @updateGateButton.
  ///
  /// In it, this message translates to:
  /// **'Aggiorna'**
  String get updateGateButton;

  /// No description provided for @updateNoticeReady.
  ///
  /// In it, this message translates to:
  /// **'È pronta una nuova versione di AbelNotes.'**
  String get updateNoticeReady;

  /// No description provided for @updateNoticeRunning.
  ///
  /// In it, this message translates to:
  /// **'Aggiornamento di AbelNotes…'**
  String get updateNoticeRunning;

  /// No description provided for @flatpakUpdateInstalled.
  ///
  /// In it, this message translates to:
  /// **'Aggiornamento installato. Riavvia AbelNotes per usarlo.'**
  String get flatpakUpdateInstalled;

  /// No description provided for @flatpakUpdateFailed.
  ///
  /// In it, this message translates to:
  /// **'L\'aggiornamento non è riuscito. Prova dal gestore delle app o con flatpak update.'**
  String get flatpakUpdateFailed;

  /// No description provided for @updateNoticeLater.
  ///
  /// In it, this message translates to:
  /// **'Più tardi'**
  String get updateNoticeLater;

  /// No description provided for @webUpdateReload.
  ///
  /// In it, this message translates to:
  /// **'Ricarica'**
  String get webUpdateReload;

  /// No description provided for @csExportIncomplete.
  ///
  /// In it, this message translates to:
  /// **'Esportate {done} pagine su {total}. Le altre non si riescono a leggere su questo dispositivo.'**
  String csExportIncomplete(int done, int total);

  /// No description provided for @csPdfImportIncomplete.
  ///
  /// In it, this message translates to:
  /// **'Importate {done} pagine del PDF su {total}. Le altre non si riescono a leggere.'**
  String csPdfImportIncomplete(int done, int total);

  /// No description provided for @setExportLibraryPartial.
  ///
  /// In it, this message translates to:
  /// **'Esportati {done} taccuini su {total}. Gli altri non sono su questo dispositivo e non si riescono a scaricare.'**
  String setExportLibraryPartial(int done, int total);

  /// No description provided for @setTrashRestored.
  ///
  /// In it, this message translates to:
  /// **'\"{title}\" è di nuovo nella libreria.'**
  String setTrashRestored(String title);

  /// No description provided for @setTrashActionFailed.
  ///
  /// In it, this message translates to:
  /// **'Qualcosa non ha funzionato con il cestino. Riprova.'**
  String get setTrashActionFailed;

  /// No description provided for @webTabTitle.
  ///
  /// In it, this message translates to:
  /// **'AbelNotes è aperto in un\'altra scheda'**
  String get webTabTitle;

  /// No description provided for @webTabBody.
  ///
  /// In it, this message translates to:
  /// **'I tuoi appunti sono conservati in questo browser e ci può lavorare una scheda alla volta.'**
  String get webTabBody;

  /// No description provided for @webTabUse.
  ///
  /// In it, this message translates to:
  /// **'Usa qui'**
  String get webTabUse;

  /// No description provided for @webTabSaving.
  ///
  /// In it, this message translates to:
  /// **'Salvataggio nell\'altra scheda…'**
  String get webTabSaving;

  /// No description provided for @webTabRefused.
  ///
  /// In it, this message translates to:
  /// **'L\'altra scheda ha ancora appunti che il browser non è riuscito a salvare. Torna lì e libera prima un po\' di spazio.'**
  String get webTabRefused;

  /// No description provided for @whatsNewTitle.
  ///
  /// In it, this message translates to:
  /// **'Novità di AbelNotes {version}'**
  String whatsNewTitle(String version);

  /// No description provided for @whatsNewPages.
  ///
  /// In it, this message translates to:
  /// **'Tocca il numero di pagina in un taccuino per vedere tutte le pagine. Su uno schermo largo puoi fissarle accanto alla pagina.'**
  String get whatsNewPages;

  /// No description provided for @whatsNewDarkPage.
  ///
  /// In it, this message translates to:
  /// **'«{name}» nel menu del taccuino: scrivi chiaro su scuro. Le note non cambiano.'**
  String whatsNewDarkPage(String name);

  /// No description provided for @whatsNewBigNotebooks.
  ///
  /// In it, this message translates to:
  /// **'I taccuini grandi usano molta meno memoria.'**
  String get whatsNewBigNotebooks;

  /// No description provided for @whatsNewEncryptedDevice.
  ///
  /// In it, this message translates to:
  /// **'Con la crittografia end-to-end attiva, ora gli appunti sono cifrati anche su questo dispositivo.'**
  String get whatsNewEncryptedDevice;

  /// No description provided for @whatsNewSettings.
  ///
  /// In it, this message translates to:
  /// **'Novità'**
  String get whatsNewSettings;

  /// No description provided for @whatsNewShow.
  ///
  /// In it, this message translates to:
  /// **'Mostra'**
  String get whatsNewShow;

  /// No description provided for @rvIntro.
  ///
  /// In it, this message translates to:
  /// **'Tocca qualsiasi punto per correggerlo.'**
  String get rvIntro;

  /// No description provided for @rvLeftOut.
  ///
  /// In it, this message translates to:
  /// **'Tolto dal documento'**
  String get rvLeftOut;

  /// No description provided for @rvAsPicture.
  ///
  /// In it, this message translates to:
  /// **'Tieni come immagine'**
  String get rvAsPicture;

  /// No description provided for @rvAsRead.
  ///
  /// In it, this message translates to:
  /// **'Torna a quanto letto'**
  String get rvAsRead;

  /// No description provided for @rvStaysPicture.
  ///
  /// In it, this message translates to:
  /// **'Resta un\'immagine'**
  String get rvStaysPicture;

  /// No description provided for @rvCircuitCode.
  ///
  /// In it, this message translates to:
  /// **'Circuito, esportato come codice circuitikz'**
  String get rvCircuitCode;

  /// No description provided for @rvLeaveBody.
  ///
  /// In it, this message translates to:
  /// **'Se esci ora perdi le correzioni.'**
  String get rvLeaveBody;

  /// No description provided for @rvToCheck.
  ///
  /// In it, this message translates to:
  /// **'{count} da controllare'**
  String rvToCheck(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
        'de',
        'en',
        'es',
        'fr',
        'it',
        'ja',
        'pt',
        'ru',
        'zh'
      ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'ja':
      return AppLocalizationsJa();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
