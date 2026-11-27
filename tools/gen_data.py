#!/usr/bin/env python3
"""Erzeugt TerraZoom_Data.lua aus den Kartendaten von Carbonite 3.34.

Aufruf: python3 -I gen_data.py <Carbonite.lua> <Ausgabe.lua>
Liest nur Daten (Zonen-Rechtecke, Kachelnamen), keinen Programmcode.
"""
import re
import sys

src, dst = sys.argv[1], sys.argv[2]
data = open(src, 'rb').read().decode('latin-1')

DXO, DYO = -3500.0, -2010.0
BXO, BYO = -503.0, 516.0   # Map.BXO/Map.BYO in Carbonite (Quel'Thalas-Zonen)


def num(expr):
    expr = expr.strip().replace('Map.DXO', '(%r)' % DXO).replace('Map.DYO', '(%r)' % DYO)\
        .replace('Map.BXO', '(%r)' % BXO).replace('Map.BYO', '(%r)' % BYO)
    # nur Zahlen und Rechenzeichen erlauben
    if not re.fullmatch(r'[0-9eE+\-*/(). ]+', expr):
        raise ValueError(expr)
    return float(eval(expr, {'__builtins__': {}}, {}))


def block(start_marker):
    """Text einer {...}-Tabelle ab Marker (balanciert)."""
    i = data.index(start_marker)
    j = data.index('{', i)
    depth = 0
    for k in range(j, len(data)):
        c = data[k]
        if c == '{':
            depth += 1
        elif c == '}':
            depth -= 1
            if depth == 0:
                return data[j:k + 1]
    raise RuntimeError(start_marker)


# --- Kontinente ---
cont = {}
mai2 = block('Map.MaI2=')
for m in re.finditer(r'\{Nam="([^"]+)",FiN="[^"]+",X=([^,]+),Y=([^,]+),(?:V30X=([^,]+),V30Y=([^,]+),)?Min1=(\d+),Max1=(\d+),\}', mai2):
    nam, x, y, vx, vy, mn, mx = m.groups()
    cid = {'Kalimdor': 1, 'Eastern Kingdoms': 2, 'Outland': 3, 'Northrend': 4}[nam]
    cont[cid] = (num(vx if vx else x), num(vy if vy else y))
print('Kontinente (V30):', cont, file=sys.stderr)

# --- Zonen ---
zones = {}
mwi = block('Map.MWI=')
for m in re.finditer(r'\[(\d+)\]=\{(?:Nam="([^"]*)",)?([^,]+),([^,]+),([^,]+),([^}]*)\}', mwi):
    zid = int(m.group(1))
    if zid < 1001 or zid >= 5000:
        continue
    cid = zid // 1000
    if cid not in cont:
        continue
    rest = m.group(6)
    ove = re.search(r'Ove1="([^"]+)"', rest)
    mid = re.search(r'MId=(\d+)', rest)
    cit = 'Cit=true' in rest
    try:
        sc, x, y = num(m.group(3)), num(m.group(4)), num(m.group(5))
    except ValueError:
        continue
    w = sc * 100.0
    zones[zid] = dict(nam=m.group(2) or '?', ove=(ove.group(1) if ove else None),
                      mid=int(mid.group(1)) if mid else cid, cit=cit,
                      x=cont[cid][0] + x, y=cont[cid][1] + y, w=w, h=w / 1.5)

# --- Kachelsets ---
mmb = block('Map.MMB=')
sets = {}
for m in re.finditer(r'\[(\d+)\]=\{Map\.(\w+),(\d+),([-0-9.]+),([-0-9.]+),(?:([-0-9.]+),)?\}', mmb):
    sid, tname, off, bx, by, sc = m.groups()
    tt = block('Map.%s=' % tname)
    tiles = dict((int(k), v) for k, v in re.findall(r'\[(\d+)\]="([0-9a-f]{32})"', tt))
    sets[int(sid)] = dict(off=int(off), bx=float(bx), by=float(by), sc=float(sc) if sc else 1.0, t=tiles)
print('Kachelsets:', {k: len(v['t']) for k, v in sets.items()}, file=sys.stderr)

TS = 256 * 0.416767770014


def coverage(z):
    s = sets.get(z['mid'])
    if not s:
        return None
    size = TS * s['sc']
    have = tot = 0
    x0 = int((z['x'] - s['bx']) // size)
    x1 = int((z['x'] + z['w'] - s['bx']) // size)
    y0 = int((z['y'] - s['by']) // size)
    y1 = int((z['y'] + z['h'] - s['by']) // size)
    for tx in range(x0, x1 + 1):
        for ty in range(y0, y1 + 1):
            tot += 1
            if (tx * 100 + ty + s['off']) in s['t']:
                have += 1
    return have, tot


out = []
out.append('-- Automatisch erzeugt aus Carbonite 3.34 (Kartendaten). Nicht von Hand aendern.')
out.append('TerraZoomData = { tilesets = {')
for sid, s in sorted(sets.items()):
    out.append('[%d]={off=%d,bx=%.6f,by=%.6f,sc=%.6f,t={' % (sid, s['off'], s['bx'], s['by'], s['sc']))
    items = sorted(s['t'].items())
    line = []
    for k, v in items:
        line.append('[%d]="%s",' % (k, v))
        if len(line) >= 6:
            out.append(''.join(line)); line = []
    if line:
        out.append(''.join(line))
    out.append('}},')
out.append('}, zones = {')
bad = []
seen = set()
for zid, z in sorted(zones.items()):
    if not z['ove']:
        continue
    if z['ove'].lower() in seen:   # z.B. Dalaran Underbelly nutzt dieselbe Karte
        continue
    seen.add(z['ove'].lower())
    cv = coverage(z)
    if cv and cv[1] and cv[0] / cv[1] < 0.15:
        bad.append((zid, z['nam'], z['ove'], cv))
    out.append('["%s"]={set=%d,x=%.4f,y=%.4f,w=%.4f,h=%.4f%s},' % (z['ove'].lower(), z['mid'], z['x'], z['y'], z['w'], z['h'], ',cit=1' if z['cit'] else ''))
out.append('} }')
open(dst, 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')

print('Zonen mit Ove1:', sum(1 for z in zones.values() if z['ove']), 'von', len(zones), file=sys.stderr)
print('Zonen mit < 15% Kachelabdeckung (Hinweis auf falsche Zuordnung):', file=sys.stderr)
for b in bad:
    print('  ', b, file=sys.stderr)
for zid, z in sorted(zones.items()):
    cv = coverage(z)
    print('%5d %-28s %-22s %s' % (zid, z['nam'], z['ove'], cv), file=sys.stderr)
