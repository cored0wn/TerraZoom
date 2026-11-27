# ADR-0001: Eigenständiges Addon statt Carbonite-Patch

- Status: angenommen
- Datum: 2026-11-27

## Kontext
Carbonite 3.34 bringt die gewünschte Kartenansicht (Minimap-Gelände, Abdunkeln), arbeitet aber nicht mit Gatherer und QuestHelper zusammen und enthält viele ungewollte Module.

## Entscheidung
Ein kleines eigenes Addon (TerraZoom), das nur die Kartenansicht liefert und in der Original-Karte (`WorldMapDetailFrame`) läuft. Gatherer und QuestHelper bleiben unangetastet.

## Alternativen
- Carbonite patchen: groß, minifizierter Code, Konflikte bleiben.
- Gatherer/QH an Carbonite anbinden: fremde Addons ändern, Pflegeaufwand.

## Folgen
Kleine Codebasis, volle Kompatibilität; Zoom/Verschieben müssen von anderswo kommen (ADR-0005).
