"""Zugriff auf den WoW-3.3.5a-Client: MPQ-Archive, DBC-Tabellen, Weltkartenbilder.

Spaetere Archive (Patches, Locale-Patches) haben Vorrang vor frueheren.
"""
import glob
import io
import os
import struct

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
        return None if d is None else Image.open(io.BytesIO(d)).convert("RGBA")
