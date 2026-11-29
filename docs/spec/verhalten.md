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
| `version` | 6 | Migrationsstand der Standardwerte |
