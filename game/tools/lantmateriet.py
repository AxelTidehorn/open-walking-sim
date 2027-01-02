"""Lantmäteriet's Markhöjdmodell grid 1+ (1 m bare-ground model from laser scanning, RH2000 heights, CC-BY-4.0) read straight from the
cloud-optimised GeoTIFFs on dl1.lantmateriet.se, no GDAL: range requests for the 512 px tiles a window needs, deflate and the
floating-point predictor. The files are 10 x 10 km in SWEREF99 TM (EPSG:3006). Needs numpy, and a Geotorget login that has ordered the
product: the cloud environment's network secret for dl1.lantmateriet.se supplies it (see game/README.md).
"""
import math, struct, time, urllib.error, urllib.request, zlib
import numpy as np

BASE = "https://dl1.lantmateriet.se/hojd/data/grid/mhm"


def sweref(lat, lon):
    """SWEREF99 TM (GRS80, central meridian 15 E, scale 0.9996, false easting 500 km) forward: (northing, easting), numpy arrays or floats.
    Gauss-Krüger series as in Lantmäteriet's formulas, millimetre-exact."""
    a, f = 6378137.0, 1 / 298.257222101
    e2 = f * (2 - f)
    n = f / (2 - f)
    ah = a / (1 + n) * (1 + n * n / 4 + n ** 4 / 64)
    A, B, C, D = e2, (5 * e2 ** 2 - e2 ** 3) / 6, (104 * e2 ** 3 - 45 * e2 ** 4) / 120, 1237 * e2 ** 4 / 1260
    b = [n / 2 - 2 * n * n / 3 + 5 * n ** 3 / 16 + 41 * n ** 4 / 180, 13 * n * n / 48 - 3 * n ** 3 / 5 + 557 * n ** 4 / 1440,
         61 * n ** 3 / 240 - 103 * n ** 4 / 140, 49561 * n ** 4 / 161280]
    p, dl = np.radians(lat), np.radians(np.asarray(lon, dtype=float) - 15.0)
    s = np.sin(p)
    ps = p - s * np.cos(p) * (A + B * s ** 2 + C * s ** 4 + D * s ** 6)
    xi, eta = np.arctan(np.tan(ps) / np.cos(dl)), np.arctanh(np.cos(ps) * np.sin(dl))
    N, E = xi.copy(), eta.copy()
    for k in range(4):
        N = N + b[k] * np.sin(2 * (k + 1) * xi) * np.cosh(2 * (k + 1) * eta)
        E = E + b[k] * np.cos(2 * (k + 1) * xi) * np.sinh(2 * (k + 1) * eta)
    return .9996 * ah * N, .9996 * ah * E + 500000.0


def get(url, a, b):
    req = urllib.request.Request(url, headers={"Range": f"bytes={a}-{b}", "User-Agent": "somewhere-dev"})
    for k in range(6):  # dl1 answers an odd request with 403 even with a valid login (about one in six, 2026-12-09): try again
        try:
            with urllib.request.urlopen(req, timeout=120) as r: return r.read()
        except urllib.error.HTTPError as e:
            if e.code not in (403, 429, 500, 502, 503) or k == 5: raise
            time.sleep(.5 * 2 ** k)


class Tif:
    """One 10 km file, full resolution only (the first IFD)."""
    def __init__(self, url):
        self.url, self.cache = url, {}
        head = get(url, 0, 65535)
        assert head[:4] == b"II*\x00", "expected a little-endian classic TIFF"
        off = struct.unpack("<I", head[4:8])[0]
        tags = {}
        for k in range(struct.unpack("<H", head[off:off + 2])[0]):
            t, typ, n = struct.unpack("<HHI", head[off + 2 + 12 * k:off + 10 + 12 * k])
            tags[t] = (typ, n, head[off + 10 + 12 * k:off + 14 + 12 * k])
        def arr(t, fmt, size):
            typ, n, raw = tags[t]
            if n * size <= 4: return list(struct.unpack("<%d%s" % (n, fmt), raw[:n * size]))
            a = struct.unpack("<I", raw)[0]
            return list(struct.unpack("<%d%s" % (n, fmt), head[a:a + n * size] if a + n * size <= len(head) else get(url, a, a + n * size - 1)))
        one = lambda t: arr(t, "H" if tags[t][0] == 3 else "I", 2 if tags[t][0] == 3 else 4)[0]
        self.w, self.h, self.tw, self.th = one(256), one(257), one(322), one(323)
        self.plain = one(317) == 1  # a few files (627_49 to 627_54) have the numbers as they are
        assert one(259) == 8 and one(317) in (1, 3) and one(258) == 32, "expected deflate, the floating-point predictor or none, and float32"
        self.offs, self.cnts = arr(324, "I", 4), arr(325, "I", 4)
        sc, tie = arr(33550, "d", 8), arr(33922, "d", 8)
        assert sc[0] == 1.0 and sc[1] == 1.0
        self.e0, self.n0 = tie[3], tie[4]  # the top-left corner of the top-left pixel

    def tile(self, ti, tj):
        if (ti, tj) in self.cache: return self.cache[(ti, tj)]
        k = tj * ((self.w + self.tw - 1) // self.tw) + ti
        raw = zlib.decompress(get(self.url, self.offs[k], self.offs[k] + self.cnts[k] - 1))
        if self.plain: return self.cache.setdefault((ti, tj), np.frombuffer(raw, "<f4").reshape(self.th, self.tw))
        rows = np.frombuffer(raw, dtype=np.uint8).reshape(self.th, self.tw * 4).astype(np.uint32)
        rows = (np.cumsum(rows, axis=1) & 255).astype(np.uint8)  # undo the byte differencing
        planes = rows.reshape(self.th, 4, self.tw)  # most significant byte plane first
        a = np.ascontiguousarray(planes[:, ::-1, :].transpose(0, 2, 1)).view("<f4").reshape(self.th, self.tw)
        self.cache[(ti, tj)] = a
        return a


_FILES = {}


def sample(N, E):
    """The height of the 1 m pixel holding each SWEREF99 TM point (arrays); NaN where the model has no data."""
    out = np.full(N.shape, np.nan, dtype=np.float32)
    fy, fx = (np.floor(N / 10000)).astype(int), (np.floor(E / 10000)).astype(int)
    for y, x in set(zip(fy.ravel().tolist(), fx.ravel().tolist())):
        if (y, x) not in _FILES: _FILES[(y, x)] = Tif(f"{BASE}/{y // 10}_{x // 10}/m{y}_{x}.tif")
        t = _FILES[(y, x)]
        m = (fy == y) & (fx == x)
        px, py = np.floor(E[m] - t.e0).astype(int), np.floor(t.n0 - N[m]).astype(int)
        v = np.empty(px.shape, dtype=np.float32)
        for tj in np.unique(py // t.th):
            for ti in np.unique(px // t.tw):
                k = ((py // t.th) == tj) & ((px // t.tw) == ti)
                v[k] = t.tile(int(ti), int(tj))[py[k] % t.th, px[k] % t.tw]
        out[m] = v
    out[out < -1000] = np.nan  # nodata -9999
    return out


if __name__ == "__main__":  # self-check: SWEREF99 TM against PROJ, then one height at Moheda
    N, E = sweref(66.0, 24.0)  # pyproj (PROJ, EPSG:4326 -> 3006) gives N 7349217.668, E 907351.981
    assert abs(N - 7349217.668) < .01 and abs(E - 907351.981) < .01, (N, E)
    print("Moheda centre", sample(*[np.array([v]) for v in sweref(57.00436, 14.57281)]), "m above sea level (RH2000)")
