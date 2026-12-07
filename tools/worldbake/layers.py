#!/usr/bin/env python3
"""Schreibt je Zone ein voll aufgedecktes Kartenbild und seine Gebietsmaske fuer den Editor.

    python3 tools/worldbake/layers.py --data "<WoW>/Data"

Ausgabe nach build/world/ (Blizzard-Material, nicht einchecken).
"""
import argparse
import csv
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from client import Client  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CSV = os.path.join(ROOT, "tools", "data", "worldmaparea.csv")
ZW, ZH = 1002, 668
REACH = 120  # Maskenbereich in Zonenpixeln um die Gebietsgrenze
PPU = 0.2    # Pixel je Yard auf der Gesamtkarte
MARGIN = 3000  # Yard Meer rund um die Zonen, damit beim Herauszoomen kein leerer Rand entsteht


def grid(cl, folder, name, w, h):
    """Setzt <name>1..n zusammen. w x h ist die Nutzflaeche in Kartenpixeln (Kachelraster 256)."""
    cols, rows = -(-w // 256), -(-h // 256)
    tiles = []
    for i in range(cols * rows):
        t = cl.blp("Interface\\WorldMap\\%s\\%s%d.blp" % (folder, name, i + 1))
        if t is None:
            return None
        tiles.append(t)
    im = Image.new("RGBA", (cols * 256, rows * 256))
    for i, t in enumerate(tiles):
        # HD-Patches liefern groessere Kacheln: auf das 256er-Raster zurueckrechnen
        x, y = i % cols, i // cols
        tw = w - 256 * x if x == cols - 1 else 256
        th = h - 256 * y if y == rows - 1 else 256
        pw = max(16, 1 << (tw - 1).bit_length())
        ph = max(16, 1 << (th - 1).bit_length())
        if t.width > pw or t.height > ph:
            t = t.resize((pw, ph), Image.LANCZOS)
        im.paste(t, (x * 256, y * 256))
    return im.crop((0, 0, w, h))


def distance(mask, limit):
    """Naeherungsweiser Abstand (Pixel) jedes Pixels ausserhalb von mask bis mask, gedeckelt bei limit."""
    d = np.where(mask, 0, limit).astype(np.int16)
    cur = mask.copy()
    for step in range(1, limit):
        p = np.pad(cur, 1)
        nxt = p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
        if step % 2 == 0:  # abwechselnd mit Diagonalen: naehert Kreise an
            nxt |= p[:-2, :-2] | p[:-2, 2:] | p[2:, :-2] | p[2:, 2:]
        d[nxt & ~cur] = step
        cur = nxt
    return d


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", required=True)
    ap.add_argument("--map", type=int, default=1)
    ap.add_argument("--out", default=os.path.join(ROOT, "build", "world"))
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    cl = Client(a.data)

    rows = [r for r in csv.DictReader(open(CSV, encoding="utf-8")) if r["MapID"] == str(a.map)]
    rect = lambda r: dict(l=float(r["LocLeft"]), r=float(r["LocRight"]), t=float(r["LocTop"]), b=float(r["LocBottom"]))
    cont = next(r for r in rows if r["AreaID"] == "0")
    # Staedte (unter 1500 Yards breit) sind eigene Gemaelde und passen nicht ins Gelaende
    zones = [r for r in rows if r["AreaID"] != "0" and r["DisplayMapID"] == "-1"
             and float(r["LocLeft"]) - float(r["LocRight"]) > 1500]

    L = max(float(z["LocLeft"]) for z in zones)
    R = min(float(z["LocRight"]) for z in zones)
    T = max(float(z["LocTop"]) for z in zones)
    B = min(float(z["LocBottom"]) for z in zones)
    L, R, T, B = L + MARGIN, R - MARGIN, T + MARGIN, B - MARGIN

    recs, strs = cl.dbc("WorldMapOverlay")
    meta = dict(width=round((L - R) * PPU), height=round((T - B) * PPU), ppu=PPU, zones=[])

    for z in zones:
        name = z["AreaName"]
        base = grid(cl, name, name, ZW, ZH)
        if base is None:
            print("kein Bild:", name)
            continue
        land = np.zeros((ZH, ZW), bool)
        n = missing = 0
        for r in recs:
            tex = cl.string(strs, r[8])
            w, h, ox, oy = r[9], r[10], r[11], r[12]
            if r[1] != int(z["ID"]) or not tex or not w or not h:
                continue
            o = grid(cl, name, tex, w, h)
            if o is None:
                missing += 1
                continue
            full = Image.new("RGBA", (ZW, ZH))
            full.paste(o, (ox, oy))
            base.alpha_composite(full)
            land |= np.asarray(full)[..., 3] > 60
            n += 1
        # Luecken zwischen den Aufdeck-Stuecken schliessen (aufweiten, wieder schrumpfen)
        grown = distance(land, 15) <= 14
        land |= distance(~grown, 15) >= 14
        sd = np.where(land, distance(~land, REACH), -distance(land, REACH))
        # Pergamentrahmen des Zonenbilds nie verwenden
        yy, xx = np.mgrid[0:ZH, 0:ZW]
        frame = np.minimum(np.minimum(xx, ZW - 1 - xx), np.minimum(yy, ZH - 1 - yy)) - 24
        sd = np.minimum(sd, frame * 2)
        base.convert("RGB").save(os.path.join(a.out, name + ".jpg"), quality=93)
        Image.fromarray(np.clip(sd + 128, 0, 255).astype(np.uint8)).save(os.path.join(a.out, name + "_sd.png"))
        zr = rect(z)
        meta["zones"].append(dict(name=name, x=(L - zr["l"]) * PPU, y=(T - zr["t"]) * PPU,
                                  w=(zr["l"] - zr["r"]) * PPU, h=(zr["t"] - zr["b"]) * PPU))
        print("%-22s %2d Stuecke%s" % (name, n, ", %d fehlen" % missing if missing else ""))

    cname = cont["AreaName"]
    bg = grid(cl, cname, cname, ZW, ZH)
    # Untergrund in Kartengroesse: Kontinentbild ohne Pergamentrand oben/unten, dort Meer gespiegelt
    c = rect(cont)
    k = PPU * (c["l"] - c["r"]) / ZW  # Kartenpixel je Pixel des Kontinentbilds
    cx, cy = (L - c["l"]) * PPU, (T - c["t"]) * PPU
    w, h, inset = meta["width"], meta["height"], 0.05 * ZH
    top, bottom = max(0, round(cy + inset * k)), min(h, round(cy + (ZH - inset) * k))
    inner = bg.convert("RGB").resize((w, bottom - top), Image.BICUBIC,
                                     box=(-cx / k, (top - cy) / k, (w - cx) / k, (bottom - cy) / k))
    full = np.pad(np.asarray(inner), ((top, h - bottom), (0, 0), (0, 0)), mode="reflect")
    Image.fromarray(full).save(os.path.join(a.out, "kontinent.jpg"), quality=93)
    meta["continent"] = dict(x=0, y=0, w=w, h=h)
    json.dump(meta, open(os.path.join(a.out, "meta.json"), "w"), indent=1)
    print("Gesamtkarte:", meta["width"], "x", meta["height"])


if __name__ == "__main__":
    main()
