"""The country as the game has it (D-038, Experiment): one map of Sweden where every main road, railway and river still joins up, but the distances are
shorter. Every other tool can ask it where a real point lies in the game.

How: the towns keep the land round them (CORE km) as it is, and so do the whole mountain areas (FJALL): both only move. Between them the land is
pressed together, the more the longer it was (reach()), and always bending, never folding: a net of triangles is shrunk from the real map step by step and no step
may turn a triangle over. So nothing can come apart, whatever is laid on the map. The main roads that join the places are then picked out and given bends one
can drive, as long as they cross the same railways and rivers as before.

Sources: roads NVDB (Trafikverket, CC0), read from its map pictures at 50 m a pixel, since neither Overpass nor Geofabrik could be reached (2026-12-27);
lakes and coast Nationella marktäckedata 2018 (Naturvårdsverket, CC0), 100 m; railways and rivers OpenStreetMap (ODbL), relation by relation.

Usage (from game/): python3 tools/sweden_map.py <folder for downloads> [picture.png]      writes tools/sweden_map.json
Needs numpy scipy shapely scikit-image opencv-python-headless pillow, and matplotlib for the picture. A few minutes the first time, then about one.
"""
import collections, glob, heapq, io, json, math, os, sys, time, urllib.error, urllib.request
import xml.etree.ElementTree as ET
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor
import cv2
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import Delaunay
from shapely.geometry import LineString, Point, Polygon, box
from shapely.strtree import STRtree
from skimage.graph import MCP_Geometric
from skimage.morphology import skeletonize
import lantmateriet as lm
from road_seams import JONKOPING_AT, KALMAR_AT, VARNAMO_AT, VAXJO_AT, VRIGSTAD_AT

# Places in the game, now or later: longitude, latitude. The first is the map's zero
TOWNS = {"Moheda": (14.57281, 57.00436), "Vrigstad": (14.47413, 57.35462), "Växjö": (14.806, 56.879), "Jönköping": (14.162, 57.782), "Göteborg": (11.967, 57.709),
    "Malmö": (13.0, 55.604), "Stockholm": (18.06, 59.33), "Kalmar": (16.36, 56.663), "Karlskrona": (15.587, 56.162), "Kristianstad": (14.157, 56.03),
    "Helsingborg": (12.695, 56.046), "Halmstad": (12.857, 56.674), "Borås": (12.94, 57.721), "Trollhättan": (12.289, 58.284), "Karlstad": (13.503, 59.38),
    "Örebro": (15.213, 59.275), "Linköping": (15.62, 58.41), "Norrköping": (16.186, 58.59), "Västerås": (16.545, 59.61), "Uppsala": (17.645, 59.858),
    "Gävle": (17.142, 60.675), "Falun": (15.632, 60.607), "Mora": (14.54, 61.005), "Sveg": (14.36, 62.035), "Bollnäs": (16.394, 61.348), "Sundsvall": (17.307, 62.391),
    "Östersund": (14.636, 63.178), "Bräcke": (15.42, 62.7515), "Örnsköldsvik": (18.715, 63.291), "Umeå": (20.264, 63.826), "Skellefteå": (20.953, 64.75),
    "Luleå": (22.157, 65.584), "Storuman": (17.12, 65.095), "Arvidsjaur": (19.17, 65.59), "Jokkmokk": (19.83793, 66.60585), "Kiruna": (20.225, 67.856),
    "Gällivare": (20.659, 67.133), "Pajala": (23.367, 67.213), "Haparanda": (24.137, 65.836), "Karesuando": (22.48, 68.44), "Lycksele": (18.674, 64.595),
    "Strömsund": (15.55, 63.85), "Åre": (13.08, 63.399), "Idre": (12.72, 61.86), "Malung": (13.72, 60.68), "Filipstad": (14.17, 59.71), "Arvika": (12.59, 59.655),
    "Strömstad": (11.17, 58.94), "Skövde": (13.845, 58.39), "Västervik": (16.64, 57.758), "Varberg": (12.25, 57.106), "Värnamo": (14.046, 57.186), "Skillingaryd": (14.0920, 57.4289), "Vaggeryd": (14.1485, 57.4981),
    "Ystad": (13.82, 55.43), "Norrtälje": (18.70, 59.758), "Nyköping": (17.008, 58.753), "Hudiksvall": (17.107, 61.728), "Sollefteå": (17.27, 63.167), "Eskilstuna": (16.51, 59.371)}
# The fjäll at true scale (D-007): whole areas, as outlines
FJALL = {"Kungsleden: Abisko–Hemavan": [(17.2, 67.0), (17.45, 66.85), (16.75, 66.5), (16.3, 66.3), (15.7, 66.15), (15.1, 66.0), (15.0, 65.77), (15.9, 65.78), (16.4, 65.88),
        (16.95, 66.2), (17.3, 66.4), (17.95, 66.88), (18.7, 67.25), (18.75, 67.6), (19.12, 67.8), (19.05, 68.1), (19.0, 68.32), (18.85, 68.43), (18.4, 68.45), (18.0, 68.2), (17.85, 67.8), (17.3, 67.45), (17.05, 67.2)],
    "Jämtlandsfjällen": [(12.0, 63.3), (12.45, 63.3), (13.0, 63.18), (12.95, 63.0), (12.65, 62.85), (12.3, 62.85), (12.05, 63.05)]}
GATES = {"Abisko": (18.78, 68.35), "Nikkaluokta": (19.01, 67.85), "Kvikkjokk": (17.72, 66.95), "Saltoluokta": (18.51, 67.40), "Hemavan": (15.09, 65.82), "Ammarnäs": (16.21, 65.96), "Jäkkvik": (16.98, 66.39),
    "Riksgränsen": (18.13, 68.43), "Storlien": (12.10, 63.32), "Storulvån": (12.37, 63.17), "Grövelsjön": (12.31, 62.10)}  # where a road reaches them
CORE = 2.0  # km round each place left as it is
BUILT = {"Moheda": (0.0, 0.0), "Vrigstad": tuple(v / 1000 * s for v, s in zip(VRIGSTAD_AT, (1, -1))), "Jönköping": tuple(v / 1000 * s for v, s in zip(JONKOPING_AT, (1, -1))),
    "Växjö": tuple(v / 1000 * s for v, s in zip(VAXJO_AT, (1, -1))), "Kalmar": tuple(v / 1000 * s for v, s in zip(KALMAR_AT, (1, -1))), "Värnamo": tuple(v / 1000 * s for v, s in zip(VARNAMO_AT, (1, -1))), "Skillingaryd": (-15.244, 23.621), "Vaggeryd": (-11.836, 31.260)}  # km east and north: where a road is built the places stand fast, and the rest of the country gives way
def reach(d): return np.minimum(d, 8.0 * d ** .3)  # km in the game between two neighbours d km apart: 30 -> 22, 100 -> 32, 250 -> 42
SHAPE = .02  # how much the land between resists being pressed out of shape
GRID = 30.0  # km between the free points there

E0, N1, S0, E1, PX = 240000, 7720000, 6100000, 960000, 50  # the pictures' frame (SWEREF 99 TM) and metres a pixel
CLASS = {1: "E", 2: "riksväg", 3: "länsväg", 4: "small", 5: "street"}  # a street is only a straight line from a town's middle to its nearest numbered road
INK = 255 - np.array([[255, 0, 255], [255, 170, 0], [152, 230, 0], [56, 168, 0]], float)  # NVDB's colours for the first four
COST = {1: 1, 2: 1.05, 3: 1.25, 4: 1.6, 5: 3}  # which way one would rather go
SPEED = {1: 100, 2: 80, 3: 75, 4: 65, 5: 40}
BEND = {1: .30, 2: .20, 3: .14, 4: .05, 5: 0}  # km over which a road's small wriggles are evened out
RAILWAYS = "35274 35296 35957 35964 35965 35967 35968 35969 35972 35973 35976 35982 49153 71043 71047 71586 71594 71600 71614 71645 73517 73525 73532 73534 73542 73546 73551 73559 73560 73561 73564 73568 73570 73579 73580 73581 73582 73585 73586 73587 73591 77617 166222 199016 199021 300046 332038 394992 1273399 4140752 4140753 7400228"
RIVERS = "2296518 2835014 4467287 6974663 7427577 8520812 8521073 8521247 8544989 8544996 8927408 8928113 8928582 8929153 8948684 9039544 9392483 9491832 10394931 10739741 11632161 11632509 11632532 12802656 12825096 13109726 13211676 13324338 14006150 18308151 18799596 19322796 19322870 19550097 19911579 19926700 19987401 20246641"
NVDB = "https://geo-netinfo.trafikverket.se/MapService/wms.axd/NetInfo_1_10?service=WMS&version=1.1.1&request=GetMap&srs=EPSG:3006&format=image/png&layers=Vagkategori&styles=&width=1200&height=1200&bbox="
NMD = "https://geodata.naturvardsverket.se/geoserver/ows?service=WMS&version=1.1.1&request=GetMap&layers=lc-nmd:LC.LandCoverRaster.Bas.2018&styles=&srs=EPSG:3006&format=image/png&width=600&height=600&bbox="
OSM = "https://api.openstreetmap.org/api/0.6/relation/"


def plane(lon, lat):  # SWEREF 99 TM in km: [east, north]
    n, e = lm.sweref(np.asarray(lat, float), np.asarray(lon, float))
    return np.stack([e / 1000, n / 1000], -1)


def true(p, c):  # the points p (SWEREF) as km east and north of c by the compass there, at true scale
    a = math.radians(c[0] - 15) * math.sin(math.radians(c[1]))
    d = np.asarray(p) - plane(*c)
    return np.stack([d[..., 0] * math.cos(a) + d[..., 1] * math.sin(a), d[..., 1] * math.cos(a) - d[..., 0] * math.sin(a)], -1)


def dense(l, step=.5):
    l = np.asarray(l, float)
    n = np.maximum(1, np.ceil(np.hypot(*np.diff(l, axis=0).T) / step)).astype(int)
    return np.vstack([l[:1]] + [a + (b - a) * (np.arange(1, k + 1) / k)[:, None] for a, b, k in zip(l, l[1:], n)])


def length(l): return float(np.hypot(*np.diff(np.asarray(l), axis=0).T).sum())


# ---------- downloads ----------
def fetch(url, path, good):
    if os.path.exists(path): return
    for k in range(6):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "somewhere-dev"}), timeout=60) as r: d = r.read()
            if good(d):
                with open(path + ".part", "wb") as f: f.write(d)
                return os.replace(path + ".part", path)
            err = d[:200]
        except (OSError, urllib.error.HTTPError) as e: err = e
        time.sleep(1.5 ** k)
    raise SystemExit(f"{url}: {err}")


def download(folder):
    os.makedirs(folder, exist_ok=True)
    png = lambda d: d[:4] == b"\x89PNG"
    around = Polygon(plane(*np.array(FRAME).T) * 1000)
    jobs = []
    for e in range(E0, 940000, 60000):
        for n in range(S0, 7700000, 60000):
            if not around.intersects(box(e, n, e + 60000, n + 60000)): continue
            b = f"{e},{n},{e + 60000},{n + 60000}"
            jobs += [(NVDB + b, f"{folder}/nvdb_{e}_{n}.png", png), (NMD + b, f"{folder}/nmd_{e}_{n}.png", png)]
    with ThreadPoolExecutor(5) as x: list(x.map(lambda j: fetch(*j), jobs))
    with ThreadPoolExecutor(2) as x: list(x.map(lambda i: fetch(f"{OSM}{i}/full", f"{folder}/osm_{i}.xml", lambda d: b"</osm>" in d), (RAILWAYS + " " + RIVERS).split()))


# Roughly Sweden without Gotland, a little outside its border: longitude, latitude
FRAME = [(10.55, 60.01), (10.73, 60.35), (11.09, 60.69), (10.94, 61.98), (10.79, 63.27), (10.97, 63.91), (11.45, 64.39), (11.94, 64.87), (12.25, 65.08), (12.6, 65.18), (13.33, 65.89), (13.4, 66.51), (13.64, 66.92), (13.91, 67.15), (15, 67.68), (15.21, 68.2), (15.54, 68.51), (16.3, 68.75), (17.06, 68.98), (17.34, 69.4), (17.72, 69.65), (18.17, 69.74), (19.08, 69.66), (19.55, 70.09), (20.11, 70.22), (21.11, 69.93), (22.11, 69.64), (23.12, 69.35), (24.12, 69.06), (24.42, 68.88), (24.71, 68.53), (24.85, 68.09), (24.83, 67.69), (25.06, 67.38), (25.18, 67.04), (25.16, 66.49), (25.36, 65.96), (25.32, 65.5), (25.18, 65.18), (24.86, 64.85), (24.44, 64.66), (23.67, 64.61), (22.9, 64.57), (22.8, 64.51), (22.72, 64.02), (22.48, 63.63), (21.92, 63.22), (21.37, 62.81), (20.56, 62.47), (19.76, 62.13), (18.95, 61.79), (18.63, 61.54), (18.5, 61.38), (19.11, 61.07), (19.71, 60.77), (20.06, 60.44), (20.27, 59.89), (20.19, 59.31), (20.02, 59.01), (19.38, 58.38), (18.42, 57.78), (17.91, 57.66), (17.85, 57.19), (17.72, 56.85), (17.26, 56.11), (16.81, 55.37), (16.46, 55.05), (16, 54.9), (15.32, 54.92), (14.84, 54.39), (14.3, 54.2), (13.51, 54.19), (12.72, 54.19), (12.37, 54.27), (12.07, 54.46), (11.72, 54.94), (11.63, 55.42), (11.3, 55.97), (11.25, 56.37), (10.91, 56.72), (10.71, 57.26), (10.28, 57.6), (10.07, 58.01), (9.91, 58.85), (9.94, 59.22), (10.13, 59.65)]


# ---------- roads: pictures -> one network ----------
def _ink(path):
    e, n = map(int, os.path.basename(path)[5:-4].split("_"))
    v = 255 - np.asarray(Image.open(path).convert("RGB"), float)
    m, full = np.linalg.norm(v, axis=2), np.linalg.norm(INK, axis=1)
    k = ((v @ (INK / full[:, None]).T) / np.maximum(m, 1)[..., None]).argmax(2)
    return (N1 - n - 60000) // PX, (e - E0) // PX, np.where(m > .42 * full[k], k + 1, 0).astype(np.uint8)


def _thin(a): return a[0], skeletonize(a[1])


def trace(at):  # a one pixel wide drawing {(row, column): class} -> [class, [pixels]] from junction to junction
    def beside(p):
        y, x = p
        o = [q for q in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)) if q in at]
        return o + [(y + b, x + a) for b in (-1, 1) for a in (-1, 1) if (y + b, x + a) in at and (y + b, x) not in at and (y, x + a) not in at]
    near = {p: beside(p) for p in at}
    node = {p for p in at if len(near[p]) != 2}
    out, seen = [], set()
    for s in sorted(node):
        for q in near[s]:
            if (s, q) in seen: continue
            path = [s, q]
            while path[-1] not in node:
                n = [r for r in near[path[-1]] if r != path[-2]]
                if not n: break
                path.append(n[0])
            seen |= {(s, q), (path[-1], path[-2])}
            c = collections.Counter(at[r] for r in path if at[r] < 4)
            out.append([c.most_common(1)[0][0] if c else 3, path])
    return out


assert sorted(len(p) for _, p in trace({(0, 0): 1, (0, 1): 1, (0, 2): 1, (0, 3): 1, (0, 4): 1, (1, 2): 1, (2, 2): 1})) == [3, 3, 3]  # a T


def km(p):
    p = np.array(p, float)
    return np.c_[(E0 + (p[:, 1] + .5) * PX) / 1000, (N1 - (p[:, 0] + .5) * PX) / 1000]


def rdp(p, tol):
    o = p[0]
    return (cv2.approxPolyDP((np.asarray(p) - o).astype(np.float32).reshape(-1, 1, 2), tol, False).reshape(-1, 2).astype(float) + o).round(4)


def tidy(edges):  # an interchange becomes one junction, stubs go, a road drawn twice is one, a junction with two arms left is none
    par = {}
    def root(a):
        while par.setdefault(a, a) != a: a = par[a]
        return a
    for c, p in edges:
        if len(p) * PX < 300: par[root(p[0])] = root(p[-1])
    G = collections.defaultdict(set)
    for c, p in edges:
        for q in (p[0], p[-1]): G[root(q)].add(q)
    mid = {k: tuple(np.mean(sorted(v), 0)) for k, v in G.items()}
    E = []
    for c, p in edges:
        a, b, L = root(p[0]), root(p[-1]), length(p) * PX / 1000
        if a != b or L >= 1.5: E.append([c, a, b, [mid[a]] + [tuple(map(float, q)) for q in p[1:-1]] + [mid[b]], L])
    while True:
        deg = collections.Counter(q for e in E for q in e[1:3])
        k = [e for e in E if not (e[4] < 1 and min(deg[e[1]], deg[e[2]]) == 1)]
        if len(k) == len(E): break
        E = k
    best = {}
    middle = lambda e: np.array(e[3][len(e[3]) // 2])
    for e in sorted(E, key=lambda e: (e[0], e[4])):
        same = best.setdefault(tuple(sorted(e[1:3])), [])
        if not any(abs(o[4] - e[4]) < .4 * e[4] + .3 and np.hypot(*(middle(o) - middle(e))) * PX < 800 for o in same): same.append(e)
    E = [e for v in best.values() for e in v]
    at = collections.defaultdict(list)
    for i, e in enumerate(E): at[e[1]].append(i); at[e[2]].append(i)
    for n in list(at):
        l = [i for i in at[n] if E[i]]
        if len(l) != 2 or l[0] == l[1] or E[l[0]][0] != E[l[1]][0]: continue
        a, b = E[l[0]], E[l[1]]
        if a[2] != n: a = [a[0], a[2], a[1], a[3][::-1], a[4]]
        if b[1] != n: b = [b[0], b[2], b[1], b[3][::-1], b[4]]
        if a[1] == b[2]: continue
        E[l[0]], E[l[1]] = [a[0], a[1], b[2], a[3] + b[3][1:], a[4] + b[4]], None
        at[b[2]] = [l[0] if i == l[1] else i for i in at[b[2]]]
    return [[e[0], [str(e[1]), str(e[2])], rdp(km(e[3]), .04).tolist()] for e in E if e]


def network(folder):
    M = np.zeros(((N1 - S0) // PX, (E1 - E0) // PX), np.uint8)
    pad, B = 60, 1600
    with ProcessPoolExecutor(4) as x:
        for r, c, k in x.map(_ink, sorted(glob.glob(f"{folder}/nvdb_*.png")), chunksize=4): M[r:r + 1200, c:c + 1200] = k
        big = ndimage.binary_closing(ndimage.binary_dilation((M > 0) & (M < 4), np.ones((3, 3))), np.ones((3, 3)), 2)  # two carriageways and gaps of a pixel become one line
        parts = list(x.map(_thin, [(y, big[max(0, y - pad):y + B + pad]) for y in range(0, len(M), B)]))
    thin = np.zeros_like(big)
    for y, k in parts: h = min(B, len(M) - y); thin[y:y + h] = k[min(y, pad):min(y, pad) + h]
    ys, xs = np.nonzero(thin)
    cls = ndimage.minimum_filter(np.where(M == 0, 9, M), 5)[ys, xs]
    net = tidy(trace({(int(y), int(x)): int(c) for y, x, c in zip(ys, xs, cls)}))
    print(f"roads: {len(net)} stretches, km by class " + ", ".join(f"{CLASS[k]} {sum(length(l) for c, _, l in net if c == k):.0f}" for k in (1, 2, 3)))
    return net, thin | (M == 4)


def join(net, drawn):  # closes the gaps, and ties every place to the network, in place
    def split(p, skip=-1):  # the network's nearest point, made a junction
        q0 = Point(p)
        i = min((i for i in range(len(net)) if i != skip), key=lambda i: LineString(net[i][2]).distance(q0))
        k, (u, v), l = net[i]
        L = LineString(l)
        t = L.project(q0)
        if t < .2: return u, l[0]
        if t > L.length - .2: return v, l[-1]
        q, n, s = list(L.interpolate(t).coords[0]), f"j{len(net)}", np.r_[0, np.cumsum(np.hypot(*np.diff(np.array(l), axis=0).T))]
        net[i] = [k, [u, n], [x for x, y in zip(l, s) if y < t - 1e-6] + [q]]
        net.append([k, [n, v], [q] + [x for x, y in zip(l, s) if y > t + 1e-6]])
        return n, q
    healed = 0
    for i in range(len(net)):  # a main road that stops within 3 km of the next one (at an interchange, through a town) goes on to it
        for z in (0, 1):
            if sum(net[i][1][z] in e[1] for e in net) > 1: continue
            p = Point(net[i][2][-z])
            if min(LineString(e[2]).distance(p) for x, e in enumerate(net) if x != i) > 3.1: continue
            n, q = split(net[i][2][-z], i)
            if n != net[i][1][z]: net.append([net[i][0], [net[i][1][z], n], [list(net[i][2][-z]), list(q)]]); healed += 1
    print("gaps closed:", healed)
    for name, c in (TOWNS | GATES).items():
        X = plane(*c)
        far = min(LineString(e[2]).distance(Point(X)) for e in net)
        if name in TOWNS or far < 2:
            node, q = split(X)
            net.append([5, ["P" + name, node], [X.tolist(), list(q)]])
            continue
        y, x, r = int((N1 / 1000 - X[1]) * 1000 / PX), int((X[0] - E0 / 1000) * 1000 / PX), int(max(12, far * 1.5) * 1000 / PX)  # along the small roads the picture has
        o = np.array([max(0, y - r), max(0, x - r)])
        w = drawn[o[0]:y + r, o[1]:x + r]
        goal = np.zeros_like(w)
        for *_, l in net:
            d = dense(l, .05)
            i, j = ((N1 / 1000 - d[:, 1]) * 1000 / PX).astype(int) - o[0], ((d[:, 0] - E0 / 1000) * 1000 / PX).astype(int) - o[1]
            ok = (i >= 0) & (j >= 0) & (i < w.shape[0]) & (j < w.shape[1])
            goal[i[ok], j[ok]] = True
        ys, xs = np.nonzero(w)
        s = np.hypot(ys - (y - o[0]), xs - (x - o[1])).argmin()
        g = MCP_Geometric(np.where(w, 1.0, 60.0))
        cost = np.where(goal, g.find_costs([(int(ys[s]), int(xs[s]))])[0], np.inf)
        line = km(np.array(g.traceback(np.unravel_index(cost.argmin(), cost.shape))) + o)
        node, q = split(line[-1])
        net.append([4, ["P" + name, node], rdp(np.vstack([[X], line[:-1], [q]]), .04).tolist()])
        net[-1][2][-1] = list(q)
        print(f"{name}: {length(line):.0f} km of small road")
    return net


# ---------- water and railways ----------
def water(folder):
    M = np.zeros(((N1 - S0) // 100, (E1 - E0) // 100), np.uint8)
    for p in glob.glob(f"{folder}/nmd_*.png"):
        e, n = map(int, os.path.basename(p)[4:-4].split("_"))
        v = np.asarray(Image.open(p).convert("RGB")).astype(int)
        of = lambda c: np.abs(v - c).max(2) <= 4
        r, c = (N1 - n - 60000) // 100, (e - E0) // 100
        M[r:r + 600, c:c + 600] = np.where(of((0x66, 0x99, 0xcd)), 1, np.where(of((0x8a, 0xcc, 0xfa)) | (v.min(2) >= 250), 0, 2))
    def outlines(m, smallest, tol):
        o = []
        cs, h = cv2.findContours(m.astype(np.uint8), cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
        for c, k in zip(cs, h[0]):
            q = cv2.approxPolyDP(c, tol, True)[:, 0].astype(float)
            if cv2.contourArea(c) / 100 >= smallest and len(q) > 3 and k[3] < 0: o.append(np.c_[(E0 / 100 + q[:, 0] + .5) / 10, (N1 / 100 - q[:, 1] - .5) / 10])
        return o
    return outlines(M == 1, 3, 1.0), outlines(cv2.morphologyEx((M > 0).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8)), 3, 1.5)


def lines(folder, ids, key):  # OSM relations -> their ways, in SWEREF km
    out = {}
    for i in ids.split():
        t = ET.parse(f"{folder}/osm_{i}.xml").getroot()
        at = {n.get("id"): (float(n.get("lon")), float(n.get("lat"))) for n in t.iter("node")}
        role = {m.get("ref"): m.get("role") for r in t.iter("relation") if r.get("id") == i for m in r.findall("member")}
        for w in t.iter("way"):
            g = {q.get("k"): q.get("v") for q in w.findall("tag")}
            if g.get("service") or key not in g or role.get(w.get("id")) == "side_stream" or (key == "railway" and g[key] not in ("rail", "disused")): continue
            p = [at[q.get("ref")] for q in w.findall("nd")]
            if len(p) > 1: out[w.get("id")] = plane(*np.array(p).T)
    return [np.array(LineString(l).simplify(.02).coords) for l in out.values()]


def whole(ls, ends=(0, -1), shut=lambda p: False):
    """OSM's relations leave a way out here and there: a loose end of a part that hangs by itself goes straight on to the nearest other part within 5 km.
    ends: which of a way's ends may (a river's lower one only: its upper one is a spring); shut(p): one that is where it should be, in a lake or the sea."""
    L = [LineString(l) for l in ls]
    T, par = STRtree(L), list(range(len(L)))
    def root(a):
        while par[a] != a: par[a] = a = par[par[a]]
        return a
    for a, b in T.query(L, "dwithin", .03).T: par[root(a)] = root(b)
    part, size = [root(i) for i in range(len(L))], collections.Counter()
    for i, k in enumerate(part): size[k] += L[i].length
    main, loose, new = size.most_common(1)[0][0] if len(ends) > 1 else None, [], []
    for i, z in [(i, z) for i in range(len(L)) if part[i] != main for z in ends]:
        p = Point(L[i].coords[z])
        if shut(p) or any(j != i for j in T.query(p, "dwithin", .03)): continue
        loose += sorted((L[j].distance(p), p.coords[0], j) for j in T.query(p, "dwithin", 5) if part[j] != part[i])[:1]
    for d, p, j in sorted(loose):
        if all(q.distance(Point(p)) > d for q in new): new.append(LineString([p, L[j].interpolate(L[j].project(Point(p)))]))  # not where one could as well go by a gap already closed
    print(f"gaps closed: {len(new)}, {sum(q.length for q in new):.1f} km")
    return ls + [np.array(q.coords) for q in new]


assert len(whole([np.array(l, float) for l in ([[0, 0], [20, 0]], [[21, 0], [24, 0]], [[40, 0], [41, 0]])])) == 4  # one gap is closed, the far piece is left


# ---------- the country, pressed together ----------
def press():
    """The net of triangles: src (SWEREF km) and dst (the game's km east and north of Moheda) for the same points."""
    src, off, body, names, moved = [], [], [], [], []  # a body moves in one piece: its points' places in it are off
    def add(p, c, b): src.append(p); off.append(true(p, c)); body.append(b)
    for n, c in TOWNS.items():  # the built ones are one body: first, so that its first point is the map's zero
        X, b = plane(*c), 0 if n in BUILT else len(names)
        if b == len(names): names.append(n)
        for p in [X] + [X + CORE * np.array([math.cos(k * math.pi / 4), math.sin(k * math.pi / 4)]) for k in range(8)]: add(p, c, b); moved.append(BUILT.get(n, (0, 0)))
    areas = []
    for n, q in FJALL.items():
        P, c, b = Polygon(plane(*np.array(q).T)), np.mean(q, 0), len(names)
        names.append(n); areas.append(P.buffer(12))
        for p in P.segmentize(9).exterior.coords[:-1]: add(np.array(p), c, b)
        w, s, e, t = P.bounds
        for x in np.arange(w, e, 10):
            for y in np.arange(s, t, 10):
                if P.buffer(-4).contains(Point(x, y)): add(np.array([x, y]), c, b)
    fixed, have = len(names), np.array(src)
    frame = plane(*np.array(FRAME).T)
    F = Polygon(frame)
    w, s, e, t = F.bounds
    free = [np.array([x, y]) for k, y in enumerate(np.arange(s, t, GRID * .87)) for x in np.arange(w + k % 2 * GRID / 2, e, GRID)]
    for p in [p for p in free if F.buffer(-10).contains(Point(p)) and np.hypot(*(have - p).T).min() > 10 and not any(a.contains(Point(p)) for a in areas)] + list(frame):
        body.append(len(names)); names.append(""); src.append(p); off.append(np.zeros(2))
    src, off, body = np.array(src), np.array(off), np.array(body)
    T, N = Delaunay(src).simplices, len(names)
    lon = {n: c[0] for n, c in TOWNS.items()} | {n: np.mean(q, 0)[0] for n, q in FJALL.items()}
    A, B = [], []
    for p in sorted({tuple(sorted((int(body[t[i]]), int(body[t[i - 1]])))) for t in Delaunay(have).simplices for i in range(3) if body[t[i]] != body[t[i - 1]]}):  # every place and its neighbours, from where they are nearest
        a, b = (np.nonzero(body == i)[0][::1 if names[i] in FJALL else 9] for i in p)
        i, j = np.unravel_index((d := np.hypot(*(src[a][:, None] - src[b][None]).transpose(2, 0, 1))).argmin(), d.shape)
        A.append(a[i]); B.append(b[j])
    A, B = np.array(A), np.array(B)
    turn = np.radians(np.array([(lon[names[body[a]]] + lon[names[body[b]]]) / 2 - 15 for a, b in zip(A, B)])) * np.sin(np.radians(src[A, 1] / 111.2))
    u = src[B] - src[A]
    u = np.c_[u[:, 0] * np.cos(turn) + u[:, 1] * np.sin(turn), u[:, 1] * np.cos(turn) - u[:, 0] * np.sin(turn)]  # by the compass, not the grid
    d = np.hypot(*u.T)
    want, w = u / d[:, None] * reach(d)[:, None], 1 / reach(d) ** 2
    T_ = T[(body[T] != body[T[:, :1]]).any(1)]
    G = np.linalg.inv(np.stack([src[T_[:, 1]] - src[T_[:, 0]], src[T_[:, 2]] - src[T_[:, 0]]], 2))
    H = np.einsum("kc,ncj->nkj", np.array([[-1, -1], [1, 0], [0, 1.0]]), G)
    P6 = np.zeros((len(T_), 4, 6))  # a triangle's corners -> how it is pressed, a 2 x 2 matrix
    for k in range(3):
        for x in range(2): P6[:, 2 * x:2 * x + 2, 2 * k + x] = H[:, k]
    col = ((2 * body[T_])[:, :, None] + np.arange(2)).reshape(len(T_), 6)
    HD = np.zeros((4, 4)); HD[0, 3] = HD[3, 0] = 1; HD[1, 2] = HD[2, 1] = -1
    Q = np.zeros((2 * N, 2 * N))
    for a, b, s in ((A, A, 1), (B, B, 1), (A, B, -1), (B, A, -1)):
        for x in range(2): np.add.at(Q, (2 * body[a] + x, 2 * body[b] + x), 2 * s * w)
    def energy(z, more=False):  # how far the places are from where they want to be, plus how much each triangle is pressed askew: endless when it folds
        y = z.reshape(-1, 2)[body] + off
        r = y[B] - y[A] - want
        V = np.einsum("nij,nj->ni", P6, y[T_].reshape(-1, 6))
        D = V[:, 0] * V[:, 3] - V[:, 1] * V[:, 2]
        if D.min() <= 1e-9: return np.inf
        F2 = (V * V).sum(1)
        e = (w * (r * r).sum(1)).sum() + SHAPE * (F2 / D / 2 - 1).sum()
        if not more: return e
        g, M = np.zeros(2 * N), Q.copy()
        for x in range(2): np.add.at(g, 2 * body[B] + x, 2 * w * r[:, x]); np.add.at(g, 2 * body[A] + x, -2 * w * r[:, x])
        C, D1, D2, S = np.stack([V[:, 3], -V[:, 2], -V[:, 1], V[:, 0]], 1), D[:, None], D[:, None, None], F2[:, None, None]
        VC = np.einsum("ni,nj->nij", V, C)
        h = np.eye(4) / D2 - (VC + VC.transpose(0, 2, 1)) / D2 ** 2 + S / D2 ** 3 * np.einsum("ni,nj->nij", C, C) - S / (2 * D2 ** 2) * HD
        ev, U = np.linalg.eigh(h)
        h = np.einsum("nij,nj,nkj->nik", U, np.maximum(ev, 0), U)
        np.add.at(g, col, SHAPE * np.einsum("nij,ni->nj", P6, V / D1 - F2[:, None] / (2 * D1 ** 2) * C))
        np.add.at(M, (col[:, :, None], col[:, None, :]), SHAPE * np.einsum("nki,nkl,nlj->nij", P6, h, P6))
        return e, g, M
    here, built, it, done, go = off.copy(), body[:len(moved)] == 0, 0, 0.0, .25
    far = np.array(moved)[built]
    real = src[:len(moved)][built] - src[0]
    small = here[:len(moved)][built]  # where in its own circle each of the built places' points is
    centre = np.repeat((real - small).reshape(-1, 9, 2).mean(1), 9, 0)  # each place's nine points
    def stand(t): off[np.nonzero(built)[0]] = small + centre * (1 - t) + far * t  # the built places on their way from their real distance to the one they have in the game
    stand(0)
    z = np.array([(src[body == i] - off[body == i]).mean(0) for i in range(N)]).ravel()  # Newton's method from the real map, the built places brought nearer step by step
    while True:
        for _ in range(60):
            e, g, M = energy(z, True)
            it += 1
            M[0, 0] += 1; M[1, 1] += 1; M[np.arange(2 * N), np.arange(2 * N)] += 1e-9
            q, step = np.linalg.solve(M, g), 1.0
            while (e2 := energy(z - step * q)) > e - 1e-4 * step * (q @ g) and step > 1e-9: step *= .6
            z = z - step * q
            if e - e2 < (1e-7 if done == 1 else 1e-3) * e: break
        if done == 1: break
        while stand(min(1, done + go)) or energy(z) == np.inf:
            go /= 2
            assert go > 1e-3, "the built places do not fit"
        done = min(1, done + go)
    dst = z.reshape(-1, 2)[body] + off
    dst -= dst[0]
    side = lambda p: np.linalg.det(np.stack([p[T[:, 1]] - p[T[:, 0]], p[T[:, 2]] - p[T[:, 0]]], 1))
    assert (side(src) * side(dst) > 0).all(), "the map folds"
    for i, n in enumerate(names[:fixed]):  # and what is to be 1:1 is
        a, b = src[body == i][:9 if i == 0 else None], dst[body == i][:9 if i == 0 else None]
        assert np.abs(np.hypot(*(a - a[0]).T) - np.hypot(*(b - b[0]).T)).max() < 1e-6, n
    print(f"pressed in {it + 1} steps; no triangle of {len(T)} folds; the 1:1 areas are true to scale")
    return src, dst, T


class Warp:
    """SWEREF km -> the game's km; outside the map nan. Load the finished one with Warp(*map["mesh"]) (tools/sweden_map.json)."""
    def __init__(self, src, dst, tri):
        self.src, self.dst, self.tri = np.array(src, float), np.array(dst, float), np.array(tri)
        a, b, c = (self.src[self.tri[:, k]] for k in range(3))
        self.inv, self.c = np.linalg.inv(np.stack([a - c, b - c], 2)), c
        self.tree = STRtree([Polygon(self.src[t]) for t in self.tri])
    def __call__(self, p):
        p, out = np.asarray(p, float).reshape(-1, 2), None
        out = np.full(p.shape, np.nan)
        from shapely import points
        i, t = self.tree.query(points(p), "intersects")
        w = np.einsum("nij,nj->ni", self.inv[t], p[i] - self.c[t])
        out[i] = np.einsum("ni,nij->nj", np.c_[w, 1 - w.sum(1)], self.dst[self.tri[t]])
        return out
    def line(self, l, step=.1):
        q = self(dense(l, step))
        return q[~np.isnan(q).any(1)]


# ---------- which roads, and how they run ----------
def pick(net, X):
    G = collections.defaultdict(list)
    for i, (k, (a, b), l) in enumerate(net):
        L = length(l) * COST[k]
        G[a].append((b, i, L)); G[b].append((a, i, L))
    def way(a, goal):  # the stretches from a to the first junction that is a goal
        q, best = [(0, a)], {a: (0, None, None)}
        while q:
            d, u = heapq.heappop(q)
            if d > best[u][0]: continue
            if goal(u):
                o = []
                while best[u][1] is not None: o.append(best[u][2]); u = best[u][1]
                return o[::-1]
            for v, i, c in G[u]:
                if (v[0] != "P" or goal(v)) and (v not in best or d + c < best[v][0]): best[v] = (d + c, u, i); heapq.heappush(q, (d + c, v))
    par, keep = {}, set()
    def root(a):
        while par.setdefault(a, a) != a: a = par[a]
        return a
    def take(i): keep.add(i); par[root(net[i][1][0])] = root(net[i][1][1])
    N = list(X)
    for a, b in {tuple(sorted((int(t[i]), int(t[i - 1])))) for t in Delaunay(np.array(list(X.values()))).simplices for i in range(3)}:
        if np.hypot(*(X[N[a]] - X[N[b]])) > 330: continue  # neighbours round the outside only
        r = way("P" + N[a], lambda u: u == "P" + N[b])
        assert r is not None, f"no road {N[a]}-{N[b]}"
        for i in r: take(i)
    for i, (k, ab, l) in enumerate(net):  # the rest of the E roads, with what joins them on
        if k != 1 or i in keep: continue
        r = [way(n, lambda u: u in par and root(u) == root("PMoheda")) for n in ab]
        if None in r or min(sum(length(net[j][2]) for j in q) for q in r) > 40: print(f"left out: {length(l):.1f} km of E road that joins nothing"); continue
        for j in {i, *r[0], *(r[1] if length(l) > 5 else [])}: take(j)
    assert len({root(net[i][1][0]) for i in keep}) == 1 and all(root("P" + n) == root("PMoheda") for n in N), "the roads do not all join"
    while ends := collections.Counter(n for i in keep for n in net[i][1]):  # a few hundred metres to nowhere, left of an interchange
        stub = {i for i in keep if length(net[i][2]) < 1 and any(ends[n] == 1 and n[0] != "P" for n in net[i][1])}
        if not stub: break
        keep -= stub
    return keep, way


def crossings(p, *trees):
    a = LineString(p)
    return tuple(sum(len(getattr(g, "geoms", [g])) for i in t.query(a, "intersects") for g in [a.intersection(t.geometries[i])]) for t in trees)


def ease(p, sg):
    if len(p) < 4 or sg < .005: return p
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    n = max(4, int(s[-1] / .02))
    u, k = np.linspace(0, s[-1], n), sg / .02
    p, m = np.c_[np.interp(u, s, p[:, 0]), np.interp(u, s, p[:, 1])], min(n - 1, int(4 * k))
    q, t = gaussian_filter1d(np.vstack([2 * p[0] - p[m:0:-1], p, 2 * p[-1] - p[-2:-m - 2:-1]]), k, axis=0, mode="nearest")[m:m + n], np.linspace(0, 1, n)[:, None]
    return q + (p[0] - q[0]) * (1 - t) + (p[-1] - q[-1]) * t  # a short road's ends slip otherwise, and it must meet the others


def main():
    folder = sys.argv[1]
    download(folder)
    net, drawn = network(folder)
    join(net, drawn)
    f = Warp(*press())
    P = TOWNS | GATES
    X = {n: plane(*c) for n, c in P.items()}
    keep, way = pick(net, X)
    lakes, land = water(folder)
    line = lambda ls: [q for l in ls if len(q := f.line(l)) > 1]
    wet = STRtree([Polygon(l).buffer(0) for l in lakes] + [Polygon(l).exterior for l in land])
    rail, river = line(whole(lines(folder, RAILWAYS, "railway"))), line(whole(lines(folder, RIVERS, "waterway"), (-1,), lambda p: len(wet.query(p, "dwithin", .3)) > 0))
    trees = [STRtree([LineString(l) for l in ls]) for ls in (rail, river)]
    roads, weaker = {}, 0
    lake = STRtree([Polygon(q).buffer(0) for l in lakes if len(q := f.line(np.vstack([l, l[:1]]))) > 3])
    def in_lake(p): return sum(LineString(p).intersection(lake.geometries[j]).length for j in lake.query(LineString(p), "intersects"))  # a bank or a bridge, mostly
    for i in sorted(keep):  # as soft as its class wants, but over the same railways and rivers, and no further out in a lake
        p, k = f.line(net[i][2]), net[i][0]
        was, water_was = crossings(p, *trees), in_lake(p)
        for share in (1, .6, .35, .2, .1, 0):
            roads[i] = ease(p, BEND[k] * share)
            if crossings(roads[i], *trees) == was and in_lake(roads[i]) < water_was + .1: break
        weaker += share < 1
    ends = collections.defaultdict(list)
    for i, r in roads.items(): ends[net[i][1][0]].append(r[0]); ends[net[i][1][1]].append(r[-1])
    assert max(np.ptp(v, axis=0).max() for v in ends.values()) < .001, "a road does not reach its junction"
    print(f"roads: {len(keep)} stretches in one piece, " + ", ".join(f"{CLASS[k]} {sum(length(r) for i, r in roads.items() if net[i][0] == k):.0f}" for k in (1, 2, 3, 4)) + f" km; {weaker} bend less softly to cross what they crossed")
    for a, b in (("Moheda", "Vrigstad"), ("Moheda", "Växjö"), ("Vrigstad", "Jönköping"), ("Växjö", "Kalmar"), ("Göteborg", "Stockholm"), ("Malmö", "Stockholm"), ("Sundsvall", "Östersund"),
                 ("Kiruna", "Abisko"), ("Kiruna", "Nikkaluokta"), ("Moheda", "Abisko")):
        r = way("P" + a, lambda u: u == "P" + b)
        t = sum(length(roads.get(i, f.line(net[i][2]))) / SPEED[net[i][0]] for i in r) * 60
        print(f"  {a}-{b}: {sum(length(net[i][2]) for i in r):.0f} km -> {sum(length(roads.get(i, f.line(net[i][2]))) for i in r):.0f} km, {t // 60:.0f} h {t % 60:.0f} min")
    def short(l, tol): return np.round(rdp(l, tol) if len(l) > 2 else l, 3).tolist()
    out = {"unit": "km east and north of Moheda's middle in the game; mesh: [real SWEREF 99 TM km, the game's km, triangles]",
        "places": {n: f(X[n])[0].round(3).tolist() for n in P}, "true": {n: f.line(np.vstack([q := plane(*np.array(o).T), q[:1]]), 5).round(3).tolist() for n, o in FJALL.items()}, "core": CORE,
        "roads": [[CLASS[net[i][0]], net[i][1], short(roads[i], .005)] for i in sorted(keep)], "rail": [short(l, .01) for l in rail], "rivers": [short(l, .01) for l in river],
        "lakes": [short(f.line(np.vstack([l, l[:1]])), .03) for l in lakes], "land": [short(f.line(np.vstack([l, l[:1]]), 1), .05) for l in land], "mesh": [f.src.round(6).tolist(), f.dst.round(6).tolist(), f.tri.tolist()],
        "attribution": "Roads: NVDB © Trafikverket, CC0. Lakes and coast: Nationella marktäckedata © Naturvårdsverket, CC0. Railways and rivers © OpenStreetMap contributors, ODbL"}
    with open("tools/sweden_map.json", "w") as o: json.dump(out, o, separators=(",", ":"), ensure_ascii=False)
    if len(sys.argv) > 2: draw(out, sys.argv[2])


def draw(D, path):  # the whole country, and Småland close up
    import matplotlib; matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, (a, b) = plt.subplots(1, 2, figsize=(24, 21), gridspec_kw={"width_ratios": [1, 1.25]})
    style = {"E": ("#c8321e", 1.9), "riksväg": ("#e58a35", 1.4), "länsväg": ("#b89a30", 1.1), "small": ("#7d6b52", 1), "street": ("#7d6b52", .7)}
    for ax, big in ((a, 1), (b, 1.7)):
        ax.set_facecolor("#cfe3f1")
        for l in D["land"]: len(l) > 2 and ax.fill(*zip(*l), color="#eef0e6", ec="#8aa", lw=.4)
        for l in D["lakes"]: len(l) > 2 and ax.fill(*zip(*l), color="#8fbbe0", lw=0)
        for l in D["rivers"]: ax.plot(*zip(*l), color="#5b97cf", lw=.8 * big)
        for n, l in D["true"].items(): ax.fill(*zip(*l), color="#8a6fae", alpha=.25, lw=0); ax.annotate(n.replace(": ", ":\n") + "\n1:1", np.mean(l, 0), ha="center", va="center", fontsize=10, color="#4d3470", clip_on=True)
        for l in D["rail"]: ax.plot(*zip(*l), color="#333", lw=.7 * big, ls=(0, (5, 2)))
        for k, _, l in D["roads"]: ax.plot(*zip(*l), color=style[k][0], lw=style[k][1] * big)
        for n, c in D["places"].items(): ax.plot(*c, "ko", ms=3 * big); ax.annotate(n, c, xytext=(4, 4), textcoords="offset points", fontsize=8 * big, clip_on=True); ax.add_patch(plt.Circle(c, D["core"], fill=False, lw=.5, ls=":"))
        ax.set_aspect("equal"); ax.set_xlabel("km in the game")
    q = np.vstack([l for l in D["land"] if l])
    a.set_xlim(q[:, 0].min() - 4, q[:, 0].max() + 4); a.set_ylim(q[:, 1].min() - 4, q[:, 1].max() + 4)
    x, y = D["places"]["Vrigstad"]
    b.set_xlim(x - 42, x + 45); b.set_ylim(y - 52, y + 44)
    fig.tight_layout(); fig.savefig(path, dpi=80)


if __name__ == "__main__": main()
