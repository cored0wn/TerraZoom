# ADR-0010: Datenquelle für Reisepunkte (Flugpunkte, Gasthäuser, Zeppeline)

- Status: angenommen (Flugpunkte, Gasthäuser, Zeppeline/Schiffe, Portale)
- Datum: 2026-12-01

## Kontext
R-20 braucht Positionen von Flugmeistern, Gasthäusern und Zeppelin-/Schiffsanlegestellen. Die Blizzard-Weltkarte in 3.3.5a zeigt sie nicht; Flugknoten gibt es nur auf der Flugkarte. Der Entdeckungsstand ist nur über die geöffnete Flugkarte lesbar.

## Entscheidung
- **Flugpunkte:** aus der Tabelle `TaxiNodes` des Wrath-Classic-Clients 3.4 (wago.tools, englisch und deutsch; Weltkoordinaten), per `tools/gen_pois.py` mit den Kartenrändern `WorldMapArea` (Export aus dem Questie-Repository) in Prozentkoordinaten der Zonenkarten umgerechnet und in `TerraZoom_Pois.lua` geschrieben. Die Schnappschüsse der Quellen liegen in `tools/data/`. Fraktion aus den Reittier-Spalten (Horde-/Allianz-Reittier).
- **Gasthäuser:** Carbonites Daten (`Nx.GuD["Innkeeper"]`) sind in der vorliegenden Installation beschädigt (Bytes über 127 durch U+FFFD ersetzt) und nicht lesbar. Innkeeper-Positionen stehen nicht in den Client-Tabellen. Quelle: die cmangos-WotLK-Datenbank (`creature_template.NpcFlags & 65536` mit den Spawns aus `creature`; `tools/extract_inns.py` → `tools/data/inns.tsv`, 148 Spawns). Die Datenbank ist nicht vollständig (einzelne Gasthäuser fehlen); Fraktion über FactionTemplate (Questie-Repository). Deutsche Namen gibt es nicht, „Innkeeper“ wird zu „Gastwirt“.
- **Entdeckungsstand:** zur Laufzeit beim Öffnen der Flugkarte (`TAXIMAP_OPENED`, `TaxiNodeGetType`) pro Charakter gespeichert; Zuordnung zu den Daten über die nächstgelegene Position.
- **Instanzeingänge, Zeppeline und Schiffe, Zonenübergänge:** aus Leatrix Maps 3.3.5 (`tools/extract_leatrix.py` → `tools/data/leatrix.tsv`). Das Repository (5Buttons/Leatrix-Maps-3.3.5) trägt keine Lizenz. Der Projektinhaber hat am 2026-12-05 entschieden, die Koordinaten dennoch zu übernehmen; Quelle und Autor stehen in der Datei und im README. Das Risiko (Urheberrecht an der Zusammenstellung unklar) bleibt beim Inhaber; bei Beanstandung werden die Daten entfernt oder ersetzt. Flugpunkte kommen weiter aus TaxiNodes (die Leatrix-Positionen stimmen damit überein), Gasthäuser enthält Leatrix nicht (siehe oben).

## Alternativen
- `SetMapZoom`-Abfragen aller Zonen für Flugknoten: verändert den Kartenzustand, verworfen (siehe ADR-0009).
- QuestHelper-Flugdaten (`static_*.lua`): an dessen Datenformat und Version gebunden, verworfen.

## Folgen
- Neues Skript und neue generierte Datei. Die Daten stammen aus Spieldateien (wie ADR-0002, ADR-0008); Namen und Positionen stammen aus Classic 3.4, kleine Abweichungen zum 3.3.5a-Client sind möglich.
- Der Entdeckungsstand ist erst nach einmaligem Öffnen der Flugkarte korrekt; bis dahin gelten Flugpunkte als unbekannt.
- Die Zuordnung Flugkarte → Daten läuft über den lokalisierten Namen, ersatzweise über die nächste Position; der erste Ingame-Test zeigt, ob die Namen des Servers passen (`/tz pois debug`).
