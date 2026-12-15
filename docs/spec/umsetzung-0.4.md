# Umsetzung 0.4: Pakete

Jedes Paket ist ein kleiner Branch mit eigenem PR. Reihenfolge nach Abhängigkeit; zu jedem Paket gilt: Spec-Abschnitt in [verhalten.md](verhalten.md) ist vorher vorhanden (hier erfüllt), Commit im Conventional-Commits-Stil, `make check` grün, im PR steht, was ingame geprüft wurde. Merge erst nach Abnahme.

Version: das Release `v0.4.0` entsteht, wenn alle Pakete in `main` sind. Pakete ohne sichtbare Verhaltensänderung (Daten, Werkzeuge) sind `chore:`/`feat:` je nach Wirkung.

| Nr. | Branch | Anforderung | Inhalt | Abhängig von |
|-----|--------|-------------|--------|--------------|
| P1 | `feat/zoom-eingebaut` | R-17 | Mausrad-Zoom und Ziehen, Gegenskalierung der Marker, Zurücksetzen, Magnify-Erkennung, Einstellungen `zoomstep`/`maxzoom`, `OptionalDeps` und README ohne Magnify, ADR-0005 bleibt „ersetzt“ | - |
| P2 | `feat/gebietsdaten` | R-14, R-15 (Daten) | `tools/gen_zoneinfo.py` und generierte `TerraZoom_Info.lua` (Level, Angeln, Kräuter, Bergbau), TOC-Eintrag, Prüfung in `tools/check.py` | - |
| P3 | `feat/gebietsinfo-anzeige` | R-14, R-15 | Anzeige auf Kontinent-/Zonenkarte, Farben, `/tz info`, `/tz skills` | P2 |
| P4 | `feat/zonenuebergaenge` | R-13 | Daten `exits` (Generator + Handpflege), Pfeile, Tooltip, Klick öffnet Zielzone, `/tz arrows` | P1, P2 |
| P5 | `feat/erkundungs-cache` | R-16 (Grundlage) | Zwischenspeicher `explored` pro Charakter, Migration `db.version` 7 (6 belegt P1) | P1 |
| P6 | `feat/karte-frei-verschieben` | R-16 | Position über den Zonenrand hinaus, Nachbarzonen-Gelände, Abdunkeln aus dem Zwischenspeicher, Gebietsinfo-Zeile oben beim Überfahren von Nachbarzonen | P1, P5 |
| P8 | `feat/optionsfenster` | R-18, R-19 | Optionsfenster unter Interface → AddOns mit allen Einstellungen, `/tz options`, Einstellung `keepzoom` (Zoom und Position beim Schließen merken) | P1, später P3/P4 für deren Schalter |
| P9 | `feat/reisepunkte` | R-20 | `tools/gen_pois.py` und generierte `TerraZoom_Pois.lua` (Flugpunkte aus den TaxiNodes, Gasthäuser und Zeppeline/Schiffe offen), Icons, Tooltip, Fraktionsfilter, Flugkarten-Cache `taxi`, `/tz pois` | P1, P2 |
| P7 | `docs/release-0.4` | - | README, `docs/BEFEHLE.txt`, TOC-Version, Anforderungen auf „umgesetzt“ | P1–P6, P8, P9 |

P1 und P2 können parallel laufen, P3 und P5 ebenso. P6 ist das größte Paket und kommt zuletzt.

## Abnahmekriterien je Paket

### P1 Zoom eingebaut
- Mausrad zoomt um den Mauszeiger, Skalierung 1.0 bis `maxzoom`, Ziehen verschiebt nur im gezoomten Zustand.
- Zonenwechsel und Kartenschließen setzen zurück.
- Spieler-, Gruppen- und Blizzard-POI-Marker bleiben in Bildschirmgröße; Marker von Gatherer und QuestHelper bleiben klickbar (R-07).
- Mit Magnify-WotLK geladen: kein eigener Zoom, einmaliger Chat-Hinweis, Abdunkeln und Geländeeinblendung funktionieren wie in 0.3.
- Ohne Magnify: Gelände blendet zwischen `start` und `full` ein wie bisher.
- Ingame prüfen: Windowed-Karte und Vollbildkarte, Wechsel zwischen beiden.

### P2 Gebietsdaten
- `python3 -I tools/gen_zoneinfo.py <Carbonite.lua> <Gatherer-Ordner> <GatherMate_Data-Ordner> TerraZoom/TerraZoom_Info.lua` erzeugt die Datei reproduzierbar.
- Stichproben stimmen: Immersangwald Stufe 1–10, Geisterlande 10–20, Dragonblight 71–75; Angeln aus `Fis=`; Bergbau Dragonblight 350–450; Städte ohne Level.
- Die Datei ist als generiert gekennzeichnet (wie `TerraZoom_Data.lua`); luacheck schließt sie aus.

### P3 Gebietsinfo-Anzeige
- Level- und Skillzeile erscheinen wie in „Gebietsinformation“ beschrieben und fehlen bei Städten/Gebieten ohne Daten.
- Farben stimmen mit der Charakterstufe überein; `/tz skills all` zeigt alle Berufe.

### P4 Zonenübergänge
- Pfeile erscheinen am richtigen Rand, zeigen auf die Nachbarzone und öffnen sie per Klick.
- Tooltip mit Zielzone und Level-Bereich; Pfeile verdecken keine Marker von Gatherer/QuestHelper.
- Mindestens für alle Zonen in Kalimdor und den Östlichen Königreichen Daten vorhanden; Lücken stehen in einer Liste im PR.

### P5 Erkundungs-Cache
- Nach dem Ansehen einer Zone steht ihr Erkundungsstand pro Charakter in `TerraZoomDB.explored`; Städte fehlen dort.
- Migration von `db.version` 6 auf 7 verändert keine anderen Einstellungen.

### P6 Frei verschieben
- Die Karte lässt sich bis höchstens eine halbe Kartenbreite/-höhe über den Zonenrand ziehen.
- Dahinter erscheint Nachbargelände; erkundet (aus dem Zwischenspeicher) hell, sonst abgedunkelt; Städte hell.
- Kein Zonenwechsel durch das Verschieben; Marker anderer Addons unverändert.
- Über einer Nachbarzone zeigt die obere Zeile deren Level und Skills; ohne Nachbarzone ist sie leer.
- Mit Magnify geladen ist die Funktion aus.

### P8 Optionsfenster und Zoom beibehalten
- Interface → AddOns → TerraZoom enthält alle Einstellungen laut Spec; Änderungen wirken sofort, Chatbefehle zeigen denselben Stand, „Standard“ setzt zurück.
- `keepzoom` an: Karte hineinzoomen, schließen, öffnen: gleiche Skalierung und Position. Zonenwechsel setzt zurück. Aus (Standard): wie bisher.
- Mit Magnify geladen sind die Zoom-Einstellungen ausgegraut.
- Ingame prüfen: Windowed- und Vollbildkarte.

### P9 Reisepunkte
Aufgeteilt: **P9a Flugpunkte** (Branch `feat/flugpunkte`, Daten aus TaxiNodes, ADR-0010); Gasthäuser und Zeppeline/Schiffe folgen als P9b, sobald Quellen feststehen.
- Icons für Flugpunkte, Gasthäuser und Zeppeline/Schiffe erscheinen an den richtigen Stellen (Stichproben je Kontinent), nur für die eigene Fraktion und neutrale Punkte.
- Unentdeckte Flugpunkte tragen ein grünes Ausrufezeichen; nach dem Öffnen der Flugkarte stimmt der Stand mit dem Spiel überein und bleibt nach `/reload` erhalten.
- Gruppen einzeln abschaltbar; Marker von Gatherer und QuestHelper bleiben sichtbar und klickbar; Icons bleiben beim Zoomen in Bildschirmgröße.
- Lücken in den Daten (v. a. Zeppeline/Schiffe) stehen als Liste im PR.

### P7 Release-Vorbereitung
- Alle Anforderungen R-12 bis R-20 stehen auf „umgesetzt“, README und `docs/BEFEHLE.txt` nennen die neuen Befehle und die entfallene Magnify-Abhängigkeit.
- Danach: Release `v0.4.0` nach `docs/development.md`.
