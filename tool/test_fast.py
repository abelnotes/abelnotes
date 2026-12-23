#!/usr/bin/env python3
"""Runs the whole test suite with the files joined in a few bundles.

`flutter test` compiles every file on its own, which is a third of the run.
Files that rely on a process of their own are listed in ALONE.
Usage: tool/test_fast.py [extra flutter test arguments]
"""
import os, re, shutil, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'test' / '.bundles'
JOBS = os.cpu_count() or 4
ALONE = {'loose_store_test.dart'}

# File-level tags apply to a whole run.
TAGGED = re.compile(r'^@', re.M)

# The widget test binding answers every HTTP request of its process with a
# 400, so tests with a server of their own go in bundles without it.
SERVER = re.compile(r'HttpServer\.bind|HttpOverrides')
BINDING = re.compile(r'testWidgets|TestWidgetsFlutterBinding')


def refresh_engine():
    """Tests load the engine from its local build: a stale one fails them."""
    build = ROOT / 'packages/circuit_engine/src/build'
    if (build / 'CMakeCache.txt').exists():
        subprocess.run(['cmake', '--build', str(build)], check=True,
                       stdout=subprocess.DEVNULL)


def main() -> int:
    refresh_engine()
    tests = sorted(p for p in (ROOT / 'test').rglob('*_test.dart')
                   if OUT not in p.parents)
    rel = {p: p.relative_to(ROOT / 'test').as_posix() for p in tests}
    alone, server, rest = [], [], []
    for p in sorted(tests, key=lambda p: -p.stat().st_size):
        text = p.read_text()
        if rel[p] in ALONE or TAGGED.search(text):
            alone.append(p)
        elif SERVER.search(text):
            (alone if BINDING.search(text) else server).append(p)
        else:
            rest.append(p)
    parts = [server] + [rest[i::JOBS * 3] for i in range(JOBS * 3)]
    shutil.rmtree(OUT, ignore_errors=True)
    OUT.mkdir()
    try:
        bundles = []
        for i, part in enumerate(parts):
            if not part:
                continue
            f = OUT / f'bundle_{i}_test.dart'
            f.write_text(
                "import 'package:flutter_test/flutter_test.dart';\n"
                + ''.join(f"import '../{rel[p]}' as t{n};\n"
                          for n, p in enumerate(part))
                + 'void main() {\n'
                + ''.join(f"  group('{rel[p]}:', t{n}.main);\n"
                          for n, p in enumerate(part))
                + '}\n')
            bundles.append(f)
        return subprocess.call(
            # A hung test fails after 2 min instead of stalling the run.
            ['flutter', 'test', '-j', str(JOBS),
             *([] if any(a.startswith('--timeout') for a in sys.argv[1:]) else ['--timeout', '120s']),
             *sys.argv[1:],
             *map(str, alone + bundles)], cwd=ROOT)
    finally:
        shutil.rmtree(OUT, ignore_errors=True)


if __name__ == '__main__':
    sys.exit(main())
