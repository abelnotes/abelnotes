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
  static const String appVersion = '0.40.2';
  static const int appBuildNumber = 112;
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

  /// F-Droid build: no Google libraries, Drive signs in through the browser.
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
  /// Longer timeout for downloading the root .abelnote ZIP — these can be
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

  /// Notebook files: exports, the desktop file association, the local
  /// store, the trash and the remote all use it.
  static const String fileExtension = '.abelnote';
  static const String storageExtension = fileExtension;

  /// What [storageExtension] was before 0.37.7. Files still called so, here
  /// or on the server, are renamed on sight; nothing else reads them.
  static const String legacyStorageExtension = '.ncnote';

  /// [path] with a legacy storage extension swapped for [storageExtension].
  static String toStorageName(String path) =>
      path.toLowerCase().endsWith(legacyStorageExtension)
          ? path.substring(0, path.length - legacyStorageExtension.length) +
              storageExtension
          : path;

  /// [path] without its notebook extension.
  static String notebookStem(String path) =>
      path.toLowerCase().endsWith(storageExtension)
          ? path.substring(0, path.length - storageExtension.length)
          : path;

  /// True while the library is end-to-end encrypted: new notebooks get a
  /// server name that is their id alone, so titles never reach the server.
  /// Set by remoteStoreProvider (lib/core/e2e/README.md).
  static bool opaqueRemoteNames = false;

  /// Folder of PDFs the user shared with a public link: readable by design,
  /// so encryption leaves it alone (moving a file breaks its link).
  static const String sharedDirName = 'shared';

  /// Server path a new notebook syncs to: `<title>_<id>` as always, or
  /// just `<id>` in an encrypted library.
  static String remoteNotebookPath(String title, String id) {
    if (opaqueRemoteNames) return '$defaultRemotePath$id$storageExtension';
    final safeName = title
        .replaceAll(RegExp(r'[^\w\s\-]'), '')
        .replaceAll(RegExp(r'\s+'), '_')
        .toLowerCase();
    return '$defaultRemotePath${safeName}_$id$storageExtension';
  }

  /// Whether [path] names a notebook archive.
  static bool isNotebookPath(String path) =>
      path.toLowerCase().endsWith(fileExtension);
  static const String metadataFile = 'metadata.json';
  static const String documentFile = 'document.json';

  /// Per-device pull baselines in a store folder; never leaves this disk.
  static const String syncBaselineFile = '.sync_baseline.json';
  static const String pagesDir = 'pages';

  /// Pages as the server last had them, while this device owes edits to them.
  static const String pageBasesDir = 'bases';
  static const String assetsDir = 'assets';
  static const String thumbnailsDir = 'thumbnails';
  static const int formatVersion = 1;

  /// Write pages in the binary form (see encodePageBytes). Off by default
  /// until every supported release reads it: an older app would take a binary
  /// page for a corrupt one.
  static const bool writeBinaryPages =
      bool.fromEnvironment('ABEL_BINARY_PAGES');

  // ── Database ──
  static const String dbName = 'abelnotes.db';
  /// 2: notebooks.local_only — per-notebook opt-out from syncing.
  /// 3: notebooks.download_skipped — per-device opt-out from downloading.
  /// 5: page_text — full-text search index, rebuilt from the stores.
  /// 7: page_text.guess.
  static const int dbVersion = 7;

  // ── Local storage directory ──
  /// Root folder name under the app documents dir.
  static const String appDirName = 'AbelNotes';
}
