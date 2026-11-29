# ADR-0005: Zoom und Verschieben durch Magnify-WotLK

- Status: ersetzt durch ADR-0007
- Datum: 2026-11-27

## Kontext
Die Original-Karte kann nicht zoomen. Magnify-WotLK skaliert `WorldMapDetailFrame` per `SetScale` (Zoom 1..4, Rad, Ziehen).

## Entscheidung
TerraZoom liest nur die Skalierung von `WorldMapDetailFrame` und blendet danach ein (ADR-0003). Zoom/Verschieben sind nicht Teil von TerraZoom; Magnify-WotLK ist empfohlene Abhängigkeit (`OptionalDeps`).

## Folgen
Kein doppelter Code, aber Schwellen (`start`, `full`) hängen an Magnifys Zoomschritten (ca. 10 % je Radstufe).
