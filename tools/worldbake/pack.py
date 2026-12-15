#!/usr/bin/env python3
"""Baut aus der exportierten Karte das Datenaddon TerraZoom_Weltkarte (ADR-0012).

    python3 tools/worldbake/pack.py --data "<WoW>/Data" --addons "<WoW>/Interface/AddOns"

Erwartet je Kontinent build/world/<name>/<name>.png (Export aus dem Editor). Das Ergebnis enthaelt Blizzard-Material
und gehoert weder ins Repo noch in ein Release.
"""
import argparse
import csv
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from client import Client  # noqa: E402
from layers import CSV, ROOT, ZH, ZW, distance, grid  # noqa: E402

TILE = 512
CELL = 24   # Rasterweite der Abdunklung in Pixeln der Weltkarte (rund 120 Yard)
SHADE = 32  # Kantenlaenge eines Musters im Atlas der Abdunklung


def shade_atlas():
    """81 Muster fuer eine Rasterzelle: je Ecke hell (0), halb (1) oder dunkel (2), dazwischen weich verlaufend."""
    atlas = np.zeros((512, 512), np.float32)
    f = np.linspace(0, 1, SHADE)
    fx, fy = np.meshgrid(f, f)
    for code in range(81):
        tl, tr, bl, br = (code // 3 ** i % 3 / 2 for i in range(4))
        cell = (tl * (1 - fx) + tr * fx) * (1 - fy) + (bl * (1 - fx) + br * fx) * fy
        x, y = code % 9 * SHADE, code // 9 * SHADE
        atlas[y:y + SHADE, x:x + SHADE] = cell
    rgba = np.zeros((512, 512, 4), np.uint8)
    rgba[..., 3] = np.round(atlas * 255)
    return Image.fromarray(rgba, "RGBA")


def runs(mask, x0, y0):
    """Rasterpunkte als Folge zeile, spalte_von, spalte_bis."""
    out = []
    for j, row in enumerate(mask):
        i = 0
        while i < len(row):
            if row[i]:
                k = i
                while k + 1 < len(row) and row[k + 1]:
                    k += 1
                out += [y0 + j, x0 + i, x0 + k]
                i = k + 1
            else:
                i += 1
    return out


def coverage(z, alpha, ox, oy):
    """Rasterpunkte der Weltkarte, die ein Aufdeck-Stueck ganz (hell) bzw. am Rand (halb) aufhellt."""
    kx, ky = z["w"] / ZW, z["h"] / ZH  # Kartenpixel je Zonenpixel
    pad = int(CELL * 1.5 / min(kx, ky)) + 2
    core = np.zeros((alpha.shape[0] + 2 * pad, alpha.shape[1] + 2 * pad), bool)
    core[pad:-pad, pad:-pad] = alpha > 60
    dist = distance(core, pad)
    left, top = z["x"] + (ox - pad) * kx, z["y"] + (oy - pad) * ky
    gx = np.arange(int(np.ceil(left / CELL)), int((left + core.shape[1] * kx) / CELL) + 1)
    gy = np.arange(int(np.ceil(top / CELL)), int((top + core.shape[0] * ky) / CELL) + 1)
    u = np.clip(((gx * CELL - left) / kx).astype(int), 0, core.shape[1] - 1)
    v = np.clip(((gy * CELL - top) / ky).astype(int), 0, core.shape[0] - 1)
    d = dist[np.ix_(v, u)] * min(kx, ky)  # Abstand zum Stueck in Kartenpixeln
    lit = d <= CELL * 0.35
    half = (d <= CELL * 1.25) & ~lit
    return runs(lit, int(gx[0]), int(gy[0])), runs(half, int(gx[0]), int(gy[0]))


PREFIX = {"kalimdor": "k", "azeroth": "e", "scherbenwelt": "s", "nordend": "n"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", required=True)
    ap.add_argument("--addons", required=True)
    ap.add_argument("--world", default=os.path.join(ROOT, "build", "world"))
    ap.add_argument("--only", help="Kontinente, mit Komma getrennt (Standard: alle mit Export)")
    a = ap.parse_args()

    Image.MAX_IMAGE_PIXELS = None
    names = [n for n in (a.only.split(",") if a.only else PREFIX)
             if os.path.exists(os.path.join(a.world, n, n + ".png"))]
    if not names:
        raise SystemExit("keine Exporte gefunden: im Editor je Kontinent \"Als PNG exportieren\"")

    out = os.path.join(a.addons, "TerraZoom_Weltkarte")
    if os.path.isdir(out):
        shutil.rmtree(out)
    os.makedirs(out)
    shade_atlas().save(os.path.join(out, "schatten.tga"))
    cl = Client(a.data)
    recs, strs = cl.dbc("WorldMapOverlay")
    areas = list(csv.DictReader(open(CSV, encoding="utf-8")))
    ids = {r["AreaName"]: int(r["ID"]) for r in areas}
    lines, blocks, count, ntiles = [], [], 0, 0

    for name in names:
        meta = json.load(open(os.path.join(a.world, name, "meta.json")))
        world = Image.open(os.path.join(a.world, name, name + ".png")).convert("RGB")
        if world.size != (meta["width"], meta["height"]):
            raise SystemExit("%s.png passt nicht zu meta.json: im Editor neu exportieren" % name)
        cols, rows = -(-world.width // TILE), -(-world.height // TILE)
        for j in range(rows):
            for i in range(cols):
                tile = world.crop((i * TILE, j * TILE, (i + 1) * TILE, (j + 1) * TILE))
                tile.save(os.path.join(out, "%s_%d_%d.tga" % (PREFIX[name], i, j)))
        ntiles += cols * rows

        for z in meta["zones"]:
            zname = z["name"]
            done = set()
            for r in recs:
                tex = cl.string(strs, r[8])
                w, h, ox, oy = r[9], r[10], r[11], r[12]
                key = "%s/%s" % (zname.lower(), tex.lower())
                if r[1] != ids[zname] or not tex or not w or not h or key in done:
                    continue
                piece = grid(cl, zname, tex, w, h)
                if piece is None:
                    continue
                done.add(key)
                alpha = np.asarray(piece.getchannel("A").filter(ImageFilter.MaxFilter(5)))
                lit, half = coverage(z, alpha, ox, oy)
                count += 1
                lines.append('["%s"]={{%s},{%s}},' % (key, ",".join(map(str, lit)), ",".join(map(str, half))))

        # Hauptstaedte gelten immer als erkundet (R-10): Ellipse in ihrem Kartenrechteck
        yy, xx = np.mgrid[0:ZH, 0:ZW]
        ellipse = (((xx - ZW / 2) / (ZW * 0.42)) ** 2 + ((yy - ZH / 2) / (ZH * 0.42)) ** 2 <= 1)
        cities = []
        for c in meta["cities"]:
            lit, half = coverage(c, ellipse * 255, 0, 0)
            cities.append("{{%s},{%s}}," % (",".join(map(str, lit)), ",".join(map(str, half))))
        zones = "\n".join('["%s"]={x=%.2f,y=%.2f,w=%.2f,h=%.2f},' % (z["name"].lower(), z["x"], z["y"], z["w"], z["h"])
                          for z in meta["zones"])
        blocks.append('["%s"]={ prefix="%s", cols=%d, rows=%d, width=%d, height=%d,\nzones={\n%s\n},\ncities={\n%s\n} },'
                      % (name, PREFIX[name], cols, rows, meta["width"], meta["height"], zones, "\n".join(cities)))

    with open(os.path.join(out, "index.lua"), "w", encoding="utf-8") as f:
        f.write("-- Automatisch erzeugt von tools/worldbake/pack.py. Nicht von Hand aendern.\n")
        f.write("TerraZoomWeltData = { version=3, tile=%d, cell=%d,\ncontinents = {\n%s\n},\npieces = {\n%s\n} }\n"
                % (TILE, CELL, "\n".join(blocks), "\n".join(lines)))
    with open(os.path.join(out, "TerraZoom_Weltkarte.toc"), "w", encoding="utf-8") as f:
        f.write("## Interface: 30300\n## Title: TerraZoom Weltkarte\n"
                "## Notes: Lokal erzeugte Kartenbilder fuer TerraZoom. Nicht weitergeben.\n\nindex.lua\n")
    size = sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out))
    print("%s: %d Kacheln, %d Aufdeck-Formen, %.0f MB -> %s" % (",".join(names), ntiles, count, size / 1e6, out))


if __name__ == "__main__":
    main()
