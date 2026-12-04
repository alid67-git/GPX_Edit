#!/usr/bin/env python3
"""Stamp pubspec.yaml version into web/app_version.js and web/sw.js.

Single source of truth: pubspec.yaml `version: X.Y.Z+build`.
Run before web builds (CI does this automatically).
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PUBSPEC = ROOT / "pubspec.yaml"
APP_VERSION_JS = ROOT / "web" / "app_version.js"
SW_JS = ROOT / "web" / "sw.js"
INDEX_HTML = ROOT / "web" / "index.html"


def read_pubspec_version() -> str:
    text = PUBSPEC.read_text(encoding="utf-8")
    match = re.search(r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)", text, re.M)
    if not match:
        raise SystemExit("Could not parse version from pubspec.yaml")
    return match.group(1)


def replace_js_version(path: Path, version: str, pattern: str, replacement: str) -> None:
    text = path.read_text(encoding="utf-8")
    new_text, n = re.subn(pattern, replacement.format(version=version), text, count=1)
    if n != 1:
        raise SystemExit(f"Failed to stamp version into {path}")
    path.write_text(new_text, encoding="utf-8")


def stamp_index_cache_busters(version: str) -> None:
    text = INDEX_HTML.read_text(encoding="utf-8")
    pattern = r'(href|src)="(app_version\.js|update\.js|update\.css)\?v=[^"]+"'
    matches = re.findall(pattern, text)
    if len(matches) < 3:
        raise SystemExit(
            "index.html missing cache-busted links for app_version.js / update.js / update.css"
        )
    text2 = re.sub(pattern, rf'\1="\2?v={version}"', text)
    INDEX_HTML.write_text(text2, encoding="utf-8")


def main() -> None:
    version = read_pubspec_version()
    replace_js_version(
        APP_VERSION_JS,
        version,
        r"var GPX_EDIT_APP_VERSION = '[^']*';",
        "var GPX_EDIT_APP_VERSION = '{version}';",
    )
    replace_js_version(
        SW_JS,
        version,
        r"const APP_VERSION = '[^']*';",
        "const APP_VERSION = '{version}';",
    )
    stamp_index_cache_busters(version)
    print(f"Stamped web version {version}")


if __name__ == "__main__":
    main()
