"""Build game/data/moheda.json: OpenStreetMap features + a terrain height grid, in local metres (x east, z south).

Usage (from game/): python3 tools/build_world.py [moheda|salka|mv01..|part0..] [cached.osm] > data/<area>.json
(--overview: the paper map's backdrop for the whole road, land cover and roads: python3 tools/build_world.py --overview <folder for downloads> > data/road_map.json)
(--transit: only the bus stops and lines, into the existing data: python3 tools/build_world.py vrigstad --transit > /tmp/v.json && mv /tmp/v.json data/vrigstad.json)
A further tile of a place, next to its first (Sälka along Kungsleden): python3 tools/build_world.py salka --tile=0,-1 > data/salka_0_-1.json
A tile is the same 2 x HALF square in the place's own projection, moved by whole tiles (x east, z south), in its own local metres; it shares the
first tile's height zero (base_masl, read from data/<area>.json) and has no far rings, so the grids meet point for point at the seams.
No dependencies. Without a cached file it downloads the OSM API `map` call for the area.
Heights: Moheda reads Lantmäteriet's 1 m ground model (tools/lantmateriet.py, needs numpy and a Geotorget login that has ordered
Markhöjdmodell grid 1+), the median over each grid cell. The far rings and Sälka's calibration use Mapzen/Tilezen Terrarium tiles on AWS
(zoom 14, ~5 m pixels over a ~30 m surface model).
"""
import functools, itertools, sys, re, json, math, struct, zlib, urllib.error, urllib.request, xml.etree.ElementTree as ET
import road_widths
import water_fixes
from road_widths import place_ll
from road_join import cut_area
from road_seams import EAST, PARTS, PRESSED, RAIL, ROAD, ROAD_HALF, SQUARES, WHOLE

AREAS = {  # name: (lat, lon of the centre, metres of data each way, height grid spacing, far rings: [(half width, spacing, source)] or None, source of the near grid)
    "moheda": (57.00436, 14.57281, 1300, 5, None, "lm"),  # as in experiments 02-04
    # a new town of this kind is one line: the OSM place node's lat, lon (api.openstreetmap.org map call) and the same numbers
    "vrigstad": (57.35462, 14.47413, 1300, 5, None, "lm"),  # Småland village, like Moheda; the first place built with no hand edits (D-008)
    "jonkoping": (57.779, 14.167, 1300, 5, None, "lm"),  # the first town of size: between Munksjön and Vättern
    "vaxjo": (56.8804, 14.8054, 1300, 5, None, "lm"),  # the square, the station, the cathedral and the north end of Växjösjön
    "kalmar": (56.6625, 16.3590, 1300, 5, None, "lm"),  # Kvarnholmen with the square and the cathedral, the station, and the castle by the sound
    "varnamo": (57.1850, 14.0410, 1300, 5, None, "lm"),  # by the river Lagan: the square, the station and the church
    "jokkmokk": (66.60585, 19.83793, 1300, 5, None, "lm"),  # Norrbotten, just inside the Arctic Circle
    "bracke": (62.7515, 15.4200, 1300, 5, None, "lm"),  # Jämtland: hills, a lake, a railway junction and the E14; the first place built only to test the generator on data it was not tuned on
    # STF Sälka fjällstuga on Kungsleden, 790 m. The tile is 2.4 km at 6 m from Lantmäteriet's 1 m ground model (laser, 2020); so is the first ring
    # (every 30 m, each point the same 6 m median as a tile's, so a further tile meets it exactly); each ring takes the grid step of the one inside it
    # times 5 / 3.3 / 2 and carries the mountains on; every ring's half width is a whole number of the next one's steps and of the tile grid's half steps
    "salka": (67.9462, 18.2820, 1200, 6, [(3600, 30, "lm"), (9000, 100, "terrarium"), (18000, 200, "terrarium")], "lm"),
}
for _k, _of in WHOLE.items(): AREAS[_k] = AREAS[_of][:2] + (ROAD_HALF, 5, None, "lm")
for _k, (_, _, _of, _at) in PARTS.items(): AREAS[_k] = AREAS[_of][:2] + (_at[2], 5, None, "lm")
AREA = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] in AREAS else "moheda"
LAT0, LON0, HALF, STEP, FAR, NEAR_SRC = AREAS[AREA]
KX, KY = 111320 * math.cos(math.radians(LAT0)), 110540
TILE = next((tuple(int(v) for v in a[7:].split(",")) for a in sys.argv if a.startswith("--tile=")), (0, 0))
sys.argv = [a for a in sys.argv if not a.startswith("--tile=")]
OX, OZ = TILE[0] * 2 * HALF, TILE[1] * 2 * HALF  # the tile's centre in the first tile's metres
if TILE != (0, 0): FAR = None
if AREA in ROAD: OX, OZ = (a - b for a, b in zip(ROAD[AREA], SQUARES[WHOLE.get(AREA, "moheda")]))
if AREA in PARTS: OX, OZ = PARTS[AREA][3][:2]
MARGIN = 30 if AREA in ROAD or AREA in PARTS or AREA in ("salka", "moheda", "vrigstad", "jonkoping", "vaxjo", "kalmar", "varnamo") else 0  # height data past the tile's edge: slopes, banks and the ground's colour at the seam see the neighbour's ground
PLACE = {"name": AREA, "lat": LAT0, "lon": LON0, "tile": list(TILE), "origin": [OX, OZ]}
LEAN, LIFT = [0, 0], lambda x: 0.0
if AREA in PRESSED:
    (_x0, *_by0), (_x1, *_by1), _up = PRESSED[AREA]
    _per = [(q - p) / (_x1 - _x0) for p, q in zip(_by0, _by1)]
    _by = [p + k * (ROAD[AREA][0] - _x0) for p, k in zip(_by0, _per)]  # how far the land is moved in the square's middle
    def LIFT(x): import numpy as np; return np.interp(x + ROAD[AREA][0], *zip(*_up))
    OX, OZ, LEAN = OX - _by[0], OZ - _by[1], [-_per[0], -_per[1]]
    PLACE |= {"origin": [OX, OZ], "lean": LEAN}
LL = place_ll(PLACE)  # local metres of this tile -> lat, lon (numpy or float)
Z = 14


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "map-build/0.1"})
    with urllib.request.urlopen(req, timeout=120) as r: return r.read()


def osm_box(folder, i, j):
    """OSM's map of the box i/20, j/20 degrees (lon, lat), kept in folder, as four parsed quarters: a town's whole box holds more than the server gives out at once."""
    import os, time
    for k in range(4):
        p, a, b = f"{folder}/{i}_{j}_{k}.xml", i / 20 + k % 2 / 40, j / 20 + k // 2 / 40
        while not os.path.exists(p):
            try: d = fetch(f"https://api.openstreetmap.org/api/0.6/map?bbox={a:.3f},{b:.3f},{a + .025:.3f},{b + .025:.3f}")
            except urllib.error.HTTPError as e:
                if e.code != 429: raise
                time.sleep(int(e.headers.get("Retry-After") or 60)); continue  # it has given out enough for now, and says when there is more
            with open(p + ".part", "wb") as f: f.write(d)
            os.replace(p + ".part", p)
        yield ET.parse(p).getroot()


def png_rgb(data):
    """Decode an 8-bit RGB or palette, non-interlaced PNG (Terrarium tiles; the NMD map) into rows of RGB."""
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    i, idat = 8, b""
    while i < len(data):
        n, kind = struct.unpack(">I4s", data[i:i + 8])
        body = data[i + 8:i + 8 + n]
        if kind == b"IHDR":
            w, h, depth, ctype, _, _, inter = struct.unpack(">IIBBBBB", body)
            assert depth == 8 and ctype in (2, 3) and inter == 0, "unexpected PNG format"
        elif kind == b"PLTE": plte = body
        elif kind == b"IDAT": idat += body
        i += 12 + n
    bpp = 3 if ctype == 2 else 1
    raw, stride = zlib.decompress(idat), w * bpp
    rows, prev, o = [], bytearray(stride), 0
    for _ in range(h):
        f, line = raw[o], bytearray(raw[o + 1:o + 1 + stride]); o += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b, c = prev[x], prev[x - bpp] if x >= bpp else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + b) & 255
            elif f == 3: line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(line if ctype == 2 else bytearray(b"".join(plte[3 * k:3 * k + 3] for k in line))); prev = line
    return w, h, rows


_LM_SHIFT = []


def lm_heights(half, step, base=None, win=None):
    """Lantmäteriet's 1 m ground model, each grid point the median of the win x win metres round it (win: the grid step; a ring takes the
    near tile's, so its points equal the tile's where they meet). Heights above sea level, RH2000."""
    import numpy as np, lantmateriet as lm
    xs = np.arange(2 * half // step + 1) * step - half
    win = win or step
    sub = np.arange(win) - (win - 1) / 2  # 1 m sample offsets inside a cell
    v = []
    for some in np.array_split(xs, max(1, len(xs) // 150)):  # strip by strip: a whole stretch of road took 8 GB
        X, Zl = np.broadcast_arrays(xs[None, :, None, None] + sub[None, None, None, :], some[:, None, None, None] + sub[None, None, :, None])
        v.append(np.nanmedian(lm.sample(*lm.sweref(*LL(X, Zl))) + LIFT(X), axis=(2, 3)))  # median: the model has odd pixels tens of metres too low
    v = np.concatenate(v)
    if np.isnan(v).any(): sys.stderr.write(f"Lantmäteriet: {int(np.isnan(v).sum())} grid points without data take the mean\n")
    v = np.where(np.isnan(v), np.nanmean(v), v)
    if FAR and base is None:  # the Terrarium rings: move them onto this model's datum by the median difference
        t = heights(half, 60, 0, "terrarium")
        ref = np.array(t["dm"], dtype=float).reshape(t["n"], t["n"]) / 10
        _LM_SHIFT.append(float(np.median(v[::60 // step, ::60 // step] - ref)))
        sys.stderr.write(f"Lantmäteriet minus Terrarium: median {_LM_SHIFT[0]:.1f} m\n")
    base = round(float(v.min()), 1) if base is None else base  # rounded before use: a further tile or ring reads the stored value
    return {"x0": -half, "step": step, "n": v.shape[0], "base_masl": base, "src": "lm", "dm": [int(round((q - base) * 10)) for q in v.ravel()]}


# NMD 2023 base layer v2.1 classes and their colours (from its .qml): the WMS serves the classes only as a picture
NMD = {int(v): tuple(int(c[k:k + 2], 16) for k in (0, 2, 4)) for v, c in (e.split(":") for e in "3:ffffbc 23:28dc82 43:00f000 51:581313 52:e24549 53:161616 54:8c1964 61:6699cc 62:89ccf9 111:6d8b05 112:2c5f00 113:4e6f00 114:38a800 115:4be600 116:aaff00 117:96e600 118:cdcd66 121:588b54 122:2f5e50 123:22735a 124:43876f 125:88cd9b 126:a4f578 127:abcd78 128:888844 200:c29cd5 211:884464 212:cd6699 213:f579b6 214:d59dbb 215:73004b 216:a80084 217:e600a9 218:ff00c5 221:6d4286 222:a866cc 223:aa66cd 224:c979f5 225:c29ed6 226:4b0073 227:8400a8 228:a900e6 230:86cc66 411:e0e0e0 412:ffffff 413:ffbde8 4211:ccd69e 4212:abc8a6 4213:9eb591 4221:d6c29e 4222:cdaa66 4223:886f44 4231:ffebae 4232:ffd27e 4233:ffbe7e".split())}

# NMD 2018 (same licence; 2023 has no data in the mountains yet): its classes, and the 2023 code each stands for (42, open ground with
# vegetation, has no 2023 equal: 420 is "heath, kind unknown")
NMD2018 = {int(v): tuple(int(c[k:k + 2], 16) for k in (0, 2, 4)) for v, c in (e.split(":") for e in "2:c29ed7 3:ffffbe 41:e1e1e1 42:ffd37f 51:5a1414 52:e5464b 53:191919 61:6699cd 62:8accfa 111:6e8c05 112:2d5f00 113:4e7000 114:38a800 115:4ce600 116:aaff00 117:97e600 118:cdcd66 121:598c55 122:305e50 123:23735a 124:438870 125:89cd9b 126:a5f578 127:abcd78 128:898944".split())}
TO2023 = {2: 200, 41: 411, 42: 420}


def nmd_classes(layer, pal, e0, n1, w, h, px=10):  # w x h class codes, px metres each, from the north-west corner e0, n1 (SWEREF 99 TM)
    import numpy as np
    url = (f"https://geodata.naturvardsverket.se/geoserver/ows?service=WMS&version=1.1.1&request=GetMap&layers=lc-nmd:{layer}"
           f"&styles=&srs=EPSG:3006&bbox={e0},{n1 - h * px},{e0 + w * px},{n1}&width={w}&height={h}&format=image/png")
    _, _, rows = png_rgb(fetch(url))
    img, at = np.unique(np.array([np.frombuffer(bytes(r), np.uint8) for r in rows]).reshape(-1, 3) @ [65536, 256, 1], return_inverse=True)  # each colour once: the whole country round the roads took 5 GB
    img = np.stack([img >> 16, img >> 8 & 255, img & 255], 1).astype(float)
    codes, cols = np.array(list(pal)), np.array(list(pal.values()), dtype=float)
    dist = ((img[:, None] - cols) ** 2).sum(-1)
    return np.where(dist.min(-1) <= 27, codes[dist.argmin(-1)], 0)[at].reshape(h, w)  # 0: no data, or a colour that is no class (within 3 per channel)


def nmd_cover(half, step=10):
    """Naturvårdsverket's national land cover (NMD 2023 v2.1, else 2018; 10 m, CC0) at the local grid points: the class codes, read back from the
    colours of a WMS picture (the server offers no WCS for it; its colours are off the palette by a unit or two, so the nearest wins)."""
    import numpy as np, lantmateriet as lm
    xs = np.arange(2 * half // step + 1) * step - half
    X, Zl = np.meshgrid(xs, xs)
    N, E = lm.sweref(*LL(X, Zl))
    e0, n1 = math.floor(E.min() / 10) * 10 - 20, math.ceil(N.max() / 10) * 10 + 20
    w, h = (math.ceil(E.max() / 10) * 10 + 20 - e0) // 10, (n1 - math.floor(N.min() / 10) * 10 + 20) // 10
    classes = lambda layer, pal: nmd_classes(layer, pal, e0, n1, w, h)
    cls = classes("LC.LandCoverRaster.Bas.2023.v2.x", NMD)
    if (cls == 412).mean() > .9:  # an all-white picture is no data, not a glacier
        sys.stderr.write("NMD 2023 has no data here; NMD 2018 instead\n")
        cls = np.vectorize(lambda q: TO2023.get(q, q))(classes("LC.LandCoverRaster.Bas.2018", NMD2018))
    v = cls[np.floor((n1 - N) / 10).astype(int), np.floor((E - e0) / 10).astype(int)]
    return {"x0": -half, "step": step, "n": len(xs), "c": [int(q) for q in v.ravel()]}


def heights(half=None, step=None, base=None, src=None):
    if src == "lm": return lm_heights(half, step, base, STEP)
    if not half and NEAR_SRC == "lm": return dict(lm_heights(HALF + MARGIN, STEP, BASE), half=HALF)
    tiles = {}
    HALF_, STEP_, Z = half or HALF, step or STEP, (12 if half <= 6000 else 10) if half else 14  # the far rings read coarser tiles, ~20 and ~80 m pixels, around the source's own 30 m
    def px(x, z):  # local metres -> global pixel coords at zoom Z
        lat, lon = LL(x, z)
        n = 2 ** Z * 256
        return (lon + 180) / 360 * n, (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n
    def h(gx, gy):
        tx, ty = int(gx // 256), int(gy // 256)
        if (tx, ty) not in tiles:
            _, _, rows = png_rgb(fetch(f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{Z}/{tx}/{ty}.png"))
            tiles[(tx, ty)] = rows
        r = tiles[(tx, ty)][int(gy) % 256]; x = int(gx) % 256 * 3
        return r[x] * 256 + r[x + 1] + r[x + 2] / 256 - 32768
    n = 2 * HALF_ // STEP_ + 1
    v = []
    for j in range(n):
        for i in range(n):
            gx, gy = px(-HALF_ + i * STEP_, -HALF_ + j * STEP_)
            fx, fy = gx - .5 - math.floor(gx - .5), gy - .5 - math.floor(gy - .5)  # bilinear between pixel centres
            x0, y0 = math.floor(gx - .5), math.floor(gy - .5)
            v.append((h(x0, y0) * (1 - fx) + h(x0 + 1, y0) * fx) * (1 - fy) + (h(x0, y0 + 1) * (1 - fx) + h(x0 + 1, y0 + 1) * fx) * fy)
    for _ in range(2 if not half else 1):  # two 3x3 box passes: removes the stair steps of the ~30 m source resampled to 5 m pixels
        v = [sum(v[min(max(j + b, 0), n - 1) * n + min(max(i + a, 0), n - 1)] for a in (-1, 0, 1) for b in (-1, 0, 1)) / 9 for j in range(n) for i in range(n)]
    if _LM_SHIFT and half and base != 0: v = [q + _LM_SHIFT[0] for q in v]  # a ring (base 0 is a calibration grid, kept on its own datum)
    base = min(v) if base is None else base  # the far ring shares the near grid's zero
    return {"x0": -HALF_, "step": STEP_, "n": n, "base_masl": round(base, 1), "dm": [round((q - base) * 10) for q in v]}


WATER_DROP, MAX_CUT = .5, 1.0  # as in world/terrain.gd


def ground_at(P):
    """Lantmäteriet's ground at points (local metres): the median of the STEP x STEP metres round each, as a tile's grid point (m a.s.l.)."""
    import numpy as np, lantmateriet as lm
    P = np.array(P, dtype=float).reshape(-1, 2)
    sub = np.arange(STEP) - (STEP - 1) / 2
    X, Zl = np.broadcast_arrays(P[:, 0, None, None] + sub[None, None, :], P[:, 1, None, None] + sub[None, :, None])
    g = np.nanmedian(lm.sample(*lm.sweref(*LL(X, Zl))) + LIFT(X), axis=(1, 2))
    return np.where(np.isnan(g), np.nanmean(g), g)


def water_levels(pts):
    """The water surface at each point of a whole waterway (OSM draws it downstream, so the level only falls; it never undercuts the ground by
    more than MAX_CUT). Worked out here over the whole way, not in the game from one tile's clipped piece of it, so that neighbouring tiles
    agree where a stream crosses their seam. world/terrain.gd does the same from its own grid where the data has no levels (Moheda)."""
    lev, out = math.inf, []
    for g in ground_at(pts):
        lev = min(lev, float(g))
        out.append(round(max(lev, float(g) - MAX_CUT) - WATER_DROP, 2))
    return out


def lake_levels(poly, lines):
    """Per corner of a water area (closing point left out): the level of a waterway within 80 m, else its lowest shore less WATER_DROP."""
    lo = float(min(ground_at(poly[:-1]))) - WATER_DROP
    out = []
    for q in poly[:-1]:
        best, lev = 80.0, lo
        for p, L in lines:
            for i in range(len(p) - 1):
                (ax, az), (bx, bz) = p[i], p[i + 1]
                dx, dz = bx - ax, bz - az
                t = max(0.0, min(1.0, ((q[0] - ax) * dx + (q[1] - az) * dz) / max(dx * dx + dz * dz, 1e-4)))
                d = math.hypot(ax + dx * t - q[0], az + dz * t - q[1])
                if d < best: best, lev = d, L[i] + (L[i + 1] - L[i]) * t
        out.append(round(lev, 2))
    return out


def metres(v):  # OSM height values like "20", "20 m", "20.5"
    m = re.match(r"\s*([0-9.]+)", v or "")
    return float(m.group(1)) if m else 0.0


def bus_lines(root, ways, nodes, inside):  # OSM's bus route relations through the area, one line per number: its stops in each direction
    d2 = lambda p, q: (p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2
    variants = {}
    for r in root.iter("relation"):
        t = {x.get("k"): x.get("v") for x in r.findall("tag")}
        if t.get("type") != "route" or t.get("route") != "bus" or not t.get("ref"): continue
        pts = [p for m in r.findall("member") if m.get("type") == "way" and m.get("ref") in ways for p in ways[m.get("ref")][1] if inside(p)]
        via = []  # its stops here, in the route's order (stop positions on the road; a platform when that is all there is)
        for m in r.findall("member"):
            q = nodes.get(m.get("ref")) if m.get("type") == "node" and m.get("role", "").startswith(("stop", "platform")) else None
            if q and inside(q) and not any(d2(q, v) < 40 ** 2 for v in via): via.append(list(q))
        if len(pts) < 2: continue
        a = max(pts, key=lambda p: max(abs(p[0]), abs(p[1])))  # where it leaves the map (or ends): the point farthest out, then the one farthest from that
        b = max(pts, key=lambda p: d2(p, a))
        if via and d2(b, via[0]) < d2(a, via[0]): a, b = b, a  # a: the end before its first stop
        variants.setdefault(t["ref"], []).append([t.get("from", ""), list(a), t.get("to", ""), list(b), via])
    lines = []
    for ref, vs in variants.items():
        f = max(vs, key=lambda v: len(v[4]))  # the variant with most stops here; the other way, the one with most stops that runs from f's far end
        back = [v for v in vs if v[4] and d2(v[4][0], f[3]) < d2(v[4][0], f[1])]
        back = max(back, key=lambda v: len(v[4]))[4] if back else f[4][::-1]
        edge = [1 if max(abs(q[0]), abs(q[1])) > HALF - 150 else 0 for q in (f[1], f[3])]  # it leaves the map there (else it ends in the place: a terminus)
        if edge == [0, 1]: f, back, edge = [f[2], f[3], f[0], f[1], back], f[4], [1, 0]  # in from the map edge, out again the same way
        lines.append([ref, f[0], f[1], f[2], f[3], f[4], edge, back])
    return lines


def in_poly(q, p):
    c = False
    for i in range(len(p) - 1):
        (x1, z1), (x2, z2) = p[i], p[i + 1]
        if (z1 > q[1]) != (z2 > q[1]) and q[0] < (x2 - x1) * (q[1] - z1) / (z2 - z1) + x1: c = not c
    return c
assert in_poly((1, 1), [(0, 0), (2, 0), (2, 2), (0, 2), (0, 0)]) and not in_poly((3, 1), [(0, 0), (2, 0), (2, 2), (0, 2), (0, 0)])


def garden(name, points, ways):
    """A park whose trees, hedges, flower beds and fountain OSM has one by one, for world/gardens.gd."""
    shape = next(pts for t, pts in ways.values() if t.get("leisure") == "park" and t.get("name") == name)
    lines = lambda key, kind: [pts for t, pts in ways.values() if t.get(key) == kind and pts and in_poly(pts[0], shape)]
    mid = lambda ring: [sum(p[k] for p in ring[:-1]) / (len(ring) - 1) for k in (0, 1)]
    round_ = [(mid(r), r) for r in lines("amenity", "fountain")]
    return {"shape": shape, "trees": [p for t, p in points if t.get("natural") == "tree" and in_poly(p, shape)], "hedges": lines("barrier", "hedge"),
            "beds": lines("landuse", "flowerbed"), "fountains": [[round(c[0], 1), round(c[1], 1), round(sum(math.dist(c, p) for p in r[:-1]) / (len(r) - 1), 1)] for c, r in round_]}


def broad_bridges(R, outlines):
    """OSM's walks over one bridge (man_made=bridge) as one way with the bridge's width: a narrow bridge each stood side by side over the canal (Vindbron, Jönköping)."""
    for name, ring in outlines:
        on = [r for r in R if r[3] == "bridge" and r[0] in ("pedestrian", "footway", "path", "cycleway") and in_poly([(r[1][0][k] + r[1][-1][k]) / 2 for k in (0, 1)], ring)]
        if len(on) < 2: continue
        d = lambda p: p[1][-1][0] - p[1][0][0], lambda p: p[1][-1][1] - p[1][0][1]
        ends = [r[1] if sum(f(r) * f(on[0]) for f in d) > 0 else r[1][::-1] for r in on]
        a, b = [[round(sum(e[i][k] for e in ends) / len(on), 1) for k in (0, 1)] for i in (0, -1)]
        l = math.dist(a, b)
        across = [((q[0] - a[0]) * (a[1] - b[1]) + (q[1] - a[1]) * (b[0] - a[0])) / l for q in ring]
        R[:] = [r for r in R if r not in on] + [["pedestrian", [a, b], "paved", "bridge", name, 5, 0, round(max(across) - min(across), 1)]]


def trimmed(p, h):
    """A lake's shore cut 200 m outside the square, as the sea's is, where it goes on far past it: Vidöstern is 18 km long, and the game stood still over it in the squares it only touches."""
    if max(max(abs(q[0]), abs(q[1])) for q in p) < h + 600: return [p]
    from shapely.geometry import Polygon, box
    left = Polygon([q[:2] for q in p]).buffer(0) & box(-h - 200, -h - 200, h + 200, h + 200)
    return [[[round(c, 1) for c in q] for q in g.exterior.coords] for g in getattr(left, "geoms", [left]) if g.geom_type == "Polygon" and not g.is_empty]


assert [len(q) for q in trimmed([[0, 0], [5000, 0], [5000, 50], [0, 50], [0, 0]], 1000)] == [5] and max(q[0] for q in trimmed([[0, 0], [5000, 0], [5000, 50], [0, 50], [0, 0]], 1000)[0]) == 1200


def sea(coast, h):
    """OSM's coast within h of the middle (ways with the sea on their right) -> the sea there as closed rings, with the square's sides put 200 m further out, so that no shore is drawn along them."""
    def runs(p):  # the parts of a line inside the square, from side to side
        k = next((i for i, q in enumerate(p) if p[0] == p[-1] and max(map(abs, q)) >= h), 0)
        p = p[k:] + p[1:k + 1]  # an island that goes on past the side is read from outside it
        out, cur = [], [p[0]] if max(map(abs, p[0])) < h else []
        for a, b in zip(p, p[1:]):
            d = [v - u for u, v in zip(a, b)]
            ts = sorted(t for k in (0, 1) if d[k] for s in (h, -h) if 0 < (t := (s - a[k]) / d[k]) < 1 and abs(a[1 - k] + d[1 - k] * t) <= h)
            for t in ts:
                q = [a[k] + d[k] * t for k in (0, 1)]
                if cur: out.append(cur + [q]); cur = []
                else: cur = [q]
            if max(map(abs, b)) < h: cur.append(b)
        return [q for q in out if all(abs(max(map(abs, e)) - h) < .01 for e in (q[0], q[-1]))]
    def along(q):  # how far round the square a point on its side lies, clockwise on the map from the north-west corner
        x, z = q
        return x + h if abs(z + h) < .01 else 3 * h + z if abs(x - h) < .01 else 5 * h - x if abs(z - h) < .01 else 7 * h - z
    left = sorted([r for p in coast for r in runs(p)], key=lambda r: along(r[0]))
    out = []
    while left:
        ring = list(left.pop(0))
        while True:
            at = along(ring[-1])
            far = lambda q: (along(q) - at) % (8 * h)
            n = min(left + [ring], key=lambda r: far(r[0]) if r is not ring or len(ring) > 1 else 9e9)
            ring += [c for c in sorted([(h, -h), (h, h), (-h, h), (-h, -h)], key=far) if 0 < far(c) < far(n[0])]
            if n is ring: break
            left.remove(n); ring += n
        o = [[round(math.copysign(h + 200, v), 1) if abs(abs(v) - h) < .01 else round(v, 1) for v in q] for q in ring]
        out.append(o + [o[0][:]])
    return out


# the sea east of a coast that runs south, and a square with a coast on each side of a strait
assert sea([[(0, 20), (0, -20)]], 10) == [[[0, 210], [0, -210], [210, -210], [210, 210], [0, 210]]], sea([[(0, 20), (0, -20)]], 10)
assert len(sea([[(-5, 20), (-5, -20)], [(5, -20), (5, 20)]], 10)) == 1 and len(sea([[(-5, -20), (-5, 20)], [(5, 20), (5, -20)]], 10)) == 2
assert [0, 5] in sea([[(-9, 20), (-9, -20)], [(0, 5), (5, 0), (5, -20), (-5, -20), (-5, 0), (0, 5)]], 10)[0], "an island at the side"


def osm(path):
    if path: root = ET.parse(path).getroot()
    else:
        root, had, n = ET.Element("osm"), set(), math.ceil(HALF / 1300)
        side = [HALF * (2 * k / n - 1) for k in range(n + 1)]
        for a, b in [(a, b) for a in range(n) for b in range(n)]:  # box by box: a stretch by a city holds more than the API gives at once
            c = [LL(x, z) for x in side[a:a + 2] for z in side[b:b + 2]]
            bb = f"{min(q[1] for q in c):.5f},{min(q[0] for q in c):.5f},{max(q[1] for q in c):.5f},{max(q[0] for q in c):.5f}"
            for e in ET.fromstring(fetch(f"https://api.openstreetmap.org/api/0.6/map?bbox={bb}")):
                if (k := (e.tag, e.get("id"))) not in had: had.add(k); root.append(e)
    def xz(n):
        lat, lon = float(n.get("lat")), float(n.get("lon"))
        x = ((lon - LON0) * KX - OX) / (1 + LEAN[0])
        z = -(lat - LAT0) * KY - OZ - LEAN[1] * x
        return round(x, 1), round(z, 1)
    tags = lambda e: {t.get("k"): t.get("v") for t in e.findall("tag")}
    inside = lambda p, m=0: abs(p[0]) <= HALF + m and abs(p[1]) <= HALF + m
    nodes, points = {}, []
    for n in root.iter("node"):
        nodes[n.get("id")] = xz(n)
        t = tags(n)
        if t and inside(nodes[n.get("id")]): points.append((t, nodes[n.get("id")]))
    ways = {w.get("id"): (tags(w), [nodes[nd.get("ref")] for nd in w.findall("nd") if nd.get("ref") in nodes]) for w in root.iter("way")}

    if TILE == (0, 0):  # a further tile meets the corrected water only in the first tile's square
        water = {"river": ("river", "canal"), "stream": ("stream", "ditch")}
        wet = [(k, i) for i, (t, pts) in ways.items() for k, v in water.items() if t.get("waterway") in v and t.get("tunnel") != "yes" and pts]
        mended = water_fixes.mend(AREA, [(k, ways[i][1]) for k, i in wet])
        for n, (k, pts) in enumerate(mended):
            ways[wet[n][1] if n < len(wet) else f"fix{n}"] = ({"natural": "water"} if k == "water" else {"waterway": k}, pts)

    out = {"b": [], "r": [], "water": [], "river": [], "stream": [], "rail": [], "platform": [], "forest": [], "areas": [], "signals": [], "towers": [], "poi": [], "ctl": [], "stops": [], "refs": []}
    def add_area(key, pts, kind=None):
        if len(pts) >= 4 and pts[0] == pts[-1] and any(map(inside, pts)): out[key].append([kind, pts] if kind else pts)
    def clip_idx(pts):  # ways keep only the runs near the area, plus one point beyond each end; the ground ends at HALF
        runs, cur = [], []
        for i, p in enumerate(pts):
            near = inside(p, 100) or (i > 0 and inside(pts[i - 1], 100)) or (i + 1 < len(pts) and inside(pts[i + 1], 100))
            if near: cur.append(i)
            elif cur: runs.append(cur); cur = []
        if cur: runs.append(cur)
        return [r for r in runs if len(r) > 1]
    clip = lambda pts: [[pts[i] for i in r] for r in clip_idx(pts)]
    rail_over, rail_under = [], []  # the railway's own bridges, and its short tunnels: a road's bridge, drawn from below (the E4 at Värnamo)
    wlines = []  # whole waterways and their levels, for the water areas (Lantmäteriet's ground only)
    if NEAR_SRC == "lm": out["levels"] = {"river": [], "stream": [], "water": []}  # m a.s.l., one per point of out[key]
    KINDS = {"industrial": "industrial", "grave_yard": "grave_yard", "park": "park", "parking": "parking", "residential": "residential"}  # not AREA: that is the place's name
    COBBLE = {"sett": "sett", "cobblestone": "cobble", "unhewn_cobblestone": "cobble"}  # sawn or hewn, and rounded
    PAVED = {"paving_stones": "sett_square", "gravel": "gravel", "fine_gravel": "gravel", "compacted": "gravel"}

    def area_kind(t):
        if t.get("surface") in COBBLE and (t.get("area") == "yes" or t.get("place") == "square") and "building" not in t: return COBBLE[t["surface"]]  # a square or yard
        if t.get("highway") == "pedestrian" and t.get("area") == "yes": return PAVED.get(t.get("surface"), "asphalt")  # a square, not a walk round its edge; asphalt where OSM does not say
        return KINDS.get(t.get("landuse")) or KINDS.get(t.get("amenity")) or KINDS.get(t.get("leisure"))

    for t, pts in ways.values():
        if not pts or not any(inside(p) for p in pts): continue
        if t.get("man_made") in ("tower", "chimney"):  # before buildings: a bell tower is often also tagged building=yes
            c = [sum(p[k] for p in pts[:-1]) / (len(pts) - 1) for k in (0, 1)] if len(pts) > 2 and pts[0] == pts[-1] else pts[0]
            out["towers"].append([t.get("tower:type", t["man_made"]), round(c[0], 1), round(c[1], 1), metres(t.get("height"))])
        elif "building" in t:
            lv = t.get("building:levels", "")
            out["b"].append([t["building"], pts, int(lv) if lv.isdigit() else 0])
        elif area_kind(t) in ("cobble", "sett", "sett_square", "gravel", "asphalt"): add_area("areas", pts, area_kind(t))  # before the roads: a square is often highway=pedestrian too
        elif "highway" in t and t["highway"] not in ("platform", "corridor", "proposed", "construction"):
            s = t.get("surface", "")
            s = COBBLE[s] if s in COBBLE else "paved" if s in ("asphalt", "paved", "concrete", "paving_stones") else "unpaved" if s in ("gravel", "unpaved", "dirt", "ground", "fine_gravel", "compacted", "grass") else ""
            kind = "bridge" if t.get("bridge") not in (None, "no") else "tunnel" if t.get("tunnel") not in (None, "no") else ""  # here: tunnels are underpasses below the railway
            v = re.match(r"\d+", t.get("maxspeed", ""))  # km/h, 0 unknown; huvudled: priority_road=designated (signed; yes_unposted is not)
            rule = [int(v.group()) if v else 0, 1 if t.get("priority_road") == "designated" else 0]
            one = t.get("oneway") in ("yes", "-1") or t["highway"] == "motorway" or t.get("junction") == "roundabout"  # driven only the way it is drawn: the twelfth field
            if t.get("oneway") == "-1": pts = pts[::-1]
            for run in clip(pts): out["r"].append([t["highway"], run, s, kind, t.get("name", "")] + rule + ([0, 0, 0, {}, 1] if one and t["highway"] in road_widths.CARS else []))  # the name: local knowledge rules in the generator (Storgatan)
            if t["highway"] in ("motorway", "trunk", "primary", "secondary") and t.get("ref"):  # the road's number, for the paper map: one a kilometre
                for p in pts:
                    if inside(p, -100) and not any(q[0] == t["ref"].split(";")[0] and math.dist(q[1:], p) < 1000 for q in out["refs"]): out["refs"].append([t["ref"].split(";")[0], *p])
        elif t.get("natural") == "water": add_area("water", pts)
        elif t.get("waterway") in ("river", "stream", "ditch", "canal") and t.get("tunnel") != "yes":
            key = "river" if t["waterway"] in ("river", "canal") else "stream"
            L = water_levels(pts) if NEAR_SRC == "lm" else None
            if L: wlines.append((pts, L))
            for r in clip_idx(pts):
                out[key].append([pts[i] for i in r])
                if L: out["levels"][key].append([L[i] for i in r])
        elif t.get("railway") == "rail" and (t.get("tunnel") != "yes" or math.dist(pts[0], pts[-1]) < 100):
            for run in clip(pts): out["rail"].append(run)
            if t.get("bridge") not in (None, "no"): rail_over.append(pts)
            if t.get("tunnel") == "yes": rail_under.append(pts)
        elif t.get("railway") == "platform": out["platform"].append(pts)
        elif t.get("landuse") == "forest" or t.get("natural") == "wood": add_area("forest", pts)
        elif area_kind(t): add_area("areas", pts, area_kind(t))

    def rings(parts):
        """Stitch way segments end to end into closed rings; drop what cannot close (cut off by the bbox)."""
        parts, done = [list(p) for p in parts if len(p) > 1], []
        while parts:
            ring = parts.pop()
            while ring[0] != ring[-1]:
                for i, q in enumerate(parts):
                    if q[0] == ring[-1]: ring += q[1:]
                    elif q[-1] == ring[-1]: ring += q[-2::-1]
                    elif q[-1] == ring[0]: ring = q[:-1] + ring
                    elif q[0] == ring[0]: ring = q[:0:-1] + ring
                    else: continue
                    parts.pop(i); break
                else: break
            if ring[0] == ring[-1]: done.append(ring)
        return done
    assert rings([[(0, 0), (1, 0)], [(1, 1), (1, 0)], [(1, 1), (0, 0)], [(5, 5), (6, 6)]]) == [[(1, 1), (0, 0), (1, 0), (1, 1)]]
    # multipolygon relations: outer rings only (shortcut: no inner holes; a clearing inside a forest relation gets trees)
    for r in root.iter("relation"):
        t = tags(r)
        if t.get("type") != "multipolygon": continue
        key = "water" if t.get("natural") == "water" else "forest" if t.get("landuse") == "forest" or t.get("natural") == "wood" else "areas" if area_kind(t) else None
        house = t.get("building", "roof") != "roof" and not key  # one round a yard: OSM draws it as a relation (Kalmar slott was missing)
        if not key and not house: continue
        refs = [m.get("ref") for m in r.findall("member") if m.get("type") == "way" and m.get("role") == "outer"]
        outer = [ways[i][1] for i in refs if i in ways]
        if key == "water" and any(i not in ways for i in refs) and any(inside(p) for q in outer for p in q):  # a lake that goes on past the map (Vättern): all of its shore, cut a little outside the square
            full = ET.fromstring(fetch(f"https://api.openstreetmap.org/api/0.6/relation/{r.get('id')}/full"))
            at = {n.get("id"): xz(n) for n in full.iter("node")}
            whole = {w.get("id"): [at[q.get("ref")] for q in w.findall("nd")] for w in full.iter("way")}
            outer = [q for q in rings([whole[i] for i in refs if i in whole])]
            for side in (1, -1):
                outer = [q for p in outer if (q := cut_area(p, -side * (HALF + 200), side))]
                outer = [[(x, z) for z, x in q] for p in outer if (q := cut_area([(z, x) for x, z in p], -side * (HALF + 200), side))]
        if house:
            lv = t.get("building:levels", "")
            out["b"] += [[t["building"], [list(p) for p in ring], int(lv) if lv.isdigit() else 0] for ring in rings(outer) if all(map(inside, ring)) and not any(ring[0] == b[1][0] for b in out["b"])]
            continue
        for ring in rings(outer): add_area(key, ring, area_kind(t) if key == "areas" else None)

    chains = [list(p) for t, p in ways.values() if t.get("natural") == "coastline" and len(p) > 1]
    joined = True
    while joined:  # way to way, head to tail: the sea stays on the right
        joined = False
        for a in chains:
            n = next((b for b in chains if b is not a and a[0] != a[-1] and b[0] == a[-1]), None)
            if n: a += n[1:]; chains = [c for c in chains if c is not n]; joined = True; break
    isle = lambda c: c[0] == c[-1] and all(map(inside, c))
    out["water"] = [q for p in out["water"] for q in trimmed(p, HALF)]
    out["water"] += sea([c for c in chains if not isle(c)], HALF)
    if isles := [[list(q) for q in c] for c in chains if isle(c)]: out["islands"] = isles  # the sea's; a lake's come from the ground's heights (lake_islands.py)
    polygon_area = lambda p: abs(sum(p[i][0] * p[i + 1][1] - p[i + 1][0] * p[i][1] for i in range(len(p) - 1))) / 2
    poi_kind = lambda t: t.get("shop") and "shop" or t.get("amenity") or t.get("tourism") or t.get("railway") == "station" and "station"
    for t, p in points:
        if t.get("railway") == "signal": out["signals"].append(list(p))
        elif t.get("highway") in ("stop", "give_way"): out["ctl"].append([t["highway"], p[0], p[1]])  # a sign the mapper saw; the generator finds its junction
        elif t.get("highway") == "bus_stop" or (t.get("public_transport") == "platform" and t.get("bus") == "yes"):  # where buses stop (traffic.gd)
            out["stops"].append(["stop" if t.get("highway") == "bus_stop" else "platform", t.get("name", ""), p[0], p[1], 1 if t.get("shelter") == "yes" else 0])
        elif t.get("man_made") in ("tower", "chimney"): out["towers"].append([t.get("tower:type", t["man_made"]), p[0], p[1], metres(t.get("height"))])
        kind = poi_kind(t)
        if not kind: continue
        out["poi"].append([kind, t.get("name", ""), p[0], p[1]])  # the name is what a sign on the building says
        for b in out["b"]:  # a shop or service inside an untyped building tells what the building is
            if b[0] == "yes" and in_poly(p, b[1]): b[0] = "retail" if kind == "shop" else kind
    for t, pts in ways.values():  # a named shop or service drawn as its building (ICA in Moheda): a point at the footprint's centre; the building keeps its own type
        if len(pts) > 3 and pts[0] == pts[-1] and t.get("name") and poi_kind(t) and inside(pts[0]):
            out["poi"].append([poi_kind(t), t["name"]] + [round(sum(q[k] for q in pts[:-1]) / (len(pts) - 1), 1) for k in (0, 1)])
    # local knowledge OSM lacks: a point inside a building, and what it is
    LOCAL = [((125, -90), "industrial", 0)] if AREA == "moheda" else []  # Svensk Målningsteknik on Storgatan, a blue sheet-metal hall (photo, May 2026)
    if AREA == "vrigstad":  # told by the owner, who knows the town (2026-12): one-storey terraced houses, 2-3 storey flats, a care home
        LOCAL = [((-429, 3), "yes", 1), ((-495, -16), "yes", 1), ((-433, -25), "yes", 1), ((-460, -5), "yes", 1),
                 ((385, -123), "yes", 3), ((378, -193), "yes", 3), ((324, -121), "yes", 2), ((344, -162), "yes", 3)]
        out["poi"].append(["clinic", "Särskilt boende", -387, -248])
        # its square goes round the car park, whose ground is asphalt, and up to the houses on its south side (photograph, 2026-12)
        out["areas"] = [a for a in out["areas"] if a[0] != "sett_square"] + [["sett_square", [[68.9, -96.7], [74.1, -95.9], [81.0, -93.5], [89.5, -88.2], [93.8, -83.9], [97.0, -79.7], [99.7, -74.0], [102.1, -67.7], [103.4, -62.0], [99.7, -60.4], [80.1, -62.8], [76.5, -33.5], [96.0, -31.1], [99.2, -26.4], [98.6, -25.0], [47.0, -31.6], [49.7, -44.0], [64.9, -56.1], [70.1, -65.2], [69.3, -76.1], [63.3, -96.5], [68.9, -96.7]]], ["sett_square", [[103.4, -62.0], [104.1, -59.4], [102.8, -41.6], [99.2, -26.4], [96.0, -31.1], [99.7, -60.4], [103.4, -62.0]]]]
    broad_bridges(out["r"], [(t.get("name", ""), pts) for t, pts in ways.values() if t.get("man_made") == "bridge" and len(pts) > 3])
    if AREA == "vaxjo": out["areas"].append(["sett", next(pts for t, pts in ways.values() if t.get("name") == "Stortorget" and t.get("place") == "square")])  # OSM has its aisles as setts
    if AREA == "jonkoping":  # Spira's paved square and the ground under its lake terrace (world/landmarks.gd), after photographs (2026-12); the edges are approximate
        square = [[218.5, 103], [227, 98], [235, 95], [243, 93], [262, 93], [294, 93.5], [325, 93.5], [337, 99], [334, 104], [332, 109], [324, 111], [318, 115], [257, 115],
                  [257, 130], [253, 129], [248, 121], [242, 115], [234, 111.5], [226, 110], [217, 109], [218.5, 103]]
        out["areas"] += [["sett", square], ["sett", [[256, 141], [224, 147.5], [219.5, 150.5], [217, 154.5], [212, 156.5], [214, 163], [218.5, 169.5], [223, 175.5], [230, 185], [236.5, 191.5],
                                                     [241, 187], [252, 182.5], [257, 176], [256, 141]]]]
        for r in out["r"]:  # the ways over it have no surface in OSM: they were strips of gravel through the paving
            if r[0] == "footway" and not r[2] and any(in_poly(q, square) for q in r[1]): r[2] = "sett"
        # Hovrättstorget: the fountain is OSM's; the clipped limes, the masts and the flagpoles stand about where one photograph has them
        out["gardens"] = [garden("Rådhusparken", points, ways), {"shape": next(pts for t, pts in ways.values() if t.get("name") == "Hovrättstorget" and t.get("place") == "square"),
                          "trees": [], "hedges": [], "beds": [], "fountains": [[539.8, -295.5, 2.7]], "limes": [[[565.8, -271], [574.8, -311]], [[530, -335.5], [575, -325]]],
                          "masts": [[530, -308], [545.5, -300.5], [546.6, -299.2]], "flags": [[534, -314], [537.5, -313.2]]}]
        x, z, _ = out["gardens"][0]["fountains"][0]  # gravel all the way round it, out to where OSM's lawns begin
        out["areas"].append(["gravel", [[round(x + 14.5 * math.cos(k * math.pi / 12), 1), round(z + 14.5 * math.sin(k * math.pi / 12), 1)] for k in range(25)]])
    # bus lines through the place (traffic.gd): [number, where one end leads, its [x, z], where the other leads, its [x, z], the stops between in order
    # (none: through the place's first stop), [1 if each end is where it leaves the map, 0 if it ends in the place], the stops the other way, in its order]
    out["bus_lines"], out["bus_lines_source"] = bus_lines(root, ways, nodes, inside), "osm"
    nets = [tags(e).get("network", "") for e in list(root.iter("node")) + list(root.iter("relation")) if tags(e).get("highway") == "bus_stop" or tags(e).get("route") == "bus"]
    out["bus_network"] = max(set(nets) - {""}, key=nets.count, default="")  # whose buses (traffic.gd picks the livery): the most tagged
    if AREA == "moheda":  # OSM has no route relations here: by hand from the timetable  # Länstrafiken Kronoberg (web search, 2026-12): 142 Lidnäs-Torpsbruk-Moheda-Växjö, 113 Torpsbruk-Moheda-Skarnen-Alvesta;
        # ends where Torpsbruksvägen (G 739), Växjövägen (G 738) and road 126 south leave the data (OSM refs)
        out["bus_lines"] = [["142", "Torpsbruk", [54.2, -1425.1], "Växjö", [1061.0, 1420.3], [], [1, 1]], ["113", "Torpsbruk", [54.2, -1425.1], "Alvesta", [-618.6, 1579.6], [], [1, 1]]]
        out["bus_lines_source"] = "local"
    if AREA == "jokkmokk":  # Länstrafiken Norrbotten (web search, 2026-12-19): 44 Luleå-Jokkmokk, 45 Gällivare-Jokkmokk-Arvidsjaur, 47 Jokkmokk-Kvikkjokk;
        # all call at Jokkmokks busstation (OSM's stops). Ends: road 97 east-south-east (Luleå), E45 north-west (Gällivare; road 805 to Kvikkjokk leaves it
        # just north of the town) and E45 south-west (Arvidsjaur), by the OSM refs where they leave the data
        bs = [-372.4, -217.2]
        out["bus_lines"] = [["44", "Luleå", [1187.3, 380.9], "Jokkmokk", bs, [bs], [1, 0], [bs]], ["45", "Gällivare", [-1147.2, -1293.1], "Arvidsjaur", [-1188.0, 885.6], [bs], [1, 1], [bs]],
                            ["47", "Kvikkjokk", [-1147.2, -1293.1], "Jokkmokk", bs, [bs], [1, 0], [bs]]]
        out["bus_lines_source"], out["bus_network"] = "local", "Länstrafiken Norrbotten"
    if AREA == "bracke":  # Länstrafiken Jämtland (web search, 2026-12-19): 127 Bräcke-Gällö-Östersund (the main line), 223 Löningsberg-Bensjö-Bräcke Gymnasieskola,
        # 224 Kälarne-Gimdalen-Sösjö-Bräcke. OSM has no stops here: Bräcke station's on Västra Kungsvägen beside the station, the school's on the road nearest it
        # (both placed by hand, not seen). Ends: E14 north-west (Gällö), road 323 north-east (Kälarne, Sösjö; assumed, Gamla Sösjövägen also leads there), the road
        # south at bearing 159 (Bensjö lies at 159, 5.4 km). Not added: 221 Ocksjön-Våle and 222 Västanbäck/Sörbygden (no road out of the data their way known)
        st, sk = [-159.7, 161.0], [-766.0, -398.4]
        out["stops"] += [["stop", "Bräcke station", st[0], st[1], 0], ["stop", "Bräcke Gymnasieskola", sk[0], sk[1], 0]]
        out["bus_lines"] = [["127", "Östersund", [-575.3, -1288.4], "Bräcke", st, [st], [1, 0], [st]], ["223", "Löningsberg", [484.6, 1287.9], "Bräcke", sk, [st, sk], [1, 0], [sk, st]],
                            ["224", "Kälarne", [1089.4, -1236.8], "Bräcke", st, [st], [1, 0], [st]]]
        out["bus_lines_source"], out["bus_network"] = "local", "Länstrafiken Jämtland"
    if not out["bus_lines"]: out["bus_lines_source"] = ""
    print(f"bus lines ({out['bus_lines_source'] or 'none'}, {out['bus_network'] or 'no network'}): " + ", ".join(f"{l[0]} {l[1]}-{l[3]}" for l in out["bus_lines"]), file=sys.stderr)
    if not out["bus_lines"]:  # traffic.gd then guesses two lines through the first stop: say so loudly, the timetable knows better
        print(f"WARNING: {AREA}: no bus lines in OSM ({len(out['stops'])} stops). Look up the lines in the operator's timetable and add them by hand (bus_lines, like Moheda's), or the buses' routes are guessed", file=sys.stderr)
    for q, kind, lv in LOCAL:
        for b in out["b"]:
            if in_poly(q, b[1]):
                b[0] = kind
                if lv: b[2] = lv
    for ia in out["areas"]:  # a big untyped building on industrial land is industry (the generator gives it the blue sheet-metal hall)
        if ia[0] != "industrial": continue
        for b in out["b"]:
            if b[0] == "yes" and len(b[1]) > 3 and polygon_area(b[1]) >= 250 and in_poly([sum(q[0] for q in b[1]) / len(b[1]), sum(q[1] for q in b[1]) / len(b[1])], ia[1]): b[0] = "industrial"
    if NEAR_SRC == "lm": out["levels"]["water"] = [lake_levels(p, wlines) for p in out["water"]]
    out["r"] = bridge_untagged(bridge_untagged(out["r"], out["river"]), rail_over, 9.0, "tunnel")
    out["r"] = bridge_untagged(out["r"], rail_under, 14.0)
    return out


def cross(a, b, c, d):  # where segments ab and cd cross, as a fraction along ab, or None
    r, s = (b[0] - a[0], b[1] - a[1]), (d[0] - c[0], d[1] - c[1])
    den = r[0] * s[1] - r[1] * s[0]
    if abs(den) < 1e-9: return None
    t = ((c[0] - a[0]) * s[1] - (c[1] - a[1]) * s[0]) / den
    u = ((c[0] - a[0]) * r[1] - (c[1] - a[1]) * r[0]) / den
    return t if 0 < t < 1 and 0 < u < 1 else None


def bridge_untagged(roads, rivers, half=8.0, kind="bridge"):
    """A road crossing a river without a bridge tag is a mapping gap: cut a bridge run of +-half metres out of it.
    And where the railway's own bridge goes over a road (kind "tunnel"), the road dips under: as a level crossing it had a step of 2.5 m (Nybro).
    shortcut: each crossing is cut by itself, so two tracks on a bridge of their own each give runs that overlap. When such a place is built: one run for hits nearer than 2 half"""
    out = []
    for e in roads:
        if e[3]: out.append(e); continue
        cur = [e[1][0]]
        for i in range(len(e[1]) - 1):
            a, b = e[1][i], e[1][i + 1]
            l = math.dist(a, b)
            hits = sorted(t for w in rivers for j in range(len(w) - 1) if (t := cross(a, b, w[j], w[j + 1])) is not None)
            for t in hits:
                k0, k1 = max(t - half / l, 0), min(t + half / l, 1)
                p0 = [round(a[0] + (b[0] - a[0]) * k0, 1), round(a[1] + (b[1] - a[1]) * k0, 1)]
                p1 = [round(a[0] + (b[0] - a[0]) * k1, 1), round(a[1] + (b[1] - a[1]) * k1, 1)]
                cur.append(p0)
                if any(q != cur[0] for q in cur): out.append([e[0], cur, e[2], ""] + e[4:])
                out.append([e[0], [p0, p1], e[2], kind] + e[4:])
                cur = [p1]
            cur.append(b)
        if any(q != cur[0] for q in cur): out.append([e[0], cur, e[2], ""] + e[4:])
    return out


assert [r[3] for r in bridge_untagged([["residential", [[0, -20], [0, 20]], "", "", ""]], [[[-10, 0], [10, 0]]])] == ["", "bridge", ""]
assert [r[3] for r in bridge_untagged([["residential", [[0, 0], [0, 20]], "", "", ""]], [[[-10, 1], [10, 1]]])] == ["bridge", ""], "a stump of no length made the road beside it lie at no height at all (Värnamo)"


BASE = json.load(open(f"data/{'moheda' if AREA in ROAD or AREA in PARTS else AREA}.json"))["height"]["base_masl"] if TILE != (0, 0) or AREA in ROAD or AREA in PARTS else None  # a further tile shares the first one's zero
LM_CREDIT = "; building types, and buildings OSM lacks: Byggnader © Lantmäteriet, CC-BY-4.0"
OSM_ONLY = "--osm-only" in sys.argv  # map data afresh, the ground and land cover kept from data/<area>.json (no Lantmäteriet or NMD calls)
TRANSIT = "--transit" in sys.argv  # only the bus stops and lines afresh, written into data/<area>.json as it is (the rest of the world unchanged)
if "--overview" in sys.argv:  # what the paper map (map.gd) shows of the country round the roads between Kalmar, Växjö, Moheda, Värnamo, Vrigstad and Jönköping, where no square is built: roughly, in Moheda's metres
    import base64, numpy as np, lantmateriet as lm
    X0, Z0, STEP_, W, H = -21000, -53000, 50, 1500, 1700
    FOLDER = sys.argv[-1]
    # The road is put together of stretches (road_seams.py PARTS): by it the map shows exactly those, cut where they are; further out the country between them is pressed together evenly, so that lakes and roads there stay whole.
    # Not past Växjö: the stretches there are moved so differently (up to 22 km) that the country would fold over itself. There it lies as it is, cut from side to side
    home = {t: ((AREAS[t][1] - LON0) * KX, -(AREAS[t][0] - LAT0) * KY) for t in ("moheda", "vrigstad", "jonkoping", "vaxjo", "kalmar", "varnamo")}  # each town's real place in Moheda's metres
    def chain(names, a, b):  # the stretches of a road one after the other from a to b: how far each is moved, where one goes over into the next, and the same evened out
        by = np.array([(p[1][0] - home[p[2]][0], p[1][1] - home[p[2]][1]) for p in (PARTS[n] for n in names)], float)
        line = np.array([PARTS[n][0] for n in names[1:]], float)
        return by, line, np.r_[a, line, b][::-1], np.vstack([by[0], (by[1:] + by[:-1]) / 2, by[-1]])[::-1]
    by, line, knots, mean = chain([n for n in PARTS if n[:4] in ("sout", "part", "nort")], SQUARES["vaxjo"][1], SQUARES["jonkoping"][1])  # by z
    by_e, line_e, _, _ = chain(EAST, -SQUARES["vaxjo"][0], -SQUARES["kalmar"][0])  # and past Växjö by -x
    BEYOND = SQUARES["vaxjo"][0] + 1300
    def off(x, z): return functools.reduce(np.minimum, (np.maximum(abs(x - X), abs(z - Z)) - ROAD_HALF for X, Z, _ in SQUARES.values()))  # how far outside the squares
    # Nor west of Moheda, where the road turns twice: Alvesta south of the cut in road 126, and all past the one in road 27, each as it is
    # And north of Värnamo the E4's stretches, as far as they go, west of half way to road 30
    north = [PARTS[f"stig{i}"][0] for i in range(1, 4)] + [-35090]
    e4 = lambda x, z: (x < -8700) & (z < north[0]) & (z >= north[-1])
    # And from there to Växjö the country the squares of road_seams.py PRESSED are made of
    (x0, *by0), (x1, *by1), _ = PRESSED["av01"]
    press = lambda x, z: (x >= x0) & (x < x1) & (z > 5200)
    WESTWARD = [(lambda x: [np.interp(x, (x0, x1), q) for q in zip(by0, by1)], press)] + [(lambda x, by=np.subtract(PARTS[n][1], home[PARTS[n][2]]): by, there) for n, there in (*((f"stig{i + 1}", lambda x, z, a=a, b=b: e4(x, z) & (z < a) & (z >= b)) for i, (a, b) in enumerate(zip(north, north[1:]))),
        ("west0", lambda x, z: (x < -PARTS["west1"][0]) & (z > -19000) & ~e4(x, z)),
        ("alve0", lambda x, z: (x >= -PARTS["west1"][0]) & (x < 3800) & (z > PARTS["alve1"][0]) & ~press(x, z)))]  # [how far it is moved, at the game's x; where]
    def pressed(x, z):  # from a point on the map to where it really lies
        w, e = np.clip((off(x, z) - 110) / 2100, 0, 1), np.clip((x - BEYOND) / 3000, 0, 1)  # over before the first join
        w = w * w * (3 - 2 * w) * (1 - e * e * (3 - 2 * e))
        own = np.where((x > BEYOND)[..., None], by_e[(-x[..., None] < line_e).sum(-1)], by[(z[..., None] < line).sum(-1)])
        return [v - own[..., k] * (1 - w) - np.interp(z, knots, mean[:, k]) * w for k, v in enumerate((x, z))]
    def back(x, z):
        out = pressed(x, z)
        for far, there in WESTWARD: out = [np.where(there(x, z), v - far(x)[k], o) for k, (v, o) in enumerate(zip((x, z), out))]
        return out
    def onto(p, k):  # and the other way: a way, in the parts of it that are left; k: which way the country is cut there, 1 by z and 0, past Växjö, by x; or a part of WESTWARD
        n = [max(1, math.ceil(math.dist(a, b) / 40)) for a, b in zip(p, p[1:])]
        q = np.array([[u + (v - u) * k / m for u, v in zip(a, b)] for a, b, m in zip(p, p[1:], n) for k in range(m)] + [p[-1]])
        if not isinstance(k, int):
            at = q
            for _ in range(5): at = q + np.broadcast_to(np.transpose(k[0](at[:, 0])), q.shape)
            return pieces(at.T, k[1](*at.T))
        lo, hi, at = np.full(len(q), -60000.0), np.full(len(q), 60000.0), q.T.copy()
        for _ in range(40):
            at[k] = (lo + hi) / 2
            for _ in range(3): at[1 - k] += q[:, 1 - k] - pressed(*at)[1 - k]
            up = pressed(*at)[k] > q[:, k]
            lo, hi = np.where(up, lo, at[k]), np.where(up, at[k], hi)
        x, z = at
        return pieces(at, (np.hypot(*(np.array(pressed(x, z)) - q.T)) < 60) & ((x > BEYOND - 60) if k == 0 else (x < BEYOND + 60)) & ~np.any([there(x, z) for _, there in WESTWARD], 0))
    def pieces(at, there):
        x, z = at
        out, cur = [], []
        for ok, c in zip(there, np.c_[x, z].tolist()):
            if ok and cur and math.dist(cur[-1], c) > (200 if off(*c) < 210 else 1500): out.append(cur); cur = []
            if ok: cur.append(c)
        return [c for c in out + [cur] if len(c) > 1]
    xs, zs = np.meshgrid(X0 + STEP_ * np.arange(W), Z0 + STEP_ * np.arange(H))
    N, E = lm.sweref(*place_ll({"lat": LAT0, "lon": LON0})(*back(xs, zs)))
    e0, n1 = math.floor(E.min() / 50) * 50 - 50, math.ceil(N.max() / 50) * 50 + 50
    cls = nmd_classes("LC.LandCoverRaster.Bas.2023.v2.x", NMD, e0, n1, int(E.max() - e0) // 50 + 2, int(n1 - N.min()) // 50 + 2, 50)
    cls = cls[np.floor((n1 - N) / 50).astype(int), np.floor((E - e0) / 50).astype(int)]
    cls = np.where(cls > 255, 0, cls).astype(np.uint8)  # heath and bare ground are paper white on a town's map
    ways = {}
    near = off(xs, zs) < 5200  # nearer the road only
    rx, rz = (v[near] for v in back(xs, zs))
    for i, j in sorted(set(zip(np.floor((LON0 + rx / KX) * 20).astype(int).tolist(), np.floor((LAT0 - rz / KY) * 20).astype(int).tolist()))):
        root = [e for q in osm_box(FOLDER, i, j) for e in q]
        at = {n.get("id"): ((float(n.get("lon")) - LON0) * KX, -(float(n.get("lat")) - LAT0) * KY) for n in root if n.tag == "node"}
        for w in root:
            if w.tag != "way": continue
            t = {q.get("k"): q.get("v") for q in w.findall("tag")}
            kind = t.get("highway") if t.get("highway") in ("motorway", "trunk", "primary", "secondary", "tertiary", "unclassified") else "rail" if t.get("railway") == "rail" and not t.get("service") else None
            if kind: ways[w.get("id")] = [kind, t.get("ref", "").split(";")[0], [at[q.get("ref")] for q in w.findall("nd")]]
    import contextlib, rail_links
    from road_join import rounded
    laid = [(k, ref, q) for k, ref, p in ways.values() for axis in (0, 1, *WESTWARD) for q in onto(p, axis)]
    import road_loop  # north of Vaggeryd the real E4 goes, and the one made up comes
    gone = lambda x, z: z < road_loop.FROM and x < -8700 or max(abs(x - SQUARES["vj06"][0]), abs(z - SQUARES["vj06"][1])) < ROAD_HALF
    laid = [(k, ref, q) for k, ref, p in laid for q in ([list(g) for out, g in itertools.groupby(rail_links.evenly(p, 20.0).tolist(), lambda c: gone(*c)) if not out] if k == "motorway" and len(p) > 1 else [p])]
    for n in ("ve10", "ve11", "ve12", "vj06"):
        (x, z, _), R = SQUARES[n], json.load(open(f"data/{n}.json"))["r"]
        laid += [("motorway", "E 4", q) for r in R if r[0] == "motorway" for q in [[(a + x, b + z) for a, b in rail_links.evenly(r[1], 20.0).tolist() if b + z < road_loop.FROM + 50]] if len(q) > 1]
    for part, p in RAIL.items():
        if part in EAST: continue  # rail_links.py takes it from the squares
        # the railway where it was drawn by hand: from its end at the line to where the real one goes on
        z = PARTS[part][0]
        x = min((q[i] for k, _, q in laid if k == "rail" for i in (0, -1)), key=lambda e: abs(e[1] - z) + abs(e[0] - p[0][0]))
        laid = [(k, ref, q) for k, ref, r in laid for q in ([[e for e in r if not p[-1][1] < e[1] < z - 10]] if k == "rail" else [r])]
        laid.append(("rail", "", rounded([x] + p).tolist()))
    laid = [w for w in laid if len(w[2]) > 1]
    M = {"cover": {"x0": X0, "z0": Z0, "step": STEP_, "n": W, "z": base64.b64encode(zlib.compress(cls.tobytes(), 9)).decode()},
        "ways": [[k, ref, [[round(x), round(z)] for x, z in rail_links.thin(q)]] for k, ref, q in laid],
        "attribution": "Map data © OpenStreetMap contributors, ODbL. Land cover: Nationella marktäckedata © Naturvårdsverket, CC0"}
    with contextlib.redirect_stdout(sys.stderr): rail_links.on_paper(M, {k: json.load(open(f"data/{k}.json")) for k in SQUARES})
    json.dump(M, sys.stdout, separators=(",", ":"), ensure_ascii=False)
    sys.exit()
if "--buildings" in sys.argv:  # only what each building is (Lantmäteriet's Byggnader, lm_buildings.py), written into data/<area>.json as it is
    import lm_buildings
    old = json.load(open(f"data/{AREA}.json"))
    sys.stderr.write(f"{AREA}: {lm_buildings.tag(old, LL, HALF)}\n")
    if LM_CREDIT not in old["attribution"]: old["attribution"] += LM_CREDIT
    json.dump(old, sys.stdout, separators=(",", ":"))
    sys.exit()
if "--water" in sys.argv:  # only the corrected waterways (water_fixes.py) and their levels, written into data/<area>.json as it is (once: a second run finds no nodes)
    old = json.load(open(f"data/{AREA}.json"))
    had = {(k, tuple(map(tuple, p))): L for k in ("river", "stream") for p, L in zip(old[k], old["levels"][k])}
    lines = water_fixes.mend(AREA, [(k, p) for k in ("river", "stream") for p in old[k]])
    for k in ("river", "stream"):
        old[k] = [p for kk, p in lines if kk == k]
        old["levels"][k] = [had.get((k, tuple(p))) or water_levels(p) for p in old[k]]
    for p in [p for k, p in lines if k == "water"]:
        old["water"].append(p)
        old["levels"]["water"].append(lake_levels(p, [(q, L) for k in ("river", "stream") for q, L in zip(old[k], old["levels"][k])]))
    json.dump(old, sys.stdout, separators=(",", ":"))
    sys.exit()
sys.argv = [a for a in sys.argv if a not in ("--osm-only", "--transit")]
out = osm(sys.argv[-1] if len(sys.argv) > (2 if sys.argv[1:2] and sys.argv[1] in AREAS else 1) else None)
if TRANSIT:
    old = json.load(open(f"data/{AREA}.json"))
    for k in ("stops", "bus_lines", "bus_lines_source", "bus_network"): old[k] = out[k]
    json.dump(old, sys.stdout, separators=(",", ":"))
    sys.exit()
out["area"] = PLACE
if OSM_ONLY:
    old = json.load(open(f"data/{AREA}.json" if TILE == (0, 0) else f"data/{AREA}_{TILE[0]}_{TILE[1]}.json"))
    for k in ("height", "cover", "far"):
        if k in old: out[k] = old[k]
else:
    out["height"] = heights()
    out["cover"] = nmd_cover(HALF)
    if FAR: out["far"] = [heights(f[0], f[1], out["height"]["base_masl"], f[2]) for f in FAR]
out["attribution"] = "Map data © OpenStreetMap contributors, ODbL. Terrain: " + ("Markhöjdmodell grid 1+ © Lantmäteriet, CC-BY-4.0" if NEAR_SRC == "lm" else "Tilezen/Mapzen Terrarium (SRTM, EU-DEM © Copernicus, and others)") + ("; far terrain: Markhöjdmodell grid 1+ © Lantmäteriet (CC-BY-4.0) and Tilezen/Mapzen Terrarium" if FAR else "") + "; land cover: NMD, Naturvårdsverket (CC0)"
if NEAR_SRC == "lm" and TILE == (0, 0):
    import lm_buildings
    try:
        sys.stderr.write(f"{AREA}: {lm_buildings.tag(out, LL, HALF)}\n")
        out["attribution"] += LM_CREDIT
    except Exception as e: sys.stderr.write(f"WARNING: no building types from Lantmäteriet ({e}); run --buildings later\n")
known = [(sum(q[0] for q in b[1][:-1]) / (len(b[1]) - 1), sum(q[1] for q in b[1][:-1]) / (len(b[1]) - 1), b[2]) for b in out["b"] if b[2] and b[3:] in (["flats"], ["business"], ["public"])]
if len(known) > 100:  # a city: the others there as high as the three nearest whose storeys OSM knows. shortcut: a guess, until Lantmäteriet's Ythöjdmodell is ordered and gives each its real height
    for b in out["b"]:
        if b[2] or b[3:] not in (["flats"], ["business"], ["public"]) or len(b[1]) < 4: continue
        x, z = (sum(q[k] for q in b[1][:-1]) / (len(b[1]) - 1) for k in (0, 1))
        if abs(sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(b[1], b[1][1:]))) / 2 > 150: b[2] = sorted(n for _, n in sorted((math.dist((x, z), k[:2]), k[2]) for k in known)[:3])[1]
if AREA in PARTS:  # a stretch reaches far past the squares made of it: ask only for the roads near one
    ox, oz = (PARTS[AREA][1][k] + PARTS[AREA][3][k] for k in (0, 1))
    near = {**out, "r": [r for r in out["r"] if any(max(abs(x + ox - X), abs(z + oz - Z)) < ROAD_HALF + 1100 for x, z in r[1] for X, Z in ROAD.values())]}
    road_widths.add(near)
    out["limits"], out["attribution"] = near["limits"], near["attribution"]
else: road_widths.add(out)  # NVDB: Swedish places; a road it does not know keeps its class width
json.dump(out, sys.stdout, separators=(",", ":"))
