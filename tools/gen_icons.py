#!/usr/bin/env python3
"""Zeichnet die Marker-Icons fuer Reisepunkte (TerraZoom/assets/Poi*.tga, 32x32, unkomprimiert).
Eigene Grafiken, damit die Anzeige nicht von Texturpfaden des Clients abhaengt.
Aufruf: python3 tools/gen_icons.py   (braucht Pillow)"""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / 'TerraZoom' / 'assets'
S, N = 8, 32          # Zeichnung mit 8-fachem Supersampling


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def badge(top, bottom, draw_symbol, name):
    """Runde, glaenzende Plakette im Stil der Blizzard-Flugpunkte: heller Ring, Farbverlauf, Glanzlicht."""
    im = Image.new('RGBA', (N * S, N * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((1 * S, 1 * S, 31 * S, 31 * S), fill=(25, 20, 10, 255))          # dunkler Rand
    d.ellipse((2 * S, 2 * S, 30 * S, 30 * S), fill=(235, 200, 110, 255))       # goldener Ring
    # Farbverlauf in der Plakette
    body = Image.new('RGBA', im.size, (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    for y in range(4 * S, 28 * S):
        bd.line((0, y, N * S, y), fill=lerp(top, bottom, (y - 4 * S) / (24 * S)) + (255,))
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).ellipse((4 * S, 4 * S, 28 * S, 28 * S), fill=255)
    im.paste(body, (0, 0), mask)
    # Glanzlicht oben links
    gl = Image.new('RGBA', im.size, (0, 0, 0, 0))
    ImageDraw.Draw(gl).ellipse((7 * S, 5 * S, 21 * S, 13 * S), fill=(255, 255, 255, 70))
    im.alpha_composite(gl)
    d = ImageDraw.Draw(im)
    draw_symbol(d)
    im.resize((N, N), Image.LANCZOS).save(OUT / (name + '.tga'))


def p(*pts):
    return [(x * S, y * S) for x, y in pts]


W = (255, 255, 255, 255)
SH = (0, 0, 0, 110)      # Schatten unter dem Symbol


def shadowed(d, fn):
    fn(d, SH, 0.8)
    fn(d, W, 0)


def boat(d):       # Schiff: Rumpf und zwei Segel
    def draw(d, c, o):
        d.polygon(p((6, 19 + o), (26, 19 + o), (22, 24.5 + o), (10, 24.5 + o)), fill=c)
        d.polygon(p((15, 6 + o), (15, 17.5 + o), (8, 17.5 + o)), fill=c)
        d.polygon(p((17, 8 + o), (17, 17.5 + o), (24, 17.5 + o)), fill=c)
        d.line(p((16, 5.5 + o), (16, 19 + o)), fill=c, width=int(S * 0.7))
    shadowed(d, draw)


def zeppelin(d):   # Zeppelin: Ballon mit Flosse, Gondel und Haltegurten
    def draw(d, c, o):
        d.ellipse(p((8, 8 + o), (26, 18 + o)), fill=c)
        d.polygon(p((9, 11 + o), (6, 8 + o), (6, 12 + o)), fill=c)
        d.polygon(p((9, 15 + o), (6, 12 + o), (6, 17 + o)), fill=c)
        d.rectangle(p((13, 20.5 + o), (21, 24.5 + o)), fill=c)
        d.line(p((13, 17 + o), (14.5, 20.5 + o)), fill=c, width=int(S * 0.8))
        d.line(p((21, 17 + o), (19.5, 20.5 + o)), fill=c, width=int(S * 0.8))
    shadowed(d, draw)
    d.line(p((12, 13), (23, 13)), fill=(150, 45, 35, 255), width=int(S * 0.8))   # Zierstreifen


# Flugpunkte nutzen das Blizzard-Icon (TaxiFrame), siehe TerraZoom_Reise.lua
badge((90, 160, 235), (25, 60, 150), boat, 'PoiSchiff')
badge((235, 110, 80), (140, 30, 25), zeppelin, 'PoiZeppelin')
