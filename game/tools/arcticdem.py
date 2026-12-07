"""ArcticDEM 2 m mosaic (v4.1, PGC, CC-BY-4.0) read straight from its cloud-optimised GeoTIFF on AWS, no GDAL: range requests for the 512 px
tiles a window needs, a TIFF LZW decoder and the floating-point predictor, bilinear sampling at points given in EPSG:3413 (polar stereographic).
Needs numpy. Heights are ellipsoidal (a DSM: boulders and shrubs included), so the caller calibrates them against another model.
shortcut: reads one 50 km sub-tile (the one the point falls in); a window crossing its edge would need the neighbour.
"""
import math, struct, urllib.request
import numpy as np

BASE = "https://pgc-opendata-dems.s3.us-west-2.amazonaws.com/arcticdem/mosaics/v4.1/2m"
A, E2 = 6378137.0, 0.00669437999014


def to3413(lat, lon):
    """EPSG:3413 (lat_ts 70, lon0 -45) forward, numpy arrays or floats."""
    e = math.sqrt(E2)
    la, lo = np.radians(lat), np.radians(np.asarray(lon, dtype=float) + 45.0)
    t = lambda p: np.tan(np.pi / 4 - p / 2) / ((1 - e * np.sin(p)) / (1 + e * np.sin(p))) ** (e / 2)
    ts = math.radians(70.0)
    m = math.cos(ts) / math.sqrt(1 - E2 * math.sin(ts) ** 2)
    rho = A * m * t(la) / t(ts)
    return rho * np.sin(lo), -rho * np.cos(lo)


def tile_name(x, y):
    """The 50 km sub-tile holding the 3413 point: {row}_{col}_{subrow}_{subcol}; rows count up from y = -3.4e6 (row 7 starts there), columns from x = -4.1e6."""
    row, col = math.floor((y + 1.3e6) / 1e5) + 28, math.floor(x / 1e5) + 41
    return f"{row:02d}_{col:02d}_{1 if (y % 1e5) < 5e4 else 2}_{1 if (x % 1e5) < 5e4 else 2}"


def get(url, a, b):
    req = urllib.request.Request(url, headers={"Range": f"bytes={a}-{b}", "User-Agent": "somewhere-dev"})
    with urllib.request.urlopen(req, timeout=120) as r: return r.read()


def lzw(data, size):
    """TIFF LZW (MSB first, early change) into `size` bytes."""
    out = bytearray()
    table = [bytes([i]) for i in range(256)] + [b"", b""]
    bits, nb, width, prev = 0, 0, 9, None
    i = 0
    n = len(data)
    while i < n or nb >= width:
        while nb < width and i < n:
            bits = (bits << 8) | data[i]; i += 1; nb += 8
        if nb < width: break
        code = (bits >> (nb - width)) & ((1 << width) - 1)
        nb -= width; bits &= (1 << nb) - 1
        if code == 257: break
        if code == 256:
            table = table[:258]; width = 9; prev = None; continue
        if prev is None: ent = table[code]
        else:
            ent = table[code] if code < len(table) else prev + prev[:1]
            table.append(prev + ent[:1])
        out += ent
        prev = ent
        L = len(table)
        width = 9 if L < 511 else 10 if L < 1023 else 11 if L < 2047 else 12
        if len(out) >= size: break
    return bytes(out)


class Cog:
    def __init__(self, url):
        self.url = url
        head = get(url, 0, 65535)
        assert head[:4] == b"II+\x00", "expected a little-endian BigTIFF"
        self.levels = []
        off = struct.unpack("<Q", head[8:16])[0]
        while off:
            buf = head if off + 8 < len(head) and off + 8 + 20 * 40 < len(head) else get(url, off, off + 20 * 40 + 16)
            base = off if buf is not head else 0
            o = off - base
            cnt = struct.unpack("<Q", buf[o:o + 8])[0]
            tags = {}
            for k in range(cnt):
                e = buf[o + 8 + k * 20:o + 28 + k * 20]
                tag, typ, n = struct.unpack("<HHQ", e[:12])
                tags[tag] = (typ, n, e[12:])
            nxt = struct.unpack("<Q", buf[o + 8 + cnt * 20:o + 16 + cnt * 20])[0]
            self.levels.append(self._level(tags))
            off = nxt
        b = self.levels[0]
        for lv in self.levels[1:]:  # overviews carry no geo tags: same corner, coarser pixels
            if lv["scale"] is None: lv["scale"] = [b["scale"][0] * b["w"] / lv["w"], b["scale"][1] * b["h"] / lv["h"], 0]; lv["tie"] = b["tie"]

    def _array(self, tag, tags, fmt, size):
        typ, n, raw = tags[tag]
        if n * size <= 8: return list(struct.unpack("<%d%s" % (n, fmt), raw[:n * size]))
        a = struct.unpack("<Q", raw)[0]
        return list(struct.unpack("<%d%s" % (n, fmt), get(self.url, a, a + n * size - 1)))

    def _level(self, tags):
        sc = self._array(33550, tags, "d", 8) if 33550 in tags else None
        tie = self._array(33922, tags, "d", 8) if 33922 in tags else None
        v = lambda t: struct.unpack("<H", tags[t][2][:2])[0] if tags[t][0] == 3 else struct.unpack("<I", tags[t][2][:4])[0]
        return {"w": v(256), "h": v(257), "tw": v(322), "th": v(323), "comp": v(259), "pred": v(317) if 317 in tags else 1,
                "offs": self._array(324, tags, "Q", 8), "cnts": self._array(325, tags, "I", 4), "scale": sc, "tie": tie, "cache": {}}

    def tile(self, L, ti, tj):
        lv = self.levels[L]
        key = (ti, tj)
        if key in lv["cache"]: return lv["cache"][key]
        k = tj * ((lv["w"] + lv["tw"] - 1) // lv["tw"]) + ti
        raw = get(self.url, lv["offs"][k], lv["offs"][k] + lv["cnts"][k] - 1)
        tw, th = lv["tw"], lv["th"]
        assert lv["comp"] == 5 and lv["pred"] == 3, "expected LZW with the floating-point predictor"
        rows = np.frombuffer(lzw(raw, tw * th * 4), dtype=np.uint8).reshape(th, tw * 4).astype(np.uint32)
        rows = (np.cumsum(rows, axis=1) & 255).astype(np.uint8)
        planes = rows.reshape(th, 4, tw)  # most significant byte plane first
        a = np.ascontiguousarray(planes[:, ::-1, :].transpose(0, 2, 1)).view("<f4").reshape(th, tw)
        lv["cache"][key] = a
        return a

    def pick(self, metres):
        """The coarsest level whose pixels are not larger than `metres`."""
        best = 0
        for i, lv in enumerate(self.levels):
            if lv["scale"][0] <= metres + 1e-6: best = i
        return best

    def sample(self, L, X, Y):
        """Bilinear heights at 3413 points (arrays); NaN where the model has no data."""
        lv = self.levels[L]
        sx, sy = lv["scale"][0], lv["scale"][1]
        x0, y0 = lv["tie"][3], lv["tie"][4]  # corner of the top-left pixel
        gx, gy = (X - x0) / sx - .5, (y0 - Y) / sy - .5
        ix, iy = np.floor(gx).astype(int), np.floor(gy).astype(int)
        fx, fy = gx - ix, gy - iy
        out = np.zeros(X.shape + (4,), dtype=np.float32)
        for k, (dx, dy) in enumerate([(0, 0), (1, 0), (0, 1), (1, 1)]):
            px = np.clip(ix + dx, 0, lv["w"] - 1)
            py = np.clip(iy + dy, 0, lv["h"] - 1)
            for tj in np.unique(py // lv["th"]):
                for ti in np.unique(px // lv["tw"]):
                    m = ((py // lv["th"]) == tj) & ((px // lv["tw"]) == ti)
                    if m.any(): out[..., k][m] = self.tile(L, int(ti), int(tj))[py[m] % lv["th"], px[m] % lv["tw"]]
        out[out < -1000] = np.nan  # nodata -9999
        return (out[..., 0] * (1 - fx) + out[..., 1] * fx) * (1 - fy) + (out[..., 2] * (1 - fx) + out[..., 3] * fx) * fy


def open_for(lat, lon):
    x, y = to3413(lat, lon)
    n = tile_name(float(x), float(y))
    r, c = n.split("_")[:2]
    return Cog(f"{BASE}/{r}_{c}/{n}_2m_v4.1_dem.tif")
