"""Build game/data/moheda.json: OpenStreetMap features + a terrain height grid, in local metres (x east, z south).

Usage (from game/): python3 tools/build_world.py [moheda|salka] [cached.osm] > data/<area>.json
(--transit: only the bus stops and lines, into the existing data: python3 tools/build_world.py vrigstad --transit > /tmp/v.json && mv /tmp/v.json data/vrigstad.json)
A further tile of a place, next to its first (Sälka along Kungsleden): python3 tools/build_world.py salka --tile=0,-1 > data/salka_0_-1.json
A tile is the same 2 x HALF square in the place's own projection, moved by whole tiles (x east, z south), in its own local metres; it shares the
first tile's height zero (base_masl, read from data/<area>.json) and has no far rings, so the grids meet point for point at the seams.
A temporary Swedish city sample, never a new menu entry:
    python3 tools/build_world.py --urban-sample=56.8777,14.8091,250 --urban-plan
    python3 tools/build_world.py --urban-sample=56.8777,14.8091,250 [cached.osm] > /tmp/urban_sample.json
    python3 tools/build_world.py --urban-sample=56.8777,14.8091,250 --urban-preview cached.osm > /tmp/urban_preview.json
Preview is cached OSM only, deliberately flat placeholder terrain, no enrichment/network.
Without a cached file it downloads the OSM API `map` call for the area.
Heights: Moheda reads Lantmäteriet's 1 m ground model (tools/lantmateriet.py, needs numpy and a Geotorget login that has ordered
Markhöjdmodell grid 1+), the median over each grid cell. The far rings and Sälka's calibration use Mapzen/Tilezen Terrarium tiles on AWS
(zoom 14, ~5 m pixels over a ~30 m surface model).
"""
import sys, re, json, math, struct, zlib, urllib.request, xml.etree.ElementTree as ET
import hashlib
from pathlib import Path
import water_fixes
from urban_surfaces import mapped_pedestrian_yard

AREAS = {  # name: (lat, lon of the centre, metres of data each way, height grid spacing, far rings: [(half width, spacing, source)] or None, source of the near grid)
    "moheda": (57.00436, 14.57281, 1300, 5, None, "lm"),  # as in experiments 02-04
    # a new town of this kind is one line: the OSM place node's lat, lon (api.openstreetmap.org map call) and the same numbers
    "vrigstad": (57.35462, 14.47413, 1300, 5, None, "lm"),  # Småland village, like Moheda; the first place built with no hand edits (D-008)
    "jokkmokk": (66.60585, 19.83793, 1300, 5, None, "lm"),  # Norrbotten, just inside the Arctic Circle
    "bracke": (62.7515, 15.4200, 1300, 5, None, "lm"),  # Jämtland: hills, a lake, a railway junction and the E14; the first place built only to test the generator on data it was not tuned on
    # STF Sälka fjällstuga on Kungsleden, 790 m. The tile is 2.4 km at 6 m from Lantmäteriet's 1 m ground model (laser, 2020); so is the first ring
    # (every 30 m, each point the same 6 m median as a tile's, so a further tile meets it exactly); each ring takes the grid step of the one inside it
    # times 5 / 3.3 / 2 and carries the mountains on; every ring's half width is a whole number of the next one's steps and of the tile grid's half steps
    "salka": (67.9462, 18.2820, 1200, 6, [(3600, 30, "lm"), (9000, 100, "terrarium"), (18000, 200, "terrarium")], "lm"),
}
# Temporary city sample (D-011 still holds): no new place or shipping data.
# Existing Swedish sources/projection, extent deliberately capped for the experiment.
urban_args = [a for a in sys.argv[1:] if a.startswith("--urban-sample=")]
urban_plan = "--urban-plan" in sys.argv
urban_preview = "--urban-preview" in sys.argv
if urban_args:
    try:
        if len(urban_args) != 1: raise ValueError()
        lat, lon, half = map(float, urban_args[0].split("=", 1)[1].split(","))
        if not (55 <= lat <= 70 and 10 <= lon <= 25 and 100 <= half <= 325 and half % 5 == 0):
            raise ValueError()
        rest = [a for a in sys.argv[1:] if a not in (urban_args[0], "--urban-plan", "--urban-preview")]
        if len(rest) > 1 or any(a.startswith("-") or a in AREAS for a in rest): raise ValueError()
        if urban_plan and (rest or urban_preview): raise ValueError()
        if urban_preview and (len(rest) != 1 or not Path(rest[0]).is_file()): raise ValueError()
    except ValueError:
        sys.exit("Use --urban-sample=lat,lon,half (Swedish data, half 100..325 m in 5 m steps) [cached.osm OR --urban-plan OR --urban-preview cached.osm]; no other build modes.")
    AREAS["urban_sample"] = (lat, lon, int(half), 5, None, "preview_flat" if urban_preview else "lm")
    sys.argv = [sys.argv[0], "urban_sample"] + rest
elif urban_plan or urban_preview:
    sys.exit("--urban-plan/--urban-preview require --urban-sample=lat,lon,half")
AREA = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] in AREAS else "moheda"
LAT0, LON0, HALF, STEP, FAR, NEAR_SRC = AREAS[AREA]
KX, KY = 111320 * math.cos(math.radians(LAT0)), 110540
TILE = next((tuple(int(v) for v in a[7:].split(",")) for a in sys.argv if a.startswith("--tile=")), (0, 0))
sys.argv = [a for a in sys.argv if not a.startswith("--tile=")]
OX, OZ = TILE[0] * 2 * HALF, TILE[1] * 2 * HALF  # the tile's centre in the first tile's metres
if TILE != (0, 0): FAR = None
MARGIN = {"salka": 30}.get(AREA, 0)  # height data past the tile's edge: slopes, banks and the ground's colour at the seam see the neighbour's ground
LL = lambda x, z: (LAT0 - (z + OZ) / KY, LON0 + (x + OX) / KX)  # local metres of this tile -> lat, lon (numpy or float)
Z = 14
if urban_plan:
    (south, west), (north, east) = LL(-HALF, HALF), LL(HALF, -HALF)
    print(json.dumps({"name": AREA, "centre": [LAT0, LON0], "side_m": 2 * HALF,
                      "height_step_m": STEP, "osm_bbox_wsen": [west, south, east, north],
                      "osm_download_url": "https://api.openstreetmap.org/api/0.6/map?bbox=" + ",".join(f"{v:.7f}" for v in (west,south,east,north))}))
    sys.exit()


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "open-walking-sim-build/0.1"})
    with urllib.request.urlopen(req, timeout=120) as r: return r.read()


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
    X = (xs[None, :, None, None] + sub[None, None, None, :]) + 0 * sub[None, None, :, None]
    Zl = (xs[:, None, None, None] + sub[None, None, :, None]) + 0 * sub[None, None, None, :]
    X, Zl = np.broadcast_arrays(X, Zl)
    v = np.nanmedian(lm.sample(*lm.sweref(*LL(X, Zl))), axis=(2, 3))  # median: the model has odd pixels tens of metres too low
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


def nmd_cover(half, step=10):
    """Naturvårdsverket's national land cover (NMD 2023 v2.1, else 2018; 10 m, CC0) at the local grid points: the class codes, read back from the
    colours of a WMS picture (the server offers no WCS for it; its colours are off the palette by a unit or two, so the nearest wins)."""
    import numpy as np, lantmateriet as lm
    xs = np.arange(2 * half // step + 1) * step - half
    X, Zl = np.meshgrid(xs, xs)
    N, E = lm.sweref(*LL(X, Zl))
    e0, n1 = math.floor(E.min() / 10) * 10 - 20, math.ceil(N.max() / 10) * 10 + 20
    w, h = (math.ceil(E.max() / 10) * 10 + 20 - e0) // 10, (n1 - math.floor(N.min() / 10) * 10 + 20) // 10
    def classes(layer, pal):
        url = (f"https://geodata.naturvardsverket.se/geoserver/ows?service=WMS&version=1.1.1&request=GetMap&layers=lc-nmd:{layer}"
               f"&styles=&srs=EPSG:3006&bbox={e0},{n1 - h * 10},{e0 + w * 10},{n1}&width={w}&height={h}&format=image/png")
        _, _, rows = png_rgb(fetch(url))
        img = np.array([list(r) for r in rows], dtype=float).reshape(h, w, 3)
        codes, cols = np.array(list(pal)), np.array(list(pal.values()), dtype=float)
        dist = ((img[:, :, None, :] - cols[None, None]) ** 2).sum(-1)
        return np.where(dist.min(-1) <= 27, codes[dist.argmin(-1)], 0)  # 0: no data, or a colour that is no class (within 3 per channel)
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
    g = np.nanmedian(lm.sample(*lm.sweref(*LL(X, Zl))), axis=(1, 2))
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


def osm(path):
    # Only the temporary urban pipeline adds strict source/provenance checks.
    urban = AREA == "urban_sample"
    meta = None
    if urban:
        from urban_topology import Report, ring_error, outer_ring
        report = Report()
        if path:
            if Path(path).stat().st_size > 32*1024*1024: sys.exit("Urban OSM input exceeds 32 MiB; use a bounded extract.")
            raw = Path(path).read_bytes()
        else:
            (la0, lo0), (la1, lo1) = LL(-HALF, HALF), LL(HALF, -HALF)
            bb = f"{lo0:.7f},{la0:.7f},{lo1:.7f},{la1:.7f}"
            raw = fetch(f"https://api.openstreetmap.org/api/0.6/map?bbox={bb}")
        if len(raw) > 32*1024*1024: sys.exit("Urban OSM input exceeds 32 MiB; use a bounded extract.")
        # Reject DTDs/entities in untrusted cached exports (normal OSM is plain XML).
        if b"\x00" in raw or b"<!DOCTYPE" in raw.upper() or b"<!ENTITY" in raw.upper(): sys.exit("Expected a plain OSM XML extract without DTD/entities.")
        try: raw.decode("utf-8-sig")
        except UnicodeDecodeError: sys.exit("Expected UTF-8 OSM XML.")
        try: root = ET.fromstring(raw)
        except ET.ParseError as exc: sys.exit(f"Invalid OSM XML: {exc}")
        if root.tag != "osm": sys.exit("Expected an OSM XML extract, not an HTML page or other format.")
        (south, west), (north, east) = LL(-HALF, HALF), LL(HALF, -HALF)
        bounds = root.find("bounds")
        declared = None
        if bounds is not None:
            try: declared = [float(bounds.get(k)) for k in ("minlon","minlat","maxlon","maxlat")]
            except (TypeError,ValueError): sys.exit("Invalid declared OSM bounds.")
            if not all(math.isfinite(v) for v in declared) or declared[0]>=declared[2] or declared[1]>=declared[3]: sys.exit("Invalid declared OSM bounds.")
            # Old API requests rounded to 5 decimals, so allow about a metre.
            if declared[0] > west+.000015 or declared[1] > south+.000015 or declared[2] < east-.000015 or declared[3] < north-.000015:
                sys.exit("Declared OSM bounds do not cover the selected urban extent. Export the requested rectangle.")
        meta = {"mode": "osm_preview_flat" if urban_preview else "enriched", "source": "cached_osm" if path else "osm_api",
                "osm_sha256": hashlib.sha256(raw).hexdigest(), "requested_bbox_wsen": [west,south,east,north],
                "declared_bbox_wsen": declared, "coverage": "declared_bounds_cover_extent" if declared else "unverified_no_bounds"}
        if declared is None: print("WARNING: OSM extract has no bounds; completeness is unverified.",file=sys.stderr)
    elif path: root = ET.parse(path).getroot()
    else:
        (la0, lo0), (la1, lo1) = LL(-HALF, HALF), LL(HALF, -HALF)
        bb = f"{lo0:.5f},{la0:.5f},{lo1:.5f},{la1:.5f}"
        root = ET.fromstring(fetch(f"https://api.openstreetmap.org/api/0.6/map?bbox={bb}"))
    xz = lambda n: (round((float(n.get("lon")) - LON0) * KX - OX, 1), round(-(float(n.get("lat")) - LAT0) * KY - OZ, 1))
    tags = lambda e: {t.get("k"): t.get("v") for t in e.findall("tag")}
    inside = lambda p, m=0: abs(p[0]) <= HALF + m and abs(p[1]) <= HALF + m
    nodes, points = {}, []
    for n in root.iter("node"):
        if urban:
            try:
                coords = [float(n.get(k)) for k in ("lat","lon")]
                if not all(math.isfinite(v) for v in coords) or not (-90<=coords[0]<=90 and -180<=coords[1]<=180): raise ValueError()
            except (ValueError,TypeError):
                report.skip("node", "node/"+str(n.get("id")), "invalid_coordinates"); continue
        nodes[n.get("id")] = xz(n)
        t = tags(n)
        if t and inside(nodes[n.get("id")]): points.append((t, nodes[n.get("id")]))
    ways, pedestrian_yards, refs_by_way = {}, {}, {}
    for w in root.iter("way"):
        t, refs = tags(w), [nd.get("ref") for nd in w.findall("nd")]
        wid = w.get("id")
        refs_by_way[wid] = refs
        if urban and (len(refs)<2 or not all(ref in nodes for ref in refs)):
            report.skip("way", "way/"+str(wid), "missing_nodes_or_short_way"); continue
        ways[wid] = (t, [nodes[ref] for ref in refs if ref in nodes])
        if kind := mapped_pedestrian_yard(t, refs, nodes):
            pedestrian_yards[wid] = kind

    if TILE == (0, 0):  # a further tile meets the corrected water only in the first tile's square
        water = {"river": ("river", "canal"), "stream": ("stream", "ditch")}
        wet = [(k, i) for i, (t, pts) in ways.items() for k, v in water.items() if t.get("waterway") in v and t.get("tunnel") != "yes" and pts]
        mended = water_fixes.mend(AREA, [(k, ways[i][1]) for k, i in wet])
        for n, (k, pts) in enumerate(mended):
            ways[wet[n][1] if n < len(wet) else f"fix{n}"] = ({"natural": "water"} if k == "water" else {"waterway": k}, pts)

    out = {"b": [], "r": [], "water": [], "river": [], "stream": [], "rail": [], "platform": [], "forest": [], "areas": [], "signals": [], "towers": [], "poi": [], "ctl": [], "stops": []}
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
    wlines = []  # whole waterways and their levels, for the water areas (Lantmäteriet's ground only)
    if NEAR_SRC == "lm": out["levels"] = {"river": [], "stream": [], "water": []}  # m a.s.l., one per point of out[key]
    KINDS = {"industrial": "industrial", "grave_yard": "grave_yard", "park": "park", "parking": "parking", "residential": "residential"}  # not AREA: that is the place's name
    COBBLE = {"sett": "sett", "cobblestone": "cobble", "unhewn_cobblestone": "cobble"}  # sawn or hewn, and rounded

    def area_kind(t):
        if t.get("surface") in COBBLE and (t.get("area") == "yes" or t.get("place") == "square") and "building" not in t: return COBBLE[t["surface"]]  # a square or yard
        return KINDS.get(t.get("landuse")) or KINDS.get(t.get("amenity")) or KINDS.get(t.get("leisure"))

    # In the preview/full city sample, a tagged multipolygon is one feature.
    # Never independently turn its member outline into a filled building or yard.
    def relation_kind(t):
        if t.get("building") not in (None,"no"): return ("b", t["building"])
        if t.get("natural") == "water": return ("water",None)
        if t.get("landuse") == "forest" or t.get("natural") == "wood": return ("forest",None)
        kind = None
        if t.get("place") == "square" or (t.get("highway") == "pedestrian" and t.get("area") == "yes"):
            kind = {"paving_stones":"sett_square","asphalt":"asphalt","gravel":"gravel"}.get(t.get("surface"))
        kind = kind or area_kind(t)
        return ("areas",kind) if kind else (None,None)

    consumed = set()
    relation_rows = []
    if urban:
        for rel in root.iter("relation"):
            t = tags(rel)
            if t.get("type") != "multipolygon": continue
            key, kind = relation_kind(t)
            if key is None: continue
            rid = "relation/"+str(rel.get("id"))
            for m in rel.findall("member"):
                if m.get("type") != "way" or m.get("role") not in ("outer",""): continue
                wid = m.get("ref")
                if wid in ways:
                    own_key, _ = relation_kind(ways[wid][0])
                    # Matching feature only: don't swallow a separately tagged road or other use.
                    if own_key == key: consumed.add(wid)
            refs, reason = outer_ring(rel, refs_by_way, nodes)
            if reason:
                report.skip("building_relation" if key=="b" else "area_relation",rid,reason); continue
            if key=="areas" and kind in ("sett_square","asphalt","gravel") and not mapped_pedestrian_yard(t,refs,nodes):
                report.skip("area_relation",rid,"unsafe_pedestrian_surface"); continue
            if key=="areas" and kind in COBBLE.values() and (t.get("area") == "no" or t.get("bridge") not in (None,"no") or t.get("tunnel") not in (None,"no") or t.get("layer","0") != "0"):
                report.skip("area_relation",rid,"unsafe_stone_surface"); continue
            ring = [nodes[ref] for ref in refs]
            if any(map(inside,ring)):
                relation_rows.append((key,kind,t,ring))
                report.count("building_relation_imported" if key=="b" else "area_relation_imported")

    for wid, (t, pts) in ways.items():
        if not pts or not any(inside(p) for p in pts): continue
        if urban and wid in consumed:
            report.skip("way", "way/"+str(wid), "owned_by_tagged_relation"); continue
        if t.get("man_made") in ("tower", "chimney"):  # before buildings: a bell tower is often also tagged building=yes
            c = [sum(p[k] for p in pts[:-1]) / (len(pts) - 1) for k in (0, 1)] if len(pts) > 2 and pts[0] == pts[-1] else pts[0]
            out["towers"].append([t.get("tower:type", t["man_made"]), round(c[0], 1), round(c[1], 1), metres(t.get("height"))])
        elif "building" in t:
            if urban:
                reason = "not_a_building" if t["building"] == "no" else ring_error(refs_by_way.get(wid,[]),nodes)
                if reason:
                    report.skip("building_way", "way/"+str(wid), reason); continue
                report.count("building_way_imported")
            lv = t.get("building:levels", "")
            out["b"].append([t["building"], pts, int(lv) if lv.isdigit() else 0])
        elif wid in pedestrian_yards:
            reason = ring_error(refs_by_way.get(wid,[]),nodes) if urban else None
            if reason: report.skip("area_way", "way/"+str(wid),reason); continue
            add_area("areas", pts, pedestrian_yards[wid])  # explicit paved pedestrian area, not a perimeter road
        elif area_kind(t) in COBBLE.values():
            if urban:
                reason = ring_error(refs_by_way.get(wid,[]),nodes)
                if reason or t.get("area") == "no" or t.get("bridge") not in (None,"no") or t.get("tunnel") not in (None,"no") or t.get("layer","0") != "0":
                    report.skip("area_way", "way/"+str(wid),reason or "unsafe_stone_surface"); continue
            add_area("areas", pts, area_kind(t))  # before roads: a square is often highway=pedestrian too
        elif "highway" in t and t["highway"] not in ("platform",):
            s = t.get("surface", "")
            s = COBBLE[s] if s in COBBLE else "paved" if s in ("asphalt", "paved", "concrete", "paving_stones") else "unpaved" if s in ("gravel", "unpaved", "dirt", "ground", "fine_gravel", "compacted", "grass") else ""
            kind = "bridge" if t.get("bridge") not in (None, "no") else "tunnel" if t.get("tunnel") not in (None, "no") else ""  # here: tunnels are underpasses below the railway
            v = re.match(r"\d+", t.get("maxspeed", ""))  # km/h, 0 unknown; huvudled: priority_road=designated (signed; yes_unposted is not)
            rule = [int(v.group()) if v else 0, 1 if t.get("priority_road") == "designated" else 0]
            for run in clip(pts): out["r"].append([t["highway"], run, s, kind, t.get("name", "")] + rule)  # the name: local knowledge rules in the generator (Storgatan)
        elif t.get("natural") == "water": add_area("water", pts)
        elif t.get("waterway") in ("river", "stream", "ditch", "canal") and t.get("tunnel") != "yes":
            key = "river" if t["waterway"] in ("river", "canal") else "stream"
            L = water_levels(pts) if NEAR_SRC == "lm" else None
            if L: wlines.append((pts, L))
            for r in clip_idx(pts):
                out[key].append([pts[i] for i in r])
                if L: out["levels"][key].append([L[i] for i in r])
        elif t.get("railway") == "rail" and t.get("tunnel") != "yes":
            for run in clip(pts): out["rail"].append(run)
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
    # The city sample rejects ambiguous/holed relations rather than filling
    # them. Keep the existing legacy relation path for shipping maps.
    for key,kind,t,ring in relation_rows:
        if key == "b":
            lv = t.get("building:levels", "")
            out["b"].append([kind,ring,int(lv) if lv.isdigit() else 0])
        else: add_area(key,ring,kind)
    # multipolygon relations: outer rings only (legacy shortcut)
    for r in [] if urban else root.iter("relation"):
        t = tags(r)
        if t.get("type") != "multipolygon": continue
        key = "water" if t.get("natural") == "water" else "forest" if t.get("landuse") == "forest" or t.get("natural") == "wood" else "areas" if area_kind(t) else None
        if not key: continue
        outer = [ways[m.get("ref")][1] for m in r.findall("member") if m.get("type") == "way" and m.get("role") == "outer" and m.get("ref") in ways]
        for ring in rings(outer): add_area(key, ring, area_kind(t) if key == "areas" else None)

    polygon_area = lambda p: abs(sum(p[i][0] * p[i + 1][1] - p[i + 1][0] * p[i][1] for i in range(len(p) - 1))) / 2
    def in_poly(q, p):
        c = False
        for i in range(len(p) - 1):
            (x1, z1), (x2, z2) = p[i], p[i + 1]
            if (z1 > q[1]) != (z2 > q[1]) and q[0] < (x2 - x1) * (q[1] - z1) / (z2 - z1) + x1: c = not c
        return c
    assert in_poly((1, 1), [(0, 0), (2, 0), (2, 2), (0, 2), (0, 0)]) and not in_poly((3, 1), [(0, 0), (2, 0), (2, 2), (0, 2), (0, 0)])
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
    out["r"] = bridge_untagged(out["r"], out["river"])
    if urban:
        if not out["b"] or not out["r"]: sys.exit("Urban extract has no usable buildings or roads in the selected extent; verify the source and bounds.")
        meta["geometry"] = report.result()
        out["urban_sample"] = meta
    return out


def cross(a, b, c, d):  # where segments ab and cd cross, as a fraction along ab, or None
    r, s = (b[0] - a[0], b[1] - a[1]), (d[0] - c[0], d[1] - c[1])
    den = r[0] * s[1] - r[1] * s[0]
    if abs(den) < 1e-9: return None
    t = ((c[0] - a[0]) * s[1] - (c[1] - a[1]) * s[0]) / den
    u = ((c[0] - a[0]) * r[1] - (c[1] - a[1]) * r[0]) / den
    return t if 0 < t < 1 and 0 < u < 1 else None


def bridge_untagged(roads, rivers, half=8.0):
    """A road crossing a river without a bridge tag is a mapping gap: cut a bridge run of +-half metres out of it."""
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
                if len(cur) > 1: out.append([e[0], cur, e[2], ""] + e[4:])
                out.append([e[0], [p0, p1], e[2], "bridge"] + e[4:])
                cur = [p1]
            cur.append(b)
        if len(cur) > 1: out.append([e[0], cur, e[2], ""] + e[4:])
    return out


assert [r[3] for r in bridge_untagged([["residential", [[0, -20], [0, 20]], "", "", ""]], [[[-10, 0], [10, 0]]])] == ["", "bridge", ""]


BASE = json.load(open(f"data/{AREA}.json"))["height"]["base_masl"] if TILE != (0, 0) else None  # a further tile shares the first one's zero
LM_CREDIT = "; building types, and buildings OSM lacks: Byggnader © Lantmäteriet, CC-BY-4.0"
OSM_ONLY = "--osm-only" in sys.argv  # map data afresh, the ground and land cover kept from data/<area>.json (no Lantmäteriet or NMD calls)
TRANSIT = "--transit" in sys.argv  # only the bus stops and lines afresh, written into data/<area>.json as it is (the rest of the world unchanged)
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
out["area"] = {"name": AREA, "lat": LAT0, "lon": LON0, "tile": list(TILE), "origin": [OX, OZ]}
if urban_preview:
    n = 2 * HALF // STEP + 1
    out["height"] = {"x0": -HALF, "step": STEP, "n": n, "base_masl": 0, "src": "synthetic_flat", "dm": [0] * (n*n)}
    out["cover"] = {}
    out["urban_sample"]["terrain"] = "synthetic_flat_not_measured"
    out["urban_sample"]["enrichment"] = "none"
    out["attribution"] = "Map data © OpenStreetMap contributors, ODbL. Terrain: synthetic flat preview, not measured elevation. No NMD, Lantmäteriet building or NVDB data."
    print("URBAN PREVIEW: real source geometry only; FLAT PLACEHOLDER TERRAIN, no enrichment.",file=sys.stderr)
    json.dump(out, sys.stdout, separators=(",", ":"))
    sys.exit()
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
import road_widths
road_widths.add(out)  # NVDB: Swedish places; a road it does not know keeps its class width
json.dump(out, sys.stdout, separators=(",", ":"))
