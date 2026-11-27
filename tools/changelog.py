#!/usr/bin/env python3
"""Erzeugt Release-Notes aus Conventional Commits zwischen dem vorherigen Tag und dem aktuellen.

Aufruf: changelog.py <neuer-tag> [ausgabe.md]
"""
import re
import subprocess
import sys
from collections import OrderedDict

tag = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else None


def git(*a):
    return subprocess.run(["git", *a], capture_output=True, text=True, check=True).stdout.strip()


try:
    prev = git("describe", "--tags", "--abbrev=0", "--match", "v*", f"{tag}^")
except subprocess.CalledProcessError:
    prev = None

rng = f"{prev}..{tag}" if prev else tag
log = git("log", rng, "--no-merges", "--pretty=format:%h%x1f%s%x1f%b%x1e")

SECTIONS = OrderedDict([
    ("breaking", "Inkompatible Änderungen"), ("feat", "Neu"), ("fix", "Fehlerbehebungen"),
    ("perf", "Performance"), ("refactor", "Umbau"), ("docs", "Dokumentation"),
    ("chore", "Wartung"), ("other", "Sonstiges"),
])
groups = {k: [] for k in SECTIONS}

for entry in filter(None, log.split("\x1e")):
    h, subject, body = (entry.strip("\n").split("\x1f") + ["", ""])[:3]
    m = re.match(r"^(\w+)(\(([^)]+)\))?(!)?:\s*(.+)$", subject)
    if m:
        typ, scope, bang, text = m.group(1), m.group(3), m.group(4), m.group(5)
        line = f"- {('**' + scope + ':** ') if scope else ''}{text} ({h})"
        if bang or "BREAKING CHANGE" in body:
            groups["breaking"].append(line)
        else:
            groups[typ if typ in groups else "other"].append(line)
    else:
        groups["other"].append(f"- {subject} ({h})")

lines = [f"## {tag}", ""]
if not any(groups.values()):
    lines.append("Keine Änderungen.")
for k, title in SECTIONS.items():
    if groups[k]:
        lines += [f"### {title}", "", *groups[k], ""]
if prev:
    lines.append(f"Alle Änderungen: `{prev}...{tag}`")
text = "\n".join(lines).rstrip() + "\n"
if out:
    open(out, "w", encoding="utf-8").write(text)
print(text)
