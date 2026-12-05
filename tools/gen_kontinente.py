#!/usr/bin/env python3
"""Erzeugt TerraZoom/TerraZoom_Kontinente.lua: Lage der Blizzard-Kontinentkarten (Interface\\WorldMap\\<Name>\\<Name>1..12)
in den Weltkoordinaten von TerraZoom_Data.lua (Carbonite). Carbonite = Yards / 5 mit einem Versatz je Kartensatz;
der Versatz wird aus den Zonen bestimmt, die in WorldMapArea (tools/data/worldmaparea.csv) und in den Zonendaten vorkommen.
Aufruf: python3 -I tools/gen_kontinente.py TerraZoom/TerraZoom_Data.lua TerraZoom/TerraZoom_Kontinente.lua"""
import csv
import re
import statistics
import sys
from pathlib import Path

DATA = Path(__file__).parent / 'data'
# Kartensatz (set in TerraZoom_Data) -> (MapID, Ordner der Kontinentkarte)
SETS = {'1': ('1', 'Kalimdor'), '2': ('0', 'Azeroth'), '3': ('530', 'Expansion01'), '4': ('571', 'Northrend')}


def main():
    text = Path(sys.argv[1]).read_text(encoding='utf-8')
    zones = {m.group(1): dict(re.findall(r'(\w+)=([-\d.]+)', m.group(2)))
             for m in re.finditer(r'\["(\w+)"\]=\{([^}]*)\}', text[text.index('zones = {'):])}
    rows = list(csv.DictReader(open(DATA / 'worldmaparea.csv', encoding='utf-8')))
    key = lambda n: re.sub(r'[^a-z]', '', n.lower())
    by = {(r['MapID'], key(r['AreaName'])): r for r in rows}
    out = ['-- Automatisch erzeugt mit tools/gen_kontinente.py (WorldMapArea, Zonendaten). Nicht von Hand aendern.',
           'TerraZoomKontinente = {']
    for s, (mapid, art) in SETS.items():
        dx, dy = [], []
        for k, z in zones.items():
            if z['set'] != s or (mapid, k) not in by:
                continue
            r = by[(mapid, k)]
            dx.append(float(z['x']) + 0.2 * float(r['LocLeft']))
            dy.append(float(z['y']) + 0.2 * float(r['LocTop']))
        c = next(r for r in rows if r['MapID'] == mapid and r['AreaID'] == '0')
        L, R, T, B = (float(c[k]) for k in ('LocLeft', 'LocRight', 'LocTop', 'LocBottom'))
        ox, oy = statistics.median(dx), statistics.median(dy)
        out.append('[%s]={art="%s",x=%.4f,y=%.4f,w=%.4f,h=%.4f},' % (s, art, -0.2 * L + ox, -0.2 * T + oy, (L - R) / 5, (T - B) / 5))
    out.append('}')
    Path(sys.argv[2]).write_text('\n'.join(out) + '\n', encoding='utf-8')
    print('\n'.join(out))


main()
