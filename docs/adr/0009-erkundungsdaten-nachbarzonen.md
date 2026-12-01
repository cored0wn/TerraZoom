# ADR-0009: Erkundungsdaten der Nachbarzonen zwischenspeichern

- Status: angenommen
- Datum: 2026-11-29

## Kontext
R-16 zeigt beim freien Verschieben Nachbarzonen, die wie die eigene Zone abgedunkelt werden sollen (unerkundet dunkel, erkundet hell). `GetMapOverlayInfo` liefert aber nur die Daten der gerade geöffneten Zonenkarte.

## Entscheidung
TerraZoom speichert die erkundeten Overlays jeder Zone, sobald sie angezeigt wird, pro Charakter in `TerraZoomDB`. Nachbarzonen ohne gespeicherte Daten gelten als unerkundet (dunkel). Städte gelten wie bisher als erkundet (R-10).

## Alternativen
- Alle Nachbarzonen beim Öffnen der Karte per `SetMapZoom` abfragen: verändert den Kartenzustand, riskant mit anderen Addons (Mapster, Gatherer, QuestHelper). Verworfen.

## Folgen
- Neue Struktur in `TerraZoomDB` (pro Charakter), `db.version` erhöhen und migrieren.
- Zonen, die der Spieler noch nie angesehen hat, erscheinen dunkel, auch wenn sie im Spiel erkundet sind, bis sie einmal geöffnet wurden. Das ist in der Spec und im README zu vermerken.
