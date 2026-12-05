#!/usr/bin/env python3
"""Zeichnet die Marker-Icons fuer Reisepunkte (TerraZoom/assets/Poi*.tga, 32x32, unkomprimiert).
Eigene Grafiken, damit die Anzeige nicht von Texturpfaden des Clients abhaengt.
Aufruf: python3 tools/gen_icons.py   (braucht Pillow)"""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / 'TerraZoom' / 'assets'
S, N = 8, 32          # Zeichnung mit 8-fachem Supersampling


def badge(color, draw_symbol, name):
    im = Image.new('RGBA', (N * S, N * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((1 * S, 1 * S, 31 * S, 31 * S), fill=(20, 20, 20, 255))
    d.ellipse((3 * S, 3 * S, 29 * S, 29 * S), fill=color + (255,))
    draw_symbol(d)
    im.resize((N, N), Image.LANCZOS).save(OUT / (name + '.tga'))


def p(*pts):
    return [(x * S, y * S) for x, y in pts]


def wing(d):       # Flugpunkt: Fluegelpaar
    w = (255, 255, 255, 255)
    d.polygon(p((16, 11), (8, 8), (5, 14), (11, 17), (16, 22)), fill=w)
    d.polygon(p((16, 11), (24, 8), (27, 14), (21, 17), (16, 22)), fill=w)
    d.ellipse(p((14, 9), (18, 13)), fill=(60, 60, 60, 255))


def boat(d):       # Schiff: Rumpf und Segel
    w = (255, 255, 255, 255)
    d.polygon(p((6, 19), (26, 19), (22, 25), (10, 25)), fill=w)
    d.polygon(p((16, 6), (16, 17), (8, 17)), fill=w)
    d.polygon(p((17, 8), (17, 17), (24, 17)), fill=w)


def zeppelin(d):   # Zeppelin: Ballon und Gondel
    w = (255, 255, 255, 255)
    d.ellipse(p((4, 8), (28, 20)), fill=w)
    d.rectangle(p((13, 21), (19, 25)), fill=w)
    d.line(p((12, 19), (14, 21)), fill=w, width=S)
    d.line(p((20, 19), (18, 21)), fill=w, width=S)


# Flugpunkte nutzen das Blizzard-Icon (TaxiFrame), siehe TerraZoom_Reise.lua
badge((40, 90, 190), boat, 'PoiSchiff')
badge((190, 60, 45), zeppelin, 'PoiZeppelin')
