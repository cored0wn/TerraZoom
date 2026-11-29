# TerraZoom

Addon für **WoW 3.3.5a** (getestet auf Rising Gods): Die normale Weltkarte bleibt Standard, nicht erkundete Bereiche werden weich abgedunkelt. Beim Hineinzoomen blendet das Minimap-Gelände ein, wie bei Carbonite, aber ohne eigenes Fenster und ohne Eingriff in andere Addons.

- Marker von **Gatherer** und **QuestHelper** (inkl. Wegpunkt-Punkten) bleiben erhalten, QH-Punkte werden auf dem Gelände aufgehellt.
- Funktioniert mit **Mapster FogClear**.
- Zoom (Mausrad) und Verschieben (Ziehen) sind eingebaut, **Magnify-WotLK** wird nicht mehr benötigt. Ist es geladen, übernimmt weiterhin Magnify und TerraZoom schaltet die eigene Mechanik ab. Die Kartenlogik ist aus Magnify-WotLK (MIT-Lizenz) angepasst, siehe [Magnify-WotLK-LICENSE.txt](TerraZoom/Magnify-WotLK-LICENSE.txt).
- Kachel- und Zonendaten stammen aus Carbonite 3.34 (GPL), siehe [ADR-0002](docs/adr/0002-daten-aus-carbonite.md).

## Installation

1. Auf der Seite [Releases](../../releases) die Datei `TerraZoom-<Version>.zip` herunterladen.
2. Den Inhalt in `Interface/AddOns/` entpacken, es muss `Interface/AddOns/TerraZoom/TerraZoom.toc` entstehen.
3. Spiel starten (oder `/reload`).

## Befehle

Siehe [docs/BEFEHLE.txt](docs/BEFEHLE.txt). Kurz: `/tz` zeigt die Einstellungen, `/tz shade`, `/tz soft`, `/tz dim`, `/tz start`, `/tz full`, `/tz reveal`, `/tz always`, `/tz dots`, `/tz zoomstep`, `/tz maxzoom`, `/tz debug`.

## Entwicklung

- Einrichtung und Workflow: [docs/development.md](docs/development.md)
- Spezifikation: [docs/spec/](docs/spec/)
- Architekturentscheidungen: [docs/adr/](docs/adr/)
- Für KI-Agenten: [AGENTS.md](AGENTS.md)

## Releases

Ein Release entsteht durch einen Git-Tag `vX.Y.Z` (siehe [docs/development.md](docs/development.md#release-erstellen)). Der Workflow erzeugt automatisch Changelog und Installations-ZIP.

## Lizenz

GPL-3.0-or-later, siehe [LICENSE](LICENSE).
