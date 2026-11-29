# Offene Fragen

- **Grenze hineingezoomt (R-11):** Erkundet/unerkundet ist im Geländemodus rechteckbasiert und wirkt blockig. Idee: Overlay-Texturen als Maske nutzen (3.3.5a hat keine Masken; Alternativen prüfen).
- **Weitere Clients:** Verhalten auf anderen 3.3.5a-Servern/Clients ungeprüft.
- **Instanz-/Unterkarten (z. B. Dalaran-Untergrund):** In den Daten wird ein doppelter Kartenname übersprungen.
- **Datenquelle Level-Bereiche (R-14):** Carbonite 3.34 liefert pro Zone `Fis=` (Angeln), aber keine gefundene Level-Tabelle. Quelle klären (Carbonite-Daten an anderer Stelle, Blizzard-API `GetMapZones`, eigene Tabelle) und per ADR festhalten.
- **Datenquelle Berufs-Skill (R-15):** Nur Angeln (`Fis=`) ist in den Zonendaten gefunden. Für Kräuterkunde, Bergbau usw. fehlt eine Quelle (Gatherer-Daten? eigene Tabelle?). Welche Berufe sollen es sein?
- **Datenquelle POI/Übergänge (R-13):** Woher kommen Position und Zielzone der Übergänge (Carbonite, eigene Daten, manuell)? Wie wird die Zielzone beim Klick geöffnet?
- **Zusammenspiel mit Magnify-WotLK (R-17):** Wenn beide Addons geladen sind, würden beide `SetScale`/Mausrad auf `WorldMapDetailFrame` bedienen. Optionen: TerraZoom erkennt Magnify und schaltet die eigene Mechanik ab, oder beide sind inkompatibel (im README vermerken). Entscheidung in ADR-0007.
- **Verschieben über Zonen (R-16):** Was heißt das genau? Karte frei über den Rand der Zone hinaus ziehen und Nachbarzonen anzeigen (benötigt Nachbar-Kacheln aus den Gelände-Daten, nur Gelände), oder nur die Zonenwahl beim Scrollen am Rand wechseln? Bitte klären.

