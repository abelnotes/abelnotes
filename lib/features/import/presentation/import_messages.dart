import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

String _errorMessage(AppLocalizations l10n, ImportErrorCode code) =>
    switch (code) {
      ImportErrorCode.noMarkdownFiles => l10n.qiErrNoMarkdown,
      ImportErrorCode.noNotionContent => l10n.qiErrNoNotionContent,
      ImportErrorCode.nothingImportable => l10n.qiErrNothingImportable,
      ImportErrorCode.zipUnreadable => l10n.qiErrZipUnreadable,
      ImportErrorCode.noOneNotePages => l10n.qiErrNoOneNotePages,
    };

String _unreadableText(AppLocalizations l10n, String arg) {
  final code = ImportErrorCode.values.asNameMap()[arg];
  return code == null ? l10n.qiIssueFileUnreadable : _errorMessage(l10n, code);
}

/// Localized sentence for one report line. Importers only emit codes.
///
/// A `fileUnreadable` line whose arg is an [ImportErrorCode] name (a file a
/// batch refused) says why that file failed.
String importIssueText(AppLocalizations l10n, ImportIssue i) {
  final arg = i.arg ?? '';
  final count = i.count ?? 0;
  return switch (i.code) {
    ImportIssueCode.remoteImageSkipped => l10n.qiIssueRemoteImage(arg),
    ImportIssueCode.imageNotFound => l10n.qiIssueImageNotFound(arg),
    ImportIssueCode.imageUnreadable => l10n.qiIssueImageUnreadable(arg),
    ImportIssueCode.attachmentUnsupported =>
      l10n.qiIssueAttachmentUnsupported(arg),
    ImportIssueCode.attachmentTooLarge => l10n.qiIssueAttachmentTooLarge(arg),
    ImportIssueCode.embedUnsupported => l10n.qiIssueEmbedUnsupported(arg),
    ImportIssueCode.noteEmbedNotFound => l10n.qiIssueNoteEmbedNotFound(arg),
    ImportIssueCode.noteEmbedTooDeep => l10n.qiIssueNoteEmbedSkipped(arg),
    ImportIssueCode.fileUnreadable => _unreadableText(l10n, arg),
    ImportIssueCode.fileTooLarge => l10n.qiIssueFileTooLarge(count),
    ImportIssueCode.encodingFallback => l10n.qiIssueEncodingFallback,
    ImportIssueCode.csvUnreadable => l10n.qiIssueCsvUnreadable,
    ImportIssueCode.zipEntryTooLarge => l10n.qiIssueZipEntryTooLarge(count),
    ImportIssueCode.zipTotalTooLarge => l10n.qiIssueZipTotalTooLarge(count),
    ImportIssueCode.hiddenFoldersSkipped => l10n.qiIssueHiddenFolders(count),
    ImportIssueCode.tooManyChapters => l10n.qiIssueTooManyChapters(count),
    ImportIssueCode.pagesTruncated => l10n.qiIssuePagesTruncated(count),
    ImportIssueCode.oneNoteElementsSkipped => l10n.qiIssueOneNoteSkipped(count),
    ImportIssueCode.squidPageUnreadable => l10n.qiIssueSquidPageUnreadable,
    ImportIssueCode.squidPdfUnavailable => l10n.qiIssueSquidPdfUnavailable,
    ImportIssueCode.squidTemplateUnavailable =>
      l10n.qiIssueSquidTemplateUnavailable,
    ImportIssueCode.squidElementsSkipped => l10n.qiIssueSquidSkipped(count),
  };
}

/// Localized text for an error that aborted a foreign-format import.
String importErrorText(AppLocalizations l10n, Object error) {
  if (error is ImportException) {
    final msg = _errorMessage(l10n, error.code);
    return l10n.libErrorImport(msg);
  }
  return l10n.libErrorImport(l10n.qiErrUnexpected);
}
