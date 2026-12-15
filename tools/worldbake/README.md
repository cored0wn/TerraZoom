# worldbake: Weltkarte aus dem Client zusammensetzen (R-22, ADR-0012)

Zwischenergebnisse landen in `build/world/` (Blizzard-Material, nicht einchecken).

```
python3 tools/worldbake/layers.py --data "<WoW>/Data" --name kalimdor   # auch: azeroth, scherbenwelt, nordend
python3 tools/worldbake/serve.py
```

Dann http://localhost:8765/?k=kalimdor öffnen (`k=azeroth`, `k=scherbenwelt`, `k=nordend` für die anderen Kontinente), nachbessern, **Speichern** und **Exportieren**. Jeder Kontinent liegt in `build/world/<name>/`. Danach das Datenaddon bauen und den Client neu starten:

```
python3 tools/worldbake/pack.py --data "<WoW>/Data" --addons "<WoW>/Interface/AddOns"
```

 Benötigt Python 3 mit `numpy` und `pillow`.

- `layers.py`: je Zone eines Kontinents das voll aufgedeckte Kartenbild und der Abstand zur Gebietsgrenze.
- `editor/`: setzt die Zonen zusammen. Je Pixel gewinnt die Zone, in deren Gebiet er am tiefsten liegt; der Pinsel
  verschiebt das. Speichern schreibt `corrections.json`, Export schreibt `<name>.png`.

Offen: Azurmythos- und Blutmythosinsel (liegen nur im Kontinentbild), Städte, Hyjal, das Meer.

`corrections/<name>.json` enthält die mitgelieferten Nachbesserungen der Nähte (nur Pinselstriche und Einstellungen, kein Blizzard-Material). Der Editor lädt sie, solange unter `build/world/<name>/` keine eigene `corrections.json` liegt. Sie wirken erst im Bild, wenn je Kontinent einmal **Exportieren** geklickt wurde. Eigene Änderungen für alle übernehmen: die gespeicherte Datei hierher kopieren.

`pack.py` nimmt alle Kontinente mit Export (`--only kalimdor,nordend` schränkt ein) und schreibt die Kartenkacheln, das Muster `schatten.tga` und je Aufdeckstück die Rasterpunkte, die es aufhellt.
