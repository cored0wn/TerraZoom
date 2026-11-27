# ADR-0004: Abdunkeln über echte Overlay-Formen mit Halos

- Status: angenommen
- Datum: 2026-11-27

## Kontext
Auf der normalen Karte sollen nicht erkundete Bereiche abgedunkelt sein, mit sanftem Übergang. Ein rechteckbasierter Ansatz sah blockig aus. Mapster FogClear liefert zudem 0 Overlays, wodurch alles als unerkundet galt.

## Entscheidung
Die ganze Karte wird mit einer schwarzen Fläche abgedunkelt; die erkundeten Overlays (`GetMapOverlayInfo`) werden in ihrer echten Form scharf darüber nachgezeichnet. Darunter liegen leicht vergrößerte, schwächere Kopien (Halos) für den weichen Rand. Bei Overlay-Anzahl 0 wird die Originalfunktion aus Mapsters FogClear-Modul abgefragt.

## Alternativen
Rechtecke aus Zonendaten (blockig); eigene Masken (in 3.3.5a nicht verfügbar).

## Folgen
Natürliche Ränder auf der Standardkarte. Hineingezoomt bleibt die Grenze rechteckbasiert (siehe R-11).
