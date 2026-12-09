#!/usr/bin/env python3
"""Schreibt je Zone ein voll aufgedecktes Kartenbild und seine Gebietsmaske fuer den Editor.

    python3 tools/worldbake/layers.py --data "<WoW>/Data" --name kalimdor

Kontinente: kalimdor, azeroth (Oestliche Koenigreiche), scherbenwelt, nordend.
Ausgabe nach build/world/<name>/ (Blizzard-Material, nicht einchecken).
"""
import argparse
import csv
import json
import os
import re
import statistics
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from client import Client  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CSV = os.path.join(ROOT, "tools", "data", "worldmaparea.csv")
DATA_LUA = os.path.join(ROOT, "TerraZoom", "TerraZoom_Data.lua")
ZW, ZH = 1002, 668
REACH = 120  # Maskenbereich in Zonenpixeln um die Gebietsgrenze
PPU = 0.2    # Pixel je Yard auf der Gesamtkarte
MARGIN = 3000  # Yard Meer rund um die Zonen, damit beim Herauszoomen kein leerer Rand entsteht

# displaced: Zonen, die zu einer anderen Karte gehoeren, aber hier dargestellt werden (Immersangwald auf den Oestl. Koenigreichen)
CONTINENTS = {
    "kalimdor": dict(map=1, displaced=False),
    "azeroth": dict(map=0, displaced=True),
    "scherbenwelt": dict(map=530, displaced=False),
    "nordend": dict(map=571, displaced=False),
}


def carbonite():
    """Zonenrechtecke und Staedte aus TerraZoom_Data.lua (Carbonite-Einheiten, gleicher Massstab wie die Weltkarte)."""
    s = open(DATA_LUA, encoding="utf-8").read()
    out = {}
    for m in re.finditer(r'\["(\w+)"\]=\{set=(\d+),x=([-\d.]+),y=([-\d.]+),w=([\d.]+),h=([\d.]+)([^}]*)\}', s):
        out[m.group(1)] = dict(set=int(m.group(2)), x=float(m.group(3)), y=float(m.group(4)),
                               w=float(m.group(5)), h=float(m.group(6)), cit="cit=1" in m.group(7))
    return out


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


def placement(rows, cfg, carb):
    """Zonen des Kontinents mit Lage auf der Gesamtkarte (Pixel): (Zonen, Staedte, Kontinentzeile, Breite, Hoehe)."""
    big = lambda r: float(r["LocLeft"]) - float(r["LocRight"]) > 1500  # Staedte sind eigene Gemaelde
    normal = [r for r in rows if r["MapID"] == str(cfg["map"]) and r["AreaID"] != "0" and r["DisplayMapID"] == "-1" and big(r)]
    extra = [r for r in rows if cfg["displaced"] and r["DisplayMapID"] == str(cfg["map"]) and r["MapID"] != str(cfg["map"]) and big(r)]
    cont = next(r for r in rows if r["MapID"] == str(cfg["map"]) and r["AreaID"] == "0")

    raw = {}   # Name -> (x, y, w, h) im Rohsystem (Ursprung beliebig)
    for r in normal:
        raw[r["AreaName"]] = [-float(r["LocLeft"]) * PPU, -float(r["LocTop"]) * PPU,
                              (float(r["LocLeft"]) - float(r["LocRight"])) * PPU, (float(r["LocTop"]) - float(r["LocBottom"])) * PPU]
    # Versatz Rohsystem - Carbonite-Daten (je Kontinent konstant); damit lassen sich auch versetzte Zonen setzen
    dxs = [raw[r["AreaName"]][0] - carb[r["AreaName"].lower()]["x"] for r in normal if r["AreaName"].lower() in carb]
    dys = [raw[r["AreaName"]][1] - carb[r["AreaName"].lower()]["y"] for r in normal if r["AreaName"].lower() in carb]
    ox, oy = statistics.median(dxs), statistics.median(dys)
    for r in extra:
        c = carb.get(r["AreaName"].lower())
        if c is None:
            print("keine Daten fuer", r["AreaName"])
            continue
        raw[r["AreaName"]] = [c["x"] + ox, c["y"] + oy, (float(r["LocLeft"]) - float(r["LocRight"])) * PPU,
                              (float(r["LocTop"]) - float(r["LocBottom"])) * PPU]
    zones = normal + [r for r in extra if r["AreaName"] in raw]

    m = MARGIN * PPU
    minx, miny = min(v[0] for v in raw.values()), min(v[1] for v in raw.values())
    width = round(max(v[0] + v[2] for v in raw.values()) - minx + 2 * m)
    height = round(max(v[1] + v[3] for v in raw.values()) - miny + 2 * m)
    shift = lambda x, y: (x - minx + m, y - miny + m)

    placed = []
    for r in zones:
        x, y = shift(raw[r["AreaName"]][0], raw[r["AreaName"]][1])
        placed.append(dict(name=r["AreaName"], id=int(r["ID"]), x=x, y=y, w=raw[r["AreaName"]][2], h=raw[r["AreaName"]][3]))
    sets = {carb[p["name"].lower()]["set"] for p in placed if p["name"].lower() in carb}
    cities = []
    for k, c in carb.items():
        if c["cit"] and c["set"] in sets and k != "scarletenclave":
            x, y = shift(c["x"] + ox, c["y"] + oy)
            cities.append(dict(name=k, x=x, y=y, w=c["w"], h=c["h"]))
    cx, cy = shift(-float(cont["LocLeft"]) * PPU, -float(cont["LocTop"]) * PPU)
    contrect = dict(name=cont["AreaName"], x=cx, y=cy, w=(float(cont["LocLeft"]) - float(cont["LocRight"])) * PPU,
                    h=(float(cont["LocTop"]) - float(cont["LocBottom"])) * PPU)
    return placed, cities, contrect, width, height


def background(cl, cont, width, height):
    """Untergrund in Kartengroesse: Kontinentbild ohne Pergamentrand, ausserhalb das Meer gespiegelt."""
    bg = grid(cl, cont["name"], cont["name"], ZW, ZH).convert("RGB")
    kx, ky = cont["w"] / ZW, cont["h"] / ZH
    ix, iy = 0.05 * ZW, 0.05 * ZH
    l, t = max(0, round(cont["x"] + ix * kx)), max(0, round(cont["y"] + iy * ky))
    r, b = min(width, round(cont["x"] + (ZW - ix) * kx)), min(height, round(cont["y"] + (ZH - iy) * ky))
    inner = bg.resize((r - l, b - t), Image.BICUBIC, box=((l - cont["x"]) / kx, (t - cont["y"]) / ky,
                                                          (r - cont["x"]) / kx, (b - cont["y"]) / ky))
    full = np.pad(np.asarray(inner), ((t, height - b), (l, width - r), (0, 0)), mode="reflect")
    return Image.fromarray(full)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", required=True)
    ap.add_argument("--name", default="kalimdor", choices=sorted(CONTINENTS))
    ap.add_argument("--out", default=os.path.join(ROOT, "build", "world"))
    a = ap.parse_args()
    out = os.path.join(a.out, a.name)
    os.makedirs(out, exist_ok=True)
    cl = Client(a.data)

    rows = list(csv.DictReader(open(CSV, encoding="utf-8")))
    placed, cities, cont, width, height = placement(rows, CONTINENTS[a.name], carbonite())
    recs, strs = cl.dbc("WorldMapOverlay")
    meta = dict(name=a.name, width=width, height=height, ppu=PPU, zones=[], cities=cities)

    for z in placed:
        name = z["name"]
        base = grid(cl, name, name, ZW, ZH)
        if base is None:
            print("kein Bild:", name)
            continue
        land = np.zeros((ZH, ZW), bool)
        n = missing = 0
        for r in recs:
            tex = cl.string(strs, r[8])
            w, h, ox, oy = r[9], r[10], r[11], r[12]
            if r[1] != z["id"] or not tex or not w or not h:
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
        if not n:  # Schlachtfelder, Instanzen und Staedte ohne Aufdeck-Stuecke haben keine Karte zum Einbauen
            print("%-22s uebersprungen (keine Aufdeck-Stuecke)" % name)
            continue
        # Luecken zwischen den Aufdeck-Stuecken schliessen (aufweiten, wieder schrumpfen)
        grown = distance(land, 15) <= 14
        land |= distance(~grown, 15) >= 14
        sd = np.where(land, distance(~land, REACH), -distance(land, REACH))
        # Pergamentrahmen des Zonenbilds nie verwenden
        yy, xx = np.mgrid[0:ZH, 0:ZW]
        frame = np.minimum(np.minimum(xx, ZW - 1 - xx), np.minimum(yy, ZH - 1 - yy)) - 24
        sd = np.minimum(sd, frame * 2)
        base.convert("RGB").save(os.path.join(out, name + ".jpg"), quality=93)
        Image.fromarray(np.clip(sd + 128, 0, 255).astype(np.uint8)).save(os.path.join(out, name + "_sd.png"))
        meta["zones"].append(dict(name=name, x=z["x"], y=z["y"], w=z["w"], h=z["h"]))
        print("%-22s %2d Stuecke%s" % (name, n, ", %d fehlen" % missing if missing else ""))

    background(cl, cont, width, height).save(os.path.join(out, "kontinent.jpg"), quality=93)
    meta["continent"] = dict(x=0, y=0, w=width, h=height)
    json.dump(meta, open(os.path.join(out, "meta.json"), "w"), indent=1)
    print("Gesamtkarte:", width, "x", height)


if __name__ == "__main__":
    main()
