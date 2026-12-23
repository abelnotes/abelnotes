#!/usr/bin/env bash
# FOSS Android build (F-Droid / IzzyOnDroid): no Google Play Services, no
# prebuilt downloads. See tool/foss/README.md.
#
# Usage: tool/build_foss.sh [all|prepare|build]
#   all (default)  prepare + build, then restore the tree
#   prepare        write the FOSS overrides and fetch packages, keep them
#   build          build a prepared tree (F-Droid runs prepare in prebuild)
# Env:
#   PDFIUM_PREBUILT_DIR  required, dir with <abi>/libpdfium.so (tool/foss/build_pdfium.sh)
#   FOSS_ABIS            default "arm64-v8a armeabi-v7a x86_64"
#   FOSS_NO_NETWORK=1    run the build step without network (unshare --net)
#   FOSS_SIGN_CMD        optional, run as "$FOSS_SIGN_CMD <apk>..." after the build
#   GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET  optional "Desktop app" OAuth client: turns Drive on
#   FOSS_RELEASE_SIGNING=1  allow android/key.properties (gradle release signing)
set -euo pipefail

MODE=${1:-all}
case "$MODE" in all|prepare|build) ;; *) echo "unknown mode $MODE" >&2; exit 2 ;; esac

cd "$(dirname "$0")/.."
ROOT=$PWD

read -r -a ABIS <<< "${FOSS_ABIS:-arm64-v8a armeabi-v7a x86_64}"
platforms=()
for abi in "${ABIS[@]}"; do
  case "$abi" in
    arm64-v8a) platforms+=(android-arm64) ;;
    armeabi-v7a) platforms+=(android-arm) ;;
    x86_64) platforms+=(android-x64) ;;
    *) echo "unsupported ABI $abi" >&2; exit 2 ;;
  esac
done

prepare() {
  : "${PDFIUM_PREBUILT_DIR:?set PDFIUM_PREBUILT_DIR (see tool/foss/README.md)}"
  mkdir -p "$PDFIUM_PREBUILT_DIR"
  local pdfium_dir
  pdfium_dir=$(cd "$PDFIUM_PREBUILT_DIR" && pwd)
  for f in pubspec_overrides.yaml cargokit_options.yaml; do
    [ -e "$f" ] && { echo "$f already exists, refusing to overwrite" >&2; exit 1; }
  done

  cat > pubspec_overrides.yaml <<'EOF'
dependency_overrides:
  google_sign_in:
    path: packages/foss_stubs/google_sign_in
  in_app_review:
    path: packages/foss_stubs/in_app_review
  in_app_update:
    path: packages/foss_stubs/in_app_update
  pdfium_dart:
    path: packages/foss_stubs/pdfium_dart
EOF

  # Hook settings live only in pubspec.yaml.
  cat >> pubspec.yaml <<EOF

hooks:
  user_defines:
    pdfium_dart:
      prebuilt_dir: $pdfium_dir
    sqlite3:
      source: system
EOF

  echo "use_precompiled_binaries: false" > cargokit_options.yaml
  flutter pub get
}

build() {
  for abi in "${ABIS[@]}"; do
    [ -f "$PDFIUM_PREBUILT_DIR/$abi/libpdfium.so" ] || {
      echo "missing $PDFIUM_PREBUILT_DIR/$abi/libpdfium.so" >&2; exit 1; }
  done
  if [ -f android/key.properties ] && [ "${FOSS_RELEASE_SIGNING:-}" != 1 ]; then
    echo "android/key.properties present: set FOSS_RELEASE_SIGNING=1 to sign" \
         "with it, or move it away for an unsigned (debug-signed) build." >&2
    exit 1
  fi

  # Keep build-machine paths out of the Rust libraries (cargokit appends to
  # the encoded form). libapp.so still records $ROOT: build from a neutral path.
  if [ -z "${CARGO_ENCODED_RUSTFLAGS:-}" ]; then
    local US=$'\x1f' pub=${PUB_CACHE:-$HOME/.pub-cache} cargo=${CARGO_HOME:-$HOME/.cargo}
    export CARGO_ENCODED_RUSTFLAGS="--remap-path-prefix=$ROOT=/abelnotes${US}--remap-path-prefix=$cargo=/cargo${US}--remap-path-prefix=$pub=/pub-cache${US}--remap-path-prefix=$HOME=/user"
  fi

  local cmd=(flutter build apk --release --split-per-abi --no-pub
    --target-platform "$(IFS=,; echo "${platforms[*]}")"
    --dart-define=ABEL_DIST=foss
    --dart-define=ABEL_SPONSOR_LINK=true
    --dart-define=GIT_COMMIT="$(git rev-parse HEAD 2>/dev/null || echo unknown)")

  if [ -n "${GOOGLE_CLIENT_ID:-}" ]; then
    cmd+=(--dart-define=GOOGLE_CLIENT_ID="$GOOGLE_CLIENT_ID"
      --dart-define=GOOGLE_CLIENT_SECRET="${GOOGLE_CLIENT_SECRET:-}")
  fi

  if [ "${FOSS_NO_NETWORK:-}" = 1 ]; then
    # New net namespace with only loopback (Gradle needs it), back as our uid.
    CARGO_NET_OFFLINE=true unshare --map-root-user --net bash -c \
      'ip link set lo up && exec unshare --map-user="$0" --map-group="$1" -- "${@:2}"' \
      "$(id -u)" "$(id -g)" "${cmd[@]}"
  else
    "${cmd[@]}"
  fi

  local apks=()
  for abi in "${ABIS[@]}"; do
    apks+=("build/app/outputs/flutter-apk/app-$abi-release.apk")
  done
  if [ -n "${FOSS_SIGN_CMD:-}" ]; then
    $FOSS_SIGN_CMD "${apks[@]}"
  fi
  printf 'built %s\n' "${apks[@]}"
}

case "$MODE" in
  prepare) prepare ;;
  build) build ;;
  all)
    BACKUP=$(mktemp -d)
    cp pubspec.yaml pubspec.lock "$BACKUP/"
    restore() {
      cp "$BACKUP/pubspec.yaml" "$BACKUP/pubspec.lock" "$ROOT/"
      rm -f "$ROOT/pubspec_overrides.yaml" "$ROOT/cargokit_options.yaml"
      rm -rf "$BACKUP"
      (cd "$ROOT" && flutter pub get --offline >/dev/null 2>&1) || true
    }
    trap restore EXIT
    prepare
    build
    ;;
esac
