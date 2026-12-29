import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:abelnotes/core/services/shared_file_prefs_io.dart';

void main() {
  late Directory dir;
  late File file;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('prefs');
    file = File(p.join(dir.path, 'shared_preferences.json'));
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('what one window stores survives the next write of the other', () async {
    file.writeAsStringSync(jsonEncode({'flutter.old': 1}));
    final a = SharedFilePrefs(file), b = SharedFilePrefs(file);
    await a.getAll();
    await b.getAll();
    await a.setValue('String', 'flutter.from_a', 'x');
    await b.setValue('Int', 'flutter.from_b', 2);
    await a.remove('flutter.old');
    expect(await b.getAll(), {'flutter.from_a': 'x', 'flutter.from_b': 2});
  });

  test('no write is lost when windows write at the same moment', () async {
    final path = file.path;
    await Future.wait([
      for (var w = 0; w < 4; w++)
        Isolate.run(() async {
          final prefs = SharedFilePrefs(File(path));
          for (var i = 0; i < 100; i++) {
            await prefs.setValue('Int', 'flutter.$w-$i', i);
          }
        }),
    ]);
    expect((await SharedFilePrefs(file).getAll()).length, 400);
    expect(dir.listSync().length, 1, reason: 'no lock or temporary file left');
  });

  test('a lock left by a crash does not block for good', () async {
    File('${file.path}.lock').createSync();
    expect(await SharedFilePrefs(file).setValue('Bool', 'flutter.k', true), true);
    expect(await SharedFilePrefs(file).getAll(), {'flutter.k': true});
  });

  test('clearing keeps what is not the app\'s', () async {
    file.writeAsStringSync(jsonEncode({'flutter.k': 1, 'other': 2}));
    await SharedFilePrefs(file).clear();
    expect(jsonDecode(file.readAsStringSync()), {'other': 2});
  });
}
