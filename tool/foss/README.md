# FOSS Android build

A build for F-Droid and IzzyOnDroid: no proprietary Google libraries and no
prebuilt binaries fetched during the build.

## Distribution flag

`--dart-define=ABEL_DIST=<value>`, read in `lib/config/app_config.dart` and,
for the Android manifest and signing, in `android/app/build.gradle.kts`:

| Value | Build | Differences |
| --- | --- | --- |
| (empty) | GitHub APK, desktop, web | current behaviour |
| `play` | Google Play AAB | in-app review request, "Rate on Google Play" in Settings > About |
| `foss` | F-Droid / IzzyOnDroid APK | Google Drive signs in through the browser, and is shown only when the build has an OAuth client (below); Google libraries replaced by stubs; unsigned release APK; image_picker's Play services hint removed from the manifest |

## What the FOSS build changes

`tool/build_foss.sh [all|prepare|build]`. `prepare` changes the tree and
fetches packages; `build` compiles; `all` (the default) does both and
restores the tree on exit. F-Droid runs `prepare` in `prebuild`, so the
scanner sees every fetched package, and `build` in `build`.

1. `pubspec_overrides.yaml`: `google_sign_in`, `in_app_review`, `in_app_update` and
   `pdfium_dart` point at `packages/foss_stubs/` (see the README there).
2. A `hooks:` block appended to `pubspec.yaml` (hook settings are read only
   from there):
   - `pdfium_dart.prebuilt_dir`: the PDFium built from source (below).
   - `sqlite3.source: system`: the sqlite3 hook would otherwise download a
     prebuilt `libsqlite3.so`. Android never loads it (the app uses the
     sqflite plugin, i.e. the platform SQLite; FFI SQLite is desktop only),
     so nothing is bundled.
3. `cargokit_options.yaml` with `use_precompiled_binaries: false`: the Rust
   parts of `super_native_extensions` and `irondash_engine_context`
   (clipboard, drag and drop) are compiled from source with rustup's
   `stable` toolchain (cargokit runs `rustup run stable cargo`) instead of
   downloaded. Needs the Android targets added to that toolchain.
   `tool/foss/cargo_fetch.sh` fills the Cargo cache for both crates.
4. Gradle reads `ABEL_DIST` from Flutter's `dart-defines` property. For
   `foss` the release build type merges `android/app/src/foss/AndroidManifest.xml`
   (removes `com.google.android.gms.metadata.ModuleDependencies`, the
   image_picker hint that asks Play services for the backported photo
   picker) and stays unsigned unless `android/key.properties` exists.
   `android/build.gradle.kts` gives plugins without an `ndkVersion` the
   app's (Flutter's) NDK, instead of AGP's default one that the build server
   would otherwise download.

Then `flutter build apk --release --split-per-abi --dart-define=ABEL_DIST=foss`.

```bash
WORK=<scratch> tool/foss/build_pdfium.sh       # fetch + build, all ABIs
PDFIUM_PREBUILT_DIR=<scratch>/out-android tool/build_foss.sh
```

Options: `FOSS_ABIS="x86_64"` to build a subset, `FOSS_NO_NETWORK=1` to run
the build step inside `unshare --map-current-user --net` (proves the build is offline once
`flutter pub get` and the Gradle/Cargo caches are warm). Gradle, Cargo
(`CARGO_NET_OFFLINE`) and the Dart hooks pass offline; the step still fails
inside cargokit, whose build tool reruns `dart pub get` (without `--offline`)
because Gradle and the Rust linker wrapper reach it through two different
path spellings, and its cache key is a listing of that path. F-Droid builds
have network access, so this does not affect them.

## Google Drive

Without Play Services the app signs in the way the desktop builds do: the
browser opens Google's consent page and the answer comes back to a short-lived
server on 127.0.0.1 (loopback + PKCE, `lib/core/services/google_sign_in_desktop.dart`).
`build_foss.sh` takes the client from `GOOGLE_CLIENT_ID` and
`GOOGLE_CLIENT_SECRET`; without them Drive is hidden. It must be of type
"Desktop app" (an Android client can't redirect to loopback), in the same
Cloud project as the others so every build sees the same Drive files, and used
by this build only: the recipe is public, so it has to be replaceable alone.
While the browser is in front a short foreground service (`src/foss/`) keeps
Android from freezing the app, which could not answer the redirect.
The secret of an installed app is not confidential; PKCE protects the sign-in.

## versionCode

`flutter build apk --split-per-abi` gives each APK
`<ABI number> * 1000 + <build number>`, the build number being the `+N` of
`version:` in `pubspec.yaml` (the Play versionCode):

| ABI | versionCode |
| --- | --- |
| armeabi-v7a | 1000 + N |
| arm64-v8a | 2000 + N |
| x86_64 | 4000 + N |

So a 64-bit device prefers arm64-v8a over armeabi-v7a, and the F-Droid
recipe uses `VercodeOperation: [1000 + %c, 2000 + %c, 4000 + %c]`. The scheme
holds while N < 1000; before that, switch to a larger multiplier in the
recipe and in `android/app/build.gradle.kts` together.

## Signing

With no `android/key.properties` a FOSS release APK is unsigned; F-Droid
signs with its own key. The script refuses to run when that file exists
unless `FOSS_RELEASE_SIGNING=1`. For IzzyOnDroid (which takes our signed APK)
or reproducible builds, set `FOSS_SIGN_CMD` to a command that signs the APKs
it is given, e.g. an `apksigner sign --ks ...` wrapper that reads the password
from the keyring.

## Build paths in the binaries

`build_foss.sh build` remaps Rust source paths (`CARGO_ENCODED_RUSTFLAGS`,
which cargokit appends to). `libapp.so` still records the project directory
once (the generated plugin registrant); no flag reaches it, so build anything
meant for distribution from a checkout at a neutral path (F-Droid already
builds in its own `build/<appid>` directory).

## PDFium from source

`build_pdfium.sh [fetch|build|all] [abi...]` builds the library pdfium_dart
0.2.5 loads (pdfium branch `chromium/7811`, the bblanchon/pdfium-binaries
release that version downloads) without depot_tools, gclient hooks, CIPD or
Chromium's toolchain:

- `fetch`: pdfium at a pinned commit, then each needed `DEPS` entry as a
  shallow git checkout at the revision `DEPS` pins (read by parsing `DEPS`).
  Test-only entries (googletest, test_fonts, simdutf, catapult) are sparse
  checkouts of their `*.gn`/`*.gni`/`*.pydeps` files: `gn gen` reads them,
  nothing in them is compiled. ICU's prebuilt data files are deleted; the
  library uses only ICU code. gn itself is checked out at `DEPS`'
  `gn_version`. About 400 MB, under a minute.
- `build`: gn is bootstrapped from source (`build/gen.py` + system ninja and
  C++ compiler); `pdfium_patch.py` applies the pdfium-binaries patches and
  the NDK adjustments below; then `gn gen` + `ninja pdfium` per ABI with the
  NDK's clang (`clang_base_path`, `clang_version`), the NDK linked at
  `third_party/android_toolchain/ndk` (where `config.gni` expects it),
  `use_custom_libcxx=false` and `use_sysroot=false`. A few minutes per ABI.

`pdfium_patch.py` changes, each failing loudly if the hunk moved:

| Change | Why |
| --- | --- |
| `component("pdfium")` to `shared_library` | pdfium-binaries `shared_library.patch` |
| `FPDF_EXPORT` outside component builds | pdfium-binaries `public_headers.patch` |
| drop `hide_all_but_jni_onload` for shared libraries | pdfium-binaries `android/build.patch` |
| `-static-libstdc++`, libc++ symbols not exported | the NDK's clang links `libc++_shared.so` by default and the APK has none; Chromium's own libc++ (`use_custom_libcxx`) needs a newer clang |
| no compiler-rt builtins for Linux host targets | the NDK has none; only nasm (x86_64 libjpeg-turbo SIMD) is built for the host |
| drop `-fno-lifetime-dse`, `-Wa,--crel`, `-fsanitize-ignore-for-ubsan-feature` | flags newer than the NDK's clang 19 |
| `build/config/gclient_args.gni` | normally written by gclient |

gn args beyond pdfium-binaries' (no V8/XFA, no partition alloc, min SDK
23): `use_ml_inliner=false` (needs Chromium's clang), `use_siso=false`,
`icu_copy_icudata_to_root_build_dir=false`.

The result exports the same 421 `FPDF_*` functions as the pdfium-binaries
build and needs only `libc.so`, `libm.so` and `libdl.so`.

To bump pdfium: change `PDFIUM_REV` to the head of the branch the new
pdfium_dart release uses; the `DEPS` revisions follow. If `gn gen` reports
a missing build file, add the entry to `DEPS_GN_ONLY` (test code) or
`DEPS_SRC` (compiled into the library).

## F-Droid recipe

The fdroiddata metadata (one build block per ABI) is kept outside this repo
until it is submitted. Each block:

- `sudo`: `g++ ninja-build rustup` (gn bootstrap, pdfium, cargokit).
- `srclibs`: `flutter@<the Flutter version the release was built with>`.
- `prebuild`: `build_pdfium.sh fetch`, `build_foss.sh prepare`,
  `rustup toolchain install stable --profile minimal --target <rust target>`,
  `cargo_fetch.sh`.
- `build`: `build_pdfium.sh build <abi>` with `ANDROID_NDK_ROOT=$$NDK$$`,
  then `FOSS_ABIS=<abi> build_foss.sh build`.
- `ndk: r28c` (the NDK Flutter's Gradle plugin asks for).

Store text and screenshots for F-Droid are in `fastlane/metadata/android/`,
generated from the Play listing with the Google Drive sentences and the sync
chooser screenshot removed. `changelogs/<versionCode>.txt` needs one file per
ABI versionCode.

## Notes for F-Droid reviewers: model files

`assets/models/` holds on-device recognition models, run by the app's own C
engine (`packages/circuit_engine/`). None is downloaded at run time.

| File | What | Licence | Provenance |
| --- | --- | --- | --- |
| `circuit_detector.ablm` | circuit symbol detector | AGPL-3.0, CC BY 4.0 attribution to CGHD | fine-tuned from Ultralytics `yolo11n` (AGPL-3.0); `ml/circuits/MODEL_CARD.md` |
| `math_ink.ablm` | handwriting to LaTeX | CC BY-SA 4.0 | trained from scratch; `ml/MODEL_CARD.md` |
| `handwriting_text.abnn` + `.json` | handwritten line reader (search) | Apache-2.0 | PP-OCRv6 small text recognition by PaddlePaddle, retrained and output layer reduced |
| `region_router.abnn` | tells text, formulas, circuits and drawings apart | AGPL-3.0, CC BY 4.0 attribution to CGHD | small CNN trained from scratch |
| `page_groups.ablm` | cuts a page into blocks (text, formula, circuit, drawing) for document export | AGPL-3.0 | small graph network trained from scratch |
| `photo_ink.abnn`, `photo_print.abnn`, `photo_sheet.abnn` | photo to ink: ink, printed text and the sheet in a photo | AGPL-3.0 | small CNNs trained from scratch; credits PenGPT (Apache-2.0) |
| `handwriting_lexicon.tsv` | word frequencies (text) | CC BY-SA 4.0 | adapted from FrequencyWords (OpenSubtitles) |

Notices: `assets/licenses/*_NOTICE.txt`, also in the in-app licences page,
and `ACKNOWLEDGMENTS.md`. The circuit detector and formula model cards list
their sha256, which match the shipped files.
The weights cannot be rebuilt from public data and code alone.
