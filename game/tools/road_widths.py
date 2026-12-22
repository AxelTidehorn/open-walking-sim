"""Road facts from Trafikverket's national road database (NVDB, open WMS) into data/<area>.json, none of which OpenStreetMap has:
  eighth field   the width in metres (layer Vagbredd; 0 = NVDB does not know, the class width holds) (generator.gd width())
  ninth field    vehicles a day (ADT_total). Counted on the state's roads, so 0 also means a municipal or private road
  tenth field    1 where delineator posts (Kantstolpe) stand along more than half of it
The last two are left out when both are 0. Only through roads (MAIN) are asked for them.

Usage (from game/): python3 tools/road_widths.py [--traffic] vrigstad [moheda bracke ...]   (needs numpy). --traffic keeps the widths and
reads only the last two. build_world.py runs it all for every new build.
"""
import concurrent.futures, http.client, json, math, re, statistics, sys, time, urllib.parse, urllib.request
import lantmateriet as lm

WMS = "https://geo-netinfo.trafikverket.se/MapService/wms.axd/NetInfo_1_10"
CARS = ("trunk", "primary", "secondary", "tertiary", "unclassified", "residential", "living_street", "service")
MAIN = CARS[:5]
STEP = 25.0  # a sample along the road every this many metres
NEAR = 6.0  # NVDB's line and OSM's may lie this far apart
FLOOR = {"trunk": 5.5, "primary": 5.5, "secondary": 5.0, "tertiary": 5.0, "service": 2.5}  # narrower is a cycle path running beside it


def segments(N, E, layer="Vagbredd", field="Bredd"):
    """NVDB's stretches of a layer round a point: [(value, [(n, e), ...])]; without a field the value is 1."""
    q = dict(service="WMS", version="1.1.1", request="GetFeatureInfo", layers=layer, query_layers=layer, styles="",
             srs="EPSG:3006", bbox=f"{E - 40},{N - 40},{E + 40},{N + 40}", width=40, height=40, x=20, y=20, feature_count=20,
             info_format="application/vnd.ogc.gml")
    req = urllib.request.Request(WMS + "?" + urllib.parse.urlencode(q), headers={"User-Agent": "somewhere-dev"})
    for k in range(7):
        try:
            with urllib.request.urlopen(req, timeout=60) as r: xml = r.read().decode("utf-8", "replace")
            break
        except (OSError, http.client.HTTPException):  # the server drops a connection now and then
            if k == 6: raise
            time.sleep(2 ** k)
    assert "FeatureCollection" in xml, xml[:300]
    out = []
    for part in xml.split("<gml:featureMember>")[1:]:
        w, line = re.search(rf"<cab:{field}>([\d.]+)<", part) if field else True, re.search(r"<gml:posList>([\d. ]+)<", part)
        if w and line:
            v = [float(s) for s in line.group(1).split()]
            out.append((float(w.group(1)) if field else 1.0, list(zip(v[::2], v[1::2]))))
    return out


def match(p, d, segs, floor=0.0):
    """The width of the stretch nearest p that runs roughly along direction d, or None."""
    best = (NEAR, None)
    for w, line in segs:
        if w < floor: continue
        for a, b in zip(line, line[1:]):
            u = (b[0] - a[0], b[1] - a[1])
            l2 = u[0] ** 2 + u[1] ** 2
            if l2 == 0 or abs(u[0] * d[0] + u[1] * d[1]) < .8 * math.sqrt(l2): continue  # a crossing street
            t = max(0.0, min(1.0, ((p[0] - a[0]) * u[0] + (p[1] - a[1]) * u[1]) / l2))
            dist = math.hypot(p[0] - a[0] - u[0] * t, p[1] - a[1] - u[1] * t)
            if dist < best[0]: best = (dist, w)
    return best[1]


def along(points, step):
    """[(point, direction)] every step metres of a road given as SWEREF (n, e) points, at least one per piece"""
    samples = []
    for a, b in zip(points, points[1:]):
        l = math.dist(a, b)
        if l < 1: continue
        d = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
        for i in range(max(1, round(l / step))):
            t = (i + .5) / max(1, round(l / step))
            p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            samples.append((p, d))
    return samples


def width(points, floor):
    """The median NVDB width along a road, or 0."""
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        found = [w for w in pool.map(lambda s: match(s[0], s[1], segments(*s[0]), floor), along(points, STEP)) if w]
    return round(statistics.median(found), 1) if found else 0


def traffic(points):
    """(vehicles a day, 1 if posts line it) from up to five places along a road"""
    S = along(points, STEP)
    S = S[len(S) // 10::max(1, len(S) // 5)][:5]
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        adt = [w for w in pool.map(lambda s: match(s[0], s[1], segments(*s[0], "ADT_total", "ADT_samtliga_fordon")), S) if w]
        if not adt: return 0, 0  # posts stand on the state's roads
        posts = [w for w in pool.map(lambda s: match(s[0], s[1], segments(*s[0], "Kantstolpe", None)), S) if w]
    return (round(statistics.median(adt)) if len(adt) * 2 > len(S) else 0), int(len(posts) * 2 > len(S))


def by_tunnel(line, tunnels, reach=15.0):
    """Whether a road comes within reach of an underpass (sampled every metre; crossing over it counts)."""
    if not tunnels: return False
    def metres(l):
        for a, b in zip(l, l[1:]):
            n = max(1, int(math.dist(a, b)))
            for i in range(n + 1): yield (a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n)
    under = [p for t in tunnels for p in metres(t)]
    return any(math.dist(p, q) < reach for p in metres(line) for q in under)


def add(D, widths=True):
    """Put the facts on a place's roads, in place (build_world.py, and apply() for data already built)."""
    A = D["area"]
    ky, kx = 110540, 111320 * math.cos(math.radians(A["lat"]))  # build_world.py's local metres
    ox, oz = A.get("origin", [0, 0])
    done = total = counted = posted = 0
    tunnels = [r[1] for r in D["r"] if r[3] == "tunnel"]
    for r in D["r"]:
        if r[0] not in CARS or r[3] == "tunnel": continue
        total += 1
        if by_tunnel(r[1], tunnels):  # the underpass is shaped for the class width (terrain.gd): so are the roads over and into it
            del r[7:]
            continue
        line = [tuple(map(float, lm.sweref(A["lat"] - (z + oz) / ky, A["lon"] + (x + ox) / kx))) for x, z in r[1]]
        w = width(line, FLOOR.get(r[0], 3.0)) if widths else (r[7:8] or [0])[0]
        adt, posts = traffic(line) if r[0] in MAIN else (0, 0)
        del r[7:]
        r += [w, adt, posts] if adt else [w] if w else []
        done += w > 0
        counted += adt > 0
        posted += posts
    if "NVDB" not in D["attribution"]: D["attribution"] += "; road widths and traffic: NVDB, Trafikverket"
    sys.stderr.write(f"{A['name']}: {done} of {total} car roads have an NVDB width, {counted} a traffic count, {posted} posts\n")


def apply(area, widths):
    path = f"data/{area}.json"
    D = json.load(open(path))
    add(D, widths)
    json.dump(D, open(path, "w"), separators=(",", ":"))


if __name__ == "__main__":
    road = [(5.0, [(0, 0), (100, 0)]), (9.0, [(50, -20), (50, 20)])]  # self-check: the street along the way, not the one crossing it
    assert match((50, 2), (1, 0), road, 6.0) is None and match((50, 2), (1, 0), road) == 5.0 and match((50, 30), (1, 0), road) is None
    for area in sys.argv[1:]:
        if area != "--traffic": apply(area, "--traffic" not in sys.argv)
