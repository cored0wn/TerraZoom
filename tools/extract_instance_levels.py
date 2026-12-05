#!/usr/bin/env python3
"""Liest die Stufenbereiche der Instanzen aus LFGDungeons.dbc des Clients (Spielordner mit Data/) und
schreibt tools/data/instance_levels.tsv. Benoetigt mpyq (pip install mpyq).
Aufruf: python3 -I tools/extract_instance_levels.py <Spielordner> [tools/data/instance_levels.tsv]
Spalten: name (englisch, LFG-Name), art (1 Dungeon, 2 Schlachtzug), min, max. Nur normale Modi."""
import glob
import struct
import sys
from pathlib import Path

import mpyq


def read(game, path):
    for f in reversed(sorted(glob.glob(f'{game}/Data/*.MPQ')) + sorted(glob.glob(f'{game}/Data/enGB/*.MPQ'))):
        try:
            d = mpyq.MPQArchive(f, listfile=False).read_file(path)
        except Exception:
            d = None
        if d:
            return d
    sys.exit(f'{path} nicht gefunden')


def main():
    game = sys.argv[1]
    out = Path(sys.argv[2] if len(sys.argv) > 2 else Path(__file__).parent / 'data' / 'instance_levels.tsv')
    d = read(game, 'DBFilesClient\\LFGDungeons.dbc')
    _, n, nf, rs, _ = struct.unpack('<4sIIII', d[:20])
    strs = d[20 + n * rs:]
    lines = ['name\tart\tmin\tmax']
    for i in range(n):
        r = struct.unpack('<%dI' % nf, d[20 + i * rs:20 + (i + 1) * rs])
        name = strs[r[1]:strs.index(b'\0', r[1])].decode('utf8')
        art = r[20]                  # 1 Dungeon, 2 Schlachtzug, 4 offene Welt, 5 heroisch
        if art not in (1, 2) or '(Heroic)' in name or '(25 Player)' in name or 'Grand Crusader' in name:
            continue
        lines.append(f'{name}\t{art}\t{r[18]}\t{r[19]}')
    out.write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print(len(lines) - 1, 'Instanzen ->', out)


main()
