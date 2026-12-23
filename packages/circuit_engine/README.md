# circuit_engine

The recognizers' CPU engine in C (`src/`): the circuit detector's forward pass
(`circuit_engine.c`), the picture passes (`image_ink.c`), and `abnn` (`abnn.c`,
`region_router.c`) for the handwriting OCR and region router models, and the
page layout net (`page_groups.c`), bound from the app with dart:ffi. An FFI
plugin so each platform's Flutter build compiles it from source (CMake on Linux,
Windows and Android, CocoaPods forwarders in `ios/Classes` and `macos/Classes`).
The web app runs the same C as WebAssembly, `web/circuit_engine.wasm` (one
thread, no imports, in a Web Worker: `web/circuit_engine_worker.js`); that one
small binary is committed, rebuilt with `tool/build_circuit_wasm.sh` after any
change here, and checked against the Dart path in a browser by
`tool/web_circuit_bench.sh` and, for abnn, against pinned native outputs by
`tool/web_abnn_bench.sh`. Rationale and numbers: `ml/circuits/README.md`.

For `flutter test` on the host, build it once:

    cmake -S packages/circuit_engine/src -B packages/circuit_engine/src/build
    cmake --build packages/circuit_engine/src/build

## Weight storage

The shipped models store their large weight tensors as int8 with one float32
scale per output channel (symmetric, scale = channel peak / 127), written by
`ml/quantize.py` from an f32 or f16 export. Biases, norms and tensors under
1024 values keep their exported dtype, and a tensor can be kept float16 by
name where int8 costs accuracy. Both readers widen everything to float32 once
at load (`abnn_load` here, `ModelFile` in Dart for the `.ablm` detector and
formula models), so the forward passes, their speed and the WebAssembly build
are unchanged and old f32/f16 files still load. Formats:

- `.abnn` init dtypes 2 (q8: u8 axis, f32 scale[dims[axis]], i8 values) and
  3 (f16), next to 0 (f32) and 1 (i64).
- `.ablm` tensor dtype `q8` with an `axis` field; payload = the scales, then
  the int8 values.

Why int8 weights and not int8 inference: the size problem is the download,
not speed, and dequantizing at load keeps one float32 code path on every
platform. Measured on held-out benches (2026-11), int8 against the previous
f32/f16 files: handwriting text words found (greedy + lexicon, as indexed)
equal on the author's hand, -1.2 points on other hands (6 words lost, 1
gained of 409; keeping the most sensitive half of the tensors f16 still gave
-0.5, so the rest is rounding noise); formulas ExpRate -0.2 (one expression of
412) and -0.1 on a 7.6k reference set. Files: handwriting 12.1 -> 3.2 MB,
formulas 15.5 -> 7.9 MB. The circuit detector stays f16 (5.2 MB): int8 kept
mAP50 within +-0.01, but pushed a drawn resistor over the inductor floor
(0.300 -> 0.323), the confusion its pipeline test guards against.

## abnn speed

Every output adds its bias, then input channel by channel, kernel row by
row, in every path, so the paths below give the same bits as the plain loop
did (the pinned OCR and router outputs did not move):

- A Relu whose input is used by nothing else is folded into the Conv or Add
  that makes it at load; Reshape / Unsqueeze / Identity take the buffer of an
  input that dies there instead of copying it.
- 1x1 convolutions pack a block of 64 pixels channel after channel (the
  planes are often a power of two apart, which thrashed the cache) and sum
  4 outputs x 8 pixels in vector registers (GCC/Clang vector extensions:
  SSE, NEON, WebAssembly SIMD; plain loops under MSVC). Threads take pixel
  blocks.
- Other convolutions go one output row at a time, rows of all channels
  shared out between threads; a 3x3 adds its nine taps in one pass where the
  whole kernel is inside the input; stride 2 reads its rows split into even
  and odd columns, so each tap is a contiguous run.
- `Upsample` (nearest, integer factors) and `abnn_inkseg` (the photo-to-ink
  net run in overlapping tiles, class per pixel) serve
  `lib/features/canvas/data/photo_ink`.

Measured on an i5-8600K (busy with other jobs), the phase-1 photo-ink net
over a 1250x1800 input in 512 px tiles: 2.45 s -> 1.46 s on one thread,
1.76 s -> 0.92 s on six; the shipped photo-ink net through `abnn_inkseg`:
1.0 s / 0.5 s. The OCR and router run at the same speed or faster.

## vault.c

XChaCha20-Poly1305 (RFC 8439, draft-irtf-cfrg-xchacha) for the files AbelNotes
keeps on the device. It lives here because this is the one native library every
platform already ships. The key is a process global, so all isolates share it.
Eight ChaCha blocks at a time with GNU vectors (AVX2 chosen at run time on
Linux, NEON on ARM64), Poly1305 in 44-bit limbs, 26-bit ones without `__int128`
(MSVC, 32-bit ARM). About 1.2 GB/s on one core of a desktop PC, 345 MB/s on the
portable path. Checked on 60,000 random messages, tampered ones included,
against libsodium; `test/vault` checks it against package `cryptography`.
Format and use: `lib/core/vault/README.md`.
