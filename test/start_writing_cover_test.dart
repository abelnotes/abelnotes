// The welcome screen gives way to the library only once the editor covers
// it: right after a push the route's animation reads "completed", which
// let the library flash under the sliding editor.

import 'package:abelnotes/features/onboarding/start_writing.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('waits for the push transition to finish', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(
          pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      })),
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox.expand();
      }),
    ));
    final route = MaterialPageRoute<void>(builder: (_) => const Scaffold());
    Navigator.of(ctx).push(route);
    var covered = false;
    whenCovered(route, () => covered = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(covered, isFalse, reason: 'still sliding in');
    await tester.pumpAndSettle();
    expect(covered, isTrue);
  });
}
