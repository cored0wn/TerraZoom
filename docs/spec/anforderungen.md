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
| R-10 | Städte gelten als vollständig erkundet (kein Abdunkeln). | umgesetzt |
| R-11 | Hineingezoomt folgt die Grenze erkundet/unerkundet der echten Overlay-Form statt Rechtecken. | offen |
| R-12 | Alle Zonen mit Kartendaten in Carbonite sind abgedeckt, auch Quel'Thalas (Immersangwald, Geisterlande, Silbermond, Insel von Quel'Danas). | umgesetzt |
| R-17 | Zoom (Mausrad) und Verschieben (Ziehen) sind in TerraZoom eingebaut; Magnify-WotLK wird nicht mehr benötigt. Ist Magnify geladen, schaltet TerraZoom die eigene Zoom-/Verschiebe-Mechanik ab. | umgesetzt |
