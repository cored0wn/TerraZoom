# ADR-0012: Durchgehende Weltkarte als lokal erzeugtes Datenaddon

- Status: angenommen (zur Erprobung)
- Datum: 2026-12-07

## Kontext
Nachbarzonenbilder (ADR-0011) haben sichtbare Rechteckkanten, und die Naht liegt je nach geöffneter Zone anders. Eine vorab zusammengesetzte Karte mit festen, von Hand nachbesserbaren Nähten behebt das.

## Entscheidung
`tools/worldbake/` setzt die voll aufgedeckten Zonenkarten aus dem eigenen Client zu einem Bild je Kontinent zusammen (Editor für Korrekturen) und schreibt es als Addon `TerraZoom_Weltkarte` direkt nach `Interface/AddOns`. TerraZoom nutzt es, wenn es geladen ist. Die erkundeten Bereiche sind Ausschnitte derselben Karte in der Form der Blizzard-Aufdeckstücke.

## Alternativen
- Karte im Repo oder Release-ZIP mitliefern: Blizzard-Material, verworfen.
- Beim Aufdecken die originalen Blizzard-Stücke darüberzeichnen: macht die Korrekturen an den Nähten zunichte.

## Folgen
- Wer die Weltkarte will, muss sie selbst erzeugen (Python mit `numpy` und `pillow`).
- Rund 190 MB Texturen im AddOns-Ordner; geladen wird nur, was sichtbar ist.
- Neue oder geänderte Texturen erkennt der Client erst nach einem Neustart.
- Ergänzt ADR-0011, das für Zonen ohne Weltkarte weiter gilt.
