"""Cross-check store and API member calls against their declarations."""
from __future__ import annotations

import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
BLOX = ROOT / "Blox"
sources = {p: p.read_text(encoding="utf-8") for p in BLOX.rglob("*.swift")}

app_store = sources[BLOX / "App" / "AppStore.swift"]
api = sources[BLOX / "Services" / "RobloxAPI.swift"]

store_funcs = set(re.findall(r"func\s+(\w+)", app_store))
store_vars = set(re.findall(r"@Published\s+(?:private\s+)?var\s+(\w+)", app_store))
store_vars |= set(re.findall(r"\n\s{4}(?:private\s+)?var\s+(\w+):", app_store))
api_funcs = set(re.findall(r"func\s+(\w+)", api))

problems = []

used_store = set()
used_api = set()
for path, text in sources.items():
    used_store |= set(re.findall(r'(?<![\w."])store\.(\w+)', text))
    used_api |= set(re.findall(r"api\.(\w+)", text))
    used_api |= set(re.findall(r"RobloxAPI\.shared\.(\w+)", text))

missing_store = sorted(used_store - store_funcs - store_vars)
missing_api = sorted(used_api - api_funcs)
if missing_store:
    problems.append("store members not found: " + ", ".join(missing_store))
if missing_api:
    problems.append("RobloxAPI members not found: " + ", ".join(missing_api))

for problem in problems:
    print("FAIL:", problem)
if not problems:
    print(f"OK: {len(used_store)} store members, {len(used_api)} API members resolved")
