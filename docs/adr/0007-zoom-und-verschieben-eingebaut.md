# ADR-0007: Zoom und Verschieben in TerraZoom einbauen

- Status: vorgeschlagen
- Datum: 2026-11-29

## Kontext
[ADR-0005](0005-zoom-durch-magnify.md) hat Zoom und Verschieben an Magnify-WotLK ausgelagert. Für die geplanten Funktionen (R-16 freies Verschieben über den Zonenrand, R-13 bis R-15 Pfeile und Beschriftungen, die mit Zoom und Position mitwandern) braucht TerraZoom Kontrolle über Skalierung und Position. Zudem soll die Abhängigkeit entfallen (R-17).

## Entscheidung
TerraZoom implementiert Zoom (Mausrad, Skalierung von `WorldMapDetailFrame`) und Verschieben (Ziehen) selbst. Die Schwellen `start` und `full` beziehen sich weiter auf diese Skalierung (ADR-0003 bleibt gültig). Magnify-WotLK wird nicht mehr benötigt.

**Ist Magnify-WotLK geladen** (Prüfung per `IsAddOnLoaded`), schaltet TerraZoom die eigene Zoom- und Verschiebe-Mechanik ab und liest wie bisher nur die Skalierung. Funktionen, die eigene Kontrolle brauchen (freies Verschieben über den Zonenrand, R-16), sind dann nicht verfügbar; ein Hinweis erscheint einmalig im Chat.

## Alternativen
- Magnify weiter nutzen: kein Aufwand, aber keine Kontrolle über Position/Grenzen, Abhängigkeit bleibt.
- Magnify-Code kopieren: schnell, aber Lizenz und Pflege prüfen; stattdessen Eigenbau mit Magnify als Funktionsvorbild.
- Beide gleichzeitig zulassen: führt zu doppelter Bedienung von `SetScale` und Mausrad, verworfen.

## Folgen
- Mehr eigener Code und mehr Ingame-Tests (Mausrad, Ziehen, Klicks auf Marker von Gatherer/QuestHelper dürfen nicht verloren gehen, R-07).
- `OptionalDeps` und README ändern sich, Migration der Einstellungen (`db.version`).
- Löst ADR-0005 ab; dessen Status wird bei Annahme auf `ersetzt durch ADR-0007` gesetzt.
