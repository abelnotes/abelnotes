"""Patches a pdfium checkout for tool/foss/build_pdfium.sh (see README.md).

Usage: python3 -I pdfium_patch.py <pdfium dir>. Idempotent; fails loudly when
a hunk no longer matches, so a pdfium bump cannot silently skip a patch.
"""
import pathlib
import sys

SRC = pathlib.Path(sys.argv[1])

# (file, old, new)
PATCHES = [
    # pdfium-binaries patches/shared_library.patch
    ("BUILD.gn", 'component("pdfium") {', 'shared_library("pdfium") {'),
    # pdfium-binaries patches/public_headers.patch: FPDF_EXPORT outside
    # component builds too.
    ("public/fpdfview.h", "#if defined(COMPONENT_BUILD)\n", "#if 1\n"),
    # pdfium-binaries patches/android/build.patch: export the FPDF_* symbols.
    ("build/config/BUILDCONFIG.gn",
     'set_defaults("shared_library") {\n  configs = default_shared_library_configs\n',
     'set_defaults("shared_library") {\n  configs = default_shared_library_configs\n'
     '  if (is_android) {\n'
     '    configs -= [ "//build/config/android:hide_all_but_jni_onload" ]\n'
     '  }\n'),
    # The NDK ships no compiler-rt for the Linux host tools (nasm): link those
    # with the host's default runtime.
    ("build/config/clang/BUILD.gn",
     "if (!defined(invoker.libname) || is_wasm) {",
     "if (!defined(invoker.libname) || is_wasm || is_linux) {"),
    # The NDK's libc++, linked in like Chromium's own (use_custom_libcxx needs
    # a newer clang): the APK ships no libc++_shared.so.
    ("build/config/android/BUILD.gn",
     '    "-Wl,--exclude-libs=libvpx_assembly_arm.a",\n',
     '    "-Wl,--exclude-libs=libvpx_assembly_arm.a",\n'
     '    "-static-libstdc++",\n'
     '    "-Wl,--exclude-libs=libc++_static.a:libc++abi.a:libunwind.a",\n'),
    # Flags newer than the NDK's clang 19.
    ("build/config/compiler/BUILD.gn",
     'cflags += [ "-fno-lifetime-dse" ]', "cflags += []"),
    ("build/config/compiler/BUILD.gn",
     "if (is_linux && use_lld && current_cpu != \"arm\" && current_cpu != \"s390x\") {\n"
     '      cflags += [ "-Wa,--crel,--allow-experimental-crel" ]',
     "if (false) {\n"
     '      cflags += [ "-Wa,--crel,--allow-experimental-crel" ]'),
    ("build/config/sanitizers/sanitizers.gni",
     '"-fsanitize-ignore-for-ubsan-feature=${invoker.sanitizer}",', ""),
]

STAMP = SRC / ".foss_patched"
if STAMP.exists():
    sys.exit(0)
for name, old, new in PATCHES:
    path = SRC / name
    text = path.read_text()
    if old not in text:
        sys.exit(f"pdfium_patch: {name}: hunk not found: {old[:60]!r}")
    path.write_text(text.replace(old, new, 1))

# Written by gclient from DEPS' gclient_gn_args.
(SRC / "build/config/gclient_args.gni").write_text(
    "build_with_chromium = false\ncheckout_android = true\ncheckout_skia = false\n")
STAMP.write_text("")
