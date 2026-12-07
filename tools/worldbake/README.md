# worldbake: Weltkarte aus dem Client zusammensetzen (R-22, ADR-0012)

Zwischenergebnisse landen in `build/world/` (Blizzard-Material, nicht einchecken).

```
python3 tools/worldbake/layers.py --data "<WoW>/Data"
python3 tools/worldbake/serve.py
```

Dann http://localhost:8765 öffnen, nachbessern, **Speichern** und **Exportieren**. Danach das Datenaddon bauen und den Client neu starten:

```
python3 tools/worldbake/pack.py --data "<WoW>/Data" --addons "<WoW>/Interface/AddOns"
```

 Benötigt Python 3 mit `numpy` und `pillow`.

- `layers.py`: je Zone das voll aufgedeckte Kartenbild und der Abstand zur Gebietsgrenze.
- `editor/`: setzt die Zonen zusammen. Je Pixel gewinnt die Zone, in deren Gebiet er am tiefsten liegt; der Pinsel
  verschiebt das. Speichern schreibt `corrections.json`, Export schreibt `kalimdor.png`.

Offen: Azurmythos- und Blutmythosinsel (liegen nur im Kontinentbild), Städte, Hyjal, das Meer.

`pack.py` schreibt die Kartenkacheln, das Muster `schatten.tga` und je Aufdeckstück die Rasterpunkte, die es aufhellt.
