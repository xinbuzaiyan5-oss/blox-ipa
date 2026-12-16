"""Static audit for obvious missing design-system symbols in the Blox sources.

This cannot replace a Swift compiler, but it catches typos in icon, color,
font, spacing, and radius references that are easy to miss during review.
"""
from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BLOX = ROOT / "Blox"
FILES = sorted(BLOX.rglob("*.swift"))


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


def main() -> int:
    sources = {path: read(path) for path in FILES}
    theme = sources[BLOX / "Design" / "Theme.swift"]
    icons = sources[BLOX / "Design" / "Icons.swift"]

    problems: list[str] = []

    icon_cases = set(re.findall(r'case\s+(\w+)\s*=\s*"', icons))
    used_icons: set[str] = set()
    for text in sources.values():
        used_icons |= set(re.findall(r"icon:\s*\.(\w+)", text))
        used_icons |= set(re.findall(r"BuilderIcon\.(\w+)", text))
    missing_icons = sorted(used_icons - icon_cases)
    if missing_icons:
        problems.append(f"missing BuilderIcon cases: {', '.join(missing_icons)}")

    color_block = re.search(r"enum RobloxColor[^{]*\{(.*?)\n\}", theme, re.S)
    color_names = set(re.findall(r"static let\s+(\w+)", color_block.group(1))) if color_block else set()
    used_colors: set[str] = set()
    for text in sources.values():
        used_colors |= set(re.findall(r"RobloxColor\.(\w+)", text))
    missing_colors = sorted(used_colors - color_names - {"forHex"})
    if missing_colors:
        problems.append(f"missing RobloxColor values: {', '.join(missing_colors)}")

    font_names = set(re.findall(r"static func\s+(\w+)", theme))
    used_fonts: set[str] = set()
    for text in sources.values():
        used_fonts |= set(re.findall(r"RobloxFont\.(\w+)", text))
    missing_fonts = sorted(used_fonts - font_names)
    if missing_fonts:
        problems.append(f"missing RobloxFont weights: {', '.join(missing_fonts)}")

    for enum_name in ("Spacing", "Radius"):
        block = re.search(rf"enum {enum_name}[^{{]*\{{(.*?)\n\}}", theme, re.S)
        defined = set(re.findall(r"static let\s+(\w+)", block.group(1))) if block else set()
        used: set[str] = set()
        for text in sources.values():
            used |= set(re.findall(rf"{enum_name}\.(\w+)", text))
        missing = sorted(used - defined)
        if missing:
            problems.append(f"missing {enum_name} values: {', '.join(missing)}")

    if problems:
        for problem in problems:
            print(f"FAIL: {problem}")
        return 1

    print(
        f"OK: {len(icon_cases)} icons, {len(color_names)} colors, "
        f"{len(font_names)} font weights checked across {len(sources)} files"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
