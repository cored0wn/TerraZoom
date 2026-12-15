# Verhalten

## Schichten (von unten nach oben, innerhalb von `WorldMapDetailFrame`)
1. Original-Karte (Blizzard, ggf. durch FogClear aufgedeckt).
2. `TerraZoomFrame` (Ebene +1)
   - `fadeFrame` (+1): Abdunkelfläche (`darkTex`), weiche Ränder (Halos, BORDER), scharf nachgezeichnete erkundete Overlays (ARTWORK). Frame-Alpha = `1 - a`.
   - `terrFrame` (+2): Gelände-Kacheln `Textures\Minimap\<hash>`. Frame-Alpha = `a`. Erkundete Rechtecke hell, unerkundete mit Helligkeit `dim`.
3. Gatherer-Marker (unter `WorldMapButton`) und QuestHelper (`FULLSCREEN`-Frames) liegen darüber.

## Zoom und Verschieben (R-17)
- **Zoomen:** Mausrad über der Karte. Neue Skalierung = alte × `(1 + Rad × zoomstep)`, begrenzt auf `1.0 .. maxzoom`. Der Punkt unter dem Mauszeiger bleibt dabei an derselben Bildschirmstelle. Standard `zoomstep` 0.1, `maxzoom` 4.
- **Verschieben:** Linke Maustaste gedrückt halten und ziehen, nur wenn die Skalierung größer als 1.0 ist. Die Karte bleibt dabei innerhalb der Zonenkarte. Ein Klick ohne Ziehen wirkt wie gewohnt (Zone öffnen, Herauszoomen).
- **Zurücksetzen:** Ein Zonenwechsel (`WORLD_MAP_UPDATE` mit anderer Karte) und das Öffnen der Karte setzen Skalierung 1.0 und Position (0, 0) zurück.
- **Fenstermodus:** Strg + Mausrad skaliert die verkleinerte Karte (1.0 bis 3.0).
- **Marker:** Spieler-, Gruppen-, Leichen-, Flaggen- und Fahrzeugmarker sowie Blizzard-POI-Frames behalten ihre Bildschirmgröße (Gegenskalierung `1 / Skalierung`). Der Spielerpfeil ist eine Textur und wird am Kartenrand abgeschnitten, Gruppenmitglieder erscheinen klassenfarbig (wie Magnify). Marker von Gatherer und QuestHelper werden nicht angefasst (R-07).
- **Magnify-WotLK erkannt** (`IsAddOnLoaded("Magnify-WotLK")`): TerraZoom richtet Zoom und Verschieben nicht ein und liest wie bisher nur die Skalierung. Einmal je Sitzung erscheint ein Chat-Hinweis. `Magnify-WotLK` steht in `OptionalDeps`, damit es vor TerraZoom lädt.
- **Quelle:** Der Code ist aus Magnify-WotLK (MIT) angepasst, siehe [ADR-0007](../adr/0007-zoom-und-verschieben-eingebaut.md). Nicht enthalten sind Optionsfenster, Zoom-Merken je Zone und ElvUI-Anpassungen.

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
| `zoomstep` | 0.1 | Zoomfaktor je Mausradraste (0.05 bis 0.5) |
| `maxzoom` | 4 | größter Zoom (2 bis 8) |
| `homezoom` | 0.6 | Start-Ansicht einer Zonenkarte (0.4 bis 1; R-23) |
| `welt` | true | durchgehende Weltkarte, falls das Datenaddon vorhanden ist (R-22) |
| `keepzoom` | false | Zoom und Position beim Schließen der Karte merken (R-19) |
| `version` | 7 | Migrationsstand der Standardwerte |

# Verhalten in 0.4

Die folgenden Abschnitte beschreiben das Verhalten von 0.4 (R-13 bis R-23). Wo ein späterer Abschnitt einen früheren ändert, gilt der spätere (R-23 ersetzt die Untergrenze 1.0 des Zooms). Die Aufteilung in Umsetzungspakete steht in [umsetzung-0.4.md](umsetzung-0.4.md).

## Zoom und Verschieben (R-17)
- **Zoomen:** Mausrad über der Karte. Neue Skalierung = alte × `(1 + Rad × zoomstep)`, begrenzt auf `1.0 .. maxzoom`. Der Punkt unter dem Mauszeiger bleibt dabei an derselben Bildschirmstelle. Standard `zoomstep` 0.1, `maxzoom` 4 (Vorschlag, orientiert an Magnify-WotLK).
- **Verschieben:** Linke Maustaste gedrückt halten und ziehen, nur wenn die Skalierung größer als 1.0 ist. Ohne Zoom (Skalierung 1.0) keine Verschiebung.
- **Zurücksetzen:** Zonenwechsel und (ohne `keepzoom`) Schließen der Karte setzen Skalierung 1.0 und Position (0, 0) zurück. Mit `keepzoom` (R-19) bleiben Skalierung und Position beim Schließen und erneuten Öffnen der Karte erhalten; ein Zonenwechsel setzt trotzdem zurück. Der Button „Herauszoomen“ der Blizzard-Karte bleibt unverändert.
- **Marker:** Spieler-, Gruppen-, Leichen- und Fahrzeugmarker sowie Blizzard-POI-Frames behalten ihre Bildschirmgröße (Gegenskalierung `1 / Skalierung`), Marker von Gatherer und QuestHelper werden nicht angefasst (R-07).
- **Magnify-WotLK erkannt** (`IsAddOnLoaded("Magnify-WotLK")`): TerraZoom registriert keine Mausrad-/Zieh-Handler und skaliert nicht selbst; es liest nur die Skalierung wie bisher. Einmal je Sitzung erscheint ein Chat-Hinweis. R-16 ist dann deaktiviert.
- **Einstellungen:** `/tz zoomstep <0.05-0.5>`, `/tz maxzoom <2-8>`. `db.version` wird erhöht; Schwellen `start`/`full` bleiben.

## Freies Verschieben über den Zonenrand (R-16)
- Mit eigener Mechanik (kein Magnify) ist die Position nicht mehr auf die Zonenkarte begrenzt: Die Karte lässt sich bei **jeder** Skalierung (auch 1.0, das ersetzt die Einschränkung aus R-17) bis zu **zwei Kartenbreiten beziehungsweise -höhen** über den Zonenrand hinaus verschieben (`TerraZoomZoom.MARGIN`). Ziehen geht auch, wenn der Mauszeiger hinter dem Zonenrand steht. Herauszoomen auf 1.0 und Zonenwechsel setzen die Position zurück. Ein Klick (ohne Ziehen) hinter dem Zonenrand tut nichts.
- **Hinter dem Rand** erscheinen die Nachbarzonen mit ihrem **Blizzard-Kartenbild** (`Interface\WorldMap\<Zone>\<Zone>1..12`), angesetzt an ihrer Weltposition (`TerraZoomData.zones`, [ADR-0011](../adr/0011-nachbarzonen-mit-kartenbild.md)). Es sieht damit aus wie die Zonenkarte selbst und geht nahtlos in sie über. Wo keine Zone liegt (Ozean), bleibt der Kartenhintergrund leer.
- **Abdunkeln wie die eigene Zone:** Nicht erkundete Nachbarzonen werden mit `shade` abgedunkelt, erkundete Bereiche (aus dem Zwischenspeicher, [ADR-0009](../adr/0009-erkundungsdaten-nachbarzonen.md)) darüber wieder aufgedeckt, Städte und `/tz reveal` gelten als erkundet. Zonen ohne gespeicherte Daten gelten als unerkundet.
- **Nur Kartenbild.** Marker von Gatherer/QuestHelper und TerraZoom-Beschriftungen für Nachbarzonen gibt es nicht. Die Zone der Blizzard-Karte bleibt die „aktuelle Zone“; es gibt keinen automatischen Zonenwechsel beim Verschieben.
- **Umsetzung P6:** `TerraZoom_Nachbarn.lua` baut nur, wenn die Karte über den Rand geschoben wurde, und nur die Zonen, die den sichtbaren Ausschnitt plus einen halben Ausschnitt Rand schneiden (alle 0,2 s geprüft, nur bei Änderung neu gebaut); Texturen werden wiederverwendet.
- **Gebietsinfo für Nachbarzonen (R-14, R-15):** Fährt die Maus über eine Nachbarzone (hinter dem Zonenrand), erscheint deren Info (Level, Berufs-Skills; gleiche Daten, Farben und Schalter wie unten) in einer Zeile am **oberen** Kartenrand, Teile durch Mittelpunkte getrennt. Welche Nachbarzone gemeint ist, ergibt sich aus der Mausposition in Weltkoordinaten und den Zonenrechtecken (`TerraZoomData.zones`, die kleinste, die den Punkt enthält). Ohne Nachbarzone unter der Maus bleibt die Zeile leer.
- **Zonenübergänge (R-13)** bleiben am Rand der aktuellen Zone sichtbar und sind der Weg, die Nachbarzone tatsächlich zu öffnen.

## Erkundungs-Zwischenspeicher (ADR-0009)
- Zusätzlich zum Öffnen einer Karte liest TerraZoom einmal nach dem Einloggen den Stand aller Zonen ein (kurz `SetMapZoom` je Zone), danach bei Gebietswechseln nur noch die aktuelle Zone. Beides nur bei geschlossener Weltkarte.
- Beim Anzeigen einer Zone (nach dem Neuaufbau) werden deren erkundete Overlays (`name, w, h, x, y`) in `TerraZoomDB.explored[<mapFile>]` gespeichert, pro Charakter (Schlüssel `Realm-Name`). Städte werden nicht gespeichert (immer erkundet).
- Der Eintrag wird bei jedem Anzeigen überschrieben (neu erkundete Bereiche kommen dazu).
- `/tz reveal` wirkt auch auf Nachbarzonen (alles hell).

## Gebietsinformation (R-14, R-15)
- Mit eingebautem Zoom steht die Zeile fest am unteren Rand des Kartenausschnitts und wandert beim Zoomen und Verschieben nicht mit.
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
- Aufbau: zwei Spalten, links Regler und Darstellungs-Schalter, rechts die Reisepunkte (Hauptschalter, darunter die Arten; sie sind ausgegraut, solange die Reisepunkte aus sind). Zusätzlich Start-Ansicht der Zonenkarte (`homezoom`) und durchgehende Weltkarte (`welt`).
- Enthält jede Einstellung, die es auch als Chatbefehl gibt, als Schalter oder Regler: Abdunklung (`shade`), Weichheit (`soft`), Geländehelligkeit (`dim`), Zoomschwellen (`start`, `full`), Zoomschritt (`zoomstep`), Maximalzoom (`maxzoom`), nichts abdunkeln (`reveal`), Gelände immer (`always`), QH-Punkte (`dots`), Level-Anzeige (`info`), Berufs-Skills (`skills`: aus / eigene / alle), Zonenpfeile (`arrows`), Reisepunkte (`pois`, `poifly`, `poidun`, `poiboat`, `poiportal`, `poiinn`, `poiknown`) und **Zoom beibehalten** (`keepzoom`).
- Änderungen wirken sofort und werden in `TerraZoomDB` gespeichert; Chatbefehl und Fenster zeigen immer denselben Stand. „Standard“-Schaltfläche setzt alle Werte auf die Vorgaben zurück.
- Einstellungen für noch nicht vorhandene Funktionen erscheinen erst, wenn die Funktion im Release steckt.
- Bei geladenem Magnify-WotLK sind die Zoom-Einstellungen (`zoomstep`, `maxzoom`, `keepzoom`) ausgegraut.

## Zoom beibehalten (R-19)
- Einstellung `keepzoom` (Standard `false`). Ist sie an, merkt sich TerraZoom beim Schließen der Karte Skalierung und Verschiebung und stellt sie beim nächsten Öffnen derselben Zone wieder her. Betrifft nur die Sitzung, nicht den Neustart des Spiels.
- Zonenwechsel (auch über Zonenpfeile) setzt auf die Grundansicht der Zone zurück. Ohne `keepzoom` zeigt auch das erneute Öffnen der Karte die Grundansicht (`homezoom`).

## Reisepunkte (R-20)
- **Flugmeister in Städten** stehen auf dem Stadtplan und auf der Karte der umgebenden Zone; beide gelten gemeinsam als entdeckt. Skript- und Questknoten ohne Position oder ohne Reittier beider Fraktionen (sowie die Abtei von Nordhain) sind keine Flugpunkte und werden nicht gezeigt.
- **Gruppen:** `fly` (Flugpunkte/Flugmeister), `inn` (Gasthäuser), `boat` (Zeppeline und Schiffe, jeweils Anlegestelle), `portal` (Portale und Teleporter). Jede Gruppe ist einzeln abschaltbar; Standard: alle an.
- **Darstellung:** Kleines Icon je Gruppe auf der Zonenkarte an der Position aus den Daten; Tooltip mit Name und, wo bekannt, Ziel (Zeppeline/Schiffe: „nach <Zielort>“). Die Icons behalten ihre Bildschirmgröße (Gegenskalierung wie R-17), liegen über dem Gelände und unter den Markern von Gatherer/QuestHelper und fangen Mausereignisse nur auf der eigenen Fläche ab (R-07).
- **Fraktion:** Es werden nur Punkte der eigenen Fraktion und neutrale Punkte gezeigt (`UnitFactionGroup`).
- **Bekannt/unbekannt (nur Flugpunkte):** Ein **grünes Ausrufezeichen** neben dem Icon kennzeichnet einen **noch nicht entdeckten** Flugpunkt; bekannte tragen kein Zeichen. (Annahme: so ist das Zeichen gemeint; falls umgekehrt gewünscht, nur die Anzeige tauschen.) In 3.3.5a gibt es keine Abfrage des Entdeckungsstands außerhalb der Flugkarte. Deshalb liest TerraZoom bei `TAXIMAP_OPENED` die Flugknoten (`TaxiNodeGetType`: `CURRENT`/`REACHABLE` = bekannt) und speichert sie pro Charakter in `TerraZoomDB.taxi` (Zuordnung zu den Daten über die nächstgelegene Position). Bis die Flugkarte einmal geöffnet wurde, gelten Flugpunkte als **unbekannt**; mit `/tz pois known` kann das Zeichen für diesen Fall ausgeblendet werden (Standard: an).
- **Daten:** `TerraZoom_Pois.lua` (generiert, ADR-0010): je Zone eine Liste `{typ, x, y, fraktion, kontinent, kx, ky, "englisch", "deutsch"}` mit Prozentkoordinaten der Zonenkarte und dem Anteil an der Kontinentkarte (für die Zuordnung der Flugkarte). Fehlen Daten, erscheint nichts.
- **Umfang 0.4:** Gruppen `fly` (Flugpunkte), `dun` (Instanz- und Schlachtzugseingänge), `boat` (Zeppeline und Schiffe, Tooltip „Zeppelin nach …“), `inn` (Gasthäuser, Gastwirt-Spawns aus cmangos, Tooltip „Gasthaus (Ruhestein)“), `portal` (Portale, Orbs der Translokation; aus den Leatrix-Daten, Städte und Höllenfeuerhalbinsel). Tooltip: Ortsname (Teil vor dem Komma), „Flugpunkt“, bei unentdeckten „Noch nicht entdeckt“. Unentdeckte Flugpunkte tragen ein grünes Ausrufezeichen. Alle Icons sind eigene runde Marker im Stil der Retail-Karte (goldener Ring, goldenes Symbol; `tools/gen_icons.py`).
- **Zuordnung der Flugkarte:** je Knoten erst über den lokalisierten Namen, sonst über die nächstgelegene Position (Toleranz 2 % der Kontinentkarte); `/tz pois debug` meldet das Ergebnis im Chat.
- **Einstellungen:** `/tz pois on|off`, `/tz pois fly|dun|boat|portal|inn`, `/tz pois known`, `/tz pois debug`; Schlüssel `pois` (true), `poifly`, `poiboat`, `poiportal`, `poiinn` (true), `poiknown` (true).

## Datei und Einstellungen 0.4
Neue Schlüssel in `TerraZoomDB`: `zoomstep` (0.1), `maxzoom` (4), `info` (true), `skills` ("own"), `arrows` (true), `keepzoom` (false), `pois` (true), `poifly`/`poiinn`/`poiboat`/`poiportal` (true), `poiknown` (true), `taxi` (Tabelle je Charakter), `explored` (Tabelle, je Charakter `Realm-Name`, dann Kartendatei). `version` 7 (6 belegt der eingebaute Zoom).

## Durchgehende Weltkarte (R-22)
- Gilt für Zonen, die in `TerraZoomWeltData.zones` stehen, und nur mit dem eingebauten Zoom (nicht mit Magnify).
- Ein Frame, von unten nach oben: Kartenkacheln, Minimap-Gelände (blendet mit dem Zoom ein), Abdunklung. Gelände und Abdunklung gelten für den ganzen sichtbaren Ausschnitt, nicht nur für die geöffnete Zone.
- Abdunklung als weiches Raster (rund 120 Yard) aus den Formen der Aufdeckstücke; Stärke `shade` auf der Karte, `1 - dim` auf dem Gelände. Hauptstädte sind immer hell, `reveal` hebt alles auf.
- Erkundet ist, was im Zwischenspeicher `db.explored` steht.
- Verschieben bis zum Rand der Weltkarte; beim Zoomen durch 1,0 springt der Ausschnitt nicht zurück.
- Zonenbild-Abdunklung, Nachbarzonen (R-16) und das zonengebundene Gelände sind dann aus.
- Einstellung `welt` (Standard an), Befehl `/tz welt`.

## Start-Ansicht und Herauszoomen (R-23)
- Das Mausrad zoomt von `maxzoom` bis herunter auf 0,4. Beim Überqueren von 1,0 rastet der Zoom ein; erst der nächste Schritt geht darunter. Bei Skalierung unter 1,0 ist die Karte in der Mitte der Kartenfläche, die Nachbarzonen (R-16 beziehungsweise R-22) füllen den Rest.
- Eine Zonenkarte öffnet mit der Skalierung `homezoom` (Standard 0,6), jeder Zonenwechsel und, ohne `keepzoom`, auch das erneute Öffnen der Karte stellen sie wieder her. Kontinent- und Weltkarte bleiben bei 1,0. `/tz home <0.4-1>` setzt den Wert und wendet ihn sofort an; 1 zeigt nur die Zone.

## Stadtkarten (R-10)
- Eine Stadtkarte (Zonen mit `cit=1` in den Daten, außer der Scharlachroten Enklave) zeigt Blizzards Stadtplan mit den Symbolen. Nachbarzonen, Herauszoomen unter 1,0 und Verschieben über den Rand sind aus; Start-Ansicht ist 1,0. Hineinzoomen blendet wie sonst das Minimap-Gelände ein.

## Dungeon-Karten (R-21)
- **Eingang:** Ein Klick auf einen Dungeon- oder Schlachtzugseingang (Reisepunkt `dun`) öffnet einen schwebenden Rahmen mit der Dungeon-Karte, Tooltip „Klick: Dungeon-Karte“. Hat die Instanz mehrere Etagen, schalten zwei Knöpfe um.
- **Automatisch:** Ist die Weltkarte offen und der Charakter in einer Instanz (`IsInInstance`), öffnet sich die Karte der Instanz selbst, wenn `pois` und `poidun` an sind. Die Instanz wird über `GetRealZoneText` mit den englischen und deutschen Namen der Eingänge verglichen, ersatzweise mit den Zonennamen aus Atlas.
- **Bildquelle:** `Interface\AddOns\Atlas\Images\Maps\<Karte>` des installierten Addons Atlas, zugeordnet über die Tabelle `DUNGEON_MAPS` in `TerraZoom_Reise.lua` (ADR-0014). Ohne Atlas zeigt der Rahmen einen Hinweis.
- **Nicht enthalten:** Eine Spielerposition in der Instanz. 3.3.5a bietet dafür keine Abfrage (`GetPlayerMapPosition` liefert in alten Dungeons 0, `UnitPosition` gibt es nicht).

## Rechtsklick auf Zonenkarten (R-24)
- Einstellung `rclicklock` (Standard `true`): Ein Rechtsklick auf einer Zonenkarte löst Blizzards Herauszoomen auf die Kontinentkarte nicht aus; der Klick erreicht weiterhin andere Addons (z. B. TomTom). Mit `false` wirkt der Rechtsklick wie ohne TerraZoom.
- Umschalten: Schalter „Rechtsklick-Herauszoomen sperren“ im Optionsfenster oder `/tz rightclick`. Mit Magnify-WotLK hat die Einstellung keine Wirkung (ausgegraut).

