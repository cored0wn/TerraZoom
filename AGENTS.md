# AGENTS.md

Anleitung für KI-Agenten (und Menschen), die an TerraZoom arbeiten. `CLAUDE.md` verweist auf diese Datei.

## Projekt in einem Satz
WoW-3.3.5a-Addon (Lua 5.1), das auf der Weltkarte nicht erkundete Bereiche abdunkelt und beim Hineinzoomen Minimap-Gelände einblendet.

## Arbeitsweise: Spec-driven
1. **Erst die Spec**: Jede Verhaltensänderung beginnt mit einer Änderung in `docs/spec/`. Anforderungen haben IDs (`R-01` ...).
2. **Dann der Code** in `TerraZoom/`. Im Commit/PR die betroffenen IDs nennen.
3. **Architekturentscheidungen** (neue Abhängigkeit, Render-Ansatz, Datenquelle) kommen als ADR nach `docs/adr/` (Vorlage: `docs/adr/0000-vorlage.md`). Bestehende ADRs nie umschreiben, sondern durch ein neues ersetzen (Status `ersetzt durch`).
4. **Offene Fragen** stehen in `docs/spec/offene-fragen.md`.

## Wichtige Regeln
- Ziel ist WoW **3.3.5a**: Lua 5.1, keine neueren APIs. Kein `goto`, kein `//`, kein `table.unpack` (nutze `unpack`).
- Eingeblendet wird **über Frame-Alpha** (`SetAlpha` auf Frames), nicht über Vertex-Alpha. Siehe ADR-0003.
- Marker von Gatherer/QuestHelper nicht verändern, außer der dokumentierten QH-Punktfarbe (R-06).
- `TerraZoom/TerraZoom_Data.lua` ist **generiert**, nie von Hand editieren. Neu erzeugen mit `tools/gen_data.py`.
- Commit-Nachrichten im Stil **Conventional Commits** (`feat:`, `fix:`, `docs:`, `refactor:`, `chore:`, `feat!:` für Breaking). Daraus entsteht der Changelog.
- Kein Zugriff auf das Spiel in CI: Tests sind Syntaxcheck, Luacheck und die Mock-Tests (siehe `docs/development.md`). Ingame-Verhalten muss ein Mensch prüfen; im PR beschreiben, was getestet wurde.

## Befehle
```
make check     # Syntax + Luacheck + TOC-Prüfung
make zip       # baut dist/TerraZoom-dev.zip
```

## Struktur
```
TerraZoom/       Addon (wird als ZIP ausgeliefert)
tools/           Generatoren (gen_data.py, changelog.py, check.py)
docs/spec/       Spezifikation (Anforderungen, Verhalten, offene Fragen)
docs/adr/        Architekturentscheidungen
.github/         CI und Release-Workflow
```
