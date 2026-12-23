import 'package:abelnotes/features/app_update/flatpak_notice.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = FlatpakUpdateNotice.channel;
  late List<String> calls;

  Future<void> open(WidgetTester tester) async {
    calls = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      calls.add(call.method);
      return null;
    });
    final variant = HwThemeVariant.values.first;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (_, child) => HwThemeScope(
          palette: hwPaletteFor(variant), variant: variant, child: child!),
      home: const FlatpakUpdateNotice(
          enabled: true, child: Scaffold(body: TextField())),
    ));
  }

  Future<void> send(WidgetTester tester, String state) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('state', state)),
        (_) {});
    // "running" writes its line for ever: no pumpAndSettle.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  const ready = 'A new version of AbelNotes is ready.';

  testWidgets('update runs from the card and asks for a restart',
      (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'kept');
    expect(calls, ['watch']);
    expect(find.text(ready), findsNothing);
    await send(tester, 'available');
    expect(find.text(ready), findsOneWidget);
    expect(find.text('kept'), findsOneWidget);
    await tester.tap(find.text('Update'));
    expect(calls, ['watch', 'install']);
    await send(tester, 'running');
    expect(find.text('Update'), findsNothing);
    await send(tester, 'installed');
    expect(find.textContaining('Restart AbelNotes'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Restart AbelNotes'), findsNothing);
  });

  testWidgets('Later hides it even when the portal repeats itself',
      (tester) async {
    await open(tester);
    await send(tester, 'available');
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    await send(tester, 'available');
    expect(find.text(ready), findsNothing);
  });

  testWidgets('a failure says where to update instead', (tester) async {
    await open(tester);
    await send(tester, 'available');
    await send(tester, 'failed');
    expect(find.textContaining('flatpak update'), findsOneWidget);
  });
}
