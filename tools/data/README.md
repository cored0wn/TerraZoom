# Quelldaten für Generatoren

- `exits.txt`: von Hand gepflegt (Zonenübergänge, R-13; nur auf dem Branch `feat/zonenuebergaenge`).
- `taxinodes_enUS.csv`, `taxinodes_deDE.csv`: Tabelle TaxiNodes, Wrath Classic 3.4.3.52237, Export von wago.tools (`https://wago.tools/db2/TaxiNodes/csv?build=3.4.3.52237[&locale=deDE]`).
- `worldmaparea.csv`: WorldMapArea (3.3.5), WoW.tools-Export aus dem Questie-Repository (`ExternalScripts/DBC - WoW.tools/worldmaparea_wotlk.csv`).
- `areanames.csv`: AreaID und Name aus areatable_wotlk.csv desselben Repositories, nur die in WorldMapArea benutzten IDs.

Erzeugt wird `TerraZoom/TerraZoom_Pois.lua` mit `python3 -I tools/gen_pois.py TerraZoom/TerraZoom_Data.lua TerraZoom/TerraZoom_Pois.lua` (ADR-0010).
