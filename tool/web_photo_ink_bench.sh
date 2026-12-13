#!/usr/bin/env bash
# Photo to ink with the ink net as WebAssembly, in headless Chromium
# (test/web/photo_ink_web_bench.dart): strokes and laps per picture as JSON,
# for comparison with the native path.
#
#   tool/web_photo_ink_bench.sh DIR_OF_PICTURES OUT.json
#
# Needs node with `playwright` (or PLAYWRIGHT_CORE pointing at playwright-core).
set -euo pipefail
cd "$(dirname "$0")/.."
SRC=$1
DST=$2

OUT=build/web_photo_ink_bench
flutter build web --release --no-web-resources-cdn -t test/web/photo_ink_web_bench.dart -o "$OUT" >/dev/null
rm -rf "$OUT/bench"
mkdir -p "$OUT/bench"
cp "$SRC"/*.png "$SRC"/*.jpg "$OUT/bench/" 2>/dev/null || true
python3 - "$OUT/bench" <<'PY'
import json, os, sys
d = sys.argv[1]
json.dump(sorted(f for f in os.listdir(d) if f.endswith(('.png', '.jpg'))), open(os.path.join(d, 'index.json'), 'w'))
PY
node tool/web_circuit_bench.mjs "$OUT" PHOTO_INK > "$DST"
