# Quelldaten für Generatoren

- `exits.txt`: von Hand gepflegt (Zonenübergänge, R-13; nur auf dem Branch `feat/zonenuebergaenge`).
- `taxinodes_enUS.csv`, `taxinodes_deDE.csv`: Tabelle TaxiNodes, Wrath Classic 3.4.3.52237, Export von wago.tools (`https://wago.tools/db2/TaxiNodes/csv?build=3.4.3.52237[&locale=deDE]`).
- `worldmaparea.csv`: WorldMapArea (3.3.5), WoW.tools-Export aus dem Questie-Repository (`ExternalScripts/DBC - WoW.tools/worldmaparea_wotlk.csv`).
- `areanames.csv`: AreaID und Name aus areatable_wotlk.csv desselben Repositories, nur die in WorldMapArea benutzten IDs.

Erzeugt wird `TerraZoom/TerraZoom_Pois.lua` mit `python3 -I tools/gen_pois.py TerraZoom/TerraZoom_Data.lua TerraZoom/TerraZoom_Pois.lua` (ADR-0010).
- `inns.tsv`: Gastwirte (NPC-Flag 65536) mit Spawn-Positionen, erzeugt mit `python3 -I tools/extract_inns.py <WoTLKDB.sql>` aus der cmangos-WotLK-Datenbank (`https://github.com/cmangos/wotlk-db`, `Full_DB/WoTLKDB_1_9_14092.sql.gz`, entpackt). 148 Spawns; die Datenbank ist nicht vollständig, einzelne Gasthäuser können fehlen.
- `factiontemplate.csv`: FactionTemplate-Export aus dem Questie-Repository (`ExternalScripts/MapIdExporter/csv/factiontemplate.csv`), zur Zuordnung der Gastwirte zu Allianz/Horde.
- `instance_levels.tsv`: Stufenbereiche der Dungeons aus LFGDungeons.dbc des Clients, erzeugt mit `python3 -I tools/extract_instance_levels.py <Spielordner>` (benötigt mpyq). Angezeigt als "Instanz · Stufen 16–24"; Schlachtzüge zeigen eine feste Stufe aus `RAID_STUFE` in `tools/gen_pois.py` ("Schlachtzug · Stufe 70"), weil die LFG-Spannen dort unbrauchbar sind.
