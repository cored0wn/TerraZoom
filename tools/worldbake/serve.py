#!/usr/bin/env python3
"""Startet den Weltkarten-Editor nur lokal: python3 tools/worldbake/serve.py  ->  http://localhost:8765"""
import functools
import http.server
import os

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.abspath(os.path.join(HERE, "..", "..", "build", "world"))
# mitgelieferte Nachbesserungen der Naehte; gelten, solange nichts Eigenes gespeichert ist
VORGABE = os.path.join(HERE, "corrections")
KONTINENTE = ("kalimdor", "azeroth", "scherbenwelt", "nordend")
PORT = 8765


class Handler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path):
        path = path.split("?")[0]
        if path.startswith("/data/"):
            teile = path.split("/")[2:]
            if len(teile) == 2 and teile[0] in KONTINENTE:
                datei = os.path.join(DATA, teile[0], os.path.basename(teile[1]))
                if teile[1] == "corrections.json" and not os.path.exists(datei):
                    return os.path.join(VORGABE, teile[0] + ".json")
                return datei
            return os.path.join(DATA, "_gibt_es_nicht")
        return super().translate_path(path)

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def do_POST(self):
        pfad, _, abfrage = self.path.partition("?")
        k = abfrage[2:] if abfrage.startswith("k=") else ""
        name = {"/corrections": "corrections.json", "/export": k + ".png"}.get(pfad)
        # eigener Header: fremde Webseiten koennen ihn ohne Freigabe nicht senden
        if not name or k not in KONTINENTE or self.headers.get("X-Editor") != "1":
            return self.send_error(403)
        data = self.rfile.read(int(self.headers["Content-Length"]))
        with open(os.path.join(DATA, k, name), "wb") as f:
            f.write(data)
        self.send_response(204)
        self.end_headers()


handler = functools.partial(Handler, directory=os.path.join(HERE, "editor"))
print("Editor: http://localhost:%d/?k=kalimdor  (azeroth, scherbenwelt, nordend)" % PORT)
http.server.ThreadingHTTPServer(("127.0.0.1", PORT), handler).serve_forever()
