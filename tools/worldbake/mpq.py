"""Minimaler Leser fuer die MPQ-Archive des 3.3.5a-Clients (nur Standardbibliothek).

Kann, was Kartenbilder und DBC-Tabellen brauchen: Hash-/Blocktabelle, Sektoren, zlib und bzip2.
"""
import bz2
import struct
import zlib


def _crypt_table():
    seed, table = 0x00100001, [0] * 0x500
    for i in range(256):
        idx = i
        for _ in range(5):
            seed = (seed * 125 + 3) % 0x2AAAAB
            hi = (seed & 0xFFFF) << 16
            seed = (seed * 125 + 3) % 0x2AAAAB
            table[idx] = hi | (seed & 0xFFFF)
            idx += 0x100
    return table


TABLE = _crypt_table()


def _hash(name, kind):
    a, b = 0x7FED7FED, 0xEEEEEEEE
    for ch in name.upper().encode("latin-1"):
        a = (TABLE[(kind << 8) + ch] ^ (a + b)) & 0xFFFFFFFF
        b = (ch + a + b + (b << 5) + 3) & 0xFFFFFFFF
    return a


def _decrypt(data, key):
    seed, out = 0xEEEEEEEE, []
    for (v,) in struct.iter_unpack("<I", data):
        seed = (seed + TABLE[0x400 + (key & 0xFF)]) & 0xFFFFFFFF
        v ^= (key + seed) & 0xFFFFFFFF
        key = (((~key << 21) + 0x11111111) | (key >> 11)) & 0xFFFFFFFF
        seed = (v + seed + (seed << 5) + 3) & 0xFFFFFFFF
        out.append(v)
    return out


def _unpack(data, size):
    if len(data) >= size:
        return data
    kind = data[0]
    if kind == 0x02:
        return zlib.decompress(data[1:])
    if kind == 0x10:
        return bz2.decompress(data[1:])
    raise ValueError("Kompression 0x%02x nicht unterstuetzt" % kind)


class Archive:
    def __init__(self, path):
        self.f = open(path, "rb")
        head = self.f.read(44)
        if head[:4] != b"MPQ\x1a":
            raise ValueError("kein MPQ: %s" % path)
        _, hsize, _, version, shift, hpos, bpos, hn, bn = struct.unpack("<4sIIHHIIII", head[:32])
        hibpos = 0
        if version >= 1:
            hibpos, hhi, bhi = struct.unpack("<QHH", head[32:44])
            hpos |= hhi << 32
            bpos |= bhi << 32
        self.sector = 512 << shift
        h = self._table(hpos, hn, "(hash table)")
        b = self._table(bpos, bn, "(block table)")
        hi = [0] * bn
        if hibpos:
            self.f.seek(hibpos)
            hi = list(struct.unpack("<%dH" % bn, self.f.read(2 * bn)))
        self.blocks = [(b[i * 4] | (hi[i] << 32), b[i * 4 + 1], b[i * 4 + 2], b[i * 4 + 3]) for i in range(bn)]
        self.index = {}
        for i in range(hn):
            a, c, _, blk = h[i * 4:i * 4 + 4]
            if blk < bn:
                self.index.setdefault((a, c), blk)

    def _table(self, pos, n, key):
        self.f.seek(pos)
        return _decrypt(self.f.read(16 * n), _hash(key, 3))

    def read(self, name):
        blk = self.index.get((_hash(name, 1), _hash(name, 2)))
        if blk is None:
            return None
        pos, csize, size, flags = self.blocks[blk]
        if not flags & 0x80000000 or size == 0 or flags & 0x02000000:
            return None
        if flags & 0x00010100:
            raise ValueError("verschluesselt/imploded: %s" % name)
        self.f.seek(pos)
        raw = self.f.read(csize)
        if not flags & 0x00000200:
            return raw[:size]
        if flags & 0x01000000:
            return _unpack(raw, size)
        n = (size + self.sector - 1) // self.sector
        off = struct.unpack("<%dI" % (n + 1), raw[:4 * (n + 1)])
        return b"".join(_unpack(raw[off[i]:off[i + 1]], min(self.sector, size - i * self.sector)) for i in range(n))
