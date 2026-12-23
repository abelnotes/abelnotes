import 'dart:async';

import 'package:abelnotes/features/app_update/update_gate.dart';
import 'package:abelnotes/features/app_update/update_source.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_update/in_app_update.dart';

class _Source implements UpdateSource {
  _Source(this.answer);
  Future<bool> Function() answer;
  int updates = 0;

  @override
  Future<bool> criticalUpdateReady() => answer();

  @override
  Future<void> update() async {
    updates++;
    throw Exception('cancelled');
  }
}

AppUpdateInfo _info({
  UpdateAvailability availability = UpdateAvailability.updateAvailable,
  bool allowed = true,
  int priority = 5,
}) =>
    AppUpdateInfo(
      updateAvailability: availability,
      immediateUpdateAllowed: allowed,
      immediateAllowedPreconditions: null,
      flexibleUpdateAllowed: true,
      flexibleAllowedPreconditions: null,
      availableVersionCode: 99,
      installStatus: InstallStatus.unknown,
      packageName: 'x',
      clientVersionStalenessDays: null,
      updatePriority: priority,
    );

void main() {
  var taps = 0;
  final navigator = GlobalKey<NavigatorState>();
  Widget app(UpdateSource? source) {
    final palette = hwPaletteFor(HwThemeVariant.values.first);
    return MaterialApp(
      navigatorKey: navigator,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (_, child) => HwThemeScope(
          palette: palette,
          variant: HwThemeVariant.values.first,
          child: child!),
      home: UpdateGate(
        source: source,
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: TextButton(
                onPressed: () => taps++, child: const Text('library')),
          ),
        ),
      ),
    );
  }

  const title = 'Update to continue';
  setUp(() => taps = 0);

  testWidgets('a critical update covers the library and blocks it',
      (tester) async {
    final source = _Source(() async => true);
    await tester.pumpWidget(app(source));
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
    await tester.tap(find.text('library'), warnIfMissed: false);
    expect(taps, 0);
    // Cancelled in the store: still blocked, and the button works again.
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();
    expect(source.updates, 2);
    expect(find.text(title), findsOneWidget);
  });

  testWidgets('opens with no source, a normal update, an error or no answer',
      (tester) async {
    for (final source in <UpdateSource?>[
      null,
      _Source(() async => false),
      _Source(() async => throw Exception('offline')),
      _Source(() => Completer<bool>().future),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(source));
      await tester.pump(const Duration(seconds: 11));
      expect(find.text(title), findsNothing);
      await tester.tap(find.text('library'));
    }
    expect(taps, 4);
  });

  testWidgets('an open notebook stays usable until the user goes back',
      (tester) async {
    final answer = Completer<bool>();
    await tester.pumpWidget(app(_Source(() => answer.future)));
    unawaited(navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('page')))));
    await tester.pumpAndSettle();
    answer.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('page'), findsOneWidget);
    expect(find.text(title), findsNothing);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
  });

  testWidgets('a resume asks again and lifts the notice', (tester) async {
    final source = _Source(() async => true);
    await tester.pumpWidget(app(source));
    await tester.pumpAndSettle();
    source.answer = () async => throw Exception('offline');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(title), findsNothing);
  });

  test('only priority 5 is critical', () {
    expect(PlayUpdateSource.isCritical(_info()), isTrue);
    expect(PlayUpdateSource.isCritical(_info(priority: 4)), isFalse);
    expect(PlayUpdateSource.isCritical(_info(allowed: false)), isFalse);
    expect(
        PlayUpdateSource.isCritical(
            _info(availability: UpdateAvailability.updateNotAvailable)),
        isFalse);
  });
}
