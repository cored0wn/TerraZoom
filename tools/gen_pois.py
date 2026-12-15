#!/usr/bin/env python3
"""Erzeugt TerraZoom/TerraZoom_Pois.lua (Flugpunkte, R-20, ADR-0010).

Quellen (Schnappschuesse in tools/data/, siehe README dort):
- taxinodes_enUS.csv / taxinodes_deDE.csv: TaxiNodes aus Wrath Classic 3.4 (wago.tools), Weltkoordinaten
- leatrix.tsv: Instanzeingaenge und Zeppelin-/Schiffsverbindungen aus Leatrix Maps 3.3.5 (tools/extract_leatrix.py)
- inns.tsv: Gastwirte aus der cmangos-WotLK-Datenbank (tools/extract_inns.py), factiontemplate.csv: Fraktionsvorlagen
- worldmaparea.csv: Kartenraender der Zonen (WorldMapArea, WoW.tools-Export aus dem Questie-Repo)
- areanames.csv: Gebietsnamen zu WorldMapArea.AreaID (AreaTable)

Aufruf: python3 -I tools/gen_pois.py TerraZoom/TerraZoom_Data.lua TerraZoom/TerraZoom_Pois.lua
"""
import csv
import re
import sys
from pathlib import Path

DATA = Path(__file__).parent / 'data'
CONT = {'0': 'ek', '1': 'kal', '530': 'out', '571': 'nrd'}
SKIP = re.compile(r'Transport|Quest|Generic|Programmer|PvP|Target|Test| - |Filming|Naxxramas|Dun Baldar|Frostwolf|Northshire Abbey')


# Leatrix' deutsche Instanznamen weichen teils von den offiziellen ab (halb englisch oder frei uebersetzt).
# Offizielle Namen: Map.dbc des deutschen Clients (MapName_lang, deDE), gegen die englischen Namen abgeglichen.
CITY_AREA = 2.2e6   # Weltkoordinaten^2: kleiner = Stadtkarte (Stormwind 2,0 Mio., groesste Zonenkarte darueber)
INSTANZ_DE = {
    'Blackfathom-Tiefe': 'Die Tiefschwarze Grotte',
    'Der Kral von Razorfen': 'Kral der Klingenhauer',
    'Die Hügel von Razorfen': 'Hügel der Klingenhauer',
    'Ragefireabgrund': 'Der Flammenschlund',
    'Burg Shadowfang': 'Burg Schattenfang',
    'Spitze von Utgarde': 'Turm Utgarde',
    'Hall der Blitze': 'Hallen der Blitze',
}


# Stufenbereiche der Dungeons: LFGDungeons.dbc des Clients (tools/extract_instance_levels.py). Die Namen in
# Leatrix weichen teils ab; ALIAS bildet sie auf den LFG-Namen ab (nach norm()).
LFG_ALIAS = {
    'the stockade': 'stormwind stockades', 'the deadmines': 'deadmines', 'temple of atal\'hakkar': 'sunken temple',
    'the violet hold': 'violet hold', 'hellfire ramparts': 'hellfire citadel - hellfire ramparts',
    'the blood furnace': 'hellfire citadel - blood furnace', 'the shattered halls': 'hellfire citadel - shattered halls',
    'the slave pens': 'coilfang - slave pens', 'the underbog': 'coilfang - underbog',
    'the steamvault': 'coilfang - steam vaults', 'mana-tombs': 'auchindoun - mana tombs',
    'auchenai crypts': 'auchindoun - auchenai crypts', 'sethekk halls': 'auchindoun - sethekk halls',
    'shadow labyrinth': 'auchindoun - shadow labyrinth', 'the mechanar': 'tempest keep - the mechanar',
    'the botanica': 'tempest keep - the botanica', 'the arcatraz': 'tempest keep - the arcatraz',
    'magisters\' terrace': 'magister\'s terrace', 'halls of lightning': 'ulduar: halls of lightning',
    'halls of stone': 'ulduar: halls of stone', 'the nexus': 'the nexus', 'blackrock spire': 'lower blackrock spire',
    'trial of the champion': 'trial of the champion',
}


# Schlachtzuege: die LFG-Spannen sind unbrauchbar (Onyxia 60-70); feste Stufe je Schlachtzug im 3.3.5-Client
# (Klassik 60, Burning Crusade 70, Wrath 80; Onyxia und Naxxramas sind seit 3.2 auf 80 abgestimmt).
RAID_STUFE = {
    "onyxia's lair": 80, 'naxxramas': 80, 'ahn\'qiraj': 60, "zul'gurub": 60,
    'karazhan': 70, "gruul's lair": 70, "magtheridon's lair": 70, 'the eye': 70, 'black temple': 70,
    "zul'aman": 70, 'sunwell plateau': 70,
    'ulduar': 80, 'trial of the crusader': 80, 'vault of archavon': 80, 'icecrown citadel': 80,
    'wyrmrest temple': 80,
}


def lfg_norm(n):
    return re.sub(r' \(.*', '', n).strip().lower()


def instanz_stufen():
    """name (klein) -> (min, max); Fluegel (Scarlet Monastery, Dire Maul) zusammengefasst."""
    out = {}
    with open(DATA / 'instance_levels.tsv', encoding='utf-8') as f:
        for r in csv.DictReader(f, delimiter='\t'):
            if r['art'] != '1':
                continue
            lo, hi = int(r['min']), int(r['max'])
            for k in {r['name'].lower(), re.split(r' - |: ', r['name'], 1)[0].lower()}:
                a, b = out.get(k, (lo, hi))
                out[k] = (min(a, lo), max(b, hi))
    return out


def stufen_text(en, stufen):
    k = lfg_norm(en)
    v = stufen.get(LFG_ALIAS.get(k, k)) or stufen.get(re.sub(r'^the ', '', k))
    return f'Stufen {v[0]}–{v[1]}' if v else None


def rows(name):
    with open(DATA / name, encoding='utf-8', newline='') as f:
        return list(csv.DictReader(f))


def norm(s):
    return s.lower().replace('the ', '').strip()


def faction(t):
    """0 neutral, 1 Allianz, 2 Horde (aus den Reittier-Spalten; Flags nur als Zusatz)."""
    h, a = t['MountCreatureID_0'] != '0', t['MountCreatureID_1'] != '0'
    if h and not a:
        return 2
    if a and not h:
        return 1
    return 0


def main():
    src, dst = sys.argv[1], sys.argv[2]
    keys = set(re.findall(r'\["(\w+)"\]=\{set=', Path(src).read_text(encoding='latin-1')))
    areanames = {r['AreaID']: r['Name'] for r in rows('areanames.csv')}
    wm_all = rows('worldmaparea.csv')
    conts = {r['MapID']: r for r in wm_all if r['AreaID'] == '0'}
    zones = [r for r in wm_all if r['AreaName'].lower() in keys and r['LocLeft'] != r['LocRight'] and r['LocTop'] != r['LocBottom']]
    de = {r['ID']: r['Name_lang'] for r in rows('taxinodes_deDE.csv')}

    def frac(r, x, y):
        left, right, top, bottom = (float(r[k]) for k in ('LocLeft', 'LocRight', 'LocTop', 'LocBottom'))
        return (left - y) / (left - right), (top - x) / (top - bottom)

    out, seen = {}, set()
    for t in rows('taxinodes_enUS.csv'):
        en = t['Name_lang']
        if t['ContinentID'] not in CONT or not en.strip() or SKIP.search(en):
            continue
        x, y = float(t['Pos_0']), float(t['Pos_1'])
        # Skript- und Questknoten: ohne Position oder ohne Reittier beider Fraktionen steht dort kein Flugmeister
        if (x == 0 and y == 0) or (t['MountCreatureID_0'] == '0' and t['MountCreatureID_1'] == '0'):
            continue
        hint = norm(en.split(',')[-1]) if ',' in en else None
        best = None
        for r in zones:
            if r['MapID'] != t['ContinentID']:
                continue
            px, py = frac(r, x, y)
            m = min(px, 1 - px, py, 1 - py)
            if m <= 0:
                continue
            n = norm(areanames.get(r['AreaID'], ''))
            if hint and n and (n.startswith(hint) or hint.startswith(n)):
                m += 10
            if best is None or m > best[0]:
                best = (m, r['AreaName'].lower(), px, py)
        if not best:
            continue
        cx, cy = frac(conts[t['ContinentID']], x, y)
        fac = faction(t)
        ident = (best[1], round(best[2] * 100, 1), round(best[3] * 100, 1), fac)
        if ident in seen:           # doppelte Eintraege je Fraktion
            continue
        seen.add(ident)
        # Flugmeister in einer Stadt stehen auf dem Stadtplan und auf der Karte der umgebenden Zone
        places = [(best[1], best[2], best[3])]
        for r in zones:
            key = r['AreaName'].lower()
            if r['MapID'] != t['ContinentID'] or key == best[1]:
                continue
            px, py = frac(r, x, y)
            area = abs((float(r['LocLeft']) - float(r['LocRight'])) * (float(r['LocTop']) - float(r['LocBottom'])))
            if area < CITY_AREA and min(px, 1 - px, py, 1 - py) > 0:
                places.append((key, px, py))
        for key, px, py in places:
            out.setdefault(key, []).append(
                ('fly', round(px * 100, 1), round(py * 100, 1), fac, CONT[t['ContinentID']], round(cx, 4), round(cy, 4),
                 en, de.get(t['ID'], en), '', ''))

    STUFEN = instanz_stufen()
    # Instanzeingaenge und Reiseverbindungen (Leatrix Maps, tools/extract_leatrix.py)
    kinds = {'dungeon': 'dun', 'raid': 'raid', 'reise': 'boat'}
    with open(DATA / 'leatrix.tsv', encoding='utf-8', newline='') as f:
        for r in csv.DictReader(f, delimiter='\t'):
            if r['art'] not in kinds or r['zone'] not in keys:
                continue
            fac = int(r['stufen_oder_fraktion']) if r['art'] == 'reise' else 0
            kind = kinds[r['art']]
            if kind == 'dun' and re.match(r'(Instanz|Dungeon)( \(|$)', r['unterzeile_de'] or 'Instanz'):
                txt = stufen_text(r['name'], STUFEN)
                if txt:
                    # vorhandene Klammer (Schluessel, alte Stufenangabe) behalten, wenn sie keine Stufen nennt
                    klammer = re.search(r'\(benötigt [^)]*\)', r['unterzeile_de'])
                    r['unterzeile_de'] = 'Instanz · ' + txt + (' ' + klammer.group(0) if klammer else '')
                else:
                    print('keine Stufen:', r['name'])
            if kind == 'raid' and lfg_norm(r['name']) in RAID_STUFE:
                r['unterzeile_de'] = 'Schlachtzug · Stufe %d' % RAID_STUFE[lfg_norm(r['name'])]
            if kind in ('dun', 'raid'):
                for falsch, richtig in INSTANZ_DE.items():
                    r['name_de'] = r['name_de'].replace(falsch, richtig)
            if kind == 'boat' and re.search(r'Portal|Orb of|Teleport|Cities', r['name'] + ' ' + r['unterzeile']):
                kind = 'portal'
            out.setdefault(r['zone'], []).append(
                (kind, float(r['x']), float(r['y']), fac, '', 0, 0, r['name'], r['name_de'] or r['name'],
                 r['unterzeile'], r['unterzeile_de'] or r['unterzeile']))

    # Gasthaeuser: Gastwirte (NPC-Flag 65536) aus der cmangos-WotLK-Datenbank (tools/extract_inns.py)
    groups = {r['ID']: int(r['FactionGroup']) for r in rows('factiontemplate.csv')}
    seen_inn = set()
    for r in csv.DictReader(open(DATA / 'inns.tsv', encoding='utf-8', newline=''), delimiter='\t'):
        if r['map'] not in CONT or 'Innkeeper' not in r['subname']:   # nicht z. B. 'Fight Promoter'
            continue
        x, y = float(r['x']), float(r['y'])
        best = None
        for z in zones:
            if z['MapID'] != r['map']:
                continue
            px, py = frac(z, x, y)
            m = min(px, 1 - px, py, 1 - py)
            if m <= 0:
                continue
            # Stadtkarten (klein) haben Vorrang; sonst die Zone, in der der Punkt am weitesten vom Rand liegt
            # (die Rechtecke der Zonen ueberlappen stark, die kleinste waere falsch)
            area = abs((float(z['LocLeft']) - float(z['LocRight'])) * (float(z['LocTop']) - float(z['LocBottom'])))
            rank = (0, area) if area < CITY_AREA else (1, -m)
            if best is None or rank < best[0]:
                best = (rank, z['AreaName'].lower(), px, py)
        if not best or best[1] not in keys:
            continue
        g = groups.get(r['faction'], 0)
        fac = 1 if g & 2 and not g & 4 else (2 if g & 4 and not g & 2 else 0)
        ident = (best[1], round(best[2] * 100, 1), round(best[3] * 100, 1), fac)
        if ident in seen_inn:
            continue
        seen_inn.add(ident)
        cx, cy = frac(conts[r['map']], x, y)
        name = r['name']
        out.setdefault(best[1], []).append(
            ('inn', ident[1], ident[2], fac, CONT[r['map']], round(cx, 4), round(cy, 4), name,
             re.sub(r'^Innkeeper ', 'Gastwirt ', name), '', ''))

    def q(s):
        return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'

    lines = ['-- Automatisch erzeugt (tools/gen_pois.py) aus TaxiNodes (Wrath Classic 3.4) und WorldMapArea. Nicht von Hand aendern.',
             '-- Eintrag: {typ, x%, y%, fraktion (0 neutral, 1 Allianz, 2 Horde), kontinent, kx, ky (Anteil an der Kontinentkarte), "englisch", "deutsch", "zusatz", "zusatz deutsch"}',
             'TerraZoomPois = {']
    for k in sorted(out):
        items = ','.join('{%s,%s,%s,%d,%s,%s,%s,%s,%s,%s,%s}' % (q(a), b, c, d, q(e), f, g, q(h), q(i), q(j), q(l))
                         for a, b, c, d, e, f, g, h, i, j, l in sorted(out[k], key=lambda v: (v[1], v[2])))
        lines.append('    [%s]={%s},' % (q(k), items))
    lines.append('}')
    Path(dst).write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print('Zonen mit Reisepunkten: %d, Punkte: %d' % (len(out), sum(len(v) for v in out.values())))


if __name__ == '__main__':
    main()
