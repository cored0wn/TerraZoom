#!/usr/bin/env python3
"""Erzeugt TerraZoom_Info.lua (Level, Angeln, Kräuterkunde, Bergbau je Zone).

Aufruf:
  python3 -I gen_zoneinfo.py <Carbonite.lua> <Gatherer-Ordner> <GatherMate_Data-Ordner> <Ausgabe.lua>

Quellen (ADR-0008):
- Level: Tabelle LEVELS unten (Zones by level (original), Stand WotLK, warcraft.wiki.gg)
- Angeln: ``Fis=`` je Zone aus Carbonite 3.34
- Kraeuter/Bergbau: kleinster/groesster Skill der Knoten je Zone. Knoten je Zone aus
  GatherMate_Data (HerbalismData.lua, MiningData.lua), Skill je Knotenart aus
  Gatherer/GatherConstants.lua (SkillLevel).
Liest nur Daten, keinen Programmcode. Die Ausgabe ist reproduzierbar (sortiert).
"""
import math
import re
import sys
from pathlib import Path

# Knotenarten mit weniger Fundstellen je Zone gelten als Datenrauschen (Fehlzuordnungen).
MIN_NODES = 3
# Mindestbreite eines Skill-Bereichs (Kraeuter/Bergbau) und Obergrenze des Skills in 3.3.5a.
MIN_SPAN = 10
MAX_SKILL = 450

# Level-Bereiche je Karten-Datei (Ove1, kleingeschrieben). Staedte und Gebiete ohne Eintrag fehlen absichtlich.
LEVELS = {
    'azuremystisle': (1, 10), 'dunmorogh': (1, 10), 'durotar': (1, 10), 'elwynn': (1, 10),
    'eversongwoods': (1, 10), 'mulgore': (1, 10), 'teldrassil': (1, 10), 'tirisfal': (1, 10),
    'bloodmystisle': (10, 20), 'darkshore': (10, 20), 'ghostlands': (10, 20), 'lochmodan': (10, 20),
    'silverpine': (10, 20), 'westfall': (10, 20),
    'barrens': (10, 25), 'redridge': (15, 25), 'stonetalonmountains': (15, 27),
    'ashenvale': (18, 30), 'duskwood': (18, 30), 'hilsbrad': (20, 30), 'wetlands': (20, 30),
    'thousandneedles': (25, 35),
    'alterac': (30, 40), 'arathi': (30, 40), 'desolace': (30, 40), 'stranglethorn': (30, 45),
    'dustwallow': (35, 45), 'badlands': (35, 45), 'swampofsorrows': (35, 45),
    'feralas': (40, 50), 'hinterlands': (40, 50), 'tanaris': (40, 50), 'searinggorge': (45, 50),
    'aszhara': (45, 55), 'blastedlands': (45, 55), 'ungorocrater': (48, 55), 'felwood': (48, 55),
    'burningsteppes': (50, 58), 'westernplaguelands': (51, 58), 'easternplaguelands': (53, 60),
    'winterspring': (53, 60), 'scarletenclave': (55, 58), 'deadwindpass': (55, 60),
    'moonglade': (55, 60), 'silithus': (55, 60),
    'hellfire': (58, 63), 'zangarmarsh': (60, 64), 'terokkarforest': (62, 65), 'nagrand': (64, 67),
    'bladesedgemountains': (65, 68), 'netherstorm': (67, 70), 'shadowmoonvalley': (67, 70),
    'boreantundra': (68, 72), 'howlingfjord': (68, 72), 'sunwell': (70, 73),
    'dragonblight': (71, 75), 'grizzlyhills': (73, 75), 'zuldrak': (74, 76),
    'sholazarbasin': (76, 78), 'crystalsongforest': (77, 80), 'hrothgarslanding': (77, 80),
    'icecrownglacier': (77, 80), 'thestormpeaks': (77, 80), 'lakewintergrasp': (77, 80),
}

# Korrekturen fuer Luecken in GatherMate_Data (je Karte und Feld; ersetzen den berechneten Wert).
# Nur eintragen, was verifiziert ist (Spec-Stichprobe oder Ingame-Pruefung), nie raten.
OVERRIDES = {
    'dragonblight': {'mine': (350, 450)},   # Abnahmekriterium P2; GatherMate_Data kennt dort nur Kobalt
}

# GatherMate-Knoten-ID -> Schluessel in Gatherer SkillLevel
MINE = {
    201: 'ORE_COPPER', 202: 'ORE_TIN', 203: 'ORE_IRON', 204: 'ORE_SILVER', 205: 'ORE_GOLD',
    206: 'ORE_MITHRIL', 207: 'ORE_MITHRIL', 208: 'ORE_TRUESILVER', 209: 'ORE_SILVER',
    210: 'ORE_GOLD', 211: 'ORE_TRUESILVER', 212: 'ORE_RTHORIUM', 213: 'ORE_THORIUM',
    214: 'ORE_THORIUM', 215: 'ORE_RTHORIUM', 217: 'ORE_DARKIRON', 218: 'ORE_BLOODSTONE',
    219: 'ORE_INCENDICITE', 220: 'ORE_INDURIUM', 221: 'ORE_FELIRON', 222: 'ORE_ADAMANTITE',
    223: 'ORE_RADAMANTITE', 224: 'ORE_KHORIUM', 227: 'ORE_NETHERCITE', 228: 'ORE_COBALT',
    229: 'ORE_RCOBALT', 230: 'ORE_TITANIUM', 231: 'ORE_SARONITE', 232: 'ORE_RSARONITE',
}
HERB = {
    401: 'PEACEBLOOM', 402: 'SILVERLEAF', 403: 'EARTHROOT', 404: 'MAGEROYAL', 405: 'BRIARTHORN',
    407: 'STRANGLEKELP', 408: 'BRUISEWEED', 409: 'WILDSTEELBLOOM', 410: 'GRAVEMOSS',
    411: 'KINGSBLOOD', 412: 'LIFEROOT', 413: 'FADELEAF', 414: 'GOLDTHORN', 415: 'KHADGARSWHISKER',
    416: 'WINTERSBITE', 417: 'FIREBLOOM', 418: 'PURPLELOTUS', 420: 'ARTHASTEAR', 421: 'SUNGRASS',
    422: 'BLINDWEED', 423: 'GHOSTMUSHROOM', 424: 'GROMSBLOOD', 425: 'GOLDENSANSAM',
    426: 'DREAMFOIL', 427: 'MOUNTAINSILVERSAGE', 428: 'PLAGUEBLOOM', 429: 'ICECAP',
    431: 'BLACKLOTUS', 432: 'FELWEED', 433: 'DREAMINGGLORY', 434: 'TEROCONE',
    436: 'BLOODTHISTLE', 437: 'MANATHISTLE', 438: 'NETHERBLOOM', 439: 'NIGHTMAREVINE',
    440: 'RAGVEIL', 441: 'FLAMECAP', 442: 'NETHERDUST', 443: 'ADDERSTONGUE', 446: 'GOLDCLOVER',
    447: 'ICETHORN', 448: 'LICHBLOOM', 449: 'TALANDRASROSE', 450: 'TIGERLILY', 451: 'FIRETHORN',
    452: 'FROZENHERB', 453: 'FROSTLOTUS',
}
HERB = dict((k, 'HERB_' + v) for k, v in HERB.items())


def read(path):
    return Path(path).read_bytes().decode('latin-1')


def carbonite_zones(text):
    """{ove: {'fis': n|None, 'cit': bool}} aus Map.MWI."""
    i = text.index('Map.MWI=')
    j = text.index('{', i)
    depth = 0
    for k in range(j, len(text)):
        if text[k] == '{':
            depth += 1
        elif text[k] == '}':
            depth -= 1
            if depth == 0:
                block = text[j:k + 1]
                break
    zones = {}
    for m in re.finditer(r'\[(\d+)\]=\{([^{}]*)\}', block):
        zid, body = int(m.group(1)), m.group(2)
        ove = re.search(r'Ove1="([^"]+)"', body)
        if not ove or not (1001 <= zid < 5000):
            continue
        key = ove.group(1).lower()
        if key in zones:       # doppelte Karte (z. B. Dalaran-Untergrund)
            continue
        fis = re.search(r'Fis=(\d+)', body)
        nam = re.search(r'Nam="([^"]*)"', body)
        zones[key] = dict(fis=int(fis.group(1)) if fis else None, cit='Cit=true' in body,
                          nam=nam.group(1) if nam else None)
    return zones


def skill_levels(path):
    sk = {}
    for k, v in re.findall(r'\["((?:ORE|HERB)_[A-Z]+)"\]\s*=\s*(\d+)', read(path)):
        sk[k] = int(v)   # spaetere Eintraege (WotLK) ueberschreiben nichts, Schluessel sind eindeutig
    return sk


def gm_zone_names(constants_path):
    """GatherMate-Zonen-ID -> kleingeschriebener Kartenname (Schluessel von zone_data)."""
    text = read(constants_path)
    start = text.index('local zone_data = {')
    text = text[start:text.index('\n}', start)]   # nur die Tabelle zone_data
    out = {}
    for name, zid in re.findall(r'^\t(\w+)\s*=\s*\{[^}]*?(\d+),?\s*\}', text, re.M):
        out.setdefault(int(zid), name.lower())
    return out


def gm_nodes(path, ids):
    """{zone_id: {node_id: anzahl}} aus einer GatherMate_Data-Datei."""
    res = {}
    cur = None
    for line in read(path).splitlines():
        m = re.match(r'^\t\[(\d+)\] = --', line)
        if m:
            cur = int(m.group(1))
            res[cur] = {}
            continue
        m = re.match(r'^\t\t\[\d+\] = (\d+)', line)
        if m and cur is not None:
            nid = int(m.group(1))
            if nid in ids:
                res[cur][nid] = res[cur].get(nid, 0) + 1
    return res


def span(counts, mapping, sk):
    vals = []
    for nid, n in counts.items():
        if n >= MIN_NODES:
            vals.append(sk[mapping[nid]])
    if not vals:
        return None
    lo, hi = min(vals), max(vals)
    if hi - lo < MIN_SPAN:          # Bereiche sind mindestens MIN_SPAN Punkte breit
        hi = lo + MIN_SPAN
        if hi > MAX_SKILL:
            hi, lo = MAX_SKILL, MAX_SKILL - MIN_SPAN
    return (lo, hi)


def german_names(carbonite_path):
    """{englisch: deutsch} aus Carbonite/Localization.lua (deDE-Block)."""
    text = read(Path(carbonite_path).parent / 'Localization.lua')
    block = text[text.index('GetLocale() == "deDE"'):text.index('GetLocale() == "frFR"')]
    out = {}
    for en, de in re.findall(r'\["([^"]+)"\]\s*=\s*"((?:[^"\\]|\\.)*)"', block):
        raw = re.sub(r'\\(\d{1,3})', lambda m: chr(int(m.group(1))), de)
        try:
            out[en] = raw.encode('latin-1').decode('utf-8')
        except UnicodeError:
            out[en] = raw
    return out


def zone_rects(path):
    """{key: (set, x, y, w, h, cit)} aus der generierten TerraZoom_Data.lua."""
    z = {}
    for m in re.finditer(r'\["(\w+)"\]=\{set=(\d+),x=([-\d.]+),y=([-\d.]+),w=([-\d.]+),h=([-\d.]+)(,cit=1)?\}', read(path)):
        n, st, x, y, w, h, c = m.groups()
        z[n] = (int(st), float(x), float(y), float(w), float(h), bool(c))
    return z


def read_exits(path):
    pairs, pos = [], {}
    for line in Path(path).read_text(encoding='utf-8').splitlines():
        line = line.split('#')[0].split()
        if len(line) == 2:
            pairs.append((line[0], line[1]))
        elif len(line) >= 5 and line[0] == 'pos':
            pos[(line[1], line[2])] = [float(v) for v in line[3:]]
    return pairs, pos


def compass(dx, dy):
    """Winkel in Grad, im Uhrzeigersinn, 0 = oben (y waechst nach unten)."""
    return (math.degrees(math.atan2(dx, -dy)) + 360) % 360


def exit_arrow(a, b, rects):
    """Pfeil an Zone a in Richtung Zone b: (x%, y%, rot). Naeherung aus den Zonenrechtecken."""
    _, xa, ya, wa, ha, _ = rects[a]
    _, xb, yb, wb, hb, _ = rects[b]
    cax, cay = xa + wa / 2, ya + ha / 2
    # Zielpunkt: Mitte der Ueberlappung, sonst Mitte von b
    ox0, ox1 = max(xa, xb), min(xa + wa, xb + wb)
    oy0, oy1 = max(ya, yb), min(ya + ha, yb + hb)
    if ox1 > ox0 and oy1 > oy0:
        tx, ty = (ox0 + ox1) / 2, (oy0 + oy1) / 2
    else:
        tx, ty = xb + wb / 2, yb + hb / 2
    dx, dy = tx - cax, ty - cay
    if dx == 0 and dy == 0:
        dx, dy = (xb + wb / 2) - cax, (yb + hb / 2) - cay
    # Strahl von der Mitte bis zum Rand von a
    k = min((wa / 2) / abs(dx) if dx else 1e9, (ha / 2) / abs(dy) if dy else 1e9)
    px, py = cax + dx * k, cay + dy * k
    x = min(max((px - xa) / wa * 100, 3), 97)
    y = min(max((py - ya) / ha * 100, 3), 97)
    return round(x, 1), round(y, 1), round(compass(dx, dy)) % 360


def lua_range(r):
    return '{%d,%d}' % r


def main():
    carbonite, gatherer, gm_data, dst = sys.argv[1:5]
    zones = carbonite_zones(read(carbonite))
    sk = skill_levels(Path(gatherer) / 'GatherConstants.lua')
    for m in (MINE, HERB):
        missing = [v for v in m.values() if v not in sk]
        if missing:
            sys.exit('Skill fehlt in GatherConstants.lua: %s' % sorted(set(missing)))
    # GatherMate-Konstanten liegen im GatherMate-Addon neben GatherMate_Data
    gm_consts = Path(gm_data).parent / 'GatherMate' / 'Constants.lua'
    names = gm_zone_names(gm_consts)
    mine = gm_nodes(Path(gm_data) / 'MiningData.lua', MINE)
    herb = gm_nodes(Path(gm_data) / 'HerbalismData.lua', HERB)

    info = {}
    unknown = [k for k in LEVELS if k not in zones]
    if unknown:
        sys.exit('LEVELS nennt Karten ohne Carbonite-Zone: %s' % unknown)
    for key, z in zones.items():
        e = {}
        if key in LEVELS and not z['cit']:
            e['lvl'] = LEVELS[key]
        if z['fis'] is not None:
            e['fish'] = z['fis']
        info[key] = e
    for zid, counts in mine.items():
        key = names.get(zid)
        if key in info:
            r = span(counts, MINE, sk)
            if r:
                info[key]['mine'] = r
    for zid, counts in herb.items():
        key = names.get(zid)
        if key in info:
            r = span(counts, HERB, sk)
            if r:
                info[key]['herb'] = r

    for key, fields in OVERRIDES.items():
        if key not in info:
            sys.exit('OVERRIDES nennt unbekannte Karte: %s' % key)
        info[key].update(fields)

    de = german_names(carbonite)
    for key, z in zones.items():
        if z['nam'] and key in info:
            info[key]['nm'] = (z['nam'], de.get(z['nam'], z['nam']))
    rects = zone_rects(Path(dst).parent / 'TerraZoom_Data.lua')
    pairs, pos = read_exits(Path(__file__).parent / 'data' / 'exits.txt')
    for a, b in pairs:
        for n in (a, b):
            if n not in rects or n not in info:
                sys.exit('exits.txt: unbekannte Karte %s' % n)
            if rects[n][5]:
                sys.exit('exits.txt: Stadt %s hat keine Uebergaenge' % n)
        if rects[a][0] != rects[b][0]:
            sys.exit('exits.txt: %s und %s liegen auf verschiedenen Kartensaetzen' % (a, b))
        for src, dstz in ((a, b), (b, a)):
            x, y, rot = exit_arrow(src, dstz, rects)
            if (src, dstz) in pos:
                v = pos[(src, dstz)]
                x, y = v[0], v[1]
                rot = round(v[2]) if len(v) > 2 else rot
            info[src].setdefault('exits', []).append((x, y, dstz, rot))

    out = ['-- Automatisch erzeugt (tools/gen_zoneinfo.py) aus Carbonite 3.34, GatherMate_Data und Gatherer. Nicht von Hand aendern.',
           'TerraZoomInfo = {']
    for key in sorted(info):
        e = info[key]
        if not e:
            continue
        parts = []
        if 'lvl' in e:
            parts.append('lvl=' + lua_range(e['lvl']))
        if 'fish' in e:
            parts.append('fish=%d' % e['fish'])
        if 'herb' in e:
            parts.append('herb=' + lua_range(e['herb']))
        if 'mine' in e:
            parts.append('mine=' + lua_range(e['mine']))
        if 'nm' in e:
            parts.append('nm={"%s","%s"}' % e['nm'])
        if 'exits' in e:
            parts.append('exits={%s}' % ','.join('{%s,%s,"%s",%d}' % (x, y, t, r) for x, y, t, r in sorted(e['exits'], key=lambda v: v[2])))
        out.append('["%s"]={%s},' % (key, ','.join(parts)))
    out.append('}')
    Path(dst).write_text('\n'.join(out) + '\n', encoding='utf-8', newline='\n')

    print('Zonen mit Daten: %d, ohne Level (ausser Staedte): %s' % (
        sum(1 for e in info.values() if e),
        sorted(k for k, e in info.items() if 'lvl' not in e and not zones[k]['cit'])), file=sys.stderr)


main()
