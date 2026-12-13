/// Configurazione centralizzata dell'app AbelNotes.
class AppConfig {
  // ── App Version ──
  //
  // Must be kept in sync with the `version:` line in pubspec.yaml;
  // `test/app_version_test.dart` fails the build if they drift, so this is
  // checked rather than remembered. Reading Flutter's generated version.json
  // instead does NOT work: that asset only exists on Android, iOS, macOS and
  // web, so on Windows and Linux the read fails and the version silently
  // reads 0.0.0+0 — which is what shipped in the first MSIX.
  //
  // Patch every commit that only fixes bugs; minor for visible feature work.
  // The build number after "+" is the absolute counter — never resets when
  // the semver bumps.
  static const String appVersion = '0.39.0';
  static const int appBuildNumber = 83;
  static String get fullVersion => '$appVersion+$appBuildNumber';

  /// Short git commit the binary was built from, injected at build time via
  /// `--dart-define=GIT_COMMIT=...` (CI passes the full github.sha; see
  /// .github/workflows/build.yml). Truncated here rather than in the
  /// workflow so the same syntax works on both bash and PowerShell runners.
  /// Local builds without the define show 'dev'. Shown in About and
  /// prefixed to the crash log so a pasted log always identifies the build.
  static String get gitCommit {
    const raw = String.fromEnvironment('GIT_COMMIT', defaultValue: 'dev');
    return raw.length > 7 ? raw.substring(0, 7) : raw;
  }

  /// Distribution channel from `--dart-define=ABEL_DIST=play|foss`; empty for
  /// direct and desktop builds. Read only here, see tool/foss/README.md.
  static const String dist = String.fromEnvironment('ABEL_DIST');

  /// Google Play build: in-app review and the store listing link.
  static const bool isPlayBuild = dist == 'play';

  /// F-Droid / IzzyOnDroid build: no Google services, so no Drive.
  static const bool isFossBuild = dist == 'foss';

  // ── WebDAV / Nextcloud ──
  /// The app was renamed HandWriter → AbelNotes; this used to be
  /// '/HandWriter/'. Existing installs' locally-stored `remote_path` rows
  /// still have the old prefix baked in from when each notebook was
  /// registered — [FileService._migrateRemotePathPrefix] rewrites them to
  /// this value on next launch. The *server-side* folder must be renamed
  /// to match (not recreated — an actual rename so existing files move
  /// with it), otherwise sync starts looking in a folder that doesn't
  /// exist and either fails or silently creates a new empty one.
  static const String legacyRemotePath = '/HandWriter/';
  static const String defaultRemotePath = '/AbelNotes/';
  static const int webdavTimeoutSeconds = 120;
  /// Shorter timeout for lightweight delta operations (page JSON, metadata).
  static const int webdavDeltaTimeoutSeconds = 30;
  /// Longer timeout for downloading the root .ncnote ZIP — these can be
  /// 60+ MB on a heavy notebook (e.g. Automotive with ~200 PDF page assets)
  /// and a 120 s overall deadline kills the request before the body is
  /// fully streamed in over a Tailscale link.  10 minutes covers the worst
  /// realistic case (≈100 KB/s sustained).
  static const int webdavLargeDownloadTimeoutSeconds = 600;

  // ── Delta Sync ──
  /// How often the canvas checks for remote page changes from other devices.
  /// Tuned to 2 s so a stroke made on PC surfaces on iPad in ~3-4 s on a
  /// Tailscale HTTPS link. Actual network load stays low because most polls
  /// short-circuit on the cached meta ETag (HEAD only, no body).
  static const Duration deltaPullInterval = Duration(seconds: 2);
  /// Random jitter added to each poll so multiple devices don't all PROPFIND
  /// the server on the same 2 s beat. Prevents thundering-herd on the
  /// Nextcloud side when user has PC + iPad + phone all open.
  static const Duration deltaPullJitter = Duration(milliseconds: 600);
  /// Remote sub-folder that holds exploded per-page files for each notebook.
  static const String deltaSyncDir = '_delta/';

  // ── Canvas ──
  // 1.5 is the user-preferred fine handwriting default (matches a
  // 0.5 mm fineliner at typical writing zoom). Tool-specific widths
  // are remembered separately in CanvasNotifier and persisted in
  // SharedPreferences, so each tool keeps its last chosen size across
  // restarts.
  static const double defaultStrokeWidth = 1.5;
  static const double defaultPageWidth = 595.0; // A4 in punti (72dpi)
  static const double defaultPageHeight = 842.0;

  // ── Infinite / scratch canvas ──
  // Free-sketch notebooks use one big square "page" instead of an A4
  // sheet. Large-but-bounded (no A4 border/shadow painted) so it reads
  // as an infinite whiteboard for quick sketches without needing a
  // dynamic-grow codepath. Identified by `metadata.paperType == 'infinite'`.
  static const String infinitePaperType = 'infinite';
  static const double scratchPageSize = 6000.0;

  // ── File Format ──
  //
  // Three names for what is the same ZIP, because they have different
  // lifetimes:
  //
  //  * [fileExtension] is what the USER sees — exports and the desktop file
  //    association. Renamed with the app.
  //  * [legacyFileExtension] is what those files were called before the
  //    rename. Still accepted on open/import: it names exports already in the
  //    wild and notebooks synced by devices that haven't updated.
  //  * [storageExtension] names files inside the local store, the trash and
  //    the remote. Renamed after the user-facing one: builds since 0.37.4
  //    already list both spellings on the remote, and older files are
  //    renamed on sight (locally at startup, remotely during library sync).
  static const String fileExtension = '.abelnote';
  static const String legacyFileExtension = '.ncnote';
  static const String storageExtension = '.abelnote';
  static const String legacyStorageExtension = '.ncnote';

  /// [path] with a legacy storage extension swapped for [storageExtension];
  /// any other path comes back unchanged.
  static String toStorageName(String path) =>
      path.toLowerCase().endsWith(legacyStorageExtension)
          ? path.substring(0, path.length - legacyStorageExtension.length) +
              storageExtension
          : path;

  /// [path] without its notebook extension, so both spellings of one
  /// notebook compare equal.
  static String notebookStem(String path) {
    final lower = path.toLowerCase();
    for (final ext in const [storageExtension, legacyStorageExtension]) {
      if (lower.endsWith(ext)) return path.substring(0, path.length - ext.length);
    }
    return path;
  }

  /// Whether [path] names a notebook archive, in either the current or the
  /// pre-rename spelling.
  static bool isNotebookPath(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith(fileExtension) || lower.endsWith(legacyFileExtension);
  }
  static const String metadataFile = 'metadata.json';
  static const String documentFile = 'document.json';

  /// Per-device pull baselines in a store folder; never leaves this disk.
  static const String syncBaselineFile = '.sync_baseline.json';
  static const String pagesDir = 'pages';
  static const String assetsDir = 'assets';
  static const String thumbnailsDir = 'thumbnails';
  static const int formatVersion = 1;

  /// Write pages in the binary form (see encodePageBytes). Off until every
  /// supported release reads it: an older app would take a binary page for
  /// a corrupt one.
  static const bool writeBinaryPages = false;

  // ── Database ──
  static const String dbName = 'abelnotes.db';
  /// 2: notebooks.local_only — per-notebook opt-out from syncing.
  /// 3: notebooks.download_skipped — per-device opt-out from downloading.
  /// 5: page_text — full-text search index, rebuilt from the stores.
  static const int dbVersion = 6;

  // ── Local storage directory ──
  /// Root folder name under the app documents dir.
  static const String appDirName = 'AbelNotes';
}
