// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get csPdfTextCopied => 'Texte copié';

  @override
  String csCopyFailed(String error) {
    return 'Échec de la copie : $error';
  }

  @override
  String get csCopy => 'Copier';

  @override
  String get csSyncInProgress => 'Synchronisation en cours…';

  @override
  String get csSaved => 'Enregistré !';

  @override
  String csErrorGeneric(String error) {
    return 'Erreur : $error';
  }

  @override
  String get csSelectionCopied => 'Sélection copiée';

  @override
  String get csSelectionCut => 'Sélection coupée';

  @override
  String get csShortcutsTitle => 'Raccourcis clavier';

  @override
  String get csShortcutGroupGeneral => 'Général';

  @override
  String get csSaveNow => 'Enregistrer maintenant';

  @override
  String get csShortcutUndo => 'Annuler';

  @override
  String get csShortcutRedo => 'Rétablir';

  @override
  String get csSelectAll => 'Tout sélectionner';

  @override
  String get csShortcutResetZoom => 'Réinitialiser le zoom';

  @override
  String get csShortcutDeselect => 'Désélectionner / annuler';

  @override
  String get csShortcutFullScreen => 'Plein écran';

  @override
  String get csShortcutThisGuide => 'Cet aide-mémoire';

  @override
  String get csShortcutGroupClipboard => 'Presse-papiers';

  @override
  String get csShortcutCopySelection => 'Copier la sélection';

  @override
  String get csShortcutCutSelection => 'Couper la sélection';

  @override
  String get csPaste => 'Coller';

  @override
  String get csShortcutDuplicateSelection => 'Dupliquer la sélection';

  @override
  String get csShortcutKeyDeleteBackspace => 'Suppr / Retour arrière';

  @override
  String get csShortcutDeleteElementOrSelection =>
      'Supprimer l\'élément ou la sélection';

  @override
  String get csShortcutGroupTools => 'Outils';

  @override
  String get csToolPen => 'Stylo';

  @override
  String get csToolBrush => 'Pinceau';

  @override
  String get csToolEraser => 'Gomme';

  @override
  String get csToolLasso => 'Lasso';

  @override
  String get csToolHand => 'Main / déplacer';

  @override
  String get csToolText => 'Texte';

  @override
  String get csToolShape => 'Forme';

  @override
  String get csClose => 'Fermer';

  @override
  String get csUnsavedChangesTitle => 'Modifications non enregistrées';

  @override
  String get csLocalSaveFailed =>
      'Impossible d\'enregistrer sur cet appareil. Nouvel essai automatique. Ne fermez pas l\'app.';

  @override
  String get csLocalSaveFailedNoSpace =>
      'Plus d\'espace sur cet appareil : vos dernières modifications ne sont pas enregistrées. Libérez de l\'espace, l\'enregistrement réessaie tout seul.';

  @override
  String get csUnsavedLocalBody =>
      'Vos dernières modifications ne sont pas enregistrées sur cet appareil. En partant maintenant, vous les perdez.';

  @override
  String csPreviewBanner(String name) {
    return 'Aperçu de « $name » : absent de votre bibliothèque, rien n\'est enregistré.';
  }

  @override
  String csPreviewBannerOwned(String name) {
    return 'Aperçu de « $name » : une copie est déjà dans votre bibliothèque, rien n\'est enregistré ici.';
  }

  @override
  String get csPreviewAdd => 'Ajouter à la bibliothèque';

  @override
  String get csPreviewAddCopy => 'Ajouter comme copie';

  @override
  String get csPreviewOpenMine => 'Ouvrir ma copie';

  @override
  String libOpenAfterClose(String name) {
    return 'Fermez le carnet ouvert pour voir « $name ».';
  }

  @override
  String get csRetrySave => 'Réessayer';

  @override
  String get csDiscard => 'Ne pas enregistrer';

  @override
  String get csCancel => 'Annuler';

  @override
  String get csSave => 'Enregistrer';

  @override
  String get csOpeningLink => 'Ouverture du lien…';

  @override
  String get csCannotOpenLink => 'Impossible d\'ouvrir le lien';

  @override
  String get csPdfRasterizing => 'Rastérisation du PDF…';

  @override
  String csPdfImportProgress(int done, int total) {
    return 'Import du PDF : $done/$total';
  }

  @override
  String get csPdfReadFailed =>
      'Impossible de lire le PDF : aucune page trouvée';

  @override
  String csPdfImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'PDF importé : $_temp0';
  }

  @override
  String get csNoNotebookOpen => 'Aucun carnet ouvert';

  @override
  String get csNoPages => 'Aucune page';

  @override
  String get csRetrySync => 'Relancer la synchronisation';

  @override
  String csPagesRestoredBlank(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages remplacées par des pages vierges',
      one: '$count page remplacée par une page vierge',
    );
    return '$_temp0';
  }

  @override
  String get csDeletePage => 'Supprimer la page';

  @override
  String csMissingDownloadingTitle(int page) {
    return 'Téléchargement de la page $page…';
  }

  @override
  String get csMissingDownloadingBody =>
      'Cette page n\'est pas encore sur cet appareil. Le serveur l\'a : elle se télécharge et apparaîtra ici dès qu\'elle sera prête.';

  @override
  String csMissingOfflineTitle(int page) {
    return 'Page $page pas encore téléchargée';
  }

  @override
  String get csMissingOfflineBody =>
      'Cette page n\'est pas encore sur cet appareil et le serveur ne répond pas pour le moment. Une nouvelle tentative a lieu automatiquement ; la page apparaîtra dès le retour de la connexion. Rien n\'est modifié entre-temps.';

  @override
  String csMissingGoneTitle(int page) {
    return 'Page $page manquante';
  }

  @override
  String get csMissingGoneBody =>
      'Le fichier de cette page n\'est ni sur cet appareil ni sur le serveur. Si un autre appareil affiche encore la page, ouvrez-la là-bas : elle sera de nouveau envoyée et reviendra aussi ici.';

  @override
  String get csMissingNoServerBody =>
      'Le fichier de cette page n\'est pas sur cet appareil et le carnet n\'est synchronisé avec aucun serveur.';

  @override
  String get csMissingPreviousPage => 'Page précédente';

  @override
  String get csMissingLastResort =>
      'Seulement si vous êtes sûr que la page n\'existe plus nulle part :';

  @override
  String get csMissingReplaceAction => 'Remplacer par une page vierge';

  @override
  String csMissingReplaceAll(int count) {
    return 'Tout remplacer ($count)';
  }

  @override
  String csMissingReplaceConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remplacer $count pages par des pages vierges ?',
      one: 'Remplacer la page par une page vierge ?',
    );
    return '$_temp0';
  }

  @override
  String csMissingReplaceConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Les pages vierges sont synchronisées sur tous vos appareils. Si les originaux existent encore sur un autre appareil, ils seront écrasés.',
      one:
          'La page vierge est synchronisée sur tous vos appareils. Si l\'original existe encore sur un autre appareil, il sera écrasé.',
    );
    return '$_temp0';
  }

  @override
  String get csMissingDeleteConfirmTitle => 'Supprimer la page ?';

  @override
  String get csMissingDeleteConfirmBody =>
      'La page est retirée du carnet sur tous les appareils synchronisés.';

  @override
  String csSyncProgressCount(int done, int total) {
    return 'Synchronisation $done/$total';
  }

  @override
  String get csSyncing => 'Synchronisation…';

  @override
  String csShapeRecognizedLabel(String shape) {
    return 'Forme : $shape';
  }

  @override
  String get csConfirmShapeSemantics => 'Confirmer la forme reconnue';

  @override
  String get csConfirm => 'Confirmer';

  @override
  String get csCancelShapeSemantics => 'Annuler la forme reconnue';

  @override
  String csTapToPlaceSymbol(String name) {
    return 'Toucher pour placer : $name';
  }

  @override
  String get csCancelSymbolInsertSemantics => 'Annuler l\'insertion du symbole';

  @override
  String get csTapToPlaceCopy => 'Toucher pour placer la copie';

  @override
  String get csCancelPasteSemantics => 'Annuler le collage';

  @override
  String get csNewPage => 'Nouvelle page';

  @override
  String get csImageCopied => 'Image copiée';

  @override
  String get csImageCut => 'Image coupée';

  @override
  String get csImageCommentTitle => 'Commentaire de l\'image';

  @override
  String get csAddCommentHint => 'Ajouter un commentaire...';

  @override
  String get csRemove => 'Retirer';

  @override
  String get csCut => 'Couper';

  @override
  String get csDuplicate => 'Dupliquer';

  @override
  String get csSelectionDuplicated => 'Sélection dupliquée';

  @override
  String get csChangeColor => 'Changer la couleur';

  @override
  String get csThickness => 'Épaisseur';

  @override
  String get csDelete => 'Supprimer';

  @override
  String get csFingerWrites => 'Écrire au doigt';

  @override
  String get csMore => 'Plus';

  @override
  String get csPresentationMode => 'Mode présentation';

  @override
  String get csPresentationModeSub =>
      'Plein écran sans outils, idéal pour montrer les pages';

  @override
  String get csLaserSub => 'Pointer sans laisser de trace';

  @override
  String get csDarkPage => 'Page sombre';

  @override
  String get csDarkPageSub =>
      'Affiche la page en sombre ; tes notes ne changent pas';

  @override
  String get csRecognizeHandwriting => 'Reconnaître l\'écriture';

  @override
  String get csRecognizeHandwritingSub =>
      'Convertit l\'encre en texte recherchable (sur l\'appareil)';

  @override
  String get csRecognizeInProgress => 'Reconnaissance en cours…';

  @override
  String get csRecognizeNothing => 'Aucun texte reconnu.';

  @override
  String csRecognizeDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lignes reconnues',
      one: '$count ligne reconnue',
    );
    return '$_temp0.';
  }

  @override
  String csRecognizeFailed(String error) {
    return 'Échec de la reconnaissance : $error';
  }

  @override
  String get csShareLink => 'Partager par lien';

  @override
  String get csShareLinkSub =>
      'Envoie un PDF sur votre Nextcloud et crée un lien public';

  @override
  String get csShareLinkInProgress => 'Création du lien…';

  @override
  String get csShareLinkTitle => 'Lien public';

  @override
  String get csShareLinkBody =>
      'Toute personne disposant de ce lien peut consulter le PDF. Révocable depuis votre Nextcloud.';

  @override
  String get csShareLinkCopied => 'Lien copié dans le presse-papiers.';

  @override
  String csShareLinkFailed(String error) {
    return 'Échec du partage : $error';
  }

  @override
  String get csCopyLink => 'Copier le lien';

  @override
  String get csShare => 'Partager';

  @override
  String get csRevokeLink => 'Révoquer le lien';

  @override
  String get csRevokeLinkDone => 'Lien révoqué.';

  @override
  String get csShareLinkUpdate => 'Mettre à jour le PDF partagé';

  @override
  String get csShareLinkUpdated => 'PDF mis à jour.';

  @override
  String get csChangeSelectionColor => 'Changer la couleur de la sélection';

  @override
  String get csSelectionThickness => 'Épaisseur de la sélection';

  @override
  String csWidthPx(String width) {
    return '$width px';
  }

  @override
  String get csFlipHorizontal => 'Retourner horizontalement';

  @override
  String get csFlipVertical => 'Retourner verticalement';

  @override
  String get csCopyAsImage => 'Copier comme image';

  @override
  String get csPasteInAnotherNotebook => 'Coller dans un autre carnet…';

  @override
  String get csKeyDelete => 'Suppr';

  @override
  String get csCreateSymbol => 'Créer un symbole';

  @override
  String get csSelect => 'Sélectionner';

  @override
  String get csImportFile => 'Importer un fichier…';

  @override
  String get csInsertText => 'Insérer du texte';

  @override
  String csInsertSymbolCount(int count) {
    return 'Insérer un symbole ($count)';
  }

  @override
  String get csClearPage => 'Vider la page';

  @override
  String get csExportPng => 'Exporter en PNG';

  @override
  String get csExportPdf => 'Exporter en PDF';

  @override
  String get csClearPageConfirmBody =>
      'Tous les éléments de cette page seront supprimés. Continuer ?';

  @override
  String get csClear => 'Vider';

  @override
  String get csCreateSymbolTitle => 'Créer un symbole réutilisable';

  @override
  String get csSymbolNameLabel => 'Nom du symbole';

  @override
  String get csLibraryLabel => 'Bibliothèque :';

  @override
  String get csNoLibraryNotice =>
      'Aucune bibliothèque existante. Une bibliothèque « Symboles » sera créée.';

  @override
  String get csCreate => 'Créer';

  @override
  String csSymbolCreated(String name) {
    return 'Symbole « $name » créé !';
  }

  @override
  String csSaveFileDialogTitle(String fileName) {
    return 'Enregistrer $fileName';
  }

  @override
  String get csExportCurrentPagePng => 'Page actuelle (PNG)';

  @override
  String get csExportCurrentChapter => 'Chapitre actuel';

  @override
  String get csExportEntireNotebook => 'Carnet entier';

  @override
  String csExportingPages(int count) {
    return 'Export de $count pages...';
  }

  @override
  String csChooseFolderForImages(int count) {
    return 'Choisir un dossier pour les $count images';
  }

  @override
  String csPngExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'PNG exporté ($_temp0)';
  }

  @override
  String csExportError(String error) {
    return 'Erreur d\'export : $error';
  }

  @override
  String get csExportCurrentPage => 'Page actuelle';

  @override
  String csGeneratingPdf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'Génération du PDF ($_temp0)...';
  }

  @override
  String csPdfExportError(String error) {
    return 'Erreur d\'export PDF : $error';
  }

  @override
  String csPdfExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'PDF exporté : $_temp0';
  }

  @override
  String get csChapterSeparatorEyebrow => 'CHAPITRE';

  @override
  String get csSelectionCopiedAsImage => 'Sélection copiée comme image';

  @override
  String csCopyImageError(String error) {
    return 'Erreur de copie de l\'image : $error';
  }

  @override
  String get csExport => 'Exporter';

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
  String get csExportChapterTitle => 'Exporter le chapitre';

  @override
  String get csExportNotebookTitle => 'Exporter le carnet entier';

  @override
  String get csChapterSeparatorQuestion =>
      'Insérer une page de séparation avant chaque chapitre ?';

  @override
  String get csYesWithSeparators => 'Oui, avec séparateurs';

  @override
  String get csNoPagesOnly => 'Non, seulement les pages';

  @override
  String csTotalPages(int count) {
    return 'Pages au total : $count';
  }

  @override
  String csFromPage(int page) {
    return 'De la page : $page';
  }

  @override
  String csToPage(int page) {
    return 'À la page : $page';
  }

  @override
  String csWillExportPages(int count, int start, int end) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages seront exportées ($start–$end)',
      one: '$count page sera exportée ($start–$end)',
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
  String get csGoToPage => 'Aller à la page';

  @override
  String get csDuplicatePage => 'Dupliquer la page';

  @override
  String get csNewPageAfter => 'Nouvelle page après';

  @override
  String get csDeletePageConfirmTitle => 'Supprimer la page ?';

  @override
  String csDeletePageConfirmBody(int number) {
    return 'La page $number et tout son contenu seront supprimés.';
  }

  @override
  String get csExportAsPdf => 'Exporter en PDF';

  @override
  String get csExportAsPng => 'Exporter en PNG';

  @override
  String get csExportAsLatex => 'Exporter en LaTeX';

  @override
  String get csExportLatexSubtitle =>
      'Formules, texte et circuits lus dans votre écriture. Vérifiez le résultat.';

  @override
  String csGeneratingLatex(int page, int total) {
    return 'Lecture de la page $page sur $total…';
  }

  @override
  String get csLatexExported => 'LaTeX exporté';

  @override
  String get csExportAsMarkdown => 'Exporter en Markdown';

  @override
  String get csExportMarkdownSubtitle =>
      'Une note pour Obsidian et d\'autres apps Markdown, lue dans votre écriture. Vérifiez le résultat.';

  @override
  String get csMarkdownExported => 'Markdown exporté';

  @override
  String get csExportAsNotebook => 'Exporter en .abelnote (natif)';

  @override
  String get csExportNotebookSubtitle =>
      'Format natif, qualité vectorielle complète (pour sauvegarde ou transfert)';

  @override
  String get csGeneratingNotebook => 'Génération du .abelnote…';

  @override
  String csNotebookExported(String size) {
    return '.abelnote exporté ($size Ko)';
  }

  @override
  String csNotebookExportError(String error) {
    return 'Erreur d\'export .abelnote : $error';
  }

  @override
  String get csImageOrPdf => 'Image ou PDF';

  @override
  String get csChangePaperType => 'Changer le type de papier';

  @override
  String get csPenToMonitor => 'Stylet → Écran';

  @override
  String get csPenToMonitorSubtitle => 'Limiter le stylet à un seul écran';

  @override
  String get csPaperType => 'Type de papier';

  @override
  String get csPaperBlank => 'Blanc';

  @override
  String get csPaperLinedNarrow => 'Lignes serrées';

  @override
  String get csPaperLinedWide => 'Lignes larges';

  @override
  String get csPaperGrid => 'Quadrillage';

  @override
  String get csPaperDotted => 'Pointillé';

  @override
  String get csPaperCornell => 'Cornell';

  @override
  String get csPaperIsometric => 'Isométrique';

  @override
  String get csPaperMusic => 'Portée musicale';

  @override
  String get csPaperApplyTo => 'Appliquer à';

  @override
  String get csPaperThisPage => 'Cette page';

  @override
  String get csPaperAllPages => 'Toutes les pages';

  @override
  String get csLineSpacing => 'Espacement';

  @override
  String csLineSpacingMm(String value) {
    return '$value mm';
  }

  @override
  String get csMapPenToMonitor => 'Associer le stylet à un écran';

  @override
  String csPenMappedTo(String monitor) {
    return 'Stylet associé à $monitor';
  }

  @override
  String get csAllMonitors => 'Tous les écrans';

  @override
  String get csAllMonitorsSubtitle =>
      'Réinitialiser (stylet sur tout le bureau)';

  @override
  String get csPenReset => 'Stylet réinitialisé';

  @override
  String get csShapeLine => 'Ligne';

  @override
  String get csShapeCircle => 'Cercle';

  @override
  String get csShapeRectangle => 'Rectangle';

  @override
  String get csShapeTriangle => 'Triangle';

  @override
  String get csShapeArrow => 'Flèche';

  @override
  String get csInvalidRangeError =>
      'Saisissez un intervalle valide (par ex. 1–10).';

  @override
  String get csImportPdfTitle => 'Importer un PDF';

  @override
  String csAllPagesWithCount(int count) {
    return 'Toutes les pages ($count)';
  }

  @override
  String get csAllPages => 'Toutes les pages';

  @override
  String get csCustomRange => 'Intervalle personnalisé';

  @override
  String get csFromLabel => 'De';

  @override
  String get csToLabel => 'À';

  @override
  String get csImport => 'Importer';

  @override
  String libErrorGeneric(String error) {
    return 'Erreur : $error';
  }

  @override
  String libErrorOpen(String error) {
    return 'Erreur à l\'ouverture : $error';
  }

  @override
  String get libImportCannotReadFile => 'Impossible de lire le fichier';

  @override
  String get libImportInProgress => 'Import en cours…';

  @override
  String get libServiceUnavailable => 'Service indisponible';

  @override
  String libImportedTitleSuffix(String title) {
    return '$title (importé)';
  }

  @override
  String libImportSuccess(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return 'Importé : « $title » ($_temp0)';
  }

  @override
  String get libImportCorruptedFile =>
      'Ce fichier n\'est pas un carnet AbelNotes valide. Il est peut-être incomplet ou endommagé.';

  @override
  String get libExport => 'Exporter';

  @override
  String get libImportOneNoteUnreadable =>
      'AbelNotes ne parvient pas à lire ce fichier OneNote. Il utilise peut-être un format pas encore pris en charge, ou il est endommagé.';

  @override
  String libErrorImport(String error) {
    return 'Erreur d\'import : $error';
  }

  @override
  String libErrorCreate(String error) {
    return 'Erreur de création : $error';
  }

  @override
  String get libSketchDefaultTitle => 'Croquis';

  @override
  String libErrorCreateSketch(String error) {
    return 'Erreur de création du croquis : $error';
  }

  @override
  String get libRemoveFromFavorites => 'Retirer des favoris';

  @override
  String get libAddToFavorites => 'Ajouter aux favoris';

  @override
  String get libRename => 'Renommer';

  @override
  String get libChangeCover => 'Changer la couverture';

  @override
  String get libCoverColor => 'Couleur';

  @override
  String get libCoverPattern => 'Motif';

  @override
  String get libCoverApply => 'Appliquer';

  @override
  String get libCoverStyleAuto => 'Automatique (selon le type de papier)';

  @override
  String get libCoverStylePlain => 'Uni';

  @override
  String get libCoverStylePinstripe => 'Fines rayures';

  @override
  String get libCoverStyleDiagonal => 'Rayures diagonales';

  @override
  String get libCoverStylePolka => 'Pois';

  @override
  String get libCoverStyleGingham => 'Vichy';

  @override
  String get libCoverStyleWaves => 'Vagues';

  @override
  String get libCoverStyleLabel => 'Étiquette';

  @override
  String get libCoverStyleTwoTone => 'Bicolore';

  @override
  String get libCoverStyleSheen => 'Reflet';

  @override
  String get libMoveToFolder => 'Déplacer vers un dossier';

  @override
  String get libNoFolder => 'Aucun dossier';

  @override
  String get libNewFolder => 'Nouveau dossier';

  @override
  String get libRenameFolder => 'Renommer le dossier';

  @override
  String get libFolderNameHint => 'Nom du dossier';

  @override
  String get libAllNotebooks => 'Tous';

  @override
  String get libDeleteFolder => 'Supprimer le dossier';

  @override
  String libDeleteFolderTitle(String name) {
    return 'Supprimer le dossier « $name » ?';
  }

  @override
  String get libDeleteFolderBody =>
      'Les carnets qu\'il contient ne sont pas supprimés. Ils restent dans la bibliothèque sans dossier.';

  @override
  String get libDelete => 'Supprimer';

  @override
  String get libDeleteNotebookTitle => 'Supprimer ce carnet ?';

  @override
  String get libDeleteNotebookBody =>
      'Il sera déplacé vers la corbeille. Vous pourrez le restaurer depuis Réglages > Stockage.';

  @override
  String get libCancel => 'Annuler';

  @override
  String get libRenameNotebookTitle => 'Renommer le carnet';

  @override
  String get libSave => 'Enregistrer';

  @override
  String get libSortTitle => 'Tri';

  @override
  String get libAppName => 'AbelNotes';

  @override
  String get libSearchHintShort => 'Rechercher…';

  @override
  String get libSearchHintNotebooks => 'Rechercher des carnets…';

  @override
  String get libSettingsTooltip => 'Réglages';

  @override
  String get libMoreTooltip => 'Plus';

  @override
  String get libViewAsList => 'Vue en liste';

  @override
  String get libViewAsGrid => 'Vue en grille';

  @override
  String libSortWithLabel(String sortLabel) {
    return 'Tri : $sortLabel';
  }

  @override
  String get libImportNotebookMenu => 'Importer…';

  @override
  String get libYourNotebooks => 'Vos carnets';

  @override
  String libItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments',
      one: '$count élément',
    );
    return '$_temp0';
  }

  @override
  String get libNewNotebook => 'Nouveau carnet';

  @override
  String get libSketches => 'Croquis';

  @override
  String get libInfiniteSpace => 'espace infini';

  @override
  String get libShowAll => 'Tout afficher';

  @override
  String get libShowLess => 'Afficher moins';

  @override
  String get libNewSketch => 'Nouveau croquis';

  @override
  String get libNew => 'Nouveau';

  @override
  String libPagesAbbrev(int count) {
    return '$count p.';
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
  String get libSyncingWithServer => 'Synchronisation avec le serveur…';

  @override
  String libDownloadingProgress(int done, int total) {
    return 'Téléchargement de $done/$total carnets…';
  }

  @override
  String get libLoadingNotebooks => 'Chargement des carnets…';

  @override
  String get libLoadingNotebooksFromServer =>
      'Chargement des carnets depuis le serveur…';

  @override
  String get libTimeNow => 'maintenant';

  @override
  String libTimeMinutesAgo(int count) {
    return 'il y a $count min';
  }

  @override
  String libTimeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count heures',
      one: 'il y a $count heure',
    );
    return '$_temp0';
  }

  @override
  String libTimeDaysAgo(int count) {
    return 'il y a $count j';
  }

  @override
  String libTimeWeeksAgo(int count) {
    return 'il y a $count sem.';
  }

  @override
  String libTimeMonthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count mois',
      one: 'il y a $count mois',
    );
    return '$_temp0';
  }

  @override
  String libTimeYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count ans',
      one: 'il y a $count an',
    );
    return '$_temp0';
  }

  @override
  String get libNotebookTitleLabel => 'Titre';

  @override
  String get libCoverLabel => 'Couverture';

  @override
  String get libPaperLabel => 'Papier';

  @override
  String get libPaperBlank => 'Blanc';

  @override
  String get libPaperLined => 'Ligné';

  @override
  String get libPaperGrid => 'Quadrillé';

  @override
  String get libPaperDotted => 'Pointillé';

  @override
  String get pageSizeLabel => 'Format de page';

  @override
  String get pageSizeLetter => 'Lettre US';

  @override
  String get pageSizeLegal => 'Légal US';

  @override
  String get pageSizeSquare => 'Carré';

  @override
  String get pageSizePortrait => 'Portrait';

  @override
  String get pageSizeLandscape => 'Paysage';

  @override
  String get pageSizeCustom => 'Personnalisé';

  @override
  String get pageSizeWidthMm => 'Largeur (mm)';

  @override
  String get pageSizeHeightMm => 'Hauteur (mm)';

  @override
  String get pageSizeRange => 'De 50 à 600 mm';

  @override
  String get pageSizeApply => 'Appliquer';

  @override
  String pageSizeCustomMm(String width, String height) {
    return '$width × $height mm';
  }

  @override
  String get libCreate => 'Créer';

  @override
  String get setSectionGeneral => 'Général';

  @override
  String get setSectionInput => 'Stylet et saisie';

  @override
  String get setSectionSync => 'Synchronisation';

  @override
  String get setSectionStorage => 'Stockage';

  @override
  String get setSectionShortcuts => 'Raccourcis';

  @override
  String get setSectionAdvanced => 'Avancé';

  @override
  String get setSectionAbout => 'À propos';

  @override
  String get setBackToLibrary => 'Bibliothèque';

  @override
  String get setSettingsTitle => 'Réglages';

  @override
  String get setThemeLabel => 'Thème';

  @override
  String get setThemeLight => 'Clair';

  @override
  String get setThemePaper => 'Papier';

  @override
  String get setThemeDark => 'Sombre';

  @override
  String get setEink => 'Écran e-ink';

  @override
  String get setEinkSub =>
      'Noir et blanc, sans animations, ombres ni flou. Auto l’active sur les tablettes e-ink.';

  @override
  String get setEinkAuto => 'Auto';

  @override
  String get setEinkOn => 'Oui';

  @override
  String get setEinkOff => 'Non';

  @override
  String get setLanguage => 'Langue';

  @override
  String get setLanguageSub => 'Langue de l\'interface';

  @override
  String get setLanguageItalian => 'Italiano';

  @override
  String get setFavoritesFirst => 'Favoris en premier';

  @override
  String get setFavoritesFirstSub =>
      'Afficher les carnets favoris en haut de la bibliothèque';

  @override
  String get setStylusOnly => 'Stylet uniquement';

  @override
  String get setStylusOnlySub =>
      'Ignore le toucher du doigt pendant l\'écriture. Le zoom et le déplacement à deux doigts continuent de fonctionner.';

  @override
  String get setStylusOnlyWaiting =>
      'S\'applique dès la première utilisation d\'un stylet sur cet appareil. D\'ici là, le doigt écrit.';

  @override
  String get setPressureThickness => 'Pression → épaisseur';

  @override
  String get setPressureThicknessSub =>
      'Modulation du trait selon la pression du stylet';

  @override
  String get setSpeedThickness => 'Vitesse → épaisseur';

  @override
  String get setSpeedThicknessSub => 'Écrire plus vite affine le trait';

  @override
  String get setStrokeContinuation => 'Continuité du trait';

  @override
  String get setStrokeContinuationSub =>
      'Compense de brèves interruptions du capteur (par ex. le point du i)';

  @override
  String get setPencilDoubleTap => 'Double-touche Pencil';

  @override
  String get setPencilDoubleTapSub =>
      'Touchez deux fois l\'Apple Pencil pour passer du stylo à la gomme';

  @override
  String get setFillShapes => 'Remplir les formes';

  @override
  String get setFillShapesSub =>
      'Les cercles, rectangles et triangles reconnus prennent une teinte légère de la couleur de l\'encre';

  @override
  String get setTapUndo => 'Toucher pour annuler';

  @override
  String get setTapUndoSub =>
      'Touchez avec deux doigts pour annuler, trois pour rétablir';

  @override
  String get setLaserInDock => 'Pointeur laser dans la barre';

  @override
  String get setLaserInDockSub => 'Afficher le laser à côté du surligneur';

  @override
  String get setPenButton => 'Bouton latéral du stylet';

  @override
  String get setPenButtonSub =>
      'Ce que fait le stylet quand vous maintenez son bouton (le seul du S Pen)';

  @override
  String get setPenButton2 => 'Second bouton latéral';

  @override
  String get setPenButton2Sub =>
      'Sur les stylets à deux boutons, celui le plus éloigné de la pointe';

  @override
  String get setPenButtonHand => 'Main';

  @override
  String get setPenButtonNone => 'Aucune';

  @override
  String get setPenDoubleTap => 'Double appui sur le stylet';

  @override
  String get setPenSwipeUp => 'Glisser vers le haut sur le stylet';

  @override
  String get setPenSwipeDown => 'Glisser vers le bas sur le stylet';

  @override
  String get setHonorSwipeMode => 'Changement de page HONOR';

  @override
  String get setHonorSwipeEnabled =>
      'Le changement de page système est activé.';

  @override
  String get setHonorSwipeDisabled =>
      'Le changement de page est désactivé. Activez-le dans les paramètres HONOR pour utiliser les gestes du stylet.';

  @override
  String get setHonorSwipeDisabledTitle =>
      'Les gestes de balayage du stylet sont désactivés';

  @override
  String get setHonorSwipeOpenAction => 'Ouvrir les paramètres HONOR';

  @override
  String get setHonorSwipeUnknown =>
      'Paramètre système indisponible. Vérifiez le changement de page dans les paramètres HONOR.';

  @override
  String get setHonorSwipeOpen => 'Paramètres HONOR';

  @override
  String get setHonorSwipeOpenFailed =>
      'Impossible d’ouvrir les paramètres HONOR. Ouvrez manuellement les paramètres du stylet.';

  @override
  String get setPenGestureEraser => 'Stylo / gomme';

  @override
  String get setPenGesturePrevious => 'Outil précédent';

  @override
  String get setPenGesturePanel => 'Panneau de l\'outil';

  @override
  String get setPenGestureThicker => 'Trait plus épais';

  @override
  String get setPenGestureThinner => 'Trait plus fin';

  @override
  String get setSyncConnectedDesc =>
      'Connecté à un serveur WebDAV. Les carnets se synchronisent sur tous vos appareils.';

  @override
  String get setSyncDriveDesc =>
      'Connecté à Google Drive. Les carnets se synchronisent sur tous vos appareils.';

  @override
  String get setSyncLocalOnlyDesc =>
      'Mode local uniquement : les carnets restent sur cet appareil. Connectez un serveur WebDAV pour y accéder depuis plusieurs appareils.';

  @override
  String get setSyncWebdav => 'Nextcloud / WebDAV';

  @override
  String setSyncAccountInfo(String host, String username) {
    return '$host · $username';
  }

  @override
  String get setSyncNoServer => 'Aucun serveur connecté';

  @override
  String get setDisconnect => 'Déconnecter';

  @override
  String get setConnect => 'Connecter';

  @override
  String get setDisconnectTitle => 'Déconnecter le serveur ?';

  @override
  String get setDisconnectBody =>
      'Les carnets déjà téléchargés restent sur cet appareil. La synchronisation s\'arrête jusqu\'à la reconnexion.';

  @override
  String get setCheckCert => 'Vérifier le certificat du serveur';

  @override
  String get setCertCheckFailed =>
      'Impossible de vérifier le certificat du serveur.';

  @override
  String get setCertUnchanged =>
      'Le certificat n\'a pas changé depuis la dernière connexion.';

  @override
  String get setCertChangedTitle => 'Nouveau certificat détecté';

  @override
  String setCertChangedBody(String oldFingerprint, String newFingerprint) {
    return 'Le serveur présente une empreinte différente de celle enregistrée. Si vous avez renouvelé le certificat vous-même, confirmez pour continuer à synchroniser. Sinon, ANNULEZ et vérifiez votre réseau avant de réessayer.\n\nEmpreinte enregistrée : $oldFingerprint\nEmpreinte actuelle : $newFingerprint';
  }

  @override
  String get setCertConfirmNew => 'Confirmer le nouveau certificat';

  @override
  String get setCancel => 'Annuler';

  @override
  String get setShortcutPen => 'Stylo';

  @override
  String get setShortcutUndo => 'Annuler';

  @override
  String get setShortcutBrush => 'Pinceau';

  @override
  String get setShortcutRedo => 'Rétablir';

  @override
  String get setShortcutEraser => 'Gomme';

  @override
  String get setShortcutSelectAll => 'Tout sélectionner';

  @override
  String get setShortcutLasso => 'Lasso';

  @override
  String get setShortcutCopy => 'Copier';

  @override
  String get setShortcutHand => 'Main';

  @override
  String get setShortcutCut => 'Couper';

  @override
  String get setShortcutText => 'Texte';

  @override
  String get setShortcutPaste => 'Coller';

  @override
  String get setShortcutShape => 'Forme';

  @override
  String get setShortcutDuplicate => 'Dupliquer';

  @override
  String get setShortcutChangePage => 'Changer de page';

  @override
  String get setShortcutSave => 'Enregistrer';

  @override
  String get setShortcutFit => 'Ajuster';

  @override
  String get setShortcutCheatSheet => 'Aide-mémoire';

  @override
  String get setKeyboardShortcutsTitle => 'Raccourcis clavier';

  @override
  String get setClearCache => 'Vider le cache';

  @override
  String get setClearCacheSub =>
      'Supprime les fichiers temporaires. Les carnets ne sont pas touchés.';

  @override
  String get setClear => 'Vider';

  @override
  String get setTrash => 'Corbeille';

  @override
  String get setTrashSub => 'Carnets supprimés, restaurables';

  @override
  String get setOpenTrash => 'Ouvrir la corbeille';

  @override
  String get setClearCacheDone => 'Cache vidé.';

  @override
  String get setExportLibrary => 'Exporter la bibliothèque';

  @override
  String get setExportLibrarySub =>
      'Enregistre tous les carnets dans une seule archive zip.';

  @override
  String get setExport => 'Exporter';

  @override
  String get setExportLibraryEmpty => 'Aucun carnet à exporter.';

  @override
  String setExportLibraryDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carnets exportés',
      one: '$count carnet exporté',
    );
    return '$_temp0.';
  }

  @override
  String setExportLibraryFailed(String error) {
    return 'Échec de l\'export : $error';
  }

  @override
  String setExportLibraryProgress(int done, int total) {
    return 'Export $done sur $total…';
  }

  @override
  String get setExportLibraryCancelled => 'Export annulé.';

  @override
  String setTrashPurgeTitle(String title) {
    return 'Supprimer définitivement « $title » ?';
  }

  @override
  String get setTrashPurgeBody => 'Vous ne pourrez plus le récupérer.';

  @override
  String get setTrashPurge => 'Supprimer définitivement';

  @override
  String get setTrashEmptyTitle => 'Vider la corbeille ?';

  @override
  String get setTrashEmptyBody =>
      'Tous les carnets de la corbeille seront définitivement supprimés.';

  @override
  String get setTrashEmpty => 'Vider la corbeille';

  @override
  String get setTrashEmptyState => 'La corbeille est vide.';

  @override
  String get setTrashRestore => 'Restaurer';

  @override
  String get setAdvancedIntro =>
      'Outils de récupération pour les rares cas où un carnet reste bloqué en synchronisation. Ne les utilisez que si la synchronisation échoue encore après une « Forcer la synchro » normale depuis la bibliothèque.';

  @override
  String get setForceReloadTitle =>
      'Forcer le rechargement du carnet depuis le serveur';

  @override
  String get setForceReloadDesc =>
      'Retélécharge tout le contenu du carnet depuis le dossier delta du serveur et écrase la copie locale. Utile si le nombre de pages semble faux ou si le carnet ne s\'ouvre pas. Aucune donnée n\'est perdue côté serveur.';

  @override
  String setErrorGeneric(String error) {
    return 'Erreur : $error';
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
  String get setReload => 'Recharger';

  @override
  String get setCloseNotebookFirst =>
      'Fermez le carnet avant de le recharger depuis le serveur.';

  @override
  String setReloadConfirmTitle(String title) {
    return 'Recharger « $title » ?';
  }

  @override
  String get setReloadConfirmBody =>
      'Retélécharge les métadonnées, le document, les pages et les médias depuis le dossier delta du serveur. La copie locale est remplacée.\n\nLes modifications locales pas encore synchronisées seront perdues. Continuer ?';

  @override
  String setReloadInProgress(String title) {
    return 'Rechargement de « $title »…';
  }

  @override
  String get setNotConnectedWebdav => 'Non connecté à un serveur WebDAV.';

  @override
  String setReloadDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return '« $title » rechargé : $_temp0.';
  }

  @override
  String setReloadFailed(String error) {
    return 'Échec du rechargement : $error';
  }

  @override
  String get setAboutTagline =>
      'Une application d\'écriture manuscrite local-first.';

  @override
  String get setAboutOffline =>
      'Fonctionne hors ligne ; la synchronisation avec Nextcloud, Google Drive ou WebDAV est facultative.';

  @override
  String setAboutVersion(String version, String commit) {
    return 'Version $version · build $commit';
  }

  @override
  String get setReportProblem => 'Signaler un problème';

  @override
  String get setReportProblemSub =>
      'Copie le journal d\'erreurs dans le presse-papiers pour le joindre à votre signalement.';

  @override
  String get setCopyLog => 'Copier le journal';

  @override
  String get setReportProblemEmpty => 'Aucune erreur enregistrée.';

  @override
  String get setCopyLogDone => 'Journal copié dans le presse-papiers.';

  @override
  String get setDetailedLog => 'Journal détaillé';

  @override
  String get setDetailedLogSub =>
      'Enregistre aussi les détails de la synchronisation et du stylet, pour qu\'un journal copié explique mieux un problème. Laisse-le désactivé si tu n\'en as pas besoin.';

  @override
  String get setContribute => 'Aidez à améliorer la reconnaissance';

  @override
  String get setContributeSub =>
      'Écrivez quelques formules et symboles de circuit sur contribute.abelnotes.app. L\'application n\'envoie jamais vos notes : les échantillons partent uniquement de cette page, quand vous choisissez de les envoyer.';

  @override
  String get setContributeOpen => 'Ouvrir la page';

  @override
  String get onbManagedServerTitle => 'Serveur géré AbelNotes';

  @override
  String get driveSignInFailed =>
      'La connexion à Google n\'a pas abouti. Rien n\'a été modifié.';

  @override
  String get driveSignInCancelled => 'Connexion annulée.';

  @override
  String get driveNotConfigured =>
      'Cette version ne contient pas d\'identifiants Google, la synchronisation Drive est donc indisponible.';

  @override
  String get driveNoKeyring =>
      'Ce système n\'a pas de stockage sécurisé, le compte Google ne peut donc pas être conservé en sécurité. La synchronisation Drive est indisponible ici.';

  @override
  String get driveConnectedTitle => 'Google Drive connecté';

  @override
  String get setSyncDriveTitle => 'Google Drive';

  @override
  String get setSyncDriveConnected =>
      'Les carnets se synchronisent via votre Google Drive.';

  @override
  String get setSyncDriveNotConnected => 'Non connecté.';

  @override
  String get setSyncDriveDesktopOnly =>
      'Disponible sur ordinateur pour l\'instant.';

  @override
  String get setDriveDisconnectTitle => 'Déconnecter Google Drive ?';

  @override
  String get setDriveDisconnectBody =>
      'Les carnets déjà présents dans votre Drive y restent. L\'application cesse simplement de les synchroniser. Les carnets sur cet appareil ne sont pas touchés.';

  @override
  String get setDriveDisconnectConfirm => 'Déconnecter';

  @override
  String get setSyncOneBackendNote =>
      'Les carnets se synchronisent à un seul endroit à la fois : votre propre serveur ou votre Google Drive.';

  @override
  String get setSyncSwitchTitle =>
      'Basculer la synchronisation vers Google Drive ?';

  @override
  String get setSyncSwitchBody =>
      'Vos carnets restent sur cet appareil et sont envoyés vers votre Google Drive. Les copies déjà présentes sur votre serveur restent où elles sont, mais ne reçoivent plus de mises à jour à partir de ce moment. Rien n\'est supprimé.';

  @override
  String get setSyncSwitchConfirm => 'Basculer vers Drive';

  @override
  String get setSyncInactiveNote =>
      'Configuré, mais inutilisé : la synchronisation se fait vers l\'autre destination.';

  @override
  String libPendingNewDrive(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carnets ne sont pas encore sur Google Drive : $names',
      one: '« $names » n\'est pas encore sur Google Drive',
    );
    return '$_temp0';
  }

  @override
  String libPendingNewServer(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carnets ne sont pas encore sur votre serveur : $names',
      one: '« $names » n\'est pas encore sur votre serveur',
    );
    return '$_temp0';
  }

  @override
  String libPendingChanges(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Modifications de $count carnets pas encore envoyées : $names',
      one: 'Modifications de « $names » pas encore envoyées',
    );
    return '$_temp0';
  }

  @override
  String get libPendingUploadsHint =>
      'En attendant, ils restent sur cet appareil. Laissez l\'application ouverte un instant.';

  @override
  String get libDeleteRemotePending =>
      'Supprimé ici. Échec du retrait du cloud : nouvel essai automatique.';

  @override
  String libPendingRemoteDeletes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carnets supprimés ici, encore à retirer du cloud',
      one: '$count carnet supprimé ici, encore à retirer du cloud',
    );
    return '$_temp0';
  }

  @override
  String get libPendingRemoteDeletesHint =>
      'En attendant, vos autres appareils peuvent encore le voir. Nouvel essai dès que la connexion revient.';

  @override
  String get libServerUnreachable => 'Serveur injoignable';

  @override
  String get libServerUnreachableHint =>
      'Les modifications restent sur cet appareil et sont envoyées dès le retour de la connexion.';

  @override
  String get libStorageFullDrive => 'Votre Google Drive est plein';

  @override
  String get libStorageFullServer => 'Votre serveur n\'a plus d\'espace';

  @override
  String get libStorageFullBody =>
      'Les carnets restent en sécurité sur cet appareil, mais ne peuvent pas être envoyés tant que vous ne libérez pas d\'espace. Google Drive partage son espace avec Gmail et Photos.';

  @override
  String get libStorageFullBodyServer =>
      'Les carnets restent en sécurité sur cet appareil, mais ne peuvent pas être envoyés tant que de l\'espace n\'est pas libéré sur le serveur.';

  @override
  String get libKeepOnDevice => 'Garder uniquement sur cet appareil';

  @override
  String get libResumeSync => 'Synchroniser à nouveau ce carnet';

  @override
  String get libKeepOnDeviceTitle =>
      'Garder ce carnet uniquement sur cet appareil ?';

  @override
  String get libKeepOnDeviceBody =>
      'Il cesse d\'être envoyé et les autres appareils ne le recevront plus. Il reste pleinement utilisable ici.';

  @override
  String get libKeepOnDeviceRemoveCopy =>
      'Supprimer aussi la copie déjà envoyée';

  @override
  String get libKeepOnDeviceConfirm => 'Garder ici uniquement';

  @override
  String get libLocalOnlyDone => 'Gardé uniquement sur cet appareil.';

  @override
  String get syncLocalOnlyTooltip => 'Gardé uniquement sur cet appareil';

  @override
  String get libFreeSpace => 'Libérer de l\'espace sur cet appareil';

  @override
  String get libKeepOnThisDevice => 'Télécharger sur cet appareil';

  @override
  String get libFreeSpaceTitle => 'Retirer ce carnet de cet appareil ?';

  @override
  String get libFreeSpaceBody =>
      'Le carnet reste sur le serveur distant et sur vos autres appareils. Ici, il devient une carte à toucher pour le retélécharger. D\'ici là, il ne s\'ouvre pas hors ligne et la recherche n\'explore pas son contenu.';

  @override
  String get libFreeSpaceConfirm => 'Libérer de l\'espace';

  @override
  String libFreeSpaceDone(String size) {
    return 'Retiré de cet appareil. $size libérés.';
  }

  @override
  String get libFreeSpaceNotSynced =>
      'Ce carnet contient des modifications que le serveur distant n\'a pas encore. Ce sera possible une fois qu\'elles auront été envoyées.';

  @override
  String get libFreeSpaceOpenNotebook => 'Fermez d\'abord le carnet.';

  @override
  String get libKeepOnThisDeviceDone =>
      'Il sera de nouveau téléchargé sur cet appareil.';

  @override
  String get syncNotOnDeviceTooltip =>
      'Sur le serveur distant, pas sur cet appareil';

  @override
  String get onbDriveShort => 'Google Drive';

  @override
  String get onbDriveUnavailable => 'Indisponible dans cette version';

  @override
  String get onbLicenseNote =>
      'Logiciel libre et open source (AGPL-3.0). « AbelNotes » est une marque du projet.';

  @override
  String logConnectionError(String error) {
    return 'Erreur de connexion : $error';
  }

  @override
  String get logCertificateChanged =>
      'Le certificat du serveur a changé depuis la dernière connexion. Si cela vient de vous (par ex. renouvellement du certificat), allez dans Réglages > Synchronisation pour confirmer la nouvelle empreinte.';

  @override
  String get logCertConfirmTitle => 'Vérifier l\'identité du serveur';

  @override
  String get logCertConfirmBody =>
      'Première connexion à ce serveur. Comparez cette empreinte avec celle de votre serveur (par ex. en ligne de commande) avant de continuer :';

  @override
  String get logCertConfirmTrust => 'Je fais confiance, continuer';

  @override
  String get logBackTooltip => 'Retour';

  @override
  String get logTitle => 'Connecter votre Nextcloud';

  @override
  String get logSubtitle =>
      'N\'importe quel serveur WebDAV / Nextcloud (VPS, auto-hébergé, LAN). Aucun cloud tiers.';

  @override
  String get logServerUrlLabel => 'URL du serveur';

  @override
  String get logServerUrlHint => 'https://cloud.example.com';

  @override
  String get logServerUrlRequired => 'Saisissez l\'URL du serveur';

  @override
  String get logServerUrlInvalid => 'Doit commencer par http:// ou https://';

  @override
  String get logUsernameLabel => 'Nom d\'utilisateur';

  @override
  String get logUsernameRequired => 'Nom d\'utilisateur requis';

  @override
  String get logPasswordLabel => 'Mot de passe / mot de passe d\'application';

  @override
  String get logPasswordRequired => 'Mot de passe requis';

  @override
  String get logAppPasswordHint =>
      'Recommandé : un mot de passe d\'application généré depuis les réglages de Nextcloud.';

  @override
  String get logServerTypeNextcloud => 'Nextcloud / ownCloud';

  @override
  String get logServerTypeWebdav => 'Autre WebDAV';

  @override
  String get logServerUrlHintWebdav => 'https://dav.example.com/dossier';

  @override
  String get logWebdavExperimental =>
      'Les serveurs WebDAV génériques (Synology, Seafile, rclone…) sont expérimentaux : seul Nextcloud est testé en profondeur. Conservez des sauvegardes de vos carnets.';

  @override
  String get logWebdavUrlHint =>
      'URL WebDAV complète, chemin inclus (par ex. Synology https://nas:5006/home, Seafile https://serveur/seafdav). Le partage par lien n\'est pas disponible en WebDAV générique.';

  @override
  String get logConnectButton => 'Connecter';

  @override
  String get chromeBackToLibraryTooltip => 'Retour à la bibliothèque';

  @override
  String get chromeLibrary => 'Bibliothèque';

  @override
  String get chromeUnsaved => 'Non enregistré';

  @override
  String get chromeMouseDrawsTooltip =>
      'La souris dessine. Touchez pour l\'utiliser pour la sélection';

  @override
  String get chromeMouseSelectsTooltip =>
      'La souris sélectionne. Touchez pour dessiner à la souris';

  @override
  String get chromeUndo => 'Annuler';

  @override
  String get chromeRedo => 'Rétablir';

  @override
  String get chromeAllPages => 'Toutes les pages';

  @override
  String get chromePrevPage => 'Page précédente';

  @override
  String get chromeNextPage => 'Page suivante';

  @override
  String get chromePinPages => 'Épingler à côté de la page';

  @override
  String get chromeUnpinPages => 'Détacher les pages';

  @override
  String chromePageIndicator(String current, int total) {
    return '$current / $total';
  }

  @override
  String get chromePageShort => 'Page';

  @override
  String get chromeAddPage => 'Ajouter une page';

  @override
  String get chromeSymbols => 'Symboles';

  @override
  String get chromeExport => 'Exporter';

  @override
  String get chromeMore => 'Plus';

  @override
  String get chromeInsert => 'Insérer';

  @override
  String get chromeToolPen => 'Stylo · P';

  @override
  String get chromeToolHighlighter => 'Surligneur';

  @override
  String get chromeToolEraser => 'Gomme · E';

  @override
  String get chromeToolLasso => 'Lasso · L';

  @override
  String get chromeToolText => 'Texte · T';

  @override
  String get chromeToolLaser => 'Laser';

  @override
  String get chromeToolPan => 'Main · H';

  @override
  String get chromeDragToMoveBar =>
      'Faites glisser pour déplacer la barre d\'outils';

  @override
  String get chromeHoldForOptions =>
      'Appui long ou clic droit pour les options';

  @override
  String chromeQuickPen(int n) {
    return 'Stylo rapide $n';
  }

  @override
  String get chromeAutoShape => 'Forme auto';

  @override
  String get chromeLabelPen => 'Stylo';

  @override
  String get chromeLabelBallpoint => 'Stylo à bille';

  @override
  String get chromeLabelBrush => 'Pinceau';

  @override
  String get chromeLabelCalligraphy => 'Calligraphie';

  @override
  String get chromeLabelEraser => 'Gomme';

  @override
  String get chromeLabelLasso => 'Lasso';

  @override
  String get chromeLabelText => 'Texte';

  @override
  String get chromeLabelShape => 'Forme';

  @override
  String get chromeLabelImage => 'Image';

  @override
  String get chromeLabelPan => 'Main';

  @override
  String get chromeColorSection => 'Couleur';

  @override
  String get chromeColorEditHint =>
      'Appui long sur une couleur pour la modifier';

  @override
  String get chromeRecentColors => 'Récents';

  @override
  String get chromeThicknessSection => 'Épaisseur';

  @override
  String chromeThicknessPx(String value) {
    return '$value px';
  }

  @override
  String get chromePreview => 'Aperçu';

  @override
  String get chromeModeSection => 'Mode';

  @override
  String get chromeEraserPerArea => 'Par zone';

  @override
  String get chromeEraserPerStroke => 'Par trait';

  @override
  String get chromeSizeSection => 'Taille';

  @override
  String get chromePresetOverwrite => 'Remplacer par l\'actuel';

  @override
  String get chromePresetReset => 'Rétablir par défaut';

  @override
  String get chromeNoPages => 'Aucune page';

  @override
  String chromePrevPageTooltip(int number) {
    return 'Page précédente $number. Touchez pour revenir';
  }

  @override
  String chromePageOfChapterTooltip(int number, int globalNumber) {
    return 'Page $number du chapitre · page $globalNumber du carnet';
  }

  @override
  String chromePageTooltip(int number) {
    return 'Page $number';
  }

  @override
  String get chromeHexLabel => 'Hexadécimal';

  @override
  String get chromeCancel => 'Annuler';

  @override
  String get chromeApply => 'Appliquer';

  @override
  String get pmCreateChapterFirst => 'Créez d\'abord au moins un chapitre.';

  @override
  String pmDeletePagesConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Supprimer $count pages ?',
      one: 'Supprimer 1 page ?',
    );
    return '$_temp0';
  }

  @override
  String get pmActionCannotBeUndone => 'Cette action est irréversible.';

  @override
  String get pmCancel => 'Annuler';

  @override
  String get pmDelete => 'Supprimer';

  @override
  String pmSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sélectionnées',
      one: '1 sélectionnée',
    );
    return '$_temp0';
  }

  @override
  String get pmGoToPageTooltip => 'Aller à la page…';

  @override
  String get pmAddPage => 'Ajouter une page';

  @override
  String get pmClose => 'Fermer';

  @override
  String get pmNewChapter => 'Nouveau chapitre';

  @override
  String get pmChapterNameHint => 'Nom du chapitre';

  @override
  String pmPageDeleted(int number) {
    return 'Page $number supprimée';
  }

  @override
  String get pmUndo => 'Annuler';

  @override
  String get pmAssignChapter => 'Attribuer un chapitre';

  @override
  String get pmRename => 'Renommer';

  @override
  String get pmRenameChapter => 'Renommer le chapitre';

  @override
  String get pmDeleteChapter => 'Supprimer le chapitre';

  @override
  String pmDeleteChapterConfirm(String title) {
    return 'Supprimer « $title » ? Les pages qu\'il contient resteront, mais sans chapitre.';
  }

  @override
  String get pmGoToPage => 'Aller à la page';

  @override
  String pmPageRangeHint(int max) {
    return '1–$max';
  }

  @override
  String get pmGo => 'Aller';

  @override
  String get pmOk => 'OK';

  @override
  String get pmInsertBefore => 'Insérer avant';

  @override
  String get pmInsertAfter => 'Insérer après';

  @override
  String get pmDuplicate => 'Dupliquer';

  @override
  String get pmMoveTo => 'Déplacer à la page…';

  @override
  String get pmMove => 'Déplacer';

  @override
  String get pmMoveToPage => 'Déplacer à la page';

  @override
  String get pmChapterEllipsis => 'Chapitre…';

  @override
  String get pmCorruptAssetTooltip =>
      'Média corrompu sur le serveur (tronqué). Réimportez le PDF d\'origine pour le récupérer';

  @override
  String get pmLoadingImageTooltip =>
      'Chargement de l\'image depuis le serveur…';

  @override
  String get tedInsertTextTitle => 'Insérer du texte';

  @override
  String get tedEditTextTitle => 'Modifier le texte';

  @override
  String get tedBoldTooltip => 'Gras (Ctrl+B)';

  @override
  String get tedItalicTooltip => 'Italique (Ctrl+I)';

  @override
  String get tedUnderlineTooltip => 'Souligné (Ctrl+U)';

  @override
  String get tedStrikethroughTooltip => 'Barré';

  @override
  String get tedAlignLeft => 'Gauche';

  @override
  String get tedAlignCenter => 'Centré';

  @override
  String get tedAlignRight => 'Droite';

  @override
  String get tedWriteHereHint => 'Écrivez ici…';

  @override
  String get tedCancel => 'Annuler';

  @override
  String get tedInsert => 'Insérer';

  @override
  String get cropTitle => 'Rogner l\'image';

  @override
  String get cropCancel => 'Annuler';

  @override
  String get cropConfirm => 'Rogner';

  @override
  String get imgFontSmaller => 'Texte plus petit';

  @override
  String get imgFontLarger => 'Texte plus grand';

  @override
  String get imgCrop => 'Rogner';

  @override
  String get imgCopy => 'Copier';

  @override
  String get imgUnlock => 'Déverrouiller';

  @override
  String get imgLock => 'Verrouiller';

  @override
  String get imgDelete => 'Supprimer';

  @override
  String get imgDeselect => 'Désélectionner';

  @override
  String get imgMoreActions => 'Autres actions';

  @override
  String get imgBringToFront => 'Mettre au premier plan';

  @override
  String get imgSendToBack => 'Mettre à l\'arrière-plan';

  @override
  String get imgComment => 'Commentaire';

  @override
  String get imgFlipHChecked => 'Retourner H ✓';

  @override
  String get imgFlipH => 'Retourner H';

  @override
  String get imgCut => 'Couper';

  @override
  String get syncOkTooltip => 'Synchronisé';

  @override
  String get syncPendingTooltip => 'Synchronisation…';

  @override
  String get syncOfflineTooltip => 'Hors ligne';

  @override
  String get syncConflictTooltip => 'Conflit';

  @override
  String get confDecideLater => 'Décider plus tard';

  @override
  String confTitlePageDeletedElsewhere(int pageNumber) {
    return 'Page $pageNumber supprimée ailleurs';
  }

  @override
  String confTitleConflictPage(int pageNumber) {
    return 'Conflit : page $pageNumber';
  }

  @override
  String get confDeletionExplainer =>
      'Vous avez modifié cette page, mais un autre appareil l\'a supprimée. Voulez-vous la conserver ou la supprimer ?';

  @override
  String get confKeepPage => 'Conserver la page';

  @override
  String get confLocalYours => 'Local (le vôtre)';

  @override
  String get confRemoteOtherDevice => 'Distant (autre appareil)';

  @override
  String get confKeepAllLocal => 'Tout garder en local';

  @override
  String get confAcceptAllRemote => 'Accepter tout le distant';

  @override
  String confProgressIndicator(int current, int total, num decided) {
    String _temp0 = intl.Intl.pluralLogic(
      decided,
      locale: localeName,
      other: '$decided décidées',
      one: '$decided décidée',
    );
    return '$current / $total  ($_temp0)';
  }

  @override
  String get confApplyChoices => 'Appliquer les choix';

  @override
  String confDecidedProgress(int decided, num total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'décidées',
      one: 'décidée',
    );
    return '$decided/$total $_temp0';
  }

  @override
  String get confJumpToConflict => 'Aller au conflit';

  @override
  String confJumpDecidedCount(int decided, int total) {
    return '$decided/$total décidées';
  }

  @override
  String confJumpItemPage(int pageNumber) {
    return 'P. $pageNumber';
  }

  @override
  String confJumpItemPageWithChapter(int pageNumber, String chapterName) {
    return 'P. $pageNumber · $chapterName';
  }

  @override
  String get confDismissDialogTitle => 'Annuler ?';

  @override
  String get confDismissDialogBody =>
      'Les choix non appliqués seront perdus. La version locale sera conservée.';

  @override
  String get confContinue => 'Continuer';

  @override
  String get confCancel => 'Annuler';

  @override
  String get confModifiedJustNow => 'À l\'instant';

  @override
  String confModifiedMinutesAgo(int minutes) {
    return 'il y a $minutes min';
  }

  @override
  String confModifiedHoursAgo(num hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'il y a $hours heures',
      one: 'il y a $hours heure',
    );
    return '$_temp0';
  }

  @override
  String get confDeletePage => 'Supprimer la page';

  @override
  String get confAsOnOtherDevice => 'Comme sur l\'autre appareil';

  @override
  String get symNewLibraryTitle => 'Nouvelle bibliothèque';

  @override
  String get symNewLibraryHint => 'Saisissez le nom de la bibliothèque';

  @override
  String get symRenameLibraryTitle => 'Renommer la bibliothèque';

  @override
  String get symNewNameHint => 'Nouveau nom';

  @override
  String get symDeleteLibraryTitle => 'Supprimer la bibliothèque';

  @override
  String symDeleteLibraryConfirm(String name) {
    return 'Supprimer « $name » et tous ses symboles ?';
  }

  @override
  String get symCancel => 'Annuler';

  @override
  String get symDelete => 'Supprimer';

  @override
  String get symRenameSymbolTitle => 'Renommer le symbole';

  @override
  String get symPanelTitle => 'Bibliothèques de symboles';

  @override
  String get symNoLibraries => 'Aucune bibliothèque';

  @override
  String get symNew => 'Nouvelle';

  @override
  String get symSelectLibrary => 'Sélectionnez une bibliothèque';

  @override
  String get symNoSymbolsHint =>
      'Aucun symbole\nSélectionnez des éléments avec le lasso et appuyez sur ✚';

  @override
  String get symLassoSaveHint =>
      'Sélectionnez des éléments avec le lasso → ✚ pour les enregistrer dans la bibliothèque active';

  @override
  String get symRename => 'Renommer';

  @override
  String get symInsert => 'Insérer';

  @override
  String get symOk => 'OK';

  @override
  String get rcbBannerTitle => 'Modifications depuis un autre appareil';

  @override
  String get rcbSeeDetails => 'Voir les détails';

  @override
  String get rcbDismiss => 'Ignorer';

  @override
  String get rcbIncomingChanges => 'Modifications entrantes';

  @override
  String get rcbTapPageHint =>
      'Touchez une page pour l\'appliquer et vous y rendre';

  @override
  String rcbNewImagesCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouvelles images',
      one: '1 nouvelle image',
    );
    return '$_temp0';
  }

  @override
  String get rcbKeepMine => 'Garder les miennes';

  @override
  String get rcbApplyAll => 'Tout appliquer';

  @override
  String get rcbBadgeNew => 'NOUVELLE';

  @override
  String get rcbBadgeModified => 'MODIFIÉE';

  @override
  String rcbPageTitle(int pageNumber) {
    return 'Page $pageNumber';
  }

  @override
  String get rcbContentUpdated => 'Contenu mis à jour';

  @override
  String rcbSummaryModifiedPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages modifiées',
      one: '$count page modifiée',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryNewPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouvelles',
      one: '$count nouvelle',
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
  String get rcbChangesDetected => 'Modifications détectées';

  @override
  String get nbUntitled => 'Sans titre';

  @override
  String get nbDefaultChapterTitle => 'Chapitre 1';

  @override
  String get nbOpeningNotebook => 'Ouverture du carnet…';

  @override
  String get nbDownloadingNotebook => 'Téléchargement du carnet…';

  @override
  String get nbNotOnDeviceYet => 'Il n\'est pas encore sur cet appareil.';

  @override
  String get nbNoLocalCopyOffline =>
      'Aucune copie locale de ce carnet, et vous n\'êtes connecté à aucun serveur pour le télécharger.';

  @override
  String get nbServerDown =>
      'Le serveur ne répond pas : ce carnet ne peut pas être téléchargé pour l\'instant. Réessayez quand il sera de retour.';

  @override
  String nbHalfUploaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages de ce carnet ne sont pas encore envoyées',
      one: 'Une page de ce carnet n’est pas encore envoyée',
    );
    return '$_temp0. Ouvrez-le sur l’appareil où vous l’avez écrit et laissez-le finir.';
  }

  @override
  String nbOpenFailed(String error) {
    return 'Impossible d\'ouvrir : $error';
  }

  @override
  String get nbSortModifiedDesc => 'Modifiés (plus récents d\'abord)';

  @override
  String get nbSortModifiedAsc => 'Modifiés (plus anciens d\'abord)';

  @override
  String get nbSortTitleAsc => 'Titre A→Z';

  @override
  String get nbSortTitleDesc => 'Titre Z→A';

  @override
  String get nbSortCreatedDesc => 'Créés (plus récents d\'abord)';

  @override
  String get nbSortCreatedAsc => 'Créés (plus anciens d\'abord)';

  @override
  String get nbSortColorGroup => 'Couleur de couverture';

  @override
  String cvFormatTooNew(int fileVersion, int supportedVersion) {
    return 'Ce carnet utilise un format plus récent (v$fileVersion, pris en charge : v$supportedVersion). Mettez AbelNotes à jour pour l\'ouvrir.';
  }

  @override
  String get setLanguageSystem => 'Système';

  @override
  String get setLanguageEnglish => 'English';

  @override
  String get setLanguageSpanish => 'Español';

  @override
  String get onbAppName => 'AbelNotes';

  @override
  String get setAboutAppName => 'AbelNotes';

  @override
  String get chromeLabelHighlighter => 'Surligneur';

  @override
  String get chromeLabelLaser => 'Laser';

  @override
  String get importSourceTitle => 'Importer dans la bibliothèque';

  @override
  String get importSourceNotebook => 'Carnet .abelnote';

  @override
  String get importSourceObsidian => 'Coffre Obsidian';

  @override
  String get importSourceObsidianHint => 'Dossier de fichiers Markdown';

  @override
  String get importSourceNotion => 'Export Notion';

  @override
  String get importSourceNotionHint => 'Fichier .zip (Markdown et CSV)';

  @override
  String get importPhaseScanning => 'Analyse de la source…';

  @override
  String importPhaseParsing(int current, int total) {
    return 'Lecture du fichier $current sur $total';
  }

  @override
  String importPhasePaginating(int current, int total) {
    return 'Mise en page du chapitre $current sur $total';
  }

  @override
  String get importPhasePackaging => 'Création du carnet…';

  @override
  String get importCancel => 'Annuler';

  @override
  String get importCancelled => 'Import annulé';

  @override
  String importReportTitle(int count) {
    return '$count avertissements pendant l\'import';
  }

  @override
  String get importReportCopy => 'Copier';

  @override
  String get importReportClose => 'Fermer';

  @override
  String get importSourceOneNote => 'Fichier OneNote';

  @override
  String get importSourceOneNoteHint => 'Section .one ou carnet .onetoc2';

  @override
  String get importSourceSamsung => 'Fichier Samsung Notes';

  @override
  String get importSourceSamsungHint =>
      'Note .sdocx (dans Samsung Notes : Enregistrer en tant que fichier)';

  @override
  String get importSourceSquid => 'Fichier(s) Squid Notes';

  @override
  String get importSourceSquidHint =>
      'Notes .squidnote, plusieurs à la fois ; ajoutez notes.manifest pour garder les dossiers comme étiquettes';

  @override
  String get libImportInviteTitle => 'Des notes dans une autre app ?';

  @override
  String get libImportInviteBody =>
      'Importez-les ici. Les originaux restent tels quels.';

  @override
  String get libImportInviteLater => 'Plus tard';

  @override
  String get setOpenSourceLicenses => 'Licences open source';

  @override
  String get setOpenSourceLicensesSub =>
      'Composants tiers inclus dans l\'application';

  @override
  String get csBackToContent => 'Retour au contenu';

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
  String get qlTrashDeletedNow => 'Supprimé à l\'instant';

  @override
  String qlTrashDeletedMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Supprimé il y a $count minutes',
      one: 'Supprimé il y a $count minute',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Supprimé il y a $count heures',
      one: 'Supprimé il y a $count heure',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Supprimé il y a $count jours',
      one: 'Supprimé il y a $count jour',
    );
    return '$_temp0';
  }

  @override
  String get qlAdvancedLocalOnly =>
      'Ces outils de récupération ne s\'appliquent que lorsqu\'un serveur ou Google Drive est connecté.';

  @override
  String get qlNameRequired => 'Saisissez un nom';

  @override
  String get qlDuplicate => 'Dupliquer';

  @override
  String qlDuplicateTitle(String title) {
    return '$title (copie)';
  }

  @override
  String get qlDuplicated => 'Carnet dupliqué';

  @override
  String get qlDuplicateNoLocalCopy =>
      'Ce carnet n\'est pas sur cet appareil. Ouvrez-le une fois pour le télécharger, puis dupliquez-le.';

  @override
  String get qlDeleteOrphanBody =>
      'Il ne reste aucune copie de ce carnet sur cet appareil, il ne pourra donc pas être restauré. Il sera retiré de la bibliothèque.';

  @override
  String get qlDeletedNoTrash =>
      'Retiré. Il n\'y avait aucune copie sur cet appareil, rien n\'a donc été placé dans la corbeille.';

  @override
  String get qlDeleteNeedsCopy =>
      'Ce carnet n\'est pas sur cet appareil et n\'a pas pu être téléchargé pour le garder dans la corbeille. Rien n\'a été supprimé : réessayez une fois connecté.';

  @override
  String get qlOpenCorrupt =>
      'Les données de ce carnet sont endommagées et ne peuvent pas être ouvertes.';

  @override
  String qlSearchNoResults(String query) {
    return 'Aucun carnet ne correspond à « $query ».';
  }

  @override
  String get qcMouseSelectHint =>
      'La souris sélectionne tant qu\'un stylo est actif. Activez le dessin à la souris pour dessiner avec.';

  @override
  String get qcMouseDrawEnable => 'Dessiner à la souris';

  @override
  String qiIssueRemoteImage(String arg) {
    return 'Image distante non téléchargée : $arg';
  }

  @override
  String qiIssueImageNotFound(String arg) {
    return 'Image introuvable : $arg';
  }

  @override
  String qiIssueImageUnreadable(String arg) {
    return 'Image illisible : $arg';
  }

  @override
  String qiIssueAttachmentUnsupported(String arg) {
    return 'Pièce jointe non prise en charge (images uniquement) : $arg';
  }

  @override
  String qiIssueAttachmentTooLarge(String arg) {
    return 'Pièce jointe trop volumineuse, ignorée : $arg';
  }

  @override
  String qiIssueEmbedUnsupported(String arg) {
    return 'Fichier intégré non importé (images et notes uniquement) : $arg';
  }

  @override
  String qiIssueNoteEmbedNotFound(String arg) {
    return 'Note intégrée introuvable : $arg';
  }

  @override
  String qiIssueNoteEmbedSkipped(String arg) {
    return 'Note intégrée non développée (circulaire ou trop imbriquée) : $arg';
  }

  @override
  String get qiIssueFileUnreadable => 'Fichier illisible';

  @override
  String qiIssueFileTooLarge(int count) {
    return 'Fichier trop volumineux ($count Mo), ignoré';
  }

  @override
  String get qiIssueEncodingFallback =>
      'Le texte n\'était pas de l\'UTF-8 valide, lu en Latin-1';

  @override
  String get qiIssueCsvUnreadable => 'Tableau illisible';

  @override
  String qiIssueZipEntryTooLarge(int count) {
    return 'Élément de l\'archive trop volumineux ($count Mo), ignoré';
  }

  @override
  String qiIssueZipTotalTooLarge(int count) {
    return 'Le contenu de l\'archive dépasse $count Mo, les fichiers restants ont été ignorés';
  }

  @override
  String qiIssueHiddenFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes dans des dossiers cachés ont été ignorées',
      one: '1 note dans un dossier caché a été ignorée',
    );
    return '$_temp0';
  }

  @override
  String qiIssueTooManyChapters(int count) {
    return '$count chapitres : envisagez d\'importer les sous-dossiers séparément';
  }

  @override
  String qiIssuePagesTruncated(int count) {
    return 'Note tronquée après $count pages';
  }

  @override
  String qiIssueOneNoteSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments non pris en charge ignorés',
      one: '1 élément non pris en charge ignoré',
    );
    return '$_temp0';
  }

  @override
  String get qiIssueSquidPageUnreadable => 'Une page n\'a pas pu être lue';

  @override
  String get qiIssueSquidPdfUnavailable =>
      'Le PDF n\'a pas pu être ouvert, ses pages restent sur papier vierge';

  @override
  String get qiIssueSquidTemplateUnavailable =>
      'Le modèle n\'a pas pu être dessiné, ses pages restent sur papier vierge';

  @override
  String qiIssueSquidSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count éléments non pris en charge (formes) ignorés',
      one: '1 élément non pris en charge (forme) ignoré',
    );
    return '$_temp0';
  }

  @override
  String get qiErrNoMarkdown =>
      'Aucun fichier Markdown (.md) dans le dossier choisi';

  @override
  String get qiErrNoNotionContent =>
      'Le zip ne contient aucun fichier .md ou .csv : utilisez un export Notion « Markdown et CSV »';

  @override
  String get qiErrNothingImportable => 'Rien à importer';

  @override
  String get qiErrZipUnreadable =>
      'Le fichier zip est endommagé ou n\'est pas une archive valide';

  @override
  String get qiErrNoOneNotePages => 'Aucune page importable dans ce fichier';

  @override
  String get qiErrUnexpected => 'erreur inattendue';

  @override
  String qiOneNoteSection(int n) {
    return 'Section $n';
  }

  @override
  String get qiOneNotePage => 'Page';

  @override
  String get qiPdfNotPdf => 'Ce fichier n\'est pas un PDF valide';

  @override
  String get qiPdfCorrupt =>
      'Ce PDF est endommagé ou incomplet et ne peut pas être lu';

  @override
  String get qiPdfEmpty => 'Ce PDF ne contient aucune page';

  @override
  String get qiPdfUnsupported =>
      'Ce PDF utilise une protection ou une fonction non prise en charge';

  @override
  String get qiPdfPasswordCancelled =>
      'Import annulé : aucun mot de passe fourni';

  @override
  String get qiPdfImportFailed => 'Impossible d\'importer le PDF';

  @override
  String get qiPdfPasswordTitle => 'PDF protégé par mot de passe';

  @override
  String get qiPdfPasswordBody =>
      'Saisissez le mot de passe pour importer ce PDF.';

  @override
  String get qiPdfPasswordHint => 'Mot de passe';

  @override
  String get qiPdfPasswordWrong => 'Mot de passe incorrect, réessayez';

  @override
  String get qiPdfPasswordOpen => 'Ouvrir';

  @override
  String qiPdfPageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le PDF compte $count pages.',
      one: 'Le PDF compte 1 page.',
    );
    return '$_temp0';
  }

  @override
  String qiPdfStartOutOfRange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le PDF compte $count pages. Le début est hors intervalle.',
      one: 'Le PDF compte 1 page. Le début est hors intervalle.',
    );
    return '$_temp0';
  }

  @override
  String get qsReauthBanner =>
      'Le serveur n\'accepte plus votre connexion. Vos modifications sont en sécurité sur cet appareil et seront synchronisées après une nouvelle connexion.';

  @override
  String get qsDriveReauthBanner =>
      'Google Drive vous demande de vous reconnecter. Vos modifications sont en sécurité sur cet appareil et se synchronisent dès que vous le faites.';

  @override
  String get qsBrowserStorageFull =>
      'Ce navigateur n\'a plus de place pour enregistrer : vos dernières modifications pourraient être perdues si la page se recharge. Exportez vos carnets ou libérez de l\'espace.';

  @override
  String get qsReauthAction => 'Se reconnecter';

  @override
  String qsDeletedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count carnets ont été supprimés sur un autre appareil. Vos copies restent uniquement ici.',
      one:
          '$count carnet a été supprimé sur un autre appareil. Votre copie reste uniquement ici.',
    );
    return '$_temp0';
  }

  @override
  String get qsDeletedElsewhereHint =>
      'Appuyez longuement sur un carnet et choisissez \"Synchroniser à nouveau ce carnet\" pour le renvoyer.';

  @override
  String get qsRefreshTooltip => 'Actualiser depuis le serveur';

  @override
  String get qsResumeSyncPending =>
      'Serveur injoignable. Ce carnet sera envoyé dès qu\'il sera de nouveau disponible.';

  @override
  String get qsResumeSyncUploaded =>
      'Envoyé. Ce carnet est de nouveau synchronisé.';

  @override
  String get qsNoServerConnected => 'Aucun serveur connecté.';

  @override
  String get qsLoginWrongCredentials =>
      'Le serveur a refusé l\'identifiant ou le mot de passe.';

  @override
  String get qsLoginNotAServer =>
      'Aucun serveur Nextcloud ou WebDAV à cette adresse. Vérifiez l\'URL.';

  @override
  String get qsLoginUnreachable =>
      'Impossible de joindre le serveur. Vérifiez l\'adresse et votre connexion.';

  @override
  String get qsLoginThrottled =>
      'Trop de tentatives. Le serveur demande d\'attendre un moment avant de réessayer.';

  @override
  String get qsLoginServerError =>
      'Le serveur a renvoyé une erreur. Réessayez plus tard.';

  @override
  String get quPenNoMonitor => 'Aucun écran actif détecté.';

  @override
  String get quPenNoDevice => 'Aucun stylet détecté.';

  @override
  String get quPenBadGeometry => 'Géométrie du bureau invalide.';

  @override
  String quPenToolMissing(String tool) {
    return '$tool introuvable.';
  }

  @override
  String quPenToolFailed(String tool) {
    return '$tool a échoué.';
  }

  @override
  String get quDiffStrokes => 'Traits';

  @override
  String get quDiffImages => 'Images';

  @override
  String get quDiffShapes => 'Formes';

  @override
  String get quDiffTexts => 'Textes';

  @override
  String get quDefaultChapter => 'Chapitre 1';

  @override
  String qtNeedsOpenToUpload(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carnets ont aussi changé ailleurs : $names',
      one: '« $names » a aussi changé ailleurs',
    );
    return '$_temp0';
  }

  @override
  String get qtNeedsOpenToUploadHint =>
      'Ouvrez pour fusionner et envoyer vos modifications.';

  @override
  String get qtResumeSyncNeedsOpen =>
      'Ce carnet se synchronise à nouveau. Ouvrez-le pour fusionner les modifications faites sur un autre appareil.';

  @override
  String libImportSuccessMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carnets importés',
      one: '$count carnet importé',
    );
    return '$_temp0';
  }

  @override
  String libImportBatchSummary(int imported, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: '$imported carnets importés',
      one: '$imported carnet importé',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '$failed fichiers en échec',
      one: '$failed fichier en échec',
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
  String get pgtSelect => 'Sélectionner';

  @override
  String get pgtSelectPages => 'Sélectionner des pages';

  @override
  String get pgtAll => 'Toutes';

  @override
  String get pgtNone => 'Aucune';

  @override
  String get pgtDone => 'Terminé';

  @override
  String get pgtNoChapter => 'Sans chapitre';

  @override
  String get pgtCopy => 'Copier';

  @override
  String get pgtMove => 'Déplacer';

  @override
  String get pgtTagMoving => 'déplacement';

  @override
  String get pgtHintPlaceMove =>
      'Touchez une page pour les placer après elle, ou son bord gauche pour les placer avant. Rien ne change tant que vous ne confirmez pas.';

  @override
  String get pgtHintPlaceCopy =>
      'Touchez une page pour coller après elle, ou son bord gauche pour coller avant.';

  @override
  String get pgtMoveHere => 'Déplacer ici';

  @override
  String get pgtPasteHere => 'Coller ici';

  @override
  String get pgtMoveShort => 'Déplacer';

  @override
  String get pgtPasteShort => 'Coller';

  @override
  String pgtPasteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Coller $_temp0';
  }

  @override
  String pgtPasteCountShort(int count) {
    return 'Coller $count';
  }

  @override
  String get pgtThisNotebook => 'Ce carnet';

  @override
  String get pgtAnotherNotebook => 'Autre carnet…';

  @override
  String pgtMoveToNb(String notebook) {
    return 'Déplacer vers $notebook';
  }

  @override
  String pgtPasteIntoNb(String notebook) {
    return 'Coller dans $notebook';
  }

  @override
  String get pgtPosStart => 'Au début';

  @override
  String pgtPosAfter(int page) {
    return 'Après la page $page';
  }

  @override
  String get pgtPosEnd => 'À la fin';

  @override
  String pgtPosChapterEnd(String chapter) {
    return 'Fin de $chapter';
  }

  @override
  String get pgtChapterMenuHead => 'Chapitre pour les pages';

  @override
  String pgtTrayMoving(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages · déplacement',
      one: '1 page · déplacement',
    );
    return '$_temp0';
  }

  @override
  String pgtTrayCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages · copiées',
      one: '1 page · copiée',
    );
    return '$_temp0';
  }

  @override
  String get pgtSavedShort => 'Enregistré';

  @override
  String get pgtSavedLong =>
      'Enregistré sur cet appareil. Reste après la fermeture de l\'app.';

  @override
  String pgtFrom(String notebook) {
    return 'de $notebook';
  }

  @override
  String pgtFromChapter(String notebook, String chapter) {
    return 'de $notebook › $chapter';
  }

  @override
  String pgtFromSeveral(String notebook) {
    return 'de $notebook › plusieurs chapitres';
  }

  @override
  String pgtSourceDeleted(String notebook) {
    return '$notebook a été supprimé, ces pages sont désormais une copie';
  }

  @override
  String get pgtTrayOptions => 'Options du plateau de pages';

  @override
  String get pgtCancelMove => 'Annuler le déplacement';

  @override
  String get pgtCancelMoveHint => 'Les pages n\'ont jamais été retirées';

  @override
  String get pgtClearTray => 'Vider le plateau';

  @override
  String get pgtChooseWhere => 'Choisir où, dans Pages';

  @override
  String get pgtChooseWhereHint =>
      'Ouvre les pages de ce carnet avec le plateau prêt';

  @override
  String pgtOpenSource(String notebook) {
    return 'Ouvrir $notebook';
  }

  @override
  String get pgtOpenSourceHint => 'D\'où viennent ces pages';

  @override
  String get pgtUndo => 'Annuler';

  @override
  String get pgtShow => 'Afficher';

  @override
  String pgtChooserTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Déplacer $_temp0 vers…';
  }

  @override
  String get pgtRecent => 'Récents';

  @override
  String get pgtChooserEmpty =>
      'Il n\'y a pas d\'autre carnet sur cet appareil.';

  @override
  String get pgtBrowseLibrary => 'Parcourir la bibliothèque';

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
      other: '$count chapitres',
      one: '1 chapitre',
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
    return 'Choisissez un carnet où déplacer $_temp0. Touchez une couverture ou utilisez son menu …';
  }

  @override
  String pgtLibHintPaste(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Choisissez un carnet où coller $_temp0. Touchez une couverture ou utilisez son menu …';
  }

  @override
  String pgtBadgeMoving(int count) {
    return '$count en déplacement';
  }

  @override
  String pgtCardMoveHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Déplacer $_temp0 ici';
  }

  @override
  String pgtCardPasteHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return 'Coller $_temp0 ici';
  }

  @override
  String get pgtWhereStart => 'au début';

  @override
  String pgtWhereAfter(int page) {
    return 'après la page $page';
  }

  @override
  String get pgtWhereEnd => 'à la fin';

  @override
  String pgtWhereChapterEnd(String chapter) {
    return 'à la fin de $chapter';
  }

  @override
  String pgtToastCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages copiées. Ouvrez un carnet pour coller.',
      one: '1 page copiée. Ouvrez un carnet pour coller.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastCopiedSkipped(int count, int skipped) {
    return '$count pages copiées ; $skipped pas encore chargées ont été ignorées.';
  }

  @override
  String pgtToastMoveReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count pages prêtes à déplacer. Rien ne change tant que vous ne confirmez pas.',
      one:
          '1 page prête à déplacer. Rien ne change tant que vous ne confirmez pas.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoveReadySkipped(int count, int skipped) {
    return '$count pages prêtes à déplacer ; $skipped pas encore chargées ont été ignorées. Rien ne change tant que vous ne confirmez pas.';
  }

  @override
  String pgtToastMoveCancelled(int count, String notebook) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Déplacement annulé. $count pages restent dans $notebook.',
      one: 'Déplacement annulé. 1 page reste dans $notebook.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastTrayCleared => 'Plateau vidé';

  @override
  String pgtToastPasted(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages collées dans $notebook, $where',
      one: '1 page collée dans $notebook, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoved(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages déplacées vers $notebook, $where',
      one: '1 page déplacée vers $notebook, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastDuplicated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages dupliquées',
      one: '1 page dupliquée',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndone => 'Annulé';

  @override
  String pgtToastTooMany(int max) {
    return 'Le plateau contient au plus $max pages. Sélectionnez-en moins.';
  }

  @override
  String get pgtToastNothing =>
      'Ces pages ne sont pas encore prêtes (chargement en cours). Réessayez dans un instant.';

  @override
  String get pgtToastTrayNotSaved =>
      'Impossible d\'enregistrer le plateau sur cet appareil. Il sera perdu à la fermeture de l\'app.';

  @override
  String get pgtToastPagesGone => 'Ces pages ne sont plus dans ce carnet.';

  @override
  String get pgtToastTrayDamaged =>
      'Le plateau enregistré est incomplet, rien n\'a été collé.';

  @override
  String get pgtToastDestFailed =>
      'Impossible d\'enregistrer les pages collées. Rien n\'a été modifié.';

  @override
  String get pgtToastDestUnavailable =>
      'Ce carnet ne peut pas être modifié pour le moment. Rien n\'a été modifié.';

  @override
  String pgtToastSourceFailed(String notebook) {
    return 'Les pages ont été ajoutées, mais n\'ont pas pu être retirées de $notebook. Elles sont dans les deux carnets ; le plateau est maintenant une copie.';
  }

  @override
  String pgtToastMoveResumed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le déplacement interrompu de $count pages a été terminé.',
      one: 'Le déplacement interrompu de 1 page a été terminé.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndoFailed =>
      'Impossible d\'annuler. Vérifiez les deux carnets.';

  @override
  String get csTapUndone => 'Annulé';

  @override
  String get csTapRedone => 'Rétabli';

  @override
  String get setSectionModules => 'Modules';

  @override
  String get setModulesIntro =>
      'Fonctions optionnelles. Une fonction désactivée n\'occupe pas de mémoire, et les pages qui l\'ont utilisée restent intactes.';

  @override
  String get modStatusReady => 'Prêt';

  @override
  String get modStatusLoading => 'Chargement…';

  @override
  String get modStatusUnavailable => 'Modèle non installé';

  @override
  String get modStatusDisabled => 'Désactivé';

  @override
  String modMeta(String version, String license) {
    return 'Version $version · licence $license';
  }

  @override
  String modAssetLicense(String license) {
    return 'Modèle : $license';
  }

  @override
  String get modBeta => 'Bêta';

  @override
  String get modBetaHint => 'Gratuit pendant la phase de test';

  @override
  String get modOnDevice =>
      'Un petit modèle qui tourne sur votre appareil. Rien n\'est envoyé.';

  @override
  String get modCircuitsName => 'Reconnaissance de circuits';

  @override
  String get modCircuitsDesc =>
      'Reconnaît le circuit dessiné à la main sélectionné et le redessine avec des symboles et des fils nets. Vérifiez le résultat : certains composants peuvent être faux.';

  @override
  String get modMathInkName => 'Reconnaissance de formules';

  @override
  String get modMathInkDesc =>
      'Reconnaît la formule manuscrite sélectionnée et la transforme en LaTeX modifiable. Vérifiez le résultat : certains symboles peuvent être faux.';

  @override
  String get modTextInkName => 'Écriture manuscrite en texte';

  @override
  String get modTextInkDesc =>
      'Transforme l\'écriture manuscrite sélectionnée en texte saisi, et ses formules en LaTeX. Alphabet latin uniquement. Vérifiez le résultat : certains mots peuvent être faux.';

  @override
  String get csRecognizeMathFailed => 'Aucune formule reconnue';

  @override
  String get mathEditTitle => 'Modifier la formule';

  @override
  String get mathCopyLatex => 'Copier le LaTeX';

  @override
  String get mathLatexCopied => 'LaTeX copié';

  @override
  String get mathEditHint => 'Code LaTeX';

  @override
  String get mathEditInvalid => 'Formule non valide';

  @override
  String get csRecognizeCircuit => 'Reconnaître le circuit';

  @override
  String get csRecognizeCircuitFailed => 'Aucun circuit reconnu';

  @override
  String get csRecognizeBusy => 'Reconnaissance…';

  @override
  String get csRecognizeModelMissing => 'Modèle de reconnaissance non chargé';

  @override
  String get csRecognizeNoInk => 'Aucun trait dans la sélection';

  @override
  String get csRecognizeError => 'Échec de la reconnaissance';

  @override
  String get csRecognizeImageMissing => 'Image pas encore chargée';

  @override
  String get csRecognize => 'Reconnaître';

  @override
  String get csRecognizedAsFormula => 'Reconnu comme formule';

  @override
  String get csRecognizedAsText => 'Reconnu comme texte';

  @override
  String get csRecognizedAsCircuit => 'Reconnu comme circuit';

  @override
  String get csRecognizeChange => 'Changer';

  @override
  String get csRecognizeAs => 'Reconnaître comme';

  @override
  String get csRecognizeAsFormula => 'Formule';

  @override
  String get csRecognizeAsCircuit => 'Circuit';

  @override
  String get csRecognizeAsText => 'Texte';

  @override
  String get csRecognizeDrawing =>
      'Cela ressemble à un dessin : rien à reconnaître';

  @override
  String csRecognizeModuleOff(String module) {
    return '$module est désactivé : activez-le dans Réglages > Modules';
  }

  @override
  String get imgConvertToInk => 'Convertir en traits';

  @override
  String get csPhotoInkBusy => 'Lecture de l\'écriture…';

  @override
  String get csPhotoInkFailed => 'Aucune écriture trouvée dans l\'image';

  @override
  String shareImportTitle(String name) {
    return 'Importer $name';
  }

  @override
  String shareImportTitleMany(int count) {
    return 'Importer $count fichiers';
  }

  @override
  String get shareImportNewNotebookHint =>
      'Chaque page du PDF devient une page';

  @override
  String get shareImportAddTo => 'Ajouter à un carnet';

  @override
  String get shareImportDefaultTitle => 'Importé';

  @override
  String shareImportWhere(String notebook) {
    return 'Où dans « $notebook » ?';
  }

  @override
  String shareImportEndOf(String chapter) {
    return 'À la fin de « $chapter »';
  }

  @override
  String get shareImportNewChapterHint => 'Après le dernier chapitre';

  @override
  String get shareImportAtEnd => 'À la fin du carnet';

  @override
  String get csOpenBeside => 'Ouvrir à côté';

  @override
  String get csOpenBesideSub =>
      'Consultez un autre carnet pendant que vous écrivez';

  @override
  String get csCloseBeside => 'Fermer le carnet à côté';

  @override
  String get refPickTitle => 'Carnet à ouvrir à côté';

  @override
  String get refNoOthers => 'Il n\'y a pas d\'autre carnet.';

  @override
  String get refLoadFailed =>
      'Impossible d\'ouvrir ce carnet. S\'il n\'est pas sur cet appareil, une connexion est nécessaire.';

  @override
  String get refZoomIn => 'Agrandir';

  @override
  String get refZoomOut => 'Réduire';

  @override
  String get refSwapSides => 'Inverser les côtés';

  @override
  String get winMirrorBanner =>
      'Lecture seule : ce carnet est aussi ouvert dans l\'autre fenêtre. Il se met à jour tout seul.';

  @override
  String get winOpenElsewhere =>
      'Ce carnet est ouvert dans une autre fenêtre. Fermez-le là-bas et réessayez.';

  @override
  String get winOpenNewWindow => 'Ouvrir dans une nouvelle fenêtre';

  @override
  String get winOpenNewWindowSub =>
      'Lisez une page sur un autre écran pendant que vous écrivez ici';

  @override
  String get libDropHint => 'Déposez pour importer';

  @override
  String get libDropUnsupported =>
      'Ces fichiers ne peuvent pas être importés. Essayez des PDF, des images, des carnets, OneNote, Notion ou un dossier Obsidian.';

  @override
  String get csDropHint => 'Déposez pour insérer ici';

  @override
  String get csDropUnsupported =>
      'Seules les images et les PDF peuvent être insérés ici.';

  @override
  String get donScreenTitle => 'Échantillons à donner';

  @override
  String get donScreenIntro =>
      'Touchez un échantillon pour le corriger ou l\'écarter s\'il ne correspond pas à ce que vous avez écrit. Rien ne quitte ce navigateur avant que vous appuyiez sur Envoyer : les applications AbelNotes n\'envoient jamais d\'écriture, seule cette page le fait.';

  @override
  String get donPrivacy => 'Politique de confidentialité';

  @override
  String get donSentHeader => 'Vos dons';

  @override
  String donAcceptedTotal(int count) {
    return 'Échantillons acceptés : $count';
  }

  @override
  String get donKeepCode =>
      'Conservez vos codes de reçu : sans eux, un don ne peut être ni retrouvé, ni vérifié, ni supprimé.';

  @override
  String donConsentGiven(String date) {
    return 'Consentement donné le $date.';
  }

  @override
  String donConsentGivenRepublish(String date) {
    return 'Consentement donné le $date, y compris pour la publication dans un jeu de données.';
  }

  @override
  String get donWithdraw => 'Retirer';

  @override
  String donWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Consentement retiré et $count dons supprimés.',
      one: 'Consentement retiré et 1 don supprimé.',
      zero: 'Consentement retiré.',
    );
    return '$_temp0';
  }

  @override
  String donWithdrawFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Consentement retiré, mais $count dons n\'ont pas encore pu être supprimés. Réessayez avec leurs boutons Supprimer.',
      one:
          'Consentement retiré, mais 1 don n\'a pas encore pu être supprimé. Réessayez avec son bouton Supprimer.',
    );
    return '$_temp0';
  }

  @override
  String get donWithdrawTitle => 'Retirer le consentement ?';

  @override
  String get donWithdrawBody =>
      'Chaque don listé ici est supprimé du stockage et des prochains entraînements. Un modèle déjà entraîné avec eux reste tel quel. Votre consentement vous sera redemandé avant le prochain envoi.';

  @override
  String donQueueSummary(int toReview, int reviewed) {
    return 'À vérifier : $toReview · Vérifiés : $reviewed';
  }

  @override
  String donSendCount(int count) {
    return 'Envoyer ($count)';
  }

  @override
  String donSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count échantillons envoyés',
      one: '1 échantillon envoyé',
    );
    return '$_temp0';
  }

  @override
  String get donDeleteTitle => 'Supprimer ce don ?';

  @override
  String get donDeleteBody =>
      'Ses échantillons sont retirés de l\'archive et des prochains entraînements. Un modèle déjà entraîné avec eux reste tel quel.';

  @override
  String get donDelete => 'Supprimer';

  @override
  String get donDeleted => 'Don supprimé';

  @override
  String donParts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count composants',
      one: '1 composant',
    );
    return '$_temp0';
  }

  @override
  String get donReviewed => 'Vérifié';

  @override
  String get donToReviewShort => 'À vérifier';

  @override
  String donStatusAccepted(int count) {
    return '$count acceptés';
  }

  @override
  String get donStatusRejected => 'non accepté';

  @override
  String get donStatusInReview => 'en cours de vérification';

  @override
  String donSamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count échantillons',
      one: '1 échantillon',
    );
    return '$_temp0';
  }

  @override
  String get donCopyCode => 'Copier le code';

  @override
  String get donCodeCopied => 'Code copié';

  @override
  String get donErrOffline => 'Serveur injoignable. Réessayez plus tard.';

  @override
  String get donErrBusy =>
      'Trop d\'envois en ce moment. Réessayez dans une minute.';

  @override
  String get donErrFull => 'La limite du jour est atteinte. Réessayez demain.';

  @override
  String get donErrRefused => 'Le serveur a refusé les échantillons.';

  @override
  String get donErrNotFound => 'Don introuvable.';

  @override
  String get donErrServer => 'Erreur du serveur. Réessayez plus tard.';

  @override
  String get donConsentTitle => 'Avant l\'envoi';

  @override
  String get donConsentWhat =>
      'Ce qui est envoyé : les tracés de chaque échantillon (positions, temps relatifs et pression) et ce qu\'il représente (les composants du circuit ou la formule). Aucun compte, nom ou identifiant d\'appareil, et rien de vos notes.';

  @override
  String get donConsentWhy =>
      'AbelNotes les utilise pour entraîner et évaluer sa reconnaissance sur l\'appareil, afin qu\'elle apprenne une écriture comme la vôtre. Ils ne sont rendus publics que si vous cochez la dernière case. N\'écrivez ni signature, ni nom, ni rien d\'autre qui vous identifie, vous ou d\'autres personnes.';

  @override
  String get donConsentReceipt =>
      'Chaque envoi donne un code de reçu, enregistré dans ce navigateur : avec lui, vous pouvez supprimer le don à tout moment. Retirer votre consentement ici supprime tous les dons listés.';

  @override
  String get donConsentController =>
      'Qui est responsable de ces données, combien de temps elles sont conservées et quels sont vos droits : voir la politique de confidentialité.';

  @override
  String get donConsentTrain =>
      'J\'accepte qu\'AbelNotes utilise ces échantillons pour entraîner ses modèles de reconnaissance.';

  @override
  String get donConsentAge =>
      'J\'ai au moins 16 ans et l\'âge de consentir là où je vis (18 ans en Inde).';

  @override
  String get donConsentRepublish =>
      'AbelNotes peut aussi les publier dans un jeu de données (facultatif).';

  @override
  String get donConsentRepublishNote =>
      'Une fois un jeu de données publié, les copies faites par d\'autres ne peuvent pas être rappelées : le retrait n\'arrête que les publications futures.';

  @override
  String get donReviewTitle => 'Vérifier l\'échantillon';

  @override
  String get donReset => 'Rétablir';

  @override
  String get donNoParts =>
      'Plus aucun composant. Écartez l\'échantillon, ou ajoutez un composant en traçant un cadre.';

  @override
  String get donReviewHint =>
      'Touchez un composant pour le corriger ou le retirer. Tracez un cadre autour d\'un composant manquant pour l\'ajouter. Pincez ou faites défiler pour zoomer.';

  @override
  String get donDiscard => 'Écarter';

  @override
  String get donMarkReviewed => 'C\'est juste';

  @override
  String get donPickSymbol => 'Quel composant est-ce ?';

  @override
  String get donRemovePart => 'Retirer ce composant';

  @override
  String get donFitView => 'Ajuster à la vue';

  @override
  String get symResistor => 'Résistance';

  @override
  String get symCapacitor => 'Condensateur';

  @override
  String get symCapacitorPolarized => 'Condensateur polarisé';

  @override
  String get symInductor => 'Bobine';

  @override
  String get symDiode => 'Diode';

  @override
  String get symVoltageDc => 'Source de tension continue';

  @override
  String get symVoltageAc => 'Source de tension alternative';

  @override
  String get symBattery => 'Pile';

  @override
  String get symCurrentSource => 'Source de courant';

  @override
  String get symBjt => 'Transistor bipolaire';

  @override
  String get symFet => 'Transistor à effet de champ';

  @override
  String get symOpamp => 'Amplificateur opérationnel';

  @override
  String get symIc => 'Circuit intégré';

  @override
  String get symTransformer => 'Transformateur';

  @override
  String get symSwitch => 'Interrupteur';

  @override
  String get symGnd => 'Masse';

  @override
  String get symVss => 'Alimentation (VCC/VSS)';

  @override
  String get symJunction => 'Nœud';

  @override
  String get symCrossover => 'Croisement sans connexion';

  @override
  String get symTerminal => 'Borne';

  @override
  String get symArrow => 'Flèche';

  @override
  String get symText => 'Texte';

  @override
  String get donEmptyGuided =>
      'Aucun échantillon pour l\'instant. Écrivez quelques formules ou symboles et ils apparaîtront ici.';

  @override
  String get donFormulaHintGuided =>
      'Vous avez écrit cette formule à partir d\'une consigne. Si vous avez écrit autre chose, corrigez le LaTeX ou écartez l\'échantillon.';

  @override
  String get donLatexLabel => 'LaTeX';

  @override
  String get donLatexEmpty => 'LaTeX manquant';

  @override
  String get donLatexTooLong => 'Trop long : 1000 caractères au maximum';

  @override
  String get donLatexNotAscii =>
      'Caractères simples uniquement : utilisez des commandes LaTeX au lieu de lettres accentuées ou de symboles';

  @override
  String get donLatexInvalid =>
      'LaTeX non valide : vérifiez les accolades et les commandes';

  @override
  String get donGuidedTitle => 'Écrire pour AbelNotes';

  @override
  String get donGuidedIntro =>
      'Écrivez ce que vous voyez, comme dans vos notes, pour que la reconnaissance d\'AbelNotes apprenne une écriture comme la vôtre. Les applications AbelNotes n\'envoient jamais votre écriture : les dons partent uniquement de cette page. Les échantillons restent dans ce navigateur jusqu\'à ce que vous les vérifiiez et appuyiez sur Envoyer.';

  @override
  String get donGuidedFormulas => 'Formules';

  @override
  String get donGuidedCircuits => 'Symboles de circuit';

  @override
  String get donGuidedWriteFormula => 'Écrivez cette formule';

  @override
  String get donGuidedDrawSymbol =>
      'Dessinez seulement le symbole, avec des fils courts';

  @override
  String get donGuidedWriteText => 'Écrivez cette étiquette';

  @override
  String get donGuidedPadHint =>
      'Écrivez ici avec un stylet, le doigt ou la souris';

  @override
  String get donGuidedUndo => 'Annuler le trait';

  @override
  String get donGuidedClear => 'Effacer';

  @override
  String get donGuidedSkip => 'Passer';

  @override
  String get donGuidedNext => 'Suivant';

  @override
  String donGuidedReview(int count) {
    return 'Vérifier et envoyer ($count)';
  }

  @override
  String get donGuidedFull =>
      'La file est pleine : envoyez ou écartez d\'abord quelques échantillons.';

  @override
  String get donGuidedTabTitle => 'Contribuer · AbelNotes';

  @override
  String get srchSection => 'Dans vos notes';

  @override
  String get srchLikely => 'Peut-être ici, écriture peu lisible';

  @override
  String srchHitsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count résultats dans tes notes',
      one: '$count résultat dans tes notes',
    );
    return '$_temp0';
  }

  @override
  String srchPageN(int page) {
    return 'Page $page';
  }

  @override
  String srchShowMore(int count) {
    return 'Afficher $count de plus';
  }

  @override
  String get srchIndexing => 'Indexation des notes…';

  @override
  String srchNoMatch(String query) {
    return 'Aucune note ne contient « $query ».';
  }

  @override
  String get findHint => 'Rechercher dans le carnet…';

  @override
  String get findInNotebook => 'Rechercher dans le carnet';

  @override
  String get findShort => 'Chercher';

  @override
  String get findInNotebookSub => 'Texte, formules et PDF';

  @override
  String findCount(int current, int total) {
    return '$current sur $total';
  }

  @override
  String get findNone => 'Aucun résultat';

  @override
  String get findPrevious => 'Résultat précédent (Maj+Entrée)';

  @override
  String get findNext => 'Résultat suivant (Entrée)';

  @override
  String get findClose => 'Fermer (Échap)';

  @override
  String get scanNotes => 'Scanner des notes';

  @override
  String get scanNotesSub => 'Appareil photo ou image, papier ou tableau';

  @override
  String get scanSearching => 'Recherche de la feuille';

  @override
  String get scanHoldStill => 'Ne bougez plus';

  @override
  String get scanTooDark => 'Trop sombre : allumez la lumière';

  @override
  String get scanGlare => 'Reflet : inclinez un peu le téléphone';

  @override
  String get scanReady => 'Feuille trouvée';

  @override
  String get scanReadyTap => 'Feuille trouvée : touchez pour capturer';

  @override
  String get scanBoardFills =>
      'Le tableau remplit la vue : touchez pour capturer';

  @override
  String get scanPaper => 'Papier';

  @override
  String get scanBoard => 'Tableau';

  @override
  String get scanAuto => 'Capture automatique';

  @override
  String get scanAutoShort => 'Auto';

  @override
  String get scanAutoOn => 'oui';

  @override
  String get scanAutoOff => 'non';

  @override
  String get scanTorch => 'Lumière';

  @override
  String get scanPickPicture => 'Choisir une image';

  @override
  String get scanCapture => 'Capturer';

  @override
  String get scanClose => 'Fermer';

  @override
  String get scanCameraDenied =>
      'L\'accès à l\'appareil photo a été refusé. Vous pouvez l\'autoriser dans les réglages ou choisir une image.';

  @override
  String get scanCameraMissing =>
      'Aucun appareil photo disponible. Vous pouvez choisir une image.';

  @override
  String get scanEdges => 'Bords';

  @override
  String get scanResult => 'Résultat';

  @override
  String get scanDragCorners =>
      'Faites glisser les coins sur les bords de la feuille';

  @override
  String get scanNoSheet =>
      'Aucune feuille trouvée : faites glisser les coins sur ses bords';

  @override
  String get scanWholePicture => 'Image entière';

  @override
  String get scanFindSheet => 'Trouver la feuille';

  @override
  String get scanRotate => 'Pivoter';

  @override
  String get scanLookScan => 'Scan';

  @override
  String get scanLookOriginal => 'Original';

  @override
  String get scanInsert => 'Insérer l\'image';

  @override
  String get scanAsInk => 'Convertir en traits';

  @override
  String get scanRetake => 'Reprendre';

  @override
  String get scanNext => 'Suivant';

  @override
  String get scanWorking => 'Redressement de la feuille…';

  @override
  String get scanReadFailed => 'Impossible de lire l\'image';

  @override
  String get qcHandHint =>
      'En mode Main, les doigts déplacent la page. Touchez le stylo pour écrire avec le doigt.';

  @override
  String get qcHandHintAction => 'Prendre le stylo';

  @override
  String libDefaultNotebookTitle(int n) {
    return 'Carnet $n';
  }

  @override
  String get chromeFingerMovesTooltip => 'Le doigt déplace la page';

  @override
  String get chromeFingerWritesTooltip => 'Le doigt écrit';

  @override
  String get onbSubtitle => 'Formules en LaTeX propre, circuits en schémas.';

  @override
  String get onbStartWriting => 'Commencer à écrire';

  @override
  String get onbHaveCloud => 'Déjà des notes dans le cloud ?';

  @override
  String get onbNextcloudPill => 'Nextcloud';

  @override
  String get libStarterNotebookTitle => 'Mon carnet';

  @override
  String get backupNudgeTitle =>
      'Mettez vos notes à l\'abri : connectez Drive ou Nextcloud';

  @override
  String get supportTitle => 'Soutenir AbelNotes';

  @override
  String get supportNudge => 'AbelNotes te plaît ?';

  @override
  String get supportNotNow => 'Pas maintenant';

  @override
  String get supportNudgeHint => 'À partir de 3 \$ par mois, ou une seule fois';

  @override
  String get supportUsesTitle => 'Ce que couvre ta contribution';

  @override
  String get supportUseApple =>
      'L\'abonnement développeur annuel d\'Apple, pour publier AbelNotes sur iPad';

  @override
  String get supportUseServers => 'Le site, l\'app web et ses serveurs';

  @override
  String get supportUseTime =>
      'Du temps pour de nouvelles fonctions et corrections';

  @override
  String get supportNudgeOpen => 'Soutenir sur GitHub';

  @override
  String get supportFactOpen => 'Open source';

  @override
  String get supportFactYours => 'Tes données restent à toi';

  @override
  String get supportFactNoAds => 'Sans pub';

  @override
  String get supportNudgeBody =>
      'C\'est gratuit et ça le restera. Un projet indépendant, développé sur le temps libre : une petite contribution aide à continuer et à le porter sur iPad.';

  @override
  String get supportAboutBody =>
      'C\'est gratuit et ça le restera. Un projet indépendant, développé sur le temps libre : une petite contribution aide à continuer.';

  @override
  String get supportThanks => 'Merci de soutenir AbelNotes !';

  @override
  String get setRateOnPlay => 'Noter sur Google Play';

  @override
  String get setRateOnPlaySub =>
      'Un avis aide d\'autres personnes à découvrir AbelNotes.';

  @override
  String get setRateOnPlayAction => 'Noter';

  @override
  String get setAboutOfflineFoss =>
      'Fonctionne hors ligne ; la synchronisation avec Nextcloud ou WebDAV est facultative.';

  @override
  String get backupNudgeTitleFoss =>
      'Mettez vos notes à l\'abri : connectez Nextcloud ou WebDAV';

  @override
  String get qlAdvancedLocalOnlyFoss =>
      'Ces outils de récupération ne s\'appliquent que lorsqu\'un serveur est connecté.';

  @override
  String get qcStylusSwitched => 'Le doigt déplace maintenant la page';

  @override
  String get qcStylusOnlyHint =>
      'Le doigt déplace la page, seul le stylet écrit';

  @override
  String get qcStylusKeepFinger => 'Dessiner au doigt';

  @override
  String get qcRecognizeHint =>
      'Entourez une formule ou un circuit avec le lasso, puis touchez Reconnaître.';

  @override
  String get csRecognizeNothingFound =>
      'Rien n\'a été reconnu dans la sélection.';

  @override
  String get syncLocalOnlyExplain =>
      'Enregistré uniquement sur cet appareil. Connectez un cloud dans Réglages pour le synchroniser.';

  @override
  String get syncKeptLocalExplain =>
      'Gardé uniquement sur cet appareil : la synchronisation est désactivée pour ce carnet.';

  @override
  String get libNewNotebookSub => 'Des pages, comme un carnet papier';

  @override
  String get libNewSketchSub => 'Une toile sans fin';

  @override
  String get e2eTitle => 'Chiffrement de bout en bout';

  @override
  String get e2eOffDesc =>
      'Désactivé. Qui gère ton serveur peut lire tes notes.';

  @override
  String get e2eOnDesc =>
      'Activé. Les notes sont chiffrées sur tes appareils avant l\'envoi : seuls les appareils qui ont ta phrase secrète peuvent les lire.';

  @override
  String get e2eCheckingDesc => 'Vérification du serveur…';

  @override
  String get e2eLockedDesc =>
      'Cette bibliothèque est chiffrée. Déverrouille-la sur cet appareil pour synchroniser.';

  @override
  String e2eMigratingDesc(int done, int total) {
    return 'Chiffrement de la bibliothèque : $done sur $total fichiers';
  }

  @override
  String e2eDisablingDesc(int done, int total) {
    return 'Suppression du chiffrement : $done sur $total fichiers';
  }

  @override
  String get e2ePendingDesc => 'Chiffrement de la bibliothèque…';

  @override
  String get e2ePassHint =>
      'Vous pouvez continuer à écrire. Si vous fermez l\'application, elle reprendra là où elle s\'était arrêtée à la prochaine ouverture. La synchronisation reprend à la fin.';

  @override
  String get e2ePassWaiting =>
      'En pause : certains fichiers n\'ont pas encore pu être copiés. Nouvelle tentative automatique, rien n\'est perdu.';

  @override
  String get e2eMissingDesc =>
      'Cette bibliothèque était chiffrée, mais son fichier de clés n\'est plus sur le serveur. La synchronisation est en pause pour que rien ne soit envoyé en clair.';

  @override
  String get e2eMissingGo => 'Synchroniser sans chiffrement';

  @override
  String get e2eMissingBody =>
      'Continuez seulement si vous avez vous-même désactivé le chiffrement ou supprimé la bibliothèque sur le serveur. Vos notes seront envoyées sous une forme lisible par le serveur.';

  @override
  String get e2eShareNote =>
      'Le chiffrement est activé, mais ce PDF reste lisible sur votre serveur jusqu\'à ce que vous révoquiez le lien.';

  @override
  String get e2eTrashTitle =>
      'La bibliothèque est chiffrée. Il vous reste une étape.';

  @override
  String get e2eTrashBody =>
      'Les anciennes copies lisibles peuvent encore se trouver dans la corbeille du serveur (Nextcloud la conserve 30 jours par défaut). Ouvrez d\'abord quelques carnets sur un autre appareil, puis videz la corbeille du serveur : c\'est irréversible.';

  @override
  String get e2eTrashDone => 'C\'est fait, masquer';

  @override
  String get e2eTurnOn => 'Activer';

  @override
  String get e2eUnlock => 'Déverrouiller';

  @override
  String get e2eChangePassphrase => 'Changer la phrase secrète';

  @override
  String get e2eNewRecovery => 'Nouvelle clé de récupération';

  @override
  String get e2eTurnOff => 'Désactiver';

  @override
  String get e2eForget => 'Oublier sur cet appareil';

  @override
  String get e2eIntroTitle => 'Chiffrer ta bibliothèque ?';

  @override
  String get e2eIntroBody =>
      'Les carnets, images, PDF et noms de dossiers sont chiffrés sur tes appareils. Le serveur ne garde que des fichiers qu\'il ne peut pas lire.\n\nMets d\'abord AbelNotes à jour sur tous tes appareils : les anciennes versions ne peuvent pas ouvrir une bibliothèque chiffrée.\n\nSi tu perds la phrase secrète et la clé de récupération, personne ne pourra récupérer tes notes depuis le serveur.\n\nPendant l\'opération, le serveur garde les deux copies : il faut un espace libre d\'environ la taille de la bibliothèque.';

  @override
  String get e2eContinue => 'Continuer';

  @override
  String get e2ePassphraseTitle => 'Choisis une phrase secrète';

  @override
  String get e2ePassphraseHint =>
      'Au moins 10 caractères. Quelques mots sans rapport conviennent bien.';

  @override
  String get e2ePassphrase => 'Phrase secrète';

  @override
  String get e2ePassphraseRepeat => 'Répète la phrase secrète';

  @override
  String get e2ePassphraseShort => 'Au moins 10 caractères.';

  @override
  String get e2ePassphraseMismatch => 'Les deux phrases sont différentes.';

  @override
  String get e2eRecoveryTitle => 'Ta clé de récupération';

  @override
  String get e2eRecoveryBody =>
      'Garde-la en lieu sûr, loin de cet appareil. Elle ouvre ta bibliothèque si tu oublies la phrase secrète. Elle n\'est affichée que maintenant.';

  @override
  String get e2eCopy => 'Copier';

  @override
  String get e2eCopied => 'Copiée';

  @override
  String get e2eRecoveryConfirm =>
      'Saisis les 4 derniers caractères pour confirmer que tu l\'as enregistrée';

  @override
  String get e2eRecoveryWrong => 'Ce ne sont pas les 4 derniers caractères.';

  @override
  String get e2eStart => 'Chiffrer';

  @override
  String get e2eUnlockTitle => 'Déverrouiller la bibliothèque chiffrée';

  @override
  String get e2eUnlockBody =>
      'Saisis la phrase secrète, ou la clé de récupération, choisie à l\'activation du chiffrement.';

  @override
  String get e2eUseRecovery => 'Utiliser la clé de récupération';

  @override
  String get e2eUsePassphrase => 'Utiliser la phrase secrète';

  @override
  String get e2eRecoveryKey => 'Clé de récupération';

  @override
  String get e2eWrongSecret => 'Cela n\'ouvre pas cette bibliothèque.';

  @override
  String get e2eTurnOffTitle => 'Désactiver le chiffrement ?';

  @override
  String get e2eTurnOffBody =>
      'Tous les fichiers du serveur sont réécrits en clair et ton serveur pourra lire tes notes.';

  @override
  String get e2eForgetTitle => 'Oublier la clé sur cet appareil ?';

  @override
  String get e2eForgetBody =>
      'Cet appareil arrête de synchroniser jusqu\'à ce que tu le déverrouilles. La bibliothèque reste chiffrée.';

  @override
  String get e2eNewPassphraseTitle => 'Nouvelle phrase secrète';

  @override
  String get e2eDone => 'Terminé';

  @override
  String get e2eLockedBanner =>
      'Cette bibliothèque est chiffrée : déverrouille-la pour synchroniser.';

  @override
  String get e2eElsewhereMigratingDesc =>
      'Le chiffrement est en cours d\'activation depuis un autre appareil. La synchronisation est en pause jusqu\'à la fin ; déverrouillez ensuite cet appareil.';

  @override
  String get e2eElsewhereDisablingDesc =>
      'Le chiffrement est en cours de désactivation depuis un autre appareil. La synchronisation est en pause jusqu\'à la fin.';

  @override
  String get e2eDisablingPendingDesc => 'Suppression du chiffrement…';

  @override
  String e2eFailed(String error) {
    return 'Impossible de terminer : $error';
  }

  @override
  String get vaultOn => 'Les notes sur cet appareil sont aussi chiffrées.';

  @override
  String vaultWorking(int done, int total) {
    return 'Chiffrement des notes sur cet appareil : $done fichiers sur $total. Vous pouvez continuer à travailler.';
  }

  @override
  String get vaultPending =>
      'Certains fichiers sur cet appareil ne sont pas encore chiffrés. AbelNotes réessaiera tout seul.';

  @override
  String get vaultNoKeyring =>
      'Les notes sur cet appareil ne sont pas chiffrées : le système n’offre pas d’endroit sûr pour la clé.';

  @override
  String get vaultWeb =>
      'La copie gardée dans ce navigateur n’est pas chiffrée.';

  @override
  String get vaultLockedTitle => 'Vos notes sont verrouillées';

  @override
  String get vaultLockedBody =>
      'Les notes sur cet appareil sont chiffrées et le système n’a pas donné leur clé à AbelNotes. Saisissez la phrase secrète de votre bibliothèque, ou déverrouillez le trousseau du système et réessayez.';

  @override
  String get vaultLockedNoCard =>
      'Les notes sur cet appareil sont chiffrées et le système n’a pas donné leur clé à AbelNotes. Déverrouillez le trousseau du système et réessayez.';

  @override
  String get vaultStillLocked => 'La clé n’est toujours pas disponible.';

  @override
  String get vaultRetry => 'Réessayer';

  @override
  String get vaultSetAside => 'Démarrer sans ces notes';

  @override
  String get vaultSetAsideBody =>
      'Les fichiers chiffrés sont gardés dans un dossier à part sur cet appareil et AbelNotes démarre vide. Ce qui est sur votre serveur peut être téléchargé à nouveau. Les modifications jamais envoyées restent illisibles sans la clé.';

  @override
  String get updateGateTitle => 'Mettez à jour pour continuer';

  @override
  String get updateGateBody =>
      'Cette mise à jour corrige un problème important. Vos notes restent où elles sont.';

  @override
  String get updateGateButton => 'Mettre à jour';

  @override
  String get updateNoticeReady =>
      'Une nouvelle version d\'AbelNotes est prête.';

  @override
  String get updateNoticeRunning => 'Mise à jour d\'AbelNotes…';

  @override
  String get flatpakUpdateInstalled =>
      'Mise à jour installée. Redémarrez AbelNotes pour l\'utiliser.';

  @override
  String get flatpakUpdateFailed =>
      'La mise à jour n\'a pas abouti. Essayez depuis votre logithèque ou avec flatpak update.';

  @override
  String get updateNoticeLater => 'Plus tard';

  @override
  String get webUpdateReload => 'Recharger';

  @override
  String csExportIncomplete(int done, int total) {
    return '$done pages exportées sur $total. Les autres sont illisibles sur cet appareil.';
  }

  @override
  String csPdfImportIncomplete(int done, int total) {
    return '$done pages du PDF importées sur $total. Les autres sont illisibles.';
  }

  @override
  String setExportLibraryPartial(int done, int total) {
    return '$done carnets exportés sur $total. Les autres ne sont pas sur cet appareil et n\'ont pas pu être téléchargés.';
  }

  @override
  String setTrashRestored(String title) {
    return '\"$title\" est de retour dans la bibliothèque.';
  }

  @override
  String get setTrashActionFailed =>
      'Un problème est survenu avec la corbeille. Réessayez.';

  @override
  String get webTabTitle => 'AbelNotes est ouvert dans un autre onglet';

  @override
  String get webTabBody =>
      'Vos notes sont conservées dans ce navigateur, et un seul onglet à la fois peut y travailler.';

  @override
  String get webTabUse => 'Utiliser ici';

  @override
  String get webTabSaving => 'Enregistrement dans l\'autre onglet…';

  @override
  String get webTabRefused =>
      'L\'autre onglet contient encore des notes que le navigateur n\'a pas pu enregistrer. Retournez-y et libérez d\'abord de l\'espace.';

  @override
  String whatsNewTitle(String version) {
    return 'Nouveautés d\'AbelNotes $version';
  }

  @override
  String get whatsNewPages =>
      'Touchez le numéro de page dans un carnet pour voir toutes ses pages. Sur un écran large, vous pouvez les épingler à côté de la page.';

  @override
  String whatsNewDarkPage(String name) {
    return '« $name » dans le menu du carnet : écrivez en clair sur fond sombre. Vos notes ne changent pas.';
  }

  @override
  String get whatsNewBigNotebooks =>
      'Les gros carnets utilisent beaucoup moins de mémoire.';

  @override
  String get whatsNewEncryptedDevice =>
      'Avec le chiffrement de bout en bout activé, vos notes sont désormais chiffrées aussi sur cet appareil.';

  @override
  String get whatsNewSettings => 'Nouveautés';

  @override
  String get whatsNewShow => 'Afficher';

  @override
  String get rvIntro => 'Touchez un élément pour le corriger.';

  @override
  String get rvLeftOut => 'Retiré du document';

  @override
  String get rvAsPicture => 'Garder en image';

  @override
  String get rvAsRead => 'Revenir à la lecture';

  @override
  String get rvStaysPicture => 'Reste une image';

  @override
  String get rvCircuitCode => 'Circuit, exporté en code circuitikz';

  @override
  String get rvLeaveBody =>
      'Si vous quittez maintenant, vos corrections sont perdues.';

  @override
  String rvToCheck(int count) {
    return '$count à vérifier';
  }
}
