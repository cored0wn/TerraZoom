# ADR-0008: Datenquellen für Level, Berufs-Skill und Zonenübergänge

- Status: vorgeschlagen
- Datum: 2026-11-29

## Kontext
R-13 bis R-15 brauchen Daten, die Carbonite 3.34 nicht (oder nur teilweise) liefert. Maßgeblich ist der Patchstand 3.3.5a (WotLK, vor Cataclysm). Alle Daten werden wie bei ADR-0002 zur Entwicklungszeit per Skript erzeugt, nicht zur Laufzeit gelesen.

## Entscheidung
- **Level-Bereiche (R-14):** Tabelle aus [Zones by level (original)](https://warcraft.wiki.gg/wiki/Zones_by_level_(original)); die Seite beschreibt die Einteilung zur Zeit von WotLK. Sie ist ein Wiki, keine Patchnotes, und nicht zonenfein für alle Randfälle; Werte werden einmal manuell gegen das Spiel geprüft. Städte und Gebiete ohne Eintrag (z. B. Dalaran) zeigen keine Level-Angabe; fehlende Werte werden im Rahmen eines Patches nachgetragen. Die aktuelle Seite „Zones by level“ gilt nicht (Cataclysm-/Skalierungswerte).
- **Angeln (R-15):** Wert `Fis=` je Zone aus Carbonite 3.34 (liegt bereits in der Quelle von `gen_data.py`). Ab Patch 3.1 gibt es keinen Mindestwert mehr zum Angeln; die Zahl bedeutet das Skill-Niveau, ab dem kaum noch Müll gefangen wird.
- **Kräuterkunde und Bergbau (R-15):** Je Zone der Bereich von kleinstem bis größtem Skill der dort vorkommenden Knoten. Skill je Knotenart steht in `Gatherer/GatherConstants.lua` (3.3.5-Werte, z. B. Kobalt 350, Saronit 400, Titan 450, Frostlotus 450). Welche Knoten in welcher Zone vorkommen, steht in `GatherMate_Data` (`HerbalismData.lua`, `MiningData.lua`, Daten aus der Rising-Gods-Datenbank). Das Wiki liefert keine brauchbare Zonentabelle (Werte unzuverlässig oder gemischt aus verschiedenen Patchständen) und wird nicht verwendet.
- **Zonenübergänge (R-13):** Datenmodell wie bei Leatrix Maps: je Zone eine Liste von Pfeilen mit Position in Prozent, Name der Zielzone und Drehwinkel. Die Daten werden eigenständig erzeugt (Zonenrechtecke aus Carbonite: wo Nachbarrechtecke aneinanderstoßen, entsteht ein Übergang; Feinschliff von Hand). Leatrix-Daten werden nicht kopiert: das Repo hat keine Lizenz und die Tabelle ist nach Retail-/TBC-Karten-IDs aufgebaut, nicht nach 3.3.5-Zonen.

## Alternativen
- Wiki-Seiten „Herbs by area“/„List of ore by zone“: Bänder teils offensichtlich falsch (z. B. Bereiche über 350 für Anfangsgebiete), verworfen.
- Leatrix-Tabelle übernehmen: keine Lizenz, falsche Schlüssel, verworfen.

## Folgen
- Neues Erzeugungsskript (`tools/gen_zoneinfo.py`) und neue Datendatei; `gen_data.py` bleibt unverändert zuständig für Gelände.
- GatherMate_Data und Gatherer sind nur Entwicklungsquellen, keine Laufzeitabhängigkeit (Lizenzen der Quelldateien vor dem Einchecken generierter Daten prüfen).
- Level- und Skill-Werte können pro Server abweichen; Prüfung ingame nötig.
