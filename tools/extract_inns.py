#!/usr/bin/env python3
"""Liest Gastwirte (NPC-Flag 65536) samt Spawn-Positionen aus der cmangos-WotLK-Datenbank
(https://github.com/cmangos/wotlk-db, Full_DB/WoTLKDB_*.sql, entpackt) und schreibt tools/data/inns.tsv.
Aufruf: python3 -I tools/extract_inns.py <WoTLKDB.sql> [tools/data/inns.tsv]
Spalten: entry, name, subname, faction (Fraktionsvorlage), map, x, y (Weltkoordinaten)"""
import re
import sys
from pathlib import Path

INN = 65536


def rows(text):
    """Zerlegt 'values (...),(...)' in Tupel; kennt Strings mit '' und \\' sowie NULL."""
    i, n = 0, len(text)
    while i < n:
        if text[i] != '(':
            i += 1
            continue
        i += 1
        row, cur, q = [], [], False
        while i < n:
            c = text[i]
            if q:
                if c == '\\' and i + 1 < n:
                    cur.append(text[i + 1])
                    i += 2
                    continue
                if c == "'":
                    if i + 1 < n and text[i + 1] == "'":
                        cur.append("'")
                        i += 2
                        continue
                    q = False
                else:
                    cur.append(c)
            elif c == "'":
                q = True
            elif c == ',':
                row.append(''.join(cur))
                cur = []
            elif c == ')':
                row.append(''.join(cur))
                i += 1
                break
            else:
                cur.append(c)
            i += 1
        yield row


def table(sql, name):
    m = re.search(r'insert\s+into\s+`%s`\s*\(([^)]*)\)\s*values' % name, sql, re.I)
    cols = [c.strip('` ') for c in m.group(1).split(',')]
    out = []
    for m in re.finditer(r'insert\s+into\s+`%s`\s*\([^)]*\)\s*values\s*(.*?);\s*\n' % name, sql, re.I | re.S):
        for r in rows(m.group(1)):
            out.append(dict(zip(cols, r)))
    return out


def main():
    sql = Path(sys.argv[1]).read_text(encoding='utf-8', errors='replace')
    dst = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parent / 'data' / 'inns.tsv'
    inns = {r['Entry']: r for r in table(sql, 'creature_template') if int(r['NpcFlags']) & INN}
    spawns = [r for r in table(sql, 'creature') if r['id'] in inns]
    lines = ['entry\tname\tsubname\tfaction\tmap\tx\ty']
    for s in sorted(spawns, key=lambda r: (int(r['map']), int(r['id']), float(r['position_x']))):
        t = inns[s['id']]
        lines.append('\t'.join([s['id'], t['Name'], t['SubName'] if t['SubName'] != 'NULL' else '', t['Faction'],
                                s['map'], '%.1f' % float(s['position_x']), '%.1f' % float(s['position_y'])]))
    dst.write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print('Gastwirte: %d Vorlagen, %d Spawns' % (len(inns), len(spawns)))


main()
