#!/usr/bin/env python3
"""Startet den Weltkarten-Editor nur lokal: python3 tools/worldbake/serve.py  ->  http://localhost:8765"""
import functools
import http.server
import os

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.abspath(os.path.join(HERE, "..", "..", "build", "world"))
TARGETS = {"/corrections": "corrections.json", "/export": "kalimdor.png"}
PORT = 8765


class Handler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path):
        path = path.split("?")[0]
        if path.startswith("/data/"):
            return os.path.join(DATA, os.path.basename(path))
        return super().translate_path(path)

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def do_POST(self):
        name = TARGETS.get(self.path)
        # eigener Header: fremde Webseiten koennen ihn ohne Freigabe nicht senden
        if not name or self.headers.get("X-Editor") != "1":
            return self.send_error(403)
        data = self.rfile.read(int(self.headers["Content-Length"]))
        with open(os.path.join(DATA, name), "wb") as f:
            f.write(data)
        self.send_response(204)
        self.end_headers()


handler = functools.partial(Handler, directory=os.path.join(HERE, "editor"))
print("Editor: http://localhost:%d" % PORT)
http.server.ThreadingHTTPServer(("127.0.0.1", PORT), handler).serve_forever()
