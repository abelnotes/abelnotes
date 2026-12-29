// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get csPdfTextCopied => '文本已复制';

  @override
  String csCopyFailed(String error) {
    return '复制失败：$error';
  }

  @override
  String get csCopy => '复制';

  @override
  String get csSyncInProgress => '正在同步…';

  @override
  String get csSaved => '已保存！';

  @override
  String csErrorGeneric(String error) {
    return '错误：$error';
  }

  @override
  String get csSelectionCopied => '已复制所选内容';

  @override
  String get csSelectionCut => '已剪切所选内容';

  @override
  String get csShortcutsTitle => '键盘快捷键';

  @override
  String get csShortcutGroupGeneral => '常规';

  @override
  String get csSaveNow => '立即保存';

  @override
  String get csShortcutUndo => '撤销';

  @override
  String get csShortcutRedo => '重做';

  @override
  String get csSelectAll => '全选';

  @override
  String get csShortcutResetZoom => '重置缩放';

  @override
  String get csShortcutDeselect => '取消选择 / 取消';

  @override
  String get csShortcutFullScreen => '全屏';

  @override
  String get csShortcutThisGuide => '本指南';

  @override
  String get csShortcutGroupClipboard => '剪贴板';

  @override
  String get csShortcutCopySelection => '复制所选内容';

  @override
  String get csShortcutCutSelection => '剪切所选内容';

  @override
  String get csPaste => '粘贴';

  @override
  String get csShortcutDuplicateSelection => '复制一份所选内容';

  @override
  String get csShortcutKeyDeleteBackspace => 'Del / Backspace';

  @override
  String get csShortcutDeleteElementOrSelection => '删除元素或所选内容';

  @override
  String get csShortcutGroupTools => '工具';

  @override
  String get csToolPen => '钢笔';

  @override
  String get csToolBrush => '画笔';

  @override
  String get csToolEraser => '橡皮擦';

  @override
  String get csToolLasso => '套索';

  @override
  String get csToolHand => '抓手 / 移动';

  @override
  String get csToolText => '文本';

  @override
  String get csToolShape => '形状';

  @override
  String get csClose => '关闭';

  @override
  String get csUnsavedChangesTitle => '有未保存的更改';

  @override
  String get csLocalSaveFailed => '无法在此设备上保存。正在自动重试，请勿关闭应用。';

  @override
  String get csLocalSaveFailedNoSpace => '此设备存储空间已满：最近的更改尚未保存。请释放空间，保存会自动重试。';

  @override
  String get csUnsavedLocalBody => '最近的更改尚未保存在此设备上。现在离开将丢失这些更改。';

  @override
  String csPreviewBanner(String name) {
    return '“$name”预览：不在你的资料库中，不会保存任何内容。';
  }

  @override
  String csPreviewBannerOwned(String name) {
    return '“$name”预览：资料库中已有一份副本，此处不会保存任何内容。';
  }

  @override
  String get csPreviewAdd => '添加到资料库';

  @override
  String get csPreviewAddCopy => '添加为副本';

  @override
  String get csPreviewOpenMine => '打开我的副本';

  @override
  String libOpenAfterClose(String name) {
    return '关闭当前笔记本以查看“$name”。';
  }

  @override
  String get csRetrySave => '重试';

  @override
  String get csDiscard => '放弃';

  @override
  String get csCancel => '取消';

  @override
  String get csSave => '保存';

  @override
  String get csOpeningLink => '正在打开链接…';

  @override
  String get csCannotOpenLink => '无法打开该链接';

  @override
  String get csPdfRasterizing => '正在栅格化 PDF…';

  @override
  String csPdfImportProgress(int done, int total) {
    return '正在导入 PDF：$done/$total';
  }

  @override
  String get csPdfReadFailed => '无法读取该 PDF：未找到页面';

  @override
  String csPdfImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return 'PDF 已导入：$_temp0';
  }

  @override
  String get csNoNotebookOpen => '没有打开的笔记本';

  @override
  String get csNoPages => '没有页面';

  @override
  String get csRetrySync => '重新同步';

  @override
  String csPagesRestoredBlank(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已将 $count 个页面替换为空白页',
    );
    return '$_temp0';
  }

  @override
  String get csDeletePage => '删除页面';

  @override
  String csMissingDownloadingTitle(int page) {
    return '正在下载第 $page 页…';
  }

  @override
  String get csMissingDownloadingBody => '此页面尚未在本设备上。服务器上有此页面：正在下载，准备好后会显示在这里。';

  @override
  String csMissingOfflineTitle(int page) {
    return '第 $page 页尚未下载';
  }

  @override
  String get csMissingOfflineBody =>
      '此页面尚未在本设备上，且服务器暂时没有响应。会自动重试，连接恢复后页面就会出现。在此期间不会修改任何内容。';

  @override
  String csMissingGoneTitle(int page) {
    return '第 $page 页缺失';
  }

  @override
  String get csMissingGoneBody =>
      '此页面的文件既不在本设备上，也不在服务器上。如果其他设备仍显示此页面，请在那里打开它：它会重新上传并在这里恢复。';

  @override
  String get csMissingNoServerBody => '此页面的文件不在本设备上，且此笔记本未与服务器同步。';

  @override
  String get csMissingPreviousPage => '上一页';

  @override
  String get csMissingLastResort => '仅当你确定此页面在任何地方都已不存在时：';

  @override
  String get csMissingReplaceAction => '替换为空白页';

  @override
  String csMissingReplaceAll(int count) {
    return '全部替换（$count）';
  }

  @override
  String csMissingReplaceConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '将 $count 个页面替换为空白页？',
    );
    return '$_temp0';
  }

  @override
  String csMissingReplaceConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '空白页会同步到你的所有设备。如果原页面仍存在于其他设备上，将被覆盖。',
    );
    return '$_temp0';
  }

  @override
  String get csMissingDeleteConfirmTitle => '删除此页面？';

  @override
  String get csMissingDeleteConfirmBody => '此页面将在所有已同步的设备上从笔记本中移除。';

  @override
  String csSyncProgressCount(int done, int total) {
    return '正在同步 $done/$total';
  }

  @override
  String get csSyncing => '正在同步…';

  @override
  String csShapeRecognizedLabel(String shape) {
    return '形状：$shape';
  }

  @override
  String get csConfirmShapeSemantics => '确认识别出的形状';

  @override
  String get csConfirm => '确认';

  @override
  String get csCancelShapeSemantics => '取消识别出的形状';

  @override
  String csTapToPlaceSymbol(String name) {
    return '点按以放置：$name';
  }

  @override
  String get csCancelSymbolInsertSemantics => '取消插入符号';

  @override
  String get csTapToPlaceCopy => '点按以放置副本';

  @override
  String get csCancelPasteSemantics => '取消粘贴';

  @override
  String get csNewPage => '新建页面';

  @override
  String get csImageCopied => '图片已复制';

  @override
  String get csImageCut => '图片已剪切';

  @override
  String get csImageCommentTitle => '图片备注';

  @override
  String get csAddCommentHint => '添加备注...';

  @override
  String get csRemove => '移除';

  @override
  String get csCut => '剪切';

  @override
  String get csDuplicate => '复制一份';

  @override
  String get csSelectionDuplicated => '已复制所选内容';

  @override
  String get csChangeColor => '更改颜色';

  @override
  String get csThickness => '粗细';

  @override
  String get csDelete => '删除';

  @override
  String get csFingerWrites => '用手指书写';

  @override
  String get csMore => '更多';

  @override
  String get csPresentationMode => '演示模式';

  @override
  String get csPresentationModeSub => '全屏、不显示工具，很适合展示页面';

  @override
  String get csLaserSub => '指示内容，不留痕迹';

  @override
  String get csDarkPage => '深色页面';

  @override
  String get csDarkPageSub => '以深色显示页面；笔记内容不变';

  @override
  String get csRecognizeHandwriting => '识别手写内容';

  @override
  String get csRecognizeHandwritingSub => '把笔迹转成可搜索的文字（在本机完成）';

  @override
  String get csRecognizeInProgress => '正在识别…';

  @override
  String get csRecognizeNothing => '未识别到文字。';

  @override
  String csRecognizeDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已识别 $count 行',
      one: '已识别 $count 行',
    );
    return '$_temp0。';
  }

  @override
  String csRecognizeFailed(String error) {
    return '识别失败：$error';
  }

  @override
  String get csShareLink => '通过链接分享';

  @override
  String get csShareLinkSub => '把 PDF 上传到你的 Nextcloud 并创建公开链接';

  @override
  String get csShareLinkInProgress => '正在创建链接…';

  @override
  String get csShareLinkTitle => '公开链接';

  @override
  String get csShareLinkBody => '拿到此链接的人都能查看该 PDF。你可以在 Nextcloud 中撤销。';

  @override
  String get csShareLinkCopied => '链接已复制到剪贴板。';

  @override
  String csShareLinkFailed(String error) {
    return '分享失败：$error';
  }

  @override
  String get csCopyLink => '复制链接';

  @override
  String get csShare => '分享';

  @override
  String get csRevokeLink => '撤销链接';

  @override
  String get csRevokeLinkDone => '链接已撤销。';

  @override
  String get csShareLinkUpdate => '更新已分享的 PDF';

  @override
  String get csShareLinkUpdated => 'PDF 已更新。';

  @override
  String get csChangeSelectionColor => '更改所选内容的颜色';

  @override
  String get csSelectionThickness => '所选内容的粗细';

  @override
  String csWidthPx(String width) {
    return '$width px';
  }

  @override
  String get csFlipHorizontal => '水平翻转';

  @override
  String get csFlipVertical => '垂直翻转';

  @override
  String get csCopyAsImage => '复制为图片';

  @override
  String get csPasteInAnotherNotebook => '粘贴到另一个笔记本…';

  @override
  String get csKeyDelete => 'Del';

  @override
  String get csCreateSymbol => '创建符号';

  @override
  String get csSelect => '选择';

  @override
  String get csImportFile => '导入文件…';

  @override
  String get csInsertText => '插入文本';

  @override
  String csInsertSymbolCount(int count) {
    return '插入符号（$count）';
  }

  @override
  String get csClearPage => '清空页面';

  @override
  String get csExportPng => '导出 PNG';

  @override
  String get csExportPdf => '导出 PDF';

  @override
  String get csClearPageConfirmBody => '本页上的所有元素都会被删除。继续吗？';

  @override
  String get csClear => '清空';

  @override
  String get csCreateSymbolTitle => '创建可重复使用的符号';

  @override
  String get csSymbolNameLabel => '符号名称';

  @override
  String get csLibraryLabel => '库：';

  @override
  String get csNoLibraryNotice => '还没有库。将会创建一个“符号”库。';

  @override
  String get csCreate => '创建';

  @override
  String csSymbolCreated(String name) {
    return '符号“$name”已创建！';
  }

  @override
  String csSaveFileDialogTitle(String fileName) {
    return '保存 $fileName';
  }

  @override
  String get csExportCurrentPagePng => '当前页面（PNG）';

  @override
  String get csExportCurrentChapter => '当前章节';

  @override
  String get csExportEntireNotebook => '整个笔记本';

  @override
  String csExportingPages(int count) {
    return '正在导出 $count 页...';
  }

  @override
  String csChooseFolderForImages(int count) {
    return '为这 $count 张图片选择一个文件夹';
  }

  @override
  String csPngExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return 'PNG 已导出（$_temp0）';
  }

  @override
  String csExportError(String error) {
    return '导出出错：$error';
  }

  @override
  String get csExportCurrentPage => '当前页面';

  @override
  String csGeneratingPdf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return '正在生成 PDF（$_temp0）...';
  }

  @override
  String csPdfExportError(String error) {
    return 'PDF 导出出错：$error';
  }

  @override
  String csPdfExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return 'PDF 已导出：$_temp0';
  }

  @override
  String get csChapterSeparatorEyebrow => '章节';

  @override
  String get csSelectionCopiedAsImage => '已把所选内容复制为图片';

  @override
  String csCopyImageError(String error) {
    return '复制图片出错：$error';
  }

  @override
  String get csExport => '导出';

  @override
  String csPageNumber(int number) {
    return '第 $number 页';
  }

  @override
  String csPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return '$_temp0';
  }

  @override
  String get csExportChapterTitle => '导出章节';

  @override
  String get csExportNotebookTitle => '导出整个笔记本';

  @override
  String get csChapterSeparatorQuestion => '在每个章节前插入一页分隔页吗？';

  @override
  String get csYesWithSeparators => '是，加分隔页';

  @override
  String get csNoPagesOnly => '不，只要页面';

  @override
  String csTotalPages(int count) {
    return '总页数：$count';
  }

  @override
  String csFromPage(int page) {
    return '起始页：$page';
  }

  @override
  String csToPage(int page) {
    return '结束页：$page';
  }

  @override
  String csWillExportPages(int count, int start, int end) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '将导出 $count 页（$start–$end）',
      one: '将导出 $count 页（$start–$end）',
    );
    return '$_temp0';
  }

  @override
  String csChapterLabelWithCount(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return '$title（$_temp0）';
  }

  @override
  String get csGoToPage => '跳转到页面';

  @override
  String get csDuplicatePage => '复制此页';

  @override
  String get csNewPageAfter => '在后面新建页面';

  @override
  String get csDeletePageConfirmTitle => '删除这一页吗？';

  @override
  String csDeletePageConfirmBody(int number) {
    return '第 $number 页及其全部内容都会被删除。';
  }

  @override
  String get csExportAsPdf => '导出为 PDF';

  @override
  String get csExportAsPng => '导出为 PNG';

  @override
  String get csExportAsLatex => '导出为 LaTeX';

  @override
  String get csExportLatexSubtitle => '识别手写的公式、文字和电路。请检查结果。';

  @override
  String csGeneratingLatex(int page, int total) {
    return '正在读取第 $page 页，共 $total 页…';
  }

  @override
  String get csLatexExported => '已导出 LaTeX';

  @override
  String get csExportAsMarkdown => '导出为 Markdown';

  @override
  String get csExportMarkdownSubtitle =>
      '从手写内容识别，用于 Obsidian 等 Markdown 应用的笔记。请检查结果。';

  @override
  String get csMarkdownExported => '已导出 Markdown';

  @override
  String get csExportAsNotebook => '导出为 .abelnote（原生格式）';

  @override
  String get csExportNotebookSubtitle => '原生格式，保留完整矢量质量（用于备份或迁移）';

  @override
  String get csGeneratingNotebook => '正在生成 .abelnote…';

  @override
  String csNotebookExported(String size) {
    return '.abelnote 已导出（$size KB）';
  }

  @override
  String csNotebookExportError(String error) {
    return '.abelnote 导出出错：$error';
  }

  @override
  String get csImageOrPdf => '图片或 PDF';

  @override
  String get csChangePaperType => '更改纸张类型';

  @override
  String get csPenToMonitor => '笔 → 显示器';

  @override
  String get csPenToMonitorSubtitle => '把笔限制在单个屏幕上';

  @override
  String get csPaperType => '纸张类型';

  @override
  String get csPaperBlank => '空白';

  @override
  String get csPaperLinedNarrow => '窄行线';

  @override
  String get csPaperLinedWide => '宽行线';

  @override
  String get csPaperGrid => '方格';

  @override
  String get csPaperDotted => '点阵';

  @override
  String get csPaperCornell => '康奈尔笔记';

  @override
  String get csPaperIsometric => '等角网格';

  @override
  String get csPaperMusic => '五线谱';

  @override
  String get csPaperApplyTo => '应用于';

  @override
  String get csPaperThisPage => '当前页';

  @override
  String get csPaperAllPages => '所有页面';

  @override
  String get csLineSpacing => '间距';

  @override
  String csLineSpacingMm(String value) {
    return '$value mm';
  }

  @override
  String get csMapPenToMonitor => '把笔映射到某个显示器';

  @override
  String csPenMappedTo(String monitor) {
    return '笔已映射到 $monitor';
  }

  @override
  String get csAllMonitors => '所有显示器';

  @override
  String get csAllMonitorsSubtitle => '重置（笔可用于整个桌面）';

  @override
  String get csPenReset => '笔已重置';

  @override
  String get csShapeLine => '直线';

  @override
  String get csShapeCircle => '圆形';

  @override
  String get csShapeRectangle => '矩形';

  @override
  String get csShapeTriangle => '三角形';

  @override
  String get csShapeArrow => '箭头';

  @override
  String get csInvalidRangeError => '请输入有效的范围（例如 1–10）。';

  @override
  String get csImportPdfTitle => '导入 PDF';

  @override
  String csAllPagesWithCount(int count) {
    return '全部页面（$count）';
  }

  @override
  String get csAllPages => '全部页面';

  @override
  String get csCustomRange => '自定义范围';

  @override
  String get csFromLabel => '从';

  @override
  String get csToLabel => '到';

  @override
  String get csImport => '导入';

  @override
  String libErrorGeneric(String error) {
    return '错误：$error';
  }

  @override
  String libErrorOpen(String error) {
    return '打开时出错：$error';
  }

  @override
  String get libImportCannotReadFile => '无法读取该文件';

  @override
  String get libImportInProgress => '正在导入…';

  @override
  String get libServiceUnavailable => '服务不可用';

  @override
  String libImportedTitleSuffix(String title) {
    return '$title（已导入）';
  }

  @override
  String libImportSuccess(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return '已导入：“$title”（$_temp0）';
  }

  @override
  String get libImportCorruptedFile => '这个文件不是有效的 AbelNotes 笔记本。它可能不完整或已损坏。';

  @override
  String get libExport => '导出';

  @override
  String get libImportOneNoteUnreadable =>
      'AbelNotes 无法读取这个 OneNote 文件。它可能使用了导入器尚不支持的格式，或者已损坏。';

  @override
  String libErrorImport(String error) {
    return '导入出错：$error';
  }

  @override
  String libErrorCreate(String error) {
    return '创建时出错：$error';
  }

  @override
  String get libSketchDefaultTitle => '速写';

  @override
  String libErrorCreateSketch(String error) {
    return '创建速写时出错：$error';
  }

  @override
  String get libRemoveFromFavorites => '从收藏中移除';

  @override
  String get libAddToFavorites => '添加到收藏';

  @override
  String get libRename => '重命名';

  @override
  String get libChangeCover => '更换封面';

  @override
  String get libCoverColor => '颜色';

  @override
  String get libCoverPattern => '图案';

  @override
  String get libCoverApply => '应用';

  @override
  String get libCoverStyleAuto => '自动（按纸张类型）';

  @override
  String get libCoverStylePlain => '纯色';

  @override
  String get libCoverStylePinstripe => '细条纹';

  @override
  String get libCoverStyleDiagonal => '斜条纹';

  @override
  String get libCoverStylePolka => '波点';

  @override
  String get libCoverStyleGingham => '格纹';

  @override
  String get libCoverStyleWaves => '波浪';

  @override
  String get libCoverStyleLabel => '标签';

  @override
  String get libCoverStyleTwoTone => '双色';

  @override
  String get libCoverStyleSheen => '光泽';

  @override
  String get libMoveToFolder => '移动到文件夹';

  @override
  String get libNoFolder => '不放入文件夹';

  @override
  String get libNewFolder => '新建文件夹';

  @override
  String get libRenameFolder => '重命名文件夹';

  @override
  String get libFolderNameHint => '文件夹名称';

  @override
  String get libAllNotebooks => '全部';

  @override
  String get libDeleteFolder => '删除文件夹';

  @override
  String libDeleteFolderTitle(String name) {
    return '删除文件夹“$name”吗？';
  }

  @override
  String get libDeleteFolderBody => '里面的笔记本不会被删除，它们会留在库中，只是不属于任何文件夹。';

  @override
  String get libDelete => '删除';

  @override
  String get libDeleteNotebookTitle => '删除这个笔记本吗？';

  @override
  String get libDeleteNotebookBody => '它会被移到回收站。你可以在“设置 > 存储”中恢复它。';

  @override
  String get libCancel => '取消';

  @override
  String get libRenameNotebookTitle => '重命名笔记本';

  @override
  String get libSave => '保存';

  @override
  String get libSortTitle => '排序';

  @override
  String get libAppName => 'AbelNotes';

  @override
  String get libSearchHintShort => '搜索…';

  @override
  String get libSearchHintNotebooks => '搜索笔记本…';

  @override
  String get libSettingsTooltip => '设置';

  @override
  String get libMoreTooltip => '更多';

  @override
  String get libViewAsList => '列表视图';

  @override
  String get libViewAsGrid => '网格视图';

  @override
  String libSortWithLabel(String sortLabel) {
    return '排序：$sortLabel';
  }

  @override
  String get libImportNotebookMenu => '导入…';

  @override
  String get libYourNotebooks => '你的笔记本';

  @override
  String libItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 项',
      one: '$count 项',
    );
    return '$_temp0';
  }

  @override
  String get libNewNotebook => '新建笔记本';

  @override
  String get libSketches => '速写';

  @override
  String get libInfiniteSpace => '无限空间';

  @override
  String get libShowAll => '显示全部';

  @override
  String get libShowLess => '收起';

  @override
  String get libNewSketch => '新建速写';

  @override
  String get libNew => '新建';

  @override
  String libPagesAbbrev(int count) {
    return '$count 页';
  }

  @override
  String libPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return '$_temp0';
  }

  @override
  String get libSyncingWithServer => '正在与服务器同步…';

  @override
  String libDownloadingProgress(int done, int total) {
    return '正在下载 $done/$total 个笔记本…';
  }

  @override
  String get libLoadingNotebooks => '正在加载笔记本…';

  @override
  String get libLoadingNotebooksFromServer => '正在从服务器加载笔记本…';

  @override
  String get libTimeNow => '刚刚';

  @override
  String libTimeMinutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String libTimeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时前',
      one: '$count 小时前',
    );
    return '$_temp0';
  }

  @override
  String libTimeDaysAgo(int count) {
    return '$count 天前';
  }

  @override
  String libTimeWeeksAgo(int count) {
    return '$count 周前';
  }

  @override
  String libTimeMonthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个月前',
      one: '$count 个月前',
    );
    return '$_temp0';
  }

  @override
  String libTimeYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 年前',
      one: '$count 年前',
    );
    return '$_temp0';
  }

  @override
  String get libNotebookTitleLabel => '标题';

  @override
  String get libCoverLabel => '封面';

  @override
  String get libPaperLabel => '纸张';

  @override
  String get libPaperBlank => '空白';

  @override
  String get libPaperLined => '横线';

  @override
  String get libPaperGrid => '方格';

  @override
  String get libPaperDotted => '点阵';

  @override
  String get pageSizeLabel => '页面尺寸';

  @override
  String get pageSizeLetter => 'Letter';

  @override
  String get pageSizeLegal => 'Legal';

  @override
  String get pageSizeSquare => '正方形';

  @override
  String get pageSizePortrait => '纵向';

  @override
  String get pageSizeLandscape => '横向';

  @override
  String get pageSizeCustom => '自定义';

  @override
  String get pageSizeWidthMm => '宽度（毫米）';

  @override
  String get pageSizeHeightMm => '高度（毫米）';

  @override
  String get pageSizeRange => '50 到 600 毫米';

  @override
  String get pageSizeApply => '应用';

  @override
  String pageSizeCustomMm(String width, String height) {
    return '$width × $height mm';
  }

  @override
  String get libCreate => '创建';

  @override
  String get setSectionGeneral => '常规';

  @override
  String get setSectionInput => '触控笔与输入';

  @override
  String get setSectionSync => '同步';

  @override
  String get setSectionStorage => '存储';

  @override
  String get setSectionShortcuts => '快捷键';

  @override
  String get setSectionAdvanced => '高级';

  @override
  String get setSectionAbout => '关于';

  @override
  String get setBackToLibrary => '笔记库';

  @override
  String get setSettingsTitle => '设置';

  @override
  String get setThemeLabel => '主题';

  @override
  String get setThemeLight => '浅色';

  @override
  String get setThemePaper => '纸张';

  @override
  String get setThemeDark => '深色';

  @override
  String get setEink => '墨水屏显示';

  @override
  String get setEinkSub => '黑白显示，不使用动画、阴影或模糊。自动模式会在墨水屏平板上开启。';

  @override
  String get setEinkAuto => '自动';

  @override
  String get setEinkOn => '开';

  @override
  String get setEinkOff => '关';

  @override
  String get setLanguage => '语言';

  @override
  String get setLanguageSub => '界面语言';

  @override
  String get setLanguageItalian => 'Italiano';

  @override
  String get setFavoritesFirst => '收藏优先';

  @override
  String get setFavoritesFirstSub => '把收藏的笔记本显示在笔记库顶部';

  @override
  String get setStylusOnly => '仅触控笔';

  @override
  String get setStylusOnlySub => '书写时忽略手指触摸。双指捏合和平移仍然可用。';

  @override
  String get setStylusOnlyWaiting => '首次在此设备上使用触控笔后生效。在此之前可用手指书写。';

  @override
  String get setPressureThickness => '压感 → 粗细';

  @override
  String get setPressureThicknessSub => '根据触控笔压力调节笔画粗细';

  @override
  String get setSpeedThickness => '速度 → 粗细';

  @override
  String get setSpeedThicknessSub => '书写越快，笔画越细';

  @override
  String get setStrokeContinuation => '笔画续接';

  @override
  String get setStrokeContinuationSub => '弥补传感器的短暂中断（例如写 i 上面那一点）';

  @override
  String get setPencilDoubleTap => 'Pencil 轻点两下';

  @override
  String get setPencilDoubleTapSub => '轻点两下 Apple Pencil 在笔和橡皮擦之间切换';

  @override
  String get setFillShapes => '填充形状';

  @override
  String get setFillShapesSub => '识别出的圆形、矩形和三角形会以墨水颜色的浅色填充';

  @override
  String get setTapUndo => '轻点撤销';

  @override
  String get setTapUndoSub => '双指轻点撤销，三指轻点重做';

  @override
  String get setLaserInDock => '工具栏中显示激光笔';

  @override
  String get setLaserInDockSub => '在荧光笔旁显示激光笔';

  @override
  String get setPenButton => '笔侧键';

  @override
  String get setPenButtonSub => '按住笔侧键时的功能（S Pen 唯一的按键）';

  @override
  String get setPenButton2 => '第二个侧键';

  @override
  String get setPenButton2Sub => '适用于有两个按键的笔：离笔尖较远的那个';

  @override
  String get setPenButtonHand => '抓手';

  @override
  String get setPenButtonNone => '无';

  @override
  String get setPenDoubleTap => '轻点两下笔身';

  @override
  String get setPenSwipeUp => '在笔身上向上滑动';

  @override
  String get setPenSwipeDown => '在笔身上向下滑动';

  @override
  String get setHonorSwipeMode => 'HONOR 翻页';

  @override
  String get setHonorSwipeEnabled => '系统翻页功能已开启。';

  @override
  String get setHonorSwipeDisabled => '系统翻页功能已关闭。请在 HONOR 设置中开启，以使用笔身滑动手势。';

  @override
  String get setHonorSwipeDisabledTitle => '笔身滑动手势已关闭';

  @override
  String get setHonorSwipeOpenAction => '打开 HONOR 设置';

  @override
  String get setHonorSwipeUnknown => '无法读取系统设置。请在 HONOR 设置中检查翻页功能。';

  @override
  String get setHonorSwipeOpen => 'HONOR 设置';

  @override
  String get setHonorSwipeOpenFailed => '无法打开 HONOR 设置，请手动打开手写笔设置。';

  @override
  String get setPenGestureEraser => '笔 / 橡皮擦';

  @override
  String get setPenGesturePrevious => '上一个工具';

  @override
  String get setPenGesturePanel => '工具面板';

  @override
  String get setPenGestureThicker => '加粗笔画';

  @override
  String get setPenGestureThinner => '变细笔画';

  @override
  String get setSyncConnectedDesc => '已连接到 WebDAV 服务器。笔记本会在你的所有设备之间同步。';

  @override
  String get setSyncDriveDesc => '已连接 Google 云端硬盘。笔记本会在你的所有设备间同步。';

  @override
  String get setSyncLocalOnlyDesc =>
      '仅本地模式：笔记本只保存在这台设备上。连接 WebDAV 服务器即可在多台设备上使用。';

  @override
  String get setSyncWebdav => 'Nextcloud / WebDAV';

  @override
  String setSyncAccountInfo(String host, String username) {
    return '$host · $username';
  }

  @override
  String get setSyncNoServer => '未连接服务器';

  @override
  String get setDisconnect => '断开连接';

  @override
  String get setConnect => '连接';

  @override
  String get setDisconnectTitle => '要断开服务器连接吗？';

  @override
  String get setDisconnectBody => '已下载的笔记本会留在这台设备上。在你重新连接之前，同步会停止。';

  @override
  String get setCheckCert => '验证服务器证书';

  @override
  String get setCertCheckFailed => '无法验证服务器的证书。';

  @override
  String get setCertUnchanged => '自上次连接以来证书没有变化。';

  @override
  String get setCertChangedTitle => '检测到新证书';

  @override
  String setCertChangedBody(String oldFingerprint, String newFingerprint) {
    return '服务器出示的指纹与已保存的不一致。如果证书是你自己更新的，请确认以继续同步。如果不是，请点“取消”，并在重试前检查你的网络。\n\n已保存的指纹：$oldFingerprint\n当前的指纹：$newFingerprint';
  }

  @override
  String get setCertConfirmNew => '确认使用新证书';

  @override
  String get setCancel => '取消';

  @override
  String get setShortcutPen => '钢笔';

  @override
  String get setShortcutUndo => '撤销';

  @override
  String get setShortcutBrush => '画笔';

  @override
  String get setShortcutRedo => '重做';

  @override
  String get setShortcutEraser => '橡皮擦';

  @override
  String get setShortcutSelectAll => '全选';

  @override
  String get setShortcutLasso => '套索';

  @override
  String get setShortcutCopy => '复制';

  @override
  String get setShortcutHand => '抓手';

  @override
  String get setShortcutCut => '剪切';

  @override
  String get setShortcutText => '文本';

  @override
  String get setShortcutPaste => '粘贴';

  @override
  String get setShortcutShape => '形状';

  @override
  String get setShortcutDuplicate => '复制一份';

  @override
  String get setShortcutChangePage => '切换页面';

  @override
  String get setShortcutSave => '保存';

  @override
  String get setShortcutFit => '适应窗口';

  @override
  String get setShortcutCheatSheet => '快捷键速查';

  @override
  String get setKeyboardShortcutsTitle => '键盘快捷键';

  @override
  String get setClearCache => '清理缓存';

  @override
  String get setClearCacheSub => '删除临时文件。不会动到你的笔记本。';

  @override
  String get setClear => '清理';

  @override
  String get setTrash => '回收站';

  @override
  String get setTrashSub => '已删除的笔记本，可以恢复';

  @override
  String get setOpenTrash => '打开回收站';

  @override
  String get setClearCacheDone => '缓存已清理。';

  @override
  String get setExportLibrary => '导出笔记库';

  @override
  String get setExportLibrarySub => '把所有笔记本保存到一个 zip 压缩包中。';

  @override
  String get setExport => '导出';

  @override
  String get setExportLibraryEmpty => '没有可导出的笔记本。';

  @override
  String setExportLibraryDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已导出 $count 个笔记本',
      one: '已导出 $count 个笔记本',
    );
    return '$_temp0。';
  }

  @override
  String setExportLibraryFailed(String error) {
    return '导出失败：$error';
  }

  @override
  String setExportLibraryProgress(int done, int total) {
    return '正在导出 $done/$total…';
  }

  @override
  String get setExportLibraryCancelled => '已取消导出。';

  @override
  String setTrashPurgeTitle(String title) {
    return '要永久删除“$title”吗？';
  }

  @override
  String get setTrashPurgeBody => '删除后将无法恢复。';

  @override
  String get setTrashPurge => '永久删除';

  @override
  String get setTrashEmptyTitle => '要清空回收站吗？';

  @override
  String get setTrashEmptyBody => '回收站里的所有笔记本都会被永久删除。';

  @override
  String get setTrashEmpty => '清空回收站';

  @override
  String get setTrashEmptyState => '回收站是空的。';

  @override
  String get setTrashRestore => '恢复';

  @override
  String get setAdvancedIntro =>
      '用于笔记本同步卡住这类少见情况的修复工具。只有在笔记库里执行过普通的“强制同步”之后同步仍然失败时才使用。';

  @override
  String get setForceReloadTitle => '强制从服务器重新加载笔记本';

  @override
  String get setForceReloadDesc =>
      '从服务器的 delta 文件夹重新下载整个笔记本内容，并覆盖本地副本。如果页数看起来不对，或者笔记本打不开，可以用它。服务器上的数据不会丢失。';

  @override
  String setErrorGeneric(String error) {
    return '错误：$error';
  }

  @override
  String setPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return '$_temp0';
  }

  @override
  String get setReload => '重新加载';

  @override
  String get setCloseNotebookFirst => '请先关闭笔记本，再从服务器重新加载。';

  @override
  String setReloadConfirmTitle(String title) {
    return '要重新加载“$title”吗？';
  }

  @override
  String get setReloadConfirmBody =>
      '从服务器的 delta 文件夹重新下载元数据、文档、页面和资源。本地副本会被替换。\n\n尚未同步的本地更改会丢失。要继续吗？';

  @override
  String setReloadInProgress(String title) {
    return '正在重新加载“$title”…';
  }

  @override
  String get setNotConnectedWebdav => '未连接到 WebDAV 服务器。';

  @override
  String setReloadDone(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
      one: '$count 页',
    );
    return '“$title”已重新加载：$_temp0。';
  }

  @override
  String setReloadFailed(String error) {
    return '重新加载失败：$error';
  }

  @override
  String get setAboutTagline => '一款本地优先的手写应用。';

  @override
  String get setAboutOffline => '可离线使用；与 Nextcloud、Google 云端硬盘或 WebDAV 同步是可选的。';

  @override
  String setAboutVersion(String version, String commit) {
    return '版本 $version · 构建 $commit';
  }

  @override
  String get setReportProblem => '反馈问题';

  @override
  String get setReportProblemSub => '把错误日志复制到剪贴板，方便附在你的反馈里。';

  @override
  String get setCopyLog => '复制日志';

  @override
  String get setReportProblemEmpty => '没有记录到错误。';

  @override
  String get setCopyLogDone => '日志已复制到剪贴板。';

  @override
  String get setDetailedLog => '详细日志';

  @override
  String get setDetailedLogSub => '同时记录同步和笔的详细信息，让复制的日志更能说明问题。不需要时请保持关闭。';

  @override
  String get setContribute => '帮助改进识别';

  @override
  String get setContributeSub =>
      '在 contribute.abelnotes.app 上写几个公式和电路符号。应用从不发送你的笔记：样本只会在你决定发送时从该页面发出。';

  @override
  String get setContributeOpen => '打开页面';

  @override
  String get onbManagedServerTitle => 'AbelNotes 托管服务器';

  @override
  String get driveSignInFailed => 'Google 登录没有完成。没有做任何更改。';

  @override
  String get driveSignInCancelled => '已取消登录。';

  @override
  String get driveNotConfigured => '此构建没有 Google 凭据，因此无法使用 Drive 同步。';

  @override
  String get driveNoKeyring => '此系统没有安全存储，无法妥善保存 Google 账号。这里无法使用 Drive 同步。';

  @override
  String get driveConnectedTitle => '已连接 Google Drive';

  @override
  String get setSyncDriveTitle => 'Google Drive';

  @override
  String get setSyncDriveConnected => '笔记本通过你的 Google Drive 同步。';

  @override
  String get setSyncDriveNotConnected => '未连接。';

  @override
  String get setSyncDriveDesktopOnly => '目前仅在电脑上可用。';

  @override
  String get setDriveDisconnectTitle => '要断开 Google Drive 吗？';

  @override
  String get setDriveDisconnectBody =>
      '已经在你 Drive 里的笔记本会留在那里，这个应用只是不再往里面同步。这台设备上的笔记本不受影响。';

  @override
  String get setDriveDisconnectConfirm => '断开连接';

  @override
  String get setSyncOneBackendNote =>
      '笔记本每次只同步到一个地方：你自己的服务器，或者你的 Google Drive。';

  @override
  String get setSyncSwitchTitle => '把同步改到 Google Drive 吗？';

  @override
  String get setSyncSwitchBody =>
      '你的笔记本会留在这台设备上，并上传到你的 Google Drive。已经在你服务器上的副本会保持原样，但从现在起不再收到更新。不会删除任何东西。';

  @override
  String get setSyncSwitchConfirm => '改用 Drive';

  @override
  String get setSyncInactiveNote => '已配置，但未在使用：同步正在发往另一个目标。';

  @override
  String libPendingNewDrive(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个笔记本还没有上传到 Google Drive：$names',
      one: '“$names”还没有上传到 Google Drive',
    );
    return '$_temp0';
  }

  @override
  String libPendingNewServer(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个笔记本还没有上传到你的服务器：$names',
      one: '“$names”还没有上传到你的服务器',
    );
    return '$_temp0';
  }

  @override
  String libPendingChanges(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个笔记本的更改尚未上传：$names',
      one: '“$names”的更改尚未上传',
    );
    return '$_temp0';
  }

  @override
  String get libPendingUploadsHint => '在此期间它们留在这台设备上。请让应用再开一会儿。';

  @override
  String get libDeleteRemotePending => '已在此处删除。从云端移除失败：将自动重试。';

  @override
  String libPendingRemoteDeletes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个笔记本已在此处删除，仍待从云端移除',
      one: '$count 个笔记本已在此处删除，仍待从云端移除',
    );
    return '$_temp0';
  }

  @override
  String get libPendingRemoteDeletesHint => '在移除之前，你的其他设备仍可能看到它。连接恢复后会立即重试。';

  @override
  String get libServerUnreachable => '无法连接服务器';

  @override
  String get libServerUnreachableHint => '更改保留在此设备上，连接恢复后会自动上传。';

  @override
  String get libStorageFullDrive => '你的 Google Drive 已满';

  @override
  String get libStorageFullServer => '你的服务器空间不足';

  @override
  String get libStorageFullBody =>
      '笔记本在这台设备上是安全的，但在你腾出空间之前无法上传。Google Drive 的空间与 Gmail 和相册共用。';

  @override
  String get libStorageFullBodyServer => '笔记本在这台设备上是安全的，但在服务器腾出空间之前无法上传。';

  @override
  String get libKeepOnDevice => '只保留在这台设备上';

  @override
  String get libResumeSync => '重新同步这个笔记本';

  @override
  String get libKeepOnDeviceTitle => '把这个笔记本只保留在这台设备上吗？';

  @override
  String get libKeepOnDeviceBody => '它将不再上传，其他设备也不会再收到它。在这里它仍然完全可用。';

  @override
  String get libKeepOnDeviceRemoveCopy => '同时删除已经上传的副本';

  @override
  String get libKeepOnDeviceConfirm => '只留在这里';

  @override
  String get libLocalOnlyDone => '已只保留在这台设备上。';

  @override
  String get syncLocalOnlyTooltip => '只保留在这台设备上';

  @override
  String get libFreeSpace => '释放这台设备上的空间';

  @override
  String get libKeepOnThisDevice => '下载到这台设备';

  @override
  String get libFreeSpaceTitle => '要把这个笔记本从这台设备上移除吗？';

  @override
  String get libFreeSpaceBody =>
      '笔记本仍然保留在远端和你的其他设备上。在这里它会变成一张卡片，点一下就能重新下载。在那之前它无法离线打开，搜索也不会查它的内容。';

  @override
  String get libFreeSpaceConfirm => '释放空间';

  @override
  String libFreeSpaceDone(String size) {
    return '已从这台设备移除。释放了 $size。';
  }

  @override
  String get libFreeSpaceNotSynced => '这个笔记本有远端还没有的更改。等这些更改上传完就可以了。';

  @override
  String get libFreeSpaceOpenNotebook => '请先关闭笔记本。';

  @override
  String get libKeepOnThisDeviceDone => '它会重新下载到这台设备。';

  @override
  String get syncNotOnDeviceTooltip => '在远端，不在这台设备上';

  @override
  String get onbDriveShort => 'Google Drive';

  @override
  String get onbDriveUnavailable => '此构建中不可用';

  @override
  String get onbLicenseNote => '自由开源软件（AGPL-3.0）。“AbelNotes”是本项目的商标。';

  @override
  String logConnectionError(String error) {
    return '连接出错：$error';
  }

  @override
  String get logCertificateChanged =>
      '服务器证书自上次连接以来发生了变化。如果是你自己改的（例如更新证书），请到“设置 > 同步”确认新的指纹。';

  @override
  String get logCertConfirmTitle => '验证服务器身份';

  @override
  String get logCertConfirmBody =>
      '这是第一次连接此服务器。在继续之前，请把这个指纹与你服务器上的（例如通过命令行获取）进行比对：';

  @override
  String get logCertConfirmTrust => '我信任它，继续';

  @override
  String get logBackTooltip => '返回';

  @override
  String get logTitle => '连接你的 Nextcloud';

  @override
  String get logSubtitle => '任何 WebDAV / Nextcloud 服务器（VPS、自建、局域网）。不经过第三方云。';

  @override
  String get logServerUrlLabel => '服务器网址';

  @override
  String get logServerUrlHint => 'https://cloud.example.com';

  @override
  String get logServerUrlRequired => '请输入服务器网址';

  @override
  String get logServerUrlInvalid => '必须以 http:// 或 https:// 开头';

  @override
  String get logUsernameLabel => '用户名';

  @override
  String get logUsernameRequired => '请填写用户名';

  @override
  String get logPasswordLabel => '密码 / 应用密码';

  @override
  String get logPasswordRequired => '请填写密码';

  @override
  String get logAppPasswordHint => '建议使用在 Nextcloud 设置中生成的应用密码。';

  @override
  String get logServerTypeNextcloud => 'Nextcloud / ownCloud';

  @override
  String get logServerTypeWebdav => '其他 WebDAV';

  @override
  String get logServerUrlHintWebdav => 'https://dav.example.com/folder';

  @override
  String get logWebdavExperimental =>
      '通用 WebDAV 后端（Synology、Seafile、rclone…）尚属实验性：只有 Nextcloud 经过完整测试。请为你的笔记本保留备份。';

  @override
  String get logWebdavUrlHint =>
      '完整的 WebDAV 网址，含路径（例如 Synology https://nas:5006/home、Seafile https://server/seafdav）。通用 WebDAV 不支持链接分享。';

  @override
  String get logConnectButton => '连接';

  @override
  String get chromeBackToLibraryTooltip => '返回笔记库';

  @override
  String get chromeLibrary => '笔记库';

  @override
  String get chromeUnsaved => '未保存';

  @override
  String get chromeMouseDrawsTooltip => '鼠标：绘图。点一下改为用于选择';

  @override
  String get chromeMouseSelectsTooltip => '鼠标：选择。点一下改为用鼠标绘图';

  @override
  String get chromeUndo => '撤销';

  @override
  String get chromeRedo => '重做';

  @override
  String get chromeAllPages => '全部页面';

  @override
  String get chromePrevPage => '上一页';

  @override
  String get chromeNextPage => '下一页';

  @override
  String get chromePinPages => '固定在页面旁';

  @override
  String get chromeUnpinPages => '取消固定页面';

  @override
  String chromePageIndicator(String current, int total) {
    return '$current / $total';
  }

  @override
  String get chromePageShort => '页面';

  @override
  String get chromeAddPage => '添加页面';

  @override
  String get chromeSymbols => '符号';

  @override
  String get chromeExport => '导出';

  @override
  String get chromeMore => '更多';

  @override
  String get chromeInsert => '插入';

  @override
  String get chromeToolPen => '钢笔 · P';

  @override
  String get chromeToolHighlighter => '荧光笔';

  @override
  String get chromeToolEraser => '橡皮擦 · E';

  @override
  String get chromeToolLasso => '套索 · L';

  @override
  String get chromeToolText => '文本 · T';

  @override
  String get chromeToolLaser => '激光笔';

  @override
  String get chromeToolPan => '抓手 · H';

  @override
  String get chromeDragToMoveBar => '拖动可移动工具栏';

  @override
  String get chromeHoldForOptions => '长按或右键单击查看选项';

  @override
  String chromeQuickPen(int n) {
    return '快捷笔 $n';
  }

  @override
  String get chromeAutoShape => '自动识别形状';

  @override
  String get chromeLabelPen => '钢笔';

  @override
  String get chromeLabelBallpoint => '圆珠笔';

  @override
  String get chromeLabelBrush => '画笔';

  @override
  String get chromeLabelCalligraphy => '书法笔';

  @override
  String get chromeLabelEraser => '橡皮擦';

  @override
  String get chromeLabelLasso => '套索';

  @override
  String get chromeLabelText => '文本';

  @override
  String get chromeLabelShape => '形状';

  @override
  String get chromeLabelImage => '图片';

  @override
  String get chromeLabelPan => '抓手';

  @override
  String get chromeColorSection => '颜色';

  @override
  String get chromeColorEditHint => '长按某个颜色即可更改';

  @override
  String get chromeRecentColors => '最近使用';

  @override
  String get chromeThicknessSection => '粗细';

  @override
  String chromeThicknessPx(String value) {
    return '$value px';
  }

  @override
  String get chromePreview => '预览';

  @override
  String get chromeModeSection => '模式';

  @override
  String get chromeEraserPerArea => '按区域';

  @override
  String get chromeEraserPerStroke => '按笔画';

  @override
  String get chromeSizeSection => '大小';

  @override
  String get chromePresetOverwrite => '用当前设置覆盖';

  @override
  String get chromePresetReset => '恢复默认';

  @override
  String get chromeNoPages => '没有页面';

  @override
  String chromePrevPageTooltip(int number) {
    return '上一页 第 $number 页，点一下返回';
  }

  @override
  String chromePageOfChapterTooltip(int number, int globalNumber) {
    return '本章第 $number 页 · 笔记本第 $globalNumber 页';
  }

  @override
  String chromePageTooltip(int number) {
    return '第 $number 页';
  }

  @override
  String get chromeHexLabel => '十六进制';

  @override
  String get chromeCancel => '取消';

  @override
  String get chromeApply => '应用';

  @override
  String get pmCreateChapterFirst => '请先创建至少一个章节。';

  @override
  String pmDeletePagesConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '要删除 $count 页吗？',
      one: '要删除 1 页吗？',
    );
    return '$_temp0';
  }

  @override
  String get pmActionCannotBeUndone => '此操作无法撤销。';

  @override
  String get pmCancel => '取消';

  @override
  String get pmDelete => '删除';

  @override
  String pmSelectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String get pmGoToPageTooltip => '跳转到页面…';

  @override
  String get pmAddPage => '添加页面';

  @override
  String get pmClose => '关闭';

  @override
  String get pmNewChapter => '新建章节';

  @override
  String get pmChapterNameHint => '章节名称';

  @override
  String pmPageDeleted(int number) {
    return '已删除第 $number 页';
  }

  @override
  String get pmUndo => '撤销';

  @override
  String get pmAssignChapter => '指定章节';

  @override
  String get pmRename => '重命名';

  @override
  String get pmRenameChapter => '重命名章节';

  @override
  String get pmDeleteChapter => '删除章节';

  @override
  String pmDeleteChapterConfirm(String title) {
    return '要删除“$title”吗？其中的页面会保留，但不再属于任何章节。';
  }

  @override
  String get pmGoToPage => '跳转到页面';

  @override
  String pmPageRangeHint(int max) {
    return '1–$max';
  }

  @override
  String get pmGo => '前往';

  @override
  String get pmOk => '好';

  @override
  String get pmInsertBefore => '在前面插入';

  @override
  String get pmInsertAfter => '在后面插入';

  @override
  String get pmDuplicate => '复制一份';

  @override
  String get pmMoveTo => '移动到页面…';

  @override
  String get pmMove => '移动';

  @override
  String get pmMoveToPage => '移动到页面';

  @override
  String get pmChapterEllipsis => '章节…';

  @override
  String get pmCorruptAssetTooltip => '服务器上的资源已损坏（被截断），重新导入原始 PDF 即可恢复';

  @override
  String get pmLoadingImageTooltip => '正在从服务器加载图片…';

  @override
  String get tedInsertTextTitle => '插入文本';

  @override
  String get tedEditTextTitle => '编辑文本';

  @override
  String get tedBoldTooltip => '粗体（Ctrl+B）';

  @override
  String get tedItalicTooltip => '斜体（Ctrl+I）';

  @override
  String get tedUnderlineTooltip => '下划线（Ctrl+U）';

  @override
  String get tedStrikethroughTooltip => '删除线';

  @override
  String get tedAlignLeft => '左对齐';

  @override
  String get tedAlignCenter => '居中';

  @override
  String get tedAlignRight => '右对齐';

  @override
  String get tedWriteHereHint => '在这里输入…';

  @override
  String get tedCancel => '取消';

  @override
  String get tedInsert => '插入';

  @override
  String get cropTitle => '裁剪图片';

  @override
  String get cropCancel => '取消';

  @override
  String get cropConfirm => '裁剪';

  @override
  String get imgFontSmaller => '缩小文字';

  @override
  String get imgFontLarger => '放大文字';

  @override
  String get imgCrop => '裁剪';

  @override
  String get imgCopy => '复制';

  @override
  String get imgUnlock => '解锁';

  @override
  String get imgLock => '锁定';

  @override
  String get imgDelete => '删除';

  @override
  String get imgDeselect => '取消选择';

  @override
  String get imgMoreActions => '更多操作';

  @override
  String get imgBringToFront => '移到最前';

  @override
  String get imgSendToBack => '移到最后';

  @override
  String get imgComment => '备注';

  @override
  String get imgFlipHChecked => '水平翻转 ✓';

  @override
  String get imgFlipH => '水平翻转';

  @override
  String get imgCut => '剪切';

  @override
  String get syncOkTooltip => '已同步';

  @override
  String get syncPendingTooltip => '正在同步…';

  @override
  String get syncOfflineTooltip => '离线';

  @override
  String get syncConflictTooltip => '冲突';

  @override
  String get confDecideLater => '稍后再决定';

  @override
  String confTitlePageDeletedElsewhere(int pageNumber) {
    return '第 $pageNumber 页已在别处被删除';
  }

  @override
  String confTitleConflictPage(int pageNumber) {
    return '冲突：第 $pageNumber 页';
  }

  @override
  String get confDeletionExplainer => '你编辑了这一页，但另一台设备把它删除了。你想保留还是删除？';

  @override
  String get confKeepPage => '保留这一页';

  @override
  String get confLocalYours => '本地（你的）';

  @override
  String get confRemoteOtherDevice => '远端（其他设备）';

  @override
  String get confKeepAllLocal => '全部保留本地版本';

  @override
  String get confAcceptAllRemote => '全部采用远端版本';

  @override
  String confProgressIndicator(int current, int total, num decided) {
    String _temp0 = intl.Intl.pluralLogic(
      decided,
      locale: localeName,
      other: '已决定 $decided 项',
      one: '已决定 $decided 项',
    );
    return '$current / $total  （$_temp0）';
  }

  @override
  String get confApplyChoices => '应用这些选择';

  @override
  String confDecidedProgress(int decided, num total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '项',
      one: '项',
    );
    return '已决定 $decided/$total $_temp0';
  }

  @override
  String get confJumpToConflict => '跳到冲突处';

  @override
  String confJumpDecidedCount(int decided, int total) {
    return '已决定 $decided/$total';
  }

  @override
  String confJumpItemPage(int pageNumber) {
    return '第 $pageNumber 页';
  }

  @override
  String confJumpItemPageWithChapter(int pageNumber, String chapterName) {
    return '第 $pageNumber 页 · $chapterName';
  }

  @override
  String get confDismissDialogTitle => '要取消吗？';

  @override
  String get confDismissDialogBody => '未应用的选择会丢失。将保留本地版本。';

  @override
  String get confContinue => '继续';

  @override
  String get confCancel => '取消';

  @override
  String get confModifiedJustNow => '刚刚';

  @override
  String confModifiedMinutesAgo(int minutes) {
    return '$minutes 分钟前';
  }

  @override
  String confModifiedHoursAgo(num hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours 小时前',
      one: '$hours 小时前',
    );
    return '$_temp0';
  }

  @override
  String get confDeletePage => '删除这一页';

  @override
  String get confAsOnOtherDevice => '与另一台设备一致';

  @override
  String get symNewLibraryTitle => '新建库';

  @override
  String get symNewLibraryHint => '请输入库的名称';

  @override
  String get symRenameLibraryTitle => '重命名库';

  @override
  String get symNewNameHint => '新名称';

  @override
  String get symDeleteLibraryTitle => '删除库';

  @override
  String symDeleteLibraryConfirm(String name) {
    return '要删除“$name”及其中的所有符号吗？';
  }

  @override
  String get symCancel => '取消';

  @override
  String get symDelete => '删除';

  @override
  String get symRenameSymbolTitle => '重命名符号';

  @override
  String get symPanelTitle => '符号库';

  @override
  String get symNoLibraries => '还没有库';

  @override
  String get symNew => '新建';

  @override
  String get symSelectLibrary => '选择一个库';

  @override
  String get symNoSymbolsHint => '还没有符号\n用套索选中元素，然后按 ✚';

  @override
  String get symLassoSaveHint => '用套索选中元素 → 按 ✚ 保存到当前库';

  @override
  String get symRename => '重命名';

  @override
  String get symInsert => '插入';

  @override
  String get symOk => '好';

  @override
  String get rcbBannerTitle => '来自另一台设备的更改';

  @override
  String get rcbSeeDetails => '查看详情';

  @override
  String get rcbDismiss => '忽略';

  @override
  String get rcbIncomingChanges => '收到的更改';

  @override
  String get rcbTapPageHint => '点击某一页即可应用并跳转过去';

  @override
  String rcbNewImagesCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 张新图片',
      one: '1 张新图片',
    );
    return '$_temp0';
  }

  @override
  String get rcbKeepMine => '保留我的';

  @override
  String get rcbApplyAll => '全部应用';

  @override
  String get rcbBadgeNew => '新增';

  @override
  String get rcbBadgeModified => '已修改';

  @override
  String rcbPageTitle(int pageNumber) {
    return '第 $pageNumber 页';
  }

  @override
  String get rcbContentUpdated => '内容已更新';

  @override
  String rcbSummaryModifiedPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页已修改',
      one: '$count 页已修改',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryNewPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '新增 $count 页',
      one: '新增 $count 页',
    );
    return '$_temp0';
  }

  @override
  String rcbSummaryImages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 张图片',
      one: '$count 张图片',
    );
    return '$_temp0';
  }

  @override
  String get rcbChangesDetected => '检测到更改';

  @override
  String get nbUntitled => '未命名';

  @override
  String get nbDefaultChapterTitle => '第 1 章';

  @override
  String get nbOpeningNotebook => '正在打开笔记本…';

  @override
  String get nbDownloadingNotebook => '正在下载笔记本…';

  @override
  String get nbNotOnDeviceYet => '此设备上还没有它。';

  @override
  String get nbNoLocalCopyOffline => '本机没有这个笔记本的副本，而你也没有连接服务器来下载它。';

  @override
  String get nbServerDown => '服务器没有响应，现在无法下载这个笔记本。请在服务器恢复后重试。';

  @override
  String nbHalfUploaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '此笔记本还有 $count 页尚未上传',
    );
    return '$_temp0。请在书写它的设备上打开，等待上传完成。';
  }

  @override
  String nbOpenFailed(String error) {
    return '无法打开：$error';
  }

  @override
  String get nbSortModifiedDesc => '修改时间（最新在前）';

  @override
  String get nbSortModifiedAsc => '修改时间（最早在前）';

  @override
  String get nbSortTitleAsc => '标题 A→Z';

  @override
  String get nbSortTitleDesc => '标题 Z→A';

  @override
  String get nbSortCreatedDesc => '创建时间（最新在前）';

  @override
  String get nbSortCreatedAsc => '创建时间（最早在前）';

  @override
  String get nbSortColorGroup => '封面颜色';

  @override
  String cvFormatTooNew(int fileVersion, int supportedVersion) {
    return '这个笔记本使用了更新的格式（v$fileVersion，当前支持：v$supportedVersion）。请升级 AbelNotes 后再打开。';
  }

  @override
  String get setLanguageSystem => '跟随系统';

  @override
  String get setLanguageEnglish => 'English';

  @override
  String get setLanguageSpanish => 'Español';

  @override
  String get onbAppName => 'AbelNotes';

  @override
  String get setAboutAppName => 'AbelNotes';

  @override
  String get chromeLabelHighlighter => '荧光笔';

  @override
  String get chromeLabelLaser => '激光笔';

  @override
  String get importSourceTitle => '导入到笔记库';

  @override
  String get importSourceNotebook => '.abelnote 笔记本';

  @override
  String get importSourceObsidian => 'Obsidian 仓库';

  @override
  String get importSourceObsidianHint => '存放 Markdown 文件的文件夹';

  @override
  String get importSourceNotion => 'Notion 导出文件';

  @override
  String get importSourceNotionHint => '.zip 文件（Markdown 和 CSV）';

  @override
  String get importPhaseScanning => '正在扫描来源…';

  @override
  String importPhaseParsing(int current, int total) {
    return '正在读取第 $current 个文件，共 $total 个';
  }

  @override
  String importPhasePaginating(int current, int total) {
    return '正在排版第 $current 章，共 $total 章';
  }

  @override
  String get importPhasePackaging => '正在创建笔记本…';

  @override
  String get importCancel => '取消';

  @override
  String get importCancelled => '已取消导入';

  @override
  String importReportTitle(int count) {
    return '导入时有 $count 条警告';
  }

  @override
  String get importReportCopy => '复制';

  @override
  String get importReportClose => '关闭';

  @override
  String get importSourceOneNote => 'OneNote 文件';

  @override
  String get importSourceOneNoteHint => '.one 分区或 .onetoc2 笔记本';

  @override
  String get importSourceSamsung => 'Samsung Notes 文件';

  @override
  String get importSourceSamsungHint => '.sdocx 笔记（在 Samsung Notes 中：另存为文件）';

  @override
  String get importSourceSquid => 'Squid Notes 文件';

  @override
  String get importSourceSquidHint =>
      '.squidnote 笔记，可一次选择多个；同时选择 notes.manifest 可将文件夹保留为标签';

  @override
  String get libImportInviteTitle => '在其他应用里有笔记？';

  @override
  String get libImportInviteBody => '导入到这里，原文件保持不变。';

  @override
  String get libImportInviteLater => '以后再说';

  @override
  String get setOpenSourceLicenses => '开源许可';

  @override
  String get setOpenSourceLicensesSub => '随应用一起分发的第三方组件';

  @override
  String get csBackToContent => '返回内容';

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
  String get qlTrashDeletedNow => '刚刚删除';

  @override
  String qlTrashDeletedMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟前删除',
      one: '$count 分钟前删除',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时前删除',
      one: '$count 小时前删除',
    );
    return '$_temp0';
  }

  @override
  String qlTrashDeletedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天前删除',
      one: '$count 天前删除',
    );
    return '$_temp0';
  }

  @override
  String get qlAdvancedLocalOnly => '这些恢复工具仅在连接了服务器或 Google Drive 时适用。';

  @override
  String get qlNameRequired => '请输入名称';

  @override
  String get qlDuplicate => '创建副本';

  @override
  String qlDuplicateTitle(String title) {
    return '$title（副本）';
  }

  @override
  String get qlDuplicated => '笔记本已复制';

  @override
  String get qlDuplicateNoLocalCopy => '此笔记本不在本设备上。请先打开一次以下载，然后再创建副本。';

  @override
  String get qlDeleteOrphanBody => '这台设备上已没有此笔记本的任何副本，因此无法恢复。它将从笔记库中移除。';

  @override
  String get qlDeletedNoTrash => '已移除。这台设备上没有副本，因此没有任何内容进入回收站。';

  @override
  String get qlDeleteNeedsCopy => '此笔记本不在这台设备上，也无法下载以放入回收站。未删除任何内容：请在联网后重试。';

  @override
  String get qlOpenCorrupt => '此笔记本的数据已损坏，无法打开。';

  @override
  String qlSearchNoResults(String query) {
    return '没有与“$query”匹配的笔记本。';
  }

  @override
  String get qcMouseSelectHint => '使用笔工具时，鼠标用于选择。开启鼠标绘图后才能用鼠标书写。';

  @override
  String get qcMouseDrawEnable => '用鼠标绘图';

  @override
  String qiIssueRemoteImage(String arg) {
    return '未下载远程图片：$arg';
  }

  @override
  String qiIssueImageNotFound(String arg) {
    return '未找到图片：$arg';
  }

  @override
  String qiIssueImageUnreadable(String arg) {
    return '无法读取图片：$arg';
  }

  @override
  String qiIssueAttachmentUnsupported(String arg) {
    return '不支持的附件（仅支持图片）：$arg';
  }

  @override
  String qiIssueAttachmentTooLarge(String arg) {
    return '附件过大，已跳过：$arg';
  }

  @override
  String qiIssueEmbedUnsupported(String arg) {
    return '未导入嵌入文件（仅支持图片和笔记）：$arg';
  }

  @override
  String qiIssueNoteEmbedNotFound(String arg) {
    return '未找到嵌入的笔记：$arg';
  }

  @override
  String qiIssueNoteEmbedSkipped(String arg) {
    return '未展开嵌入的笔记（循环引用或嵌套过深）：$arg';
  }

  @override
  String get qiIssueFileUnreadable => '无法读取文件';

  @override
  String qiIssueFileTooLarge(int count) {
    return '文件过大（$count MB），已跳过';
  }

  @override
  String get qiIssueEncodingFallback => '文本不是有效的 UTF-8，已按 Latin-1 读取';

  @override
  String get qiIssueCsvUnreadable => '无法读取表格';

  @override
  String qiIssueZipEntryTooLarge(int count) {
    return '压缩包内文件过大（$count MB），已跳过';
  }

  @override
  String qiIssueZipTotalTooLarge(int count) {
    return '压缩包内容超过 $count MB，其余文件已跳过';
  }

  @override
  String qiIssueHiddenFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已跳过隐藏文件夹中的 $count 篇笔记',
    );
    return '$_temp0';
  }

  @override
  String qiIssueTooManyChapters(int count) {
    return '共 $count 个章节：建议分别导入子文件夹';
  }

  @override
  String qiIssuePagesTruncated(int count) {
    return '笔记在 $count 页后被截断';
  }

  @override
  String qiIssueOneNoteSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已跳过 $count 个不支持的元素',
    );
    return '$_temp0';
  }

  @override
  String get qiIssueSquidPageUnreadable => '无法读取某一页';

  @override
  String get qiIssueSquidPdfUnavailable => '无法打开 PDF，其页面保留为空白纸';

  @override
  String get qiIssueSquidTemplateUnavailable => '无法绘制模板，其页面保留为空白纸';

  @override
  String qiIssueSquidSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已跳过 $count 个不支持的元素（形状）',
    );
    return '$_temp0';
  }

  @override
  String get qiErrNoMarkdown => '所选文件夹中没有 Markdown (.md) 文件';

  @override
  String get qiErrNoNotionContent =>
      '该 zip 中没有 .md 或 .csv 文件：请使用 Notion 的“Markdown 与 CSV”导出';

  @override
  String get qiErrNothingImportable => '没有可导入的内容';

  @override
  String get qiErrZipUnreadable => 'zip 文件已损坏或不是有效的压缩包';

  @override
  String get qiErrNoOneNotePages => '此文件中没有可导入的页面';

  @override
  String get qiErrUnexpected => '意外错误';

  @override
  String qiOneNoteSection(int n) {
    return '分区 $n';
  }

  @override
  String get qiOneNotePage => '页面';

  @override
  String get qiPdfNotPdf => '此文件不是有效的 PDF';

  @override
  String get qiPdfCorrupt => '此 PDF 已损坏或不完整，无法读取';

  @override
  String get qiPdfEmpty => '此 PDF 没有页面';

  @override
  String get qiPdfUnsupported => '此 PDF 使用了不受支持的保护或功能';

  @override
  String get qiPdfPasswordCancelled => '已取消导入：未提供密码';

  @override
  String get qiPdfImportFailed => '无法导入该 PDF';

  @override
  String get qiPdfPasswordTitle => '受密码保护的 PDF';

  @override
  String get qiPdfPasswordBody => '请输入密码以导入此 PDF。';

  @override
  String get qiPdfPasswordHint => '密码';

  @override
  String get qiPdfPasswordWrong => '密码错误，请重试';

  @override
  String get qiPdfPasswordOpen => '打开';

  @override
  String qiPdfPageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '该 PDF 共有 $count 页。',
    );
    return '$_temp0';
  }

  @override
  String qiPdfStartOutOfRange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '该 PDF 共有 $count 页。起始页超出范围。',
    );
    return '$_temp0';
  }

  @override
  String get qsReauthBanner => '服务器不再接受你的登录。你的更改安全保存在此设备上，重新登录后会同步。';

  @override
  String get qsDriveReauthBanner =>
      'Google Drive 需要你重新登录。你的修改在本设备上是安全的，登录后会立即同步。';

  @override
  String get qsBrowserStorageFull =>
      '此浏览器已没有空间保存：重新加载页面时，最近的修改可能会丢失。请导出笔记本或释放空间。';

  @override
  String get qsReauthAction => '重新登录';

  @override
  String qsDeletedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 个笔记本已在另一台设备上删除。你的副本仅保留在这里。',
      one: '有 $count 个笔记本已在另一台设备上删除。你的副本仅保留在这里。',
    );
    return '$_temp0';
  }

  @override
  String get qsDeletedElsewhereHint => '长按笔记本并选择“重新同步这个笔记本”即可再次上传。';

  @override
  String get qsRefreshTooltip => '从服务器刷新';

  @override
  String get qsResumeSyncPending => '无法连接服务器。服务器恢复后会立即上传此笔记本。';

  @override
  String get qsResumeSyncUploaded => '已上传。此笔记本已恢复同步。';

  @override
  String get qsNoServerConnected => '未连接任何服务器。';

  @override
  String get qsLoginWrongCredentials => '服务器拒绝了用户名或密码。';

  @override
  String get qsLoginNotAServer => '在此地址未找到 Nextcloud 或 WebDAV 服务器。请检查网址。';

  @override
  String get qsLoginUnreachable => '无法连接服务器。请检查地址和网络连接。';

  @override
  String get qsLoginThrottled => '尝试次数过多。服务器要求你稍等片刻再试。';

  @override
  String get qsLoginServerError => '服务器返回错误。请稍后再试。';

  @override
  String get quPenNoMonitor => '未检测到活动显示器。';

  @override
  String get quPenNoDevice => '未找到手写笔设备。';

  @override
  String get quPenBadGeometry => '桌面几何信息无效。';

  @override
  String quPenToolMissing(String tool) {
    return '未找到 $tool。';
  }

  @override
  String quPenToolFailed(String tool) {
    return '$tool 执行失败。';
  }

  @override
  String get quDiffStrokes => '笔画';

  @override
  String get quDiffImages => '图片';

  @override
  String get quDiffShapes => '形状';

  @override
  String get quDiffTexts => '文本';

  @override
  String get quDefaultChapter => '第 1 章';

  @override
  String qtNeedsOpenToUpload(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 个笔记本在其他地方也有更改：$names',
      one: '“$names”在其他地方也有更改',
    );
    return '$_temp0';
  }

  @override
  String get qtNeedsOpenToUploadHint => '打开即可合并并上传你的更改。';

  @override
  String get qtResumeSyncNeedsOpen => '此笔记本已恢复同步。打开它以合并在其他设备上所做的更改。';

  @override
  String libImportSuccessMany(int count) {
    return '已导入 $count 个笔记本';
  }

  @override
  String libImportBatchSummary(int imported, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: '已导入 $imported 个笔记本',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '$failed 个文件失败',
    );
    return '$_temp0，$_temp1';
  }

  @override
  String get pgtTitlePages => '页面';

  @override
  String pgtEyebrow(String notebook, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
    );
    return '$notebook · $_temp0';
  }

  @override
  String get pgtSelect => '选择';

  @override
  String get pgtSelectPages => '选择页面';

  @override
  String get pgtAll => '全部';

  @override
  String get pgtNone => '无';

  @override
  String get pgtDone => '完成';

  @override
  String get pgtNoChapter => '无章节';

  @override
  String get pgtCopy => '复制';

  @override
  String get pgtMove => '移动';

  @override
  String get pgtTagMoving => '移动中';

  @override
  String get pgtHintPlaceMove => '点按一页，将页面放在它之后；点按它的左边缘，则放在它之前。确认之前不会有任何改动。';

  @override
  String get pgtHintPlaceCopy => '点按一页，将页面粘贴到它之后；点按它的左边缘，则粘贴到它之前。';

  @override
  String get pgtMoveHere => '移到此处';

  @override
  String get pgtPasteHere => '粘贴到此处';

  @override
  String get pgtMoveShort => '移动';

  @override
  String get pgtPasteShort => '粘贴';

  @override
  String pgtPasteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
    );
    return '粘贴 $_temp0';
  }

  @override
  String pgtPasteCountShort(int count) {
    return '粘贴 $count';
  }

  @override
  String get pgtThisNotebook => '当前笔记本';

  @override
  String get pgtAnotherNotebook => '其他笔记本…';

  @override
  String pgtMoveToNb(String notebook) {
    return '移到 $notebook';
  }

  @override
  String pgtPasteIntoNb(String notebook) {
    return '粘贴到 $notebook';
  }

  @override
  String get pgtPosStart => '在开头';

  @override
  String pgtPosAfter(int page) {
    return '在第 $page 页之后';
  }

  @override
  String get pgtPosEnd => '在末尾';

  @override
  String pgtPosChapterEnd(String chapter) {
    return '$chapter 末尾';
  }

  @override
  String get pgtChapterMenuHead => '页面所在章节';

  @override
  String pgtTrayMoving(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页 · 移动中',
    );
    return '$_temp0';
  }

  @override
  String pgtTrayCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已复制 $count 页',
    );
    return '$_temp0';
  }

  @override
  String get pgtSavedShort => '已保存';

  @override
  String get pgtSavedLong => '已保存在此设备上，关闭应用后仍然保留。';

  @override
  String pgtFrom(String notebook) {
    return '来自 $notebook';
  }

  @override
  String pgtFromChapter(String notebook, String chapter) {
    return '来自 $notebook › $chapter';
  }

  @override
  String pgtFromSeveral(String notebook) {
    return '来自 $notebook › 多个章节';
  }

  @override
  String pgtSourceDeleted(String notebook) {
    return '$notebook 已被删除，这些页面现在是副本';
  }

  @override
  String get pgtTrayOptions => '页面托盘选项';

  @override
  String get pgtCancelMove => '取消移动';

  @override
  String get pgtCancelMoveHint => '页面从未被移除';

  @override
  String get pgtClearTray => '清空托盘';

  @override
  String get pgtChooseWhere => '在页面中选择位置';

  @override
  String get pgtChooseWhereHint => '打开此笔记本的页面，托盘已就绪';

  @override
  String pgtOpenSource(String notebook) {
    return '打开 $notebook';
  }

  @override
  String get pgtOpenSourceHint => '这些页面的来源';

  @override
  String get pgtUndo => '撤销';

  @override
  String get pgtShow => '查看';

  @override
  String pgtChooserTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
    );
    return '将 $_temp0移到…';
  }

  @override
  String get pgtRecent => '最近';

  @override
  String get pgtChooserEmpty => '此设备上没有其他笔记本。';

  @override
  String get pgtBrowseLibrary => '浏览资料库';

  @override
  String pgtNbPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
    );
    return '$_temp0';
  }

  @override
  String pgtNbChapters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个章节',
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
      other: '$count 页',
    );
    return '选择一个笔记本来移入 $_temp0。点按封面，或使用它的 … 菜单。';
  }

  @override
  String pgtLibHintPaste(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
    );
    return '选择一个笔记本来粘贴 $_temp0。点按封面，或使用它的 … 菜单。';
  }

  @override
  String pgtBadgeMoving(int count) {
    return '$count 页移动中';
  }

  @override
  String pgtCardMoveHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
    );
    return '将 $_temp0移到此处';
  }

  @override
  String pgtCardPasteHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页',
    );
    return '在此粘贴 $_temp0';
  }

  @override
  String get pgtWhereStart => '在开头';

  @override
  String pgtWhereAfter(int page) {
    return '在第 $page 页之后';
  }

  @override
  String get pgtWhereEnd => '在末尾';

  @override
  String pgtWhereChapterEnd(String chapter) {
    return '在 $chapter 末尾';
  }

  @override
  String pgtToastCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已复制 $count 页。打开任意笔记本即可粘贴。',
    );
    return '$_temp0';
  }

  @override
  String pgtToastCopiedSkipped(int count, int skipped) {
    return '已复制 $count 页；$skipped 页尚未加载，已跳过。';
  }

  @override
  String pgtToastMoveReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 页已准备移动。确认之前不会有任何改动。',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoveReadySkipped(int count, int skipped) {
    return '$count 页已准备移动；$skipped 页尚未加载，已跳过。确认之前不会有任何改动。';
  }

  @override
  String pgtToastMoveCancelled(int count, String notebook) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已取消移动。$count 页仍留在 $notebook。',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastTrayCleared => '托盘已清空';

  @override
  String pgtToastPasted(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已将 $count 页粘贴到 $notebook，$where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastMoved(int count, String notebook, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已将 $count 页移到 $notebook，$where',
    );
    return '$_temp0';
  }

  @override
  String pgtToastDuplicated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已复制 $count 页',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndone => '已撤销';

  @override
  String pgtToastTooMany(int max) {
    return '托盘最多容纳 $max 页，请少选一些。';
  }

  @override
  String get pgtToastNothing => '这些页面尚未就绪（仍在加载），请稍后再试。';

  @override
  String get pgtToastTrayNotSaved => '无法将托盘保存到此设备，关闭应用后将丢失。';

  @override
  String get pgtToastPagesGone => '这些页面已不在此笔记本中。';

  @override
  String get pgtToastTrayDamaged => '已保存的托盘不完整，未粘贴任何内容。';

  @override
  String get pgtToastDestFailed => '无法保存粘贴的页面，未做任何改动。';

  @override
  String get pgtToastDestUnavailable => '该笔记本目前无法编辑，未做任何改动。';

  @override
  String pgtToastSourceFailed(String notebook) {
    return '页面已添加，但无法从 $notebook 中移除。两个笔记本里都有这些页面；托盘现在是副本。';
  }

  @override
  String pgtToastMoveResumed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已完成之前中断的 $count 页移动。',
    );
    return '$_temp0';
  }

  @override
  String get pgtToastUndoFailed => '无法撤销，请检查两个笔记本。';

  @override
  String get csTapUndone => '已撤销';

  @override
  String get csTapRedone => '已重做';

  @override
  String get setSectionModules => '模块';

  @override
  String get setModulesIntro => '可选功能。关闭的功能不占用内存，用过它的页面保持不变。';

  @override
  String get modStatusReady => '就绪';

  @override
  String get modStatusLoading => '加载中…';

  @override
  String get modStatusUnavailable => '未安装模型';

  @override
  String get modStatusDisabled => '已关闭';

  @override
  String modMeta(String version, String license) {
    return '版本 $version · 许可证 $license';
  }

  @override
  String modAssetLicense(String license) {
    return '模型：$license';
  }

  @override
  String get modBeta => '测试版';

  @override
  String get modBetaHint => '测试期间免费';

  @override
  String get modOnDevice => '小型模型，完全在你的设备上运行，不发送任何数据。';

  @override
  String get modCircuitsName => '电路识别';

  @override
  String get modCircuitsDesc => '识别选中的手绘电路，并用规整的符号和导线重绘。请检查结果：部分元件可能有误。';

  @override
  String get modMathInkName => '公式识别';

  @override
  String get modMathInkDesc => '识别选中的手写公式，并转换为可编辑的 LaTeX。请检查结果：部分符号可能有误。';

  @override
  String get modTextInkName => '手写转文字';

  @override
  String get modTextInkDesc =>
      '将选中的手写内容转换为输入文字，其中的公式转换为 LaTeX。仅支持拉丁字母。请检查结果：部分单词可能有误。';

  @override
  String get csRecognizeMathFailed => '未识别出公式';

  @override
  String get mathEditTitle => '编辑公式';

  @override
  String get mathCopyLatex => '复制 LaTeX';

  @override
  String get mathLatexCopied => '已复制 LaTeX';

  @override
  String get mathEditHint => 'LaTeX 代码';

  @override
  String get mathEditInvalid => '公式无效';

  @override
  String get csRecognizeCircuit => '识别电路';

  @override
  String get csRecognizeCircuitFailed => '未识别到电路';

  @override
  String get csRecognizeBusy => '正在识别…';

  @override
  String get csRecognizeModelMissing => '识别模型未加载';

  @override
  String get csRecognizeNoInk => '所选内容中没有笔迹';

  @override
  String get csRecognizeError => '识别出错';

  @override
  String get csRecognizeImageMissing => '图片尚未加载';

  @override
  String get csRecognize => '识别';

  @override
  String get csRecognizedAsFormula => '已识别为公式';

  @override
  String get csRecognizedAsText => '已识别为文字';

  @override
  String get csRecognizedAsCircuit => '已识别为电路';

  @override
  String get csRecognizeChange => '更改';

  @override
  String get csRecognizeAs => '识别为';

  @override
  String get csRecognizeAsFormula => '公式';

  @override
  String get csRecognizeAsCircuit => '电路';

  @override
  String get csRecognizeAsText => '文字';

  @override
  String get csRecognizeDrawing => '看起来是图画：没有可识别的内容';

  @override
  String csRecognizeModuleOff(String module) {
    return '$module已关闭：请在“设置 > 模块”中开启';
  }

  @override
  String get imgConvertToInk => '转换为笔迹';

  @override
  String get csPhotoInkBusy => '正在读取手写内容…';

  @override
  String get csPhotoInkFailed => '图片中未找到手写内容';

  @override
  String shareImportTitle(String name) {
    return '导入 $name';
  }

  @override
  String shareImportTitleMany(int count) {
    return '导入 $count 个文件';
  }

  @override
  String get shareImportNewNotebookHint => 'PDF 的每一页成为一页';

  @override
  String get shareImportAddTo => '添加到笔记本';

  @override
  String get shareImportDefaultTitle => '已导入';

  @override
  String shareImportWhere(String notebook) {
    return '放在“$notebook”的哪里？';
  }

  @override
  String shareImportEndOf(String chapter) {
    return '“$chapter”末尾';
  }

  @override
  String get shareImportNewChapterHint => '在最后一章之后';

  @override
  String get shareImportAtEnd => '笔记本末尾';

  @override
  String get csOpenBeside => '在旁边打开';

  @override
  String get csOpenBesideSub => '书写时查看另一本笔记本';

  @override
  String get csCloseBeside => '关闭旁边的笔记本';

  @override
  String get refPickTitle => '要在旁边打开的笔记本';

  @override
  String get refNoOthers => '没有其他笔记本。';

  @override
  String get refLoadFailed => '无法打开此笔记本。如果它不在这台设备上，需要联网。';

  @override
  String get refZoomIn => '放大';

  @override
  String get refZoomOut => '缩小';

  @override
  String get refSwapSides => '交换位置';

  @override
  String get winMirrorBanner => '只读：此笔记本也在另一个窗口中打开，会自动更新。';

  @override
  String get winOpenElsewhere => '此笔记本已在另一个窗口中打开。请在那里关闭后重试。';

  @override
  String get winOpenNewWindow => '在新窗口中打开';

  @override
  String get winOpenNewWindowSub => '在这里书写时，可在另一块屏幕上阅读页面';

  @override
  String get libDropHint => '松开以导入';

  @override
  String get libDropUnsupported =>
      '无法导入这些文件。请尝试 PDF、图片、笔记本、OneNote、Notion 或 Obsidian 文件夹。';

  @override
  String get csDropHint => '松开以插入到此处';

  @override
  String get csDropUnsupported => '此处只能插入图片和 PDF。';

  @override
  String get donScreenTitle => '待捐赠的样本';

  @override
  String get donScreenIntro =>
      '如果某个样本与你写的内容不符，点按它进行修正或丢弃。在你点按“发送”之前，任何内容都不会离开这个浏览器：AbelNotes 应用从不发送手写，只有这个页面会。';

  @override
  String get donPrivacy => '隐私政策';

  @override
  String get donSentHeader => '你的捐赠';

  @override
  String donAcceptedTotal(int count) {
    return '已接受的样本：$count';
  }

  @override
  String get donKeepCode => '请保存回执码：没有它，就无法查找、查询或删除一次捐赠。';

  @override
  String donConsentGiven(String date) {
    return '已于 $date 同意。';
  }

  @override
  String donConsentGivenRepublish(String date) {
    return '已于 $date 同意，包括发布到数据集。';
  }

  @override
  String get donWithdraw => '撤回';

  @override
  String donWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已撤回同意，并删除了 $count 份捐赠。',
      zero: '已撤回同意。',
    );
    return '$_temp0';
  }

  @override
  String donWithdrawFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已撤回同意，但有 $count 份捐赠暂时无法删除。请用其“删除”按钮重试。',
    );
    return '$_temp0';
  }

  @override
  String get donWithdrawTitle => '撤回同意？';

  @override
  String get donWithdrawBody =>
      '此处列出的每份捐赠都会从存储和今后的训练中删除。已用它们训练好的模型保持不变。下次发送前会再次征求你的同意。';

  @override
  String donQueueSummary(int toReview, int reviewed) {
    return '待检查：$toReview · 已检查：$reviewed';
  }

  @override
  String donSendCount(int count) {
    return '发送（$count）';
  }

  @override
  String donSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已发送 $count 个样本',
    );
    return '$_temp0';
  }

  @override
  String get donDeleteTitle => '删除这次捐赠？';

  @override
  String get donDeleteBody => '其中的样本会从存档和今后的训练中移除。已用它们训练好的模型保持不变。';

  @override
  String get donDelete => '删除';

  @override
  String get donDeleted => '捐赠已删除';

  @override
  String donParts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个元件',
    );
    return '$_temp0';
  }

  @override
  String get donReviewed => '已检查';

  @override
  String get donToReviewShort => '待检查';

  @override
  String donStatusAccepted(int count) {
    return '已接受 $count 个';
  }

  @override
  String get donStatusRejected => '未被接受';

  @override
  String get donStatusInReview => '审核中';

  @override
  String donSamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个样本',
    );
    return '$_temp0';
  }

  @override
  String get donCopyCode => '复制回执码';

  @override
  String get donCodeCopied => '回执码已复制';

  @override
  String get donErrOffline => '无法连接服务器，请稍后再试。';

  @override
  String get donErrBusy => '当前发送过多，请一分钟后再试。';

  @override
  String get donErrFull => '今日上限已满，请明天再试。';

  @override
  String get donErrRefused => '服务器拒绝了这些样本。';

  @override
  String get donErrNotFound => '找不到该捐赠。';

  @override
  String get donErrServer => '服务器出错，请稍后再试。';

  @override
  String get donConsentTitle => '发送之前';

  @override
  String get donConsentWhat =>
      '发送的内容：每个样本的笔迹（位置、相对时间和压力）及其内容（电路元件或公式）。不包含账户、姓名或设备标识，也不包含你笔记中的任何内容。';

  @override
  String get donConsentWhy =>
      'AbelNotes 用它们来训练和评估设备端识别，让它学会像你这样的手写。除非你勾选最后一个选项，它们不会公开。请不要书写签名、姓名或任何其他能识别出你或他人的内容。';

  @override
  String get donConsentReceipt =>
      '每次发送都会生成一个回执码，保存在这个浏览器里：凭它你可以随时删除这次捐赠。在此撤回同意会删除列出的所有捐赠。';

  @override
  String get donConsentController => '谁对这些数据负责、保存多久以及你有哪些权利：请参阅隐私政策。';

  @override
  String get donConsentTrain => '我同意 AbelNotes 使用这些样本训练其识别模型。';

  @override
  String get donConsentAge => '我已年满 16 岁，并达到所在地区可自行同意的年龄（印度为 18 岁）。';

  @override
  String get donConsentRepublish => 'AbelNotes 也可以将它们发布到数据集中（可选）。';

  @override
  String get donConsentRepublishNote => '数据集一旦发布，他人已制作的副本无法收回：撤回同意只会停止今后的发布。';

  @override
  String get donReviewTitle => '检查样本';

  @override
  String get donReset => '还原';

  @override
  String get donNoParts => '已没有元件。请丢弃该样本，或拖出一个框来添加元件。';

  @override
  String get donReviewHint => '点按元件可修正或移除它。在漏识别的元件周围拖出一个框即可添加。双指缩放或滚动滚轮可放大。';

  @override
  String get donDiscard => '丢弃';

  @override
  String get donMarkReviewed => '正确';

  @override
  String get donPickSymbol => '这是什么元件？';

  @override
  String get donRemovePart => '移除此元件';

  @override
  String get donFitView => '适应视图';

  @override
  String get symResistor => '电阻';

  @override
  String get symCapacitor => '电容';

  @override
  String get symCapacitorPolarized => '极性电容';

  @override
  String get symInductor => '电感';

  @override
  String get symDiode => '二极管';

  @override
  String get symVoltageDc => '直流电压源';

  @override
  String get symVoltageAc => '交流电压源';

  @override
  String get symBattery => '电池';

  @override
  String get symCurrentSource => '电流源';

  @override
  String get symBjt => '双极型晶体管';

  @override
  String get symFet => '场效应管';

  @override
  String get symOpamp => '运算放大器';

  @override
  String get symIc => '集成电路';

  @override
  String get symTransformer => '变压器';

  @override
  String get symSwitch => '开关';

  @override
  String get symGnd => '接地';

  @override
  String get symVss => '电源（VCC/VSS）';

  @override
  String get symJunction => '节点';

  @override
  String get symCrossover => '交叉不相连';

  @override
  String get symTerminal => '端子';

  @override
  String get symArrow => '箭头';

  @override
  String get symText => '文字';

  @override
  String get donEmptyGuided => '还没有样本。写几个公式或符号，它们就会出现在这里。';

  @override
  String get donFormulaHintGuided => '这个公式是你按提示写的。如果你写的是别的内容，请修改 LaTeX 或丢弃该样本。';

  @override
  String get donLatexLabel => 'LaTeX';

  @override
  String get donLatexEmpty => '缺少 LaTeX';

  @override
  String get donLatexTooLong => '太长：最多 1000 个字符';

  @override
  String get donLatexNotAscii => '只能使用基本字符：请用 LaTeX 命令代替带重音的字母或符号';

  @override
  String get donLatexInvalid => '不是有效的 LaTeX：请检查花括号和命令';

  @override
  String get donGuidedTitle => '为 AbelNotes 书写';

  @override
  String get donGuidedIntro =>
      '照着你看到的内容书写，就像在笔记里一样，帮助 AbelNotes 的识别学会像你这样的手写。AbelNotes 应用从不发送你的手写：捐赠只来自这个页面。在你检查并点按“发送”之前，样本只保存在这个浏览器里。';

  @override
  String get donGuidedFormulas => '公式';

  @override
  String get donGuidedCircuits => '电路符号';

  @override
  String get donGuidedWriteFormula => '写出这个公式';

  @override
  String get donGuidedDrawSymbol => '只画这个符号，两端引线短一些';

  @override
  String get donGuidedWriteText => '写出这个标注';

  @override
  String get donGuidedPadHint => '用笔、手指或鼠标在这里书写';

  @override
  String get donGuidedUndo => '撤销笔画';

  @override
  String get donGuidedClear => '清除';

  @override
  String get donGuidedSkip => '跳过';

  @override
  String get donGuidedNext => '下一个';

  @override
  String donGuidedReview(int count) {
    return '检查并发送（$count）';
  }

  @override
  String get donGuidedFull => '队列已满：请先发送或丢弃一些样本。';

  @override
  String get donGuidedTabTitle => '参与贡献 · AbelNotes';

  @override
  String get srchSection => '在你的笔记中';

  @override
  String get srchLikely => '可能在这里，字迹不清';

  @override
  String srchHitsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '笔记中有 $count 处匹配',
    );
    return '$_temp0';
  }

  @override
  String srchPageN(int page) {
    return '第 $page 页';
  }

  @override
  String srchShowMore(int count) {
    return '再显示 $count 条';
  }

  @override
  String get srchIndexing => '正在为笔记建立索引…';

  @override
  String srchNoMatch(String query) {
    return '没有包含“$query”的笔记。';
  }

  @override
  String get findHint => '在笔记本中查找…';

  @override
  String get findInNotebook => '在笔记本中查找';

  @override
  String get findShort => '查找';

  @override
  String get findInNotebookSub => '文本、公式和 PDF';

  @override
  String findCount(int current, int total) {
    return '$current/$total';
  }

  @override
  String get findNone => '无匹配';

  @override
  String get findPrevious => '上一个 (Shift+Enter)';

  @override
  String get findNext => '下一个 (Enter)';

  @override
  String get findClose => '关闭 (Esc)';

  @override
  String get scanNotes => '扫描笔记';

  @override
  String get scanNotesSub => '相机或图片，纸张或黑板';

  @override
  String get scanSearching => '正在寻找纸张';

  @override
  String get scanHoldStill => '保持稳定';

  @override
  String get scanTooDark => '太暗了：请打开灯光';

  @override
  String get scanGlare => '有反光：请稍微倾斜手机';

  @override
  String get scanReady => '已找到纸张';

  @override
  String get scanReadyTap => '已找到纸张：点按拍摄';

  @override
  String get scanBoardFills => '黑板占满画面：点按拍摄';

  @override
  String get scanPaper => '纸张';

  @override
  String get scanBoard => '黑板';

  @override
  String get scanAuto => '自动拍摄';

  @override
  String get scanAutoShort => '自动';

  @override
  String get scanAutoOn => '开';

  @override
  String get scanAutoOff => '关';

  @override
  String get scanTorch => '灯光';

  @override
  String get scanPickPicture => '选择图片';

  @override
  String get scanCapture => '拍摄';

  @override
  String get scanClose => '关闭';

  @override
  String get scanCameraDenied => '相机访问被拒绝。你可以在设置中允许，或选择一张图片。';

  @override
  String get scanCameraMissing => '没有可用的相机。你可以选择一张图片。';

  @override
  String get scanEdges => '边缘';

  @override
  String get scanResult => '结果';

  @override
  String get scanDragCorners => '将四个角拖到纸张边缘';

  @override
  String get scanNoSheet => '未找到纸张：将四个角拖到其边缘';

  @override
  String get scanWholePicture => '整张图片';

  @override
  String get scanFindSheet => '查找纸张';

  @override
  String get scanRotate => '旋转';

  @override
  String get scanLookScan => '扫描';

  @override
  String get scanLookOriginal => '原图';

  @override
  String get scanInsert => '插入图片';

  @override
  String get scanAsInk => '转换为笔迹';

  @override
  String get scanRetake => '重拍';

  @override
  String get scanNext => '下一步';

  @override
  String get scanWorking => '正在拉直纸张…';

  @override
  String get scanReadFailed => '无法读取图片';

  @override
  String get qcHandHint => '抓手模式下，手指用来移动页面。点按钢笔即可用手指书写。';

  @override
  String get qcHandHintAction => '用钢笔';

  @override
  String libDefaultNotebookTitle(int n) {
    return '笔记本 $n';
  }

  @override
  String get chromeFingerMovesTooltip => '手指移动页面';

  @override
  String get chromeFingerWritesTooltip => '手指书写';

  @override
  String get onbSubtitle => '手写公式变成整洁的 LaTeX，电路变成电路图。';

  @override
  String get onbStartWriting => '开始书写';

  @override
  String get onbHaveCloud => '云端已有笔记？';

  @override
  String get onbNextcloudPill => 'Nextcloud';

  @override
  String get libStarterNotebookTitle => '我的笔记本';

  @override
  String get backupNudgeTitle => '保护好你的笔记：连接 Drive 或 Nextcloud';

  @override
  String get supportTitle => '支持 AbelNotes';

  @override
  String get supportNudge => '喜欢 AbelNotes 吗？';

  @override
  String get supportNotNow => '以后再说';

  @override
  String get supportNudgeHint => '每月 3 美元起，或一次性支持';

  @override
  String get supportUsesTitle => '你的支持用于';

  @override
  String get supportUseApple => 'Apple 年度开发者费用，用于在 iPad 上发布 AbelNotes';

  @override
  String get supportUseServers => '网站、网页应用及其服务器';

  @override
  String get supportUseTime => '开发新功能和修复问题的时间';

  @override
  String get supportNudgeOpen => '在 GitHub 上支持';

  @override
  String get supportFactOpen => '开源';

  @override
  String get supportFactYours => '你的数据属于你';

  @override
  String get supportFactNoAds => '无广告';

  @override
  String get supportNudgeBody =>
      '免费，并将一直免费。这是一个利用业余时间开发的独立项目：一点支持就能让它继续下去，并帮助它登上 iPad。';

  @override
  String get supportAboutBody => '免费，并将一直免费。这是一个利用业余时间开发的独立项目：一点支持就能让它继续下去。';

  @override
  String get supportThanks => '感谢你支持 AbelNotes！';

  @override
  String get setRateOnPlay => '在 Google Play 上评分';

  @override
  String get setRateOnPlaySub => '一条评价能帮助更多人发现 AbelNotes。';

  @override
  String get setRateOnPlayAction => '评分';

  @override
  String get setAboutOfflineFoss => '可离线使用；与 Nextcloud 或 WebDAV 同步是可选的。';

  @override
  String get backupNudgeTitleFoss => '保护好你的笔记：连接 Nextcloud 或 WebDAV';

  @override
  String get qlAdvancedLocalOnlyFoss => '这些恢复工具仅在连接了服务器时适用。';

  @override
  String get qcStylusSwitched => '现在手指用来移动页面';

  @override
  String get qcStylusOnlyHint => '手指用来移动页面，只有触控笔可以书写';

  @override
  String get qcStylusKeepFinger => '用手指书写';

  @override
  String get qcRecognizeHint => '用套索圈出公式或电路，然后点按“识别”。';

  @override
  String get csRecognizeNothingFound => '所选内容中未识别出任何内容。';

  @override
  String get syncLocalOnlyExplain => '仅保存在这台设备上。在设置中连接云端即可同步。';

  @override
  String get syncKeptLocalExplain => '只保留在这台设备上：此笔记本的同步已关闭。';

  @override
  String get libNewNotebookSub => '分页，就像纸质笔记本';

  @override
  String get libNewSketchSub => '一张无限画布';

  @override
  String get e2eTitle => '端到端加密';

  @override
  String get e2eOffDesc => '已关闭。服务器的管理者可以读取你的笔记。';

  @override
  String get e2eOnDesc => '已开启。笔记在上传前已在你的设备上加密：只有知道口令的设备才能读取。';

  @override
  String get e2eCheckingDesc => '正在检查服务器…';

  @override
  String get e2eLockedDesc => '此资料库已加密。在此设备上解锁后即可同步。';

  @override
  String e2eMigratingDesc(int done, int total) {
    return '正在加密资料库：$done/$total 个文件';
  }

  @override
  String e2eDisablingDesc(int done, int total) {
    return '正在移除加密：$done/$total 个文件';
  }

  @override
  String get e2ePendingDesc => '正在加密资料库…';

  @override
  String get e2ePassHint => '你可以继续书写。如果关闭应用，下次打开时会从中断处继续。完成后会恢复同步。';

  @override
  String get e2ePassWaiting => '已暂停：部分文件尚未复制。应用会自动重试，不会丢失任何内容。';

  @override
  String get e2eMissingDesc => '此资料库曾经加密，但服务器上已没有其密钥文件。同步已暂停，以免任何内容以可读形式上传。';

  @override
  String get e2eMissingGo => '不加密同步';

  @override
  String get e2eMissingBody => '仅当您自己关闭了加密或删除了服务器上的资料库时才继续。您的笔记将以服务器可读取的形式上传。';

  @override
  String get e2eShareNote => '加密已开启，但在您撤销链接之前，此 PDF 在您的服务器上仍可读取。';

  @override
  String get e2eTrashTitle => '资料库已加密，还剩一步需要你完成。';

  @override
  String get e2eTrashBody =>
      '旧的可读副本可能仍在服务器的回收站中（Nextcloud 默认保留 30 天）。请先在另一台设备上打开几个笔记本，再清空服务器的回收站：此操作无法撤销。';

  @override
  String get e2eTrashDone => '已完成，隐藏';

  @override
  String get e2eTurnOn => '开启';

  @override
  String get e2eUnlock => '解锁';

  @override
  String get e2eChangePassphrase => '更改口令';

  @override
  String get e2eNewRecovery => '新的恢复密钥';

  @override
  String get e2eTurnOff => '关闭';

  @override
  String get e2eForget => '在此设备上忘记';

  @override
  String get e2eIntroTitle => '加密你的资料库？';

  @override
  String get e2eIntroBody =>
      '笔记本、图片、PDF 和文件夹名称都会在你的设备上加密。服务器只保存它无法读取的文件。\n\n请先在你使用的所有设备上更新 AbelNotes：旧版本无法打开加密的资料库。\n\n如果口令和恢复密钥都丢失，任何人都无法从服务器找回你的笔记。\n\n加密期间服务器会同时保存两份副本，因此需要大约与整个资料库相同的可用空间。';

  @override
  String get e2eContinue => '继续';

  @override
  String get e2ePassphraseTitle => '设置口令';

  @override
  String get e2ePassphraseHint => '至少 10 个字符。几个互不相关的词就很好。';

  @override
  String get e2ePassphrase => '口令';

  @override
  String get e2ePassphraseRepeat => '再次输入口令';

  @override
  String get e2ePassphraseShort => '至少 10 个字符。';

  @override
  String get e2ePassphraseMismatch => '两次输入的口令不同。';

  @override
  String get e2eRecoveryTitle => '你的恢复密钥';

  @override
  String get e2eRecoveryBody => '请把它保存在安全的地方，不要存放在此设备上。忘记口令时可用它打开资料库。它只会显示这一次。';

  @override
  String get e2eCopy => '复制';

  @override
  String get e2eCopied => '已复制';

  @override
  String get e2eRecoveryConfirm => '输入最后 4 个字符，确认你已保存';

  @override
  String get e2eRecoveryWrong => '这不是最后 4 个字符。';

  @override
  String get e2eStart => '加密';

  @override
  String get e2eUnlockTitle => '解锁加密的资料库';

  @override
  String get e2eUnlockBody => '输入开启加密时设置的口令或恢复密钥。';

  @override
  String get e2eUseRecovery => '使用恢复密钥';

  @override
  String get e2eUsePassphrase => '使用口令';

  @override
  String get e2eRecoveryKey => '恢复密钥';

  @override
  String get e2eWrongSecret => '无法用它打开此资料库。';

  @override
  String get e2eTurnOffTitle => '关闭加密？';

  @override
  String get e2eTurnOffBody => '服务器上的所有文件都会重新以明文写入，服务器将能读取你的笔记。';

  @override
  String get e2eForgetTitle => '在此设备上忘记密钥？';

  @override
  String get e2eForgetBody => '在你再次解锁之前，此设备将停止同步。资料库仍保持加密。';

  @override
  String get e2eNewPassphraseTitle => '新口令';

  @override
  String get e2eDone => '完成';

  @override
  String get e2eLockedBanner => '此资料库已加密：解锁后即可同步。';

  @override
  String get e2eElsewhereMigratingDesc => '正在另一台设备上开启加密。完成前同步已暂停，完成后请解锁这台设备。';

  @override
  String get e2eElsewhereDisablingDesc => '正在另一台设备上关闭加密。完成前同步已暂停。';

  @override
  String get e2eDisablingPendingDesc => '正在移除加密…';

  @override
  String e2eFailed(String error) {
    return '无法完成：$error';
  }

  @override
  String get vaultOn => '此设备上的笔记也已加密。';

  @override
  String vaultWorking(int done, int total) {
    return '正在加密此设备上的笔记：$done/$total 个文件。您可以继续使用。';
  }

  @override
  String get vaultPending => '此设备上的部分文件尚未加密。AbelNotes 会自动重试。';

  @override
  String get vaultNoKeyring => '此设备上的笔记未加密：系统没有可安全存放密钥的位置。';

  @override
  String get vaultWeb => '保存在此浏览器中的副本未加密。';

  @override
  String get vaultLockedTitle => '您的笔记已锁定';

  @override
  String get vaultLockedBody =>
      '此设备上的笔记已加密，但系统没有把密钥交给 AbelNotes。请输入笔记库的密码短语，或解锁系统密钥环后重试。';

  @override
  String get vaultLockedNoCard =>
      '此设备上的笔记已加密，但系统没有把密钥交给 AbelNotes。请解锁系统密钥环后重试。';

  @override
  String get vaultStillLocked => '密钥仍不可用。';

  @override
  String get vaultRetry => '重试';

  @override
  String get vaultSetAside => '不使用这些笔记并开始';

  @override
  String get vaultSetAsideBody =>
      '加密文件会保留在此设备的单独文件夹中，AbelNotes 将以空白状态启动。服务器上的内容可以重新下载。从未上传的更改没有密钥将无法读取。';

  @override
  String get updateGateTitle => '更新后即可继续';

  @override
  String get updateGateBody => '此更新修复了一个重要问题。你的笔记会保留在原处。';

  @override
  String get updateGateButton => '更新';

  @override
  String get updateNoticeReady => 'AbelNotes 有新版本可用。';

  @override
  String get updateNoticeRunning => '正在更新 AbelNotes…';

  @override
  String get flatpakUpdateInstalled => '更新已安装。重启 AbelNotes 后生效。';

  @override
  String get flatpakUpdateFailed => '更新未完成。请通过应用商店或 flatpak update 重试。';

  @override
  String get updateNoticeLater => '稍后';

  @override
  String get webUpdateReload => '重新加载';

  @override
  String csExportIncomplete(int done, int total) {
    return '已导出 $total 页中的 $done 页。其余页面在此设备上无法读取。';
  }

  @override
  String csPdfImportIncomplete(int done, int total) {
    return '已导入 PDF $total 页中的 $done 页。其余页面无法读取。';
  }

  @override
  String setExportLibraryPartial(int done, int total) {
    return '已导出 $total 个笔记本中的 $done 个。其余不在此设备上，且无法下载。';
  }

  @override
  String setTrashRestored(String title) {
    return '“$title”已恢复到资料库。';
  }

  @override
  String get setTrashActionFailed => '回收站操作失败，请重试。';

  @override
  String get webTabTitle => 'AbelNotes 已在另一个标签页中打开';

  @override
  String get webTabBody => '笔记保存在此浏览器中，同一时间只能有一个标签页进行编辑。';

  @override
  String get webTabUse => '在此处使用';

  @override
  String get webTabSaving => '另一个标签页正在保存…';

  @override
  String get webTabRefused => '另一个标签页中还有浏览器未能保存的笔记。请先返回该标签页并释放一些空间。';

  @override
  String whatsNewTitle(String version) {
    return 'AbelNotes $version 的新功能';
  }

  @override
  String get whatsNewPages => '在笔记本中点按页码即可查看所有页面。在宽屏上可以将它们固定在页面旁。';

  @override
  String whatsNewDarkPage(String name) {
    return '笔记本菜单中的“$name”：在深色页面上用浅色书写，笔记内容不会改变。';
  }

  @override
  String get whatsNewBigNotebooks => '大型笔记本占用的内存大幅减少。';

  @override
  String get whatsNewEncryptedDevice => '开启端到端加密后，笔记现在在此设备上也会加密。';

  @override
  String get whatsNewSettings => '新功能';

  @override
  String get whatsNewShow => '查看';

  @override
  String get rvIntro => '点按任意部分即可修改。';

  @override
  String get rvLeftOut => '已移除';

  @override
  String get rvAsPicture => '保留为图片';

  @override
  String get rvAsRead => '恢复识别结果';

  @override
  String get rvStaysPicture => '保留为图片';

  @override
  String get rvCircuitCode => '电路，导出为 circuitikz 代码';

  @override
  String get rvLeaveBody => '现在离开将丢失您的修改。';

  @override
  String rvToCheck(int count) {
    return '$count 处待检查';
  }
}
