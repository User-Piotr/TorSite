#!/usr/bin/env python
"""Patch unmaintained Tor tooling for the current interpreter.

nyx 2.1.0 and vanguards 0.3.1 were last released in 2020. Every replacement is
asserted, because a silent miss would ship a green build that dies at runtime.
Idempotent: an already-patched file is left alone.
"""

import sys
import sysconfig
from pathlib import Path

SITE = Path(sysconfig.get_paths()["purelib"])

# `new` must never contain `old`, or a second run would corrupt the file —
# hence the whole regex literal in the ANSI entry, not just the bracket.
PATCHES = (
    ("nyx", "getargspec", "getfullargspec", "removed in 3.11"),
    (
        "nyx",
        r"re.compile('\x1B\[([0-9;]+)m')",
        r"re.compile('\x1B\\[([0-9;]+)m')",
        r"\[ is an invalid escape, SyntaxError in a future Python",
    ),
    ("vanguards", "SafeConfigParser", "ConfigParser", "removed in 3.12"),
    ("vanguards", "readfp", "read_file", "removed in 3.12"),
)


def apply(pkg, old, new):
    """Rewrite every text file under pkg. Returns (patched, already) counts."""
    patched = already = 0
    for path in (SITE / pkg).rglob("*"):
        if not path.is_file():
            continue
        try:
            text = path.read_text()
        except (UnicodeDecodeError, OSError):
            continue  # bytecode and data files are not ours to rewrite
        if old in text:
            path.write_text(text.replace(old, new))
            patched += 1
        elif new in text:
            already += 1
    return patched, already


def drop_bytecode(pkg):
    """Discard __pycache__ so the image ships no pre-patch bytecode."""
    for cache in (SITE / pkg).rglob("__pycache__"):
        for pyc in cache.glob("*.pyc"):
            pyc.unlink()
        cache.rmdir()


def main():
    missing = []

    for pkg, old, new, why in PATCHES:
        if not (SITE / pkg).is_dir():
            print(f"{pkg}: not installed, skipping")  # tor-proxy has no vanguards
            continue

        patched, already = apply(pkg, old, new)
        print(
            f"{pkg}: {old!r} -> {new!r}  patched={patched} already={already}  # {why}"
        )

        if patched:
            drop_bytecode(pkg)

        if not patched and not already:
            missing.append(f"{pkg}: {old!r}")

    if missing:
        print("\nupstream changed, these targets no longer exist:", file=sys.stderr)
        for item in missing:
            print(f"  {item}", file=sys.stderr)
        return 1

    return 0


if __name__ == "__main__":
    sys.exit(main())
