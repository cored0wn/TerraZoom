#!/usr/bin/env python3
"""Statische Prüfungen: TOC-Dateien vorhanden, Lua-Syntax (luac/luajit, falls installiert), Lua-5.1-Fallen."""
import re
import shutil
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
addon = root / "TerraZoom"
errors = []

toc = (addon / "TerraZoom.toc").read_text(encoding="utf-8")
if not re.search(r"^## Interface: 30300$", toc, re.M):
    errors.append("TOC: '## Interface: 30300' fehlt")
files = [l.strip() for l in toc.splitlines() if l.strip() and not l.startswith("#")]
for f in files:
    if not (addon / f).is_file():
        errors.append(f"TOC nennt fehlende Datei: {f}")
for p in addon.glob("*.lua"):
    if p.name not in files:
        errors.append(f"{p.name} liegt im Addon, steht aber nicht in der TOC")

checker = shutil.which("luac5.1") or shutil.which("luac") or shutil.which("luajit")
for f in files:
    if f.endswith(".lua"):
        path = addon / f
        if checker:
            args = [checker, "-p", str(path)] if "luac" in checker else [checker, "-bl", str(path), "/dev/null"]
            r = subprocess.run(args, capture_output=True, text=True)
            if r.returncode != 0:
                errors.append(f"Syntaxfehler in {f}: {r.stderr.strip()}")
        if f != "TerraZoom_Data.lua":
            src = path.read_text(encoding="utf-8")
            for pat, msg in ((r"\bgoto\b", "goto gibt es in Lua 5.1 nicht"),
                             (r"table\.unpack", "table.unpack gibt es in Lua 5.1 nicht (unpack nutzen)"),
                             (r"\bcontinue\b\s*$", "continue gibt es in Lua nicht")):
                if re.search(pat, src, re.M):
                    errors.append(f"{f}: {msg}")
if not checker:
    print("Hinweis: kein luac/luajit gefunden, Syntaxprüfung übersprungen")

if errors:
    print("\n".join("FEHLER: " + e for e in errors))
    sys.exit(1)
print("OK")
