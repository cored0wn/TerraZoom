# ADR-0003: Frame-Alpha und getrennte Schichten

- Status: angenommen
- Datum: 2026-11-27

## Kontext
Das Ein-/Ausblenden über das Vertex-Alpha einzelner Texturen (`SetVertexColor(r,g,b,a)`) zeigte im Spiel nicht zuverlässig Wirkung: Das Gelände blieb bei jeder Zoomstufe sichtbar. Das Ändern der Frame-Deckkraft (`SetAlpha`) funktionierte nachweislich.

## Entscheidung
Zwei Kind-Frames: `fadeFrame` (Abdunkelung, Halos, nachgezeichnete Overlays) und `terrFrame` (Gelände). Ein-/Ausblenden und die Überblendung zwischen beiden laufen ausschließlich über `Frame:SetAlpha`. Pro-Textur-Stärken (Halos) laufen über `Texture:SetAlpha`.

## Folgen
Robustes, einfaches Überblenden. Zwei Frames mehr. Neue Effekte sollen diesem Muster folgen.
