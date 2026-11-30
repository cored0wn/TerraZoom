# Entwicklungssetup

## Voraussetzungen
- WoW 3.3.5a-Client (z. B. Rising Gods) mit den Addons **Magnify-WotLK** (Zoom/Verschieben), optional **Gatherer**, **QuestHelper**, **Mapster**.
- Git, Python 3.9+ (für die Werkzeuge in `tools/`).
- Optional: `lua5.1` und `luacheck` für lokale Syntax-/Stilprüfung (`brew install lua@5.1 luarocks && luarocks install luacheck`).
- Zum Neuerzeugen der Kartendaten: das Addon **Carbonite 3.34** (nur die Datei `Carbonite.lua`).

## Repo einrichten
```
git clone <repo-url> TerraZoom && cd TerraZoom
make check
```

## Ins Spiel bringen (Symlink, empfohlen)
Ein Symlink im AddOns-Ordner, dann reicht im Spiel `/reload` nach jeder Änderung:
```
ln -s "$PWD/TerraZoom" "/Users/<du>/Games/<wow-ordner>/Interface/AddOns/TerraZoom"
```
Alternativ `make zip` und `dist/TerraZoom-dev.zip` entpacken.

## Debuggen
- `/tz debug` zeigt Karte, gefundene Zone, Zoom, Alpha, Overlay-Anzahl und Texturzahlen.
- Lua-Fehler zeigt ein Fehler-Addon (z. B. Swatter/BugSack) oder `/console scriptErrors 1`.
- SavedVariables (`TerraZoomDB`) werden nur beim Abmelden oder `/reload` geschrieben. Bei Standardwert-Änderungen `db.version` in `init()` erhöhen und migrieren.

## Kartendaten neu erzeugen
```
python3 -I tools/gen_data.py <Pfad>/Carbonite.lua TerraZoom/TerraZoom_Data.lua
```
Nur nötig, wenn Zonen/Kacheln fehlen. Siehe [ADR-0002](adr/0002-daten-aus-carbonite.md).

## Gebietsdaten neu erzeugen (Level, Angeln, Kräuter, Bergbau)
```
python3 -I tools/gen_zoneinfo.py <AddOns>/Carbonite/Carbonite.lua <AddOns>/Gatherer <AddOns>/GatherMate_Data TerraZoom/TerraZoom_Info.lua
```
Braucht `Carbonite`, `Gatherer`, `GatherMate_Data` und `GatherMate` (Zonen-IDs) nebeneinander im AddOns-Ordner. Die Level-Tabelle steht im Skript (`LEVELS`). Siehe [ADR-0008](adr/0008-datenquellen-level-skill-poi.md).

## Arbeitsablauf (Spec-driven)
1. Spec in `docs/spec/` anpassen (Anforderungs-ID vergeben).
2. Code ändern, Ingame prüfen.
3. Bei Architekturfragen ADR schreiben.
4. Commit im Conventional-Commits-Stil, PR gegen `main`. CI läuft automatisch (`.github/workflows/ci.yml`).

**Änderungen laufen immer per Pull Request gegen `main`.** `main` ist geschützt: Merge nur mit grünem CI-Check `check`; direkte Pushes sind für Admins nur im Ausnahmefall vorgesehen.

## Release erstellen
1. Alle Änderungen sind in `main`, CI ist grün.
2. GitHub: **Releases -> Draft a new release**, neuen Tag `vX.Y.Z` anlegen (Ziel `main`), **Publish release**.
3. Der Workflow `release.yml` startet automatisch und
   - erzeugt den Changelog aus den Commits seit dem letzten Tag (gruppiert nach `feat`, `fix`, ...) und schreibt ihn in die Release-Notizen,
   - baut `TerraZoom-vX.Y.Z.zip` (mit gesetzter Version in der TOC) und hängt sie samt `CHANGELOG-vX.Y.Z.md` an das Release.
4. Nutzer laden die ZIP und entpacken sie nach `Interface/AddOns/`.

Per Kommandozeile geht dasselbe mit `gh release create vX.Y.Z --target main --title vX.Y.Z --notes ""`.

## Changelog lokal ansehen
```
git tag v0.3.0   # Beispiel
python3 -I tools/changelog.py v0.3.0
```
