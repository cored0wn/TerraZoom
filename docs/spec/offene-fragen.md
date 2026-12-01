# Offene Fragen

- **Grenze hineingezoomt (R-11):** Erkundet/unerkundet ist im Geländemodus rechteckbasiert und wirkt blockig. Idee: Overlay-Texturen als Maske nutzen (3.3.5a hat keine Masken; Alternativen prüfen).
- **Weitere Clients:** Verhalten auf anderen 3.3.5a-Servern/Clients ungeprüft.
- **Instanz-/Unterkarten (z. B. Dalaran-Untergrund):** In den Daten wird ein doppelter Kartenname übersprungen.
- **POI-Positionen (R-13):** Übergänge aus den Carbonite-Zonenrechtecken ableiten und von Hand nacharbeiten (ADR-0008); Umfang der Nacharbeit erst nach dem ersten Datenlauf bekannt.
- **Gebietsinfo auf der Kontinentkarte (R-14/R-15):** Der Gebietsname wird erst nach dem ersten Öffnen der Zone erkannt (gelernt). Eine sichere Vorab-Zuordnung ohne `SetMapZoom` ist offen.
- **Reisepunkte (R-20):** Carbonite enthält Flugmeister und Gasthäuser (`Nx.GuD`, kodiert), aber keine Zeppeline/Schiffe; diese werden von Hand gepflegt (Atlas_Transportation als Gedächtnisstütze). Ob die Carbonite-Daten Fraktion und Namen enthalten, klärt der erste Datenlauf (P9). Das Ausrufezeichen kennzeichnet unentdeckte Flugpunkte (Annahme, mit dem Nutzer zu bestätigen).
- **Zeppeline/Schiffe (R-20):** Routenliste siehe [reisepunkte-routen.md](reisepunkte-routen.md); es fehlen die Koordinaten der Anlegestellen.
