#!/usr/bin/env python3
"""Zeichnet die Marker-Icons fuer Reisepunkte (TerraZoom/assets/Poi*.tga, 32x32, unkomprimiert).
Stil der Retail-Kartenmarker: goldener Ring, dunkles Innenfeld mit Farbverlauf, goldenes Symbol mit dunkler Kontur.
Eigene Grafiken, damit die Anzeige nicht von Texturpfaden des Clients abhaengt.
Aufruf: python3 tools/gen_icons.py   (braucht Pillow)"""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / 'TerraZoom' / 'assets'
S, N = 16, 32          # Zeichnung mit 16-fachem Supersampling
GOLD = (250, 205, 60, 255)
DARK = (40, 20, 5, 255)


def p(*pts):
    return [(x * S, y * S) for x, y in pts]


def badge(center_in, center_out, draw_symbol, name):
    im = Image.new('RGBA', (N * S, N * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((1 * S, 1 * S, 31 * S, 31 * S), fill=(15, 8, 4, 255))
    d.ellipse((2 * S, 2 * S, 30 * S, 30 * S), fill=(200, 160, 40, 255))
    d.ellipse((4 * S, 4 * S, 28 * S, 28 * S), fill=(15, 8, 4, 255))
    g = Image.new('RGBA', im.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(g)
    for i in range(12, 0, -1):          # radialer Verlauf, hell in der Mitte
        t = i / 12
        c = tuple(int(center_in[k] * (1 - t) + center_out[k] * t) for k in range(3))
        r, cx, cy = 11.5 * t * S, 16 * S, 16 * S
        gd.ellipse((cx - r, cy - r, cx + r, cy + r), fill=c + (255,))
    m = Image.new('L', im.size, 0)
    ImageDraw.Draw(m).ellipse((4.6 * S, 4.6 * S, 27.4 * S, 27.4 * S), fill=255)
    im.paste(g, (0, 0), m)
    draw_symbol(ImageDraw.Draw(im))
    im.resize((N, N), Image.LANCZOS).save(OUT / (name + '.tga'))


def outlined(d, fn):
    """Symbol zuerst viermal dunkel versetzt (Kontur), dann golden."""
    for dx, dy in ((1.1, 0), (-1.1, 0), (0, 1.1), (0, -1.1)):
        fn(d, DARK, dx, dy)
    fn(d, GOLD, 0, 0)


def boat(d):
    def f(d, c, dx, dy):
        o = lambda x, y: (x + dx, y + dy)
        d.polygon(p(o(7, 19), o(25, 19), o(21.5, 24), o(10.5, 24)), fill=c)
        d.polygon(p(o(15, 7), o(15, 17.5), o(9, 17.5)), fill=c)
        d.polygon(p(o(17, 9), o(17, 17.5), o(23, 17.5)), fill=c)
    outlined(d, f)


def zeppelin(d):
    def f(d, c, dx, dy):
        o = lambda x, y: (x + dx, y + dy)
        d.ellipse(p(o(8, 8.5), o(26, 18.5)), fill=c)
        d.polygon(p(o(9.5, 11), o(6, 8), o(6, 13)), fill=c)
        d.polygon(p(o(9.5, 16), o(6, 13), o(6, 18)), fill=c)
        d.rectangle(p(o(13, 20), o(21, 24)), fill=c)
    outlined(d, f)


def portal(d):
    def f(d, c, dx, dy):
        d.rounded_rectangle(((10 + dx) * S, (8 + dy) * S, (22 + dx) * S, (23.5 + dy) * S), radius=6 * S,
                            outline=c, width=int(2.2 * S))
        d.rectangle(((8.5 + dx) * S, (22 + dy) * S, (23.5 + dx) * S, (24 + dy) * S), fill=c)
    outlined(d, f)
    for k in range(3):
        d.arc((13 * S, 11 * S, 19 * S, 21 * S), k * 120, k * 120 + 90, fill=(190, 140, 255, 255), width=int(1.5 * S))
    d.ellipse((14.6 * S, 14.6 * S, 17.4 * S, 17.4 * S), fill=(240, 225, 255, 255))


def wings(d):      # Flugpunkt: Greif im Flug von vorn, Fluegel nach oben geschwungen mit Federspitzen
    def f(d, c, dx, dy):
        for sign in (1, -1):
            o = lambda x, y: (16 + sign * (x - 16) + dx, y + dy)
            d.polygon(p(o(16.5, 15), o(19, 11), o(23, 8.5), o(27.5, 7.5), o(26, 10), o(28, 11),
                        o(25.5, 13), o(27, 15), o(24, 16.5), o(24.5, 19), o(20, 18.5), o(17, 22)), fill=c)
        d.ellipse(p((14.3 + dx, 11 + dy), (17.7 + dx, 24 + dy)), fill=c)
        d.polygon(p((16 + dx, 24 + dy), (13.5 + dx, 26 + dy), (18.5 + dx, 26 + dy)), fill=c)
    outlined(d, f)


def mug(d):        # Gasthaus: Krug mit Schaum und Henkel
    def f(d, c, dx, dy):
        d.rounded_rectangle(((9 + dx) * S, (12 + dy) * S, (21 + dx) * S, (24 + dy) * S), radius=1.5 * S, fill=c)
        d.arc(((18.5 + dx) * S, (13.5 + dy) * S, (25.5 + dx) * S, (21.5 + dy) * S), 270, 90, fill=c, width=int(2 * S))
        for cx in (11.5, 15, 18.5):
            d.ellipse(((cx - 2.3 + dx) * S, (8.5 + dy) * S, (cx + 2.3 + dx) * S, (13.5 + dy) * S), fill=c)
    outlined(d, f)
    d.line(p((12.5, 16), (12.5, 21.5)), fill=(150, 90, 20, 255), width=int(1.3 * S))
    d.line(p((17.5, 16), (17.5, 21.5)), fill=(150, 90, 20, 255), width=int(1.3 * S))


badge((60, 140, 70), (10, 45, 20), wings, 'PoiFlug')
badge((130, 50, 40), (50, 15, 15), boat, 'PoiSchiff')
badge((130, 50, 40), (50, 15, 15), zeppelin, 'PoiZeppelin')
badge((150, 90, 230), (45, 15, 90), portal, 'PoiPortal')
badge((190, 110, 40), (70, 30, 10), mug, 'PoiGasthaus')


def skull(d):      # Instanz: Totenschaedel
    def f(d, c, dx, dy):
        d.ellipse(((8.5 + dx) * S, (7 + dy) * S, (23.5 + dx) * S, (20 + dy) * S), fill=c)
        d.rounded_rectangle(((12 + dx) * S, (17 + dy) * S, (20 + dx) * S, (24 + dy) * S), radius=1.2 * S, fill=c)
    outlined(d, f)
    dk = (40, 20, 5, 255)
    d.ellipse((11 * S, 11.5 * S, 14.6 * S, 15.5 * S), fill=dk)
    d.ellipse((17.4 * S, 11.5 * S, 21 * S, 15.5 * S), fill=dk)
    d.polygon(p((16, 15.5), (14.7, 18), (17.3, 18)), fill=dk)
    for x in (14, 16, 18):
        d.line(p((x, 20.5), (x, 23.5)), fill=dk, width=int(0.7 * S))


badge((120, 120, 130), (30, 30, 40), skull, 'PoiInstanz')
