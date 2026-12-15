# TerraZoom

Addon für **WoW 3.3.5a** (getestet auf Rising Gods): Die normale Weltkarte bleibt Standard, nicht erkundete Bereiche werden weich abgedunkelt. Beim Hineinzoomen blendet das Minimap-Gelände ein, wie bei Carbonite, aber ohne eigenes Fenster und ohne Eingriff in andere Addons.

- Marker von **Gatherer** und **QuestHelper** (inkl. Wegpunkt-Punkten) bleiben erhalten, QH-Punkte werden auf dem Gelände aufgehellt.
- Funktioniert mit **Mapster FogClear**.
- Zoom (Mausrad) und Verschieben (Ziehen) sind eingebaut, **Magnify-WotLK** wird nicht mehr benötigt. Ist es geladen, übernimmt weiterhin Magnify und TerraZoom schaltet die eigene Mechanik ab. Die Kartenlogik ist aus Magnify-WotLK (MIT-Lizenz) angepasst, siehe [Magnify-WotLK-LICENSE.txt](TerraZoom/Magnify-WotLK-LICENSE.txt).
- Zonenkarten öffnen verkleinert mit den Nachbarzonen ringsum; die Karte lässt sich frei verschieben und bis 0,4 herauszoomen. Städte zeigen nur den Stadtplan.
- Optional eine **durchgehende Weltkarte** ohne Zonengrenzen: Sie wird lokal aus dem eigenen Spielclient erzeugt (`tools/worldbake/`, Datenaddon `TerraZoom_Weltkarte`) und nicht mitgeliefert. Ohne das Datenaddon ändert sich nichts.
- Reisepunkte auf der Karte: Flugpunkte (unentdeckte mit grünem Ausrufezeichen), Dungeon- und Schlachtzugseingänge, Schiffe und Zeppeline, Portale, Gasthäuser; je Gruppe abschaltbar.
- **Dungeon-Karten** per Klick auf den Eingang, in einer Instanz öffnet die Weltkarte die Karte selbst. Die Bilder kommen aus dem Addon **Atlas** (muss installiert sein, wird nicht mitgeliefert, [ADR-0014](docs/adr/0014-dungeon-karten-aus-atlas.md)).
- Pfeile an den Zonenübergängen, Level- und Berufs-Skill-Anzeige je Gebiet.
- Alle Einstellungen im Spiel unter Interface → AddOns → TerraZoom (oder `/tz options`).
- Kachel- und Zonendaten stammen aus Carbonite 3.34 (GPL), siehe [ADR-0002](docs/adr/0002-daten-aus-carbonite.md).

## Installation

1. Auf der Seite [Releases](../../releases) die Datei `TerraZoom-<Version>.zip` herunterladen.
2. Den Inhalt in `Interface/AddOns/` entpacken, es muss `Interface/AddOns/TerraZoom/TerraZoom.toc` entstehen.
3. Spiel starten (oder `/reload`).

## Befehle

Siehe [docs/BEFEHLE.txt](docs/BEFEHLE.txt). Kurz: `/tz options` öffnet das Optionsfenster, `/tz` zeigt die Einstellungen, dazu `/tz shade`, `/tz soft`, `/tz dim`, `/tz start`, `/tz full`, `/tz reveal`, `/tz always`, `/tz dots`, `/tz zoomstep`, `/tz maxzoom`, `/tz home`, `/tz welt`, `/tz rightclick`, `/tz arrows`, `/tz info`, `/tz skills`, `/tz pois`, `/tz debug`.

## Entwicklung

- Einrichtung und Workflow: [docs/development.md](docs/development.md)
- Spezifikation: [docs/spec/](docs/spec/)
- Architekturentscheidungen: [docs/adr/](docs/adr/)
- Für KI-Agenten: [AGENTS.md](AGENTS.md)

## Releases

Ein Release entsteht durch einen Git-Tag `vX.Y.Z` (siehe [docs/development.md](docs/development.md#release-erstellen)). Der Workflow erzeugt automatisch Changelog und Installations-ZIP.

## Lizenz

GPL-3.0-or-later, siehe [LICENSE](LICENSE).
