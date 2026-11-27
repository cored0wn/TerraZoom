# ADR-0006: Release-Automatisierung mit GitHub Actions

- Status: angenommen
- Datum: 2026-11-27

## Kontext
Nutzer sollen ohne Git eine ZIP in den AddOns-Ordner entpacken können; Changelogs sollen ohne Handarbeit entstehen.

## Entscheidung
- Workflow `release.yml` startet, wenn ein GitHub-Release veröffentlicht wird (Tag `vX.Y.Z`).
- `tools/changelog.py` erzeugt Release-Notizen aus **Conventional Commits** seit dem vorherigen Tag.
- `tools/make_zip.py` baut `TerraZoom-vX.Y.Z.zip` mit Oberordner `TerraZoom/` und setzt die Version in der TOC.
- Notizen und ZIP werden an das Release angehängt. Es wird nichts in `main` zurückgeschrieben.
- `ci.yml` prüft bei Push/PR (TOC, Lua-Syntax, Luacheck).

## Alternativen
BigWigs-Packager (zusätzliche Konfiguration, Curse/Wago-Fokus); `CHANGELOG.md` im Repo pflegen (erfordert Commits des Bots).

## Folgen
Commit-Nachrichten müssen dem Stil folgen, sonst landen sie unter "Sonstiges". Ein Bot-gepflegtes `CHANGELOG.md` kann später per neuem ADR ergänzt werden.
