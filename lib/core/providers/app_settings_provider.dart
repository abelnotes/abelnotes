import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:abelnotes/core/services/app_windows.dart';
import 'package:abelnotes/core/platform/touch_platform.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/core/services/folder_merge.dart';
import 'package:abelnotes/shared/models/folder_doc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:abelnotes/core/services/pen_key_channel.dart';
import 'package:abelnotes/core/platform/eink_display.dart';
import 'package:abelnotes/core/vault/local_vault.dart';

export 'package:abelnotes/core/platform/eink_display.dart' show EinkSetting;

/// Library sort strategies.
enum LibrarySortMode {
  modifiedDesc, // last-edited first (default)
  modifiedAsc,
  titleAsc,
  titleDesc,
  createdDesc,
  createdAsc,
  colorGroup, // group by cover color
}

extension LibrarySortModeLabel on LibrarySortMode {
  /// Localized label — callers pass `AppLocalizations.of(context)`.
  String labelOf(AppLocalizations l10n) {
    switch (this) {
      case LibrarySortMode.modifiedDesc: return l10n.nbSortModifiedDesc;
      case LibrarySortMode.modifiedAsc: return l10n.nbSortModifiedAsc;
      case LibrarySortMode.titleAsc: return l10n.nbSortTitleAsc;
      case LibrarySortMode.titleDesc: return l10n.nbSortTitleDesc;
      case LibrarySortMode.createdDesc: return l10n.nbSortCreatedDesc;
      case LibrarySortMode.createdAsc: return l10n.nbSortCreatedAsc;
      case LibrarySortMode.colorGroup: return l10n.nbSortColorGroup;
    }
  }

  IconData get icon {
    switch (this) {
      case LibrarySortMode.modifiedDesc:
      case LibrarySortMode.modifiedAsc:
        return Icons.edit_calendar_outlined;
      case LibrarySortMode.titleAsc:
      case LibrarySortMode.titleDesc:
        return Icons.sort_by_alpha_rounded;
      case LibrarySortMode.createdDesc:
      case LibrarySortMode.createdAsc:
        return Icons.calendar_today_outlined;
      case LibrarySortMode.colorGroup:
        return Icons.palette_outlined;
    }
  }
}

/// Where the user parked the floating tool dock, persisted so the
/// toolbar stays put across sessions. [edge] is one of
/// `left` | `right` | `top` | `bottom` (left/right render the dock
/// vertically). [align] is the 0..1 position ALONG that edge — for
/// top/bottom it runs left→right, for left/right it runs top→bottom;
/// 0.5 is centred.
class ToolDockConfig {
  final String edge;
  final double align;

  const ToolDockConfig({this.edge = 'bottom', this.align = 0.5});

  ToolDockConfig copyWith({String? edge, double? align}) => ToolDockConfig(
        edge: edge ?? this.edge,
        align: align ?? this.align,
      );

  Map<String, dynamic> toJson() => {'edge': edge, 'align': align};

  static ToolDockConfig fromJson(Map<String, dynamic> json) {
    const valid = {'left', 'right', 'top', 'bottom', 'bar'};
    final e = json['edge'] as String?;
    return ToolDockConfig(
      edge: valid.contains(e) ? e! : 'bottom',
      align: ((json['align'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
    );
  }
}

/// A user-defined notebook folder, as the library UI sees it. The synced
/// source of truth is [AppSettings.folderDoc] (`folders.json` on the remote).
class NotebookFolder {
  final String id;
  final String name;

  const NotebookFolder({required this.id, required this.name});

  NotebookFolder copyWith({String? name}) =>
      NotebookFolder(id: id, name: name ?? this.name);

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  static NotebookFolder fromJson(Map<String, dynamic> json) => NotebookFolder(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
      );
}

/// Combined settings blob so we only touch SharedPreferences once per write.
/// What a held pen side button does. The eraser end is always the eraser.
enum PenButtonAction { lasso, eraser, hand, none }

/// What a pen gesture (double tap, swipe) does.
enum PenGestureAction { eraser, previousTool, toolPanel, thicker, thinner, undo, redo, none }

/// Used until the user picks another action.
const defaultPenGestureActions = {
  PenGesture.doubleTap: PenGestureAction.eraser,
  PenGesture.swipeUp: PenGestureAction.thicker,
  PenGesture.swipeDown: PenGestureAction.thinner,
};

Map<PenGesture, PenGestureAction> _penGestures(Object? map) => {
      ...defaultPenGestureActions,
      if (map is Map)
        for (final g in PenGesture.values)
          if (PenGestureAction.values.asNameMap()[map[g.name]] case final a?) g: a,
    };

PenButtonAction _penButton(Object? name, PenButtonAction fallback) =>
    PenButtonAction.values.asNameMap()[name] ?? fallback;

class AppSettings {
  final Set<String> favoriteNotebookIds;
  final FolderDoc? _folderDoc;

  /// Folders and notebook assignments with their sync stamps and tombstones.
  FolderDoc get folderDoc => _folderDoc ?? FolderDoc.empty;

  /// Local folder edits not yet merged into the remote `folders.json`.
  final bool folderDirty;

  /// Version of the remote `folders.json` this device last merged.
  final String? folderRemoteVersion;

  List<NotebookFolder> get folders => [
        for (final e in folderDoc.liveFolders)
          NotebookFolder(id: e.key, name: e.value.name)
      ];

  /// notebookId → folderId. A notebook with no entry is unfiled.
  Map<String, String> get notebookFolderId => folderDoc.liveAssignments;
  final Map<String, DateTime> lastOpenedAt;
  final LibrarySortMode sortMode;
  final bool favoritesFirst;
  final bool libraryGridView;
  final ThemeMode themeMode;
  /// The look picked explicitly in Settings; null = follow [themeMode].
  final ThemeChoice? themeChoice;
  /// E-ink look: auto follows the detected device.
  final EinkSetting einkSetting;
  /// OneNote-style preset rail, independent per ink tool — keyed by
  /// CanvasTool.name (pen/ballpoint/brush/highlighter each get their own
  /// 3 slots so saving or clearing one tool's preset never touches
  /// another's). Each list is fixed-length 3; a `null` entry means the
  /// slot is empty and the popup shows a "+" placeholder. A tool with no
  /// entry yet has saved nothing — see [presetsFor].
  final Map<String, List<PenPreset?>> toolPresets;
  /// Parked position of the editor's movable tool dock.
  final ToolDockConfig toolDock;

  /// When true the MOUSE draws like a pen; when false (default) the mouse is a
  /// selection device (click selects text/elements, drag = marquee) and only
  /// the pen/touch draw. Toggled from the editor's top-right control.
  final bool mouseDraws;

  /// The user's explicit finger mode (top-bar switch or Settings): true, a
  /// finger moves the page and only the pen draws. Null: no choice yet.
  /// See [fingerPans].
  final bool? stylusOnlyDrawing;

  /// A real stylus has touched this device's editor once.
  final bool stylusSeen;

  /// "Stylus only" can apply: on a phone or tablet that never saw a stylus it
  /// would leave nothing to write with.
  bool get stylusOnlyApplies => !isTouchPlatform || stylusSeen;

  /// What "stylus only" is set to, in force or waiting for the first stylus.
  bool get stylusOnlyChoice => stylusOnlyDrawing ?? isTouchPlatform;

  /// Whether a finger pans instead of drawing with a drawing tool armed.
  bool get fingerPans => stylusOnlyApplies && stylusOnlyChoice;

  /// Times the "your finger moves the page" hint was shown.
  final int fingerPanHints;
  static const maxFingerPanHints = 3;

  /// The one-time "lasso, then Recognize" hint was shown, or Recognize used.
  final bool recognizeHintSeen;

  /// Stylus pressure sets the stroke width. Off, every pen stroke has the
  /// width a pressure-less device gets.
  final bool pressureWidth;

  /// Writing speed thins the pen stroke. Off, width follows pressure only.
  final bool speedWidth;

  /// Stylus lifts shorter than a few ms continue the same stroke instead of
  /// starting a new one (sensor dropouts on iPad).
  final bool strokeContinuation;

  /// Apple Pencil double-tap switches between the pen and the eraser (or
  /// the previous tool, per the system Pencil setting). iPad app only.
  final bool pencilDoubleTap;

  /// Recognized closed shapes get a light tint of the ink colour.
  final bool fillRecognizedShapes;

  /// Tapping the canvas with two fingers undoes, with three redoes.
  final bool tapUndo;

  /// When true, a laser pointer button appears in the dock next to
  /// the highlighter. Default false so it does not crowd the toolbar.
  final bool laserInDock;

  /// Shows the page inverted (view only): the notebook itself is untouched.
  final bool darkPage;

  /// Editor sessions that added something to a notebook, and when the backup
  /// nudge was last dismissed (ms since epoch); they drive that nudge.
  final int contentSessions;
  final int? backupNudgeDismissedAt;

  /// When the support nudge was last put away (ms), -1 once the user opened
  /// the sponsor page: it never comes back after that.
  final int? supportNudgeDismissedAt;

  /// The one-time "tap the pen to write with your finger" hint was shown.
  final bool handHintSeen;

  /// The pen's side button (the S Pen's only one), and the second one.
  final PenButtonAction penLowerButton;
  final PenButtonAction penUpperButton;

  /// The last pen with gestures seen on this device; Settings shows its rows
  /// even while the pen is asleep.
  final GesturePen? gesturePen;
  final Map<PenGesture, PenGestureAction> penGestures;

  /// Module ids the user switched off in Settings → Modules.
  final Set<String> disabledModules;

  /// Which remote the notebooks sync to: 'webdav' for the user's own
  /// server, 'drive' for their Google Drive, null for local-only. One
  /// backend at a time — a notebook living in two places at once would give
  /// the engine two sources of truth to reconcile.
  final String? syncBackend;

  /// Tool the editor arms when a notebook is opened, by [CanvasTool.name].
  /// Null until the user picks one: the editor then starts with the pen.
  final String? lastTool;

  /// Page thumbnails pinned as a column beside the page (wide screens);
  /// otherwise they open from the page chip.
  final bool pageRail;

  /// UI language override: 'system' (default) follows the OS locale;
  /// otherwise a supported language code — keep in sync with
  /// MaterialApp's supportedLocales in main.dart.
  final String localeCode;

  /// The [Locale] to force on MaterialApp, or null to follow the system.
  Locale? get localeOverride =>
      localeCode == 'system' ? null : Locale(localeCode);

  const AppSettings({
    this.favoriteNotebookIds = const {},
    FolderDoc? folderDoc,
    this.folderDirty = false,
    this.folderRemoteVersion,
    this.lastOpenedAt = const {},
    this.sortMode = LibrarySortMode.modifiedDesc,
    this.favoritesFirst = true,
    this.libraryGridView = true,
    this.themeMode = ThemeMode.system,
    this.themeChoice,
    this.einkSetting = EinkSetting.auto,
    this.toolPresets = const {},
    this.toolDock = const ToolDockConfig(),
    this.mouseDraws = false,
    this.stylusOnlyDrawing,
    this.stylusSeen = false,
    this.fingerPanHints = 0,
    this.recognizeHintSeen = false,
    this.pressureWidth = true,
    this.speedWidth = true,
    this.strokeContinuation = true,
    this.pencilDoubleTap = true,
    this.fillRecognizedShapes = true,
    this.tapUndo = true,
    this.laserInDock = false,
    this.darkPage = false,
    this.handHintSeen = false,
    this.contentSessions = 0,
    this.backupNudgeDismissedAt,
    this.supportNudgeDismissedAt,
    this.penLowerButton = PenButtonAction.lasso,
    this.penUpperButton = PenButtonAction.eraser,
    this.gesturePen,
    this.penGestures = defaultPenGestureActions,
    this.disabledModules = const {},
    this.lastTool,
    this.syncBackend,
    this.pageRail = false,
    this.localeCode = 'system',
  }) : _folderDoc = folderDoc;

  /// The 3-slot preset rail belonging to [tool], defaulting to all-empty
  /// when that tool has never saved one. Always a fresh list — never
  /// aliased across tools — so pen and highlighter presets stay
  /// independent even though they share this same lookup.
  List<PenPreset?> presetsFor(CanvasTool tool) =>
      toolPresets[tool.name] ?? const [null, null, null];

  /// [presetsFor] with empty slots filled by [PenPreset.defaultsFor].
  List<PenPreset> quickPensFor(CanvasTool tool) {
    final saved = presetsFor(tool);
    final defaults = PenPreset.defaultsFor(tool);
    return [
      for (var i = 0; i < 3; i++)
        (i < saved.length ? saved[i] : null) ?? defaults[i],
    ];
  }

  AppSettings copyWith({
    Set<String>? favoriteNotebookIds,
    FolderDoc? folderDoc,
    bool? folderDirty,
    String? folderRemoteVersion,
    bool clearFolderRemoteVersion = false,
    Map<String, DateTime>? lastOpenedAt,
    LibrarySortMode? sortMode,
    bool? favoritesFirst,
    bool? libraryGridView,
    ThemeMode? themeMode,
    ThemeChoice? themeChoice,
    EinkSetting? einkSetting,
    Map<String, List<PenPreset?>>? toolPresets,
    ToolDockConfig? toolDock,
    bool? mouseDraws,
    bool? stylusOnlyDrawing,
    bool? stylusSeen,
    int? fingerPanHints,
    bool? recognizeHintSeen,
    bool? pressureWidth,
    bool? speedWidth,
    bool? strokeContinuation,
    bool? pencilDoubleTap,
    bool? fillRecognizedShapes,
    bool? tapUndo,
    bool? laserInDock,
    bool? darkPage,
    bool? handHintSeen,
    int? contentSessions,
    int? backupNudgeDismissedAt,
    int? supportNudgeDismissedAt,
    PenButtonAction? penLowerButton,
    PenButtonAction? penUpperButton,
    GesturePen? gesturePen,
    Map<PenGesture, PenGestureAction>? penGestures,
    Set<String>? disabledModules,
    String? lastTool,
    String? syncBackend,
    /// copyWith can't tell "leave it" from "set it to null", and going back
    /// to local-only has to be expressible. Same trick as CanvasState's
    /// clear* flags.
    bool clearSyncBackend = false,
    bool? pageRail,
    String? localeCode,
  }) =>
      AppSettings(
        favoriteNotebookIds: favoriteNotebookIds ?? this.favoriteNotebookIds,
        folderDoc: folderDoc ?? _folderDoc,
        folderDirty: folderDirty ?? this.folderDirty,
        folderRemoteVersion: clearFolderRemoteVersion
            ? null
            : (folderRemoteVersion ?? this.folderRemoteVersion),
        lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
        sortMode: sortMode ?? this.sortMode,
        favoritesFirst: favoritesFirst ?? this.favoritesFirst,
        libraryGridView: libraryGridView ?? this.libraryGridView,
        themeMode: themeMode ?? this.themeMode,
        themeChoice: themeChoice ?? this.themeChoice,
        einkSetting: einkSetting ?? this.einkSetting,
        toolPresets: toolPresets ?? this.toolPresets,
        toolDock: toolDock ?? this.toolDock,
        mouseDraws: mouseDraws ?? this.mouseDraws,
        stylusOnlyDrawing: stylusOnlyDrawing ?? this.stylusOnlyDrawing,
        stylusSeen: stylusSeen ?? this.stylusSeen,
        fingerPanHints: fingerPanHints ?? this.fingerPanHints,
        recognizeHintSeen: recognizeHintSeen ?? this.recognizeHintSeen,
        pressureWidth: pressureWidth ?? this.pressureWidth,
        speedWidth: speedWidth ?? this.speedWidth,
        strokeContinuation: strokeContinuation ?? this.strokeContinuation,
        pencilDoubleTap: pencilDoubleTap ?? this.pencilDoubleTap,
        fillRecognizedShapes: fillRecognizedShapes ?? this.fillRecognizedShapes,
        tapUndo: tapUndo ?? this.tapUndo,
        laserInDock: laserInDock ?? this.laserInDock,
        darkPage: darkPage ?? this.darkPage,
        handHintSeen: handHintSeen ?? this.handHintSeen,
        contentSessions: contentSessions ?? this.contentSessions,
        backupNudgeDismissedAt:
            backupNudgeDismissedAt ?? this.backupNudgeDismissedAt,
        supportNudgeDismissedAt:
            supportNudgeDismissedAt ?? this.supportNudgeDismissedAt,
        penLowerButton: penLowerButton ?? this.penLowerButton,
        penUpperButton: penUpperButton ?? this.penUpperButton,
        gesturePen: gesturePen ?? this.gesturePen,
        penGestures: penGestures ?? this.penGestures,
        disabledModules: disabledModules ?? this.disabledModules,
        lastTool: lastTool ?? this.lastTool,
        syncBackend:
            clearSyncBackend ? null : (syncBackend ?? this.syncBackend),
        pageRail: pageRail ?? this.pageRail,
        localeCode: localeCode ?? this.localeCode,
      );
}

/// The three looks offered in Settings > theme.
enum ThemeChoice { light, paper, dark }

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  static const _prefsKey = 'app_settings_v1';

  AppSettingsNotifier() : super(const AppSettings()) {
    ready = _load();
    _others = AppWindows.saved
        .where((what) => what == AppWindows.settings)
        .listen((_) => unawaited(_follow()));
  }

  late final StreamSubscription<String> _others;

  @override
  void dispose() {
    unawaited(_others.cancel());
    super.dispose();
  }

  /// Another window stored its settings. All of them are one value: storing
  /// ours later without having read those would undo them.
  Future<void> _follow() async {
    await _storing;
    await (await SharedPreferences.getInstance()).reload();
    if (mounted) await _load();
  }

  Future<void> _storing = Future.value();

  /// Completes once the stored settings are in [state].
  late final Future<void> ready;

  static int _nowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final map =
          jsonDecode(LocalVault.openText(raw)) as Map<String, dynamic>;

      final favIds = (map['fav'] as List?)?.cast<String>().toSet() ?? <String>{};
      final openedRaw = (map['opened'] as Map?)?.cast<String, dynamic>() ?? {};
      final opened = <String, DateTime>{};
      openedRaw.forEach((k, v) {
        final dt = DateTime.tryParse(v as String? ?? '');
        if (dt != null) opened[k] = dt;
      });
      final sort = LibrarySortMode.values.firstWhere(
        (m) => m.name == (map['sort'] as String?),
        orElse: () => LibrarySortMode.modifiedDesc,
      );
      final favFirst = map['fav_first'] as bool? ?? true;
      final theme = ThemeMode.values.firstWhere(
        (m) => m.name == (map['theme'] as String?),
        orElse: () => ThemeMode.system,
      );
      final themeChoiceName = map['theme_choice'] as String?;
      final themeChoice = ThemeChoice.values
          .where((c) => c.name == themeChoiceName)
          .firstOrNull;

      final toolPresetsRaw =
          (map['tool_presets'] as Map?)?.cast<String, dynamic>() ?? const {};
      final toolPresets = <String, List<PenPreset?>>{};
      toolPresetsRaw.forEach((toolName, listRaw) {
        if (listRaw is! List) return;
        toolPresets[toolName] = List<PenPreset?>.generate(3, (i) {
          if (i >= listRaw.length) return null;
          final entry = listRaw[i];
          if (entry == null) return null;
          return PenPreset.fromJson((entry as Map).cast<String, dynamic>());
        }, growable: false);
      });

      final dockRaw = (map['dock'] as Map?)?.cast<String, dynamic>();
      final dock = dockRaw == null
          ? const ToolDockConfig()
          : ToolDockConfig.fromJson(dockRaw);

      // Installs from before folders synced only have the plain lists: they
      // get the legacy stamp and are persisted in the new shape.
      final FolderDoc folderDoc;
      final docRaw = map['folder_doc'];
      var migrated = false;
      if (docRaw is Map) {
        folderDoc = FolderDoc.fromJson(docRaw);
      } else {
        final foldersRaw = (map['folders'] as List?) ?? const [];
        final legacy = [
          for (final f in foldersRaw)
            if (f is Map) NotebookFolder.fromJson(f.cast<String, dynamic>()),
        ];
        final assign = (map['notebook_folder'] as Map?)
                ?.map((k, v) => MapEntry(k as String, v as String)) ??
            const <String, String>{};
        folderDoc = FolderDoc.fromLegacy(
            [for (final f in legacy) (id: f.id, name: f.name)], assign);
        migrated = !folderDoc.isEmpty;
      }

      state = AppSettings(
        favoriteNotebookIds: favIds,
        folderDoc: folderDoc,
        folderDirty: migrated || (map['folder_dirty'] as bool? ?? false),
        folderRemoteVersion: map['folder_remote_version'] as String?,
        lastOpenedAt: opened,
        sortMode: sort,
        favoritesFirst: favFirst,
        libraryGridView: map['grid_view'] as bool? ?? true,
        themeMode: theme,
        themeChoice: themeChoice,
        einkSetting: EinkSetting.values.asNameMap()[map['eink']] ??
            EinkSetting.auto,
        toolPresets: toolPresets,
        toolDock: dock,
        mouseDraws: map['mouse_draws'] as bool? ?? false,
        stylusOnlyDrawing: map['stylus_only_drawing'] as bool?,
        stylusSeen: map['stylus_seen'] as bool? ?? false,
        fingerPanHints: map['finger_pan_hints'] as int? ?? 0,
        recognizeHintSeen: map['recognize_hint_seen'] as bool? ?? false,
        pressureWidth: map['pressure_width'] as bool? ?? true,
        speedWidth: map['speed_width'] as bool? ?? true,
        strokeContinuation: map['stroke_continuation'] as bool? ?? true,
        pencilDoubleTap: map['pencil_double_tap'] as bool? ?? true,
        fillRecognizedShapes: map['fill_shapes'] as bool? ?? true,
        tapUndo: map['tap_undo'] as bool? ?? true,
        laserInDock: map['laser_in_dock'] as bool? ?? false,
        darkPage: map['dark_page'] as bool? ?? false,
        handHintSeen: map['hand_hint_seen'] as bool? ?? false,
        contentSessions: (map['content_sessions'] as num?)?.toInt() ?? 0,
        backupNudgeDismissedAt:
            (map['backup_nudge_dismissed_at'] as num?)?.toInt(),
        supportNudgeDismissedAt:
            (map['support_nudge_dismissed_at'] as num?)?.toInt(),
        penLowerButton:
            _penButton(map['pen_button_lower'], PenButtonAction.lasso),
        penUpperButton:
            _penButton(map['pen_button_upper'], PenButtonAction.eraser),
        gesturePen: GesturePen.from(map['gesture_pen']),
        penGestures: _penGestures(map['pen_gestures']),
        disabledModules: {
          for (final id in map['modules_disabled'] as List? ?? const [])
            if (id is String) id,
        },
        lastTool: map['last_tool'] as String?,
        syncBackend: map['sync_backend'] as String?,
        pageRail: map['page_rail'] as bool? ?? false,
        localeCode: map['locale'] as String? ?? 'system',
      );
      if (migrated) await _persist();
    } catch (_) {}
  }

  Future<void> _persist() => _storing = _store();

  Future<void> _store() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, LocalVault.sealText(jsonEncode({
        'fav': state.favoriteNotebookIds.toList(),
        // Plain lists stay for older builds; folder_doc is what this one reads.
        'folders': state.folders.map((f) => f.toJson()).toList(),
        'notebook_folder': state.notebookFolderId,
        'folder_doc': state.folderDoc.toJson(),
        'folder_dirty': state.folderDirty,
        if (state.folderRemoteVersion != null)
          'folder_remote_version': state.folderRemoteVersion,
        'opened': state.lastOpenedAt
            .map((k, v) => MapEntry(k, v.toIso8601String())),
        'sort': state.sortMode.name,
        'fav_first': state.favoritesFirst,
        'grid_view': state.libraryGridView,
        'theme': state.themeMode.name,
        if (state.themeChoice != null) 'theme_choice': state.themeChoice!.name,
        'eink': state.einkSetting.name,
        'tool_presets': state.toolPresets.map((toolName, list) => MapEntry(
            toolName, list.map((p) => p?.toJson()).toList(growable: false))),
        'dock': state.toolDock.toJson(),
        'mouse_draws': state.mouseDraws,
        if (state.stylusOnlyDrawing != null)
          'stylus_only_drawing': state.stylusOnlyDrawing,
        if (state.stylusSeen) 'stylus_seen': true,
        if (state.fingerPanHints > 0) 'finger_pan_hints': state.fingerPanHints,
        if (state.recognizeHintSeen) 'recognize_hint_seen': true,
        'pressure_width': state.pressureWidth,
        'speed_width': state.speedWidth,
        'stroke_continuation': state.strokeContinuation,
        'pencil_double_tap': state.pencilDoubleTap,
        'fill_shapes': state.fillRecognizedShapes,
        'tap_undo': state.tapUndo,
        'laser_in_dock': state.laserInDock,
        'dark_page': state.darkPage,
        if (state.handHintSeen) 'hand_hint_seen': true,
        if (state.contentSessions > 0) 'content_sessions': state.contentSessions,
        if (state.backupNudgeDismissedAt != null)
          'backup_nudge_dismissed_at': state.backupNudgeDismissedAt,
        if (state.supportNudgeDismissedAt != null)
          'support_nudge_dismissed_at': state.supportNudgeDismissedAt,
        'pen_button_lower': state.penLowerButton.name,
        'pen_button_upper': state.penUpperButton.name,
        if (state.gesturePen != null) 'gesture_pen': state.gesturePen!.toJson(),
        'pen_gestures': {
          for (final e in state.penGestures.entries) e.key.name: e.value.name,
        },
        'modules_disabled': state.disabledModules.toList(),
        if (state.lastTool != null) 'last_tool': state.lastTool,
        if (state.syncBackend != null) 'sync_backend': state.syncBackend,
        'page_rail': state.pageRail,
        'locale': state.localeCode,
      })));
      unawaited(AppWindows.notifySaved(AppWindows.settings));
    } catch (_) {}
  }

  /// Save the current pen-class tool settings into [slot] (0..2) of
  /// [tool]'s own preset rail. Used by the popup's preset rail when the
  /// user long-presses an empty slot or chooses "salva qui" from a
  /// filled slot. Each ink tool keeps an independent rail — this never
  /// touches another tool's slots.
  void savePenPreset(CanvasTool tool, int slot, PenPreset preset) {
    if (slot < 0 || slot > 2) return;
    final next = List<PenPreset?>.from(state.presetsFor(tool));
    while (next.length < 3) {
      next.add(null);
    }
    next[slot] = preset;
    state = state.copyWith(toolPresets: {
      ...state.toolPresets,
      tool.name: next,
    });
    _persist();
  }

  void clearPenPreset(CanvasTool tool, int slot) {
    if (slot < 0 || slot > 2) return;
    final next = List<PenPreset?>.from(state.presetsFor(tool));
    while (next.length < 3) {
      next.add(null);
    }
    next[slot] = null;
    state = state.copyWith(toolPresets: {
      ...state.toolPresets,
      tool.name: next,
    });
    _persist();
  }

  void toggleFavorite(String notebookId) {
    final next = Set<String>.from(state.favoriteNotebookIds);
    if (next.contains(notebookId)) {
      next.remove(notebookId);
    } else {
      next.add(notebookId);
    }
    state = state.copyWith(favoriteNotebookIds: next);
    _persist();
  }

  void markOpened(String notebookId) {
    final next = Map<String, DateTime>.from(state.lastOpenedAt);
    next[notebookId] = DateTime.now();
    state = state.copyWith(lastOpenedAt: next);
    _persist();
  }

  void setSortMode(LibrarySortMode mode) {
    state = state.copyWith(sortMode: mode);
    _persist();
  }

  void setLibraryGridView(bool v) {
    if (state.libraryGridView == v) return;
    state = state.copyWith(libraryGridView: v);
    _persist();
  }

  void setMouseDraws(bool v) {
    state = state.copyWith(mouseDraws: v);
    _persist();
  }

  /// An explicit choice: auto switching never touches it again.
  void setStylusOnlyDrawing(bool v) {
    // Whoever sets it knows it: no more hints.
    state = state.copyWith(
        stylusOnlyDrawing: v, fingerPanHints: AppSettings.maxFingerPanHints);
    _persist();
  }

  /// A stylus event in the editor. True when this flipped fingers from
  /// drawing to panning (first stylus, finger drawing not chosen).
  bool noteStylusSeen() {
    if (state.stylusSeen) return false;
    final before = state.fingerPans;
    state = state.copyWith(stylusSeen: true);
    _persist();
    return !before && state.fingerPans;
  }

  void countFingerPanHint() {
    state = state.copyWith(fingerPanHints: state.fingerPanHints + 1);
    _persist();
  }

  void setRecognizeHintSeen() {
    if (state.recognizeHintSeen) return;
    state = state.copyWith(recognizeHintSeen: true);
    _persist();
  }

  void setPressureWidth(bool v) {
    state = state.copyWith(pressureWidth: v);
    _persist();
  }

  void setSpeedWidth(bool v) {
    state = state.copyWith(speedWidth: v);
    _persist();
  }

  void setStrokeContinuation(bool v) {
    state = state.copyWith(strokeContinuation: v);
    _persist();
  }

  void setPenButton({required bool upper, required PenButtonAction action}) {
    state = upper
        ? state.copyWith(penUpperButton: action)
        : state.copyWith(penLowerButton: action);
    _persist();
  }

  void noteGesturePen(GesturePen pen) {
    if (state.gesturePen == pen) return;
    state = state.copyWith(gesturePen: pen);
    _persist();
  }

  void setPenGesture(PenGesture gesture, PenGestureAction action) {
    state = state.copyWith(penGestures: {...state.penGestures, gesture: action});
    _persist();
  }

  void setPencilDoubleTap(bool v) {
    state = state.copyWith(pencilDoubleTap: v);
    _persist();
  }

  void setFillRecognizedShapes(bool v) {
    state = state.copyWith(fillRecognizedShapes: v);
    _persist();
  }

  /// An editor session added content to a notebook (counted once per session).
  void noteContentSession() {
    state = state.copyWith(contentSessions: state.contentSessions + 1);
    _persist();
  }

  /// [forever] after the sponsor page was opened; otherwise "not now".
  /// A second "Not now" or opening the sponsor page ends the asking.
  void dismissSupportNudge({bool forever = false}) {
    final again = state.supportNudgeDismissedAt != null;
    state = state.copyWith(
        supportNudgeDismissedAt: forever || again
            ? -1
            : DateTime.now().millisecondsSinceEpoch);
    _persist();
  }

  void dismissBackupNudge() {
    state = state.copyWith(
        backupNudgeDismissedAt: DateTime.now().millisecondsSinceEpoch);
    _persist();
  }

  void setHandHintSeen() {
    if (state.handHintSeen) return;
    state = state.copyWith(handHintSeen: true);
    _persist();
  }

  void setTapUndo(bool v) {
    state = state.copyWith(tapUndo: v);
    _persist();
  }

  void setLaserInDock(bool v) {
    state = state.copyWith(laserInDock: v);
    _persist();
  }

  void setDarkPage(bool v) {
    state = state.copyWith(darkPage: v);
    _persist();
  }

  void setModuleEnabled(String id, bool enabled) {
    final next = {...state.disabledModules};
    enabled ? next.remove(id) : next.add(id);
    state = state.copyWith(disabledModules: next);
    _persist();
  }

  /// Switches which remote new syncs talk to. Null goes back to local-only.
  void setSyncBackend(String? backend) {
    state = state.copyWith(
        syncBackend: backend, clearSyncBackend: backend == null);
    _persist();
  }

  void setLastTool(String toolName) {
    if (state.lastTool == toolName) return;
    state = state.copyWith(lastTool: toolName);
    _persist();
  }

  void setPageRail(bool v) {
    state = state.copyWith(pageRail: v);
    _persist();
  }

  void setFavoritesFirst(bool v) {
    state = state.copyWith(favoritesFirst: v);
    _persist();
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    _persist();
  }

  /// An explicit look; [themeMode] is kept in step for older builds.
  void setThemeChoice(ThemeChoice choice) {
    state = state.copyWith(
      themeChoice: choice,
      themeMode: switch (choice) {
        ThemeChoice.dark => ThemeMode.dark,
        ThemeChoice.light => ThemeMode.light,
        ThemeChoice.paper => ThemeMode.system,
      },
    );
    _persist();
  }

  void setEinkSetting(EinkSetting v) {
    state = state.copyWith(einkSetting: v);
    _persist();
  }

  /// 'system' to follow the OS locale, or a supported code ('it'/'en'/'es').
  void setLocaleCode(String code) {
    state = state.copyWith(localeCode: code);
    _persist();
  }

  /// Park the tool dock on [edge] (`left`/`right`/`top`/`bottom`) at the
  /// 0..1 [align] position along that edge. Called when the user finishes
  /// dragging the dock to a new spot.
  void setToolDock(String edge, double align) {
    state = state.copyWith(
        toolDock: ToolDockConfig(edge: edge, align: align.clamp(0.0, 1.0)));
    _persist();
  }

  /// Clean up entries for deleted notebooks.
  void purgeNotebook(String notebookId) {
    final favs = Set<String>.from(state.favoriteNotebookIds)..remove(notebookId);
    final opened = Map<String, DateTime>.from(state.lastOpenedAt)..remove(notebookId);
    final doc = state.folderDoc.withAssignment(notebookId, null, _nowMs());
    state = state.copyWith(
      favoriteNotebookIds: favs,
      lastOpenedAt: opened,
      folderDoc: doc,
      folderDirty: state.folderDirty || !identical(doc, state.folderDoc),
    );
    _persist();
  }

  void _editFolders(FolderDoc Function(FolderDoc doc, int now) edit) {
    final doc = edit(state.folderDoc, _nowMs());
    if (identical(doc, state.folderDoc)) return;
    state = state.copyWith(folderDoc: doc, folderDirty: true);
    _persist();
  }

  void createFolder(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _editFolders((d, now) =>
        d.withFolderCreated(const Uuid().v4(), trimmed, now));
  }

  void renameFolder(String folderId, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _editFolders((d, now) => d.withFolderRenamed(folderId, trimmed, now));
  }

  /// Deletes the folder; its notebooks stay in the library, unfiled.
  void deleteFolder(String folderId) =>
      _editFolders((d, now) => d.withFolderDeleted(folderId, now));

  /// Assigns [notebookId] to [folderId], or unfiles it when null.
  void setNotebookFolder(String notebookId, String? folderId) => _editFolders(
      (d, now) => d.withAssignment(notebookId, folderId, now));

  /// Adopts the outcome of a folder sync. Edits made while it ran are merged
  /// back in, and stay dirty if the synced document does not contain them.
  Future<void> applyFolderSync(FolderDoc synced, String? remoteVersion) async {
    await ready;
    final merged = mergeFolderDocs(state.folderDoc, synced, nowMs: _nowMs());
    state = state.copyWith(
      folderDoc: merged.sameContent(state.folderDoc) ? null : merged,
      folderDirty: !merged.sameContent(synced),
      folderRemoteVersion: remoteVersion,
      clearFolderRemoteVersion: remoteVersion == null,
    );
    await _persist();
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>((ref) {
  return AppSettingsNotifier();
});
