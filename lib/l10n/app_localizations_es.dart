// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get csPdfTextCopied => 'Texto copiado';

  @override
  String csCopyFailed(String error) {
    return 'No se pudo copiar: $error';
  }

  @override
  String get csCopy => 'Copiar';

  @override
  String get csSyncInProgress => 'Sincronización en curso…';

  @override
  String get csSaved => '¡Guardado!';

  @override
  String csErrorGeneric(String error) {
    return 'Error: $error';
  }

  @override
  String get csSelectionCopied => 'Selección copiada';

  @override
  String get csSelectionCut => 'Selección cortada';

  @override
  String get csShortcutsTitle => 'Atajos de teclado';

  @override
  String get csShortcutGroupGeneral => 'General';

  @override
  String get csSaveNow => 'Guardar ahora';

  @override
  String get csShortcutUndo => 'Deshacer';

  @override
  String get csShortcutRedo => 'Rehacer';

  @override
  String get csSelectAll => 'Seleccionar todo';

  @override
  String get csShortcutResetZoom => 'Restablecer zoom';

  @override
  String get csShortcutDeselect => 'Deseleccionar / cancelar';

  @override
  String get csShortcutFullScreen => 'Pantalla completa';

  @override
  String get csShortcutThisGuide => 'Esta guía';

  @override
  String get csShortcutGroupClipboard => 'Portapapeles';

  @override
  String get csShortcutCopySelection => 'Copiar selección';

  @override
  String get csShortcutCutSelection => 'Cortar selección';

  @override
  String get csPaste => 'Pegar';

  @override
  String get csShortcutDuplicateSelection => 'Duplicar selección';

  @override
  String get csShortcutKeyDeleteBackspace => 'Supr / Retroceso';

  @override
  String get csShortcutDeleteElementOrSelection =>
      'Eliminar elemento o selección';

  @override
  String get csShortcutGroupTools => 'Herramientas';

  @override
  String get csToolPen => 'Pluma';

  @override
  String get csToolBrush => 'Pincel';

  @override
  String get csToolEraser => 'Borrador';

  @override
  String get csToolLasso => 'Lazo';

  @override
  String get csToolHand => 'Mano / mover';

  @override
  String get csToolText => 'Texto';

  @override
  String get csToolShape => 'Forma';

  @override
  String get csClose => 'Cerrar';

  @override
  String get csUnsavedChangesTitle => 'Cambios sin guardar';

  @override
  String get csLocalSaveFailed =>
      'No se puede guardar en este dispositivo. Se reintenta solo: no cierres la app.';

  @override
  String get csLocalSaveFailedNoSpace =>
      'Este dispositivo no tiene espacio: tus últimos cambios no están guardados. Libera espacio; el guardado se reintenta solo.';

  @override
  String get csUnsavedLocalBody =>
      'Tus últimos cambios no están guardados en este dispositivo. Si sales ahora, los pierdes.';

  @override
  String csPreviewBanner(String name) {
    return 'Vista previa de «$name»: no está en tu biblioteca y no se guarda nada.';
  }

  @override
  String csPreviewBannerOwned(String name) {
    return 'Vista previa de «$name»: ya tienes una copia en tu biblioteca; aquí no se guarda nada.';
  }

  @override
  String get csPreviewAdd => 'Añadir a la biblioteca';

  @override
  String get csPreviewAddCopy => 'Añadir como copia';

  @override
  String get csPreviewOpenMine => 'Abrir mi copia';

  @override
  String libOpenAfterClose(String name) {
    return 'Cierra el cuaderno abierto para ver «$name».';
  }

  @override
  String get csRetrySave => 'Reintentar';

  @override
  String get csDiscard => 'Descartar';

  @override
  String get csCancel => 'Cancelar';

  @override
  String get csSave => 'Guardar';

  @override
  String get csOpeningLink => 'Abriendo enlace…';

  @override
  String get csCannotOpenLink => 'No se pudo abrir el enlace';

  @override
  String get csPdfRasterizing => 'Rasterizando PDF…';

  @override
  String csPdfImportProgress(int done, int total) {
    return 'Importando PDF: $done/$total';
  }

  @override
  String get csPdfReadFailed =>
      'No se pudo leer el PDF: no se encontraron páginas';

  @override
  String csPdfImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return 'PDF importado: $_temp0';
  }

  @override
  String get csNoNotebookOpen => 'Ningún cuaderno abierto';

  @override
  String get csNoPages => 'Sin páginas';

  @override
  String get csRetrySync => 'Reintentar sincronización';

  @override
  String csPagesRestoredBlank(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas reemplazadas con páginas en blanco',
      one: '$count página reemplazada con una en blanco',
    );
    return '$_temp0';
  }

  @override
  String get csDeletePage => 'Eliminar página';

  @override
  String csMissingDownloadingTitle(int page) {
    return 'Descargando la página $page…';
  }

  @override
  String get csMissingDownloadingBody =>
      'Esta página aún no está en este dispositivo. El servidor la tiene: se está descargando y aparecerá aquí cuando esté lista.';

  @override
  String csMissingOfflineTitle(int page) {
    return 'Página $page aún no descargada';
  }

  @override
  String get csMissingOfflineBody =>
      'Esta página aún no está en este dispositivo y el servidor no responde ahora. Se reintenta solo y la página aparecerá cuando vuelva la conexión. Mientras tanto no se modifica nada.';

  @override
  String csMissingGoneTitle(int page) {
    return 'Falta la página $page';
  }

  @override
  String get csMissingGoneBody =>
      'El archivo de esta página no está ni en este dispositivo ni en el servidor. Si otro dispositivo aún muestra la página, ábrela allí: se volverá a subir y aparecerá también aquí.';

  @override
  String get csMissingNoServerBody =>
      'El archivo de esta página no está en este dispositivo y el cuaderno no se sincroniza con un servidor.';

  @override
  String get csMissingPreviousPage => 'Página anterior';

  @override
  String get csMissingLastResort =>
      'Solo si estás seguro de que la página ya no existe en ningún sitio:';

  @override
  String get csMissingReplaceAction => 'Reemplazar con página en blanco';

  @override
  String csMissingReplaceAll(int count) {
    return 'Reemplazar todas ($count)';
  }

  @override
  String csMissingReplaceConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Reemplazar $count páginas con páginas en blanco?',
      one: '¿Reemplazar la página con una en blanco?',
    );
    return '$_temp0';
  }

  @override
  String csMissingReplaceConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Las páginas en blanco se sincronizan en todos tus dispositivos. Si los originales aún existen en otro dispositivo, se sobrescribirán.',
      one:
          'La página en blanco se sincroniza en todos tus dispositivos. Si el original aún existe en otro dispositivo, se sobrescribirá.',
    );
    return '$_temp0';
  }

  @override
  String get csMissingDeleteConfirmTitle => '¿Eliminar la página?';

  @override
  String get csMissingDeleteConfirmBody =>
      'La página se quita del cuaderno en todos los dispositivos sincronizados.';

  @override
  String csSyncProgressCount(int done, int total) {
    return 'Sincronizando $done/$total';
  }

  @override
  String get csSyncing => 'Sincronizando…';

  @override
  String csShapeRecognizedLabel(String shape) {
    return 'Forma: $shape';
  }

  @override
  String get csConfirmShapeSemantics => 'Confirmar forma reconocida';

  @override
  String get csConfirm => 'Confirmar';

  @override
  String get csCancelShapeSemantics => 'Cancelar forma reconocida';

  @override
  String csTapToPlaceSymbol(String name) {
    return 'Toca para colocar: $name';
  }

  @override
  String get csCancelSymbolInsertSemantics => 'Cancelar inserción de símbolo';

  @override
  String get csTapToPlaceCopy => 'Toca para colocar la copia';

  @override
  String get csCancelPasteSemantics => 'Cancelar pegado';

  @override
  String get csNewPage => 'Página nueva';

  @override
  String get csImageCopied => 'Imagen copiada';

  @override
  String get csImageCut => 'Imagen cortada';

  @override
  String get csImageCommentTitle => 'Comentario de la imagen';

  @override
  String get csAddCommentHint => 'Añade un comentario...';

  @override
  String get csRemove => 'Quitar';

  @override
  String get csCut => 'Cortar';

  @override
  String get csDuplicate => 'Duplicar';

  @override
  String get csSelectionDuplicated => 'Selección duplicada';

  @override
  String get csChangeColor => 'Cambiar color';

  @override
  String get csThickness => 'Grosor';

  @override
  String get csDelete => 'Eliminar';

  @override
  String get csFingerWrites => 'Escribir con el dedo';

  @override
  String get csMore => 'Más';

  @override
  String get csPresentationMode => 'Modo presentación';

  @override
  String get csPresentationModeSub =>
      'Pantalla completa sin herramientas, ideal para mostrar páginas';

  @override
  String get csLaserSub => 'Señala sin dejar marca';

  @override
  String get csDarkPage => 'Página oscura';

  @override
  String get csDarkPageSub => 'Muestra la página oscura; tus notas no cambian';

  @override
  String get csRecognizeHandwriting => 'Reconocer escritura';

  @override
  String get csRecognizeHandwritingSub =>
      'Convierte la tinta en texto buscable (en el dispositivo)';

  @override
  String get csRecognizeInProgress => 'Reconociendo…';

  @override
  String get csRecognizeNothing => 'No se reconoció texto.';

  @override
  String csRecognizeDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count líneas reconocidas',
      one: '$count línea reconocida',
    );
    return '$_temp0.';
  }

  @override
  String csRecognizeFailed(String error) {
    return 'Reconocimiento fallido: $error';
  }

  @override
  String get csShareLink => 'Compartir con enlace';

  @override
  String get csShareLinkSub =>
      'Sube un PDF a tu Nextcloud y genera un enlace público';

  @override
  String get csShareLinkInProgress => 'Creando enlace…';

  @override
  String get csShareLinkTitle => 'Enlace público';

  @override
  String get csShareLinkBody =>
      'Cualquiera con este enlace puede ver el PDF. Revocable desde tu Nextcloud.';

  @override
  String get csShareLinkCopied => 'Enlace copiado al portapapeles.';

  @override
  String csShareLinkFailed(String error) {
    return 'Error al compartir: $error';
  }

  @override
  String get csCopyLink => 'Copiar enlace';

  @override
  String get csShare => 'Compartir';

  @override
  String get csRevokeLink => 'Revocar enlace';

  @override
  String get csRevokeLinkDone => 'Enlace revocado.';

  @override
  String get csShareLinkUpdate => 'Actualizar PDF compartido';

  @override
  String get csShareLinkUpdated => 'PDF actualizado.';

  @override
  String get csChangeSelectionColor => 'Cambiar color de la selección';

  @override
  String get csSelectionThickness => 'Grosor de la selección';

  @override
  String csWidthPx(String width) {
    return '$width px';
  }

  @override
  String get csFlipHorizontal => 'Voltear horizontalmente';

  @override
  String get csFlipVertical => 'Voltear verticalmente';

  @override
  String get csCopyAsImage => 'Copiar como imagen';

  @override
  String get csPasteInAnotherNotebook => 'Pegar en otro cuaderno…';

  @override
  String get csKeyDelete => 'Supr';

  @override
  String get csCreateSymbol => 'Crear símbolo';

  @override
  String get csSelect => 'Seleccionar';

  @override
  String get csImportFile => 'Importar archivo…';

  @override
  String get csInsertText => 'Insertar texto';

  @override
  String csInsertSymbolCount(int count) {
    return 'Insertar símbolo ($count)';
  }

  @override
  String get csClearPage => 'Borrar página';

  @override
  String get csExportPng => 'Exportar PNG';

  @override
  String get csExportPdf => 'Exportar PDF';

  @override
  String get csClearPageConfirmBody =>
      'Se eliminarán todos los elementos de esta página. ¿Continuar?';

  @override
  String get csClear => 'Borrar';

  @override
  String get csCreateSymbolTitle => 'Crear símbolo reutilizable';

  @override
  String get csSymbolNameLabel => 'Nombre del símbolo';

  @override
  String get csLibraryLabel => 'Biblioteca:';

  @override
  String get csNoLibraryNotice =>
      'No hay ninguna biblioteca. Se creará una biblioteca \"Símbolos\".';

  @override
  String get csCreate => 'Crear';

  @override
  String csSymbolCreated(String name) {
    return '¡Símbolo \"$name\" creado!';
  }

  @override
  String csSaveFileDialogTitle(String fileName) {
    return 'Guardar $fileName';
  }

  @override
  String get csExportCurrentPagePng => 'Página actual (PNG)';

  @override
  String get csExportCurrentChapter => 'Capítulo actual';

  @override
  String get csExportEntireNotebook => 'Cuaderno completo';

  @override
  String csExportingPages(int count) {
    return 'Exportando $count páginas...';
  }

  @override
  String csChooseFolderForImages(int count) {
    return 'Elige una carpeta para las $count imágenes';
  }

  @override
  String csPngExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return 'PNG exportado ($_temp0)';
  }

  @override
  String csExportError(String error) {
    return 'Error de exportación: $error';
  }

  @override
  String get csExportCurrentPage => 'Página actual';

  @override
  String csGeneratingPdf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return 'Generando PDF ($_temp0)...';
  }

  @override
  String csPdfExportError(String error) {
    return 'Error al exportar el PDF: $error';
  }

  @override
  String csPdfExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return 'PDF exportado: $_temp0';
  }

  @override
  String get csChapterSeparatorEyebrow => 'CAPÍTULO';

  @override
  String get csSelectionCopiedAsImage => 'Selección copiada como imagen';

  @override
  String csCopyImageError(String error) {
    return 'Error al copiar la imagen: $error';
  }

  @override
  String get csExport => 'Exportar';

  @override
  String csPageNumber(int number) {
    return 'Página $number';
  }

  @override
  String csPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return '$_temp0';
  }

  @override
  String get csExportChapterTitle => 'Exportar capítulo';

  @override
  String get csExportNotebookTitle => 'Exportar cuaderno completo';

  @override
  String get csChapterSeparatorQuestion =>
      '¿Insertar una página separadora antes de cada capítulo?';

  @override
  String get csYesWithSeparators => 'Sí, con separadores';

  @override
  String get csNoPagesOnly => 'No, solo las páginas';

  @override
  String csTotalPages(int count) {
    return 'Páginas totales: $count';
  }

  @override
  String csFromPage(int page) {
    return 'Desde la página: $page';
  }

  @override
  String csToPage(int page) {
    return 'Hasta la página: $page';
  }

  @override
  String csWillExportPages(int count, int start, int end) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se exportarán $count páginas ($start–$end)',
      one: 'Se exportará $count página ($start–$end)',
    );
    return '$_temp0';
  }

  @override
  String csChapterLabelWithCount(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return '$title ($_temp0)';
  }

  @override
  String get csGoToPage => 'Ir a la página';

  @override
  String get csDuplicatePage => 'Duplicar página';

  @override
  String get csNewPageAfter => 'Página nueva después';

  @override
  String get csDeletePageConfirmTitle => '¿Eliminar la página?';

  @override
  String csDeletePageConfirmBody(int number) {
    return 'La página $number y todo su contenido se eliminarán.';
  }

  @override
  String get csExportAsPdf => 'Exportar como PDF';

  @override
  String get csExportAsPng => 'Exportar como PNG';

  @override
  String get csExportAsLatex => 'Exportar como LaTeX';

  @override
  String get csExportLatexSubtitle =>
      'Fórmulas, texto y circuitos leídos de tu escritura. Revisa el resultado.';

  @override
  String csGeneratingLatex(int page, int total) {
    return 'Leyendo página $page de $total…';
  }

  @override
  String get csLatexExported => 'LaTeX exportado';

  @override
  String get csExportAsMarkdown => 'Exportar como Markdown';

  @override
  String get csExportMarkdownSubtitle =>
      'Una nota para Obsidian y otras apps de Markdown, leída de tu escritura. Revisa el resultado.';

  @override
  String get csMarkdownExported => 'Markdown exportado';

  @override
  String get csExportAsNotebook => 'Exportar como .abelnote (nativo)';

  @override
  String get csExportNotebookSubtitle =>
      'Formato nativo, calidad vectorial completa (para copia de seguridad o transferencia)';

  @override
  String get csGeneratingNotebook => 'Generando .abelnote…';

  @override
  String csNotebookExported(String size) {
    return '.abelnote exportado ($size KB)';
  }

  @override
  String csNotebookExportError(String error) {
    return 'Error al exportar .abelnote: $error';
  }

  @override
  String get csImageOrPdf => 'Imagen o PDF';

  @override
  String get csChangePaperType => 'Cambiar tipo de papel';

  @override
  String get csPenToMonitor => 'Lápiz → Monitor';

  @override
  String get csPenToMonitorSubtitle => 'Limitar el lápiz a una sola pantalla';

  @override
  String get csPaperType => 'Tipo de papel';

  @override
  String get csPaperBlank => 'Blanco';

  @override
  String get csPaperLinedNarrow => 'Rayado estrecho';

  @override
  String get csPaperLinedWide => 'Rayado ancho';

  @override
  String get csPaperGrid => 'Cuadrícula';

  @override
  String get csPaperDotted => 'Punteado';

  @override
  String get csPaperCornell => 'Cornell';

  @override
  String get csPaperIsometric => 'Isométrico';

  @override
  String get csPaperMusic => 'Pentagrama';

  @override
  String get csPaperApplyTo => 'Aplicar a';

  @override
  String get csPaperThisPage => 'Esta página';

  @override
  String get csPaperAllPages => 'Todas las páginas';

  @override
  String get csLineSpacing => 'Espaciado';

  @override
  String csLineSpacingMm(String value) {
    return '$value mm';
  }

  @override
  String get csMapPenToMonitor => 'Asignar el lápiz a un monitor';

  @override
  String csPenMappedTo(String monitor) {
    return 'Lápiz asignado a $monitor';
  }

  @override
  String get csAllMonitors => 'Todos los monitores';

  @override
  String get csAllMonitorsSubtitle =>
      'Restablecer (lápiz en todo el escritorio)';

  @override
  String get csPenReset => 'Lápiz restablecido';

  @override
  String get csShapeLine => 'Línea';

  @override
  String get csShapeCircle => 'Círculo';

  @override
  String get csShapeRectangle => 'Rectángulo';

  @override
  String get csShapeTriangle => 'Triángulo';

  @override
  String get csShapeArrow => 'Flecha';

  @override
  String get csInvalidRangeError =>
      'Introduce un intervalo válido (p. ej. 1–10).';

  @override
  String get csImportPdfTitle => 'Importar PDF';

  @override
  String csAllPagesWithCount(int count) {
    return 'Todas las páginas ($count)';
  }

  @override
  String get csAllPages => 'Todas las páginas';

  @override
  String get csCustomRange => 'Intervalo personalizado';

  @override
  String get csFromLabel => 'De';

  @override
  String get csToLabel => 'A';

  @override
  String get csImport => 'Importar';

  @override
  String libErrorGeneric(String error) {
    return 'Error: $error';
  }

  @override
  String libErrorOpen(String error) {
    return 'Error al abrir: $error';
  }

  @override
  String get libImportCannotReadFile => 'No se puede leer el archivo';

  @override
  String get libImportInProgress => 'Importando…';

  @override
  String get libServiceUnavailable => 'Servicio no disponible';

  @override
  String libImportedTitleSuffix(String title) {
    return '$title (importado)';
  }

  @override
  String libImportSuccess(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return 'Importado: \"$title\" ($_temp0)';
  }

  @override
  String get libImportCorruptedFile =>
      'Este archivo no es un cuaderno de AbelNotes válido: puede estar incompleto o dañado.';

  @override
  String get libExport => 'Exportar';

  @override
  String get libImportOneNoteUnreadable =>
      'AbelNotes no puede leer este archivo de OneNote: puede usar un formato aún no compatible o estar dañado.';

  @override
  String libErrorImport(String error) {
    return 'Error de importación: $error';
  }

  @override
  String libErrorCreate(String error) {
    return 'Error al crear: $error';
  }

  @override
  String get libSketchDefaultTitle => 'Boceto';

  @override
  String libErrorCreateSketch(String error) {
    return 'Error al crear el boceto: $error';
  }

  @override
  String get libRemoveFromFavorites => 'Quitar de favoritos';

  @override
  String get libAddToFavorites => 'Añadir a favoritos';

  @override
  String get libRename => 'Renombrar';

  @override
  String get libChangeCover => 'Cambiar portada';

  @override
  String get libCoverColor => 'Color';

  @override
  String get libCoverPattern => 'Motivo';

  @override
  String get libCoverApply => 'Aplicar';

  @override
  String get libCoverStyleAuto => 'Automático (según el tipo de papel)';

  @override
  String get libCoverStylePlain => 'Liso';

  @override
  String get libCoverStylePinstripe => 'Raya diplomática';

  @override
  String get libCoverStyleDiagonal => 'Rayas diagonales';

  @override
  String get libCoverStylePolka => 'Lunares';

  @override
  String get libCoverStyleGingham => 'Vichy';

  @override
  String get libCoverStyleWaves => 'Ondas';

  @override
  String get libCoverStyleLabel => 'Etiqueta';

  @override
  String get libCoverStyleTwoTone => 'Bicolor';

  @override
  String get libCoverStyleSheen => 'Brillo';

  @override
  String get libMoveToFolder => 'Mover a carpeta';

  @override
  String get libNoFolder => 'Sin carpeta';

  @override
  String get libNewFolder => 'Nueva carpeta';

  @override
  String get libRenameFolder => 'Renombrar carpeta';

  @override
  String get libFolderNameHint => 'Nombre de la carpeta';

  @override
  String get libAllNotebooks => 'Todos';

  @override
  String get libDeleteFolder => 'Eliminar carpeta';

  @override
  String libDeleteFolderTitle(String name) {
    return '¿Eliminar la carpeta \"$name\"?';
  }

  @override
  String get libDeleteFolderBody =>
      'Los cuadernos que contiene no se eliminan, permanecen en la biblioteca sin carpeta.';

  @override
  String get libDelete => 'Eliminar';

  @override
  String get libDeleteNotebookTitle => '¿Eliminar el cuaderno?';

  @override
  String get libDeleteNotebookBody =>
      'Se moverá a la papelera. Podrás restaurarlo desde Ajustes > Almacenamiento.';

  @override
  String get libCancel => 'Cancelar';

  @override
  String get libRenameNotebookTitle => 'Renombrar cuaderno';

  @override
  String get libSave => 'Guardar';

  @override
  String get libSortTitle => 'Ordenar';

  @override
  String get libAppName => 'AbelNotes';

  @override
  String get libSearchHintShort => 'Buscar…';

  @override
  String get libSearchHintNotebooks => 'Buscar cuadernos…';

  @override
  String get libSettingsTooltip => 'Ajustes';

  @override
  String get libMoreTooltip => 'Más';

  @override
  String get libViewAsList => 'Vista de lista';

  @override
  String get libViewAsGrid => 'Vista de cuadrícula';

  @override
  String libSortWithLabel(String sortLabel) {
    return 'Ordenar: $sortLabel';
  }

  @override
  String get libImportNotebookMenu => 'Importar…';

  @override
  String get libYourNotebooks => 'Tus cuadernos';

  @override
  String libItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '$count elemento',
    );
    return '$_temp0';
  }

  @override
  String get libNewNotebook => 'Nuevo cuaderno';

  @override
  String get libSketches => 'Bocetos';

  @override
  String get libInfiniteSpace => 'espacio infinito';

  @override
  String get libShowAll => 'Ver todo';

  @override
  String get libShowLess => 'Ver menos';

  @override
  String get libNewSketch => 'Nuevo boceto';

  @override
  String get libNew => 'Nuevo';

  @override
  String libPagesAbbrev(int count) {
    return '$count pág.';
  }

  @override
  String libPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return '$_temp0';
  }

  @override
  String get libSyncingWithServer => 'Sincronizando con el servidor…';

  @override
  String libDownloadingProgress(int done, int total) {
    return 'Descargando $done/$total cuadernos…';
  }

  @override
  String get libLoadingNotebooks => 'Cargando cuadernos…';

  @override
  String get libLoadingNotebooksFromServer =>
      'Cargando cuadernos desde el servidor…';

  @override
  String get libTimeNow => 'ahora';

  @override
  String libTimeMinutesAgo(int count) {
    return 'hace $count min';
  }

  @override
  String libTimeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hace $count horas',
      one: 'hace $count hora',
    );
    return '$_temp0';
  }

  @override
  String libTimeDaysAgo(int count) {
    return 'hace $count d';
  }

  @override
  String libTimeWeeksAgo(int count) {
    return 'hace $count sem';
  }

  @override
  String libTimeMonthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hace $count meses',
      one: 'hace $count mes',
    );
    return '$_temp0';
  }

  @override
  String libTimeYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hace $count años',
      one: 'hace $count año',
    );
    return '$_temp0';
  }

  @override
  String get libNotebookTitleLabel => 'Título';

  @override
  String get libCoverLabel => 'Portada';

  @override
  String get libPaperLabel => 'Papel';

  @override
  String get libPaperBlank => 'Blanco';

  @override
  String get libPaperLined => 'Rayado';

  @override
  String get libPaperGrid => 'Cuadrícula';

  @override
  String get libPaperDotted => 'Punteado';

  @override
  String get pageSizeLabel => 'Tamaño de página';

  @override
  String get pageSizeLetter => 'Carta';

  @override
  String get pageSizeLegal => 'Oficio';

  @override
  String get pageSizeSquare => 'Cuadrado';

  @override
  String get pageSizePortrait => 'Vertical';

  @override
  String get pageSizeLandscape => 'Horizontal';

  @override
  String get pageSizeCustom => 'Personalizado';

  @override
  String get pageSizeWidthMm => 'Ancho (mm)';

  @override
  String get pageSizeHeightMm => 'Alto (mm)';

  @override
  String get pageSizeRange => 'De 50 a 600 mm';

  @override
  String get pageSizeApply => 'Aplicar';

  @override
  String pageSizeCustomMm(String width, String height) {
    return '$width × $height mm';
  }

  @override
  String get libCreate => 'Crear';

  @override
  String get setSectionGeneral => 'General';

  @override
  String get setSectionInput => 'Stylus y entrada';

  @override
  String get setSectionSync => 'Sincronización';

  @override
  String get setSectionStorage => 'Almacenamiento';

  @override
  String get setSectionShortcuts => 'Atajos';

  @override
  String get setSectionAdvanced => 'Avanzado';

  @override
  String get setSectionAbout => 'Información';

  @override
  String get setBackToLibrary => 'Biblioteca';

  @override
  String get setSettingsTitle => 'Ajustes';

  @override
  String get setThemeLabel => 'Tema';

  @override
  String get setThemeLight => 'Claro';

  @override
  String get setThemePaper => 'Papel';

  @override
  String get setThemeDark => 'Oscuro';

  @override
  String get setEink => 'Pantalla de tinta electrónica';

  @override
  String get setEinkSub =>
      'Blanco y negro, sin animaciones, sombras ni desenfoque. Auto lo activa en tabletas de tinta electrónica.';

  @override
  String get setEinkAuto => 'Auto';

  @override
  String get setEinkOn => 'Sí';

  @override
  String get setEinkOff => 'No';

  @override
  String get setLanguage => 'Idioma';

  @override
  String get setLanguageSub => 'Idioma de la interfaz';

  @override
  String get setLanguageItalian => 'Italiano';

  @override
  String get setFavoritesFirst => 'Favoritos primero';

  @override
  String get setFavoritesFirstSub =>
      'Muestra los cuadernos favoritos al principio de la biblioteca';

  @override
  String get setStylusOnly => 'Solo stylus';

  @override
  String get setStylusOnlySub =>
      'Ignora el toque del dedo mientras escribes. Pellizcar y desplazar siguen funcionando con dos dedos.';

  @override
  String get setStylusOnlyWaiting =>
      'Se activa la primera vez que uses un stylus en este dispositivo. Hasta entonces escribes con el dedo.';

  @override
  String get setPressureThickness => 'Presión → grosor';

  @override
  String get setPressureThicknessSub =>
      'Modulación del trazo según la presión del stylus';

  @override
  String get setSpeedThickness => 'Velocidad → grosor';

  @override
  String get setSpeedThicknessSub =>
      'Escribir más rápido hace el trazo más fino';

  @override
  String get setStrokeContinuation => 'Continuación del trazo';

  @override
  String get setStrokeContinuationSub =>
      'Compensa breves interrupciones del sensor (p. ej., el punto de la i)';

  @override
  String get setPencilDoubleTap => 'Doble toque del Pencil';

  @override
  String get setPencilDoubleTapSub =>
      'Toca dos veces el Apple Pencil para cambiar entre pluma y borrador';

  @override
  String get setFillShapes => 'Rellenar formas';

  @override
  String get setFillShapesSub =>
      'Los círculos, rectángulos y triángulos reconocidos reciben un tono suave del color de la tinta';

  @override
  String get setTapUndo => 'Tocar para deshacer';

  @override
  String get setTapUndoSub =>
      'Toca con dos dedos para deshacer, con tres para rehacer';

  @override
  String get setLaserInDock => 'Puntero láser en la barra';

  @override
  String get setLaserInDockSub => 'Mostrar el láser junto al resaltador';

  @override
  String get setPenButton => 'Botón lateral del lápiz';

  @override
  String get setPenButtonSub =>
      'Lo que hace el lápiz mientras mantienes pulsado su botón (el único del S Pen)';

  @override
  String get setPenButton2 => 'Segundo botón lateral';

  @override
  String get setPenButton2Sub =>
      'En lápices con dos botones, el más alejado de la punta';

  @override
  String get setPenButtonHand => 'Mano';

  @override
  String get setPenButtonNone => 'Ninguna';

  @override
  String get setPenDoubleTap => 'Doble toque en el lápiz';

  @override
  String get setPenSwipeUp => 'Deslizar hacia arriba en el lápiz';

  @override
  String get setPenSwipeDown => 'Deslizar hacia abajo en el lápiz';

  @override
  String get setHonorSwipeMode => 'Cambio de página de HONOR';

  @override
  String get setHonorSwipeEnabled =>
      'El cambio de página del sistema está activado.';

  @override
  String get setHonorSwipeDisabled =>
      'El cambio de página está desactivado. Actívalo en los ajustes de HONOR para usar los gestos del lápiz.';

  @override
  String get setHonorSwipeDisabledTitle =>
      'Los gestos de deslizamiento del lápiz están desactivados';

  @override
  String get setHonorSwipeOpenAction => 'Abrir ajustes de HONOR';

  @override
  String get setHonorSwipeUnknown =>
      'Ajuste del sistema no disponible. Comprueba el cambio de página en los ajustes de HONOR.';

  @override
  String get setHonorSwipeOpen => 'Ajustes de HONOR';

  @override
  String get setHonorSwipeOpenFailed =>
      'No se pudieron abrir los ajustes de HONOR. Abre manualmente los ajustes del lápiz.';

  @override
  String get setPenGestureEraser => 'Pluma / borrador';

  @override
  String get setPenGesturePrevious => 'Herramienta anterior';

  @override
  String get setPenGesturePanel => 'Panel de la herramienta';

  @override
  String get setPenGestureThicker => 'Trazo más grueso';

  @override
  String get setPenGestureThinner => 'Trazo más fino';

  @override
  String get setSyncConnectedDesc =>
      'Conectado a un servidor WebDAV. Los cuadernos se sincronizan en todos tus dispositivos.';

  @override
  String get setSyncDriveDesc =>
      'Conectado a Google Drive. Los cuadernos se sincronizan en todos tus dispositivos.';

  @override
  String get setSyncLocalOnlyDesc =>
      'Modo solo local: los cuadernos permanecen en este dispositivo. Conecta un servidor WebDAV para acceder a ellos desde varios dispositivos.';

  @override
  String get setSyncWebdav => 'Nextcloud / WebDAV';

  @override
  String setSyncAccountInfo(String host, String username) {
    return '$host · $username';
  }

  @override
  String get setSyncNoServer => 'Ningún servidor conectado';

  @override
  String get setDisconnect => 'Desconectar';

  @override
  String get setConnect => 'Conectar';

  @override
  String get setDisconnectTitle => '¿Desconectar el servidor?';

  @override
  String get setDisconnectBody =>
      'Los cuadernos ya descargados permanecen en este dispositivo. La sincronización se detiene hasta que vuelvas a conectarte.';

  @override
  String get setCheckCert => 'Verificar certificado del servidor';

  @override
  String get setCertCheckFailed =>
      'No se pudo verificar el certificado del servidor.';

  @override
  String get setCertUnchanged =>
      'El certificado no ha cambiado desde la última conexión.';

  @override
  String get setCertChangedTitle => 'Nuevo certificado detectado';

  @override
  String setCertChangedBody(String oldFingerprint, String newFingerprint) {
    return 'El servidor presenta una huella distinta de la guardada. Si has renovado tú el certificado, confirma para seguir sincronizando. Si no has sido tú, CANCELA y revisa tu red antes de reintentar.\n\nHuella guardada: $oldFingerprint\nHuella actual: $newFingerprint';
  }

  @override
  String get setCertConfirmNew => 'Confirmar nuevo certificado';

  @override
  String get setCancel => 'Cancelar';

  @override
  String get setShortcutPen => 'Pluma';

  @override
  String get setShortcutUndo => 'Deshacer';

  @override
  String get setShortcutBrush => 'Pincel';

  @override
  String get setShortcutRedo => 'Rehacer';

  @override
  String get setShortcutEraser => 'Borrador';

  @override
  String get setShortcutSelectAll => 'Seleccionar todo';

  @override
  String get setShortcutLasso => 'Lazo';

  @override
  String get setShortcutCopy => 'Copiar';

  @override
  String get setShortcutHand => 'Mano';

  @override
  String get setShortcutCut => 'Cortar';

  @override
  String get setShortcutText => 'Texto';

  @override
  String get setShortcutPaste => 'Pegar';

  @override
  String get setShortcutShape => 'Forma';

  @override
  String get setShortcutDuplicate => 'Duplicar';

  @override
  String get setShortcutChangePage => 'Cambiar página';

  @override
  String get setShortcutSave => 'Guardar';

  @override
  String get setShortcutFit => 'Ajustar';

  @override
  String get setShortcutCheatSheet => 'Hoja de referencia';

  @override
  String get setKeyboardShortcutsTitle => 'Atajos de teclado';

  @override
  String get setClearCache => 'Limpiar caché';

  @override
  String get setClearCacheSub =>
      'Elimina los archivos temporales. Los cuadernos no se tocan.';

  @override
  String get setClear => 'Limpiar';

  @override
  String get setTrash => 'Papelera';

  @override
  String get setTrashSub => 'Cuadernos eliminados, restaurables';

  @override
  String get setOpenTrash => 'Abrir papelera';

  @override
  String get setClearCacheDone => 'Caché limpiada.';

  @override
  String get setExportLibrary => 'Exportar biblioteca';

  @override
  String get setExportLibrarySub =>
      'Guarda todos los cuadernos en un único archivo zip.';

  @override
  String get setExport => 'Exportar';

  @override
  String get setExportLibraryEmpty => 'No hay cuadernos para exportar.';

  @override
  String setExportLibraryDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se exportaron $count cuadernos',
      one: 'Se exportó $count cuaderno',
    );
    return '$_temp0.';
  }

  @override
  String setExportLibraryFailed(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String setExportLibraryProgress(int done, int total) {
    return 'Exportando $done de $total…';
  }

  @override
  String get setExportLibraryCancelled => 'Exportación cancelada.';

  @override
  String setTrashPurgeTitle(String title) {
    return '¿Eliminar definitivamente \"$title\"?';
  }

  @override
  String get setTrashPurgeBody => 'No podrás recuperarlo.';

  @override
  String get setTrashPurge => 'Eliminar definitivamente';

  @override
  String get setTrashEmptyTitle => '¿Vaciar la papelera?';

  @override
  String get setTrashEmptyBody =>
      'Todos los cuadernos de la papelera se eliminarán definitivamente.';

  @override
  String get setTrashEmpty => 'Vaciar papelera';

  @override
  String get setTrashEmptyState => 'La papelera está vacía.';

  @override
  String get setTrashRestore => 'Restaurar';

  @override
  String get setAdvancedIntro =>
      'Herramientas de recuperación para casos raros de un cuaderno bloqueado en la sincronización. Úsalas solo si la sincronización sigue fallando tras un \"Forzar sincronización\" normal desde la biblioteca.';

  @override
  String get setForceReloadTitle =>
      'Forzar recarga del cuaderno desde el servidor';

  @override
  String get setForceReloadDesc =>
      'Vuelve a descargar todo el contenido del cuaderno desde la carpeta delta del servidor y sobrescribe la copia local. Útil si el número de páginas parece incorrecto o el cuaderno no se abre. No se pierden datos en el servidor.';

  @override
  String setErrorGeneric(String error) {
    return 'Error: $error';
  }

  @override
  String setPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return '$_temp0';
  }

  @override
  String get setReload => 'Recargar';

  @override
  String get setCloseNotebookFirst =>
      'Cierra el cuaderno antes de recargarlo desde el servidor.';

  @override
  String setReloadConfirmTitle(String title) {
    return '¿Recargar \"$title\"?';
  }

  @override
  String get setReloadConfirmBody =>
      'Vuelve a descargar metadatos, documento, páginas y recursos desde la carpeta delta del servidor. La copia local se reemplaza.\n\nLos cambios locales aún no sincronizados se perderán. ¿Continuar?';

  @override
  String setReloadInProgress(String title) {
    return 'Recargando \"$title\"…';
  }

  @override
  String get setNotConnectedWebdav => 'No conectado a un servidor WebDAV.';

  @override
  String setReloadDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
    );
    return '\"$title\" recargado: $_temp0.';
  }

  @override
  String setReloadFailed(String error) {
    return 'Recarga fallida: $error';
  }

  @override
  String get setAboutTagline => 'Aplicación de escritura a mano, local-first.';

  @override
  String get setAboutOffline =>
      'Funciona sin conexión; la sincronización con Nextcloud, Google Drive o WebDAV es opcional.';

  @override
  String setAboutVersion(String version, String commit) {
    return 'Versión $version · build $commit';
  }

  @override
  String get setReportProblem => 'Informar un problema';

  @override
  String get setReportProblemSub =>
      'Copia el registro de errores al portapapeles para adjuntarlo a tu informe.';

  @override
  String get setCopyLog => 'Copiar registro';

  @override
  String get setReportProblemEmpty => 'No hay errores registrados.';

  @override
  String get setCopyLogDone => 'Registro copiado al portapapeles.';

  @override
  String get setDetailedLog => 'Registro detallado';

  @override
  String get setDetailedLogSub =>
      'También guarda detalles de la sincronización y del lápiz, para que el registro copiado explique mejor un problema. Déjalo desactivado si no lo necesitas.';

  @override
  String get setContribute => 'Ayuda a mejorar el reconocimiento';

  @override
  String get setContributeSub =>
      'Escribe algunas fórmulas y símbolos de circuito en contribute.abelnotes.app. La app nunca envía tus notas: las muestras salen solo de esa página, cuando tú decides enviarlas.';

  @override
  String get setContributeOpen => 'Abrir página';

  @override
  String get onbManagedServerTitle => 'Servidor gestionado de AbelNotes';

  @override
  String get driveSignInFailed =>
      'El acceso con Google no se completó. No se ha cambiado nada.';

  @override
  String get driveSignInCancelled => 'Acceso cancelado.';

  @override
  String get driveNotConfigured =>
      'Esta versión no tiene credenciales de Google, así que la sincronización con Drive no está disponible.';

  @override
  String get driveNoKeyring =>
      'Este sistema no tiene almacenamiento seguro, así que la cuenta de Google no puede guardarse de forma segura. Aquí la sincronización con Drive no está disponible.';

  @override
  String get driveConnectedTitle => 'Google Drive conectado';

  @override
  String get setSyncDriveTitle => 'Google Drive';

  @override
  String get setSyncDriveConnected =>
      'Los cuadernos se sincronizan en tu Google Drive.';

  @override
  String get setSyncDriveNotConnected => 'No conectado.';

  @override
  String get setSyncDriveDesktopOnly => 'Por ahora disponible en ordenador.';

  @override
  String get setDriveDisconnectTitle => '¿Desconectar Google Drive?';

  @override
  String get setDriveDisconnectBody =>
      'Los cuadernos que ya están en tu Drive se quedan ahí: la aplicación solo deja de sincronizarlos. Los cuadernos de este dispositivo no se tocan.';

  @override
  String get setDriveDisconnectConfirm => 'Desconectar';

  @override
  String get setSyncOneBackendNote =>
      'Los cuadernos se sincronizan en un solo sitio a la vez: tu propio servidor o tu Google Drive.';

  @override
  String get setSyncSwitchTitle => '¿Mover la sincronización a Google Drive?';

  @override
  String get setSyncSwitchBody =>
      'Tus cuadernos se quedan en este dispositivo y se suben a tu Google Drive. Las copias que ya están en tu servidor se quedan donde están, pero dejan de recibir actualizaciones. No se borra nada.';

  @override
  String get setSyncSwitchConfirm => 'Mover a Drive';

  @override
  String get setSyncInactiveNote =>
      'Configurado, pero sin usar: la sincronización va al otro destino.';

  @override
  String libPendingNewDrive(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuadernos aún no están en Google Drive: $names',
      one: '«$names» aún no está en Google Drive',
    );
    return '$_temp0';
  }

  @override
  String libPendingNewServer(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuadernos aún no están en tu servidor: $names',
      one: '«$names» aún no está en tu servidor',
    );
    return '$_temp0';
  }

  @override
  String libPendingChanges(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cambios en $count cuadernos aún sin subir: $names',
      one: 'Cambios en «$names» aún sin subir',
    );
    return '$_temp0';
  }

  @override
  String get libPendingUploadsHint =>
      'Mientras tanto se quedan en este dispositivo. Deja la aplicación abierta un momento.';

  @override
  String get libDeleteRemotePending =>
      'Eliminado aquí. No se pudo quitar de la nube: se reintentará automáticamente.';

  @override
  String libPendingRemoteDeletes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuadernos eliminados aquí, aún por quitar de la nube',
      one: '$count cuaderno eliminado aquí, aún por quitar de la nube',
    );
    return '$_temp0';
  }

  @override
  String get libPendingRemoteDeletesHint =>
      'Hasta entonces, tus otros dispositivos aún pueden verlo. Se reintenta en cuanto vuelva la conexión.';

  @override
  String get libServerUnreachable => 'Servidor no accesible';

  @override
  String get libServerUnreachableHint =>
      'Los cambios se quedan en este dispositivo y se suben en cuanto vuelva la conexión.';

  @override
  String get libStorageFullDrive => 'Tu Google Drive está lleno';

  @override
  String get libStorageFullServer => 'Tu servidor se ha quedado sin espacio';

  @override
  String get libStorageFullBody =>
      'Los cuadernos siguen a salvo en este dispositivo, pero no pueden subirse hasta que liberes espacio. El espacio de Google Drive se comparte con Gmail y Fotos.';

  @override
  String get libStorageFullBodyServer =>
      'Los cuadernos siguen a salvo en este dispositivo, pero no pueden subirse hasta que se libere espacio en el servidor.';

  @override
  String get libKeepOnDevice => 'Mantener solo en este dispositivo';

  @override
  String get libResumeSync => 'Volver a sincronizar este cuaderno';

  @override
  String get libKeepOnDeviceTitle => '¿Mantener este cuaderno solo aquí?';

  @override
  String get libKeepOnDeviceBody =>
      'Dejará de subirse y los demás dispositivos ya no lo recibirán. Aquí sigue siendo plenamente utilizable.';

  @override
  String get libKeepOnDeviceRemoveCopy => 'Eliminar también la copia ya subida';

  @override
  String get libKeepOnDeviceConfirm => 'Mantener solo aquí';

  @override
  String get libLocalOnlyDone => 'Guardado solo en este dispositivo.';

  @override
  String get syncLocalOnlyTooltip => 'Guardado solo en este dispositivo';

  @override
  String get libFreeSpace => 'Liberar espacio en este dispositivo';

  @override
  String get libKeepOnThisDevice => 'Descargar en este dispositivo';

  @override
  String get libFreeSpaceTitle => '¿Quitar este cuaderno de este dispositivo?';

  @override
  String get libFreeSpaceBody =>
      'El cuaderno sigue en el remoto y en tus otros dispositivos. Aquí queda como una tarjeta que puedes tocar para volver a descargarlo. Hasta entonces no se puede abrir sin conexión y la búsqueda no mira dentro.';

  @override
  String get libFreeSpaceConfirm => 'Liberar espacio';

  @override
  String libFreeSpaceDone(String size) {
    return 'Quitado de este dispositivo. $size liberados.';
  }

  @override
  String get libFreeSpaceNotSynced =>
      'Este cuaderno tiene cambios que el remoto todavía no tiene. Será posible cuando se hayan subido.';

  @override
  String get libFreeSpaceOpenNotebook => 'Cierra primero el cuaderno.';

  @override
  String get libKeepOnThisDeviceDone =>
      'Volverá a descargarse en este dispositivo.';

  @override
  String get syncNotOnDeviceTooltip => 'En el remoto, no en este dispositivo';

  @override
  String get onbDriveShort => 'Google Drive';

  @override
  String get onbDriveUnavailable => 'No disponible en esta compilación';

  @override
  String get onbLicenseNote =>
      'Software libre y de código abierto (AGPL-3.0). \"AbelNotes\" es una marca del proyecto.';

  @override
  String logConnectionError(String error) {
    return 'Error de conexión: $error';
  }

  @override
  String get logCertificateChanged =>
      'El certificado del servidor ha cambiado desde la última conexión. Si has sido tú (p. ej. renovación del certificado), ve a Ajustes > Sincronización para confirmar la nueva huella.';

  @override
  String get logCertConfirmTitle => 'Verificar identidad del servidor';

  @override
  String get logCertConfirmBody =>
      'Primera conexión a este servidor. Compara esta huella con la de tu servidor (p. ej. desde la línea de comandos) antes de continuar:';

  @override
  String get logCertConfirmTrust => 'Confío, continuar';

  @override
  String get logBackTooltip => 'Atrás';

  @override
  String get logTitle => 'Conecta tu Nextcloud';

  @override
  String get logSubtitle =>
      'Cualquier servidor WebDAV / Nextcloud (VPS, autoalojado, LAN). Sin nubes de terceros.';

  @override
  String get logServerUrlLabel => 'URL del servidor';

  @override
  String get logServerUrlHint => 'https://cloud.example.com';

  @override
  String get logServerUrlRequired => 'Introduce la URL del servidor';

  @override
  String get logServerUrlInvalid => 'Debe empezar por http:// o https://';

  @override
  String get logUsernameLabel => 'Nombre de usuario';

  @override
  String get logUsernameRequired => 'Nombre de usuario obligatorio';

  @override
  String get logPasswordLabel => 'Contraseña / Contraseña de aplicación';

  @override
  String get logPasswordRequired => 'Contraseña obligatoria';

  @override
  String get logAppPasswordHint =>
      'Recomendado: una contraseña de aplicación generada desde los ajustes de Nextcloud.';

  @override
  String get logServerTypeNextcloud => 'Nextcloud / ownCloud';

  @override
  String get logServerTypeWebdav => 'Otro WebDAV';

  @override
  String get logServerUrlHintWebdav => 'https://dav.example.com/carpeta';

  @override
  String get logWebdavExperimental =>
      'Los backends WebDAV genéricos (Synology, Seafile, rclone…) son experimentales: solo Nextcloud está probado a fondo. Mantén copias de seguridad de tus cuadernos.';

  @override
  String get logWebdavUrlHint =>
      'URL WebDAV completa, ruta incluida (p. ej. Synology https://nas:5006/home, Seafile https://servidor/seafdav). Compartir enlaces no está disponible en WebDAV genérico.';

  @override
  String get logConnectButton => 'Conectar';

  @override
  String get chromeBackToLibraryTooltip => 'Volver a la biblioteca';

  @override
  String get chromeLibrary => 'Biblioteca';

  @override
  String get chromeUnsaved => 'Sin guardar';

  @override
  String get chromeMouseDrawsTooltip =>
      'El ratón dibuja. Toca para usarlo como selección';

  @override
  String get chromeMouseSelectsTooltip =>
      'El ratón selecciona. Toca para dibujar con el ratón';

  @override
  String get chromeUndo => 'Deshacer';

  @override
  String get chromeRedo => 'Rehacer';

  @override
  String get chromeAllPages => 'Todas las páginas';

  @override
  String get chromePrevPage => 'Página anterior';

  @override
  String get chromeNextPage => 'Página siguiente';

  @override
  String get chromePinPages => 'Fijar junto a la página';

  @override
  String get chromeUnpinPages => 'Desfijar páginas';

  @override
  String chromePageIndicator(String current, int total) {
    return '$current / $total';
  }

  @override
  String get chromePageShort => 'Página';

  @override
  String get chromeAddPage => 'Añadir página';

  @override
  String get chromeSymbols => 'Símbolos';

  @override
  String get chromeExport => 'Exportar';

  @override
  String get chromeMore => 'Más';

  @override
  String get chromeInsert => 'Insertar';

  @override
  String get chromeToolPen => 'Pluma · P';

  @override
  String get chromeToolHighlighter => 'Resaltador';

  @override
  String get chromeToolEraser => 'Borrador · E';

  @override
  String get chromeToolLasso => 'Lazo · L';

  @override
  String get chromeToolText => 'Texto · T';

  @override
  String get chromeToolLaser => 'Láser';

  @override
  String get chromeToolPan => 'Mano · H';

  @override
  String get chromeDragToMoveBar => 'Arrastra para mover la barra';

  @override
  String get chromeHoldForOptions =>
      'Mantén pulsado o haz clic derecho para ver las opciones';

  @override
  String chromeQuickPen(int n) {
    return 'Bolígrafo rápido $n';
  }

  @override
  String get chromeAutoShape => 'Autoforma';

  @override
  String get chromeLabelPen => 'Pluma';

  @override
  String get chromeLabelBallpoint => 'Bolígrafo';

  @override
  String get chromeLabelBrush => 'Pincel';

  @override
  String get chromeLabelCalligraphy => 'Caligrafía';

  @override
  String get chromeLabelEraser => 'Borrador';

  @override
  String get chromeLabelLasso => 'Lazo';

  @override
  String get chromeLabelText => 'Texto';

  @override
  String get chromeLabelShape => 'Forma';

  @override
  String get chromeLabelImage => 'Imagen';

  @override
  String get chromeLabelPan => 'Mano';

  @override
  String get chromeColorSection => 'Color';

  @override
  String get chromeColorEditHint => 'Mantén pulsado un color para cambiarlo';

  @override
  String get chromeRecentColors => 'Recientes';

  @override
  String get chromeThicknessSection => 'Grosor';

  @override
  String chromeThicknessPx(String value) {
    return '$value px';
  }

  @override
  String get chromePreview => 'Vista previa';

  @override
  String get chromeModeSection => 'Modo';

  @override
  String get chromeEraserPerArea => 'Por área';

  @override
  String get chromeEraserPerStroke => 'Por trazo';

  @override
  String get chromeSizeSection => 'Tamaño';

  @override
  String get chromePresetOverwrite => 'Sobrescribir con el actual';

  @override
  String get chromePresetReset => 'Restablecer valor predeterminado';

  @override
  String get chromeNoPages => 'Sin páginas';

  @override
  String chromePrevPageTooltip(int number) {
    return 'Página anterior $number. Toca para volver';
  }

  @override
  String chromePageOfChapterTooltip(int number, int globalNumber) {
    return 'Página $number del capítulo · página $globalNumber del cuaderno';
  }

  @override
  String chromePageTooltip(int number) {
    return 'Página $number';
  }

  @override
  String get chromeHexLabel => 'Hexadecimal';

  @override
  String get chromeCancel => 'Cancelar';

  @override
  String get chromeApply => 'Aplicar';

  @override
  String get pmCreateChapterFirst => 'Crea primero al menos un capítulo.';

  @override
  String pmDeletePagesConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Eliminar $count páginas?',
      one: '¿Eliminar 1 página?',
    );
    return '$_temp0';
  }

  @override
  String get pmActionCannotBeUndone => 'Esta acción no se puede deshacer.';

  @override
  String get pmCancel => 'Cancelar';

  @override
  String get pmDelete => 'Eliminar';

  @override
  String pmSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seleccionadas',
      one: '1 seleccionada',
    );
    return '$_temp0';
  }

  @override
  String get pmGoToPageTooltip => 'Ir a la página…';

  @override
  String get pmAddPage => 'Añadir página';

  @override
  String get pmClose => 'Cerrar';

  @override
  String get pmNewChapter => 'Nuevo capítulo';

  @override
  String get pmChapterNameHint => 'Nombre del capítulo';

  @override
  String pmPageDeleted(int number) {
    return 'Página $number eliminada';
  }

  @override
  String get pmUndo => 'Deshacer';

  @override
  String get pmAssignChapter => 'Asignar capítulo';

  @override
  String get pmRename => 'Renombrar';

  @override
  String get pmRenameChapter => 'Renombrar capítulo';

  @override
  String get pmDeleteChapter => 'Eliminar capítulo';

  @override
  String pmDeleteChapterConfirm(String title) {
    return '¿Eliminar \"$title\"? Las páginas que contiene se conservarán, pero sin capítulo.';
  }

  @override
  String get pmGoToPage => 'Ir a la página';

  @override
  String pmPageRangeHint(int max) {
    return '1–$max';
  }

  @override
  String get pmGo => 'Ir';

  @override
  String get pmOk => 'Aceptar';

  @override
  String get pmInsertBefore => 'Insertar antes';

  @override
  String get pmInsertAfter => 'Insertar después';

  @override
  String get pmDuplicate => 'Duplicar';

  @override
  String get pmMoveTo => 'Mover a la página…';

  @override
  String get pmMove => 'Mover';

  @override
  String get pmMoveToPage => 'Mover a la página';

  @override
  String get pmChapterEllipsis => 'Capítulo…';

  @override
  String get pmCorruptAssetTooltip =>
      'Recurso dañado en el servidor (truncado). Vuelve a importar el PDF original para recuperarlo';

  @override
  String get pmLoadingImageTooltip => 'Cargando imagen del servidor…';

  @override
  String get tedInsertTextTitle => 'Insertar texto';

  @override
  String get tedEditTextTitle => 'Editar texto';

  @override
  String get tedBoldTooltip => 'Negrita (Ctrl+B)';

  @override
  String get tedItalicTooltip => 'Cursiva (Ctrl+I)';

  @override
  String get tedUnderlineTooltip => 'Subrayado (Ctrl+U)';

  @override
  String get tedStrikethroughTooltip => 'Tachado';

  @override
  String get tedAlignLeft => 'Izquierda';

  @override
  String get tedAlignCenter => 'Centro';

  @override
  String get tedAlignRight => 'Derecha';

  @override
  String get tedWriteHereHint => 'Escribe aquí…';

  @override
  String get tedCancel => 'Cancelar';

  @override
  String get tedInsert => 'Insertar';

  @override
  String get cropTitle => 'Recortar imagen';

  @override
  String get cropCancel => 'Cancelar';

  @override
  String get cropConfirm => 'Recortar';

  @override
  String get imgFontSmaller => 'Texto más pequeño';

  @override
  String get imgFontLarger => 'Texto más grande';

  @override
  String get imgCrop => 'Recortar';

  @override
  String get imgCopy => 'Copiar';

  @override
  String get imgUnlock => 'Desbloquear';

  @override
  String get imgLock => 'Bloquear';

  @override
  String get imgDelete => 'Eliminar';

  @override
  String get imgDeselect => 'Deseleccionar';

  @override
  String get imgMoreActions => 'Más acciones';

  @override
  String get imgBringToFront => 'Traer al frente';

  @override
  String get imgSendToBack => 'Enviar al fondo';

  @override
  String get imgComment => 'Comentario';

  @override
  String get imgFlipHChecked => 'Voltear H ✓';

  @override
  String get imgFlipH => 'Voltear H';

  @override
  String get imgCut => 'Cortar';

  @override
  String get syncOkTooltip => 'Sincronizado';

  @override
  String get syncPendingTooltip => 'Sincronizando…';

  @override
  String get syncOfflineTooltip => 'Sin conexión';

  @override
  String get syncConflictTooltip => 'Conflicto';

  @override
  String get confDecideLater => 'Decidir más tarde';

  @override
  String confTitlePageDeletedElsewhere(int pageNumber) {
    return 'Página $pageNumber eliminada en otro dispositivo';
  }

  @override
  String confTitleConflictPage(int pageNumber) {
    return 'Conflicto: página $pageNumber';
  }

  @override
  String get confDeletionExplainer =>
      'Has modificado esta página, pero otro dispositivo la ha eliminado. ¿Quieres conservarla o eliminarla?';

  @override
  String get confKeepPage => 'Conservar la página';

  @override
  String get confLocalYours => 'Local (tuyo)';

  @override
  String get confRemoteOtherDevice => 'Remoto (otro dispositivo)';

  @override
  String get confKeepAllLocal => 'Mantener todos locales';

  @override
  String get confAcceptAllRemote => 'Aceptar todos remotos';

  @override
  String confProgressIndicator(int current, int total, num decided) {
    String _temp0 = intl.Intl.pluralLogic(
      decided,
      locale: localeName,
      other: '$decided decididos',
      one: '$decided decidido',
    );
    return '$current / $total  ($_temp0)';
  }

  @override
  String get confApplyChoices => 'Aplicar selecciones';

  @override
  String confDecidedProgress(int decided, num total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'decididos',
      one: 'decidido',
    );
    return '$decided/$total $_temp0';
  }

  @override
  String get confJumpToConflict => 'Ir al conflicto';

  @override
  String confJumpDecidedCount(int decided, int total) {
    return '$decided/$total decididos';
  }

  @override
  String confJumpItemPage(int pageNumber) {
    return 'Pág. $pageNumber';
  }

  @override
  String confJumpItemPageWithChapter(int pageNumber, String chapterName) {
    return 'Pág. $pageNumber · $chapterName';
  }

  @override
  String get confDismissDialogTitle => '¿Cancelar?';

  @override
  String get confDismissDialogBody =>
      'Las selecciones no aplicadas se perderán. Se conservará la versión local.';

  @override
  String get confContinue => 'Continuar';

  @override
  String get confCancel => 'Cancelar';

  @override
  String get confModifiedJustNow => 'Ahora';

  @override
  String confModifiedMinutesAgo(int minutes) {
    return 'hace $minutes min';
  }

  @override
  String confModifiedHoursAgo(num hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'hace $hours horas',
      one: 'hace $hours hora',
    );
    return '$_temp0';
  }

  @override
  String get confDeletePage => 'Eliminar la página';

  @override
  String get confAsOnOtherDevice => 'Como en el otro dispositivo';

  @override
  String get symNewLibraryTitle => 'Nueva biblioteca';

  @override
  String get symNewLibraryHint => 'Introduce el nombre de la biblioteca';

  @override
  String get symRenameLibraryTitle => 'Renombrar biblioteca';

  @override
  String get symNewNameHint => 'Nuevo nombre';

  @override
  String get symDeleteLibraryTitle => 'Eliminar biblioteca';

  @override
  String symDeleteLibraryConfirm(String name) {
    return '¿Eliminar \"$name\" y todos sus símbolos?';
  }

  @override
  String get symCancel => 'Cancelar';

  @override
  String get symDelete => 'Eliminar';

  @override
  String get symRenameSymbolTitle => 'Renombrar símbolo';

  @override
  String get symPanelTitle => 'Bibliotecas de símbolos';

  @override
  String get symNoLibraries => 'Ninguna biblioteca';

  @override
  String get symNew => 'Nueva';

  @override
  String get symSelectLibrary => 'Selecciona una biblioteca';

  @override
  String get symNoSymbolsHint =>
      'Ningún símbolo\nSelecciona elementos con el lazo y pulsa ✚';

  @override
  String get symLassoSaveHint =>
      'Selecciona elementos con el lazo → ✚ para guardar en la biblioteca activa';

  @override
  String get symRename => 'Renombrar';

  @override
  String get symInsert => 'Insertar';

  @override
  String get symOk => 'OK';

  @override
  String get rcbBannerTitle => 'Cambios desde otro dispositivo';

  @override
  String get rcbSeeDetails => 'Ver detalles';

  @override
  String get rcbDismiss => 'Ignorar';

  @override
  String get rcbIncomingChanges => 'Cambios entrantes';

  @override
  String get rcbTapPageHint => 'Toca una página para aplicar e ir allí';

  @override
  String rcbNewImagesCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imágenes nuevas',
      one: '1 imagen nueva',
    );
    return '$_temp0';
  }

  @override
  String get rcbKeepMine => 'Mantener los míos';

  @override
  String get rcbApplyAll => 'Aplicar todo';

  @override
  String get rcbBadgeNew => 'NUEVA';

  @override
  String get rcbBadgeModified => 'MODIFICADA';

  @override
  String rcbPageTitle(int pageNumber) {
    return 'Página $pageNumber';
  }

  @override
  String get rcbContentUpdated => 'Contenido actualizado';

  @override
  String rcbSummaryModifiedPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count págs. modificadas',
      one: '$count pág. modificada',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryNewPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nuevas',
      one: '$count nueva',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryImages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imágenes',
      one: '$count imagen',
    );
    return '$_temp0';
  }

  @override
  String get rcbChangesDetected => 'Cambios detectados';

  @override
  String get nbUntitled => 'Sin título';

  @override
  String get nbDefaultChapterTitle => 'Capítulo 1';

  @override
  String get nbOpeningNotebook => 'Abriendo cuaderno…';

  @override
  String get nbDownloadingNotebook => 'Descargando cuaderno…';

  @override
  String get nbNotOnDeviceYet => 'Aún no está en este dispositivo.';

  @override
  String get nbNoLocalCopyOffline =>
      'No hay una copia local de este cuaderno y no estás conectado a un servidor para descargarlo.';

  @override
  String get nbServerDown =>
      'El servidor no responde, así que este cuaderno no se puede descargar ahora. Inténtalo de nuevo cuando vuelva.';

  @override
  String nbHalfUploaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas de este cuaderno aún no se han subido',
      one: 'Una página de este cuaderno aún no se ha subido',
    );
    return '$_temp0. Ábrelo en el dispositivo donde lo escribiste y deja que termine.';
  }

  @override
  String nbOpenFailed(String error) {
    return 'No se pudo abrir: $error';
  }

  @override
  String get nbSortModifiedDesc => 'Modificados (más recientes)';

  @override
  String get nbSortModifiedAsc => 'Modificados (menos recientes)';

  @override
  String get nbSortTitleAsc => 'Título A→Z';

  @override
  String get nbSortTitleDesc => 'Título Z→A';

  @override
  String get nbSortCreatedDesc => 'Creados (más recientes)';

  @override
  String get nbSortCreatedAsc => 'Creados (menos recientes)';

  @override
  String get nbSortColorGroup => 'Color de portada';

  @override
  String cvFormatTooNew(int fileVersion, int supportedVersion) {
    return 'Este cuaderno usa un formato más reciente (v$fileVersion, compatible: v$supportedVersion). Actualiza AbelNotes para abrirlo.';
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
  String get chromeLabelHighlighter => 'Resaltador';

  @override
  String get chromeLabelLaser => 'Láser';

  @override
  String get importSourceTitle => 'Importar en la biblioteca';

  @override
  String get importSourceNotebook => 'Cuaderno .abelnote';

  @override
  String get importSourceObsidian => 'Vault de Obsidian';

  @override
  String get importSourceObsidianHint => 'Carpeta con archivos Markdown';

  @override
  String get importSourceNotion => 'Export de Notion';

  @override
  String get importSourceNotionHint => 'Archivo .zip (Markdown y CSV)';

  @override
  String get importPhaseScanning => 'Analizando origen…';

  @override
  String importPhaseParsing(int current, int total) {
    return 'Leyendo archivo $current de $total';
  }

  @override
  String importPhasePaginating(int current, int total) {
    return 'Maquetando capítulo $current de $total';
  }

  @override
  String get importPhasePackaging => 'Creando cuaderno…';

  @override
  String get importCancel => 'Cancelar';

  @override
  String get importCancelled => 'Importación cancelada';

  @override
  String importReportTitle(int count) {
    return '$count avisos durante la importación';
  }

  @override
  String get importReportCopy => 'Copiar';

  @override
  String get importReportClose => 'Cerrar';

  @override
  String get importSourceOneNote => 'Archivo OneNote';

  @override
  String get importSourceOneNoteHint => 'Sección .one o cuaderno .onetoc2';

  @override
  String get importSourceSamsung => 'Archivo de Samsung Notes';

  @override
  String get importSourceSamsungHint =>
      'Nota .sdocx (en Samsung Notes: Guardar como archivo)';

  @override
  String get importSourceSquid => 'Archivo(s) de Squid Notes';

  @override
  String get importSourceSquidHint =>
      'Notas .squidnote, elige varias a la vez; añade notes.manifest para conservar las carpetas como etiquetas';

  @override
  String get libImportInviteTitle => '¿Tienes notas en otra app?';

  @override
  String get libImportInviteBody =>
      'Tráelas aquí. Los originales quedan como están.';

  @override
  String get libImportInviteLater => 'Ahora no';

  @override
  String get setOpenSourceLicenses => 'Licencias open source';

  @override
  String get setOpenSourceLicensesSub =>
      'Componentes de terceros incluidos en la app';

  @override
  String get csBackToContent => 'Volver al contenido';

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
  String get qlTrashDeletedNow => 'Eliminado ahora mismo';

  @override
  String qlTrashDeletedMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminado hace $count minutos',
      one: 'Eliminado hace $count minuto',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminado hace $count horas',
      one: 'Eliminado hace $count hora',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminado hace $count días',
      one: 'Eliminado hace $count día',
    );
    return '$_temp0';
  }

  @override
  String get qlAdvancedLocalOnly =>
      'Estas herramientas de recuperación solo se aplican cuando hay un servidor o Google Drive conectado.';

  @override
  String get qlNameRequired => 'Introduce un nombre';

  @override
  String get qlDuplicate => 'Duplicar';

  @override
  String qlDuplicateTitle(String title) {
    return '$title (copia)';
  }

  @override
  String get qlDuplicated => 'Cuaderno duplicado';

  @override
  String get qlDuplicateNoLocalCopy =>
      'Este cuaderno no está en este dispositivo. Ábrelo una vez para descargarlo y luego duplícalo.';

  @override
  String get qlDeleteOrphanBody =>
      'No queda ninguna copia de este cuaderno en este dispositivo, así que no se podrá restaurar. Se quitará de la biblioteca.';

  @override
  String get qlDeletedNoTrash =>
      'Quitado. No había ninguna copia en este dispositivo, así que nada fue a la papelera.';

  @override
  String get qlDeleteNeedsCopy =>
      'Este cuaderno no está en este dispositivo y no se pudo descargar para guardarlo en la papelera. No se ha eliminado nada: inténtalo de nuevo cuando estés conectado.';

  @override
  String get qlOpenCorrupt =>
      'Los datos de este cuaderno están dañados y no se pueden abrir.';

  @override
  String qlSearchNoResults(String query) {
    return 'Ningún cuaderno coincide con «$query».';
  }

  @override
  String get qcMouseSelectHint =>
      'El ratón selecciona mientras hay un lápiz activo. Activa el dibujo con ratón para dibujar con él.';

  @override
  String get qcMouseDrawEnable => 'Dibujar con ratón';

  @override
  String qiIssueRemoteImage(String arg) {
    return 'Imagen remota no descargada: $arg';
  }

  @override
  String qiIssueImageNotFound(String arg) {
    return 'Imagen no encontrada: $arg';
  }

  @override
  String qiIssueImageUnreadable(String arg) {
    return 'No se pudo leer la imagen: $arg';
  }

  @override
  String qiIssueAttachmentUnsupported(String arg) {
    return 'Adjunto no compatible (solo imágenes): $arg';
  }

  @override
  String qiIssueAttachmentTooLarge(String arg) {
    return 'Adjunto demasiado grande, omitido: $arg';
  }

  @override
  String qiIssueEmbedUnsupported(String arg) {
    return 'Archivo incrustado no importado (solo imágenes y notas): $arg';
  }

  @override
  String qiIssueNoteEmbedNotFound(String arg) {
    return 'Nota incrustada no encontrada: $arg';
  }

  @override
  String qiIssueNoteEmbedSkipped(String arg) {
    return 'Nota incrustada no expandida (circular o demasiado anidada): $arg';
  }

  @override
  String get qiIssueFileUnreadable => 'No se pudo leer el archivo';

  @override
  String qiIssueFileTooLarge(int count) {
    return 'Archivo demasiado grande ($count MB), omitido';
  }

  @override
  String get qiIssueEncodingFallback =>
      'El texto no era UTF-8 válido, se leyó como Latin-1';

  @override
  String get qiIssueCsvUnreadable => 'No se pudo leer la tabla';

  @override
  String qiIssueZipEntryTooLarge(int count) {
    return 'Elemento del archivo demasiado grande ($count MB), omitido';
  }

  @override
  String qiIssueZipTotalTooLarge(int count) {
    return 'El contenido del archivo supera $count MB, se omitieron los archivos restantes';
  }

  @override
  String qiIssueHiddenFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se omitieron $count notas en carpetas ocultas',
      one: 'Se omitió 1 nota en una carpeta oculta',
    );
    return '$_temp0';
  }

  @override
  String qiIssueTooManyChapters(int count) {
    return '$count capítulos: considera importar las subcarpetas por separado';
  }

  @override
  String qiIssuePagesTruncated(int count) {
    return 'Nota cortada tras $count páginas';
  }

  @override
  String qiIssueOneNoteSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos no compatibles omitidos',
      one: '1 elemento no compatible omitido',
    );
    return '$_temp0';
  }

  @override
  String get qiIssueSquidPageUnreadable => 'No se pudo leer una página';

  @override
  String get qiIssueSquidPdfUnavailable =>
      'No se pudo abrir el PDF, sus páginas quedan sobre papel en blanco';

  @override
  String get qiIssueSquidTemplateUnavailable =>
      'No se pudo dibujar la plantilla, sus páginas quedan sobre papel en blanco';

  @override
  String qiIssueSquidSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos no compatibles (formas) omitidos',
      one: '1 elemento no compatible (forma) omitido',
    );
    return '$_temp0';
  }

  @override
  String get qiErrNoMarkdown =>
      'No hay archivos Markdown (.md) en la carpeta elegida';

  @override
  String get qiErrNoNotionContent =>
      'El zip no contiene archivos .md ni .csv: usa una exportación de Notion «Markdown y CSV»';

  @override
  String get qiErrNothingImportable => 'No se encontró nada importable';

  @override
  String get qiErrZipUnreadable =>
      'El archivo zip está dañado o no es un archivo válido';

  @override
  String get qiErrNoOneNotePages =>
      'No hay páginas importables en este archivo';

  @override
  String get qiErrUnexpected => 'error inesperado';

  @override
  String qiOneNoteSection(int n) {
    return 'Sección $n';
  }

  @override
  String get qiOneNotePage => 'Página';

  @override
  String get qiPdfNotPdf => 'Este archivo no es un PDF válido';

  @override
  String get qiPdfCorrupt =>
      'Este PDF está dañado o incompleto y no se puede leer';

  @override
  String get qiPdfEmpty => 'Este PDF no tiene páginas';

  @override
  String get qiPdfUnsupported =>
      'Este PDF usa una protección o función no compatible';

  @override
  String get qiPdfPasswordCancelled =>
      'Importación cancelada: no se indicó contraseña';

  @override
  String get qiPdfImportFailed => 'No se pudo importar el PDF';

  @override
  String get qiPdfPasswordTitle => 'PDF protegido con contraseña';

  @override
  String get qiPdfPasswordBody =>
      'Introduce la contraseña para importar este PDF.';

  @override
  String get qiPdfPasswordHint => 'Contraseña';

  @override
  String get qiPdfPasswordWrong => 'Contraseña incorrecta, inténtalo de nuevo';

  @override
  String get qiPdfPasswordOpen => 'Abrir';

  @override
  String qiPdfPageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'El PDF tiene $count páginas.',
      one: 'El PDF tiene 1 página.',
    );
    return '$_temp0';
  }

  @override
  String qiPdfStartOutOfRange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'El PDF tiene $count páginas. El inicio está fuera de rango.',
      one: 'El PDF tiene 1 página. El inicio está fuera de rango.',
    );
    return '$_temp0';
  }

  @override
  String get qsReauthBanner =>
      'El servidor ya no acepta tu inicio de sesión. Tus cambios están a salvo en este dispositivo y se sincronizarán cuando vuelvas a iniciar sesión.';

  @override
  String get qsDriveReauthBanner =>
      'Google Drive te pide que vuelvas a iniciar sesión. Tus cambios están a salvo en este dispositivo y se sincronizan en cuanto lo hagas.';

  @override
  String get qsBrowserStorageFull =>
      'Este navegador ya no tiene espacio para guardar: tus últimos cambios podrían perderse al recargar la página. Exporta tus cuadernos o libera espacio.';

  @override
  String get qsReauthAction => 'Iniciar sesión de nuevo';

  @override
  String qsDeletedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count cuadernos se eliminaron en otro dispositivo. Tus copias se quedan solo aquí.',
      one:
          '$count cuaderno se eliminó en otro dispositivo. Tu copia se queda solo aquí.',
    );
    return '$_temp0';
  }

  @override
  String get qsDeletedElsewhereHint =>
      'Mantén pulsado un cuaderno y elige \"Volver a sincronizar este cuaderno\" para subirlo de nuevo.';

  @override
  String get qsRefreshTooltip => 'Actualizar desde el servidor';

  @override
  String get qsResumeSyncPending =>
      'Servidor no accesible. Este cuaderno se subirá en cuanto vuelva a estarlo.';

  @override
  String get qsResumeSyncUploaded =>
      'Subido. Este cuaderno vuelve a sincronizarse.';

  @override
  String get qsNoServerConnected => 'No hay ningún servidor conectado.';

  @override
  String get qsLoginWrongCredentials =>
      'El servidor rechazó el usuario o la contraseña.';

  @override
  String get qsLoginNotAServer =>
      'No se encontró ningún servidor Nextcloud o WebDAV en esta dirección. Revisa la URL.';

  @override
  String get qsLoginUnreachable =>
      'No se puede acceder al servidor. Revisa la dirección y tu conexión.';

  @override
  String get qsLoginThrottled =>
      'Demasiados intentos. El servidor pide esperar un poco antes de reintentar.';

  @override
  String get qsLoginServerError =>
      'El servidor devolvió un error. Inténtalo más tarde.';

  @override
  String get quPenNoMonitor => 'No se encontró ningún monitor activo.';

  @override
  String get quPenNoDevice => 'No se encontró ningún dispositivo de lápiz.';

  @override
  String get quPenBadGeometry => 'Geometría del escritorio no válida.';

  @override
  String quPenToolMissing(String tool) {
    return '$tool no encontrado.';
  }

  @override
  String quPenToolFailed(String tool) {
    return '$tool falló.';
  }

  @override
  String get quDiffStrokes => 'Trazos';

  @override
  String get quDiffImages => 'Imágenes';

  @override
  String get quDiffShapes => 'Formas';

  @override
  String get quDiffTexts => 'Textos';

  @override
  String get quDefaultChapter => 'Capítulo 1';

  @override
  String qtNeedsOpenToUpload(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuadernos también cambiaron en otro lugar: $names',
      one: '«$names» también cambió en otro lugar',
    );
    return '$_temp0';
  }

  @override
  String get qtNeedsOpenToUploadHint =>
      'Abre para combinar y subir tus cambios.';

  @override
  String get qtResumeSyncNeedsOpen =>
      'Este cuaderno vuelve a sincronizarse. Ábrelo para combinar los cambios hechos en otro dispositivo.';

  @override
  String libImportSuccessMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuadernos importados',
      one: '$count cuaderno importado',
    );
    return '$_temp0';
  }

  @override
  String libImportBatchSummary(int imported, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: '$imported cuadernos importados',
      one: '1 cuaderno importado',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '$failed archivos con error',
      one: '1 archivo con error',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get pgtTitlePages => 'Páginas';

  @override
  String pgtEyebrow(String notebook, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return '$notebook · $_temp0';
  }

  @override
  String get pgtSelect => 'Seleccionar';

  @override
  String get pgtSelectPages => 'Seleccionar páginas';

  @override
  String get pgtAll => 'Todas';

  @override
  String get pgtNone => 'Ninguna';

  @override
  String get pgtDone => 'Listo';

  @override
  String get pgtNoChapter => 'Sin capítulo';

  @override
  String get pgtCopy => 'Copiar';

  @override
  String get pgtMove => 'Mover';

  @override
  String get pgtTagMoving => 'moviendo';

  @override
  String get pgtHintPlaceMove =>
      'Toca una página para colocarlas después de ella, o su borde izquierdo para colocarlas antes. Nada cambia hasta que confirmes.';

  @override
  String get pgtHintPlaceCopy =>
      'Toca una página para pegar después de ella, o su borde izquierdo para pegar antes.';

  @override
  String get pgtMoveHere => 'Mover aquí';

  @override
  String get pgtPasteHere => 'Pegar aquí';

  @override
  String get pgtMoveShort => 'Mover';

  @override
  String get pgtPasteShort => 'Pegar';

  @override
  String pgtPasteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'Pegar $_temp0';
  }

  @override
  String pgtPasteCountShort(int count) {
    return 'Pegar $count';
  }

  @override
  String get pgtThisNotebook => 'Este cuaderno';

  @override
  String get pgtAnotherNotebook => 'Otro cuaderno…';

  @override
  String pgtMoveToNb(String notebook) {
    return 'Mover a $notebook';
  }

  @override
  String pgtPasteIntoNb(String notebook) {
    return 'Pegar en $notebook';
  }

  @override
  String get pgtPosStart => 'Al principio';

  @override
  String pgtPosAfter(int page) {
    return 'Después de la página $page';
  }

  @override
  String get pgtPosEnd => 'Al final';

  @override
  String pgtPosChapterEnd(String chapter) {
    return 'Final de $chapter';
  }

  @override
  String get pgtChapterMenuHead => 'Capítulo para las páginas';

  @override
  String pgtTrayMoving(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas · moviendo',
      one: '1 página · moviendo',
    );
    return '$_temp0';
  }

  @override
  String pgtTrayCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas · copiadas',
      one: '1 página · copiada',
    );
    return '$_temp0';
  }

  @override
  String get pgtSavedShort => 'Guardado';

  @override
  String get pgtSavedLong =>
      'Guardado en este dispositivo. Sigue ahí al cerrar la app.';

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
    return 'de $notebook › varios capítulos';
  }

  @override
  String pgtSourceDeleted(String notebook) {
    return '$notebook se eliminó, estas páginas ahora son una copia';
  }

  @override
  String get pgtTrayOptions => 'Opciones de la bandeja de páginas';

  @override
  String get pgtCancelMove => 'Cancelar el movimiento';

  @override
  String get pgtCancelMoveHint => 'Las páginas nunca se quitaron';

  @override
  String get pgtClearTray => 'Vaciar la bandeja';

  @override
  String get pgtChooseWhere => 'Elegir dónde, en Páginas';

  @override
  String get pgtChooseWhereHint =>
      'Abre las páginas de este cuaderno con la bandeja lista';

  @override
  String pgtOpenSource(String notebook) {
    return 'Abrir $notebook';
  }

  @override
  String get pgtOpenSourceHint => 'De dónde vienen estas páginas';

  @override
  String get pgtUndo => 'Deshacer';

  @override
  String get pgtShow => 'Mostrar';

  @override
  String pgtChooserTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'Mover $_temp0 a…';
  }

  @override
  String get pgtRecent => 'Recientes';

  @override
  String get pgtChooserEmpty => 'No hay otros cuadernos en este dispositivo.';

  @override
  String get pgtBrowseLibrary => 'Explorar la biblioteca';

  @override
  String pgtNbPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return '$_temp0';
  }

  @override
  String pgtNbChapters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capítulos',
      one: '1 capítulo',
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
      other: '$count páginas',
      one: '1 página',
    );
    return 'Elige un cuaderno al que mover $_temp0. Toca una portada o usa su menú …';
  }

  @override
  String pgtLibHintPaste(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'Elige un cuaderno donde pegar $_temp0. Toca una portada o usa su menú …';
  }

  @override
  String pgtBadgeMoving(int count) {
    return '$count moviendo';
  }

  @override
  String pgtCardMoveHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'Mover aquí $_temp0';
  }

  @override
  String pgtCardPasteHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return 'Pegar aquí $_temp0';
  }

  @override
  String get pgtWhereStart => 'al principio';

  @override
  String pgtWhereAfter(int page) {
    return 'después de la página $page';
  }

  @override
  String get pgtWhereEnd => 'al final';

  @override
  String pgtWhereChapterEnd(String chapter) {
    return 'al final de $chapter';
  }

  @override
  String pgtToastCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas copiadas. Abre un cuaderno para pegar.',
      one: '1 página copiada. Abre un cuaderno para pegar.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastCopiedSkipped(int count, int skipped) {
    return 'Copiadas $count páginas; se omitieron $skipped aún sin cargar.';
  }

  @override
  String pgtToastMoveReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count páginas listas para mover. Nada cambia hasta que confirmes.',
      one: '1 página lista para mover. Nada cambia hasta que confirmes.',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoveReadySkipped(int count, int skipped) {
    return '$count páginas listas para mover; se omitieron $skipped aún sin cargar. Nada cambia hasta que confirmes.';
  }

  @override
  String pgtToastMoveCancelled(int count, String notebook) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Movimiento cancelado. $count páginas siguen en $notebook.',
      one: 'Movimiento cancelado. 1 página sigue en $notebook.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastTrayCleared => 'Bandeja vaciada';

  @override
  String pgtToastPasted(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pegadas $count páginas en $notebook, $where',
      one: 'Pegada 1 página en $notebook, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoved(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Movidas $count páginas a $notebook, $where',
      one: 'Movida 1 página a $notebook, $where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastDuplicated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas duplicadas',
      one: '1 página duplicada',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndone => 'Deshecho';

  @override
  String pgtToastTooMany(int max) {
    return 'La bandeja admite hasta $max páginas. Selecciona menos.';
  }

  @override
  String get pgtToastNothing =>
      'Estas páginas aún no están listas (se están cargando). Inténtalo de nuevo en un momento.';

  @override
  String get pgtToastTrayNotSaved =>
      'No se pudo guardar la bandeja en este dispositivo. Se perderá al cerrar la app.';

  @override
  String get pgtToastPagesGone => 'Esas páginas ya no están en este cuaderno.';

  @override
  String get pgtToastTrayDamaged =>
      'La bandeja guardada está incompleta, no se pegó nada.';

  @override
  String get pgtToastDestFailed =>
      'No se pudieron guardar las páginas pegadas. No se cambió nada.';

  @override
  String get pgtToastDestUnavailable =>
      'Ese cuaderno no se puede editar ahora. No se cambió nada.';

  @override
  String pgtToastSourceFailed(String notebook) {
    return 'Las páginas se añadieron, pero no se pudieron quitar de $notebook. Están en ambos cuadernos; la bandeja ahora es una copia.';
  }

  @override
  String pgtToastMoveResumed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se completó el movimiento interrumpido de $count páginas.',
      one: 'Se completó el movimiento interrumpido de 1 página.',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndoFailed =>
      'No se pudo deshacer. Revisa ambos cuadernos.';

  @override
  String get csTapUndone => 'Deshecho';

  @override
  String get csTapRedone => 'Rehecho';

  @override
  String get setSectionModules => 'Módulos';

  @override
  String get setModulesIntro =>
      'Funciones opcionales. Una función desactivada no ocupa memoria y las páginas que la usaron se quedan como están.';

  @override
  String get modStatusReady => 'Listo';

  @override
  String get modStatusLoading => 'Cargando…';

  @override
  String get modStatusUnavailable => 'Modelo no instalado';

  @override
  String get modStatusDisabled => 'Desactivado';

  @override
  String modMeta(String version, String license) {
    return 'Versión $version · licencia $license';
  }

  @override
  String modAssetLicense(String license) {
    return 'Modelo: $license';
  }

  @override
  String get modBeta => 'Beta';

  @override
  String get modBetaHint => 'Gratis mientras está en pruebas';

  @override
  String get modOnDevice =>
      'Un modelo pequeño que se ejecuta en tu dispositivo. No se envía nada.';

  @override
  String get modCircuitsName => 'Reconocimiento de circuitos';

  @override
  String get modCircuitsDesc =>
      'Reconoce el circuito dibujado a mano seleccionado y lo vuelve a dibujar con símbolos y cables limpios. Revisa el resultado: algún componente puede salir mal.';

  @override
  String get modMathInkName => 'Reconocimiento de fórmulas';

  @override
  String get modMathInkDesc =>
      'Reconoce la fórmula manuscrita seleccionada y la convierte en LaTeX editable. Revisa el resultado: algún símbolo puede salir mal.';

  @override
  String get modTextInkName => 'Escritura a mano a texto';

  @override
  String get modTextInkDesc =>
      'Convierte la escritura a mano seleccionada en texto escrito, y sus fórmulas en LaTeX. Solo alfabeto latino. Revisa el resultado: alguna palabra puede salir mal.';

  @override
  String get csRecognizeMathFailed => 'No se reconoció ninguna fórmula';

  @override
  String get mathEditTitle => 'Editar fórmula';

  @override
  String get mathCopyLatex => 'Copiar LaTeX';

  @override
  String get mathLatexCopied => 'LaTeX copiado';

  @override
  String get mathEditHint => 'Código LaTeX';

  @override
  String get mathEditInvalid => 'Fórmula no válida';

  @override
  String get csRecognizeCircuit => 'Reconocer circuito';

  @override
  String get csRecognizeCircuitFailed => 'No se reconoció ningún circuito';

  @override
  String get csRecognizeBusy => 'Reconociendo…';

  @override
  String get csRecognizeModelMissing => 'Modelo de reconocimiento no cargado';

  @override
  String get csRecognizeNoInk => 'No hay trazos en la selección';

  @override
  String get csRecognizeError => 'Error de reconocimiento';

  @override
  String get csRecognizeImageMissing => 'Imagen aún no cargada';

  @override
  String get csRecognize => 'Reconocer';

  @override
  String get csRecognizedAsFormula => 'Reconocido como fórmula';

  @override
  String get csRecognizedAsText => 'Reconocido como texto';

  @override
  String get csRecognizedAsCircuit => 'Reconocido como circuito';

  @override
  String get csRecognizeChange => 'Cambiar';

  @override
  String get csRecognizeAs => 'Reconocer como';

  @override
  String get csRecognizeAsFormula => 'Fórmula';

  @override
  String get csRecognizeAsCircuit => 'Circuito';

  @override
  String get csRecognizeAsText => 'Texto';

  @override
  String get csRecognizeDrawing => 'Parece un dibujo: nada que reconocer';

  @override
  String csRecognizeModuleOff(String module) {
    return '$module está desactivado: actívalo en Ajustes > Módulos';
  }

  @override
  String get imgConvertToInk => 'Convertir en trazos';

  @override
  String get csPhotoInkBusy => 'Leyendo la escritura…';

  @override
  String get csPhotoInkFailed => 'No se encontró escritura en la imagen';

  @override
  String shareImportTitle(String name) {
    return 'Importar $name';
  }

  @override
  String shareImportTitleMany(int count) {
    return 'Importar $count archivos';
  }

  @override
  String get shareImportNewNotebookHint =>
      'Cada página del PDF se convierte en una página';

  @override
  String get shareImportAddTo => 'Añadir a un cuaderno';

  @override
  String get shareImportDefaultTitle => 'Importado';

  @override
  String shareImportWhere(String notebook) {
    return '¿Dónde en «$notebook»?';
  }

  @override
  String shareImportEndOf(String chapter) {
    return 'Al final de «$chapter»';
  }

  @override
  String get shareImportNewChapterHint => 'Después del último capítulo';

  @override
  String get shareImportAtEnd => 'Al final del cuaderno';

  @override
  String get csOpenBeside => 'Abrir al lado';

  @override
  String get csOpenBesideSub => 'Consulta otro cuaderno mientras escribes';

  @override
  String get csCloseBeside => 'Cerrar el cuaderno del lado';

  @override
  String get refPickTitle => 'Cuaderno para abrir al lado';

  @override
  String get refNoOthers => 'No hay otros cuadernos.';

  @override
  String get refLoadFailed =>
      'No se pudo abrir este cuaderno. Si no está en este dispositivo, necesitas conexión.';

  @override
  String get refZoomIn => 'Ampliar';

  @override
  String get refZoomOut => 'Reducir';

  @override
  String get refSwapSides => 'Intercambiar lados';

  @override
  String get winMirrorBanner =>
      'Solo lectura: este cuaderno también está abierto en la otra ventana. Se actualiza solo.';

  @override
  String get winOpenElsewhere =>
      'Este cuaderno está abierto en otra ventana. Ciérralo allí e inténtalo de nuevo.';

  @override
  String get winOpenNewWindow => 'Abrir en una ventana nueva';

  @override
  String get winOpenNewWindowSub =>
      'Lee una página en otra pantalla mientras escribes aquí';

  @override
  String get libDropHint => 'Suelta para importar';

  @override
  String get libDropUnsupported =>
      'Estos archivos no se pueden importar. Prueba con PDF, imágenes, cuadernos, OneNote, Notion o una carpeta de Obsidian.';

  @override
  String get csDropHint => 'Suelta para insertar aquí';

  @override
  String get csDropUnsupported =>
      'Aquí solo se pueden insertar imágenes y PDF.';

  @override
  String get donScreenTitle => 'Muestras para donar';

  @override
  String get donScreenIntro =>
      'Toca una muestra para corregirla o descartarla si no coincide con lo que escribiste. Nada sale de este navegador hasta que pulsas Enviar: las apps de AbelNotes nunca envían escritura, solo esta página.';

  @override
  String get donPrivacy => 'Política de privacidad';

  @override
  String get donSentHeader => 'Tus donaciones';

  @override
  String donAcceptedTotal(int count) {
    return 'Muestras aceptadas: $count';
  }

  @override
  String get donKeepCode =>
      'Guarda tus códigos de recibo: sin ellos no se puede encontrar, consultar ni borrar una donación.';

  @override
  String donConsentGiven(String date) {
    return 'Consentimiento dado el $date.';
  }

  @override
  String donConsentGivenRepublish(String date) {
    return 'Consentimiento dado el $date, incluida la publicación en un dataset.';
  }

  @override
  String get donWithdraw => 'Retirar';

  @override
  String donWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Consentimiento retirado y $count donaciones borradas.',
      one: 'Consentimiento retirado y 1 donación borrada.',
      zero: 'Consentimiento retirado.',
    );
    return '$_temp0';
  }

  @override
  String donWithdrawFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Consentimiento retirado, pero $count donaciones aún no se han podido borrar. Vuelve a intentarlo con sus botones Borrar.',
      one:
          'Consentimiento retirado, pero 1 donación aún no se ha podido borrar. Vuelve a intentarlo con su botón Borrar.',
    );
    return '$_temp0';
  }

  @override
  String get donWithdrawTitle => '¿Retirar el consentimiento?';

  @override
  String get donWithdrawBody =>
      'Cada donación de esta lista se borra del almacenamiento y de los próximos entrenamientos. Un modelo ya entrenado con ellas se queda como está. Antes del próximo envío se te volverá a pedir el consentimiento.';

  @override
  String donQueueSummary(int toReview, int reviewed) {
    return 'Por revisar: $toReview · Revisadas: $reviewed';
  }

  @override
  String donSendCount(int count) {
    return 'Enviar ($count)';
  }

  @override
  String donSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count muestras enviadas',
      one: '1 muestra enviada',
    );
    return '$_temp0';
  }

  @override
  String get donDeleteTitle => '¿Borrar esta donación?';

  @override
  String get donDeleteBody =>
      'Sus muestras se eliminan del archivo y de los próximos entrenamientos. Un modelo ya entrenado con ellas se queda como está.';

  @override
  String get donDelete => 'Borrar';

  @override
  String get donDeleted => 'Donación borrada';

  @override
  String donParts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count componentes',
      one: '1 componente',
    );
    return '$_temp0';
  }

  @override
  String get donReviewed => 'Revisada';

  @override
  String get donToReviewShort => 'Por revisar';

  @override
  String donStatusAccepted(int count) {
    return '$count aceptadas';
  }

  @override
  String get donStatusRejected => 'no aceptada';

  @override
  String get donStatusInReview => 'en revisión';

  @override
  String donSamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count muestras',
      one: '1 muestra',
    );
    return '$_temp0';
  }

  @override
  String get donCopyCode => 'Copiar código';

  @override
  String get donCodeCopied => 'Código copiado';

  @override
  String get donErrOffline =>
      'No se pudo conectar con el servidor. Inténtalo más tarde.';

  @override
  String get donErrBusy =>
      'Demasiados envíos ahora mismo. Inténtalo en un minuto.';

  @override
  String get donErrFull => 'Se alcanzó el límite de hoy. Inténtalo mañana.';

  @override
  String get donErrRefused => 'El servidor rechazó las muestras.';

  @override
  String get donErrNotFound => 'Donación no encontrada.';

  @override
  String get donErrServer => 'Error del servidor. Inténtalo más tarde.';

  @override
  String get donConsentTitle => 'Antes de enviar';

  @override
  String get donConsentWhat =>
      'Qué se envía: los trazos de cada muestra (posiciones, tiempos relativos y presión) y lo que representa (los componentes del circuito o la fórmula). Ninguna cuenta, nombre ni identificador del dispositivo, y nada de tus apuntes.';

  @override
  String get donConsentWhy =>
      'AbelNotes los usa para entrenar y evaluar su reconocimiento en el dispositivo, para que aprenda una escritura como la tuya. No se hacen públicos salvo que marques la última casilla. No escribas firmas, nombres ni nada que te identifique a ti o a otras personas.';

  @override
  String get donConsentReceipt =>
      'Cada envío da un código de recibo, guardado en este navegador: con él puedes borrar la donación cuando quieras. Retirar el consentimiento aquí borra todas las donaciones de la lista.';

  @override
  String get donConsentController =>
      'Quién es responsable de estos datos, cuánto tiempo se conservan y cuáles son tus derechos: consulta la política de privacidad.';

  @override
  String get donConsentTrain =>
      'Acepto que AbelNotes use estas muestras para entrenar sus modelos de reconocimiento.';

  @override
  String get donConsentAge =>
      'Tengo al menos 16 años y la edad para dar mi consentimiento donde vivo (18 en India).';

  @override
  String get donConsentRepublish =>
      'AbelNotes también puede publicarlas en un dataset (opcional).';

  @override
  String get donConsentRepublishNote =>
      'Una vez publicado un dataset, las copias que otros hayan hecho no se pueden recuperar: retirar el consentimiento solo detiene las publicaciones futuras.';

  @override
  String get donReviewTitle => 'Revisar muestra';

  @override
  String get donReset => 'Restablecer';

  @override
  String get donNoParts =>
      'No queda ningún componente. Descarta la muestra, o añade un componente arrastrando un recuadro.';

  @override
  String get donReviewHint =>
      'Toca un componente para corregirlo o quitarlo. Arrastra un recuadro alrededor de un componente que falte para añadirlo. Pellizca o usa la rueda para ampliar.';

  @override
  String get donDiscard => 'Descartar';

  @override
  String get donMarkReviewed => 'Es correcta';

  @override
  String get donPickSymbol => '¿Qué componente es?';

  @override
  String get donRemovePart => 'Quitar este componente';

  @override
  String get donFitView => 'Ajustar a la vista';

  @override
  String get symResistor => 'Resistencia';

  @override
  String get symCapacitor => 'Condensador';

  @override
  String get symCapacitorPolarized => 'Condensador polarizado';

  @override
  String get symInductor => 'Bobina';

  @override
  String get symDiode => 'Diodo';

  @override
  String get symVoltageDc => 'Fuente de tensión continua';

  @override
  String get symVoltageAc => 'Fuente de tensión alterna';

  @override
  String get symBattery => 'Batería';

  @override
  String get symCurrentSource => 'Fuente de corriente';

  @override
  String get symBjt => 'Transistor BJT';

  @override
  String get symFet => 'Transistor FET';

  @override
  String get symOpamp => 'Amplificador operacional';

  @override
  String get symIc => 'Circuito integrado';

  @override
  String get symTransformer => 'Transformador';

  @override
  String get symSwitch => 'Interruptor';

  @override
  String get symGnd => 'Tierra';

  @override
  String get symVss => 'Alimentación (VCC/VSS)';

  @override
  String get symJunction => 'Nodo';

  @override
  String get symCrossover => 'Cruce sin conexión';

  @override
  String get symTerminal => 'Terminal';

  @override
  String get symArrow => 'Flecha';

  @override
  String get symText => 'Texto';

  @override
  String get donEmptyGuided =>
      'Aún no hay muestras. Escribe algunas fórmulas o símbolos y aparecerán aquí.';

  @override
  String get donFormulaHintGuided =>
      'Escribiste esta fórmula a partir de una propuesta. Si escribiste otra cosa, corrige el LaTeX o descarta la muestra.';

  @override
  String get donLatexLabel => 'LaTeX';

  @override
  String get donLatexEmpty => 'Falta el LaTeX';

  @override
  String get donLatexTooLong => 'Demasiado largo: 1000 caracteres como máximo';

  @override
  String get donLatexNotAscii =>
      'Solo caracteres simples: usa comandos LaTeX en lugar de letras acentuadas o símbolos';

  @override
  String get donLatexInvalid =>
      'No es LaTeX válido: revisa las llaves y los comandos';

  @override
  String get donGuidedTitle => 'Escribe para AbelNotes';

  @override
  String get donGuidedIntro =>
      'Escribe lo que ves, como lo harías en tus apuntes, para que el reconocimiento de AbelNotes aprenda una escritura como la tuya. Las apps de AbelNotes nunca envían tu escritura: las donaciones salen solo de esta página. Las muestras se quedan en este navegador hasta que las revisas y pulsas Enviar.';

  @override
  String get donGuidedFormulas => 'Fórmulas';

  @override
  String get donGuidedCircuits => 'Símbolos de circuito';

  @override
  String get donGuidedWriteFormula => 'Escribe esta fórmula';

  @override
  String get donGuidedDrawSymbol => 'Dibuja solo el símbolo, con cables cortos';

  @override
  String get donGuidedWriteText => 'Escribe esta etiqueta';

  @override
  String get donGuidedPadHint =>
      'Escribe aquí con un lápiz, el dedo o el ratón';

  @override
  String get donGuidedUndo => 'Deshacer trazo';

  @override
  String get donGuidedClear => 'Borrar';

  @override
  String get donGuidedSkip => 'Saltar';

  @override
  String get donGuidedNext => 'Siguiente';

  @override
  String donGuidedReview(int count) {
    return 'Revisar y enviar ($count)';
  }

  @override
  String get donGuidedFull =>
      'La cola está llena: envía o descarta algunas muestras primero.';

  @override
  String get donGuidedTabTitle => 'Contribuir · AbelNotes';

  @override
  String get srchSection => 'En tus notas';

  @override
  String get srchLikely => 'Quizá aquí, letra poco clara';

  @override
  String srchHitsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count resultados en tus notas',
      one: '$count resultado en tus notas',
    );
    return '$_temp0';
  }

  @override
  String srchPageN(int page) {
    return 'Página $page';
  }

  @override
  String srchShowMore(int count) {
    return 'Mostrar $count más';
  }

  @override
  String get srchIndexing => 'Indexando notas…';

  @override
  String srchNoMatch(String query) {
    return 'Ninguna nota contiene «$query».';
  }

  @override
  String get findHint => 'Buscar en el cuaderno…';

  @override
  String get findInNotebook => 'Buscar en el cuaderno';

  @override
  String get findShort => 'Buscar';

  @override
  String get findInNotebookSub => 'Texto, fórmulas y PDF';

  @override
  String findCount(int current, int total) {
    return '$current de $total';
  }

  @override
  String get findNone => 'Sin resultados';

  @override
  String get findPrevious => 'Resultado anterior (Mayús+Intro)';

  @override
  String get findNext => 'Resultado siguiente (Intro)';

  @override
  String get findClose => 'Cerrar (Esc)';

  @override
  String get scanNotes => 'Escanear apuntes';

  @override
  String get scanNotesSub => 'Cámara o imagen, papel o pizarra';

  @override
  String get scanSearching => 'Buscando la hoja';

  @override
  String get scanHoldStill => 'No te muevas';

  @override
  String get scanTooDark => 'Demasiado oscuro: enciende la luz';

  @override
  String get scanGlare => 'Reflejo: inclina un poco el teléfono';

  @override
  String get scanReady => 'Hoja encontrada';

  @override
  String get scanReadyTap => 'Hoja encontrada: toca para capturar';

  @override
  String get scanBoardFills => 'La pizarra llena la vista: toca para capturar';

  @override
  String get scanPaper => 'Papel';

  @override
  String get scanBoard => 'Pizarra';

  @override
  String get scanAuto => 'Captura automática';

  @override
  String get scanAutoShort => 'Auto';

  @override
  String get scanAutoOn => 'sí';

  @override
  String get scanAutoOff => 'no';

  @override
  String get scanTorch => 'Luz';

  @override
  String get scanPickPicture => 'Elegir una imagen';

  @override
  String get scanCapture => 'Capturar';

  @override
  String get scanClose => 'Cerrar';

  @override
  String get scanCameraDenied =>
      'Se denegó el acceso a la cámara. Puedes permitirlo en los ajustes o elegir una imagen.';

  @override
  String get scanCameraMissing =>
      'No hay ninguna cámara disponible. Puedes elegir una imagen.';

  @override
  String get scanEdges => 'Bordes';

  @override
  String get scanResult => 'Resultado';

  @override
  String get scanDragCorners => 'Arrastra las esquinas a los bordes de la hoja';

  @override
  String get scanNoSheet =>
      'No se encontró ninguna hoja: arrastra las esquinas a sus bordes';

  @override
  String get scanWholePicture => 'Imagen completa';

  @override
  String get scanFindSheet => 'Buscar la hoja';

  @override
  String get scanRotate => 'Girar';

  @override
  String get scanLookScan => 'Escaneo';

  @override
  String get scanLookOriginal => 'Original';

  @override
  String get scanInsert => 'Insertar imagen';

  @override
  String get scanAsInk => 'Convertir en trazos';

  @override
  String get scanRetake => 'Repetir';

  @override
  String get scanNext => 'Siguiente';

  @override
  String get scanWorking => 'Enderezando la hoja…';

  @override
  String get scanReadFailed => 'No se pudo leer la imagen';

  @override
  String get qcHandHint =>
      'En modo Mano, los dedos mueven la página. Toca el lápiz para escribir con el dedo.';

  @override
  String get qcHandHintAction => 'Usar lápiz';

  @override
  String libDefaultNotebookTitle(int n) {
    return 'Cuaderno $n';
  }

  @override
  String get chromeFingerMovesTooltip => 'El dedo mueve la página';

  @override
  String get chromeFingerWritesTooltip => 'El dedo escribe';

  @override
  String get onbSubtitle => 'Fórmulas en LaTeX limpio, circuitos en esquemas.';

  @override
  String get onbStartWriting => 'Empezar a escribir';

  @override
  String get onbHaveCloud => '¿Ya tienes apuntes en la nube?';

  @override
  String get onbNextcloudPill => 'Nextcloud';

  @override
  String get libStarterNotebookTitle => 'Mi cuaderno';

  @override
  String get backupNudgeTitle =>
      'Pon tus apuntes a salvo: conecta Drive o Nextcloud';

  @override
  String get supportTitle => 'Apoya AbelNotes';

  @override
  String get supportNudge => '¿Te gusta AbelNotes?';

  @override
  String get supportNotNow => 'Ahora no';

  @override
  String get supportNudgeHint => 'Desde 3 \$ al mes, o una sola vez';

  @override
  String get supportUsesTitle => 'Qué cubre tu aportación';

  @override
  String get supportUseApple =>
      'La cuota anual de desarrollador de Apple, para publicar AbelNotes en iPad';

  @override
  String get supportUseServers => 'La web, la app web y sus servidores';

  @override
  String get supportUseTime => 'Tiempo para nuevas funciones y correcciones';

  @override
  String get supportNudgeOpen => 'Apoyar en GitHub';

  @override
  String get supportFactOpen => 'Código abierto';

  @override
  String get supportFactYours => 'Tus datos son tuyos';

  @override
  String get supportFactNoAds => 'Sin anuncios';

  @override
  String get supportNudgeBody =>
      'Es gratis y lo seguirá siendo. Un proyecto independiente, hecho en el tiempo libre: una pequeña aportación ayuda a seguir y a llevarlo al iPad.';

  @override
  String get supportAboutBody =>
      'Es gratis y lo seguirá siendo. Un proyecto independiente, hecho en el tiempo libre: una pequeña aportación ayuda a seguir.';

  @override
  String get supportThanks => '¡Gracias por apoyar AbelNotes!';

  @override
  String get setRateOnPlay => 'Valorar en Google Play';

  @override
  String get setRateOnPlaySub =>
      'Una reseña ayuda a otras personas a encontrar AbelNotes.';

  @override
  String get setRateOnPlayAction => 'Valorar';

  @override
  String get setAboutOfflineFoss =>
      'Funciona sin conexión; la sincronización con Nextcloud o WebDAV es opcional.';

  @override
  String get backupNudgeTitleFoss =>
      'Pon tus apuntes a salvo: conecta Nextcloud o WebDAV';

  @override
  String get qlAdvancedLocalOnlyFoss =>
      'Estas herramientas de recuperación solo se aplican cuando hay un servidor conectado.';

  @override
  String get qcStylusSwitched => 'Ahora el dedo mueve la página';

  @override
  String get qcStylusOnlyHint =>
      'El dedo mueve la página, solo escribe el stylus';

  @override
  String get qcStylusKeepFinger => 'Dibujar con el dedo';

  @override
  String get qcRecognizeHint =>
      'Rodea una fórmula o un circuito con el lazo y toca Reconocer.';

  @override
  String get csRecognizeNothingFound => 'No se reconoció nada en la selección.';

  @override
  String get syncLocalOnlyExplain =>
      'Guardado solo en este dispositivo. Conecta una nube en Ajustes para sincronizarlo.';

  @override
  String get syncKeptLocalExplain =>
      'Guardado solo en este dispositivo: la sincronización está desactivada para este cuaderno.';

  @override
  String get libNewNotebookSub => 'Páginas, como un cuaderno de papel';

  @override
  String get libNewSketchSub => 'Un lienzo sin límites';

  @override
  String get e2eTitle => 'Cifrado de extremo a extremo';

  @override
  String get e2eOffDesc =>
      'Desactivado. Quien gestiona tu servidor puede leer tus notas.';

  @override
  String get e2eOnDesc =>
      'Activado. Las notas se cifran en tus dispositivos antes de subirlas: solo los dispositivos con tu frase de contraseña pueden leerlas.';

  @override
  String get e2eCheckingDesc => 'Comprobando el servidor…';

  @override
  String get e2eLockedDesc =>
      'Esta biblioteca está cifrada. Desbloquéala en este dispositivo para sincronizar.';

  @override
  String e2eMigratingDesc(int done, int total) {
    return 'Cifrando la biblioteca: $done de $total archivos';
  }

  @override
  String e2eDisablingDesc(int done, int total) {
    return 'Quitando el cifrado: $done de $total archivos';
  }

  @override
  String get e2ePendingDesc => 'Cifrando la biblioteca…';

  @override
  String get e2ePassHint =>
      'Puedes seguir escribiendo. Si cierras la app, continuará donde se quedó cuando la vuelvas a abrir. La sincronización se reanuda al terminar.';

  @override
  String get e2ePassWaiting =>
      'En pausa: algunos archivos aún no se han podido copiar. Se vuelve a intentar automáticamente; no se pierde nada.';

  @override
  String get e2eMissingDesc =>
      'Esta biblioteca estaba cifrada, pero su archivo de claves ya no está en el servidor. La sincronización está en pausa para que nada se suba legible.';

  @override
  String get e2eMissingGo => 'Sincronizar sin cifrado';

  @override
  String get e2eMissingBody =>
      'Continúa solo si tú desactivaste el cifrado o borraste la biblioteca en el servidor. Tus notas se subirán de forma que el servidor pueda leerlas.';

  @override
  String get e2eShareNote =>
      'El cifrado está activado, pero este PDF seguirá siendo legible en tu servidor hasta que revoques el enlace.';

  @override
  String get e2eTrashTitle =>
      'La biblioteca está cifrada. Queda un paso para ti.';

  @override
  String get e2eTrashBody =>
      'Las copias antiguas legibles pueden seguir en la papelera del servidor (Nextcloud la conserva 30 días por defecto). Primero abre algunos cuadernos en otro dispositivo y después vacía la papelera del servidor: no se puede deshacer.';

  @override
  String get e2eTrashDone => 'Hecho, ocultar';

  @override
  String get e2eTurnOn => 'Activar';

  @override
  String get e2eUnlock => 'Desbloquear';

  @override
  String get e2eChangePassphrase => 'Cambiar frase de contraseña';

  @override
  String get e2eNewRecovery => 'Nueva clave de recuperación';

  @override
  String get e2eTurnOff => 'Desactivar';

  @override
  String get e2eForget => 'Olvidar en este dispositivo';

  @override
  String get e2eIntroTitle => '¿Cifrar tu biblioteca?';

  @override
  String get e2eIntroBody =>
      'Los cuadernos, imágenes, PDF y nombres de carpetas se cifran en tus dispositivos. El servidor solo guarda archivos que no puede leer.\n\nPrimero actualiza AbelNotes en todos tus dispositivos: las versiones anteriores no pueden abrir una biblioteca cifrada.\n\nSi pierdes la frase de contraseña y la clave de recuperación, nadie podrá recuperar tus notas del servidor.\n\nMientras dura, el servidor guarda las dos copias: necesita espacio libre para casi toda la biblioteca otra vez.';

  @override
  String get e2eContinue => 'Continuar';

  @override
  String get e2ePassphraseTitle => 'Elige una frase de contraseña';

  @override
  String get e2ePassphraseHint =>
      'Al menos 10 caracteres. Unas palabras sin relación funcionan bien.';

  @override
  String get e2ePassphrase => 'Frase de contraseña';

  @override
  String get e2ePassphraseRepeat => 'Repite la frase de contraseña';

  @override
  String get e2ePassphraseShort => 'Al menos 10 caracteres.';

  @override
  String get e2ePassphraseMismatch => 'Las dos frases son distintas.';

  @override
  String get e2eRecoveryTitle => 'Tu clave de recuperación';

  @override
  String get e2eRecoveryBody =>
      'Guárdala en un lugar seguro, lejos de este dispositivo. Abre tu biblioteca si olvidas la frase de contraseña. Solo se muestra ahora.';

  @override
  String get e2eCopy => 'Copiar';

  @override
  String get e2eCopied => 'Copiada';

  @override
  String get e2eRecoveryConfirm =>
      'Escribe los últimos 4 caracteres para confirmar que la guardaste';

  @override
  String get e2eRecoveryWrong => 'No son los últimos 4 caracteres.';

  @override
  String get e2eStart => 'Cifrar';

  @override
  String get e2eUnlockTitle => 'Desbloquear la biblioteca cifrada';

  @override
  String get e2eUnlockBody =>
      'Introduce la frase de contraseña, o la clave de recuperación, elegida al activar el cifrado.';

  @override
  String get e2eUseRecovery => 'Usar la clave de recuperación';

  @override
  String get e2eUsePassphrase => 'Usar la frase de contraseña';

  @override
  String get e2eRecoveryKey => 'Clave de recuperación';

  @override
  String get e2eWrongSecret => 'Eso no abre esta biblioteca.';

  @override
  String get e2eTurnOffTitle => '¿Desactivar el cifrado?';

  @override
  String get e2eTurnOffBody =>
      'Todos los archivos del servidor se vuelven a escribir legibles y tu servidor podrá leer tus notas.';

  @override
  String get e2eForgetTitle => '¿Olvidar la clave en este dispositivo?';

  @override
  String get e2eForgetBody =>
      'Este dispositivo deja de sincronizar hasta que lo desbloquees de nuevo. La biblioteca sigue cifrada.';

  @override
  String get e2eNewPassphraseTitle => 'Nueva frase de contraseña';

  @override
  String get e2eDone => 'Listo';

  @override
  String get e2eLockedBanner =>
      'Esta biblioteca está cifrada: desbloquéala para sincronizar.';

  @override
  String get e2eElsewhereMigratingDesc =>
      'El cifrado se está activando desde otro dispositivo. La sincronización está en pausa hasta que termine; después, desbloquea este dispositivo.';

  @override
  String get e2eElsewhereDisablingDesc =>
      'El cifrado se está desactivando desde otro dispositivo. La sincronización está en pausa hasta que termine.';

  @override
  String get e2eDisablingPendingDesc => 'Quitando el cifrado…';

  @override
  String e2eFailed(String error) {
    return 'No se pudo completar: $error';
  }

  @override
  String get vaultOn => 'Las notas de este dispositivo también están cifradas.';

  @override
  String vaultWorking(int done, int total) {
    return 'Cifrando las notas de este dispositivo: $done de $total archivos. Puedes seguir trabajando.';
  }

  @override
  String get vaultPending =>
      'Algunos archivos de este dispositivo aún no están cifrados. AbelNotes lo intentará de nuevo.';

  @override
  String get vaultNoKeyring =>
      'Las notas de este dispositivo no están cifradas: el sistema no ofrece un lugar seguro para la clave.';

  @override
  String get vaultWeb => 'La copia guardada en este navegador no está cifrada.';

  @override
  String get vaultLockedTitle => 'Tus notas están bloqueadas';

  @override
  String get vaultLockedBody =>
      'Las notas de este dispositivo están cifradas y el sistema no ha dado la clave a AbelNotes. Introduce la frase de contraseña de tu biblioteca, o desbloquea el llavero del sistema e inténtalo de nuevo.';

  @override
  String get vaultLockedNoCard =>
      'Las notas de este dispositivo están cifradas y el sistema no ha dado la clave a AbelNotes. Desbloquea el llavero del sistema e inténtalo de nuevo.';

  @override
  String get vaultStillLocked => 'La clave sigue sin estar disponible.';

  @override
  String get vaultRetry => 'Reintentar';

  @override
  String get vaultSetAside => 'Empezar sin estas notas';

  @override
  String get vaultSetAsideBody =>
      'Los archivos cifrados se guardan en una carpeta aparte de este dispositivo y AbelNotes empieza vacío. Lo que está en tu servidor se puede descargar de nuevo. Los cambios que nunca se subieron quedan ilegibles sin la clave.';

  @override
  String get updateGateTitle => 'Actualiza para continuar';

  @override
  String get updateGateBody =>
      'Esta actualización corrige un problema importante. Tus notas se quedan donde están.';

  @override
  String get updateGateButton => 'Actualizar';

  @override
  String get updateNoticeReady => 'Hay una nueva versión de AbelNotes.';

  @override
  String get updateNoticeRunning => 'Actualizando AbelNotes…';

  @override
  String get flatpakUpdateInstalled =>
      'Actualización instalada. Reinicia AbelNotes para usarla.';

  @override
  String get flatpakUpdateFailed =>
      'La actualización no terminó. Prueba desde tu tienda de apps o con flatpak update.';

  @override
  String get updateNoticeLater => 'Más tarde';

  @override
  String get webUpdateReload => 'Recargar';

  @override
  String csExportIncomplete(int done, int total) {
    return '$done de $total páginas exportadas. Las demás no se pueden leer en este dispositivo.';
  }

  @override
  String csPdfImportIncomplete(int done, int total) {
    return '$done de $total páginas del PDF importadas. Las demás no se pudieron leer.';
  }

  @override
  String setExportLibraryPartial(int done, int total) {
    return '$done de $total cuadernos exportados. Los demás no están en este dispositivo y no se pudieron descargar.';
  }

  @override
  String setTrashRestored(String title) {
    return '\"$title\" está de nuevo en la biblioteca.';
  }

  @override
  String get setTrashActionFailed =>
      'Algo falló con la papelera. Inténtalo de nuevo.';

  @override
  String get webTabTitle => 'AbelNotes está abierto en otra pestaña';

  @override
  String get webTabBody =>
      'Tus notas se guardan en este navegador y solo una pestaña a la vez puede trabajar con ellas.';

  @override
  String get webTabUse => 'Usar aquí';

  @override
  String get webTabSaving => 'Guardando en la otra pestaña…';

  @override
  String get webTabRefused =>
      'La otra pestaña aún tiene notas que el navegador no pudo guardar. Vuelve a ella y libera espacio primero.';

  @override
  String whatsNewTitle(String version) {
    return 'Novedades de AbelNotes $version';
  }

  @override
  String get whatsNewPages =>
      'Toca el número de página en un cuaderno para ver todas sus páginas. En una pantalla ancha puedes fijarlas junto a la página.';

  @override
  String whatsNewDarkPage(String name) {
    return '«$name» en el menú del cuaderno: escribe en claro sobre oscuro. Tus notas no cambian.';
  }

  @override
  String get whatsNewBigNotebooks =>
      'Los cuadernos grandes usan mucha menos memoria.';

  @override
  String get whatsNewEncryptedDevice =>
      'Con el cifrado de extremo a extremo activado, tus notas ahora también se cifran en este dispositivo.';

  @override
  String get whatsNewSettings => 'Novedades';

  @override
  String get whatsNewShow => 'Mostrar';

  @override
  String get rvIntro => 'Toca cualquier parte para corregirla.';

  @override
  String get rvLeftOut => 'Quitado del documento';

  @override
  String get rvAsPicture => 'Dejar como imagen';

  @override
  String get rvAsRead => 'Volver a lo leído';

  @override
  String get rvStaysPicture => 'Queda como imagen';

  @override
  String get rvCircuitCode => 'Circuito, exportado como código circuitikz';

  @override
  String get rvLeaveBody => 'Si sales ahora, pierdes las correcciones.';

  @override
  String rvToCheck(int count) {
    return '$count por revisar';
  }
}
