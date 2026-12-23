import 'dart:io';

import 'package:abelnotes/core/services/temp_copies.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('temp_copies'));
  tearDown(() => temp.deleteSync(recursive: true));

  File at(String name, [Directory? dir]) =>
      File(p.join((dir ?? temp).path, name))
        ..createSync(recursive: true)
        ..writeAsStringSync('x');

  test('a picked copy goes, a file outside the temporary folder never', () async {
    final copy = at('file_picker/1/photo.png');
    final other = Directory.systemTemp.createTempSync('original');
    addTearDown(() => other.deleteSync(recursive: true));
    final original = at('photo.png', other);
    await TempCopies.dropIn(temp.path, [copy.path, original.path, null]);
    expect(copy.existsSync(), isFalse);
    expect(original.existsSync(), isTrue);
  });

  test('the sweep leaves new files and the PDF fonts', () async {
    final share = at('share.pdf');
    final font = at('pdfrx.fonts/a.ttf');
    // An old date carried over from the original says nothing.
    share.setLastModifiedSync(DateTime(2020));
    await TempCopies.sweepIn(temp.path);
    expect(share.existsSync(), isTrue);
    await TempCopies.sweepIn(temp.path, age: const Duration(seconds: -5));
    expect(share.existsSync(), isFalse);
    expect(font.existsSync(), isTrue);
  });
}
