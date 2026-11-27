#!/usr/bin/env python3
"""Baut die Installations-ZIP: oberster Ordner ist TerraZoom/, damit sie direkt in Interface/AddOns entpackt werden kann.

Aufruf: make_zip.py <version> <ausgabeordner>
"""
import re
import sys
import zipfile
from pathlib import Path

version, out = sys.argv[1], Path(sys.argv[2])
root = Path(__file__).resolve().parent.parent
addon = root / "TerraZoom"
out.mkdir(parents=True, exist_ok=True)
target = out / f"TerraZoom-{version}.zip"

with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
    for p in sorted(addon.rglob("*")):
        if p.is_file():
            data = p.read_bytes()
            if p.name == "TerraZoom.toc" and version != "dev":
                data = re.sub(rb"(?m)^## Version:.*$", b"## Version: " + version.lstrip("v").encode(), data)
            z.writestr(f"TerraZoom/{p.relative_to(addon).as_posix()}", data)
    for extra in ("LICENSE",):
        z.write(root / extra, f"TerraZoom/{extra}")
print(target)
