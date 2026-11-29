# Offene Fragen

- **Grenze hineingezoomt (R-11):** Erkundet/unerkundet ist im Geländemodus rechteckbasiert und wirkt blockig. Idee: Overlay-Texturen als Maske nutzen (3.3.5a hat keine Masken; Alternativen prüfen).
- **Weitere Clients:** Verhalten auf anderen 3.3.5a-Servern/Clients ungeprüft.
- **Instanz-/Unterkarten (z. B. Dalaran-Untergrund):** In den Daten wird ein doppelter Kartenname übersprungen.
- **Erkundungsdaten der Nachbarzonen (R-16):** `GetMapOverlayInfo` liefert nur Daten der gerade geöffneten Zonenkarte. Für das Abdunkeln der Nachbarzonen braucht TerraZoom deren Erkundungsstand. Vorschlag: je Zone beim Betrachten die erkundeten Overlays in `TerraZoomDB` zwischenspeichern (pro Charakter); Zonen ohne Zwischenspeicher gelten als unerkundet (dunkel). Alternative: beim Öffnen der Karte alle Nachbarzonen kurz per `SetMapZoom` abfragen (verändert den Kartenzustand, riskant mit anderen Addons). Entscheidung per ADR vor der Umsetzung.
- **POI-Positionen (R-13):** Übergänge aus den Carbonite-Zonenrechtecken ableiten und von Hand nacharbeiten (ADR-0008); Umfang der Nacharbeit erst nach dem ersten Datenlauf bekannt.

