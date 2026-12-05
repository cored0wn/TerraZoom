# Offene Fragen

- **Grenze hineingezoomt (R-11):** Erkundet/unerkundet ist im Geländemodus rechteckbasiert und wirkt blockig. Idee: Overlay-Texturen als Maske nutzen (3.3.5a hat keine Masken; Alternativen prüfen).
- **Weitere Clients:** Verhalten auf anderen 3.3.5a-Servern/Clients ungeprüft.
- **Instanz-/Unterkarten (z. B. Dalaran-Untergrund):** In den Daten wird ein doppelter Kartenname übersprungen.
- **POI-Positionen (R-13):** entschieden: Positionen, Richtungen und Zusatznamen der Pfeile kommen aus Leatrix Maps (`tools/data/leatrix.tsv`, ADR-0008). Die erste Näherung aus Zonenrechtecken (`exits.txt`) ist entfallen.
- **Gebietsinfo auf der Kontinentkarte (R-14/R-15):** Der Gebietsname wird erst nach dem ersten Öffnen der Zone erkannt (gelernt). Eine sichere Vorab-Zuordnung ohne `SetMapZoom` ist offen.
