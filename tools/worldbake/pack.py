#!/usr/bin/env python3
"""Baut aus der exportierten Karte das Datenaddon TerraZoom_Weltkarte (ADR-0012).

    python3 tools/worldbake/pack.py --data "<WoW>/Data" --addons "<WoW>/Interface/AddOns"

Erwartet build/world/kalimdor.png (Export aus dem Editor). Das Ergebnis enthaelt Blizzard-Material
und gehoert weder ins Repo noch in ein Release.
"""
import argparse
import csv
import json
import os
import shutil
import sys

from PIL import Image, ImageChops, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from client import Client  # noqa: E402
from layers import CSV, ROOT, ZH, ZW, grid  # noqa: E402

TILE = 512
PAD = 16  # Rand um die Aufdeck-Stuecke fuer die weiche Kante (Zonenpixel)


def pot(n):
    return max(16, 1 << (n - 1).bit_length())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", required=True)
    ap.add_argument("--addons", required=True)
    ap.add_argument("--world", default=os.path.join(ROOT, "build", "world"))
    a = ap.parse_args()

    meta = json.load(open(os.path.join(a.world, "meta.json")))
    Image.MAX_IMAGE_PIXELS = None
    world = Image.open(os.path.join(a.world, "kalimdor.png")).convert("RGB")
    if world.size != (meta["width"], meta["height"]):
        raise SystemExit("kalimdor.png passt nicht zu meta.json: im Editor neu exportieren")

    out = os.path.join(a.addons, "TerraZoom_Weltkarte")
    if os.path.isdir(out):
        shutil.rmtree(out)
    os.makedirs(out)

    cols, rows = -(-world.width // TILE), -(-world.height // TILE)
    for j in range(rows):
        for i in range(cols):
            tile = world.crop((i * TILE, j * TILE, (i + 1) * TILE, (j + 1) * TILE))
            tile.save(os.path.join(out, "k_%d_%d.tga" % (i, j)))

    cl = Client(a.data)
    recs, strs = cl.dbc("WorldMapOverlay")
    ids = {r["AreaName"]: int(r["ID"]) for r in csv.DictReader(open(CSV, encoding="utf-8"))}
    lines, count = [], 0
    for z in meta["zones"]:
        name = z["name"]
        done = set()
        for r in recs:
            tex = cl.string(strs, r[8])
            w, h, ox, oy = r[9], r[10], r[11], r[12]
            key = "%s/%s" % (name.lower(), tex.lower())
            if r[1] != ids[name] or not tex or not w or not h or key in done:
                continue
            piece = grid(cl, name, tex, w, h)
            if piece is None:
                continue
            done.add(key)
            pw, ph = w + 2 * PAD, h + 2 * PAD
            alpha = Image.new("L", (pw, ph))
            alpha.paste(piece.getchannel("A"), (PAD, PAD))
            soft = alpha.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(5))
            alpha = ImageChops.lighter(alpha, soft)
            # derselbe Ausschnitt aus der fertigen Weltkarte
            kx, ky = z["w"] / ZW, z["h"] / ZH
            box = (z["x"] + (ox - PAD) * kx, z["y"] + (oy - PAD) * ky,
                   z["x"] + (ox - PAD + pw) * kx, z["y"] + (oy - PAD + ph) * ky)
            rgb = world.resize((pw, ph), Image.BICUBIC, box=box)
            rgb.putalpha(alpha)
            full = Image.new("RGBA", (pot(pw), pot(ph)))
            full.paste(rgb, (0, 0))
            count += 1
            file = "p%d" % count
            full.save(os.path.join(out, file + ".tga"))
            lines.append('["%s"]={"%s",%d,%d,%.4f,%.4f},' % (key, file, pw, ph, pw / full.width, ph / full.height))

    with open(os.path.join(out, "index.lua"), "w", encoding="utf-8") as f:
        f.write("-- Automatisch erzeugt von tools/worldbake/pack.py. Nicht von Hand aendern.\n")
        f.write("TerraZoomWeltData = { tile=%d, cols=%d, rows=%d, width=%d, height=%d, pad=%d,\n"
                % (TILE, cols, rows, meta["width"], meta["height"], PAD))
        f.write("zones = {\n")
        for z in meta["zones"]:
            f.write('["%s"]={x=%.2f,y=%.2f,w=%.2f,h=%.2f},\n' % (z["name"].lower(), z["x"], z["y"], z["w"], z["h"]))
        f.write("},\npieces = {\n%s\n} }\n" % "\n".join(lines))
    with open(os.path.join(out, "TerraZoom_Weltkarte.toc"), "w", encoding="utf-8") as f:
        f.write("## Interface: 30300\n## Title: TerraZoom Weltkarte\n"
                "## Notes: Lokal erzeugte Kartenbilder fuer TerraZoom. Nicht weitergeben.\n\nindex.lua\n")
    size = sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out))
    print("%d Kacheln, %d Aufdeck-Stuecke, %.0f MB -> %s" % (cols * rows, count, size / 1e6, out))


if __name__ == "__main__":
    main()
