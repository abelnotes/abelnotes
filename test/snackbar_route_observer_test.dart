// Snackbars paint above modal routes: opening a sheet or dialog clears them
// instead of leaving them on top (the "Recognized as a formula" bar covered
// the More sheet).

import 'package:abelnotes/ui/services/snackbar_route_observer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<BuildContext> pump(WidgetTester tester) async {
    final key = GlobalKey<ScaffoldMessengerState>();
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      scaffoldMessengerKey: key,
      navigatorObservers: [SnackBarRouteObserver(key)],
      home: Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox.expand();
      })),
    ));
    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
        content: Text('snack'), duration: Duration(minutes: 1)));
    await tester.pumpAndSettle();
    expect(find.text('snack'), findsOneWidget);
    return ctx;
  }

  testWidgets('a bottom sheet clears the snackbar', (tester) async {
    final ctx = await pump(tester);
    showModalBottomSheet<void>(
        context: ctx, builder: (_) => const SizedBox(height: 300));
    await tester.pumpAndSettle();
    expect(find.text('snack'), findsNothing);
  });

  testWidgets('a dialog clears it too, a page does not', (tester) async {
    final ctx = await pump(tester);
    Navigator.of(ctx).push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: SizedBox())));
    await tester.pumpAndSettle();
    expect(find.text('snack'), findsOneWidget);
    showDialog<void>(context: ctx, builder: (_) => const Text('dialog'));
    await tester.pumpAndSettle();
    expect(find.text('snack'), findsNothing);
  });
}
