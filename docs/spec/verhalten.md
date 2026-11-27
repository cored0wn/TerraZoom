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
