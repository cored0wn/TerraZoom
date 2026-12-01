# ADR-0007: Zoom und Verschieben in TerraZoom einbauen

- Status: angenommen
- Datum: 2026-11-29

## Kontext
[ADR-0005](0005-zoom-durch-magnify.md) hat Zoom und Verschieben an Magnify-WotLK ausgelagert. Für die geplanten Funktionen (spätere Funktionen wie freies Verschieben über den Zonenrand, Pfeile und Beschriftungen, die mit Zoom und Position mitwandern) braucht TerraZoom Kontrolle über Skalierung und Position. Zudem soll die Abhängigkeit entfallen (R-17).

## Entscheidung
TerraZoom implementiert Zoom (Mausrad, Skalierung von `WorldMapDetailFrame`) und Verschieben (Ziehen) selbst. Die Schwellen `start` und `full` beziehen sich weiter auf diese Skalierung (ADR-0003 bleibt gültig). Magnify-WotLK wird nicht mehr benötigt.

**Ist Magnify-WotLK geladen** (Prüfung per `IsAddOnLoaded`), schaltet TerraZoom die eigene Zoom- und Verschiebe-Mechanik ab und liest wie bisher nur die Skalierung. Funktionen, die eigene Kontrolle brauchen (geplant: freies Verschieben über den Zonenrand), sind dann nicht verfügbar; ein Hinweis erscheint einmalig je Sitzung im Chat.

## Alternativen
- Magnify weiter nutzen: kein Aufwand, aber keine Kontrolle über Position/Grenzen, Abhängigkeit bleibt.
- Magnify-Code übernehmen: Magnify-WotLK steht unter der MIT-Lizenz. Die Kartenlogik (Scrollframe, Marker-Positionierung, Pfeil- und Gruppensymbole) wird deshalb angepasst übernommen, mit Lizenztext (`TerraZoom/Magnify-WotLK-LICENSE.txt`) und Quellenhinweis im Code. Nicht übernommen: Optionsfenster, Zoom-Merken je Zone, ElvUI-Anpassungen.
- Beide gleichzeitig zulassen: führt zu doppelter Bedienung von `SetScale` und Mausrad, verworfen.

## Folgen
- Mehr eigener Code und mehr Ingame-Tests (Mausrad, Ziehen, Klicks auf Marker von Gatherer/QuestHelper dürfen nicht verloren gehen, R-07).
- `OptionalDeps` und README ändern sich, Migration der Einstellungen (`db.version`).
- Löst ADR-0005 ab; dessen Status ist auf `ersetzt durch ADR-0007` gesetzt.
