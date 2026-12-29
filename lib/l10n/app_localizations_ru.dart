// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get csPdfTextCopied => 'Текст скопирован';

  @override
  String csCopyFailed(String error) {
    return 'Не удалось скопировать: $error';
  }

  @override
  String get csCopy => 'Копировать';

  @override
  String get csSyncInProgress => 'Синхронизация…';

  @override
  String get csSaved => 'Сохранено!';

  @override
  String csErrorGeneric(String error) {
    return 'Ошибка: $error';
  }

  @override
  String get csSelectionCopied => 'Выделенные элементы скопированы';

  @override
  String get csSelectionCut => 'Выделенные элементы вырезаны';

  @override
  String get csShortcutsTitle => 'Горячие клавиши';

  @override
  String get csShortcutGroupGeneral => 'Основные';

  @override
  String get csSaveNow => 'Сохранить сейчас';

  @override
  String get csShortcutUndo => 'Отменить';

  @override
  String get csShortcutRedo => 'Повторить';

  @override
  String get csSelectAll => 'Выделить всё';

  @override
  String get csShortcutResetZoom => 'Сбросить масштаб';

  @override
  String get csShortcutDeselect => 'Снять выделение / отменить';

  @override
  String get csShortcutFullScreen => 'Полный экран';

  @override
  String get csShortcutThisGuide => 'Эта справка';

  @override
  String get csShortcutGroupClipboard => 'Буфер обмена';

  @override
  String get csShortcutCopySelection => 'Копировать выделенные элементы';

  @override
  String get csShortcutCutSelection => 'Вырезать выделенные элементы';

  @override
  String get csPaste => 'Вставить';

  @override
  String get csShortcutDuplicateSelection => 'Дублировать выделенные элементы';

  @override
  String get csShortcutKeyDeleteBackspace => 'Del / Backspace';

  @override
  String get csShortcutDeleteElementOrSelection =>
      'Удалить элемент или выделенные элементы';

  @override
  String get csShortcutGroupTools => 'Инструменты';

  @override
  String get csToolPen => 'Перо';

  @override
  String get csToolBrush => 'Кисть';

  @override
  String get csToolEraser => 'Ластик';

  @override
  String get csToolLasso => 'Лассо';

  @override
  String get csToolHand => 'Рука / перемещение';

  @override
  String get csToolText => 'Текст';

  @override
  String get csToolShape => 'Фигура';

  @override
  String get csClose => 'Закрыть';

  @override
  String get csUnsavedChangesTitle => 'Несохранённые изменения';

  @override
  String get csLocalSaveFailed =>
      'Не удалось сохранить данные на устройстве. Попытка повторится автоматически. Не закрывайте приложение.';

  @override
  String get csLocalSaveFailedNoSpace =>
      'На устройстве недостаточно места: последние изменения не сохранены. Освободите место — попытка сохранения повторится автоматически.';

  @override
  String get csUnsavedLocalBody =>
      'Последние изменения не сохранены на устройстве. Если выйти сейчас, они будут потеряны.';

  @override
  String csPreviewBanner(String name) {
    return 'Предпросмотр «$name»: блокнота нет в библиотеке, изменения не сохраняются.';
  }

  @override
  String csPreviewBannerOwned(String name) {
    return 'Предпросмотр «$name»: копия уже есть в библиотеке, изменения не сохраняются.';
  }

  @override
  String get csPreviewAdd => 'Добавить в библиотеку';

  @override
  String get csPreviewAddCopy => 'Добавить копию';

  @override
  String get csPreviewOpenMine => 'Открыть мою копию';

  @override
  String libOpenAfterClose(String name) {
    return 'Закройте открытый блокнот, чтобы увидеть «$name».';
  }

  @override
  String get csRetrySave => 'Повторить';

  @override
  String get csDiscard => 'Не сохранять';

  @override
  String get csCancel => 'Отмена';

  @override
  String get csSave => 'Сохранить';

  @override
  String get csOpeningLink => 'Открытие ссылки…';

  @override
  String get csCannotOpenLink => 'Не удалось открыть ссылку';

  @override
  String get csPdfRasterizing => 'Растеризация PDF…';

  @override
  String csPdfImportProgress(int done, int total) {
    return 'Импорт PDF: $done/$total';
  }

  @override
  String get csPdfReadFailed => 'Не удалось прочитать PDF: страницы не найдены';

  @override
  String csPdfImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return 'PDF импортирован: $_temp0';
  }

  @override
  String get csNoNotebookOpen => 'Блокнот не открыт';

  @override
  String get csNoPages => 'Нет страниц';

  @override
  String get csRetrySync => 'Повторить синхронизацию';

  @override
  String csPagesRestoredBlank(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Заменено пустыми страницами: $count',
      many: '$count страниц заменены пустыми',
      few: '$count страницы заменены пустыми',
      one: '$count страница заменена пустой',
    );
    return '$_temp0';
  }

  @override
  String get csDeletePage => 'Удалить страницу';

  @override
  String csMissingDownloadingTitle(int page) {
    return 'Загрузка страницы $page…';
  }

  @override
  String get csMissingDownloadingBody =>
      'Страницы ещё нет на устройстве. Она есть на сервере и появится здесь после загрузки.';

  @override
  String csMissingOfflineTitle(int page) {
    return 'Страница $page ещё не загружена';
  }

  @override
  String get csMissingOfflineBody =>
      'Страницы ещё нет на устройстве, а сервер пока недоступен. Загрузка повторяется автоматически. Страница появится после восстановления связи. До этого ничего не изменится.';

  @override
  String csMissingGoneTitle(int page) {
    return 'Страница $page отсутствует';
  }

  @override
  String get csMissingGoneBody =>
      'Файла страницы нет ни на устройстве, ни на сервере. Если страница сохранилась на другом устройстве, откройте её там: она будет загружена на сервер и появится здесь.';

  @override
  String get csMissingNoServerBody =>
      'Файла страницы нет на устройстве, и блокнот не синхронизируется с сервером.';

  @override
  String get csMissingPreviousPage => 'Предыдущая страница';

  @override
  String get csMissingLastResort =>
      'Только если вы уверены, что страницы больше нигде нет:';

  @override
  String get csMissingReplaceAction => 'Заменить пустой страницей';

  @override
  String csMissingReplaceAll(int count) {
    return 'Заменить все ($count)';
  }

  @override
  String csMissingReplaceConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Заменить страницы пустыми ($count)?',
      many: 'Заменить $count страниц пустыми?',
      few: 'Заменить $count страницы пустыми?',
      one: 'Заменить $count страницу пустой?',
    );
    return '$_temp0';
  }

  @override
  String csMissingReplaceConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Замена на пустые страницы будет синхронизирована со всеми вашими устройствами. Если исходное содержимое сохранилось на другом устройстве, оно будет перезаписано.',
      many:
          'Замена на пустые страницы будет синхронизирована со всеми вашими устройствами. Если исходное содержимое сохранилось на другом устройстве, оно будет перезаписано.',
      few:
          'Замена на пустые страницы будет синхронизирована со всеми вашими устройствами. Если исходное содержимое сохранилось на другом устройстве, оно будет перезаписано.',
      one:
          'Замена на пустые страницы будет синхронизирована со всеми вашими устройствами. Если исходное содержимое сохранилось на другом устройстве, оно будет перезаписано.',
    );
    return '$_temp0';
  }

  @override
  String get csMissingDeleteConfirmTitle => 'Удалить страницу?';

  @override
  String get csMissingDeleteConfirmBody =>
      'Страница будет удалена из блокнота на всех синхронизированных устройствах.';

  @override
  String csSyncProgressCount(int done, int total) {
    return 'Синхронизация $done/$total';
  }

  @override
  String get csSyncing => 'Синхронизация…';

  @override
  String csShapeRecognizedLabel(String shape) {
    return 'Фигура: $shape';
  }

  @override
  String get csConfirmShapeSemantics => 'Подтвердить распознанную фигуру';

  @override
  String get csConfirm => 'Подтвердить';

  @override
  String get csCancelShapeSemantics => 'Отклонить распознанную фигуру';

  @override
  String csTapToPlaceSymbol(String name) {
    return 'Коснитесь экрана, чтобы разместить «$name»';
  }

  @override
  String get csCancelSymbolInsertSemantics => 'Отменить вставку символа';

  @override
  String get csTapToPlaceCopy => 'Коснитесь экрана, чтобы разместить копию';

  @override
  String get csCancelPasteSemantics => 'Отменить вставку';

  @override
  String get csNewPage => 'Новая страница';

  @override
  String get csImageCopied => 'Изображение скопировано';

  @override
  String get csImageCut => 'Изображение вырезано';

  @override
  String get csImageCommentTitle => 'Комментарий к изображению';

  @override
  String get csAddCommentHint => 'Добавить комментарий…';

  @override
  String get csRemove => 'Удалить';

  @override
  String get csCut => 'Вырезать';

  @override
  String get csDuplicate => 'Дублировать';

  @override
  String get csSelectionDuplicated => 'Создана копия выделенных элементов';

  @override
  String get csChangeColor => 'Изменить цвет';

  @override
  String get csThickness => 'Толщина';

  @override
  String get csDelete => 'Удалить';

  @override
  String get csFingerWrites => 'Писать пальцем';

  @override
  String get csMore => 'Ещё';

  @override
  String get csPresentationMode => 'Режим презентации';

  @override
  String get csPresentationModeSub =>
      'Полноэкранный режим без инструментов для показа страниц';

  @override
  String get csLaserSub => 'Указывайте на объекты, не оставляя следов';

  @override
  String get csDarkPage => 'Тёмная страница';

  @override
  String get csDarkPageSub => 'Показывать страницу тёмной; заметки не меняются';

  @override
  String get csRecognizeHandwriting => 'Распознать рукописный текст';

  @override
  String get csRecognizeHandwritingSub =>
      'Распознаёт рукописный текст для поиска по заметкам (на устройстве)';

  @override
  String get csRecognizeInProgress => 'Распознавание…';

  @override
  String get csRecognizeNothing => 'Текст не распознан.';

  @override
  String csRecognizeDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Распознано строк: $count',
      many: 'Распознано $count строк',
      few: 'Распознаны $count строки',
      one: 'Распознана $count строка',
    );
    return '$_temp0.';
  }

  @override
  String csRecognizeFailed(String error) {
    return 'Ошибка распознавания: $error';
  }

  @override
  String get csShareLink => 'Поделиться ссылкой';

  @override
  String get csShareLinkSub =>
      'Загружает PDF в Nextcloud и создаёт публичную ссылку';

  @override
  String get csShareLinkInProgress => 'Создание ссылки…';

  @override
  String get csShareLinkTitle => 'Публичная ссылка';

  @override
  String get csShareLinkBody =>
      'Любой, у кого есть эта ссылка, может просмотреть PDF. Ссылку можно отозвать в Nextcloud.';

  @override
  String get csShareLinkCopied => 'Ссылка скопирована в буфер обмена.';

  @override
  String csShareLinkFailed(String error) {
    return 'Не удалось поделиться: $error';
  }

  @override
  String get csCopyLink => 'Копировать ссылку';

  @override
  String get csShare => 'Поделиться';

  @override
  String get csRevokeLink => 'Отозвать ссылку';

  @override
  String get csRevokeLinkDone => 'Ссылка отозвана.';

  @override
  String get csShareLinkUpdate => 'Обновить PDF по ссылке';

  @override
  String get csShareLinkUpdated => 'PDF обновлён.';

  @override
  String get csChangeSelectionColor => 'Изменить цвет выделенных элементов';

  @override
  String get csSelectionThickness => 'Толщина выделенных элементов';

  @override
  String csWidthPx(String width) {
    return '$width пикс.';
  }

  @override
  String get csFlipHorizontal => 'Отразить по горизонтали';

  @override
  String get csFlipVertical => 'Отразить по вертикали';

  @override
  String get csCopyAsImage => 'Копировать как изображение';

  @override
  String get csPasteInAnotherNotebook => 'Вставить в другой блокнот…';

  @override
  String get csKeyDelete => 'Del';

  @override
  String get csCreateSymbol => 'Создать символ';

  @override
  String get csSelect => 'Выделить';

  @override
  String get csImportFile => 'Импортировать файл…';

  @override
  String get csInsertText => 'Вставить текст';

  @override
  String csInsertSymbolCount(int count) {
    return 'Вставить символ ($count)';
  }

  @override
  String get csClearPage => 'Очистить страницу';

  @override
  String get csExportPng => 'Экспорт в PNG';

  @override
  String get csExportPdf => 'Экспорт в PDF';

  @override
  String get csClearPageConfirmBody =>
      'Все элементы на этой странице будут удалены. Продолжить?';

  @override
  String get csClear => 'Очистить';

  @override
  String get csCreateSymbolTitle =>
      'Создать символ для повторного использования';

  @override
  String get csSymbolNameLabel => 'Название символа';

  @override
  String get csLibraryLabel => 'Библиотека:';

  @override
  String get csNoLibraryNotice =>
      'Библиотека отсутствует. Будет создана библиотека «Символы».';

  @override
  String get csCreate => 'Создать';

  @override
  String csSymbolCreated(String name) {
    return 'Символ «$name» создан!';
  }

  @override
  String csSaveFileDialogTitle(String fileName) {
    return 'Сохранить $fileName';
  }

  @override
  String get csExportCurrentPagePng => 'Текущая страница (PNG)';

  @override
  String get csExportCurrentChapter => 'Текущая глава';

  @override
  String get csExportEntireNotebook => 'Весь блокнот';

  @override
  String csExportingPages(int count) {
    return 'Экспорт страниц: $count…';
  }

  @override
  String csChooseFolderForImages(int count) {
    return 'Выберите папку для изображений ($count)';
  }

  @override
  String csPngExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return 'Экспорт в PNG завершён ($_temp0)';
  }

  @override
  String csExportError(String error) {
    return 'Ошибка экспорта: $error';
  }

  @override
  String get csExportCurrentPage => 'Текущая страница';

  @override
  String csGeneratingPdf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return 'Создание PDF ($_temp0)…';
  }

  @override
  String csPdfExportError(String error) {
    return 'Ошибка экспорта PDF: $error';
  }

  @override
  String csPdfExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return 'PDF экспортирован: $_temp0';
  }

  @override
  String get csChapterSeparatorEyebrow => 'ГЛАВА';

  @override
  String get csSelectionCopiedAsImage =>
      'Выделенные элементы скопированы как изображение';

  @override
  String csCopyImageError(String error) {
    return 'Ошибка копирования изображения: $error';
  }

  @override
  String get csExport => 'Экспорт';

  @override
  String csPageNumber(int number) {
    return 'Страница $number';
  }

  @override
  String csPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '$_temp0';
  }

  @override
  String get csExportChapterTitle => 'Экспорт главы';

  @override
  String get csExportNotebookTitle => 'Экспорт всего блокнота';

  @override
  String get csChapterSeparatorQuestion =>
      'Вставить страницу-разделитель перед каждой главой?';

  @override
  String get csYesWithSeparators => 'Да, с разделителями';

  @override
  String get csNoPagesOnly => 'Нет, только страницы';

  @override
  String csTotalPages(int count) {
    return 'Всего страниц: $count';
  }

  @override
  String csFromPage(int page) {
    return 'Начальная страница: $page';
  }

  @override
  String csToPage(int page) {
    return 'Конечная страница: $page';
  }

  @override
  String csWillExportPages(int count, int start, int end) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Будет экспортировано страниц: $count',
      many: 'Будет экспортировано $count страниц',
      few: 'Будут экспортированы $count страницы',
      one: 'Будет экспортирована $count страница',
    );
    return '$_temp0 ($start–$end)';
  }

  @override
  String csChapterLabelWithCount(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '$title ($_temp0)';
  }

  @override
  String get csGoToPage => 'Перейти к странице';

  @override
  String get csDuplicatePage => 'Дублировать страницу';

  @override
  String get csNewPageAfter => 'Новая страница после текущей';

  @override
  String get csDeletePageConfirmTitle => 'Удалить страницу?';

  @override
  String csDeletePageConfirmBody(int number) {
    return 'Страница $number и всё её содержимое будут удалены.';
  }

  @override
  String get csExportAsPdf => 'Экспорт в PDF';

  @override
  String get csExportAsPng => 'Экспорт в PNG';

  @override
  String get csExportAsLatex => 'Экспорт в LaTeX';

  @override
  String get csExportLatexSubtitle =>
      'Формулы, текст и схемы из рукописных заметок. Проверьте результат.';

  @override
  String csGeneratingLatex(int page, int total) {
    return 'Чтение страницы $page из $total…';
  }

  @override
  String get csLatexExported => 'LaTeX экспортирован';

  @override
  String get csExportAsMarkdown => 'Экспорт в Markdown';

  @override
  String get csExportMarkdownSubtitle =>
      'Заметка для Obsidian и других приложений с Markdown из рукописного текста. Проверьте результат.';

  @override
  String get csMarkdownExported => 'Markdown экспортирован';

  @override
  String get csExportAsNotebook => 'Экспорт в .abelnote (собственный формат)';

  @override
  String get csExportNotebookSubtitle =>
      'Собственный формат, без потери качества векторной графики (для резервного копирования или переноса)';

  @override
  String get csGeneratingNotebook => 'Создание .abelnote…';

  @override
  String csNotebookExported(String size) {
    return 'Файл .abelnote экспортирован ($size КБ)';
  }

  @override
  String csNotebookExportError(String error) {
    return 'Ошибка экспорта .abelnote: $error';
  }

  @override
  String get csImageOrPdf => 'Изображение или PDF';

  @override
  String get csChangePaperType => 'Изменить тип бумаги';

  @override
  String get csPenToMonitor => 'Стилус → монитор';

  @override
  String get csPenToMonitorSubtitle =>
      'Ограничить работу стилуса одним монитором';

  @override
  String get csPaperType => 'Тип бумаги';

  @override
  String get csPaperBlank => 'Без разлиновки';

  @override
  String get csPaperLinedNarrow => 'Узкая линейка';

  @override
  String get csPaperLinedWide => 'Широкая линейка';

  @override
  String get csPaperGrid => 'Клетка';

  @override
  String get csPaperDotted => 'Точки';

  @override
  String get csPaperCornell => 'Метод Корнелла';

  @override
  String get csPaperIsometric => 'Изометрическая сетка';

  @override
  String get csPaperMusic => 'Нотный стан';

  @override
  String get csPaperApplyTo => 'Применить к';

  @override
  String get csPaperThisPage => 'Этой странице';

  @override
  String get csPaperAllPages => 'Всем страницам';

  @override
  String get csLineSpacing => 'Интервал';

  @override
  String csLineSpacingMm(String value) {
    return '$value мм';
  }

  @override
  String get csMapPenToMonitor => 'Привязать стилус к монитору';

  @override
  String csPenMappedTo(String monitor) {
    return 'Стилус привязан к монитору $monitor';
  }

  @override
  String get csAllMonitors => 'Все мониторы';

  @override
  String get csAllMonitorsSubtitle =>
      'Сбросить привязку (стилус работает на всех экранах)';

  @override
  String get csPenReset => 'Привязка стилуса сброшена';

  @override
  String get csShapeLine => 'Линия';

  @override
  String get csShapeCircle => 'Круг';

  @override
  String get csShapeRectangle => 'Прямоугольник';

  @override
  String get csShapeTriangle => 'Треугольник';

  @override
  String get csShapeArrow => 'Стрелка';

  @override
  String get csInvalidRangeError =>
      'Введите допустимый диапазон (например, 1–10).';

  @override
  String get csImportPdfTitle => 'Импорт PDF';

  @override
  String csAllPagesWithCount(int count) {
    return 'Все страницы ($count)';
  }

  @override
  String get csAllPages => 'Все страницы';

  @override
  String get csCustomRange => 'Выбрать диапазон';

  @override
  String get csFromLabel => 'От';

  @override
  String get csToLabel => 'До';

  @override
  String get csImport => 'Импорт';

  @override
  String libErrorGeneric(String error) {
    return 'Ошибка: $error';
  }

  @override
  String libErrorOpen(String error) {
    return 'Ошибка открытия: $error';
  }

  @override
  String get libImportCannotReadFile => 'Не удалось прочитать файл';

  @override
  String get libImportInProgress => 'Импорт…';

  @override
  String get libServiceUnavailable => 'Сервис недоступен';

  @override
  String libImportedTitleSuffix(String title) {
    return '$title (импортировано)';
  }

  @override
  String libImportSuccess(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return 'Импортирован блокнот «$title» ($_temp0)';
  }

  @override
  String get libImportCorruptedFile =>
      'Файл не является корректным блокнотом AbelNotes. Возможно, он неполный или повреждён.';

  @override
  String get libExport => 'Экспорт';

  @override
  String get libImportOneNoteUnreadable =>
      'AbelNotes не удалось прочитать файл OneNote. Возможно, он повреждён или использует пока неподдерживаемый формат.';

  @override
  String libErrorImport(String error) {
    return 'Ошибка импорта: $error';
  }

  @override
  String libErrorCreate(String error) {
    return 'Ошибка создания: $error';
  }

  @override
  String get libSketchDefaultTitle => 'Эскиз';

  @override
  String libErrorCreateSketch(String error) {
    return 'Ошибка создания эскиза: $error';
  }

  @override
  String get libRemoveFromFavorites => 'Убрать из избранного';

  @override
  String get libAddToFavorites => 'Добавить в избранное';

  @override
  String get libRename => 'Переименовать';

  @override
  String get libChangeCover => 'Изменить обложку';

  @override
  String get libCoverColor => 'Цвет';

  @override
  String get libCoverPattern => 'Узор';

  @override
  String get libCoverApply => 'Применить';

  @override
  String get libCoverStyleAuto => 'Автоматически (по типу бумаги)';

  @override
  String get libCoverStylePlain => 'Однотонная';

  @override
  String get libCoverStylePinstripe => 'Тонкие полоски';

  @override
  String get libCoverStyleDiagonal => 'Диагональные полосы';

  @override
  String get libCoverStylePolka => 'Горошек';

  @override
  String get libCoverStyleGingham => 'Клетка';

  @override
  String get libCoverStyleWaves => 'Волны';

  @override
  String get libCoverStyleLabel => 'Этикетка';

  @override
  String get libCoverStyleTwoTone => 'Двухцветная';

  @override
  String get libCoverStyleSheen => 'Глянец';

  @override
  String get libMoveToFolder => 'Переместить в папку';

  @override
  String get libNoFolder => 'Без папки';

  @override
  String get libNewFolder => 'Новая папка';

  @override
  String get libRenameFolder => 'Переименовать папку';

  @override
  String get libFolderNameHint => 'Имя папки';

  @override
  String get libAllNotebooks => 'Все';

  @override
  String get libDeleteFolder => 'Удалить папку';

  @override
  String libDeleteFolderTitle(String name) {
    return 'Удалить папку «$name»?';
  }

  @override
  String get libDeleteFolderBody =>
      'Блокноты внутри не будут удалены. Они останутся в библиотеке без папки.';

  @override
  String get libDelete => 'Удалить';

  @override
  String get libDeleteNotebookTitle => 'Удалить этот блокнот?';

  @override
  String get libDeleteNotebookBody =>
      'Блокнот будет перемещён в корзину. Его можно восстановить в разделе «Настройки → Хранилище».';

  @override
  String get libCancel => 'Отмена';

  @override
  String get libRenameNotebookTitle => 'Переименовать блокнот';

  @override
  String get libSave => 'Сохранить';

  @override
  String get libSortTitle => 'Сортировка';

  @override
  String get libAppName => 'AbelNotes';

  @override
  String get libSearchHintShort => 'Поиск…';

  @override
  String get libSearchHintNotebooks => 'Поиск блокнотов…';

  @override
  String get libSettingsTooltip => 'Настройки';

  @override
  String get libMoreTooltip => 'Ещё';

  @override
  String get libViewAsList => 'Список';

  @override
  String get libViewAsGrid => 'Сетка';

  @override
  String libSortWithLabel(String sortLabel) {
    return 'Сортировка: $sortLabel';
  }

  @override
  String get libImportNotebookMenu => 'Импорт…';

  @override
  String get libYourNotebooks => 'Ваши блокноты';

  @override
  String libItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Элементов: $count',
      many: '$count элементов',
      few: '$count элемента',
      one: '$count элемент',
    );
    return '$_temp0';
  }

  @override
  String get libNewNotebook => 'Новый блокнот';

  @override
  String get libSketches => 'Эскизы';

  @override
  String get libInfiniteSpace => 'бесконечный холст';

  @override
  String get libShowAll => 'Показать всё';

  @override
  String get libShowLess => 'Свернуть';

  @override
  String get libNewSketch => 'Новый эскиз';

  @override
  String get libNew => 'Создать';

  @override
  String libPagesAbbrev(int count) {
    return '$count стр.';
  }

  @override
  String libPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '$_temp0';
  }

  @override
  String get libSyncingWithServer => 'Синхронизация с сервером…';

  @override
  String libDownloadingProgress(int done, int total) {
    return 'Загрузка блокнотов: $done/$total…';
  }

  @override
  String get libLoadingNotebooks => 'Загрузка блокнотов…';

  @override
  String get libLoadingNotebooksFromServer => 'Загрузка блокнотов с сервера…';

  @override
  String get libTimeNow => 'сейчас';

  @override
  String libTimeMinutesAgo(int count) {
    return '$count мин. назад';
  }

  @override
  String libTimeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count часа назад',
      many: '$count часов назад',
      few: '$count часа назад',
      one: '$count час назад',
    );
    return '$_temp0';
  }

  @override
  String libTimeDaysAgo(int count) {
    return '$count дн. назад';
  }

  @override
  String libTimeWeeksAgo(int count) {
    return '$count нед. назад';
  }

  @override
  String libTimeMonthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count месяца назад',
      many: '$count месяцев назад',
      few: '$count месяца назад',
      one: '$count месяц назад',
    );
    return '$_temp0';
  }

  @override
  String libTimeYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count года назад',
      many: '$count лет назад',
      few: '$count года назад',
      one: '$count год назад',
    );
    return '$_temp0';
  }

  @override
  String get libNotebookTitleLabel => 'Название';

  @override
  String get libCoverLabel => 'Обложка';

  @override
  String get libPaperLabel => 'Бумага';

  @override
  String get libPaperBlank => 'Без разлиновки';

  @override
  String get libPaperLined => 'Линейка';

  @override
  String get libPaperGrid => 'Клетка';

  @override
  String get libPaperDotted => 'Точки';

  @override
  String get pageSizeLabel => 'Размер страницы';

  @override
  String get pageSizeLetter => 'Letter (США)';

  @override
  String get pageSizeLegal => 'Legal (США)';

  @override
  String get pageSizeSquare => 'Квадрат';

  @override
  String get pageSizePortrait => 'Книжная';

  @override
  String get pageSizeLandscape => 'Альбомная';

  @override
  String get pageSizeCustom => 'Свой размер';

  @override
  String get pageSizeWidthMm => 'Ширина (мм)';

  @override
  String get pageSizeHeightMm => 'Высота (мм)';

  @override
  String get pageSizeRange => 'От 50 до 600 мм';

  @override
  String get pageSizeApply => 'Применить';

  @override
  String pageSizeCustomMm(String width, String height) {
    return '$width × $height мм';
  }

  @override
  String get libCreate => 'Создать';

  @override
  String get setSectionGeneral => 'Общие';

  @override
  String get setSectionInput => 'Стилус и ввод';

  @override
  String get setSectionSync => 'Синхронизация';

  @override
  String get setSectionStorage => 'Хранилище';

  @override
  String get setSectionShortcuts => 'Горячие клавиши';

  @override
  String get setSectionAdvanced => 'Дополнительно';

  @override
  String get setSectionAbout => 'О приложении';

  @override
  String get setBackToLibrary => 'Библиотека';

  @override
  String get setSettingsTitle => 'Настройки';

  @override
  String get setThemeLabel => 'Тема';

  @override
  String get setThemeLight => 'Светлая';

  @override
  String get setThemePaper => 'Бумажная';

  @override
  String get setThemeDark => 'Тёмная';

  @override
  String get setEink => 'Экран E Ink';

  @override
  String get setEinkSub =>
      'Чёрно-белый вид без анимаций, теней и размытия. «Авто» включает его на планшетах E Ink.';

  @override
  String get setEinkAuto => 'Авто';

  @override
  String get setEinkOn => 'Вкл.';

  @override
  String get setEinkOff => 'Выкл.';

  @override
  String get setLanguage => 'Язык';

  @override
  String get setLanguageSub => 'Язык интерфейса';

  @override
  String get setLanguageItalian => 'Italiano';

  @override
  String get setFavoritesFirst => 'Сначала избранное';

  @override
  String get setFavoritesFirstSub =>
      'Показывать избранные блокноты вверху библиотеки';

  @override
  String get setStylusOnly => 'Только стилус';

  @override
  String get setStylusOnlySub =>
      'Игнорирует касания пальцем при письме. Масштабирование и перемещение двумя пальцами остаются доступными.';

  @override
  String get setStylusOnlyWaiting =>
      'Включится, когда вы впервые используете стилус на этом устройстве. До этого можно писать пальцем.';

  @override
  String get setPressureThickness => 'Давление → толщина';

  @override
  String get setPressureThicknessSub =>
      'Изменение толщины штриха в зависимости от давления стилуса';

  @override
  String get setSpeedThickness => 'Скорость → толщина';

  @override
  String get setSpeedThicknessSub =>
      'Чем быстрее движение при письме, тем тоньше штрих';

  @override
  String get setStrokeContinuation => 'Продолжение штриха';

  @override
  String get setStrokeContinuationSub =>
      'Компенсирует кратковременные прерывания сигнала датчика (например, при постановке точки над i)';

  @override
  String get setPencilDoubleTap => 'Двойное касание Apple Pencil';

  @override
  String get setPencilDoubleTapSub =>
      'Двойное касание Apple Pencil переключает перо и ластик';

  @override
  String get setFillShapes => 'Заливка фигур';

  @override
  String get setFillShapesSub =>
      'Распознанные круги, прямоугольники и треугольники получают лёгкую заливку цветом штриха';

  @override
  String get setTapUndo => 'Отмена касанием пальцев';

  @override
  String get setTapUndoSub => 'Касание двумя пальцами — отмена, тремя — повтор';

  @override
  String get setLaserInDock => 'Лазерная указка на панели';

  @override
  String get setLaserInDockSub => 'Показывать лазер рядом с маркером';

  @override
  String get setPenButton => 'Боковая кнопка стилуса';

  @override
  String get setPenButtonSub =>
      'Действие при удержании боковой кнопки стилуса (у S Pen она единственная)';

  @override
  String get setPenButton2 => 'Вторая боковая кнопка';

  @override
  String get setPenButton2Sub =>
      'У стилуса с двумя кнопками — кнопка, расположенная дальше от наконечника';

  @override
  String get setPenButtonHand => 'Рука';

  @override
  String get setPenButtonNone => 'Нет действия';

  @override
  String get setPenDoubleTap => 'Двойное касание стилуса';

  @override
  String get setPenSwipeUp => 'Свайп вверх по стилусу';

  @override
  String get setPenSwipeDown => 'Свайп вниз по стилусу';

  @override
  String get setHonorSwipeMode => 'Перелистывание HONOR';

  @override
  String get setHonorSwipeEnabled => 'Системный режим перелистывания включён.';

  @override
  String get setHonorSwipeDisabled =>
      'Режим перелистывания выключен. Включите его в настройках HONOR для работы свайпов пера.';

  @override
  String get setHonorSwipeDisabledTitle => 'Свайпы стилуса отключены';

  @override
  String get setHonorSwipeOpenAction => 'Открыть настройки HONOR';

  @override
  String get setHonorSwipeUnknown =>
      'Не удалось прочитать системную настройку. Проверьте режим перелистывания в настройках HONOR.';

  @override
  String get setHonorSwipeOpen => 'Настройки HONOR';

  @override
  String get setHonorSwipeOpenFailed =>
      'Не удалось открыть настройки HONOR. Откройте настройки стилуса вручную.';

  @override
  String get setPenGestureEraser => 'Перо / ластик';

  @override
  String get setPenGesturePrevious => 'Предыдущий инструмент';

  @override
  String get setPenGesturePanel => 'Панель инструмента';

  @override
  String get setPenGestureThicker => 'Линия толще';

  @override
  String get setPenGestureThinner => 'Линия тоньше';

  @override
  String get setSyncConnectedDesc =>
      'Подключён сервер WebDAV. Блокноты синхронизируются между устройствами.';

  @override
  String get setSyncDriveDesc =>
      'Подключено к Google Drive. Блокноты синхронизируются на всех ваших устройствах.';

  @override
  String get setSyncLocalOnlyDesc =>
      'Локальный режим: блокноты хранятся на устройстве. Подключите WebDAV для доступа с других устройств.';

  @override
  String get setSyncWebdav => 'Nextcloud / WebDAV';

  @override
  String setSyncAccountInfo(String host, String username) {
    return '$host · $username';
  }

  @override
  String get setSyncNoServer => 'Сервер не подключён';

  @override
  String get setDisconnect => 'Отключить';

  @override
  String get setConnect => 'Подключить';

  @override
  String get setDisconnectTitle => 'Отключить сервер?';

  @override
  String get setDisconnectBody =>
      'Уже загруженные блокноты останутся на устройстве. Синхронизация остановится до повторного подключения.';

  @override
  String get setCheckCert => 'Проверить сертификат сервера';

  @override
  String get setCertCheckFailed => 'Не удалось проверить сертификат сервера.';

  @override
  String get setCertUnchanged =>
      'Сертификат не изменился с последнего подключения.';

  @override
  String get setCertChangedTitle => 'Обнаружен новый сертификат';

  @override
  String setCertChangedBody(String oldFingerprint, String newFingerprint) {
    return 'Сервер предъявил сертификат с отпечатком, отличающимся от сохранённого. Если вы сами обновили сертификат, подтвердите изменение, чтобы продолжить синхронизацию. В противном случае ОТМЕНИТЕ действие и проверьте сеть.\n\nСохранённый отпечаток: $oldFingerprint\nТекущий отпечаток: $newFingerprint';
  }

  @override
  String get setCertConfirmNew => 'Подтвердить новый сертификат';

  @override
  String get setCancel => 'Отмена';

  @override
  String get setShortcutPen => 'Перо';

  @override
  String get setShortcutUndo => 'Отменить';

  @override
  String get setShortcutBrush => 'Кисть';

  @override
  String get setShortcutRedo => 'Повторить';

  @override
  String get setShortcutEraser => 'Ластик';

  @override
  String get setShortcutSelectAll => 'Выделить всё';

  @override
  String get setShortcutLasso => 'Лассо';

  @override
  String get setShortcutCopy => 'Копировать';

  @override
  String get setShortcutHand => 'Рука';

  @override
  String get setShortcutCut => 'Вырезать';

  @override
  String get setShortcutText => 'Текст';

  @override
  String get setShortcutPaste => 'Вставить';

  @override
  String get setShortcutShape => 'Фигура';

  @override
  String get setShortcutDuplicate => 'Дублировать';

  @override
  String get setShortcutChangePage => 'Сменить страницу';

  @override
  String get setShortcutSave => 'Сохранить';

  @override
  String get setShortcutFit => 'Вписать в экран';

  @override
  String get setShortcutCheatSheet => 'Список сочетаний клавиш';

  @override
  String get setKeyboardShortcutsTitle => 'Горячие клавиши';

  @override
  String get setClearCache => 'Очистить кэш';

  @override
  String get setClearCacheSub =>
      'Удаляет временные файлы. Блокноты не затрагиваются.';

  @override
  String get setClear => 'Очистить';

  @override
  String get setTrash => 'Корзина';

  @override
  String get setTrashSub => 'Удалённые блокноты можно восстановить';

  @override
  String get setOpenTrash => 'Открыть корзину';

  @override
  String get setClearCacheDone => 'Кэш очищен.';

  @override
  String get setExportLibrary => 'Экспорт библиотеки';

  @override
  String get setExportLibrarySub => 'Сохраняет все блокноты в один ZIP-архив.';

  @override
  String get setExport => 'Экспорт';

  @override
  String get setExportLibraryEmpty => 'Нет блокнотов для экспорта.';

  @override
  String setExportLibraryDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Экспортировано блокнотов: $count',
      many: 'Экспортировано $count блокнотов',
      few: 'Экспортированы $count блокнота',
      one: 'Экспортирован $count блокнот',
    );
    return '$_temp0.';
  }

  @override
  String setExportLibraryFailed(String error) {
    return 'Не удалось экспортировать: $error';
  }

  @override
  String setExportLibraryProgress(int done, int total) {
    return 'Экспорт $done из $total…';
  }

  @override
  String get setExportLibraryCancelled => 'Экспорт отменён.';

  @override
  String setTrashPurgeTitle(String title) {
    return 'Удалить «$title» без возможности восстановления?';
  }

  @override
  String get setTrashPurgeBody => 'Восстановить его не удастся.';

  @override
  String get setTrashPurge => 'Удалить навсегда';

  @override
  String get setTrashEmptyTitle => 'Очистить корзину?';

  @override
  String get setTrashEmptyBody =>
      'Все блокноты в корзине будут удалены навсегда.';

  @override
  String get setTrashEmpty => 'Очистить корзину';

  @override
  String get setTrashEmptyState => 'Корзина пуста.';

  @override
  String get setTrashRestore => 'Восстановить';

  @override
  String get setAdvancedIntro =>
      'Средства восстановления для редких случаев, когда блокнот не синхронизируется. Используйте их, только если обычная принудительная синхронизация из библиотеки не помогает.';

  @override
  String get setForceReloadTitle => 'Принудительно загрузить блокнот с сервера';

  @override
  String get setForceReloadDesc =>
      'Повторно загружает весь блокнот из папки изменений на сервере и перезаписывает локальную копию. Полезно, если число страниц неверно или блокнот не открывается. Данные на сервере не удаляются.';

  @override
  String setErrorGeneric(String error) {
    return 'Ошибка: $error';
  }

  @override
  String setPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '$_temp0';
  }

  @override
  String get setReload => 'Загрузить заново';

  @override
  String get setCloseNotebookFirst =>
      'Закройте блокнот перед повторной загрузкой с сервера.';

  @override
  String setReloadConfirmTitle(String title) {
    return 'Загрузить «$title» заново?';
  }

  @override
  String get setReloadConfirmBody =>
      'Повторно загружает метаданные, документ, страницы и ресурсы из папки изменений на сервере. Локальная копия заменяется.\n\nНесинхронизированные локальные изменения будут потеряны. Продолжить?';

  @override
  String setReloadInProgress(String title) {
    return 'Повторная загрузка «$title»…';
  }

  @override
  String get setNotConnectedWebdav => 'Нет подключения к серверу WebDAV.';

  @override
  String setReloadDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '«$title» загружен заново ($_temp0).';
  }

  @override
  String setReloadFailed(String error) {
    return 'Не удалось загрузить заново: $error';
  }

  @override
  String get setAboutTagline =>
      'Приложение для рукописных заметок с приоритетом локального хранения.';

  @override
  String get setAboutOffline =>
      'Работает без интернета; синхронизация с Nextcloud, Google Диском или WebDAV необязательна.';

  @override
  String setAboutVersion(String version, String commit) {
    return 'Версия $version · сборка $commit';
  }

  @override
  String get setReportProblem => 'Сообщить о проблеме';

  @override
  String get setReportProblemSub =>
      'Копирует журнал ошибок в буфер обмена, чтобы его можно было приложить к сообщению о проблеме.';

  @override
  String get setCopyLog => 'Копировать журнал';

  @override
  String get setReportProblemEmpty => 'Ошибки не зарегистрированы.';

  @override
  String get setCopyLogDone => 'Журнал скопирован в буфер обмена.';

  @override
  String get setDetailedLog => 'Подробный журнал';

  @override
  String get setDetailedLogSub =>
      'Дополнительно записывает сведения о синхронизации и стилусе для диагностики. Отключайте, когда подробный журнал не нужен.';

  @override
  String get setContribute => 'Помочь улучшить распознавание';

  @override
  String get setContributeSub =>
      'Напишите несколько формул и условных обозначений электрических схем на contribute.abelnotes.app. Приложение никогда не отправляет ваши заметки: образцы отправляются только с этой страницы и только по вашему решению.';

  @override
  String get setContributeOpen => 'Открыть страницу';

  @override
  String get onbManagedServerTitle => 'Сервер проекта AbelNotes';

  @override
  String get driveSignInFailed =>
      'Не удалось завершить вход в Google. Ничего не изменилось.';

  @override
  String get driveSignInCancelled => 'Вход отменён.';

  @override
  String get driveNotConfigured =>
      'В этой сборке не настроены учётные данные Google, поэтому синхронизация с Google Диском недоступна.';

  @override
  String get driveNoKeyring =>
      'В системе нет защищённого хранилища для безопасного сохранения учётных данных Google. Синхронизация с Google Диском недоступна.';

  @override
  String get driveConnectedTitle => 'Google Диск подключён';

  @override
  String get setSyncDriveTitle => 'Google Диск';

  @override
  String get setSyncDriveConnected =>
      'Блокноты синхронизируются через ваш Google Диск.';

  @override
  String get setSyncDriveNotConnected => 'Нет подключения.';

  @override
  String get setSyncDriveDesktopOnly => 'Пока доступно только на компьютере.';

  @override
  String get setDriveDisconnectTitle => 'Отключить Google Диск?';

  @override
  String get setDriveDisconnectBody =>
      'Блокноты, уже находящиеся на Google Диске, останутся там. Приложение лишь прекратит синхронизацию с ними. Блокноты на устройстве не изменятся.';

  @override
  String get setDriveDisconnectConfirm => 'Отключить';

  @override
  String get setSyncOneBackendNote =>
      'Блокноты синхронизируются только с одним хранилищем: вашим сервером или Google Диском.';

  @override
  String get setSyncSwitchTitle => 'Перенести синхронизацию на Google Диск?';

  @override
  String get setSyncSwitchBody =>
      'Ваши блокноты останутся на этом устройстве и будут загружены на Google Диск. Копии на вашем сервере сохранятся, но перестанут получать обновления. Ничего не будет удалено.';

  @override
  String get setSyncSwitchConfirm => 'Перенести на Google Диск';

  @override
  String get setSyncInactiveNote =>
      'Настроено, но не используется: синхронизация идёт в другое хранилище.';

  @override
  String libPendingNewDrive(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Блокнотов, которых ещё нет на Google Диске: $count ($names)',
      many: '$count блокнотов ещё не сохранено на Google Диске: $names',
      few: '$count блокнота ещё не сохранены на Google Диске: $names',
      one: '$count блокнот ещё не сохранён на Google Диске: $names',
    );
    return '$_temp0';
  }

  @override
  String libPendingNewServer(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Блокнотов, которых ещё нет на сервере: $count ($names)',
      many: '$count блокнотов ещё не сохранено на сервере: $names',
      few: '$count блокнота ещё не сохранены на сервере: $names',
      one: '$count блокнот ещё не сохранён на сервере: $names',
    );
    return '$_temp0';
  }

  @override
  String libPendingChanges(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Изменения ещё не загружены. Блокнотов: $count ($names)',
      many: 'Изменения в $count блокнотах ещё не загружены: $names',
      few: 'Изменения в $count блокнотах ещё не загружены: $names',
      one: 'Изменения в $count блокноте ещё не загружены: $names',
    );
    return '$_temp0';
  }

  @override
  String get libPendingUploadsHint =>
      'Пока блокноты остаются на устройстве. Оставьте приложение открытым ненадолго.';

  @override
  String get libDeleteRemotePending =>
      'Удалено на этом устройстве. Не удалось удалить из облака; попытка повторится автоматически.';

  @override
  String libPendingRemoteDeletes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ожидают удаления из облака: $count',
      many:
          'Удалено на этом устройстве $count блокнотов, ожидается удаление из облака',
      few:
          'Удалены на этом устройстве $count блокнота, ожидается удаление из облака',
      one:
          'Удалён на этом устройстве $count блокнот, ожидается удаление из облака',
    );
    return '$_temp0';
  }

  @override
  String get libPendingRemoteDeletesHint =>
      'До удаления блокноты будут видны на других устройствах. Попытка повторится при восстановлении соединения.';

  @override
  String get libServerUnreachable => 'Сервер недоступен';

  @override
  String get libServerUnreachableHint =>
      'Изменения останутся на этом устройстве и загрузятся при восстановлении соединения.';

  @override
  String get libStorageFullDrive => 'На Google Диске закончилось место';

  @override
  String get libStorageFullServer => 'На сервере закончилось место';

  @override
  String get libStorageFullBody =>
      'Блокноты сохранены на устройстве, но их нельзя загрузить, пока не освободится место. Google Диск использует общее хранилище с Gmail и Google Фото.';

  @override
  String get libStorageFullBodyServer =>
      'Блокноты сохранены на устройстве, но их нельзя загрузить, пока на сервере не освободится место.';

  @override
  String get libKeepOnDevice => 'Хранить только на этом устройстве';

  @override
  String get libResumeSync => 'Возобновить синхронизацию блокнота';

  @override
  String get libKeepOnDeviceTitle =>
      'Хранить этот блокнот только на устройстве?';

  @override
  String get libKeepOnDeviceBody =>
      'Блокнот перестанет загружаться в облако, и другие устройства больше не будут его получать. Здесь он останется полностью доступным.';

  @override
  String get libKeepOnDeviceRemoveCopy => 'Также удалить загруженную копию';

  @override
  String get libKeepOnDeviceConfirm => 'Хранить только здесь';

  @override
  String get libLocalOnlyDone => 'Хранится только на этом устройстве.';

  @override
  String get syncLocalOnlyTooltip => 'Хранится только на этом устройстве';

  @override
  String get libFreeSpace => 'Освободить место на устройстве';

  @override
  String get libKeepOnThisDevice => 'Загрузить на устройство';

  @override
  String get libFreeSpaceTitle => 'Удалить локальную копию блокнота?';

  @override
  String get libFreeSpaceBody =>
      'Блокнот останется в удалённом хранилище и на других устройствах. Здесь сохранится карточка для повторной загрузки. До неё блокнот нельзя будет открыть без сети, а поиск по его содержимому будет недоступен.';

  @override
  String get libFreeSpaceConfirm => 'Освободить место';

  @override
  String libFreeSpaceDone(String size) {
    return 'Удалено с устройства. Освобождено: $size.';
  }

  @override
  String get libFreeSpaceNotSynced =>
      'В блокноте есть несинхронизированные изменения. Освободить место можно после их загрузки.';

  @override
  String get libFreeSpaceOpenNotebook => 'Сначала закройте блокнот.';

  @override
  String get libKeepOnThisDeviceDone =>
      'Блокнот будет снова загружен на это устройство.';

  @override
  String get syncNotOnDeviceTooltip =>
      'В удалённом хранилище, не на устройстве';

  @override
  String get onbDriveShort => 'Google Диск';

  @override
  String get onbDriveUnavailable => 'Недоступно в этой сборке';

  @override
  String get onbLicenseNote =>
      'Свободное ПО с открытым исходным кодом (AGPL-3.0). «AbelNotes» является товарным знаком проекта.';

  @override
  String logConnectionError(String error) {
    return 'Ошибка подключения: $error';
  }

  @override
  String get logCertificateChanged =>
      'Сертификат сервера изменился с момента последнего подключения. Если вы сами его обновили (например, продлили срок действия), подтвердите новый отпечаток в разделе «Настройки → Синхронизация».';

  @override
  String get logCertConfirmTitle => 'Проверка подлинности сервера';

  @override
  String get logCertConfirmBody =>
      'Первое подключение к серверу. Прежде чем продолжить, сравните этот отпечаток с отпечатком на сервере (например, через командную строку):';

  @override
  String get logCertConfirmTrust => 'Доверять и продолжить';

  @override
  String get logBackTooltip => 'Назад';

  @override
  String get logTitle => 'Подключение к Nextcloud';

  @override
  String get logSubtitle =>
      'Любой сервер WebDAV или Nextcloud (VPS, собственный сервер, локальная сеть). Без стороннего облака.';

  @override
  String get logServerUrlLabel => 'Адрес сервера';

  @override
  String get logServerUrlHint => 'https://cloud.example.com';

  @override
  String get logServerUrlRequired => 'Введите адрес сервера';

  @override
  String get logServerUrlInvalid =>
      'Адрес должен начинаться с http:// или https://';

  @override
  String get logUsernameLabel => 'Имя пользователя';

  @override
  String get logUsernameRequired => 'Введите имя пользователя';

  @override
  String get logPasswordLabel => 'Пароль / пароль приложения';

  @override
  String get logPasswordRequired => 'Введите пароль';

  @override
  String get logAppPasswordHint =>
      'Рекомендуется использовать пароль приложения из настроек Nextcloud.';

  @override
  String get logServerTypeNextcloud => 'Nextcloud / ownCloud';

  @override
  String get logServerTypeWebdav => 'Другой сервер WebDAV';

  @override
  String get logServerUrlHintWebdav => 'https://dav.example.com/folder';

  @override
  String get logWebdavExperimental =>
      'Поддержка обычных серверов WebDAV (Synology, Seafile, rclone и др.) экспериментальная: полностью проверен только Nextcloud. Храните резервные копии блокнотов.';

  @override
  String get logWebdavUrlHint =>
      'Полный адрес WebDAV с путём (например, Synology https://nas:5006/home, Seafile https://server/seafdav). На обычных серверах WebDAV обмен ссылками недоступен.';

  @override
  String get logConnectButton => 'Подключить';

  @override
  String get chromeBackToLibraryTooltip => 'Вернуться в библиотеку';

  @override
  String get chromeLibrary => 'Библиотека';

  @override
  String get chromeUnsaved => 'Не сохранено';

  @override
  String get chromeMouseDrawsTooltip =>
      'Мышь рисует. Нажмите, чтобы переключиться на выделение';

  @override
  String get chromeMouseSelectsTooltip =>
      'Мышь выделяет элементы. Нажмите, чтобы переключиться на рисование';

  @override
  String get chromeUndo => 'Отменить';

  @override
  String get chromeRedo => 'Повторить';

  @override
  String get chromeAllPages => 'Все страницы';

  @override
  String get chromePrevPage => 'Предыдущая страница';

  @override
  String get chromeNextPage => 'Следующая страница';

  @override
  String get chromePinPages => 'Закрепить рядом со страницей';

  @override
  String get chromeUnpinPages => 'Открепить страницы';

  @override
  String chromePageIndicator(String current, int total) {
    return '$current / $total';
  }

  @override
  String get chromePageShort => 'Страница';

  @override
  String get chromeAddPage => 'Добавить страницу';

  @override
  String get chromeSymbols => 'Символы';

  @override
  String get chromeExport => 'Экспорт';

  @override
  String get chromeMore => 'Ещё';

  @override
  String get chromeInsert => 'Вставить';

  @override
  String get chromeToolPen => 'Перо · P';

  @override
  String get chromeToolHighlighter => 'Маркер';

  @override
  String get chromeToolEraser => 'Ластик · E';

  @override
  String get chromeToolLasso => 'Лассо · L';

  @override
  String get chromeToolText => 'Текст · T';

  @override
  String get chromeToolLaser => 'Лазер';

  @override
  String get chromeToolPan => 'Рука · H';

  @override
  String get chromeDragToMoveBar => 'Перетащите для перемещения панели';

  @override
  String get chromeHoldForOptions =>
      'Удерживайте или нажмите правой кнопкой для настроек';

  @override
  String chromeQuickPen(int n) {
    return 'Быстрое перо $n';
  }

  @override
  String get chromeAutoShape => 'Распознавание фигур';

  @override
  String get chromeLabelPen => 'Перо';

  @override
  String get chromeLabelBallpoint => 'Шариковая ручка';

  @override
  String get chromeLabelBrush => 'Кисть';

  @override
  String get chromeLabelCalligraphy => 'Каллиграфия';

  @override
  String get chromeLabelEraser => 'Ластик';

  @override
  String get chromeLabelLasso => 'Лассо';

  @override
  String get chromeLabelText => 'Текст';

  @override
  String get chromeLabelShape => 'Фигура';

  @override
  String get chromeLabelImage => 'Изображение';

  @override
  String get chromeLabelPan => 'Рука';

  @override
  String get chromeColorSection => 'Цвет';

  @override
  String get chromeColorEditHint =>
      'Нажмите и удерживайте цвет, чтобы изменить его';

  @override
  String get chromeRecentColors => 'Недавние';

  @override
  String get chromeThicknessSection => 'Толщина';

  @override
  String chromeThicknessPx(String value) {
    return '$value пикс.';
  }

  @override
  String get chromePreview => 'Предпросмотр';

  @override
  String get chromeModeSection => 'Режим';

  @override
  String get chromeEraserPerArea => 'По области';

  @override
  String get chromeEraserPerStroke => 'Целыми штрихами';

  @override
  String get chromeSizeSection => 'Размер';

  @override
  String get chromePresetOverwrite => 'Заменить текущими настройками';

  @override
  String get chromePresetReset => 'Сбросить до значений по умолчанию';

  @override
  String get chromeNoPages => 'Нет страниц';

  @override
  String chromePrevPageTooltip(int number) {
    return 'Предыдущая страница $number. Нажмите для перехода назад';
  }

  @override
  String chromePageOfChapterTooltip(int number, int globalNumber) {
    return 'Страница $number главы · страница $globalNumber блокнота';
  }

  @override
  String chromePageTooltip(int number) {
    return 'Страница $number';
  }

  @override
  String get chromeHexLabel => 'Шестнадцатеричный код';

  @override
  String get chromeCancel => 'Отмена';

  @override
  String get chromeApply => 'Применить';

  @override
  String get pmCreateChapterFirst => 'Сначала создайте хотя бы одну главу.';

  @override
  String pmDeletePagesConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'страницы ($count)',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страницу',
    );
    return 'Удалить $_temp0?';
  }

  @override
  String get pmActionCannotBeUndone => 'Это действие нельзя отменить.';

  @override
  String get pmCancel => 'Отмена';

  @override
  String get pmDelete => 'Удалить';

  @override
  String pmSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Выбрано: $count',
      many: 'Выбрано: $count',
      few: 'Выбрано: $count',
      one: 'Выбрано: $count',
    );
    return '$_temp0';
  }

  @override
  String get pmGoToPageTooltip => 'Перейти к странице…';

  @override
  String get pmAddPage => 'Добавить страницу';

  @override
  String get pmClose => 'Закрыть';

  @override
  String get pmNewChapter => 'Новая глава';

  @override
  String get pmChapterNameHint => 'Название главы';

  @override
  String pmPageDeleted(int number) {
    return 'Страница $number удалена';
  }

  @override
  String get pmUndo => 'Отменить';

  @override
  String get pmAssignChapter => 'Отнести к главе';

  @override
  String get pmRename => 'Переименовать';

  @override
  String get pmRenameChapter => 'Переименовать главу';

  @override
  String get pmDeleteChapter => 'Удалить главу';

  @override
  String pmDeleteChapterConfirm(String title) {
    return 'Удалить «$title»? Её страницы останутся без главы.';
  }

  @override
  String get pmGoToPage => 'Перейти к странице';

  @override
  String pmPageRangeHint(int max) {
    return '1–$max';
  }

  @override
  String get pmGo => 'Перейти';

  @override
  String get pmOk => 'ОК';

  @override
  String get pmInsertBefore => 'Вставить перед';

  @override
  String get pmInsertAfter => 'Вставить после';

  @override
  String get pmDuplicate => 'Дублировать';

  @override
  String get pmMoveTo => 'Переместить к странице…';

  @override
  String get pmMove => 'Переместить';

  @override
  String get pmMoveToPage => 'Переместить к странице';

  @override
  String get pmChapterEllipsis => 'Глава…';

  @override
  String get pmCorruptAssetTooltip =>
      'Ресурс на сервере повреждён (файл неполный). Для восстановления повторно импортируйте исходный PDF.';

  @override
  String get pmLoadingImageTooltip => 'Загрузка изображения с сервера…';

  @override
  String get tedInsertTextTitle => 'Вставить текст';

  @override
  String get tedEditTextTitle => 'Редактировать текст';

  @override
  String get tedBoldTooltip => 'Полужирный (Ctrl+B)';

  @override
  String get tedItalicTooltip => 'Курсив (Ctrl+I)';

  @override
  String get tedUnderlineTooltip => 'Подчёркнутый (Ctrl+U)';

  @override
  String get tedStrikethroughTooltip => 'Зачёркнутый';

  @override
  String get tedAlignLeft => 'По левому краю';

  @override
  String get tedAlignCenter => 'По центру';

  @override
  String get tedAlignRight => 'По правому краю';

  @override
  String get tedWriteHereHint => 'Пишите здесь…';

  @override
  String get tedCancel => 'Отмена';

  @override
  String get tedInsert => 'Вставить';

  @override
  String get cropTitle => 'Обрезать изображение';

  @override
  String get cropCancel => 'Отмена';

  @override
  String get cropConfirm => 'Обрезать';

  @override
  String get imgFontSmaller => 'Уменьшить размер текста';

  @override
  String get imgFontLarger => 'Увеличить размер текста';

  @override
  String get imgCrop => 'Обрезать';

  @override
  String get imgCopy => 'Копировать';

  @override
  String get imgUnlock => 'Разблокировать';

  @override
  String get imgLock => 'Заблокировать';

  @override
  String get imgDelete => 'Удалить';

  @override
  String get imgDeselect => 'Снять выделение';

  @override
  String get imgMoreActions => 'Другие действия';

  @override
  String get imgBringToFront => 'На передний план';

  @override
  String get imgSendToBack => 'На задний план';

  @override
  String get imgComment => 'Комментарий';

  @override
  String get imgFlipHChecked => 'Отразить по горизонтали ✓';

  @override
  String get imgFlipH => 'Отразить по горизонтали';

  @override
  String get imgCut => 'Вырезать';

  @override
  String get syncOkTooltip => 'Синхронизировано';

  @override
  String get syncPendingTooltip => 'Синхронизация…';

  @override
  String get syncOfflineTooltip => 'Нет сети';

  @override
  String get syncConflictTooltip => 'Конфликт';

  @override
  String get confDecideLater => 'Решить позже';

  @override
  String confTitlePageDeletedElsewhere(int pageNumber) {
    return 'Страница $pageNumber удалена на другом устройстве';
  }

  @override
  String confTitleConflictPage(int pageNumber) {
    return 'Конфликт: страница $pageNumber';
  }

  @override
  String get confDeletionExplainer =>
      'Вы изменили эту страницу, но на другом устройстве она была удалена. Сохранить её или удалить?';

  @override
  String get confKeepPage => 'Сохранить страницу';

  @override
  String get confLocalYours => 'Локальная версия (ваша)';

  @override
  String get confRemoteOtherDevice => 'Удалённая версия (другое устройство)';

  @override
  String get confKeepAllLocal => 'Сохранить все локальные версии';

  @override
  String get confAcceptAllRemote => 'Принять все удалённые версии';

  @override
  String confProgressIndicator(int current, int total, num decided) {
    String _temp0 = intl.Intl.pluralLogic(
      decided,
      locale: localeName,
      other: 'решено: $decided',
      many: 'решено: $decided',
      few: 'решено: $decided',
      one: 'решено: $decided',
    );
    return '$current / $total ($_temp0)';
  }

  @override
  String get confApplyChoices => 'Применить решения';

  @override
  String confDecidedProgress(int decided, num total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'решено',
      many: 'решено',
      few: 'решено',
      one: 'решено',
    );
    return '$decided/$total $_temp0';
  }

  @override
  String get confJumpToConflict => 'Перейти к конфликту';

  @override
  String confJumpDecidedCount(int decided, int total) {
    return 'Решено: $decided/$total';
  }

  @override
  String confJumpItemPage(int pageNumber) {
    return 'Стр. $pageNumber';
  }

  @override
  String confJumpItemPageWithChapter(int pageNumber, String chapterName) {
    return 'Стр. $pageNumber · $chapterName';
  }

  @override
  String get confDismissDialogTitle => 'Отменить?';

  @override
  String get confDismissDialogBody =>
      'Неприменённые решения будут потеряны. Локальная версия сохранится.';

  @override
  String get confContinue => 'Продолжить';

  @override
  String get confCancel => 'Отмена';

  @override
  String get confModifiedJustNow => 'Только что';

  @override
  String confModifiedMinutesAgo(int minutes) {
    return '$minutes мин. назад';
  }

  @override
  String confModifiedHoursAgo(num hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours часа назад',
      many: '$hours часов назад',
      few: '$hours часа назад',
      one: '$hours час назад',
    );
    return '$_temp0';
  }

  @override
  String get confDeletePage => 'Удалить страницу';

  @override
  String get confAsOnOtherDevice => 'Как на другом устройстве';

  @override
  String get symNewLibraryTitle => 'Новая библиотека';

  @override
  String get symNewLibraryHint => 'Введите название библиотеки';

  @override
  String get symRenameLibraryTitle => 'Переименовать библиотеку';

  @override
  String get symNewNameHint => 'Новое название';

  @override
  String get symDeleteLibraryTitle => 'Удалить библиотеку';

  @override
  String symDeleteLibraryConfirm(String name) {
    return 'Удалить «$name» и все её символы?';
  }

  @override
  String get symCancel => 'Отмена';

  @override
  String get symDelete => 'Удалить';

  @override
  String get symRenameSymbolTitle => 'Переименовать символ';

  @override
  String get symPanelTitle => 'Библиотеки символов';

  @override
  String get symNoLibraries => 'Нет библиотек';

  @override
  String get symNew => 'Создать';

  @override
  String get symSelectLibrary => 'Выберите библиотеку';

  @override
  String get symNoSymbolsHint =>
      'Нет символов\nВыделите элементы лассо и нажмите ✚';

  @override
  String get symLassoSaveHint =>
      'Выделите элементы лассо → ✚, чтобы сохранить в активную библиотеку';

  @override
  String get symRename => 'Переименовать';

  @override
  String get symInsert => 'Вставить';

  @override
  String get symOk => 'ОК';

  @override
  String get rcbBannerTitle => 'Изменения с другого устройства';

  @override
  String get rcbSeeDetails => 'Подробнее';

  @override
  String get rcbDismiss => 'Скрыть';

  @override
  String get rcbIncomingChanges => 'Входящие изменения';

  @override
  String get rcbTapPageHint =>
      'Коснитесь страницы, чтобы применить изменения и перейти к ней';

  @override
  String rcbNewImagesCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Новых изображений: $count',
      many: '$count новых изображений',
      few: '$count новых изображения',
      one: '$count новое изображение',
    );
    return '$_temp0';
  }

  @override
  String get rcbKeepMine => 'Оставить мою версию';

  @override
  String get rcbApplyAll => 'Применить всё';

  @override
  String get rcbBadgeNew => 'НОВОЕ';

  @override
  String get rcbBadgeModified => 'ИЗМЕНЕНО';

  @override
  String rcbPageTitle(int pageNumber) {
    return 'Страница $pageNumber';
  }

  @override
  String get rcbContentUpdated => 'Содержимое обновлено';

  @override
  String rcbSummaryModifiedPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Изменено страниц: $count',
      many: 'Изменено $count страниц',
      few: 'Изменены $count страницы',
      one: 'Изменена $count страница',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryNewPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Новых: $count',
      many: '$count новых',
      few: '$count новые',
      one: '$count новая',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryImages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Изображений: $count',
      many: '$count изображений',
      few: '$count изображения',
      one: '$count изображение',
    );
    return '$_temp0';
  }

  @override
  String get rcbChangesDetected => 'Обнаружены изменения';

  @override
  String get nbUntitled => 'Без названия';

  @override
  String get nbDefaultChapterTitle => 'Глава 1';

  @override
  String get nbOpeningNotebook => 'Открытие блокнота…';

  @override
  String get nbDownloadingNotebook => 'Загрузка блокнота…';

  @override
  String get nbNotOnDeviceYet => 'Его ещё нет на этом устройстве.';

  @override
  String get nbNoLocalCopyOffline =>
      'Локальная копия блокнота отсутствует, а сервер не подключён.';

  @override
  String get nbServerDown =>
      'Сервер не отвечает, поэтому блокнот сейчас нельзя скачать. Повторите попытку, когда он снова будет доступен.';

  @override
  String nbHalfUploaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ещё не загружено страниц этого блокнота: $count',
      many: '$count страниц этого блокнота ещё не загружены',
      few: '$count страницы этого блокнота ещё не загружены',
      one: '$count страница этого блокнота ещё не загружена',
    );
    return '$_temp0. Откройте его на устройстве, где вы его писали, и дождитесь окончания загрузки.';
  }

  @override
  String nbOpenFailed(String error) {
    return 'Не удалось открыть: $error';
  }

  @override
  String get nbSortModifiedDesc => 'По дате изменения (сначала новые)';

  @override
  String get nbSortModifiedAsc => 'По дате изменения (сначала старые)';

  @override
  String get nbSortTitleAsc => 'По названию А→Я';

  @override
  String get nbSortTitleDesc => 'По названию Я→А';

  @override
  String get nbSortCreatedDesc => 'По дате создания (сначала новые)';

  @override
  String get nbSortCreatedAsc => 'По дате создания (сначала старые)';

  @override
  String get nbSortColorGroup => 'По цвету обложки';

  @override
  String cvFormatTooNew(int fileVersion, int supportedVersion) {
    return 'Блокнот использует более новый формат (v$fileVersion, поддерживается v$supportedVersion). Обновите AbelNotes, чтобы открыть его.';
  }

  @override
  String get setLanguageSystem => 'Язык системы';

  @override
  String get setLanguageEnglish => 'English';

  @override
  String get setLanguageSpanish => 'Español';

  @override
  String get onbAppName => 'AbelNotes';

  @override
  String get setAboutAppName => 'AbelNotes';

  @override
  String get chromeLabelHighlighter => 'Маркер';

  @override
  String get chromeLabelLaser => 'Лазер';

  @override
  String get importSourceTitle => 'Импорт в библиотеку';

  @override
  String get importSourceNotebook => 'Блокнот .abelnote';

  @override
  String get importSourceObsidian => 'Хранилище Obsidian';

  @override
  String get importSourceObsidianHint => 'Папка файлов Markdown';

  @override
  String get importSourceNotion => 'Экспорт Notion';

  @override
  String get importSourceNotionHint => 'ZIP-файл (Markdown и CSV)';

  @override
  String get importPhaseScanning => 'Сканирование источника…';

  @override
  String importPhaseParsing(int current, int total) {
    return 'Чтение файла $current из $total';
  }

  @override
  String importPhasePaginating(int current, int total) {
    return 'Разбиение на страницы: глава $current из $total';
  }

  @override
  String get importPhasePackaging => 'Создание блокнота…';

  @override
  String get importCancel => 'Отмена';

  @override
  String get importCancelled => 'Импорт отменён';

  @override
  String importReportTitle(int count) {
    return 'Предупреждений при импорте: $count';
  }

  @override
  String get importReportCopy => 'Копировать';

  @override
  String get importReportClose => 'Закрыть';

  @override
  String get importSourceOneNote => 'Файл OneNote';

  @override
  String get importSourceOneNoteHint => 'Раздел .one или блокнот .onetoc2';

  @override
  String get importSourceSamsung => 'Файл Samsung Notes';

  @override
  String get importSourceSamsungHint =>
      'Заметка .sdocx (в Samsung Notes: «Сохранить как файл»)';

  @override
  String get importSourceSquid => 'Файлы Squid Notes';

  @override
  String get importSourceSquidHint =>
      'Заметки .squidnote, можно выбрать несколько сразу; добавьте notes.manifest, чтобы сохранить папки как теги';

  @override
  String get libImportInviteTitle => 'Заметки в другом приложении?';

  @override
  String get libImportInviteBody =>
      'Импортируйте их. Оригиналы останутся без изменений.';

  @override
  String get libImportInviteLater => 'Не сейчас';

  @override
  String get setOpenSourceLicenses => 'Лицензии открытого ПО';

  @override
  String get setOpenSourceLicensesSub => 'Сторонние компоненты приложения';

  @override
  String get csBackToContent => 'Вернуться к содержимому';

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
  String get qlTrashDeletedNow => 'Удалено только что';

  @override
  String qlTrashDeletedMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалено $count минуты назад',
      many: 'Удалено $count минут назад',
      few: 'Удалено $count минуты назад',
      one: 'Удалено $count минуту назад',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалено $count часа назад',
      many: 'Удалено $count часов назад',
      few: 'Удалено $count часа назад',
      one: 'Удалено $count час назад',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалено $count дня назад',
      many: 'Удалено $count дней назад',
      few: 'Удалено $count дня назад',
      one: 'Удалено $count день назад',
    );
    return '$_temp0';
  }

  @override
  String get qlAdvancedLocalOnly =>
      'Эти средства восстановления доступны только при подключённом сервере или Google Диске.';

  @override
  String get qlNameRequired => 'Введите название';

  @override
  String get qlDuplicate => 'Создать копию';

  @override
  String qlDuplicateTitle(String title) {
    return '$title (копия)';
  }

  @override
  String get qlDuplicated => 'Копия блокнота создана';

  @override
  String get qlDuplicateNoLocalCopy =>
      'Блокнота нет на устройстве. Сначала откройте его для загрузки, затем создайте копию.';

  @override
  String get qlDeleteOrphanBody =>
      'На устройстве не осталось копии блокнота, поэтому восстанавливать нечего. Он будет удалён из библиотеки.';

  @override
  String get qlDeletedNoTrash =>
      'Удалено. Копии на устройстве не было, поэтому блокнот не попал в корзину.';

  @override
  String get qlDeleteNeedsCopy =>
      'Блокнота нет на устройстве, и его не удалось загрузить для сохранения в корзине. Ничего не удалено: повторите попытку при наличии сети.';

  @override
  String get qlOpenCorrupt =>
      'Данные блокнота повреждены, открыть его невозможно.';

  @override
  String qlSearchNoResults(String query) {
    return 'Блокноты по запросу «$query» не найдены.';
  }

  @override
  String get qcMouseSelectHint =>
      'При активном инструменте пера мышь выделяет элементы. Чтобы рисовать мышью, включите соответствующую настройку.';

  @override
  String get qcMouseDrawEnable => 'Рисовать мышью';

  @override
  String qiIssueRemoteImage(String arg) {
    return 'Изображение с сервера не загружено: $arg';
  }

  @override
  String qiIssueImageNotFound(String arg) {
    return 'Изображение не найдено: $arg';
  }

  @override
  String qiIssueImageUnreadable(String arg) {
    return 'Не удалось прочитать изображение: $arg';
  }

  @override
  String qiIssueAttachmentUnsupported(String arg) {
    return 'Неподдерживаемое вложение (только изображения): $arg';
  }

  @override
  String qiIssueAttachmentTooLarge(String arg) {
    return 'Вложение слишком большое, пропущено: $arg';
  }

  @override
  String qiIssueEmbedUnsupported(String arg) {
    return 'Встроенный файл не импортирован (поддерживаются изображения и заметки): $arg';
  }

  @override
  String qiIssueNoteEmbedNotFound(String arg) {
    return 'Встроенная заметка не найдена: $arg';
  }

  @override
  String qiIssueNoteEmbedSkipped(String arg) {
    return 'Содержимое встроенной заметки не развёрнуто (циклическая ссылка или слишком глубокая вложенность): $arg';
  }

  @override
  String get qiIssueFileUnreadable => 'Не удалось прочитать файл';

  @override
  String qiIssueFileTooLarge(int count) {
    return 'Файл слишком большой ($count МБ), пропущен';
  }

  @override
  String get qiIssueEncodingFallback =>
      'Текст не является корректным UTF-8 и прочитан в кодировке Latin-1';

  @override
  String get qiIssueCsvUnreadable => 'Не удалось прочитать таблицу';

  @override
  String qiIssueZipEntryTooLarge(int count) {
    return 'Элемент архива слишком большой ($count МБ), пропущен';
  }

  @override
  String qiIssueZipTotalTooLarge(int count) {
    return 'Содержимое архива превышает $count МБ, остальные файлы пропущены';
  }

  @override
  String qiIssueHiddenFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Пропущено заметок из скрытых папок: $count',
      many: 'Пропущено $count заметок из скрытых папок',
      few: 'Пропущены $count заметки из скрытых папок',
      one: 'Пропущена $count заметка из скрытых папок',
    );
    return '$_temp0';
  }

  @override
  String qiIssueTooManyChapters(int count) {
    return 'Глав: $count. Попробуйте импортировать вложенные папки по отдельности.';
  }

  @override
  String qiIssuePagesTruncated(int count) {
    return 'Заметка обрезана после $count страниц';
  }

  @override
  String qiIssueOneNoteSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Пропущено неподдерживаемых элементов: $count',
      many: 'Пропущено $count неподдерживаемых элементов',
      few: 'Пропущены $count неподдерживаемых элемента',
      one: 'Пропущен $count неподдерживаемый элемент',
    );
    return '$_temp0';
  }

  @override
  String get qiIssueSquidPageUnreadable => 'Не удалось прочитать страницу';

  @override
  String get qiIssueSquidPdfUnavailable =>
      'Не удалось открыть PDF, его страницы остаются на чистой бумаге';

  @override
  String get qiIssueSquidTemplateUnavailable =>
      'Не удалось нарисовать шаблон, его страницы остаются на чистой бумаге';

  @override
  String qiIssueSquidSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Пропущено неподдерживаемых элементов (фигуры): $count',
      many: 'Пропущено $count неподдерживаемых элементов (фигуры)',
      few: 'Пропущены $count неподдерживаемых элемента (фигуры)',
      one: 'Пропущен $count неподдерживаемый элемент (фигура)',
    );
    return '$_temp0';
  }

  @override
  String get qiErrNoMarkdown => 'В выбранной папке нет файлов Markdown (.md)';

  @override
  String get qiErrNoNotionContent =>
      'В ZIP нет файлов .md или .csv: используйте экспорт Notion в формате «Markdown и CSV»';

  @override
  String get qiErrNothingImportable => 'Нет содержимого для импорта';

  @override
  String get qiErrZipUnreadable =>
      'ZIP повреждён или не является корректным архивом';

  @override
  String get qiErrNoOneNotePages => 'В файле нет страниц для импорта';

  @override
  String get qiErrUnexpected => 'непредвиденная ошибка';

  @override
  String qiOneNoteSection(int n) {
    return 'Раздел $n';
  }

  @override
  String get qiOneNotePage => 'Страница';

  @override
  String get qiPdfNotPdf => 'Файл не является корректным PDF';

  @override
  String get qiPdfCorrupt =>
      'PDF повреждён или неполон, прочитать его невозможно';

  @override
  String get qiPdfEmpty => 'В PDF нет страниц';

  @override
  String get qiPdfUnsupported =>
      'PDF использует неподдерживаемый способ защиты или функцию';

  @override
  String get qiPdfPasswordCancelled => 'Импорт отменён: пароль не введён';

  @override
  String get qiPdfImportFailed => 'Не удалось импортировать PDF';

  @override
  String get qiPdfPasswordTitle => 'PDF защищён паролем';

  @override
  String get qiPdfPasswordBody => 'Введите пароль для импорта PDF.';

  @override
  String get qiPdfPasswordHint => 'Пароль';

  @override
  String get qiPdfPasswordWrong => 'Неверный пароль, повторите попытку';

  @override
  String get qiPdfPasswordOpen => 'Открыть';

  @override
  String qiPdfPageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц в PDF: $count.',
      many: 'В PDF $count страниц.',
      few: 'В PDF $count страницы.',
      one: 'В PDF $count страница.',
    );
    return '$_temp0';
  }

  @override
  String qiPdfStartOutOfRange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц в PDF: $count.',
      many: 'В PDF $count страниц.',
      few: 'В PDF $count страницы.',
      one: 'В PDF $count страница.',
    );
    return '$_temp0 Номер начальной страницы вне допустимого диапазона.';
  }

  @override
  String get qsReauthBanner =>
      'Сервер больше не принимает ваши учётные данные. Изменения сохранены на устройстве и будут синхронизированы после повторного входа.';

  @override
  String get qsDriveReauthBanner =>
      'Войдите в Google Диск заново. Изменения сохранены на устройстве и будут синхронизированы после входа.';

  @override
  String get qsBrowserStorageFull =>
      'В хранилище браузера не осталось места: последние изменения могут потеряться при перезагрузке страницы. Экспортируйте блокноты или освободите место.';

  @override
  String get qsReauthAction => 'Войти заново';

  @override
  String qsDeletedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'На другом устройстве удалено блокнотов: $count. Локальные данные останутся только здесь.',
      many:
          'На другом устройстве удалено $count блокнотов. Локальные данные останутся только здесь.',
      few:
          'На другом устройстве удалены $count блокнота. Локальные данные останутся только здесь.',
      one:
          'На другом устройстве удалён $count блокнот. Локальные данные останутся только здесь.',
    );
    return '$_temp0';
  }

  @override
  String get qsDeletedElsewhereHint =>
      'Нажмите и удерживайте блокнот, затем выберите «Возобновить синхронизацию блокнота», чтобы снова загрузить его.';

  @override
  String get qsRefreshTooltip => 'Обновить с сервера';

  @override
  String get qsResumeSyncPending =>
      'Сервер недоступен. Блокнот будет загружен при восстановлении связи.';

  @override
  String get qsResumeSyncUploaded =>
      'Загружено. Синхронизация блокнота возобновлена.';

  @override
  String get qsNoServerConnected => 'Сервер не подключён.';

  @override
  String get qsLoginWrongCredentials =>
      'Сервер отклонил имя пользователя или пароль.';

  @override
  String get qsLoginNotAServer =>
      'По этому адресу не найден сервер Nextcloud или WebDAV. Проверьте адрес.';

  @override
  String get qsLoginUnreachable =>
      'Не удаётся подключиться к серверу. Проверьте адрес и соединение.';

  @override
  String get qsLoginThrottled =>
      'Слишком много попыток. Сервер просит подождать перед повторным входом.';

  @override
  String get qsLoginServerError =>
      'Сервер вернул ошибку. Повторите попытку позже.';

  @override
  String get quPenNoMonitor => 'Активный монитор не найден.';

  @override
  String get quPenNoDevice => 'Устройство перьевого ввода не найдено.';

  @override
  String get quPenBadGeometry => 'Некорректная геометрия рабочего стола.';

  @override
  String quPenToolMissing(String tool) {
    return 'Утилита $tool не найдена.';
  }

  @override
  String quPenToolFailed(String tool) {
    return 'Ошибка утилиты $tool.';
  }

  @override
  String get quDiffStrokes => 'Штрихи';

  @override
  String get quDiffImages => 'Изображения';

  @override
  String get quDiffShapes => 'Фигуры';

  @override
  String get quDiffTexts => 'Текст';

  @override
  String get quDefaultChapter => 'Глава 1';

  @override
  String qtNeedsOpenToUpload(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Блокнотов, изменённых также в другом месте: $count ($names)',
      many: '$count блокнотов также изменены в другом месте: $names',
      few: '$count блокнота также изменены в другом месте: $names',
      one: '$count блокнот также изменён в другом месте: $names',
    );
    return '$_temp0';
  }

  @override
  String get qtNeedsOpenToUploadHint =>
      'Откройте, чтобы объединить и загрузить изменения.';

  @override
  String get qtResumeSyncNeedsOpen =>
      'Синхронизация блокнота возобновлена. Откройте его, чтобы объединить изменения с другого устройства.';

  @override
  String libImportSuccessMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Импортировано блокнотов: $count',
      many: 'Импортировано $count блокнотов',
      few: 'Импортированы $count блокнота',
      one: 'Импортирован $count блокнот',
    );
    return '$_temp0';
  }

  @override
  String libImportBatchSummary(int imported, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: 'Импортировано блокнотов: $imported',
      many: 'Импортировано $imported блокнотов',
      few: 'Импортированы $imported блокнота',
      one: 'Импортирован $imported блокнот',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: 'файлов с ошибкой: $failed',
      many: '$failed файлов с ошибкой',
      few: '$failed файла с ошибкой',
      one: '$failed файл с ошибкой',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String get pgtTitlePages => 'Страницы';

  @override
  String pgtEyebrow(String notebook, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '$notebook · $_temp0';
  }

  @override
  String get pgtSelect => 'Выбрать';

  @override
  String get pgtSelectPages => 'Выбрать страницы';

  @override
  String get pgtAll => 'Все';

  @override
  String get pgtNone => 'Ни одной';

  @override
  String get pgtDone => 'Готово';

  @override
  String get pgtNoChapter => 'Без главы';

  @override
  String get pgtCopy => 'Копировать';

  @override
  String get pgtMove => 'Переместить';

  @override
  String get pgtTagMoving => 'перемещение';

  @override
  String get pgtHintPlaceMove =>
      'Коснитесь страницы, чтобы разместить выбранные страницы после неё, или её левого края, чтобы разместить их перед ней. До подтверждения ничего не изменится.';

  @override
  String get pgtHintPlaceCopy =>
      'Коснитесь страницы, чтобы разместить копии после неё, или её левого края, чтобы разместить их перед ней.';

  @override
  String get pgtMoveHere => 'Переместить сюда';

  @override
  String get pgtPasteHere => 'Вставить сюда';

  @override
  String get pgtMoveShort => 'Переместить';

  @override
  String get pgtPasteShort => 'Вставить';

  @override
  String pgtPasteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'страницы ($count)',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страницу',
    );
    return 'Вставить $_temp0';
  }

  @override
  String pgtPasteCountShort(int count) {
    return 'Вставить: $count';
  }

  @override
  String get pgtThisNotebook => 'Этот блокнот';

  @override
  String get pgtAnotherNotebook => 'Другой блокнот…';

  @override
  String pgtMoveToNb(String notebook) {
    return 'Переместить в «$notebook»';
  }

  @override
  String pgtPasteIntoNb(String notebook) {
    return 'Вставить в «$notebook»';
  }

  @override
  String get pgtPosStart => 'В начало';

  @override
  String pgtPosAfter(int page) {
    return 'После страницы $page';
  }

  @override
  String get pgtPosEnd => 'В конец';

  @override
  String pgtPosChapterEnd(String chapter) {
    return 'В конец главы «$chapter»';
  }

  @override
  String get pgtChapterMenuHead => 'Глава для страниц';

  @override
  String pgtTrayMoving(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '$_temp0 · перемещение';
  }

  @override
  String pgtTrayCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '$_temp0 · скопировано';
  }

  @override
  String get pgtSavedShort => 'Сохранено';

  @override
  String get pgtSavedLong =>
      'Сохранено на этом устройстве. Данные не потеряются при закрытии приложения.';

  @override
  String pgtFrom(String notebook) {
    return 'из «$notebook»';
  }

  @override
  String pgtFromChapter(String notebook, String chapter) {
    return 'из «$notebook» › $chapter';
  }

  @override
  String pgtFromSeveral(String notebook) {
    return 'из «$notebook» › несколько глав';
  }

  @override
  String pgtSourceDeleted(String notebook) {
    return 'Блокнот «$notebook» удалён. Теперь эти страницы являются копией.';
  }

  @override
  String get pgtTrayOptions => 'Настройки буфера страниц';

  @override
  String get pgtCancelMove => 'Отменить перемещение';

  @override
  String get pgtCancelMoveHint => 'Страницы не удалялись';

  @override
  String get pgtClearTray => 'Очистить буфер страниц';

  @override
  String get pgtChooseWhere => 'Выбрать место в списке страниц';

  @override
  String get pgtChooseWhereHint =>
      'Открывает список страниц этого блокнота с готовыми к вставке или перемещению страницами';

  @override
  String pgtOpenSource(String notebook) {
    return 'Открыть «$notebook»';
  }

  @override
  String get pgtOpenSourceHint => 'Источник этих страниц';

  @override
  String get pgtUndo => 'Отменить';

  @override
  String get pgtShow => 'Показать';

  @override
  String pgtChooserTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'страницы ($count)',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страницу',
    );
    return 'Переместить $_temp0 в…';
  }

  @override
  String get pgtRecent => 'Недавние';

  @override
  String get pgtChooserEmpty => 'На этом устройстве нет других блокнотов.';

  @override
  String get pgtBrowseLibrary => 'Открыть библиотеку';

  @override
  String pgtNbPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Страниц: $count',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '$_temp0';
  }

  @override
  String pgtNbChapters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Глав: $count',
      many: '$count глав',
      few: '$count главы',
      one: '$count глава',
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
      other: 'страниц ($count)',
      many: '$count страниц',
      few: '$count страниц',
      one: '$count страницы',
    );
    return 'Выберите блокнот для перемещения $_temp0. Коснитесь обложки или воспользуйтесь меню …';
  }

  @override
  String pgtLibHintPaste(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'страниц ($count)',
      many: '$count страниц',
      few: '$count страниц',
      one: '$count страницы',
    );
    return 'Выберите блокнот для вставки $_temp0. Коснитесь обложки или воспользуйтесь меню …';
  }

  @override
  String pgtBadgeMoving(int count) {
    return 'Перемещается: $count';
  }

  @override
  String pgtCardMoveHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'страницы ($count)',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страницу',
    );
    return 'Переместить сюда $_temp0';
  }

  @override
  String pgtCardPasteHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'страницы ($count)',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страницу',
    );
    return 'Вставить сюда $_temp0';
  }

  @override
  String get pgtWhereStart => 'в начале';

  @override
  String pgtWhereAfter(int page) {
    return 'после страницы $page';
  }

  @override
  String get pgtWhereEnd => 'в конце';

  @override
  String pgtWhereChapterEnd(String chapter) {
    return 'в конце главы «$chapter»';
  }

  @override
  String pgtToastCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Скопировано страниц: $count',
      many: 'Скопировано $count страниц',
      few: 'Скопированы $count страницы',
      one: 'Скопирована $count страница',
    );
    return '$_temp0. Откройте любой блокнот для вставки.';
  }

  @override
  String pgtToastCopiedSkipped(int count, int skipped) {
    return 'Скопировано страниц: $count. Пропущено ещё не загруженных страниц: $skipped.';
  }

  @override
  String pgtToastMoveReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Готово к перемещению страниц: $count.',
      many: '$count страниц готовы к перемещению.',
      few: '$count страницы готовы к перемещению.',
      one: '$count страница готова к перемещению.',
    );
    return '$_temp0 До подтверждения ничего не изменится.';
  }

  @override
  String pgtToastMoveReadySkipped(int count, int skipped) {
    return 'Готово к перемещению страниц: $count. Пропущено ещё не загруженных страниц: $skipped. До подтверждения ничего не изменится.';
  }

  @override
  String pgtToastMoveCancelled(int count, String notebook) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'В блокноте «$notebook» осталось страниц: $count.',
      many: 'В блокноте «$notebook» осталось $count страниц.',
      few: 'В блокноте «$notebook» остались $count страницы.',
      one: 'В блокноте «$notebook» осталась $count страница.',
    );
    return 'Перемещение отменено. $_temp0';
  }

  @override
  String get pgtToastTrayCleared => 'Буфер страниц очищен';

  @override
  String pgtToastPasted(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Вставлено страниц: $count',
      many: 'Вставлено $count страниц',
      few: 'Вставлены $count страницы',
      one: 'Вставлена $count страница',
    );
    return '$_temp0 в «$notebook», $where.';
  }

  @override
  String pgtToastMoved(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Перемещено страниц: $count',
      many: 'Перемещено $count страниц',
      few: 'Перемещены $count страницы',
      one: 'Перемещена $count страница',
    );
    return '$_temp0 в «$notebook», $where.';
  }

  @override
  String pgtToastDuplicated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Создано копий страниц: $count',
      many: 'Созданы копии $count страниц',
      few: 'Созданы копии $count страниц',
      one: 'Создана копия $count страницы',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndone => 'Отменено';

  @override
  String pgtToastTooMany(int max) {
    return 'Буфер вмещает до $max страниц. Выберите меньше.';
  }

  @override
  String get pgtToastNothing =>
      'Страницы ещё загружаются. Повторите попытку позже.';

  @override
  String get pgtToastTrayNotSaved =>
      'Не удалось сохранить буфер на устройстве. При закрытии приложения он будет потерян.';

  @override
  String get pgtToastPagesGone => 'Этих страниц больше нет в блокноте.';

  @override
  String get pgtToastTrayDamaged =>
      'Сохранённый буфер неполон; ничего не вставлено.';

  @override
  String get pgtToastDestFailed =>
      'Не удалось сохранить вставленные страницы. Ничего не изменилось.';

  @override
  String get pgtToastDestUnavailable =>
      'Этот блокнот сейчас нельзя редактировать. Ничего не изменилось.';

  @override
  String pgtToastSourceFailed(String notebook) {
    return 'Страницы добавлены, но удалить их из блокнота «$notebook» не удалось. Они остались в обоих блокнотах; теперь в буфере находится копия.';
  }

  @override
  String pgtToastMoveResumed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'страниц ($count)',
      many: '$count страниц',
      few: '$count страниц',
      one: '$count страницы',
    );
    return 'Завершено прерванное перемещение $_temp0.';
  }

  @override
  String get pgtToastUndoFailed =>
      'Не удалось отменить действие. Проверьте оба блокнота.';

  @override
  String get csTapUndone => 'Отменено';

  @override
  String get csTapRedone => 'Повторено';

  @override
  String get setSectionModules => 'Модули';

  @override
  String get setModulesIntro =>
      'Дополнительные функции. Отключённые модули не используют оперативную память, а страницы, на которых они применялись, остаются без изменений.';

  @override
  String get modStatusReady => 'Готово';

  @override
  String get modStatusLoading => 'Загрузка…';

  @override
  String get modStatusUnavailable => 'Модель не установлена';

  @override
  String get modStatusDisabled => 'Выключено';

  @override
  String modMeta(String version, String license) {
    return 'Версия $version · лицензия $license';
  }

  @override
  String modAssetLicense(String license) {
    return 'Модель: $license';
  }

  @override
  String get modBeta => 'Бета';

  @override
  String get modBetaHint => 'Бесплатно на время тестирования';

  @override
  String get modOnDevice =>
      'Небольшая модель работает на вашем устройстве. Данные не отправляются.';

  @override
  String get modCircuitsName => 'Распознавание электрических схем';

  @override
  String get modCircuitsDesc =>
      'Распознаёт выделенную рукописную электрическую схему и перерисовывает её стандартными условными обозначениями и линиями соединений. Проверьте результат: некоторые компоненты могут быть распознаны неверно.';

  @override
  String get modMathInkName => 'Распознавание формул';

  @override
  String get modMathInkDesc =>
      'Распознаёт выделенную рукописную формулу и преобразует её в редактируемый код LaTeX. Проверьте результат: некоторые символы могут быть распознаны неверно.';

  @override
  String get modTextInkName => 'Рукописный текст в печатный';

  @override
  String get modTextInkDesc =>
      'Преобразует выделенный рукописный текст в печатный, а формулы в нём в LaTeX. Только латиница. Проверьте результат: некоторые слова могут быть распознаны неверно.';

  @override
  String get csRecognizeMathFailed => 'Формула не распознана';

  @override
  String get mathEditTitle => 'Редактировать формулу';

  @override
  String get mathCopyLatex => 'Копировать LaTeX';

  @override
  String get mathLatexCopied => 'LaTeX скопирован';

  @override
  String get mathEditHint => 'Исходный код LaTeX';

  @override
  String get mathEditInvalid => 'Некорректная формула';

  @override
  String get csRecognizeCircuit => 'Распознать схему';

  @override
  String get csRecognizeCircuitFailed => 'Схема не распознана';

  @override
  String get csRecognizeBusy => 'Распознавание…';

  @override
  String get csRecognizeModelMissing => 'Модель распознавания не загружена';

  @override
  String get csRecognizeNoInk => 'В выделении нет рукописных штрихов';

  @override
  String get csRecognizeError => 'Ошибка распознавания';

  @override
  String get csRecognizeImageMissing => 'Изображение ещё не загружено';

  @override
  String get csRecognize => 'Распознать';

  @override
  String get csRecognizedAsFormula => 'Распознано как формула';

  @override
  String get csRecognizedAsText => 'Распознано как текст';

  @override
  String get csRecognizedAsCircuit => 'Распознано как схема';

  @override
  String get csRecognizeChange => 'Изменить';

  @override
  String get csRecognizeAs => 'Распознать как';

  @override
  String get csRecognizeAsFormula => 'Формула';

  @override
  String get csRecognizeAsCircuit => 'Схема';

  @override
  String get csRecognizeAsText => 'Текст';

  @override
  String get csRecognizeDrawing => 'Похоже на рисунок: нечего распознавать';

  @override
  String csRecognizeModuleOff(String module) {
    return 'Модуль «$module» выключен. Включите его в разделе «Настройки → Модули».';
  }

  @override
  String get imgConvertToInk => 'Преобразовать в штрихи';

  @override
  String get csPhotoInkBusy => 'Распознавание рукописного текста…';

  @override
  String get csPhotoInkFailed => 'На изображении не обнаружен рукописный текст';

  @override
  String shareImportTitle(String name) {
    return 'Импорт «$name»';
  }

  @override
  String shareImportTitleMany(int count) {
    return 'Импорт файлов: $count';
  }

  @override
  String get shareImportNewNotebookHint =>
      'Каждая страница PDF станет отдельной страницей';

  @override
  String get shareImportAddTo => 'Добавить в блокнот';

  @override
  String get shareImportDefaultTitle => 'Импортировано';

  @override
  String shareImportWhere(String notebook) {
    return 'Куда добавить в блокноте «$notebook»?';
  }

  @override
  String shareImportEndOf(String chapter) {
    return 'В конце «$chapter»';
  }

  @override
  String get shareImportNewChapterHint => 'После последней главы';

  @override
  String get shareImportAtEnd => 'В конце блокнота';

  @override
  String get csOpenBeside => 'Открыть рядом';

  @override
  String get csOpenBesideSub => 'Читайте другой блокнот, пока пишете в текущем';

  @override
  String get csCloseBeside => 'Закрыть соседний блокнот';

  @override
  String get refPickTitle => 'Выберите блокнот для открытия рядом';

  @override
  String get refNoOthers => 'Других блокнотов нет.';

  @override
  String get refLoadFailed =>
      'Не удалось открыть блокнот. Если его нет на устройстве, необходимо подключение к сети.';

  @override
  String get refZoomIn => 'Увеличить масштаб';

  @override
  String get refZoomOut => 'Уменьшить масштаб';

  @override
  String get refSwapSides => 'Поменять стороны';

  @override
  String get winMirrorBanner =>
      'Только для чтения: блокнот также открыт в другом окне. Содержимое обновляется автоматически.';

  @override
  String get winOpenElsewhere =>
      'Блокнот открыт в другом окне. Закройте его там и повторите попытку.';

  @override
  String get winOpenNewWindow => 'Открыть в новом окне';

  @override
  String get winOpenNewWindowSub =>
      'Читайте страницу на другом экране, пока пишете здесь';

  @override
  String get libDropHint => 'Перетащите для импорта';

  @override
  String get libDropUnsupported =>
      'Эти файлы нельзя импортировать. Попробуйте PDF, изображения, блокноты, OneNote, Notion или папку Obsidian.';

  @override
  String get csDropHint => 'Перетащите сюда для вставки';

  @override
  String get csDropUnsupported =>
      'Сюда можно вставлять только изображения и PDF.';

  @override
  String get donScreenTitle => 'Образцы для отправки';

  @override
  String get donScreenIntro =>
      'Коснитесь образца, чтобы исправить или удалить его, если он не соответствует написанному. Данные не покидают браузер, пока вы не нажмёте «Отправить»: приложения AbelNotes никогда не отправляют рукописный ввод, это делает только эта страница.';

  @override
  String get donPrivacy => 'Политика конфиденциальности';

  @override
  String get donSentHeader => 'Отправленные вами образцы';

  @override
  String donAcceptedTotal(int count) {
    return 'Принято образцов: $count';
  }

  @override
  String get donKeepCode =>
      'Сохраните коды подтверждения: без них нельзя найти, проверить или удалить отправленные образцы.';

  @override
  String donConsentGiven(String date) {
    return 'Согласие дано $date.';
  }

  @override
  String donConsentGivenRepublish(String date) {
    return 'Согласие дано $date, включая публикацию в наборе данных.';
  }

  @override
  String get donWithdraw => 'Отозвать';

  @override
  String donWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Согласие отозвано. Удалено отправок: $count.',
      many: 'Согласие отозвано. Удалено $count отправок.',
      few: 'Согласие отозвано. Удалены $count отправки.',
      one: 'Согласие отозвано. Удалена $count отправка.',
      zero: 'Согласие отозвано.',
    );
    return '$_temp0';
  }

  @override
  String donWithdrawFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Согласие отозвано, но пока не удалось удалить отправки ($count). Для повторной попытки воспользуйтесь кнопкой «Удалить».',
      many:
          'Согласие отозвано, но пока не удалось удалить $count отправок. Для повторной попытки воспользуйтесь кнопкой «Удалить».',
      few:
          'Согласие отозвано, но пока не удалось удалить $count отправки. Для повторной попытки воспользуйтесь кнопкой «Удалить».',
      one:
          'Согласие отозвано, но пока не удалось удалить $count отправку. Для повторной попытки воспользуйтесь кнопкой «Удалить».',
    );
    return '$_temp0';
  }

  @override
  String get donWithdrawTitle => 'Отозвать согласие?';

  @override
  String get donWithdrawBody =>
      'Все перечисленные здесь отправки будут удалены из хранилища и исключены из будущего обучения. Уже обученная на них модель останется без изменений. Перед следующей отправкой потребуется новое согласие.';

  @override
  String donQueueSummary(int toReview, int reviewed) {
    return 'Осталось проверить: $toReview · Проверено: $reviewed';
  }

  @override
  String donSendCount(int count) {
    return 'Отправить ($count)';
  }

  @override
  String donSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Отправлено образцов: $count',
      many: 'Отправлено $count образцов',
      few: 'Отправлены $count образца',
      one: 'Отправлен $count образец',
    );
    return '$_temp0';
  }

  @override
  String get donDeleteTitle => 'Удалить эту отправку?';

  @override
  String get donDeleteBody =>
      'Её образцы удаляются из архива и исключаются из будущего обучения. Уже обученная на них модель останется без изменений.';

  @override
  String get donDelete => 'Удалить';

  @override
  String get donDeleted => 'Отправка удалена';

  @override
  String donParts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Компонентов: $count',
      many: '$count компонентов',
      few: '$count компонента',
      one: '$count компонент',
    );
    return '$_temp0';
  }

  @override
  String get donReviewed => 'Проверено';

  @override
  String get donToReviewShort => 'Нужно проверить';

  @override
  String donStatusAccepted(int count) {
    return 'Принято: $count';
  }

  @override
  String get donStatusRejected => 'не принято';

  @override
  String get donStatusInReview => 'на проверке';

  @override
  String donSamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Образцов: $count',
      many: '$count образцов',
      few: '$count образца',
      one: '$count образец',
    );
    return '$_temp0';
  }

  @override
  String get donCopyCode => 'Копировать код';

  @override
  String get donCodeCopied => 'Код скопирован';

  @override
  String get donErrOffline =>
      'Не удалось связаться с сервером. Повторите попытку позже.';

  @override
  String get donErrBusy =>
      'Сейчас слишком много отправок. Повторите попытку через минуту.';

  @override
  String get donErrFull => 'Достигнут дневной лимит. Повторите попытку завтра.';

  @override
  String get donErrRefused => 'Сервер отклонил образцы.';

  @override
  String get donErrNotFound => 'Отправка не найдена.';

  @override
  String get donErrServer => 'Ошибка сервера. Повторите попытку позже.';

  @override
  String get donConsentTitle => 'Перед отправкой';

  @override
  String get donConsentWhat =>
      'Отправляются штрихи каждого образца (координаты, относительные метки времени и давление) и сведения о том, что изображено (компоненты схемы или формула). Учётная запись, имя, идентификатор устройства и содержимое заметок не отправляются.';

  @override
  String get donConsentWhy =>
      'AbelNotes использует образцы для обучения и тестирования распознавания, работающего на устройстве, чтобы лучше распознавать такой почерк, как ваш. Образцы не публикуются, если вы не отметите последний пункт. Не пишите подписи, имена и другие данные, по которым можно идентифицировать вас или других людей.';

  @override
  String get donConsentReceipt =>
      'При каждой отправке выдаётся код подтверждения, сохранённый в браузере: с ним можно удалить отправку в любое время. Отзыв согласия удаляет все перечисленные отправки.';

  @override
  String get donConsentController =>
      'Кто отвечает за данные, как долго они хранятся и каковы ваши права — см. политику конфиденциальности.';

  @override
  String get donConsentTrain =>
      'Я даю согласие на использование этих образцов проектом AbelNotes для обучения моделей распознавания.';

  @override
  String get donConsentAge =>
      'Мне не менее 16 лет, и мой возраст позволяет дать согласие по законодательству места моего проживания (18 лет в Индии).';

  @override
  String get donConsentRepublish =>
      'AbelNotes также может опубликовать образцы в наборе данных (необязательно).';

  @override
  String get donConsentRepublishNote =>
      'После публикации набора данных отозвать копии, сделанные другими людьми, невозможно: отзыв согласия прекращает только будущую публикацию.';

  @override
  String get donReviewTitle => 'Проверка образца';

  @override
  String get donReset => 'Сбросить';

  @override
  String get donNoParts =>
      'Компонентов не осталось. Удалите образец или добавьте компонент, выделив его рамкой.';

  @override
  String get donReviewHint =>
      'Коснитесь компонента, чтобы исправить или удалить его. Выделите пропущенный компонент рамкой, чтобы добавить его. Для изменения масштаба используйте жест сведения или разведения двух пальцев либо прокрутку.';

  @override
  String get donDiscard => 'Удалить образец';

  @override
  String get donMarkReviewed => 'Всё верно';

  @override
  String get donPickSymbol => 'Что это за компонент?';

  @override
  String get donRemovePart => 'Удалить этот компонент';

  @override
  String get donFitView => 'Вписать в область просмотра';

  @override
  String get symResistor => 'Резистор';

  @override
  String get symCapacitor => 'Конденсатор';

  @override
  String get symCapacitorPolarized => 'Полярный конденсатор';

  @override
  String get symInductor => 'Катушка индуктивности';

  @override
  String get symDiode => 'Диод';

  @override
  String get symVoltageDc => 'Источник постоянного напряжения';

  @override
  String get symVoltageAc => 'Источник переменного напряжения';

  @override
  String get symBattery => 'Батарея';

  @override
  String get symCurrentSource => 'Источник тока';

  @override
  String get symBjt => 'Биполярный транзистор';

  @override
  String get symFet => 'Полевой транзистор';

  @override
  String get symOpamp => 'Операционный усилитель';

  @override
  String get symIc => 'Интегральная схема';

  @override
  String get symTransformer => 'Трансформатор';

  @override
  String get symSwitch => 'Выключатель';

  @override
  String get symGnd => 'Земля';

  @override
  String get symVss => 'Шина питания (VCC/VSS)';

  @override
  String get symJunction => 'Точка соединения';

  @override
  String get symCrossover => 'Пересечение без соединения';

  @override
  String get symTerminal => 'Вывод';

  @override
  String get symArrow => 'Стрелка';

  @override
  String get symText => 'Текст';

  @override
  String get donEmptyGuided =>
      'Образцов пока нет. Напишите несколько формул или символов, и они появятся здесь.';

  @override
  String get donFormulaHintGuided =>
      'Вы написали формулу по заданию. Если написали что-то другое, исправьте код LaTeX или удалите образец.';

  @override
  String get donLatexLabel => 'LaTeX';

  @override
  String get donLatexEmpty => 'Код LaTeX пока отсутствует';

  @override
  String get donLatexTooLong => 'Слишком длинно: не более 1000 символов';

  @override
  String get donLatexNotAscii =>
      'Только символы ASCII: используйте команды LaTeX вместо букв с диакритикой и специальных символов.';

  @override
  String get donLatexInvalid =>
      'Некорректный LaTeX: проверьте скобки и команды';

  @override
  String get donGuidedTitle => 'Образцы для AbelNotes';

  @override
  String get donGuidedIntro =>
      'Напишите то, что видите, так, как писали бы в блокноте, чтобы улучшить распознавание почерка в AbelNotes. Приложения AbelNotes никогда не отправляют рукописный ввод: образцы отправляются только с этой страницы. Они остаются в браузере, пока вы не проверите их и не нажмёте «Отправить».';

  @override
  String get donGuidedFormulas => 'Формулы';

  @override
  String get donGuidedCircuits => 'Условные обозначения схем';

  @override
  String get donGuidedWriteFormula => 'Напишите эту формулу';

  @override
  String get donGuidedDrawSymbol =>
      'Нарисуйте только условное обозначение с короткими выводами';

  @override
  String get donGuidedWriteText => 'Напишите эту подпись';

  @override
  String get donGuidedPadHint => 'Пишите здесь стилусом, пальцем или мышью';

  @override
  String get donGuidedUndo => 'Отменить штрих';

  @override
  String get donGuidedClear => 'Очистить';

  @override
  String get donGuidedSkip => 'Пропустить';

  @override
  String get donGuidedNext => 'Далее';

  @override
  String donGuidedReview(int count) {
    return 'Проверить и отправить ($count)';
  }

  @override
  String get donGuidedFull =>
      'Очередь заполнена: сначала отправьте или удалите часть образцов.';

  @override
  String get donGuidedTabTitle => 'Помощь проекту · AbelNotes';

  @override
  String get srchSection => 'В ваших заметках';

  @override
  String get srchLikely => 'Возможно, здесь: почерк неразборчив';

  @override
  String srchHitsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Совпадений в заметках: $count',
      many: '$count совпадений в заметках',
      few: '$count совпадения в заметках',
      one: '$count совпадение в заметках',
    );
    return '$_temp0';
  }

  @override
  String srchPageN(int page) {
    return 'Страница $page';
  }

  @override
  String srchShowMore(int count) {
    return 'Показать ещё $count';
  }

  @override
  String get srchIndexing => 'Индексация заметок…';

  @override
  String srchNoMatch(String query) {
    return 'Нет заметок, содержащих «$query».';
  }

  @override
  String get findHint => 'Поиск в блокноте…';

  @override
  String get findInNotebook => 'Найти в блокноте';

  @override
  String get findShort => 'Найти';

  @override
  String get findInNotebookSub => 'Печатный текст, формулы и PDF';

  @override
  String findCount(int current, int total) {
    return '$current из $total';
  }

  @override
  String get findNone => 'Совпадений нет';

  @override
  String get findPrevious => 'Предыдущее совпадение (Shift+Enter)';

  @override
  String get findNext => 'Следующее совпадение (Enter)';

  @override
  String get findClose => 'Закрыть (Esc)';

  @override
  String get scanNotes => 'Сканировать заметки';

  @override
  String get scanNotesSub => 'Камера или снимок, бумага или доска';

  @override
  String get scanSearching => 'Ищем лист';

  @override
  String get scanHoldStill => 'Не двигайте камеру';

  @override
  String get scanTooDark => 'Слишком темно: включите свет';

  @override
  String get scanGlare => 'Блик: слегка наклоните телефон';

  @override
  String get scanReady => 'Лист найден';

  @override
  String get scanReadyTap => 'Лист найден: нажмите, чтобы снять';

  @override
  String get scanBoardFills => 'Доска заполняет кадр: нажмите, чтобы снять';

  @override
  String get scanPaper => 'Бумага';

  @override
  String get scanBoard => 'Доска';

  @override
  String get scanAuto => 'Автосъёмка';

  @override
  String get scanAutoShort => 'Авто';

  @override
  String get scanAutoOn => 'вкл.';

  @override
  String get scanAutoOff => 'выкл.';

  @override
  String get scanTorch => 'Свет';

  @override
  String get scanPickPicture => 'Выбрать снимок';

  @override
  String get scanCapture => 'Снять';

  @override
  String get scanClose => 'Закрыть';

  @override
  String get scanCameraDenied =>
      'Доступ к камере запрещён. Его можно разрешить в настройках или выбрать снимок.';

  @override
  String get scanCameraMissing => 'Камера недоступна. Можно выбрать снимок.';

  @override
  String get scanEdges => 'Края';

  @override
  String get scanResult => 'Результат';

  @override
  String get scanDragCorners => 'Перетащите углы на края листа';

  @override
  String get scanNoSheet => 'Лист не найден: перетащите углы на его края';

  @override
  String get scanWholePicture => 'Весь снимок';

  @override
  String get scanFindSheet => 'Найти лист';

  @override
  String get scanRotate => 'Повернуть';

  @override
  String get scanLookScan => 'Скан';

  @override
  String get scanLookOriginal => 'Оригинал';

  @override
  String get scanInsert => 'Вставить снимок';

  @override
  String get scanAsInk => 'Преобразовать в штрихи';

  @override
  String get scanRetake => 'Переснять';

  @override
  String get scanNext => 'Далее';

  @override
  String get scanWorking => 'Выравниваем лист…';

  @override
  String get scanReadFailed => 'Не удалось прочитать снимок';

  @override
  String get qcHandHint =>
      'В режиме «Рука» пальцы двигают страницу. Нажмите на перо, чтобы писать пальцем.';

  @override
  String get qcHandHintAction => 'Перо';

  @override
  String libDefaultNotebookTitle(int n) {
    return 'Блокнот $n';
  }

  @override
  String get chromeFingerMovesTooltip => 'Палец двигает страницу';

  @override
  String get chromeFingerWritesTooltip => 'Палец пишет';

  @override
  String get onbSubtitle => 'Формулы в чистый LaTeX, схемы в чертежи.';

  @override
  String get onbStartWriting => 'Начать писать';

  @override
  String get onbHaveCloud => 'Заметки уже в облаке?';

  @override
  String get onbNextcloudPill => 'Nextcloud';

  @override
  String get libStarterNotebookTitle => 'Мой блокнот';

  @override
  String get backupNudgeTitle =>
      'Сохраните заметки: подключите Google Диск или Nextcloud';

  @override
  String get supportTitle => 'Поддержать AbelNotes';

  @override
  String get supportNudge => 'Нравится AbelNotes?';

  @override
  String get supportNotNow => 'Не сейчас';

  @override
  String get supportNudgeHint => 'От 3 \$ в месяц или один раз';

  @override
  String get supportUsesTitle => 'На что идёт ваш вклад';

  @override
  String get supportUseApple =>
      'Ежегодный взнос Apple, чтобы выпустить AbelNotes на iPad';

  @override
  String get supportUseServers => 'Сайт, веб-приложение и его серверы';

  @override
  String get supportUseTime => 'Время на новые функции и исправления';

  @override
  String get supportNudgeOpen => 'Поддержать на GitHub';

  @override
  String get supportFactOpen => 'Открытый код';

  @override
  String get supportFactYours => 'Ваши данные остаются вашими';

  @override
  String get supportFactNoAds => 'Без рекламы';

  @override
  String get supportNudgeBody =>
      'Бесплатно и останется бесплатным. Независимый проект, который делается в свободное время: небольшой вклад помогает продолжать и выпустить его на iPad.';

  @override
  String get supportAboutBody =>
      'Бесплатно и останется бесплатным. Независимый проект, который делается в свободное время: небольшой вклад помогает продолжать.';

  @override
  String get supportThanks => 'Спасибо, что поддерживаете AbelNotes!';

  @override
  String get setRateOnPlay => 'Оценить в Google Play';

  @override
  String get setRateOnPlaySub => 'Отзыв помогает другим найти AbelNotes.';

  @override
  String get setRateOnPlayAction => 'Оценить';

  @override
  String get setAboutOfflineFoss =>
      'Работает без интернета; синхронизация с Nextcloud или WebDAV необязательна.';

  @override
  String get backupNudgeTitleFoss =>
      'Сохраните заметки: подключите Nextcloud или WebDAV';

  @override
  String get qlAdvancedLocalOnlyFoss =>
      'Эти средства восстановления доступны только при подключённом сервере.';

  @override
  String get qcStylusSwitched => 'Теперь палец двигает страницу';

  @override
  String get qcStylusOnlyHint => 'Палец двигает страницу, пишет только стилус';

  @override
  String get qcStylusKeepFinger => 'Рисовать пальцем';

  @override
  String get qcRecognizeHint =>
      'Обведите формулу или схему лассо и нажмите «Распознать».';

  @override
  String get csRecognizeNothingFound => 'В выделении ничего не распознано.';

  @override
  String get syncLocalOnlyExplain =>
      'Сохранено только на этом устройстве. Подключите облако в настройках, чтобы синхронизировать.';

  @override
  String get syncKeptLocalExplain =>
      'Хранится только на этом устройстве: синхронизация этого блокнота выключена.';

  @override
  String get libNewNotebookSub => 'Страницы, как в бумажном блокноте';

  @override
  String get libNewSketchSub => 'Бесконечный холст';

  @override
  String get e2eTitle => 'Сквозное шифрование';

  @override
  String get e2eOffDesc =>
      'Выключено. Тот, кто управляет сервером, может читать ваши заметки.';

  @override
  String get e2eOnDesc =>
      'Включено. Заметки шифруются на ваших устройствах до отправки: прочитать их могут только устройства с вашей парольной фразой.';

  @override
  String get e2eCheckingDesc => 'Проверка сервера…';

  @override
  String get e2eLockedDesc =>
      'Эта библиотека зашифрована. Разблокируйте её на этом устройстве для синхронизации.';

  @override
  String e2eMigratingDesc(int done, int total) {
    return 'Шифрование библиотеки: $done из $total файлов';
  }

  @override
  String e2eDisablingDesc(int done, int total) {
    return 'Снятие шифрования: $done из $total файлов';
  }

  @override
  String get e2ePendingDesc => 'Шифрование библиотеки…';

  @override
  String get e2ePassHint =>
      'Можно продолжать писать. Если закрыть приложение, при следующем запуске оно продолжит с того же места. Синхронизация возобновится по окончании.';

  @override
  String get e2ePassWaiting =>
      'Пауза: некоторые файлы пока не удалось скопировать. Повтор произойдёт автоматически, ничего не потеряется.';

  @override
  String get e2eMissingDesc =>
      'Эта библиотека была зашифрована, но файла ключей на сервере больше нет. Синхронизация приостановлена, чтобы ничего не загружалось в открытом виде.';

  @override
  String get e2eMissingGo => 'Синхронизировать без шифрования';

  @override
  String get e2eMissingBody =>
      'Продолжайте, только если вы сами отключили шифрование или удалили библиотеку на сервере. Заметки будут загружены в виде, доступном серверу для чтения.';

  @override
  String get e2eShareNote =>
      'Шифрование включено, но этот PDF остаётся читаемым на вашем сервере, пока вы не отзовёте ссылку.';

  @override
  String get e2eTrashTitle =>
      'Библиотека зашифрована. Остался один шаг за вами.';

  @override
  String get e2eTrashBody =>
      'Старые читаемые копии могут ещё лежать в корзине сервера (Nextcloud по умолчанию хранит её 30 дней). Сначала откройте несколько тетрадей на другом устройстве, затем очистите корзину на сервере: отменить это нельзя.';

  @override
  String get e2eTrashDone => 'Готово, скрыть';

  @override
  String get e2eTurnOn => 'Включить';

  @override
  String get e2eUnlock => 'Разблокировать';

  @override
  String get e2eChangePassphrase => 'Сменить парольную фразу';

  @override
  String get e2eNewRecovery => 'Новый ключ восстановления';

  @override
  String get e2eTurnOff => 'Выключить';

  @override
  String get e2eForget => 'Забыть на этом устройстве';

  @override
  String get e2eIntroTitle => 'Зашифровать библиотеку?';

  @override
  String get e2eIntroBody =>
      'Блокноты, изображения, PDF и названия папок шифруются на ваших устройствах. Сервер хранит только файлы, которые не может прочитать.\n\nСначала обновите AbelNotes на всех устройствах: старые версии не открывают зашифрованную библиотеку.\n\nЕсли вы потеряете и парольную фразу, и ключ восстановления, никто не сможет вернуть ваши заметки с сервера.\n\nПока идёт шифрование, на сервере хранятся обе копии: нужно свободное место примерно под всю библиотеку ещё раз.';

  @override
  String get e2eContinue => 'Продолжить';

  @override
  String get e2ePassphraseTitle => 'Выберите парольную фразу';

  @override
  String get e2ePassphraseHint =>
      'Не менее 10 символов. Хорошо подходят несколько несвязанных слов.';

  @override
  String get e2ePassphrase => 'Парольная фраза';

  @override
  String get e2ePassphraseRepeat => 'Повторите парольную фразу';

  @override
  String get e2ePassphraseShort => 'Не менее 10 символов.';

  @override
  String get e2ePassphraseMismatch => 'Парольные фразы не совпадают.';

  @override
  String get e2eRecoveryTitle => 'Ваш ключ восстановления';

  @override
  String get e2eRecoveryBody =>
      'Храните его в надёжном месте, не на этом устройстве. Он открывает библиотеку, если вы забудете парольную фразу. Он показывается только сейчас.';

  @override
  String get e2eCopy => 'Копировать';

  @override
  String get e2eCopied => 'Скопировано';

  @override
  String get e2eRecoveryConfirm =>
      'Введите последние 4 символа, чтобы подтвердить, что сохранили его';

  @override
  String get e2eRecoveryWrong => 'Это не последние 4 символа.';

  @override
  String get e2eStart => 'Зашифровать';

  @override
  String get e2eUnlockTitle => 'Разблокировать зашифрованную библиотеку';

  @override
  String get e2eUnlockBody =>
      'Введите парольную фразу или ключ восстановления, заданные при включении шифрования.';

  @override
  String get e2eUseRecovery => 'Использовать ключ восстановления';

  @override
  String get e2eUsePassphrase => 'Использовать парольную фразу';

  @override
  String get e2eRecoveryKey => 'Ключ восстановления';

  @override
  String get e2eWrongSecret => 'Это не открывает данную библиотеку.';

  @override
  String get e2eTurnOffTitle => 'Выключить шифрование?';

  @override
  String get e2eTurnOffBody =>
      'Все файлы на сервере будут перезаписаны в открытом виде, и сервер сможет читать ваши заметки.';

  @override
  String get e2eForgetTitle => 'Забыть ключ на этом устройстве?';

  @override
  String get e2eForgetBody =>
      'Это устройство перестанет синхронизироваться, пока вы снова его не разблокируете. Библиотека останется зашифрованной.';

  @override
  String get e2eNewPassphraseTitle => 'Новая парольная фраза';

  @override
  String get e2eDone => 'Готово';

  @override
  String get e2eLockedBanner =>
      'Библиотека зашифрована: разблокируйте её для синхронизации.';

  @override
  String get e2eElsewhereMigratingDesc =>
      'Шифрование включается на другом устройстве. Синхронизация приостановлена до завершения; затем разблокируйте это устройство.';

  @override
  String get e2eElsewhereDisablingDesc =>
      'Шифрование отключается на другом устройстве. Синхронизация приостановлена до завершения.';

  @override
  String get e2eDisablingPendingDesc => 'Снятие шифрования…';

  @override
  String e2eFailed(String error) {
    return 'Не удалось завершить: $error';
  }

  @override
  String get vaultOn => 'Заметки на этом устройстве тоже зашифрованы.';

  @override
  String vaultWorking(int done, int total) {
    return 'Шифрование заметок на этом устройстве: $done из $total файлов. Можно продолжать работу.';
  }

  @override
  String get vaultPending =>
      'Некоторые файлы на этом устройстве ещё не зашифрованы. AbelNotes повторит попытку сам.';

  @override
  String get vaultNoKeyring =>
      'Заметки на этом устройстве не зашифрованы: в системе нет надёжного места для ключа.';

  @override
  String get vaultWeb => 'Копия в этом браузере не зашифрована.';

  @override
  String get vaultLockedTitle => 'Ваши заметки заблокированы';

  @override
  String get vaultLockedBody =>
      'Заметки на этом устройстве зашифрованы, и система не передала AbelNotes их ключ. Введите парольную фразу библиотеки или разблокируйте системное хранилище ключей и повторите попытку.';

  @override
  String get vaultLockedNoCard =>
      'Заметки на этом устройстве зашифрованы, и система не передала AbelNotes их ключ. Разблокируйте системное хранилище ключей и повторите попытку.';

  @override
  String get vaultStillLocked => 'Ключ всё ещё недоступен.';

  @override
  String get vaultRetry => 'Повторить';

  @override
  String get vaultSetAside => 'Начать без этих заметок';

  @override
  String get vaultSetAsideBody =>
      'Зашифрованные файлы останутся в отдельной папке на этом устройстве, а AbelNotes запустится пустым. То, что есть на сервере, можно скачать снова. Изменения, которые не были отправлены, без ключа прочитать нельзя.';

  @override
  String get updateGateTitle => 'Обновите, чтобы продолжить';

  @override
  String get updateGateBody =>
      'Это обновление исправляет важную проблему. Ваши заметки останутся на месте.';

  @override
  String get updateGateButton => 'Обновить';

  @override
  String get updateNoticeReady => 'Доступна новая версия AbelNotes.';

  @override
  String get updateNoticeRunning => 'AbelNotes обновляется…';

  @override
  String get flatpakUpdateInstalled =>
      'Обновление установлено. Перезапустите AbelNotes.';

  @override
  String get flatpakUpdateFailed =>
      'Обновление не завершено. Попробуйте через магазин приложений или flatpak update.';

  @override
  String get updateNoticeLater => 'Позже';

  @override
  String get webUpdateReload => 'Перезагрузить';

  @override
  String csExportIncomplete(int done, int total) {
    return 'Экспортировано страниц: $done из $total. Остальные не удаётся прочитать на этом устройстве.';
  }

  @override
  String csPdfImportIncomplete(int done, int total) {
    return 'Импортировано страниц PDF: $done из $total. Остальные не удалось прочитать.';
  }

  @override
  String setExportLibraryPartial(int done, int total) {
    return 'Экспортировано тетрадей: $done из $total. Остальных нет на этом устройстве, и загрузить их не удалось.';
  }

  @override
  String setTrashRestored(String title) {
    return '«$title» снова в библиотеке.';
  }

  @override
  String get setTrashActionFailed =>
      'Не удалось выполнить действие с корзиной. Попробуйте ещё раз.';

  @override
  String get webTabTitle => 'AbelNotes открыт в другой вкладке';

  @override
  String get webTabBody =>
      'Заметки хранятся в этом браузере, и работать с ними может только одна вкладка.';

  @override
  String get webTabUse => 'Открыть здесь';

  @override
  String get webTabSaving => 'Другая вкладка сохраняет заметки…';

  @override
  String get webTabRefused =>
      'В другой вкладке остались заметки, которые браузер не смог сохранить. Вернитесь в неё и сначала освободите место.';

  @override
  String whatsNewTitle(String version) {
    return 'Что нового в AbelNotes $version';
  }

  @override
  String get whatsNewPages =>
      'Нажмите номер страницы в блокноте, чтобы увидеть все его страницы. На широком экране их можно закрепить рядом со страницей.';

  @override
  String whatsNewDarkPage(String name) {
    return '«$name» в меню блокнота: пишите светлым по тёмному. Сами заметки не меняются.';
  }

  @override
  String get whatsNewBigNotebooks =>
      'Большие блокноты занимают гораздо меньше памяти.';

  @override
  String get whatsNewEncryptedDevice =>
      'При включённом сквозном шифровании заметки теперь зашифрованы и на этом устройстве.';

  @override
  String get whatsNewSettings => 'Что нового';

  @override
  String get whatsNewShow => 'Показать';

  @override
  String get rvIntro => 'Нажмите на любой фрагмент, чтобы исправить его.';

  @override
  String get rvLeftOut => 'Убрано из документа';

  @override
  String get rvAsPicture => 'Оставить картинкой';

  @override
  String get rvAsRead => 'Вернуть распознанное';

  @override
  String get rvStaysPicture => 'Останется картинкой';

  @override
  String get rvCircuitCode => 'Схема, экспортируется как код circuitikz';

  @override
  String get rvLeaveBody => 'Если выйти сейчас, исправления пропадут.';

  @override
  String rvToCheck(int count) {
    return 'Проверить: $count';
  }
}
