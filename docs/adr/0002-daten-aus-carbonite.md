# ADR-0002: Kartendaten aus Carbonite extrahieren

- Status: angenommen
- Datum: 2026-11-27

## Kontext
Die Minimap-Kacheln liegen im Client als `Textures\Minimap\<md5-hash>`. Welche Hashes zu welcher Weltposition gehören, steht nicht im Client-Lua, aber in Carbonite (Tabellen `Map.MMB`, `Map.MWI`, `Map.MaI2`).

## Entscheidung
`tools/gen_data.py` liest nur diese Datentabellen aus `Carbonite.lua` und erzeugt `TerraZoom/TerraZoom_Data.lua` (Zonen-Rechtecke, Kachel-Hashes). Die Datei wird eingecheckt und nie von Hand bearbeitet.

## Alternativen
- Daten aus den Client-MPQs rekonstruieren: aufwendig, Tooling nötig.
- Carbonite als Abhängigkeit: widerspricht ADR-0001.

## Folgen
- Carbonite wird zur Laufzeit nicht mehr gebraucht.
- Carbonite steht unter **GPL**. TerraZoom steht deshalb ebenfalls unter GPL-3.0-or-later (siehe `LICENSE`).
- Neue Kacheln/Zonen erfordern erneutes Generieren; ein doppelter Name ("dalaran") wird übersprungen.
