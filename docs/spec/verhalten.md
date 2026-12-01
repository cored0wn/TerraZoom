# Verhalten

## Schichten (von unten nach oben, innerhalb von `WorldMapDetailFrame`)
1. Original-Karte (Blizzard, ggf. durch FogClear aufgedeckt).
2. `TerraZoomFrame` (Ebene +1)
   - `fadeFrame` (+1): Abdunkelfläche (`darkTex`), weiche Ränder (Halos, BORDER), scharf nachgezeichnete erkundete Overlays (ARTWORK). Frame-Alpha = `1 - a`.
   - `terrFrame` (+2): Gelände-Kacheln `Textures\Minimap\<hash>`. Frame-Alpha = `a`. Erkundete Rechtecke hell, unerkundete mit Helligkeit `dim`.
3. Gatherer-Marker (unter `WorldMapButton`) und QuestHelper (`FULLSCREEN`-Frames) liegen darüber.

## Zoom-Alpha `a`
`a = clamp((scale - start) / (full - start), 0, 1)`, wobei `scale` die Skalierung von `WorldMapDetailFrame` ist. Mit `always` ist `a = 1`.

## Erkundete Bereiche
`GetNumMapOverlays` / `GetMapOverlayInfo`. Meldet die Funktion 0 (FogClear), wird die Originalfunktion aus `Mapster:GetModule("FogClear").hooks` verwendet. Städte (`cit=1` in den Daten) und `reveal` gelten als komplett erkundet.

## Neuaufbau
Die Texturen werden neu aufgebaut, wenn sich die Signatur ändert (Karte, Overlay-Anzahl, Rahmengröße, `reveal`, `soft`). Der Takt ist ein `OnUpdate` mit 0,1 s Drossel plus `WORLD_MAP_UPDATE`.

## Einstellungen (`TerraZoomDB`)
| Schlüssel | Standard | Bedeutung |
|-----------|----------|-----------|
| `start` | 1.15 | Zoom, ab dem das Gelände einblendet |
| `full` | 1.8 | Zoom, ab dem es voll sichtbar ist |
| `shade` | 0.6 | Abdunkelung nicht erkundeter Bereiche (Standardkarte) |
| `soft` | 1 | Weichheit des Übergangs (0 = hart) |
| `dim` | 0.4 | Geländehelligkeit in unerkundeten Bereichen |
| `reveal` | false | nichts abdunkeln |
| `always` | false | Gelände immer zeigen |
| `dots` | true | QH-Punkte aufhellen |
| `version` | 5 | Migrationsstand der Standardwerte |

# Geplant für 0.4

Die folgenden Abschnitte beschreiben das Zielverhalten der Anforderungen R-13 bis R-17. Werte mit „Vorschlag“ sind Startwerte, die bei der Umsetzung ingame abgestimmt werden. Die Aufteilung in Umsetzungspakete steht in [umsetzung-0.4.md](umsetzung-0.4.md).

## Zoom und Verschieben (R-17)
- **Zoomen:** Mausrad über der Karte. Neue Skalierung = alte × `(1 + Rad × zoomstep)`, begrenzt auf `1.0 .. maxzoom`. Der Punkt unter dem Mauszeiger bleibt dabei an derselben Bildschirmstelle. Standard `zoomstep` 0.1, `maxzoom` 4 (Vorschlag, orientiert an Magnify-WotLK).
- **Verschieben:** Linke Maustaste gedrückt halten und ziehen, nur wenn die Skalierung größer als 1.0 ist. Ohne Zoom (Skalierung 1.0) keine Verschiebung.
- **Zurücksetzen:** Zonenwechsel und (ohne `keepzoom`) Schließen der Karte setzen Skalierung 1.0 und Position (0, 0) zurück. Mit `keepzoom` (R-19) bleiben Skalierung und Position beim Schließen und erneuten Öffnen der Karte erhalten; ein Zonenwechsel setzt trotzdem zurück. Der Button „Herauszoomen“ der Blizzard-Karte bleibt unverändert.
- **Marker:** Spieler-, Gruppen-, Leichen- und Fahrzeugmarker sowie Blizzard-POI-Frames behalten ihre Bildschirmgröße (Gegenskalierung `1 / Skalierung`), Marker von Gatherer und QuestHelper werden nicht angefasst (R-07).
- **Magnify-WotLK erkannt** (`IsAddOnLoaded("Magnify-WotLK")`): TerraZoom registriert keine Mausrad-/Zieh-Handler und skaliert nicht selbst; es liest nur die Skalierung wie bisher. Einmal je Sitzung erscheint ein Chat-Hinweis. R-16 ist dann deaktiviert.
- **Einstellungen:** `/tz zoomstep <0.05-0.5>`, `/tz maxzoom <2-8>`. `db.version` wird erhöht; Schwellen `start`/`full` bleiben.

## Freies Verschieben über den Zonenrand (R-16)
- Mit eigener Mechanik (kein Magnify) ist die Position nicht mehr auf die Zonenkarte begrenzt: Die Karte lässt sich so weit verschieben, dass der Zonenrand sichtbar wird, höchstens um eine halbe Kartenbreite beziehungsweise -höhe über den Rand hinaus (Vorschlag).
- **Hinter dem Rand** werden Nachbarzonen aus den Minimap-Kacheln (`tilesets`, Weltkoordinaten der Zonenrechtecke) gezeichnet. Wo keine Kacheln existieren (Ozean, unbekannt), bleibt der Hintergrund leer/dunkel.
- **Abdunkeln der Nachbarzonen wie die eigene Zone:** erkundete Bereiche hell, unerkundete mit Helligkeit `dim`, Städte hell. Der Erkundungsstand kommt aus dem Zwischenspeicher ([ADR-0009](../adr/0009-erkundungsdaten-nachbarzonen.md)); Zonen ohne gespeicherte Daten gelten als unerkundet.
- **Nachbarzonen sind nur Gelände.** Das Blizzard-Kartenbild, Marker von Gatherer/QuestHelper und TerraZoom-Beschriftungen für Nachbarzonen gibt es nicht. Die Zone, die gerade die Kartenmitte enthält, bleibt die „aktuelle Zone“ der Blizzard-Karte; es gibt keinen automatischen Zonenwechsel beim Verschieben (Vorschlag, wird ingame geprüft).
- **Gebietsinfo für Nachbarzonen (R-14, R-15):** Fährt die Maus über eine Nachbarzone (Gelände hinter dem Zonenrand), erscheint deren Info (Level, Berufs-Skills; gleiche Daten, Farben und Schalter wie unten) in einer Zeile am **oberen** Kartenrand, Teile durch Mittelpunkte getrennt, analog zur Zeile der eigenen Zone am unteren Rand. Welche Nachbarzone gemeint ist, ergibt sich aus der Mausposition in Weltkoordinaten und den Zonenrechtecken (`TerraZoomData.zones`), nicht aus dem Blizzard-Namensfeld. Ohne Nachbarzone unter der Maus bleibt die obere Zeile leer.
- **Zonenübergänge (R-13)** bleiben am Rand der aktuellen Zone sichtbar und sind der Weg, die Nachbarzone tatsächlich zu öffnen.

## Erkundungs-Zwischenspeicher (ADR-0009)
- Beim Anzeigen einer Zone (nach dem Neuaufbau) werden deren erkundete Overlays (`name, w, h, x, y`) in `TerraZoomDB.explored[<mapFile>]` gespeichert, pro Charakter (Schlüssel `Realm-Name`). Städte werden nicht gespeichert (immer erkundet).
- Der Eintrag wird bei jedem Anzeigen überschrieben (neu erkundete Bereiche kommen dazu).
- `/tz reveal` wirkt auch auf Nachbarzonen (alles hell).

## Gebietsinformation (R-14, R-15)
- **Wo:** Auf der Kontinentkarte beim Überfahren eines Gebiets steht unter dem Gebietsnamen im vorhandenen Blizzard-Beschriftungsfeld (oder, falls dort kein Platz ist, in einem eigenen kleinen Tooltip-Frame an der Maus) eine Zeile mit den Angaben. Auf der Zonenkarte steht dieselbe Zeile unter dem Zonennamen. (Vorschlag; genaue Platzierung ingame festlegen.) **Umsetzung P3:** eine Textzeile unten mittig auf der Karte (Level und Berufe nebeneinander, durch Mittelpunkte getrennt), damit sie nicht vom Gebietsnamen der Blizzard-Beschriftung verdeckt wird. Auf der Kontinentkarte wird das Gebiet über den Gebietsnamen der Blizzard-Beschriftung (`WorldMapFrameAreaLabel`) gefunden; die Zuordnung Name → Karte wird gelernt (`TerraZoomDB.names`), sobald die Zone einmal geöffnet wurde. Bis dahin zeigt die Kontinentkarte für dieses Gebiet nichts.
- **Level (R-14):** Format `Stufe 10–20`, Farbe nach Abstand zur Charakterstufe wie der Blizzard-Konturfarbe (grau/grün/gelb/orange/rot). Städte und Gebiete ohne Eintrag in den Daten zeigen nichts an.
- **Berufe (R-15):** Zeilen in der Form `Angeln 255`, `Kräuterkunde 1+`, `Bergbau 350–450`. Standard: nur Berufe, die der Charakter gelernt hat (`GetSkillLineInfo`); `/tz skills all` zeigt alle. Farbe grün, wenn der Charakter-Skill den unteren Wert erreicht, sonst rot. Gebiete ohne Wert zeigen die Zeile nicht.
- **Daten:** `TerraZoom_Info.lua` (generiert, ADR-0008). Pro Zone `lvl={min,max}`, `fish=<n>`, `herb={min,max}`, `mine={min,max}`; fehlende Felder bedeuten „keine Angabe“. Skill-Bereiche (`herb`, `mine`) sind mindestens 10 Punkte breit: ergibt sich ein schmalerer Bereich (z. B. nur eine Knotenart), wird die Obergrenze auf Untergrenze + 10 gesetzt (höchstens 450).
- **Einstellungen:** `/tz info on|off` (Level), `/tz skills on|off|all`.

## Zonenübergänge (R-13)
- **Darstellung:** Kleiner grüner Pfeil am Zonenrand, gedreht in Richtung der Nachbarzone; bei Mauskontakt ein Tooltip mit dem Namen der Zielzone (bei Ausnahmefällen mit Zusatz, z. B. „Thandol-Überführung“) und Level-Bereich der Zielzone, falls bekannt.
- **Klick:** Öffnet die Karte der Zielzone (`SetMapZoom`/`SetMapByID`-Entsprechung der 3.3.5-API).
- **Skalierung:** Der Pfeil behält seine Bildschirmgröße (Gegenskalierung).
- **Schicht:** Über dem Gelände, unter den Markern von Gatherer/QuestHelper; die Pfeile fangen Mausereignisse nur auf ihrer eigenen Fläche ab (R-07).
- **Daten:** `TerraZoom_Info.lua`, je Zone eine Liste `exits = { {x, y, "<Zielkarte>", rot} }` in Prozentkoordinaten der Zonenkarte (ADR-0008).
- **Einstellung:** `/tz arrows on|off`.

## Optionsfenster (R-18)
- Eigene Kategorie „TerraZoom“ unter Interface → AddOns (`InterfaceOptions_AddCategory`), per `/tz options` auch direkt zu öffnen.
- Enthält jede Einstellung, die es auch als Chatbefehl gibt, als Schalter oder Regler: Abdunklung (`shade`), Weichheit (`soft`), Geländehelligkeit (`dim`), Zoomschwellen (`start`, `full`), Zoomschritt (`zoomstep`), Maximalzoom (`maxzoom`), nichts abdunkeln (`reveal`), Gelände immer (`always`), QH-Punkte (`dots`), Level-Anzeige (`info`), Berufs-Skills (`skills`: aus / eigene / alle), Zonenpfeile (`arrows`) und **Zoom beibehalten** (`keepzoom`).
- Änderungen wirken sofort und werden in `TerraZoomDB` gespeichert; Chatbefehl und Fenster zeigen immer denselben Stand. „Standard“-Schaltfläche setzt alle Werte auf die Vorgaben zurück.
- Einstellungen für noch nicht vorhandene Funktionen erscheinen erst, wenn die Funktion im Release steckt.
- Bei geladenem Magnify-WotLK sind die Zoom-Einstellungen (`zoomstep`, `maxzoom`, `keepzoom`) ausgegraut.

## Zoom beibehalten (R-19)
- Einstellung `keepzoom` (Standard `false`). Ist sie an, merkt sich TerraZoom beim Schließen der Karte Skalierung und Verschiebung und stellt sie beim nächsten Öffnen derselben Zone wieder her. Betrifft nur die Sitzung, nicht den Neustart des Spiels.
- Zonenwechsel (auch über Zonenpfeile) setzt auf 1.0 zurück.

## Datei und Einstellungen 0.4
Neue Schlüssel in `TerraZoomDB`: `zoomstep` (0.1), `maxzoom` (4), `info` (true), `skills` ("own"), `arrows` (true), `keepzoom` (false), `explored` (Tabelle). `version` 6.

