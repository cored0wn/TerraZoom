#!/usr/bin/env python3
"""Zieht Zonenuebergaenge, Instanzeingaenge und Reiseverbindungen aus Leatrix Maps 3.3.5 in tools/data/leatrix.tsv.

Quelle: https://github.com/5Buttons/Leatrix-Maps-3.3.5 (Leatrix_Maps_Icons.lua, Leatrix_Maps_Locale.lua).
Das Repository traegt keine Lizenz; die Uebernahme der Daten ist eine bewusste Entscheidung des Projektinhabers (ADR-0008).
Aufruf: python3 -I tools/extract_leatrix.py <Leatrix_Maps_Icons.lua> <Leatrix_Maps_Locale.lua> [tools/data/leatrix.tsv]
Spalten: zone, art, x, y, name, name_de, unterzeile, unterzeile_de, drehung (Grad im Uhrzeigersinn), ziel, stufen
Flug- und Geisterheilerpunkte werden nicht uebernommen (Flugpunkte kommen aus TaxiNodes, ADR-0010).
"""
import csv
import math
import re
import sys
from pathlib import Path

WM = Path(__file__).parent / 'data' / 'worldmaparea.csv'
KEEP = {'Arrow': 'pfeil', 'Dungeon': 'dungeon', 'Raid': 'raid', 'Dunraid': 'dungeon', 'TravelA': 'reise', 'TravelH': 'reise', 'TravelN': 'reise'}
FAC = {'TravelA': 1, 'TravelH': 2, 'TravelN': 0}


def split_fields(body):
    out, cur, depth, q = [], '', 0, False
    for ch in body:
        if ch == '"':
            q = not q
        if not q:
            if ch in '[{(':
                depth += 1
            elif ch in ']})':
                depth -= 1
            elif ch == ',' and depth == 0:
                out.append(cur.strip())
                cur = ''
                continue
        cur += ch
    out.append(cur.strip())
    return out


def literal(expr, loc):
    """Ausdruck wie L["a"] .. " " .. "b" zu Text; loc uebersetzt die L[...]-Teile."""
    if expr == 'nil':
        return ''
    parts = []
    for m in re.finditer(r'L\["((?:[^"\\]|\\.)*)"\]|"((?:[^"\\]|\\.)*)"', expr):
        parts.append(loc.get(m.group(1), m.group(1)) if m.group(1) is not None else m.group(2))
    return ''.join(parts).replace('|n', ' / ')


def norm(s):
    return s.lower().replace('the ', '').strip()


def entries(text):
    """Alle {"Art", ...}-Eintraege eines Abschnitts (Klammern und Strings beachtet)."""
    for m in re.finditer(r'\{("(?:Arrow|Dungeon|Raid|Dunraid|Travel[AHN])",)', text):
        i, depth, q = m.start(), 0, False
        for j in range(i, len(text)):
            c = text[j]
            if c == '"':
                q = not q
            elif not q and c == '{':
                depth += 1
            elif not q and c == '}':
                depth -= 1
                if depth == 0:
                    yield text[i + 1:j]
                    break


def german(path):
    text = Path(path).read_text(encoding='utf-8')
    block = text[text.index('GameLocale == "deDE"'):]
    block = block[:block.index('\nend')] if '\nend' in block else block
    return {en: de for en, de in re.findall(r'L\["((?:[^"\\]|\\.)*)"\]\s*=\s*"((?:[^"\\]|\\.)*)"', block)}


def main():
    icons = Path(sys.argv[1]).read_text(encoding='utf-8')
    de = german(sys.argv[2])
    dst = Path(sys.argv[3] if len(sys.argv) > 3 else Path(__file__).parent / 'data' / 'leatrix.tsv')
    names = {}
    with open(Path(__file__).parent / 'data' / 'areanames.csv', encoding='utf-8', newline='') as f:
        for r in csv.DictReader(f):
            names[r['AreaID']] = r['Name']
    byname = {}
    with open(WM, encoding='utf-8', newline='') as f:
        for r in csv.DictReader(f):
            if r['AreaID'] in names:
                byname[norm(names[r['AreaID']])] = r['AreaName'].lower()
    if 'howling fjord' in byname:
        byname['howlong fjord'] = byname['howling fjord']   # Schreibfehler in der Quelle
    heads = [(m.start(), m.group(1), m.group(2)) for m in re.finditer(r'--\[\[([^\]]+)\]\]\s*\[(\d+)\]\s*=\s*\{', icons)]
    idname = {i: norm(n.replace('(*)', '')) for _, n, i in heads}
    rows, missing = [], set()
    for k, (pos, name0, zid) in enumerate(heads):
        zone = byname.get(norm(name0.replace('(*)', '')))
        if not zone:
            missing.add(name0)
            continue
        end = heads[k + 1][0] if k + 1 < len(heads) else len(icons)
        for e in entries(icons[pos:end]):
            f = split_fields(e)
            art = f[0].strip('"')
            x, y = float(f[1]), float(f[2])
            name, sub = literal(f[3], {}), literal(f[4], {})
            name_de, sub_de = literal(f[3], de), literal(f[4], de)
            rot, target, lv = '', '', ''
            if art == 'Arrow' and len(f) < 13:
                missing.add('Pfeil unvollstaendig: ' + e[:60])
                continue
            if art == 'Arrow':
                rot = str(round((-math.degrees(float(f[11]))) % 360))
                target = byname.get(idname.get(f[12], ''), '')
                if not target:
                    missing.add('Ziel ' + f[12])
                    continue
            elif art.startswith('Travel'):
                target = byname.get(idname.get(f[12], ''), '') if len(f) > 12 else ''
                lv = str(FAC[art])
            else:
                lv = '/'.join(f[7:11])
            rows.append([zone, KEEP[art], x, y, name, name_de, sub, sub_de, rot, target, lv])
    if missing:
        print('ohne Zuordnung:', sorted(missing))
    with open(dst, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, delimiter='\t')
        w.writerow(['zone', 'art', 'x', 'y', 'name', 'name_de', 'unterzeile', 'unterzeile_de', 'drehung', 'ziel', 'stufen_oder_fraktion'])
        w.writerows(rows)
    import collections
    print(dict(collections.Counter(r[1] for r in rows)))


if __name__ == '__main__':
    main()
