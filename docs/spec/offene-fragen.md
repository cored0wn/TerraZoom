# Offene Fragen

- **Grenze hineingezoomt (R-11):** Erkundet/unerkundet ist im Geländemodus rechteckbasiert und wirkt blockig. Idee: Overlay-Texturen als Maske nutzen (3.3.5a hat keine Masken; Alternativen prüfen).
- **Weitere Clients:** Verhalten auf anderen 3.3.5a-Servern/Clients ungeprüft.
- **Instanz-/Unterkarten (z. B. Dalaran-Untergrund):** In den Daten wird ein doppelter Kartenname übersprungen.
- **Nachbarzonen beim Verschieben (R-16):** Die Nachbarzonen kommen aus den Minimap-Kacheln (Carbonite-Weltkoordinaten), nicht aus der Blizzard-Kartengrafik. Wie wird der Übergang zur Blizzard-Karte der aktuellen Zone gestaltet, und wie werden Nachbarzonen abgedunkelt (unerkundet ist dort nicht ermittelbar)?
- **POI-Daten (R-13):** Leatrix pflegt die Pfeile von Hand pro Zone, in Prozentkoordinaten, mit Zielzone, Drehwinkel und Ziel-Level; das Repo hat keine Lizenz. Eigene Daten erzeugen (ADR-0008). Fehlt noch: Quelle für Positionen (Carbonite-Zonenrechtecke vs. Handpflege) und ob ein Klick die Zielzone öffnet.
- **Level-Daten Lücken (R-14):** Quelle gewählt (ADR-0008), aber Dalaran, Hrothgars Landung und Quel'Thalas-Inseln sind uneinheitlich geführt; Randfälle manuell festlegen.
