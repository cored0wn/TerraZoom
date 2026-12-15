"""Zugriff auf den WoW-3.3.5a-Client: MPQ-Archive, DBC-Tabellen, Weltkartenbilder.

Spaetere Archive (Patches, Locale-Patches) haben Vorrang vor frueheren.
"""
import glob
import io
import os
import struct

import numpy as np
from PIL import Image

from mpq import Archive


class Client:
    def __init__(self, data_dir, locale="deDE"):
        def mpqs(d):
            files = glob.glob(os.path.join(d, "*.MPQ"))
            # Basisarchive vor Patches, Patches nach Nummer/Buchstabe
            return sorted(files, key=lambda f: (os.path.basename(f).lower().startswith("patch"), os.path.basename(f).lower()[:-4]))

        self.archives = []
        for f in mpqs(data_dir) + mpqs(os.path.join(data_dir, locale)):
            try:
                self.archives.append(Archive(f))
            except Exception as e:  # defekte/fremde Archive ueberspringen
                print("  uebersprungen:", os.path.basename(f), e)
        if not self.archives:
            raise SystemExit("keine MPQ-Archive unter %s gefunden" % data_dir)

    def read(self, path):
        for a in reversed(self.archives):
            d = a.read(path)
            if d:
                return d
        return None

    def dbc(self, name):
        """Liefert (Datensaetze als Tupel von uint32, Stringblock)."""
        d = self.read("DBFilesClient\\%s.dbc" % name)
        if d is None:
            raise SystemExit("DBC %s nicht gefunden" % name)
        _, n, nf, rs, _ss = struct.unpack("<4sIIII", d[:20])
        recs = [struct.unpack("<%dI" % nf, d[20 + i * rs:20 + (i + 1) * rs]) for i in range(n)]
        return recs, d[20 + n * rs:]

    @staticmethod
    def string(strs, off):
        return strs[off:strs.index(b"\0", off)].decode("utf-8", "replace")

    def blp(self, path):
        d = self.read(path)
        if d is None:
            return None
        if d[:4] == b"BLP2" and d[8] == 1 and d[9] == 8:
            return self._palette(d)   # PIL liest die 8-Bit-Alpha-Ebene dieser Paletten-Bilder nicht
        return Image.open(io.BytesIO(d)).convert("RGBA")

    @staticmethod
    def _palette(d):
        """BLP2 mit Palette (BGRA) und 8-Bit-Alpha: Indizes, danach Alpha je Pixel."""
        w, h = struct.unpack_from("<II", d, 12)
        off = struct.unpack_from("<I", d, 20)[0]
        pal = np.frombuffer(d, np.uint8, 1024, 148).reshape(256, 4)
        idx = np.frombuffer(d, np.uint8, w * h, off)
        alpha = np.frombuffer(d, np.uint8, w * h, off + w * h)
        rgba = np.empty((w * h, 4), np.uint8)
        rgba[:, 0], rgba[:, 1], rgba[:, 2] = pal[idx, 2], pal[idx, 1], pal[idx, 0]
        rgba[:, 3] = alpha
        return Image.fromarray(rgba.reshape(h, w, 4), "RGBA")
