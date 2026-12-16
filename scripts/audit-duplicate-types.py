"""Flag duplicate non-private top-level type declarations (Swift compile error)."""
from __future__ import annotations

import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
BLOX = ROOT / "Blox"

registry: dict[str, list[str]] = {}
for path in sorted(BLOX.rglob("*.swift")):
    text = path.read_text(encoding="utf-8")
    for match in re.finditer(r"(?m)^(private\s+)?(struct|class|enum|protocol|actor)\s+(\w+)", text):
        if match.group(1):
            continue
        name = match.group(3)
        registry.setdefault(name, []).append(str(path.relative_to(ROOT)))

duplicates = {name: files for name, files in registry.items() if len(files) > 1}
if duplicates:
    for name, files in sorted(duplicates.items()):
        print(f"DUPLICATE {name}: {', '.join(files)}")
else:
    print(f"OK: {len(registry)} unique top-level types")
