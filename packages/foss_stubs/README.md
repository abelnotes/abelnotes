# FOSS dependency overrides

Used only by `tool/build_foss.sh` (the F-Droid / IzzyOnDroid build). The
script writes a `pubspec_overrides.yaml` that points these package names at the
directories here, builds, and removes it again. Normal builds never see them.

| Package | Why it is replaced | What the replacement does |
| --- | --- | --- |
| `google_sign_in` | Pulls Google Play Services (`com.google.android.gms`) into the APK. | Same Dart API surface the app calls (`lib/core/services/native_google_auth.dart`); every sign-in fails with `uiUnavailable`, silent checks return "not signed in". The FOSS build signs in to Google Drive through the browser instead (`useNativeGoogleSignIn`), so this path is never reached by the user. |
| `in_app_review` | Pulls the Play Core review library. | `isAvailable()` is false, the rest does nothing. The review prompt is off anyway outside `ABEL_DIST=play`. |
| `in_app_update` | Pulls the Play Core update library. | No update is ever available. The "update to continue" screen is off anyway outside `ABEL_DIST=play`. |
| `pdfium_dart` | Its build hook downloads a prebuilt PDFium from GitHub at build time. | Unmodified `lib/` of pdfium_dart 0.2.5 (MIT, see `LICENSE`), with a build hook that copies `libpdfium.so` from `hooks.user_defines.pdfium_dart.prebuilt_dir` and fails with a clear message when it is missing. It never touches the network. |

The stubs keep the upstream version numbers so the resolved graph stays the
same as in a normal build. When upstream changes the API the app uses, the
FOSS build stops compiling: update the stub to match.

Layout expected by the pdfium hook: `<prebuilt_dir>/<abi>/libpdfium.so` for
Android (`arm64-v8a`, `armeabi-v7a`, `x86_64`, `x86`), `<os>-<arch>/<lib>`
elsewhere. `tool/foss/build_pdfium.sh` produces the Android layout.
