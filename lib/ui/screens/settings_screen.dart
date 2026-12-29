import 'dart:math' as math;
import 'dart:async';

import 'package:abelnotes/core/services/desktop_window.dart';
import 'package:abelnotes/features/app_update/whats_new.dart';
import 'package:abelnotes/features/e2e/e2e_ui.dart';
import 'package:abelnotes/core/services/pen_key_channel.dart';
import 'package:abelnotes/core/services/honor_swipe_settings.dart';
import 'package:abelnotes/core/platform/io.dart';
import 'package:abelnotes/core/platform/zip_file_sink.dart';
import 'package:abelnotes/ui/services/library_export.dart';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:abelnotes/ui/primitives/hw_segmented.dart';
import 'package:flutter/services.dart';
import 'package:abelnotes/config/app_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:abelnotes/ui/screens/support_nudge.dart';
import 'package:abelnotes/core/providers/app_mode_provider.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/auth_provider.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/core/services/crash_logger.dart';
import 'package:abelnotes/core/services/webdav_service.dart';
import 'package:abelnotes/features/auth/login_screen.dart';
import 'package:abelnotes/core/providers/offline_providers.dart';
import 'package:abelnotes/core/providers/canvas_provider.dart';
import 'package:abelnotes/core/services/remote_baselines.dart';
import 'package:abelnotes/core/services/sync_baselines.dart';
import 'package:abelnotes/core/services/server_reach.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/features/sync/drive_connect.dart';
import 'package:abelnotes/features/modules/module_manifest.dart';
import 'package:abelnotes/features/modules/module_registry.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/core/config/japanese_font.dart';
import 'package:abelnotes/ui/screens/trash_screen.dart';
import 'package:abelnotes/ui/theme/hw_icons.dart';
import 'package:abelnotes/ui/services/file_export.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/primitives/honor_swipe_warning.dart';
import 'package:abelnotes/ui/primitives/scrollable_sheet.dart';
import 'package:path/path.dart' as p;
import 'package:abelnotes/core/platform/app_dirs.dart';
import 'package:share_plus/share_plus.dart';
import 'package:abelnotes/ui/services/browser_download_stub.dart'
    if (dart.library.js_interop) 'package:abelnotes/ui/services/browser_download_web.dart'
    as browser;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:abelnotes/ui/primitives/hw_progress.dart';
import 'package:in_app_review/in_app_review.dart';

/// Redesigned settings screen — left rail of sections + content panel.
class SettingsScreenV2 extends ConsumerStatefulWidget {
  const SettingsScreenV2({super.key, this.initialSection});

  /// Section to open on (e.g. 'sync'); null shows the general one.
  final String? initialSection;

  @override
  ConsumerState<SettingsScreenV2> createState() => _SettingsScreenV2State();
}

/// Below this width there's no room for a permanent 240px rail beside
/// readable content, so we switch to a menu-then-detail phone layout.
const double _kPhoneBreakpoint = 700;

class _SettingsScreenV2State extends ConsumerState<SettingsScreenV2> {
  late String _section = widget.initialSection ?? 'general';
  late bool _phoneMenuOpen = widget.initialSection == null;

  Widget _buildSection() => switch (_section) {
        'general' => _GeneralSection(),
        'input' => _InputSection(),
        'modules' => const _ModulesSection(),
        'sync' => _SyncSection(),
        'shortcuts' => _ShortcutsSection(),
        'storage' => _StorageSection(),
        'advanced' => const _AdvancedSection(),
        'support' when kSponsorLink => const _SupportSection(),
        'about' => _AboutSection(),
        _ => _GeneralSection(),
      };

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final hasModules = ref.watch(moduleCatalogProvider).isNotEmpty;
    // Advanced holds sync recovery tools only: nothing to show locally.
    final hasAdvanced = ref.watch(remoteStoreProvider) != null;
    if (!hasAdvanced && _section == 'advanced') _section = 'general';
    return Scaffold(
      backgroundColor: p.paper1,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < _kPhoneBreakpoint) {
              // The system Back of a section opened from the menu returns
              // there, like the arrow on screen.
              final toMenu = !_phoneMenuOpen && widget.initialSection == null;
              return PopScope(
                canPop: !toMenu,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) setState(() => _phoneMenuOpen = true);
                },
                child: _phoneMenuOpen
                  ? _PhoneMenu(
                      hasModules: hasModules,
                      hasAdvanced: hasAdvanced,
                      onSelect: (s) => setState(() {
                        _section = s;
                        _phoneMenuOpen = false;
                      }),
                      onClose: () => Navigator.of(context).pop(),
                    )
                  : _PhoneSectionView(
                      onBack: () => setState(() => _phoneMenuOpen = true),
                      child: _buildSection(),
                    ),
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Rail(
                  section: _section,
                  hasModules: hasModules,
                  hasAdvanced: hasAdvanced,
                  onSelect: (s) => setState(() => _section = s),
                  onClose: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(48, 40, 48, 80),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: _buildSection(),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Section list + label + icon, shared between the desktop rail and the
/// phone menu so both stay in sync.
List<(String, String, String)> _sectionItems(AppLocalizations l10n,
        {required bool hasModules, required bool hasAdvanced}) =>
    [
      ('general', l10n.setSectionGeneral, 'settings'),
      ('input', l10n.setSectionInput, 'pen'),
      if (hasModules) ('modules', l10n.setSectionModules, 'symbol'),
      ('sync', l10n.setSectionSync, 'cloud'),
      ('storage', l10n.setSectionStorage, 'pages'),
      ('shortcuts', l10n.setSectionShortcuts, 'keyboard'),
      if (hasAdvanced) ('advanced', l10n.setSectionAdvanced, 'arrow'),
      if (kSponsorLink) ('support', l10n.supportTitle, 'heart'),
      ('about', l10n.setSectionAbout, 'help'),
    ];

class _PhoneMenu extends StatelessWidget {
  final bool hasModules;
  final bool hasAdvanced;
  final ValueChanged<String> onSelect;
  final VoidCallback onClose;
  const _PhoneMenu({
    required this.hasModules,
    required this.hasAdvanced,
    required this.onSelect,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        _PhoneBackBar(
          onBack: onClose,
          title: Text(l10n.setSettingsTitle,
              style: HwType.title.copyWith(color: p.ink0, fontSize: 18)),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              for (final item in _sectionItems(l10n,
                  hasModules: hasModules, hasAdvanced: hasAdvanced))
                _PhoneMenuItem(
                  label: item.$2,
                  icon: item.$3,
                  onTap: () => onSelect(item.$1),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Back arrow row shared by the phone list and its sections, so the arrow
/// is identical on both.
class _PhoneBackBar extends StatelessWidget {
  final VoidCallback onBack;
  final Widget? title;
  const _PhoneBackBar({required this.onBack, this.title});
  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      child: Row(
        children: [
          IconButton(
            icon: HwIcon('chevron-left', size: 20, color: p.accent),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: onBack,
          ),
          if (title != null) title!,
        ],
      ),
    );
  }
}

class _PhoneMenuItem extends StatelessWidget {
  final String label, icon;
  final VoidCallback onTap;
  const _PhoneMenuItem({
    required this.label,
    required this.icon,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(HwTheme.rMd),
        ),
        child: Row(
          children: [
            HwIcon(icon, size: 18, color: p.ink2),
            const SizedBox(width: 14),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                    fontSize: 15,
                    color: p.ink0,
                    fontWeight: FontWeight.w500,
                  )),
            ),
            HwIcon('chevron-right', size: 14, color: p.ink3),
          ],
        ),
      ),
    );
  }
}

class _PhoneSectionView extends StatelessWidget {
  final VoidCallback onBack;
  final Widget child;
  const _PhoneSectionView({required this.onBack, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _PhoneBackBar(onBack: onBack),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Rail extends StatelessWidget {
  final String section;
  final bool hasModules;
  final bool hasAdvanced;
  final ValueChanged<String> onSelect;
  final VoidCallback onClose;
  const _Rail({
    required this.section,
    required this.hasModules,
    required this.hasAdvanced,
    required this.onSelect,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final items =
        _sectionItems(l10n, hasModules: hasModules, hasAdvanced: hasAdvanced);
    return Container(
      width: 248,
      decoration: BoxDecoration(
        // Same heavier material as the library sidebar.
        color: Color.alphaBlend(p.ink0.withValues(alpha: 0.035), p.paper1),
        border: Border(right: BorderSide(color: p.paper3)),
      ),
      // Scrolls: a phone in landscape is too short for every section.
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: HwButton(
                leading: const HwIcon('chevron-left', size: 18),
                label: l10n.setBackToLibrary,
                onPressed: onClose,
                color: p.accent,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                l10n.setSettingsTitle,
                style: HwType.title.copyWith(color: p.ink0, fontSize: 17),
              ),
            ),
            for (final item in items)
              _RailItem(
                id: item.$1,
                label: item.$2,
                icon: item.$3,
                selected: section == item.$1,
                onTap: () => onSelect(item.$1),
              ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final String id, label, icon;
  final bool selected;
  final VoidCallback onTap;
  const _RailItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? p.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(HwTheme.rSm + 1),
          ),
          child: Row(
            children: [
              HwIcon(icon, size: 17, color: selected ? p.accent : p.ink2),
              const SizedBox(width: 10),
              Text(label,
                  style: TextStyle(
                    fontSize: 14,
                    color: selected ? p.accentDeep : p.ink0,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);
  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Text(title, style: HwType.largeTitle.copyWith(color: p.ink0)),
    );
  }
}

class _Row extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget control;

  /// Small chip right after the title.
  final Widget? badge;
  const _Row(
      {required this.title, this.sub, required this.control, this.badge});
  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final titleText = Text(title,
        style: TextStyle(
            fontSize: 14, color: p.ink0, fontWeight: FontWeight.w500));
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (badge == null)
          titleText
        else
          Row(children: [
            Flexible(child: titleText),
            const SizedBox(width: 8),
            badge!,
          ]),
        if (sub != null) ...[
          const SizedBox(height: 2),
          Text(sub!,
              style: TextStyle(fontSize: 12, color: p.ink2, height: 1.5)),
        ],
      ],
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.paper2)),
      ),
      // A label and a labelled button side by side don't fit a phone (worse
      // at a large font scale), so below this width the control drops onto
      // its own line instead of being pushed off the screen.
      // A switch is narrow, so it stays beside the title on any width.
      child: LayoutBuilder(builder: (ctx, c) {
        final isSwitch = control is HwSwitch || control is _DetailedLogSwitch;
        if (c.maxWidth < 380 && !isSwitch) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label,
              const SizedBox(height: 10),
              Align(alignment: Alignment.centerLeft, child: control),
            ],
          );
        }
        // The control stays rigid: as a loose flexible child it would be
        // allotted half the row and leave the unused half as a hole,
        // un-pinning it from the right edge.
        return Row(
          children: [
            Expanded(child: label),
            const SizedBox(width: 12),
            control,
          ],
        );
      }),
    );
  }
}

class _GeneralSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(appSettingsProvider);
    final variant = HwThemeScope.variantOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.setSectionGeneral),
        Padding(
          padding: const EdgeInsets.only(bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.setThemeLabel,
                  style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 0.6,
                      color: p.ink2,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final t in [
                    ('light', l10n.setThemeLight, 'sun', HwThemeVariant.light),
                    (
                      'paper',
                      l10n.setThemePaper,
                      'pages',
                      HwThemeVariant.paper
                    ),
                    ('dark', l10n.setThemeDark, 'moon', HwThemeVariant.dark),
                  ]) ...[
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          ref.read(appSettingsProvider.notifier).setThemeChoice(
                                switch (t.$4) {
                                  HwThemeVariant.dark => ThemeChoice.dark,
                                  HwThemeVariant.paper => ThemeChoice.paper,
                                  HwThemeVariant.light => ThemeChoice.light,
                                },
                              );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 20),
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            color: variant == t.$4 ? p.accentSoft : p.paper0,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: variant == t.$4 ? p.accent : p.paper3,
                              width: variant == t.$4 ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              HwIcon(t.$3, size: 20, color: p.ink0),
                              const SizedBox(height: 8),
                              Text(t.$2,
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: p.ink0,
                                      fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        _Row(
            title: l10n.setEink,
            sub: l10n.setEinkSub,
            control: HwSegmented<EinkSetting>(
              segments: [
                HwSegment(EinkSetting.auto, l10n.setEinkAuto),
                HwSegment(EinkSetting.on, l10n.setEinkOn),
                HwSegment(EinkSetting.off, l10n.setEinkOff),
              ],
              selected: settings.einkSetting,
              onChanged: (v) =>
                  ref.read(appSettingsProvider.notifier).setEinkSetting(v),
            )),
        _Row(
            title: l10n.setLanguage,
            sub: l10n.setLanguageSub,
            control: HwButton(
              label: _localeLabel(l10n, settings.localeCode),
              trailing: const HwIcon('chevron-down', size: 12),
              style: HwButtonStyle.solid,
              onPressed: () => _showLanguagePicker(context, ref),
            )),
        _Row(
            title: l10n.setFavoritesFirst,
            sub: l10n.setFavoritesFirstSub,
            control: HwSwitch(
              value: settings.favoritesFirst,
              onChanged: (v) =>
                  ref.read(appSettingsProvider.notifier).setFavoritesFirst(v),
            )),
      ],
    );
  }

  String _localeLabel(AppLocalizations l10n, String code) {
    switch (code) {
      case 'ru':
        return l10n.setLanguageRussian;
      case 'it':
        return l10n.setLanguageItalian;
      case 'en':
        return l10n.setLanguageEnglish;
      case 'es':
        return l10n.setLanguageSpanish;
      case 'de':
        return l10n.setLanguageGerman;
      case 'fr':
        return l10n.setLanguageFrench;
      case 'pt':
        return l10n.setLanguagePortuguese;
      case 'ja':
        return l10n.setLanguageJapanese;
      case 'zh':
        return l10n.setLanguageChinese;
      default:
        return l10n.setLanguageSystem;
    }
  }

  /// Bottom-sheet language picker, mirroring the sort-mode sheet used in
  /// the library so the settings UI stays visually consistent.
  Future<void> _showLanguagePicker(BuildContext context, WidgetRef ref) async {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final current = ref.read(appSettingsProvider).localeCode;
    final options = [
      ('system', l10n.setLanguageSystem),
      ('it', l10n.setLanguageItalian),
      ('en', l10n.setLanguageEnglish),
      ('es', l10n.setLanguageSpanish),
      ('de', l10n.setLanguageGerman),
      ('fr', l10n.setLanguageFrench),
      ('pt', l10n.setLanguagePortuguese),
      ('ja', l10n.setLanguageJapanese),
      ('zh', l10n.setLanguageChinese),
      ('ru', l10n.setLanguageRussian),
    ];
    final picked = await showScrollableSheet<String>(
      context: context,
      backgroundColor: p.paper0,
      shape: hwEinkShape(context, const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Text(l10n.setLanguage,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600, color: p.ink0)),
            const SizedBox(height: 8),
            for (final o in options)
              ListTile(
                title: Text(o.$2,
                    style: TextStyle(
                      color: p.ink0,
                      fontSize: 14,
                      fontFamilyFallback:
                          o.$1 == 'ja' ? japaneseFontFallback : null,
                    )),
                trailing: o.$1 == current
                    ? HwIcon('check', size: 16, color: p.accent)
                    : null,
                onTap: () => Navigator.of(ctx).pop(o.$1),
              ),
          ],
        ),
      ),
    );
    if (picked != null && context.mounted) {
      ref.read(appSettingsProvider.notifier).setLocaleCode(picked);
    }
  }
}

class _InputSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Flipping it is a choice for good; without a stylus it waits for one.
    final stylusOnly =
        ref.watch(appSettingsProvider.select((s) => s.stylusOnlyChoice));
    final stylusOnlyApplies =
        ref.watch(appSettingsProvider.select((s) => s.stylusOnlyApplies));
    final pressure =
        ref.watch(appSettingsProvider.select((s) => s.pressureWidth));
    final speed = ref.watch(appSettingsProvider.select((s) => s.speedWidth));
    final continuation =
        ref.watch(appSettingsProvider.select((s) => s.strokeContinuation));
    final pencilDoubleTap =
        ref.watch(appSettingsProvider.select((s) => s.pencilDoubleTap));
    final fillShapes =
        ref.watch(appSettingsProvider.select((s) => s.fillRecognizedShapes));
    final tapUndo = ref.watch(appSettingsProvider.select((s) => s.tapUndo));
    final laserInDock =
        ref.watch(appSettingsProvider.select((s) => s.laserInDock));
    final penLower =
        ref.watch(appSettingsProvider.select((s) => s.penLowerButton));
    final penUpper =
        ref.watch(appSettingsProvider.select((s) => s.penUpperButton));
    Widget penButtonPicker(PenButtonAction value, {required bool upper}) =>
        FittedBox(
          fit: BoxFit.scaleDown,
          child: HwSegmented<PenButtonAction>(
            segments: [
              HwSegment(PenButtonAction.lasso, l10n.csToolLasso),
              HwSegment(PenButtonAction.eraser, l10n.csToolEraser),
              HwSegment(PenButtonAction.hand, l10n.setPenButtonHand),
              HwSegment(PenButtonAction.none, l10n.setPenButtonNone),
            ],
            selected: value,
            onChanged: (v) => ref
                .read(appSettingsProvider.notifier)
                .setPenButton(upper: upper, action: v),
          ),
        );
    // The Apple Pencil has no buttons.
    final penHasButtons = kIsWeb || !Platform.isIOS;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.setSectionInput),
        _Row(
            title: l10n.setStylusOnly,
            sub: stylusOnlyApplies
                ? l10n.setStylusOnlySub
                : l10n.setStylusOnlyWaiting,
            control: HwSwitch(
                value: stylusOnly,
                onChanged: (v) => ref
                    .read(appSettingsProvider.notifier)
                    .setStylusOnlyDrawing(v))),
        _Row(
            title: l10n.setPressureThickness,
            sub: l10n.setPressureThicknessSub,
            control: HwSwitch(
                value: pressure,
                onChanged: (v) => ref
                    .read(appSettingsProvider.notifier)
                    .setPressureWidth(v))),
        _Row(
            title: l10n.setSpeedThickness,
            sub: l10n.setSpeedThicknessSub,
            control: HwSwitch(
                value: speed,
                onChanged: (v) =>
                    ref.read(appSettingsProvider.notifier).setSpeedWidth(v))),
        _Row(
            title: l10n.setStrokeContinuation,
            sub: l10n.setStrokeContinuationSub,
            control: HwSwitch(
                value: continuation,
                onChanged: (v) => ref
                    .read(appSettingsProvider.notifier)
                    .setStrokeContinuation(v))),
        // Only the iOS app can hear the Pencil's double-tap; Safari never
        // passes it to a web page.
        if (!kIsWeb && Platform.isIOS)
          _Row(
              title: l10n.setPencilDoubleTap,
              sub: l10n.setPencilDoubleTapSub,
              control: HwSwitch(
                  value: pencilDoubleTap,
                  onChanged: (v) => ref
                      .read(appSettingsProvider.notifier)
                      .setPencilDoubleTap(v))),
        _Row(
            title: l10n.setFillShapes,
            sub: l10n.setFillShapesSub,
            control: HwSwitch(
                value: fillShapes,
                onChanged: (v) => ref
                    .read(appSettingsProvider.notifier)
                    .setFillRecognizedShapes(v))),
        _Row(
            title: l10n.setTapUndo,
            sub: l10n.setTapUndoSub,
            control: HwSwitch(
                value: tapUndo,
                onChanged: (v) =>
                    ref.read(appSettingsProvider.notifier).setTapUndo(v))),
        _Row(
            title: l10n.setLaserInDock,
            sub: l10n.setLaserInDockSub,
            control: HwSwitch(
                value: laserInDock,
                onChanged: (v) =>
                    ref.read(appSettingsProvider.notifier).setLaserInDock(v))),
        if (penHasButtons) ...[
          _Row(
              title: l10n.setPenButton,
              sub: l10n.setPenButtonSub,
              control: penButtonPicker(penLower, upper: false)),
          _Row(
              title: l10n.setPenButton2,
              sub: l10n.setPenButton2Sub,
              control: penButtonPicker(penUpper, upper: true)),
        ],
        const _PenGestureRows(),
      ],
    );
  }
}

/// One row per gesture of the pen in use; nothing without a known pen.
class _PenGestureRows extends ConsumerStatefulWidget {
  const _PenGestureRows();

  @override
  ConsumerState<_PenGestureRows> createState() => _PenGestureRowsState();
}

class _PenGestureRowsState extends ConsumerState<_PenGestureRows> {
  @override
  void initState() {
    super.initState();
    PenKeyChannel.connectedPen().then((pen) {
      if (mounted && pen != null) {
        ref.read(appSettingsProvider.notifier).noteGesturePen(pen);
      }
    });
  }

  String _gesture(AppLocalizations l10n, PenGesture g) => switch (g) {
        PenGesture.doubleTap => l10n.setPenDoubleTap,
        PenGesture.swipeUp => l10n.setPenSwipeUp,
        PenGesture.swipeDown => l10n.setPenSwipeDown,
      };

  String _action(AppLocalizations l10n, PenGestureAction a) => switch (a) {
        PenGestureAction.eraser => l10n.setPenGestureEraser,
        PenGestureAction.previousTool => l10n.setPenGesturePrevious,
        PenGestureAction.toolPanel => l10n.setPenGesturePanel,
        PenGestureAction.thicker => l10n.setPenGestureThicker,
        PenGestureAction.thinner => l10n.setPenGestureThinner,
        PenGestureAction.undo => l10n.chromeUndo,
        PenGestureAction.redo => l10n.chromeRedo,
        PenGestureAction.none => l10n.setPenButtonNone,
      };

  Future<void> _pick(PenGesture gesture, PenGestureAction current) async {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final picked = await showScrollableSheet<PenGestureAction>(
      context: context,
      backgroundColor: p.paper0,
      shape: hwEinkShape(context, const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Text(_gesture(l10n, gesture),
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600, color: p.ink0)),
            const SizedBox(height: 8),
            for (final a in PenGestureAction.values)
              ListTile(
                title: Text(_action(l10n, a),
                    style: TextStyle(color: p.ink0, fontSize: 14)),
                trailing: a == current
                    ? HwIcon('check', size: 16, color: p.accent)
                    : null,
                onTap: () => Navigator.of(ctx).pop(a),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    ref.read(appSettingsProvider.notifier).setPenGesture(gesture, picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pen = ref.watch(appSettingsProvider.select((s) => s.gesturePen));
    final actions = ref.watch(appSettingsProvider.select((s) => s.penGestures));
    if (pen == null) return const SizedBox.shrink();
    return Column(
      children: [
        if (HonorSwipeSettings.supported && pen.name == 'HONOR Magic-Pencil 3')
          const _HonorSwipeSettingsRow(),
        for (final g in PenGesture.values)
          if (pen.gestures.contains(g))
            _Row(
              title: _gesture(l10n, g),
              sub: g == PenGesture.doubleTap ? pen.name : null,
              control: HwButton(
                label: _action(l10n, actions[g] ?? PenGestureAction.none),
                trailing: const HwIcon('chevron-down', size: 12),
                style: HwButtonStyle.solid,
                onPressed: () => _pick(g, actions[g] ?? PenGestureAction.none),
              ),
            ),
      ],
    );
  }
}

/// Help the user enable the HONOR system mode without privileged writes.
class _HonorSwipeSettingsRow extends StatefulWidget {
  const _HonorSwipeSettingsRow();

  @override
  State<_HonorSwipeSettingsRow> createState() => _HonorSwipeSettingsRowState();
}

class _HonorSwipeSettingsRowState extends State<_HonorSwipeSettingsRow>
    with WidgetsBindingObserver {
  bool? _enabled;
  int _readGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final generation = ++_readGeneration;
    final enabled = await HonorSwipeSettings.pageTurningEnabled();
    if (mounted && generation == _readGeneration) {
      setState(() => _enabled = enabled);
    }
  }

  Future<void> _open() async {
    final opened = await HonorSwipeSettings.openSettings();
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context).setHonorSwipeOpenFailed)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_enabled == false) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: HonorSwipeWarning(onOpen: _open),
      );
    }
    return _Row(
      title: l10n.setHonorSwipeMode,
      sub: switch (_enabled) {
        true => l10n.setHonorSwipeEnabled,
        false => l10n.setHonorSwipeDisabled,
        null => l10n.setHonorSwipeUnknown,
      },
      control: HwButton(
        label: l10n.setHonorSwipeOpen,
        style: HwButtonStyle.solid,
        onPressed: _open,
      ),
    );
  }
}

class _ModulesSection extends ConsumerWidget {
  const _ModulesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = HwThemeScope.of(context);
    final entries = ref.watch(moduleEntriesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.setSectionModules),
        Text(l10n.setModulesIntro,
            style: TextStyle(fontSize: 14, color: p.ink2, height: 1.5)),
        const SizedBox(height: 8),
        for (final e in entries)
          _Row(
            title: e.module.name(l10n),
            badge: e.module.beta
                ? HwPill(
                    label: l10n.modBeta,
                    background: p.accentSoft,
                    foreground: p.accentDeep,
                  )
                : null,
            sub: [
              e.module.description(l10n),
              if (e.module.manifest.permissions
                  .contains(ModulePermission.modelRun))
                l10n.modOnDevice,
              [
                switch (e.status) {
                  ModuleStatus.ready => l10n.modStatusReady,
                  ModuleStatus.loading => l10n.modStatusLoading,
                  ModuleStatus.unavailable => l10n.modStatusUnavailable,
                  ModuleStatus.disabled => l10n.modStatusDisabled,
                },
                if (e.module.beta) l10n.modBetaHint,
                // A built-in's licences are in the app's licenses page.
                if (e.module.manifest.source != ModuleSource.builtin) ...[
                  l10n.modMeta(
                      e.module.manifest.version, e.module.manifest.license),
                  for (final a in e.module.manifest.assets)
                    if (a.license != null) l10n.modAssetLicense(a.license!),
                ],
              ].join(' · '),
            ].join('\n'),
            control: HwSwitch(
                value: e.status != ModuleStatus.disabled,
                onChanged: (v) => ref
                    .read(appSettingsProvider.notifier)
                    .setModuleEnabled(e.module.manifest.id, v)),
          ),
        const SizedBox(height: 16),
        // Only a link: the app itself never sends handwriting.
        _Row(
            title: l10n.setContribute,
            sub: l10n.setContributeSub,
            control: HwButton(
                label: l10n.setContributeOpen,
                style: HwButtonStyle.solid,
                onPressed: () => launchUrl(_contributeUrl,
                    mode: LaunchMode.externalApplication))),
      ],
    );
  }
}

final _contributeUrl = Uri.parse('https://contribute.abelnotes.app');

/// The mark for one sync backend, with its state as a dot rather than as the
/// colour of the mark itself.
///
/// The glyph these replaced carried the state in its own colour, which a
/// brand logo cannot do — recolouring it is exactly what the guidelines
/// forbid, and a green Drive triangle would be nonsense anyway. So the logo
/// stays untouched on a neutral ground and the dot says connected or not.
class _BackendAvatar extends StatelessWidget {
  /// Asset path of the service's mark, or null to fall back to [glyph] —
  /// used for the server card when no server is set up and there is no
  /// service to show.
  final String? logo;
  final String glyph;
  final bool ok;

  const _BackendAvatar({this.logo, required this.glyph, required this.ok});

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: logo != null
                  ? p.paper2
                  : (ok ? HwTheme.syncOk : p.ink3).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: logo != null
                  ? Image.asset(logo!,
                      width: 22,
                      height: 22,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium)
                  : HwIcon(glyph,
                      size: 20, color: ok ? HwTheme.syncOk : p.ink2),
            ),
          ),
          if (logo != null)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: ok ? HwTheme.syncOk : p.ink3,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.paper0, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SyncSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final creds = ref.watch(credentialsProvider);
    final connected = creds != null;
    final driveIsActive =
        ref.watch(appSettingsProvider.select((s) => s.syncBackend)) ==
            SyncBackend.drive;
    // Syncing to Drive is not local-only, server or no server.
    final driveSyncing = driveIsActive &&
        (ref.watch(googleDriveSignedInProvider).valueOrNull ?? false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.setSectionSync),
        Text(
          driveSyncing
              ? l10n.setSyncDriveDesc
              : connected
                  ? l10n.setSyncConnectedDesc
                  : l10n.setSyncLocalOnlyDesc,
          style: TextStyle(fontSize: 14, color: p.ink2, height: 1.5),
        ),
        if (connected)
          ValueListenableBuilder<bool>(
            valueListenable:
                ref.watch(notebookListProvider.notifier).serverUnreachable,
            builder: (_, down, __) => down
                ? Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(l10n.libServerUnreachable,
                        style: const TextStyle(
                            fontSize: 12, color: HwTheme.syncConflict)),
                  )
                : const SizedBox.shrink(),
          ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.paper0,
            border: Border.all(color: p.paper3),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              // No server set up means there is no service to show a mark
              // for — that state keeps the glyph.
              _BackendAvatar(
                logo: connected ? 'assets/branding/nextcloud.png' : null,
                glyph: 'cloud-off',
                ok: connected,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        l10n.setSyncWebdav,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.ink0)),
                    const SizedBox(height: 2),
                    Text(
                        connected
                            ? l10n.setSyncAccountInfo(
                                _hostOf(creds.serverUrl), creds.username)
                            : l10n.setSyncNoServer,
                        style: TextStyle(fontSize: 12, color: p.ink2)),
                    // Credentials outlive the choice of backend, so a
                    // connected server can sit here doing nothing. Saying
                    // "connected" alone would read as "your notebooks are
                    // going here", which would be false.
                    if (connected && driveIsActive) ...[
                      const SizedBox(height: 2),
                      Text(l10n.setSyncInactiveNote,
                          style: TextStyle(fontSize: 11, color: p.ink3)),
                    ],
                  ],
                ),
              ),
              connected
                  ? HwButton(
                      label: l10n.setDisconnect,
                      style: HwButtonStyle.solid,
                      onPressed: () => _confirmDisconnect(context, ref))
                  : HwButton(
                      label: l10n.setConnect,
                      style: HwButtonStyle.primary,
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const LoginScreen(),
                        ));
                      }),
            ],
          ),
        ),
        if (connected) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _checkCertificate(context, ref, creds),
              child: Text(l10n.setCheckCert),
            ),
          ),
        ],
        if (driveOffered) ...[
          const SizedBox(height: 16),
          _DriveCard(),
          const SizedBox(height: 8),
          Text(l10n.setSyncOneBackendNote,
              style: TextStyle(fontSize: 12, color: p.ink3, height: 1.5)),
        ],
        const E2eSettingsBlock(),
      ],
    );
  }

  /// Manual recovery path for a legitimate server-certificate renewal: the
  /// pinned fingerprint only ever changes via this explicit, confirmed
  /// action — never silently, and never automatically re-pinned just
  /// because the old one stopped matching (see WebDavService's
  /// trust-on-first-use pinning).
  Future<void> _checkCertificate(
      BuildContext context, WidgetRef ref, NextcloudCredentials creds) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final newFingerprint =
        await WebDavService.probeCertificateFingerprint(creds.serverUrl);
    if (newFingerprint == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.setCertCheckFailed)));
      return;
    }
    if (newFingerprint == creds.certFingerprint) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.setCertUnchanged)));
      return;
    }
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dCtx) => AlertDialog(
        title: Text(l10n.setCertChangedTitle),
        content: Text(l10n.setCertChangedBody(
          creds.certFingerprint == null
              ? '—'
              : WebDavService.formatFingerprint(creds.certFingerprint!),
          WebDavService.formatFingerprint(newFingerprint),
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: Text(l10n.setCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dCtx, true),
            child: Text(l10n.setCertConfirmNew),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref
          .read(credentialsProvider.notifier)
          .pinCertificate(newFingerprint);
    }
  }

  String _hostOf(String url) {
    try {
      return Uri.parse(url).host;
    } catch (_) {
      return url;
    }
  }

  Future<void> _confirmDisconnect(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(l10n.setDisconnectTitle),
        content: Text(l10n.setDisconnectBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(l10n.setCancel)),
          TextButton(
              style:
                  TextButton.styleFrom(foregroundColor: HwTheme.syncConflict),
              onPressed: () => Navigator.pop(dCtx, true),
              child: Text(l10n.setDisconnect)),
        ],
      ),
    );
    if (ok != true) return;
    // Un-claim every notebook BEFORE dropping the credentials: nothing in the
    // DB records which server a row belongs to, so rows left as `synced`
    // would be hard-deleted by the library's remote-deletion cleanup the
    // moment a different account is connected. See markAllNotebooksLocal.
    // Read up front: leaving the page mid-way must not stop the disconnect.
    final files = ref.read(fileServiceProvider);
    final remote = ref.read(remoteStoreProvider);
    final credentials = ref.read(credentialsProvider.notifier);
    final localMode = ref.read(localModeProvider.notifier);
    await files.markAllNotebooksLocal();
    await RemoteBaselines.forgetAll(
        notebooksRoot: files.notebooksDir,
        leaving: await SyncBaselines.identityOf(remote));
    // Logout, then stay in the app in local-only mode instead of bouncing
    // to onboarding (the user still has their local notebooks).
    await credentials.logout();
    await localMode.enable();
  }
}

class _ShortcutsSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final apple = defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
    final mod = apple ? '⌘' : 'Ctrl';
    final shift = apple ? '⇧' : 'Shift';
    final shortcuts = [
      (l10n.setShortcutPen, 'P'),
      (l10n.setShortcutUndo, '$mod Z'),
      (l10n.setShortcutBrush, 'B'),
      (l10n.setShortcutRedo, '$mod $shift Z'),
      (l10n.setShortcutEraser, 'E'),
      (l10n.setShortcutSelectAll, '$mod A'),
      (l10n.setShortcutLasso, 'L'),
      (l10n.setShortcutCopy, '$mod C'),
      (l10n.setShortcutHand, 'H'),
      (l10n.setShortcutCut, '$mod X'),
      (l10n.setShortcutText, 'T'),
      (l10n.setShortcutPaste, '$mod V'),
      (l10n.setShortcutShape, 'S'),
      (l10n.setShortcutDuplicate, '$mod D'),
      (l10n.setShortcutChangePage, '↑ ↓'),
      (l10n.setShortcutSave, '$mod S'),
      (l10n.setShortcutFit, '$mod 0'),
      (l10n.setShortcutCheatSheet, '?'),
      if (DesktopWindow.canFullScreen) (l10n.csShortcutFullScreen, 'F11'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.setKeyboardShortcutsTitle),
        LayoutBuilder(builder: (context, c) => GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            // Two columns don't fit a phone.
            crossAxisCount: c.maxWidth < 480 ? 1 : 2,
            mainAxisSpacing: 0,
            crossAxisSpacing: 32,
            mainAxisExtent:
                math.max(40, 22 + MediaQuery.textScalerOf(context).scale(18)),
          ),
          itemCount: shortcuts.length,
          itemBuilder: (_, i) {
            final s = shortcuts[i];
            return Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.paper2)),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(s.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: p.ink0)),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: p.paper2,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(s.$2,
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: HwTheme.fontMono,
                          color: p.ink1,
                        )),
                  ),
                ],
              ),
            );
          },
        )),
      ],
    );
  }
}

/// Connect / disconnect the user's Google Drive.
///
/// Sign-in state is asked of [GoogleDriveAuth] rather than kept in settings:
/// the refresh token can die between launches (revoked, expired, keyring
/// wiped), and a stored "connected" flag would then lie to the user.
class _DriveCard extends ConsumerStatefulWidget {
  @override
  ConsumerState<_DriveCard> createState() => _DriveCardState();
}

class _DriveCardState extends ConsumerState<_DriveCard> {
  var _busy = false;

  void _recheck() => ref.invalidate(googleDriveSignedInProvider);

  Future<void> _connect() async {
    setState(() => _busy = true);
    try {
      await connectDrive(context, ref);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _recheck();
      }
    }
  }

  Future<void> _disconnect() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(l10n.setDriveDisconnectTitle),
        content: Text(l10n.setDriveDisconnectBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(l10n.setCancel)),
          TextButton(
              onPressed: () => Navigator.pop(dCtx, true),
              child: Text(l10n.setDriveDisconnectConfirm)),
        ],
      ),
    );
    if (confirmed != true) return;
    await disconnectDrive(ref);
    if (mounted) _recheck();
  }

  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final active =
        ref.watch(appSettingsProvider.select((s) => s.syncBackend)) ==
            SyncBackend.drive;

    return Consumer(
      builder: (context, ref, _) {
        final linked =
            ref.watch(googleDriveSignedInProvider).valueOrNull ?? false;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.paper0,
            border: Border.all(color: p.paper3),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              _BackendAvatar(
                logo: 'assets/branding/google-drive.png',
                glyph: 'cloud',
                ok: linked && active,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.setSyncDriveTitle,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.ink0)),
                    const SizedBox(height: 2),
                    Text(
                      linked
                          ? (active
                              ? l10n.setSyncDriveConnected
                              : l10n.setSyncInactiveNote)
                          : (driveSignInSupported
                              ? l10n.setSyncDriveNotConnected
                              // Web has neither a loopback port nor a
                              // custom scheme to come back through.
                              : l10n.setSyncDriveDesktopOnly),
                      style: TextStyle(fontSize: 12, color: p.ink2),
                    ),
                  ],
                ),
              ),
              if (_busy)
                const SizedBox(
                    width: 20,
                    height: 20,
                    child: HwSpinner(strokeWidth: 2))
              else if (linked)
                HwButton(
                    label: l10n.setDisconnect,
                    style: HwButtonStyle.solid,
                    onPressed: _disconnect)
              else
                HwButton(
                    label: l10n.setConnect,
                    style: HwButtonStyle.primary,
                    onPressed: driveSignInSupported ? _connect : null),
            ],
          ),
        );
      },
    );
  }
}

class _StorageSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.setSectionStorage),
        _Row(
            title: l10n.setClearCache,
            sub: l10n.setClearCacheSub,
            control: HwButton(
                label: l10n.setClear,
                style: HwButtonStyle.solid,
                onPressed: () => _clearCache(context, ref))),
        _Row(
            title: l10n.setTrash,
            sub: l10n.setTrashSub,
            control: HwButton(
                label: l10n.setOpenTrash,
                style: HwButtonStyle.solid,
                onPressed: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const TrashScreen(),
                  ));
                })),
        _Row(
            title: l10n.setExportLibrary,
            sub: l10n.setExportLibrarySub,
            control: HwButton(
                label: l10n.setExport,
                style: HwButtonStyle.solid,
                onPressed: () => _exportLibrary(context, ref))),
      ],
    );
  }

  /// Thumbnails are the only real disk-backed, safely-regenerable cache in
  /// this app (render/image caches are in-memory only, notebook files
  /// themselves are data, not cache). They're re-rendered lazily on next
  /// library view, so wiping them is always safe.
  Future<void> _clearCache(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    await ref.read(thumbnailServiceProvider).clearAll();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.setClearCacheDone)),
    );
  }

  Future<void> _exportLibrary(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final entries = ref.read(notebookListProvider).valueOrNull ?? const [];
    if (entries.isEmpty) {
      messenger
          .showSnackBar(SnackBar(content: Text(l10n.setExportLibraryEmpty)));
      return;
    }
    final fileName =
        'abelnotes_library_${DateTime.now().toIso8601String().split('T').first}.zip';
    // Desktop and Apple stream the ZIP into a file; web and Android (whose
    // save dialog wants the bytes) build it in memory.
    String? filePath;
    if (!kIsWeb && (Platform.isLinux || Platform.isWindows)) {
      filePath = await FilePicker.platform.saveFile(
        dialogTitle: l10n.setExportLibrary,
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: const ['zip'],
      );
      if (filePath == null) return;
    } else if (!kIsWeb && (Platform.isIOS || Platform.isMacOS)) {
      filePath = p.join((await getTemporaryDirectory()).path, fileName);
    }
    if (!context.mounted) return;

    final notebooks = [
      for (final e in entries)
        (
          id: e.metadata.id,
          name: '${sanitiseForFilename(e.metadata.title)}'
              '_${e.metadata.id}${AppConfig.fileExtension}',
        ),
    ];
    final progress = ValueNotifier<int>(0);
    var cancelled = false;
    var dialogOpen = true;
    final navigator = Navigator.of(context, rootNavigator: true);
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (dCtx) => AlertDialog(
        title: Text(l10n.setExportLibrary),
        content: ValueListenableBuilder<int>(
          valueListenable: progress,
          builder: (_, done, __) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.setExportLibraryProgress(done, notebooks.length)),
              const SizedBox(height: 12),
              HwProgressBar(value: done / notebooks.length),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              cancelled = true;
              Navigator.of(dCtx).pop();
            },
            child: Text(l10n.setCancel),
          ),
        ],
      ),
    ).whenComplete(() => dialogOpen = false));
    void closeDialog() {
      if (dialogOpen) navigator.pop();
    }

    final path = filePath;
    OutputStreamBase? sink;
    try {
      sink = path != null ? openZipFileSink(path) : OutputStream();
      final written = await writeLibraryZip(
        sink,
        notebooks,
        (id) => _readForExport(ref, entries, id),
        onProgress: (done) => progress.value = done,
        isCancelled: () => cancelled,
      );
      if (path != null) await closeZipFileSink(sink);
      if (written == null) {
        if (path != null) await _deleteQuietly(path);
        messenger.showSnackBar(
            SnackBar(content: Text(l10n.setExportLibraryCancelled)));
        return;
      }
      closeDialog();
      if (kIsWeb) {
        browser.downloadFile(fileName,
            (sink as OutputStream).getBytes() as Uint8List, 'application/zip');
      } else if (Platform.isAndroid) {
        // Android's save dialog writes the bytes itself.
        final saved = await FilePicker.platform.saveFile(
          dialogTitle: l10n.setExportLibrary,
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: const ['zip'],
          bytes: (sink as OutputStream).getBytes() as Uint8List,
        );
        if (saved == null) return;
      } else if (Platform.isIOS || Platform.isMacOS) {
        await SharePlus.instance.share(ShareParams(files: [XFile(path!)]));
      }
      messenger.showSnackBar(
          SnackBar(
              duration: Duration(seconds: written == notebooks.length ? 4 : 10),
              content: Text(written == notebooks.length
                  ? l10n.setExportLibraryDone(written)
                  : l10n.setExportLibraryPartial(written, notebooks.length))));
    } catch (e) {
      closeDialog();
      if (path != null) {
        try {
          if (sink != null) await closeZipFileSink(sink);
        } catch (_) {}
        await _deleteQuietly(path);
      }
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.setExportLibraryFailed(e.toString()))));
    }
  }

  /// The notebook's package, downloaded first when this device only lists it.
  /// Null when it can't be had: the export then says it is incomplete.
  Future<Uint8List?> _readForExport(
      WidgetRef ref, List<NotebookEntry> entries, String id) async {
    final files = ref.read(fileServiceProvider);
    final library = ref.read(notebookListProvider.notifier);
    try {
      if (!await files.hasLocalCopy(id)) {
        await library.keepOnDevice(
            entries.firstWhere((e) => e.metadata.id == id));
      }
      return await files.readNotebookFile(id);
    } catch (e) {
      debugPrint('[Export] notebook left out: $e');
      return null;
    }
  }

  Future<void> _deleteQuietly(String path) async {
    try {
      await File(path).delete();
    } catch (_) {}
  }
}

/// Manual heal/recovery actions for the rare case where a notebook gets
/// stuck in a sync loop because of durable server-side corruption that
/// the verified upload/download paths can no longer prevent (i.e. bytes
/// that were already poisoned before the verifications shipped).
class _AdvancedSection extends ConsumerWidget {
  const _AdvancedSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    final notebooksAsync = ref.watch(notebookListProvider);
    final localOnly = ref.watch(remoteStoreProvider) == null;

    if (localOnly) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(l10n.setSectionAdvanced),
          Text(
            driveOffered
                ? l10n.qlAdvancedLocalOnly
                : l10n.qlAdvancedLocalOnlyFoss,
            style: TextStyle(fontSize: 14, color: p.ink2, height: 1.5),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.setSectionAdvanced),
        Text(
          l10n.setAdvancedIntro,
          style: TextStyle(fontSize: 14, color: p.ink2, height: 1.5),
        ),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            l10n.setForceReloadTitle,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: p.ink0),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            l10n.setForceReloadDesc,
            style: TextStyle(fontSize: 12, color: p.ink2, height: 1.5),
          ),
        ),
        notebooksAsync.when(
          loading: () => const SizedBox.shrink(),
          error: (e, _) => Text(l10n.setErrorGeneric(e.toString()),
              style: TextStyle(fontSize: 12, color: p.ink2)),
          data: (entries) => Column(
            children: [
              for (final entry in entries)
                _Row(
                  title: entry.metadata.title,
                  sub: l10n.setPagesCount(entry.metadata.pageCount),
                  control: HwButton(
                    label: l10n.setReload,
                    style: HwButtonStyle.solid,
                    onPressed: () => _forceReload(
                        context,
                        ref,
                        entry.metadata.id,
                        entry.metadata.title,
                        entry.remotePath),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _forceReload(BuildContext context, WidgetRef ref,
      String notebookId, String title, String remotePath) async {
    final l10n = AppLocalizations.of(context);
    // Block reload of the currently-open notebook — replacing its on-disk
    // bytes while the canvas holds an older state in memory leads to
    // a save-after-reload that re-publishes the stale state.
    final canvas = ref.read(canvasProvider);
    if (canvas != null && canvas.metadata.id == notebookId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.setCloseNotebookFirst)),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.setReloadConfirmTitle(title)),
        content: Text(l10n.setReloadConfirmBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.setCancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.setReload)),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(
        content: Text(l10n.setReloadInProgress(title)),
        duration: const Duration(seconds: 30)));

    try {
      final syncService = ref.read(syncServiceProvider);
      final fileService = ref.read(fileServiceProvider);
      if (syncService == null) {
        messenger.hideCurrentSnackBar();
        messenger
            .showSnackBar(SnackBar(content: Text(l10n.setNotConnectedWebdav)));
        return;
      }

      final result = await syncService.downloadWhileReachable(notebookId);
      final bytes = await SyncService.buildPackageBytes(
        metadata: result.metadata,
        document: result.document,
        pages: result.pages,
        assets: result.assets,
        symbolLibraries: result.symbolLibraries,
      );
      await fileService.saveNotebookFile(notebookId, bytes);
      await fileService.upsertNotebookMeta(
        id: notebookId,
        title: result.metadata.title,
        remotePath: remotePath,
        localModifiedAt: result.metadata.modifiedAt,
        syncStatus: 'synced',
        fileSize: bytes.length,
        coverColor: result.metadata.coverColor,
        coverStyle: result.metadata.coverStyle,
        paperType: result.metadata.paperType,
        pageCount: result.metadata.pageCount,
        createdAt: result.metadata.createdAt,
      );

      // Wipe the per-notebook sync caches so the next open re-runs the
      // delta diff from a clean slate (no stale ETags blocking refresh).
      await SyncBaselines.forget(
          fileService.notebookStoreDir(notebookId), notebookId, null);
      final prefs = await SharedPreferences.getInstance();
      // Also drain the persistent delete queue so a stale backlog from the
      // wedged session doesn't immediately re-poison the freshly reloaded
      // state.
      await prefs.remove('pending_page_deletes_$notebookId');
      await prefs.remove('pending_asset_deletes_$notebookId');

      // Refresh the library card to reflect the new pageCount immediately.
      // Skip if the settings page was disposed while the long-running download
      // was in flight — touching `ref` after disposal throws
      // "Bad state: Cannot use 'ref' after the widget was disposed."
      if (context.mounted) {
        await ref.read(notebookListProvider.notifier).refresh();
      }

      if (!context.mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
          content: Text(l10n.setReloadDone(title, result.metadata.pageCount))));
    } catch (e) {
      if (!context.mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
          content: Text(isServerUnreachable(e)
              ? l10n.nbServerDown
              : l10n.setReloadFailed(e.toString())),
          duration: const Duration(seconds: 6)));
    }
  }
}

class _SupportSection extends ConsumerWidget {
  const _SupportSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final opened = ref.watch(
            appSettingsProvider.select((s) => s.supportNudgeDismissedAt)) ==
        -1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.supportTitle),
        SupportCard(
          title: l10n.supportNudge,
          body: l10n.supportAboutBody,
          showUses: true,
          thanks: opened,
          onOpen: () => ref
              .read(appSettingsProvider.notifier)
              .dismissSupportNudge(forever: true),
        ),
      ],
    );
  }
}

class _AboutSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = HwThemeScope.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(l10n.setSectionAbout),
        Row(
          children: [
            Image.asset(
              'assets/branding/logo.png',
              width: 40,
              height: 40,
              filterQuality: FilterQuality.medium,
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(l10n.setAboutAppName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: p.ink0)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(l10n.setAboutTagline,
            style: TextStyle(fontSize: 14, color: p.ink1, height: 1.7)),
        const SizedBox(height: 4),
        Text(driveOffered ? l10n.setAboutOffline : l10n.setAboutOfflineFoss,
            style: TextStyle(fontSize: 14, color: p.ink1, height: 1.7)),
        const SizedBox(height: 12),
        Text(l10n.setAboutVersion(AppConfig.fullVersion, AppConfig.gitCommit),
            style: TextStyle(
                fontSize: 12, color: p.ink2, fontFamily: HwTheme.fontMono)),
        const SizedBox(height: 32),
        _Row(
            title: l10n.whatsNewSettings,
            sub: '${l10n.setAboutAppName} ${WhatsNew.version}',
            control: HwButton(
                label: l10n.whatsNewShow,
                style: HwButtonStyle.solid,
                onPressed: () => WhatsNew.show(context))),
        const SizedBox(height: 16),
        if (AppConfig.isPlayBuild) ...[
          _Row(
              title: l10n.setRateOnPlay,
              sub: l10n.setRateOnPlaySub,
              control: HwButton(
                  label: l10n.setRateOnPlayAction,
                  style: HwButtonStyle.solid,
                  onPressed: () => InAppReview.instance.openStoreListing())),
          const SizedBox(height: 16),
        ],
        _Row(
            title: l10n.setReportProblem,
            sub: l10n.setReportProblemSub,
            control: HwButton(
                label: l10n.setCopyLog,
                style: HwButtonStyle.solid,
                onPressed: () => _copyLog(context))),
        const SizedBox(height: 16),
        _Row(
            title: l10n.setDetailedLog,
            sub: l10n.setDetailedLogSub,
            control: const _DetailedLogSwitch()),
        const SizedBox(height: 16),
        _Row(
            title: l10n.setOpenSourceLicenses,
            sub: l10n.setOpenSourceLicensesSub,
            control: HwButton(
                label: l10n.setOpenSourceLicenses,
                style: HwButtonStyle.solid,
                onPressed: () => showLicensePage(
                    context: context,
                    applicationName: l10n.setAboutAppName,
                    applicationVersion: AppConfig.fullVersion))),
      ],
    );
  }

  Future<void> _copyLog(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final log = CrashLogger.readNow();
    await Clipboard.setData(
        ClipboardData(text: log.isEmpty ? l10n.setReportProblemEmpty : log));
    messenger.showSnackBar(SnackBar(
        content: Text(
            log.isEmpty ? l10n.setReportProblemEmpty : l10n.setCopyLogDone)));
  }
}

/// Turns on the routine sync/pen lines in the crash log ([CrashLogger]),
/// kept across launches. On the web this is also how a home-screen app,
/// which can't be opened with `?diag=1`, gets a useful log.
class _DetailedLogSwitch extends StatefulWidget {
  const _DetailedLogSwitch();

  @override
  State<_DetailedLogSwitch> createState() => _DetailedLogSwitchState();
}

class _DetailedLogSwitchState extends State<_DetailedLogSwitch> {
  @override
  Widget build(BuildContext context) => HwSwitch(
        value: CrashLogger.verboseEnabled,
        onChanged: (v) async {
          setState(() => CrashLogger.verboseEnabled = v);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool(CrashLogger.detailedLogPref, v);
          unawaited(CrashLogger.append(
              v ? '[Log] detailed log on' : '[Log] detailed log off'));
        },
      );
}
