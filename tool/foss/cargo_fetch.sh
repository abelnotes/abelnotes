#!/usr/bin/env bash
# Downloads the crates of every cargokit plugin (super_native_extensions,
# irondash_engine_context) so the build step compiles from a filled
# Cargo cache. Run after `flutter pub get`. See tool/foss/README.md.
set -euo pipefail
cd "$(dirname "$0")/../.."
packages=$(python3 -I -c '
import json, sys
for p in json.load(open(".dart_tool/package_config.json"))["packages"]:
    print(p["rootUri"])')
found=0
for uri in $packages; do
  dir=${uri#file://}
  case "$dir" in /*) ;; *) dir=.dart_tool/$dir ;; esac
  for m in "$dir/rust/Cargo.toml" "$dir/android/rust/Cargo.toml"; do
    if [ -f "$m" ] && [ -d "$dir/cargokit" ]; then
      echo "cargo fetch $m"
      rustup run stable cargo fetch --manifest-path "$m"
      found=$((found + 1))
    fi
  done
done
[ "$found" -gt 0 ] || { echo "no cargokit crates found" >&2; exit 1; }
