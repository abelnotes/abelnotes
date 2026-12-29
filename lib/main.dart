import 'dart:async';
import 'package:abelnotes/core/services/desktop_window.dart';
import 'package:abelnotes/core/config/japanese_font.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/platform/app_dirs.dart';
import 'package:abelnotes/core/platform/io.dart';
import 'package:path/path.dart' as p;
import 'package:abelnotes/ui/screens/support_nudge.dart';
import 'package:abelnotes/ui/screens/settings_screen.dart';
import 'package:abelnotes/ui/services/snackbar_route_observer.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show BrowserContextMenu, SystemUiOverlayStyle, rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/core/platform/device_class.dart';
import 'package:abelnotes/core/platform/web_bootstrap.dart';
import 'package:abelnotes/core/platform/web_tab.dart';
import 'package:abelnotes/core/providers/app_mode_provider.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart'
    show CanvasNotifier, CanvasSyncApi, canvasProvider;
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/auth_provider.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/services/app_windows.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/session_health.dart';
import 'package:abelnotes/features/review/review_prompt.dart';
import 'package:abelnotes/core/services/file_open_receiver.dart';
import 'package:abelnotes/core/services/file_service.dart';
import 'package:abelnotes/core/services/shared_file_prefs.dart';
import 'package:abelnotes/core/services/temp_copies.dart';
import 'package:abelnotes/core/services/thumbnail_service.dart';
import 'package:abelnotes/core/vault/vault_keeper.dart';
import 'package:abelnotes/features/e2e/vault_gate.dart';
import 'package:abelnotes/core/render/render_engine.dart';
import 'package:abelnotes/features/eink/eink_binding.dart';
import 'package:abelnotes/features/eink/eink_providers.dart';
import 'package:abelnotes/features/app_update/flatpak_notice.dart';
import 'package:abelnotes/features/app_update/update_gate.dart';
import 'package:abelnotes/features/app_update/web_tab_screen.dart';
import 'package:abelnotes/features/app_update/web_update_notice.dart';
import 'package:abelnotes/features/app_update/whats_new.dart';
import 'package:abelnotes/features/onboarding/onboarding_screen.dart';
import 'package:abelnotes/features/pages_tray/presentation/pages_tray_overlay.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/ui/screens/library_screen.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:abelnotes/ui/widgets/above_navigator_overlay.dart';
import 'package:abelnotes/core/sync/device_id.dart';
import 'package:abelnotes/dev/scenario/scenario_runner.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// In-app scenario to run at startup (see lib/dev/scenario); empty = off.
const String kScenario = String.fromEnvironment('ABEL_SCENARIO');

/// [args] carries the file the OS asked us to open: on desktop a `.abelnote`
/// double-click launches the app with the path on the command line, and every
/// desktop runner forwards it here.
void main(List<String> args) async {
  await runZonedGuarded<Future<void>>(() async {
    AbelBinding.install();
    WidgetsFlutterBinding.ensureInitialized();
    AppWindows.start();
    await SharedFilePrefs.install();
    if (kIsWeb) await holdWebLibrary(_showElsewhere);
    // Before the crash log: on the web its file lives in the IndexedDB-backed
    // store, which has to be loaded first or the log is overwritten.
    if (kIsWeb) await initWebStorage();
    await CanvasNotifier.forgetWebPullBaselinesOnce();
    // Right-click opens the app's own menus; the browser's would cover them.
    if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
    await CrashLogger.init();
    await DeviceId.load();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(CrashLogger.detailedLogPref) ?? false) {
        CrashLogger.verboseEnabled = true;
      }
    } catch (_) {}
    if (kIsWeb) CrashLogger.append('[Web] ${webDeviceDiagnostics()}');
    if (webDiagnostics) {
      CrashLogger.verboseEnabled = true;
      installWebPointerProbe((m) => CrashLogger.append('[StrokeDbg] $m'));
      startWebDiagUpload(CrashLogger.readNow);
      GestureBinding.instance.pointerRouter.addGlobalRoute((e) {
        if (e is PointerDownEvent ||
            e is PointerUpEvent ||
            e is PointerCancelEvent) {
          final kind = e is PointerDownEvent
              ? 'down'
              : e is PointerUpEvent
                  ? 'up'
                  : 'cancel';
          CrashLogger.append('[StrokeDbg] FLUTTER $kind '
              'p=${e.pointer} kind=${e.kind.name} pos=${e.position}');
        }
      });
    }

    // MPL-2.0 attribution for the Rust onenote_parser crate bundled via the
    // OneNote import bridge; surfaces in the About → open-source licenses page.
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle
          .loadString('assets/licenses/onenote_parser_LICENSE.txt');
      yield LicenseEntryWithLineBreaks(const ['onenote_parser'], text);
    });
    // Attribution for the recognisers: circuit symbols, detector, formula, handwriting, router, page layout, photo ink.
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(const ['CircuiTikZ'],
          await rootBundle.loadString('assets/licenses/circuitikz_NOTICE.txt'));
      yield LicenseEntryWithLineBreaks(const ['Circuit detector model'],
          await rootBundle.loadString('assets/licenses/circuit_detector_NOTICE.txt'));
      yield LicenseEntryWithLineBreaks(const ['Formula recognition model'],
          await rootBundle.loadString('assets/licenses/math_ink_NOTICE.txt'));
      yield LicenseEntryWithLineBreaks(const ['Handwriting search model'],
          await rootBundle.loadString('assets/licenses/handwriting_text_NOTICE.txt'));
      yield LicenseEntryWithLineBreaks(const ['Handwriting search word list'],
          await rootBundle.loadString('assets/licenses/handwriting_lexicon_NOTICE.txt'));
      yield LicenseEntryWithLineBreaks(const ['Region router model'],
          await rootBundle.loadString('assets/licenses/region_router_NOTICE.txt'));
      yield LicenseEntryWithLineBreaks(const ['Page layout model'],
          await rootBundle.loadString('assets/licenses/page_groups_NOTICE.txt'));
      yield LicenseEntryWithLineBreaks(const ['Photo to ink model'],
          await rootBundle.loadString('assets/licenses/photo_ink_NOTICE.txt'));
    });
    LicenseRegistry.addLicense(() async* {
      final text =
          await rootBundle.loadString('assets/fonts/InstrumentSans-OFL.txt');
      yield LicenseEntryWithLineBreaks(const ['Instrument Sans'], text);
    });
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString('assets/fonts/Roboto-LICENSE.txt');
      yield LicenseEntryWithLineBreaks(const ['Roboto'], text);
    });
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString('assets/fonts/NotoSansJP-OFL.txt');
      yield LicenseEntryWithLineBreaks(const ['Noto Sans JP'], text);
    });

    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    unawaited(ReviewPrompter.app?.recordLaunch());
    unawaited(TempCopies.sweep());
    final docs = await getApplicationDocumentsDirectory();
    final support = await getApplicationSupportDirectory();
    final ownDirs = [
      for (final s in const ['', '.old', '.discarded'])
        p.join(support.path, 'pages_tray$s'),
      p.join(support.path, 'donations'),
    ];
    // Before anything reads a note: without its key a sealed store must not
    // look like a broken one.
    await openVault(p.join(docs.path, AppConfig.appDirName), ownDirs);

    final fileService = FileService();
    await fileService.init();
    VaultKeeper.instance.attach([...fileService.vaultRoots, ...ownDirs],
        kIsWeb ? null : fileService.database, fileService.guardPath);

    final thumbnailService = ThumbnailService();
    await thumbnailService.init();

    // Page residency: only the pages near the one shown stay in memory.
    // ABEL_PAGE_RESIDENCY=false builds the old all-in-memory behaviour, for
    // comparison runs.
    CanvasNotifier.pageResidency =
        const bool.fromEnvironment('ABEL_PAGE_RESIDENCY', defaultValue: true);

    final container = ProviderContainer(
      overrides: [
        fileServiceProvider.overrideWithValue(fileService),
        thumbnailServiceProvider.overrideWithValue(thumbnailService),
        fileOpenReceiverProvider.overrideWith((ref) {
          final receiver = FileOpenReceiver(initialArgs: args);
          receiver.start();
          return receiver;
        }),
      ],
    );
    if (kIsWeb) {
      onWebLibraryAsked(
        save: () => container
            .read(canvasProvider.notifier)
            .flushPendingWork(abandonPull: true),
        close: () async {
          container.dispose();
          await fileService.dispose();
        },
      );
    }
    DesktopWindow.listenForKeys();
    runApp(UncontrolledProviderScope(
      container: container,
      child: const AbelNotesApp(),
    ));
    // Const check: with the define empty, release builds drop the runner.
    if (kScenario.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(runScenario(kScenario, container));
      });
    }
  }, (error, stack) {
    SessionHealth.markTrouble();
    CrashLogger.append('ZoneError: $error\n$stack');
  });
}

void _showElsewhere(WebTabState state) => runApp(ProviderScope(
    child: WebTabApp(state: state, onUse: takeWebLibrary)));

/// Root app — selects palette/variant based on user setting and wraps the
/// tree in [HwThemeScope] so the new UI can read tokens via `HwThemeScope.of`.
class AbelNotesApp extends ConsumerWidget {
  const AbelNotesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appSettingsProvider.select((s) => s.themeMode));
    final themeChoice =
        ref.watch(appSettingsProvider.select((s) => s.themeChoice));
    final localeOverride =
        ref.watch(appSettingsProvider.select((s) => s.localeOverride));
    // Before any page paints, thumbnails included (see the canvas screen
    // for the repaint of an open notebook).
    CanvasRenderEngine.speedWidth =
        ref.watch(appSettingsProvider.select((s) => s.speedWidth));
    final variant = resolveThemeVariant(
        themeMode, themeChoice, MediaQuery.platformBrightnessOf(context));
    final sponsorOpened = ref.watch(
            appSettingsProvider.select((s) => s.supportNudgeDismissedAt)) ==
        -1;
    final eink = ref.watch(einkActiveProvider);
    AbelBinding.einkAnimationsOff = eink;
    CanvasRenderEngine.einkContrast = eink;
    final palette = eink ? HwPalette.einkMono : hwPaletteFor(variant);
    return MaterialApp(
      title: 'AbelNotes',
      navigatorKey: syncNavigatorKey,
      scaffoldMessengerKey: appMessengerKey,
      navigatorObservers: [
        TrayRouteObserver(),
        SnackBarRouteObserver(appMessengerKey),
      ],
      debugShowCheckedModeBanner: false,
      // Locale di sistema (o override da Impostazioni > Lingua);
      // fallback inglese se non supportata.
      locale: localeOverride,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('it'),
        Locale('es'),
        Locale('de'),
        Locale('fr'),
        Locale('pt'),
        Locale('ja'),
        Locale('zh'),
        Locale('ru'),
      ],
      theme: buildHwThemeData(variant, eink: eink),
      scrollBehavior: eink ? const HwEinkScrollBehavior() : null,
      home: HwThemeScope(
        palette: palette,
        variant: variant,
        child: WebUpdateNotice(
          child: FlatpakUpdateNotice(
            child: UpdateGate(
              child: WhatsNewNotice(
                onSupport: kSponsorLink && !sponsorOpened
                    ? (context) => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreenV2(
                                initialSection: 'support')))
                    : null,
                child: const _AuthGate(),
              ),
            ),
          ),
        ),
      ),
      builder: (context, child) {
        final japanese = Localizations.localeOf(context).languageCode == 'ja';
        CanvasRenderEngine.japaneseTypography = japanese;
        if (japanese) unawaited(ensureJapaneseFont());
        // Re-inject the scope inside Navigator routes so dialogs & pushed
        // pages can also read the palette.
        Widget content = HwThemeScope(
          palette: palette,
          variant: variant,
          child: AboveNavigatorOverlay(
            child: ReauthBannerHost(
                child:
                    PagesTrayOverlay(child: child ?? const SizedBox.shrink())),
          ),
        );
        // E-ink: our own springs and fades jump straight to their end.
        if (eink) {
          content = MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: content,
          );
        }
        return Theme(
          data: japanese
              ? buildHwThemeData(variant, japanese: true, eink: eink)
              : Theme.of(context),
          // System bars in the theme's paper: Flutter's default is a grey veil
          // over the status bar and a black navigation bar.
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: systemBarsFor(palette),
            child: content,
          ),
        );
      },
    );
  }
}

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final creds = ref.watch(credentialsProvider);
    final localMode = ref.watch(localModeProvider);
    final backend =
        ref.watch(appSettingsProvider.select((s) => s.syncBackend));
    // Enter the library when a remote is set up — the user's own server or
    // their Drive — or when they picked local-only. Otherwise onboarding.
    // Drive counts here on its own: it has no credentialsProvider entry,
    // and without this a user who just signed in would be sent back to the
    // welcome screen on the next launch.
    if (creds != null || localMode || backend == SyncBackend.drive) {
      return const LibraryScreenV2();
    }
    return const OnboardingScreen();
  }
}
