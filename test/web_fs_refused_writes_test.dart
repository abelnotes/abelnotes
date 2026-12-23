@TestOn('browser')
library;

// A browser that refuses writes (full disk): what was refused is kept, in
// order, until it goes through, and never leaves memory before that.

import 'dart:typed_data';

import 'package:abelnotes/core/platform/io_web.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('refused writes stay readable and are stored later', () async {
    await WebFs.init();
    final fs = WebFs.instance;
    final budget = WebFs.coldBudget;
    addTearDown(() {
      WebFs.coldBudget = budget;
      WebFs.debugFailWrites = false;
    });
    Uint8List fill(int v) => Uint8List(1000)..fillRange(0, 1000, v);
    const page = '/nb/pages/p1.json';

    await File(page).writeAsBytes(fill(1), flush: true);
    await fs.debugRetryNow();
    expect(fs.persistError.value, isNull);

    WebFs.debugFailWrites = true;
    // Room for one page only: a refused one must not be the one dropped.
    WebFs.coldBudget = 1000;
    await File('$page.tmp').writeAsBytes(fill(2));
    await File('$page.tmp').rename(page);
    await fs.debugRetryNow();
    expect(fs.persistError.value, isNotNull);
    for (var i = 0; i < 4; i++) {
      await File('/nb/pages/x$i.json').writeAsBytes(fill(10 + i));
    }
    await fs.debugRetryNow();
    expect((await File(page).readAsBytes()).first, 2);
    expect((await File('/nb/pages/x0.json').readAsBytes()).first, 10);
    expect(fs.settledFor(Duration.zero), isFalse, reason: 'a reload loses it');

    WebFs.debugFailWrites = false;
    await fs.debugRetryNow();
    expect(fs.persistError.value, isNull);
    expect(fs.settledFor(Duration.zero), isTrue);
    // Out of memory by now: these come from the browser's store.
    for (var i = 0; i < 4; i++) {
      expect((await File('/nb/pages/x$i.json').readAsBytes()).first, 10 + i);
    }
    expect((await File(page).readAsBytes()).first, 2);
  });
}
