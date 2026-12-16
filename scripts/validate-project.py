#!/usr/bin/env python3
"""Lightweight structural checks for the generated Xcode project.

Xcode's pbxproj format is OpenStep plist. This does not fully parse it; it
verifies the invariants we control: balanced braces, unique IDs, and that every
referenced object ID is defined.
"""
from __future__ import annotations

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PBX = os.path.join(ROOT, "Blox.xcodeproj", "project.pbxproj")


def main() -> int:
    with open(PBX, encoding="utf-8") as handle:
        text = handle.read()

    errors: list[str] = []

    opens = text.count("{")
    closes = text.count("}")
    if opens != closes:
        errors.append(f"unbalanced braces: {opens} open, {closes} close")

    parens_open = text.count("(")
    parens_close = text.count(")")
    if parens_open != parens_close:
        errors.append(f"unbalanced parentheses: {parens_open} open, {parens_close} close")

    defined = set(re.findall(r"^\t\t([0-9A-F]{24}) ", text, re.MULTILINE))
    duplicates = {
        match
        for match in re.findall(r"^\t\t([0-9A-F]{24}) ", text, re.MULTILINE)
        if re.findall(r"^\t\t([0-9A-F]{24}) ", text, re.MULTILINE).count(match) > 1
    }
    if duplicates:
        errors.append(f"duplicate object IDs: {sorted(duplicates)}")

    referenced = set(re.findall(r"\b([0-9A-F]{24})\b", text))
    missing = sorted(referenced - defined)
    if missing:
        errors.append(f"referenced but not defined: {missing}")

    root_object = re.search(r"rootObject = ([0-9A-F]{24})", text)
    if not root_object or root_object.group(1) not in defined:
        errors.append("rootObject is missing or undefined")

    for phase, marker in [("Sources", "in Sources"), ("Resources", "in Resources")]:
        block = re.search(
            r"/\* Begin PBX" + phase + r"BuildPhase section \*/(.*?)/\* End PBX" + phase + r"BuildPhase section \*/",
            text,
            re.DOTALL,
        )
        if not block:
            errors.append(f"missing {phase} build phase")
            continue
        if marker not in block.group(1):
            errors.append(f"{phase} build phase has no entries")

    swift_on_disk = 0
    for group in ("App", "Design", "Models", "Services", "Views"):
        directory = os.path.join(ROOT, "Blox", group)
        swift_on_disk += len([n for n in os.listdir(directory) if n.endswith(".swift")])
    swift_in_project = len(set(re.findall(r"fileRef = [0-9A-F]{24} /\* (\w+\.swift) \*/", text)))
    if swift_on_disk != swift_in_project:
        errors.append(f"Swift file mismatch: {swift_on_disk} on disk, {swift_in_project} in project")

    info = os.path.join(ROOT, "Config", "Info.plist")
    if not os.path.isfile(info):
        errors.append("Config/Info.plist missing")
    if 'INFOPLIST_FILE = "Config/Info.plist";' not in text:
        errors.append("INFOPLIST_FILE does not point at Config/Info.plist")

    if errors:
        print("Project validation failed:")
        for error in errors:
            print(" -", error)
        return 1

    print(f"OK: {len(defined)} objects, {swift_in_project} Swift sources, braces balanced")
    return 0


if __name__ == "__main__":
    sys.exit(main())
