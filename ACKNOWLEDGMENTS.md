# Acknowledgments

This app is built on open-source software. Thank you to every maintainer
and contributor of the projects below.

The complete license text of every package — including all transitive
dependencies — is available in-app via the licenses page (Flutter's
`LicenseRegistry`). This file lists the direct dependencies and the
notable native components.

License audit (last run 2026-07-19, 185 packages from pub.dev):
**no GPL/AGPL/LGPL dependencies** — everything is BSD, MIT, Apache-2.0,
plus one MPL-2.0 native component (file-level copyleft, locally patched —
see below — which MPL-2.0 permits as long as the modified source stays
available, as it does here).

## Framework

| Component | License |
|---|---|
| [Flutter](https://flutter.dev) & Dart SDK (incl. `flutter_localizations`, `sky_engine`) | BSD-3-Clause |

## Runtime dependencies (pub.dev)

| Package | License |
|---|---|
| archive | MIT |
| collection | BSD-3-Clause |
| crypto | BSD-3-Clause |
| csv | MIT |
| cupertino_icons | MIT |
| ffi | BSD-3-Clause |
| file_picker | MIT |
| flutter_math_fork | Apache-2.0 (bundled KaTeX fonts: MIT, © Khan Academy) |
| flutter_riverpod / riverpod_annotation | MIT |
| flutter_secure_storage | BSD-3-Clause |
| flutter_svg | MIT |
| freezed_annotation | MIT |
| http | BSD-3-Clause |
| image | MIT |
| image_picker | BSD-3-Clause |
| intl | BSD-3-Clause |
| json_annotation | BSD-3-Clause |
| markdown | BSD-3-Clause |
| path | BSD-3-Clause |
| path_provider | BSD-3-Clause |
| pdf | Apache-2.0 |
| pdfrx | MIT (bundles PDFium: BSD-3-Clause, © Google / Foxit) |
| receive_sharing_intent | Apache-2.0 |
| share_plus | BSD-3-Clause |
| shared_preferences | BSD-3-Clause |
| sqflite / sqflite_common_ffi | BSD-2-Clause |
| super_clipboard | MIT |
| uuid | MIT |
| vector_math | BSD-3-Clause |
| xml | MIT |
| yaml | MIT |

## Native components

| Component | License | Notes |
|---|---|---|
| [onenote.rs](https://github.com/msiemens/onenote.rs) (`onenote_parser`) | MPL-2.0 | Rust crate powering the OneNote import bridge (`native/onenote_bridge`), vendored at `native/vendor/onenote.rs` with a handful of local patches — see [native/LOCAL_PATCHES.md](native/LOCAL_PATCHES.md) for what changed and why. License text shipped at `assets/licenses/onenote_parser_LICENSE.txt` and registered in the in-app licenses page. |
| Rust bridge transitive crates (serde, base64, flate2, …) | MIT / Apache-2.0 dual | Standard Rust ecosystem licensing. |
| PDFium | BSD-3-Clause | Bundled by `pdfrx` for PDF rendering and text extraction. |
| KaTeX fonts | MIT | Bundled by `flutter_math_fork` for math rendering. |
| [Noto Sans JP](https://github.com/google/fonts/tree/295d98a7a0c17c68f1341eaeea354e7960ea70d3/ofl/notosansjp) | OFL-1.1 | Bundled Japanese fallback and PDF font. The regular TTF is the static 400-weight instance of the upstream variable font. License at `assets/fonts/NotoSansJP-OFL.txt`. |
| Noto fonts (Noto Sans CJK, Noto Color Emoji, other scripts) | OFL-1.1 | Web only: the engine's fallback fonts for glyphs the app font lacks, served from the app (`tool/fetch_web_fonts.sh`), licence at `web/fonts/fallback/OFL.txt`. |

## Circuit recognition

| Component | License | Notes |
|---|---|---|
| [CircuiTikZ](https://github.com/circuitikz/circuitikz) | LPPL-1.3c / GPL-3.0 dual, used under GPL-3.0 | The tidy-up redraws symbols with CircuiTikZ's shapes and proportions, ported to Dart (`lib/features/canvas/data/circuit_recognizer/`). © R. Giannetti, S. Lindner, S. Erhardt, M. Redaelli. Notice shipped at `assets/licenses/circuitikz_NOTICE.txt` and registered in the in-app licenses page. |
| [CGHD](https://zenodo.org/records/15333233) (DFKI) | CC BY 4.0 | Hand-drawn circuit dataset the symbol detector is trained on; see `ml/circuits/MODEL_CARD.md`. |
| [Ultralytics YOLO11](https://github.com/ultralytics/ultralytics) | AGPL-3.0 | The symbol detector was fine-tuned from the `yolo11n` weights. |

The detector model itself (`assets/models/circuit_detector.ablm`) is licensed
AGPL-3.0, with CC BY 4.0 attribution to CGHD. Notice shipped at
`assets/licenses/circuit_detector_NOTICE.txt` and registered in the in-app
licenses page.

## Formula recognition

| Component | License | Notes |
|---|---|---|
| [HWRT](https://zenodo.org/records/50022) (Martin Thoma) | ODbL 1.0 | Handwritten symbols the formula model is trained on, alone and laid out as synthetic expressions; see `ml/MODEL_CARD.md`. |
| [MathWriting](https://github.com/google-research/google-research/tree/master/mathwriting) (Google) | CC BY-SA 4.0 (LaTeX labels) | Only the LaTeX labels, as layouts for the synthetic expressions. No MathWriting ink was used: it is licensed for non-commercial use only. |

The formula model itself (`assets/models/math_ink.ablm`) is licensed
CC BY-SA 4.0. Notice shipped at `assets/licenses/math_ink_NOTICE.txt` and
registered in the in-app licenses page.

Pen pressure on Linux is read directly from the kernel evdev interface
(`/dev/input`) — no external library involved.

## Photo to ink

| Component | License | Notes |
|---|---|---|
| [PenGPT](https://github.com/greydanus/pengpt) (Sam Greydanus) | Apache-2.0 | Generated some of the handwriting used to make the photo to ink models; see `lib/features/canvas/data/photo_ink/README.md`. Its weights and data are not included. |

The photo to ink models (`assets/models/photo_ink.abnn`, `photo_print.abnn`,
`photo_sheet.abnn`) are licensed AGPL-3.0. Notice shipped at
`assets/licenses/photo_ink_NOTICE.txt` and registered in the in-app licenses
page.

## Third-party marks

Shown on the onboarding screen so the two sync choices are recognisable
before they are tapped. Trademarks of their owners, used to identify the
service each option connects to; no endorsement is implied.

| Mark | Source | Terms |
|---|---|---|
| Google Drive (`assets/branding/google-drive.png`) | Google's product icon set (`gstatic.com/images/branding/product`) | Official artwork, shipped unmodified. The product logo, not the "G" sign-in mark: the card names a destination, not a sign-in method. Never tinted for dark mode. |
| Nextcloud logo (`assets/branding/nextcloud.png`) | [nextcloud/server](https://github.com/nextcloud/server) (`core/img/logo/logo.svg`) | Rasterised from the official SVG in the Nextcloud brand blue (`#0082C9`); shape unaltered. |

## Development-only dependencies

`flutter_test`, `flutter_lints`, `build_runner`, `freezed`,
`json_serializable`, `riverpod_generator`, `flutter_launcher_icons` —
BSD/MIT licensed, not distributed with the app.
