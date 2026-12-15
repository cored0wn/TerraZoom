# ADR-0014: Dungeon-Karten aus dem Addon Atlas

- Status: angenommen
- Datum: 2026-12-12

## Kontext
R-21 verlangt Karten für alle Dungeons und Schlachtzüge. Der 3.3.5a-Client bringt Kartenbilder nur für die WotLK-Instanzen und Schlachtfelder mit (`WorldMapArea`). Für alle älteren Instanzen fehlt eine Bildquelle. Eigene Bilder abzumalen oder aus Wikis zu übernehmen, ist urheberrechtlich unklar und nicht lieferbar.

## Entscheidung
TerraZoom nutzt die Kartenbilder des Addons **Atlas** (`Interface\AddOns\Atlas\Images\Maps\<Karte>.blp`, rund 100 Karten), wenn es installiert ist. Die Bilder werden nur zur Laufzeit per Texturpfad geladen und nicht in TerraZoom kopiert oder mitgeliefert. Eine Tabelle in `TerraZoom_Reise.lua` ordnet die Eingänge (Reisepunkte `dun`/`raid`) den Dateinamen zu. Atlas steht in `OptionalDeps`. Ohne Atlas zeigt der Rahmen einen Hinweis statt eines Bildes. Zonennamen aus `AtlasMaps` dienen zusätzlich der Erkennung, in welcher Instanz der Charakter steht.

## Alternativen
- **Bilder in TerraZoom mitliefern:** Atlas steht unter GPL, die Bilder stammen aber von Dritten; die Herkunft der einzelnen Karten ist nicht geklärt. Nicht ohne Weiteres weitergebbar.
- **Eigene Karten erzeugen:** nicht möglich, der Client enthält keine Kartenbilder dieser Instanzen.
- **Spielerposition in der Instanz:** vom Client in 3.3.5a nicht lieferbar (`UnitPosition` fehlt, `GetPlayerMapPosition` liefert 0), deshalb nicht Teil der Entscheidung.

## Folgen
- Dungeon-Karten gibt es nur mit installiertem Atlas; das steht in der README.
- Der Umfang folgt Atlas: neue Instanzen erscheinen erst, wenn die Tabelle in TerraZoom ergänzt wird.
- Keine Lizenzfrage für die Auslieferung, weil nichts kopiert wird.
