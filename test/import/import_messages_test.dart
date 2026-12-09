import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/features/import/data/import_models.dart';
import 'package:abelnotes/features/import/presentation/import_messages.dart';
import 'package:abelnotes/l10n/app_localizations.dart';

void main() {
  String text(AppLocalizations l10n, ImportIssueCode code) => importIssueText(
      l10n, ImportIssue(source: 's', code: code, arg: 'a', count: 3));

  const squid = [
    ImportIssueCode.squidPageUnreadable,
    ImportIssueCode.squidPdfUnavailable,
    ImportIssueCode.squidTemplateUnavailable,
    ImportIssueCode.squidElementsSkipped,
  ];

  for (final locale in AppLocalizations.supportedLocales) {
    test('every issue code has a text in ${locale.languageCode}', () {
      final l10n = lookupAppLocalizations(locale);
      for (final code in ImportIssueCode.values) {
        expect(text(l10n, code), isNotEmpty, reason: code.name);
      }
    });

    test('each Squid issue has its own text in ${locale.languageCode}', () {
      final l10n = lookupAppLocalizations(locale);
      final others = {
        for (final c in ImportIssueCode.values)
          if (!squid.contains(c)) text(l10n, c),
      };
      final texts = [for (final c in squid) text(l10n, c)];
      expect(texts.toSet(), hasLength(squid.length));
      expect(texts.where(others.contains), isEmpty);
      expect(texts.last, contains('3'));
    });
  }

  test('the English Squid texts', () {
    final en = lookupAppLocalizations(const Locale('en'));
    expect(text(en, ImportIssueCode.squidPdfUnavailable),
        'The PDF could not be opened, its pages are kept on blank paper');
    expect(
        importIssueText(
            en,
            const ImportIssue(
                source: 's',
                code: ImportIssueCode.squidElementsSkipped,
                count: 1)),
        '1 unsupported element (text box, image) skipped');
  });

  test('the batch summary shows the number where CLDR puts 0 in "one"', () {
    for (final lang in ['fr', 'pt']) {
      final l10n = lookupAppLocalizations(Locale(lang));
      expect(l10n.libImportBatchSummary(0, 0), contains('0'), reason: lang);
      expect(l10n.libImportBatchSummary(1, 1), contains('1'), reason: lang);
    }
    final en = lookupAppLocalizations(const Locale('en'));
    expect(
        en.libImportBatchSummary(1, 2), '1 notebook imported, 2 files failed');
  });

  test('a refused batch file says why it failed', () {
    final en = lookupAppLocalizations(const Locale('en'));
    String why(String? arg) => importIssueText(
        en,
        ImportIssue(
            source: 'f', code: ImportIssueCode.fileUnreadable, arg: arg));
    expect(why(ImportErrorCode.zipUnreadable.name),
        'The zip file is damaged or not a valid archive');
    expect(why(ImportErrorCode.nothingImportable.name),
        'Nothing importable found');
    expect(why(null), 'File could not be read');
  });
}
