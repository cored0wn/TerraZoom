# ADR-0010: Datenquelle für Reisepunkte (Flugpunkte, Gasthäuser, Zeppeline)

- Status: vorgeschlagen
- Datum: 2026-12-01

## Kontext
R-20 braucht Positionen von Flugmeistern, Gasthäusern und Zeppelin-/Schiffsanlegestellen. Die Blizzard-Weltkarte in 3.3.5a zeigt sie nicht; Flugknoten gibt es nur auf der Flugkarte. Der Entdeckungsstand ist nur über die geöffnete Flugkarte lesbar.

## Entscheidung
- **Flugmeister und Gasthäuser:** aus den POI-Daten von Carbonite 3.34 (`Nx.GuD["Flight Master"]`, `Nx.GuD["Innkeeper"]`), zur Entwicklungszeit per `tools/gen_pois.py` in `TerraZoom_Pois.lua` umgesetzt (wie ADR-0002, ADR-0008). Kein Laufzeitzugriff auf Carbonite.
- **Zeppeline und Schiffe:** von Hand gepflegt in einer Quelldatei im Repo (`tools/data/boats.txt`), da Carbonite sie nicht enthält. Atlas_Transportation dient nur zur Kontrolle, Daten werden nicht kopiert.
- **Entdeckungsstand:** zur Laufzeit beim Öffnen der Flugkarte (`TAXIMAP_OPENED`, `TaxiNodeGetType`) pro Charakter gespeichert; Zuordnung zu den Daten über die nächstgelegene Position.
- Leatrix-Maps-Daten werden nicht übernommen (keine Lizenz, siehe ADR-0008).

## Alternativen
- `SetMapZoom`-Abfragen aller Zonen für Flugknoten: verändert den Kartenzustand, verworfen (siehe ADR-0009).
- QuestHelper-Flugdaten (`static_*.lua`): an dessen Datenformat und Version gebunden, verworfen.

## Folgen
- Neues Skript und neue generierte Datei; Lizenz der Carbonite-Quelle vor dem Einchecken der Daten prüfen.
- Der Entdeckungsstand ist erst nach einmaligem Öffnen der Flugkarte korrekt; bis dahin gelten Flugpunkte als unbekannt.
- Fraktion und Namen in den Carbonite-Daten sind noch ungeprüft; der erste Datenlauf entscheidet, wie viel Handarbeit bleibt.
