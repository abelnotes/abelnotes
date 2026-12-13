#!/usr/bin/env bash
# Builds libpdfium.so for Android from source with the NDK's clang, gn built
# from source and plain git checkouts (no depot_tools, CIPD or Chromium
# toolchain downloads). Same branch, patches and args as bblanchon/pdfium-binaries
# chromium/7811, the release pdfium_dart 0.2.5 expects. See tool/foss/README.md.
#
# Usage: tool/foss/build_pdfium.sh [fetch|build|all] [abi...]
#        (default: all arm64-v8a armeabi-v7a x86_64)
# Env:   WORK     checkout dir (about 1.5 GB)
#        OUT      default $WORK/out-android, gets <abi>/libpdfium.so
#        ANDROID_NDK_ROOT (or ANDROID_NDK_HOME / ANDROID_NDK)  NDK r28c
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)

PDFIUM_URL=https://pdfium.googlesource.com/pdfium.git
PDFIUM_REV=9e5d491ff73630b6a423689698290650050e7b3f # branch chromium/7811
GN_URL=https://gn.googlesource.com/gn
# DEPS entries checked out at the revisions pinned in pdfium's DEPS.
DEPS_SRC=(
  build buildtools
  third_party/abseil-cpp third_party/fast_float/src third_party/freetype/src
  third_party/icu third_party/libjpeg_turbo third_party/libpng
  third_party/zlib third_party/cpu_features/src third_party/nasm
  third_party/harfbuzz/src
)
# Only referenced by test targets: gn gen reads their build files, nothing
# in them is compiled, so only *.gn/*.gni/*.pydeps are checked out.
DEPS_GN_ONLY=(
  third_party/googletest/src third_party/test_fonts third_party/simdutf
  third_party/catapult
)

MODE=all
case "${1:-}" in fetch|build|all) MODE=$1; shift ;; esac
ABIS=("$@")
[ ${#ABIS[@]} -eq 0 ] && ABIS=(arm64-v8a armeabi-v7a x86_64)

WORK=${WORK:?set WORK to a scratch directory}
OUT=${OUT:-$WORK/out-android}
mkdir -p "$WORK"
WORK=$(cd "$WORK" && pwd)
SRC=$WORK/pdfium

# Shallow checkout of one commit; skipped when already there.
checkout() { # dir url rev [gn-only]
  if [ "$(git -C "$1" rev-parse HEAD 2>/dev/null)" != "$3" ]; then
    rm -rf "$1"
    git init -q "$1"
    if [ -n "${4:-}" ]; then
      git -C "$1" sparse-checkout set --no-cone '*.gn' '*.gni' '*.pydeps'
      git -C "$1" fetch -q --depth 1 --filter=blob:none "$2" "$3"
    else
      git -C "$1" fetch -q --depth 1 "$2" "$3"
    fi
    git -C "$1" checkout -q FETCH_HEAD
  fi
}

# Prints "path url rev" for the wanted DEPS entries and the gn revision.
read_deps() {
  python3 -I -W ignore - "$SRC/DEPS" "${DEPS_SRC[@]}" -- "${DEPS_GN_ONLY[@]}" <<'EOF'
import sys
scope = {"Str": str, "Var": lambda k: scope["vars"][k]}
exec(open(sys.argv[1]).read(), scope)
kind = "src"
for path in sys.argv[2:]:
    if path == "--":
        kind = "gn-only"
        continue
    dep = scope["deps"][path]
    url = dep["url"] if isinstance(dep, dict) else dep
    repo, rev = url.rsplit("@", 1)
    print(path, repo, rev, kind)
print("gn", "-", scope["vars"]["gn_version"].split(":", 1)[1], "src")
EOF
}

fetch() {
  checkout "$SRC" "$PDFIUM_URL" "$PDFIUM_REV"
  read_deps | while read -r path url rev kind; do
    if [ "$path" = gn ]; then
      checkout "$WORK/gn" "$GN_URL" "$rev"
    else
      checkout "$SRC/$path" "$url" "$rev" "${kind#src}"
    fi
  done
  # Prebuilt data, test files and Cargo manifests of Rust code this build
  # does not use: none of it goes into libpdfium.so (F-Droid's scanner).
  (cd "$SRC" && rm -rf testing/resources \
    third_party/icu/{android,cast,chromecast_video,common,flutter,ios} \
    third_party/icu/source/test \
    third_party/abseil-cpp/absl/time/internal/cctz/testdata \
    third_party/harfbuzz/src/{test,perf} third_party/harfbuzz/src/src/rust \
    third_party/harfbuzz/src/src/wasm/rust third_party/harfbuzz/src/src/wasm/sample \
    third_party/zlib/google/test \
    build/android/tests build/android/java/test build/android/*.apk \
    build/android/stacktrace/*.jar core/fxge/skrifa/Cargo.toml)
}

build_gn() {
  [ -x "$WORK/gn/out/gn" ] && return
  # gen.py defaults to clang++; F-Droid's build server has only g++.
  local cxx=${CXX:-$(command -v clang++ || command -v g++)}
  (cd "$WORK/gn" && CXX=$cxx python3 build/gen.py --no-last-commit-position --allow-warnings)
  printf '#define LAST_COMMIT_POSITION_NUM 0\n#define LAST_COMMIT_POSITION "%s"\n' \
    "$(git -C "$WORK/gn" rev-parse --short=8 HEAD)" > "$WORK/gn/out/last_commit_position.h"
  ninja -C "$WORK/gn/out" gn
}

build() {
  NDK=${ANDROID_NDK_ROOT:-${ANDROID_NDK_HOME:-${ANDROID_NDK:?set ANDROID_NDK_ROOT}}}
  NDK=$(cd "$NDK" && pwd)
  LLVM=$NDK/toolchains/llvm/prebuilt/linux-x86_64
  CLANG_VER=$(basename "$(ls -d "$LLVM"/lib/clang/*/ | head -1)")
  python3 -I "$HERE/pdfium_patch.py" "$SRC"
  build_gn
  # build/config/android/config.gni hardcodes this path (CIPD in gclient).
  mkdir -p "$SRC/third_party/android_toolchain"
  ln -sfn "$NDK" "$SRC/third_party/android_toolchain/ndk"
  for abi in "${ABIS[@]}"; do
    case "$abi" in
      arm64-v8a) cpu=arm64 ;;
      armeabi-v7a) cpu=arm ;;
      x86_64) cpu=x64 ;;
      *) echo "unknown ABI $abi" >&2; exit 2 ;;
    esac
    b=$SRC/out/android-$cpu
    mkdir -p "$b"
    cat > "$b/args.gn" <<EOF
clang_base_path = "$LLVM"
clang_version = "$CLANG_VER"
clang_use_chrome_plugins = false
default_min_sdk_version = 23
icu_copy_icudata_to_root_build_dir = false
is_clang = true
is_component_build = false
is_debug = false
pdf_enable_v8 = false
pdf_enable_xfa = false
pdf_is_standalone = true
pdf_use_partition_alloc = false
target_cpu = "$cpu"
target_os = "android"
treat_warnings_as_errors = false
use_custom_libcxx = false
use_custom_libcxx_for_host = false
use_custom_libunwind = false
use_ml_inliner = false
use_siso = false
use_sysroot = false
EOF
    (cd "$SRC" && "$WORK/gn/out/gn" gen "$b")
    ninja -C "$b" pdfium
    mkdir -p "$OUT/$abi"
    cp "$b/libpdfium.so" "$OUT/$abi/libpdfium.so"
    echo "built $OUT/$abi/libpdfium.so"
  done
}

case "$MODE" in
  fetch) fetch ;;
  build) build ;;
  all) fetch; build ;;
esac
