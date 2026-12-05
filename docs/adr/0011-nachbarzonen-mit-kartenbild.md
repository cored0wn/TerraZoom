# ADR-0011: Nachbarzonen mit dem Blizzard-Kartenbild darstellen

- Status: angenommen
- Datum: 2026-12-05

## Kontext
R-16 sah vor, hinter dem Zonenrand das Minimap-Gelände der Nachbarzonen zu zeigen. Ingame wirkte das uneinheitlich: Die Minimap-Kacheln sehen ganz anders aus als die Zonenkarte und lassen an der Grenze einen harten Bruch erkennen. Gewünscht ist ein nahtloser Übergang wie bei OpenMap (Weltkarte ohne Zonengrenzen).

## Entscheidung
Hinter dem Rand werden die Kartenbilder der Nachbarzonen (`Interface\WorldMap\<Zone>\<Zone>1..12`, je 4 x 3 Kacheln zu 256 px, sichtbar 1002 x 668) an ihrer Weltposition gezeichnet. Die Positionen stehen schon in `TerraZoomData.zones` (Rechteck je Zone). Abdunkeln und Aufdecken wie bei der eigenen Zone, mit dem Erkundungsstand aus ADR-0009. Ein eigenes Kartenfenster ist nicht nötig: Der bestehende Kartenrahmen (ScrollFrame) lässt Scrollwerte außerhalb des Kartenrahmens zu, der Scrollbereich wird nur vergrößert.

## Alternativen
- Minimap-Kacheln (bisheriger Stand): wirken fremd, verworfen.
- Eigenes Kartenfenster mit der ganzen Kontinentkarte aus Kacheln (wie OpenMap): große Neuentwicklung (Kachel-Pool, Zoomstufen, Meer), später denkbar, für 0.4 zu groß.
- OpenMap-Code übernehmen: Er ist für den WoW-Forever-Client und dessen MapCanvas gebaut, nicht für das 3.3.5a-Kartenfenster.

## Folgen
- Die Naht zur eigenen Zone stimmt nur so genau wie die Zonenrechtecke in `TerraZoomData.zones`.
- Zwischen Zonen und über dem Meer gibt es kein Kartenbild; dort bleibt der Rahmenhintergrund sichtbar.
- Erkundete Stücke der Nachbarn können minimal in die eigene Zone ragen (nicht beschnitten).
