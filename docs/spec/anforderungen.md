# Anforderungen

Kontext: Ersatz für die Kartenansicht von Carbonite, ohne dessen restliche Funktionen, mit voller Kompatibilität zu Gatherer und QuestHelper. Ziel-Client: WoW 3.3.5a.

| ID | Anforderung | Status |
|----|-------------|--------|
| R-01 | Läuft im Rahmen der Original-Weltkarte, kein eigenes Fenster. | umgesetzt |
| R-02 | Ohne Zoom bleibt die normale Zonenkarte Standard. | umgesetzt |
| R-03 | Nicht erkundete Bereiche der normalen Karte werden abgedunkelt, mit weichem Übergang zu erkundeten Bereichen. | umgesetzt |
| R-04 | Das Abdunkeln funktioniert auch, wenn Mapster FogClear die Karte aufdeckt. | umgesetzt |
| R-05 | Das Minimap-Gelände erscheint nur hineingezoomt (Zoom durch Magnify-WotLK), mit gleitendem Übergang zwischen `start` und `full`. Hineingezoomt sind nicht erkundete Bereiche abgedunkelt. | umgesetzt |
| R-06 | QuestHelper-Wegpunkt-Punkte werden auf dem Gelände aufgehellt, abschaltbar (`/tz dots`). | umgesetzt |
| R-07 | Gatherer- und QuestHelper-Marker bleiben unverändert sichtbar und bedienbar (liegen über TerraZoom, TerraZoom fängt keine Mausereignisse ab). | umgesetzt |
| R-08 | Funktioniert ohne Carbonite; Kartendaten sind im Addon enthalten. | umgesetzt |
| R-09 | Einstellungen per `/tz`-Befehle, gespeichert in `TerraZoomDB`. | umgesetzt |
| R-10 | Städte gelten als vollständig erkundet (kein Abdunkeln). Eine Stadtkarte zeigt nur den Stadtplan mit seinen Symbolen, ohne Nachbarzonen und ohne Herauszoomen; Hineinzoomen mit Gelände-Einblendung bleibt. | umgesetzt |
| R-11 | Hineingezoomt folgt die Grenze erkundet/unerkundet der echten Overlay-Form statt Rechtecken. | offen |
| R-12 | Alle Zonen mit Kartendaten in Carbonite sind abgedeckt, auch Quel'Thalas (Immersangwald, Geisterlande, Silbermond, Insel von Quel'Danas). | umgesetzt |
| R-13 | Zonenübergänge/Eingänge (POI) werden als kleine grüne Pfeile am Zonenrand angezeigt, mit Name der Zielzone (Vorbild: Leatrix Maps); ein Klick öffnet die Zielzone; abschaltbar. | geplant (0.4) |
| R-14 | Pro Gebiet wird der Level-/Quest-Bereich angezeigt, abschaltbar. Städte und Gebiete ohne Level-Angabe zeigen nichts an; fehlende Angaben werden im Rahmen eines Patches nachgetragen. | geplant (0.4) |
| R-15 | Pro Gebiet wird der Skill-Level für Sammelberufe angezeigt (z. B. „Angeln 255“, „Kräuterkunde 40+“), pro Beruf abschaltbar. | geplant (0.4) |
| R-16 | Die Karte lässt sich hineingezoomt frei über den Zonenrand hinaus verschieben; dahinter erscheinen die Nachbarzonen (mit ihrem Blizzard-Kartenbild, [ADR-0011](../adr/0011-nachbarzonen-mit-kartenbild.md)). Nachbarzonen werden wie die eigentliche Zone behandelt: erkundete Bereiche hell, unerkundete abgedunkelt, Städte hell (R-03, R-10). Fährt die Maus über eine Nachbarzone, zeigt eine Zeile am oberen Kartenrand deren Level und Berufs-Skills (R-14, R-15). | geplant (0.4) |
| R-17 | Zoom (Mausrad) und Verschieben (Ziehen) sind in TerraZoom eingebaut; Magnify-WotLK wird nicht mehr benötigt. Ist Magnify geladen, schaltet TerraZoom die eigene Zoom-/Verschiebe-Mechanik ab. | umgesetzt |
| R-18 | Alle Einstellungen sind im Spiel-Menü (Interface → AddOns → TerraZoom) einstellbar, ohne den Chat; die `/tz`-Befehle bleiben bestehen. | geplant (0.4) |
| R-19 | Optional (Einstellung, Standard aus) bleibt der Zoom-Level samt Verschiebung beim Schließen und erneuten Öffnen der Karte erhalten. | geplant (0.4) |
| R-20 | Auf der Weltkarte werden Reisepunkte markiert: Flugpunkte, Gasthäuser und Zeppelin-/Schiffsanlegestellen, mit Name im Tooltip (Dungeons mit Stufenbereich, Schlachtzüge mit Stufe), je Gruppe abschaltbar. Bei Flugpunkten zeigt ein grünes Ausrufezeichen, dass der Charakter sie noch nicht entdeckt hat. | teilweise (Flugpunkte im Test, Gasthäuser und Schiffe offen) |
| R-22 | Ist das lokal erzeugte Datenaddon `TerraZoom_Weltkarte` vorhanden, zeigen die enthaltenen Zonen (Kalimdor, Östliche Königreiche, Scherbenwelt, Nordend) eine durchgehende Karte statt Zonenbild und Nachbarzonen; Unerkundetes ist abgedunkelt, erkundete Bereiche sind hell. Abschaltbar mit `/tz welt`. Ohne das Datenaddon ändert sich nichts. ([ADR-0012](../adr/0012-durchgehende-weltkarte.md)) | in Erprobung |

## Planung 0.4

Reihenfolge nach Abhängigkeit:

1. **R-17 Zoom/Verschieben eingebaut** (Grundlage für R-16 und die Schwellen `start`/`full`). ADR-0007.
2. **R-16 Verschieben über Zonen hinweg**, baut auf R-17 auf.
3. **R-14, R-15 Level- und Skill-Anzeige**: gemeinsame Beschriftungsschicht, Datenquellen siehe [ADR-0008](../adr/0008-datenquellen-level-skill-poi.md).
4. **R-13 POI-Pfeile**: Datenmodell nach Leatrix Maps (ADR-0008), Daten eigenständig erzeugt.

Jede Anforderung bekommt vor der Umsetzung ihr Verhalten in `verhalten.md`. Status wird erst bei Umsetzung auf `umgesetzt` gesetzt. Die Umsetzung ist in [umsetzung-0.4.md](umsetzung-0.4.md) in Pakete aufgeteilt. Vorbild für Umfang und Bedienung ist Leatrix Maps 3.3.5 (nur Funktionsvergleich, kein Code übernommen: das Repo hat keine Lizenz).
5. **R-18 Optionsfenster, R-19 Zoom beibehalten**: R-19 baut auf R-17 auf, R-18 fasst zuletzt alle Einstellungen zusammen (Paket P8).
6. **R-20 Reisepunkte (POI)**: nutzt Gegenskalierung und Schichten aus R-17; Daten nach [ADR-0010](../adr/0010-datenquelle-reisepunkte.md) (Paket P9).
