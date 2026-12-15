# ADR-0013: Weltkarte, Gelände und Abdunklung auf einem Frame

- Status: angenommen
- Datum: 2026-12-07

## Kontext
Lag die Weltkarte (ADR-0012) auf einem eigenen Frame unter dem Gelände-Frame, verdeckte sie im Spiel das Gelände, obwohl die gemeldeten Frame-Ebenen richtig waren (Ursache ungeklärt). Außerdem passten die rechteckige Geländeabdunklung und die geformten Ausschnitte der Weltkarte nicht zusammen.

## Entscheidung
Für Zonen mit Weltkarte liegen Karte, Minimap-Gelände und Abdunklung auf einem Frame und sind nur über die Zeichenebenen geordnet. Eingeblendet wird über `Texture:SetAlpha` (nicht Vertex-Alpha, ADR-0003). Die Abdunklung ist ein Raster mit 81 weichen Eckmustern, gefüllt aus den Formen der Aufdeckstücke.

## Folgen
- Weicht für diese Zonen von ADR-0003 ab; sonst gilt es weiter.
- Die Ausschnittbilder aus ADR-0012 entfallen (rund 115 MB weniger).
- Die Kanten der Abdunklung sind weicher und etwas ungenauer als die Blizzard-Formen.
