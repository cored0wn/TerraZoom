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
        if f not in ("TerraZoom_Data.lua", "TerraZoom_Info.lua", "TerraZoom_Pois.lua", "TerraZoom_Kontinente.lua"):
            src = path.read_text(encoding="utf-8")
            for pat, msg in ((r"\bgoto\b", "goto gibt es in Lua 5.1 nicht"),
                             (r"table\.unpack", "table.unpack gibt es in Lua 5.1 nicht (unpack nutzen)"),
                             (r"\bcontinue\b\s*$", "continue gibt es in Lua nicht")):
                if re.search(pat, src, re.M):
                    errors.append(f"{f}: {msg}")
info = (addon / "TerraZoom_Info.lua").read_text(encoding="utf-8")
if not info.startswith("-- Automatisch erzeugt"):
    errors.append("TerraZoom_Info.lua: Kopfzeile 'Automatisch erzeugt' fehlt (Datei ist generiert, nicht von Hand ändern)")
for key, body in re.findall(r'^\["(\w+)"\]=\{(.*)\},$', info, re.M):
    lvl = re.search(r"lvl=\{(\d+),(\d+)\}", body)
    if lvl and not 1 <= int(lvl.group(1)) <= int(lvl.group(2)) <= 80:
        errors.append(f"TerraZoom_Info.lua: ungültiger Level-Bereich bei {key}")
    for field in ("herb", "mine"):
        r = re.search(field + r"=\{(\d+),(\d+)\}", body)
        if r and not (1 <= int(r.group(1)) and int(r.group(1)) + 10 <= int(r.group(2)) <= 450):
            errors.append(f"TerraZoom_Info.lua: ungültiger Skill-Bereich ({field}, mindestens 10 Punkte breit) bei {key}")
info_keys = set(re.findall(r'^\["(\w+)"\]=', info, re.M))
for key, body in re.findall(r'^\["(\w+)"\]=\{(.*)\},$', info, re.M):
    for x, y, target, rot in re.findall(r'\{([\d.]+),([\d.]+),"(\w+)",(\d+)(?:,"[^"]*","[^"]*")?\}', body):
        if target not in info_keys or target == key:
            errors.append(f"TerraZoom_Info.lua: Uebergang {key} -> {target} hat kein gueltiges Ziel")
        if not (0 <= float(x) <= 100 and 0 <= float(y) <= 100 and 0 <= int(rot) < 360):
            errors.append(f"TerraZoom_Info.lua: Uebergang {key} -> {target} ausserhalb des Bereichs")
pois = (addon / "TerraZoom_Pois.lua").read_text(encoding="utf-8")
if not pois.startswith("-- Automatisch erzeugt"):
    errors.append("TerraZoom_Pois.lua: Kopfzeile 'Automatisch erzeugt' fehlt (Datei ist generiert, nicht von Hand ändern)")
for key, body in re.findall(r'^    \["(\w+)"\]=\{(.*)\},$', pois, re.M):
    for typ, x, y, fac in re.findall(r'\{"(\w+)",([\d.]+),([\d.]+),(\d),', body):
        if typ not in ("fly", "dun", "raid", "boat", "portal", "inn") or not (0 <= float(x) <= 100 and 0 <= float(y) <= 100) or fac not in "012":
            errors.append(f"TerraZoom_Pois.lua: ungültiger Eintrag bei {key}: {typ} {x} {y} {fac}")
if not checker:
    print("Hinweis: kein luac/luajit gefunden, Syntaxprüfung übersprungen")

if errors:
    print("\n".join("FEHLER: " + e for e in errors))
    sys.exit(1)
print("OK")
