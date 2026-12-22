"""Road widths from Trafikverket's national road database (NVDB, layer Vagbredd, open WMS) into data/<area>.json: each car road gets
its width in metres as an eighth field (generator.gd width()). OpenStreetMap has almost none. A road NVDB does not know keeps the class width.

Usage (from game/): python3 tools/road_widths.py vrigstad [moheda bracke ...]   (needs numpy). build_world.py runs it for every new build.
"""
import http.client, json, math, re, statistics, sys, time, urllib.parse, urllib.request
import lantmateriet as lm

WMS = "https://geo-netinfo.trafikverket.se/MapService/wms.axd/NetInfo_1_10"
CARS = ("trunk", "primary", "secondary", "tertiary", "unclassified", "residential", "living_street", "service")
STEP = 25.0  # a sample along the road every this many metres
NEAR = 6.0  # NVDB's line and OSM's may lie this far apart


def segments(N, E):
    """NVDB's width stretches round a point: [(width, [(n, e), ...])]."""
    q = dict(service="WMS", version="1.1.1", request="GetFeatureInfo", layers="Vagbredd", query_layers="Vagbredd", styles="",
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
        w, line = re.search(r"<cab:Bredd>([\d.]+)<", part), re.search(r"<gml:posList>([\d. ]+)<", part)
        if w and line:
            v = [float(s) for s in line.group(1).split()]
            out.append((float(w.group(1)), list(zip(v[::2], v[1::2]))))
    return out


def match(p, d, segs):
    """The width of the stretch nearest p that runs roughly along direction d, or None."""
    best = (NEAR, None)
    for w, line in segs:
        for a, b in zip(line, line[1:]):
            u = (b[0] - a[0], b[1] - a[1])
            l2 = u[0] ** 2 + u[1] ** 2
            if l2 == 0 or abs(u[0] * d[0] + u[1] * d[1]) < .8 * math.sqrt(l2): continue  # a crossing street
            t = max(0.0, min(1.0, ((p[0] - a[0]) * u[0] + (p[1] - a[1]) * u[1]) / l2))
            dist = math.hypot(p[0] - a[0] - u[0] * t, p[1] - a[1] - u[1] * t)
            if dist < best[0]: best = (dist, w)
    return best[1]


def width(points):
    """The median NVDB width along a road given as SWEREF (n, e) points, or 0."""
    found = []
    for a, b in zip(points, points[1:]):
        l = math.dist(a, b)
        if l < 1: continue
        d = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
        for i in range(max(1, round(l / STEP))):
            t = (i + .5) / max(1, round(l / STEP))
            p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            w = match(p, d, segments(*p))
            if w: found.append(w)
    return round(statistics.median(found), 1) if found else 0


def add(D):
    """Put the widths on a place's roads, in place (build_world.py, and apply() for data already built)."""
    A = D["area"]
    ky, kx = 110540, 111320 * math.cos(math.radians(A["lat"]))  # build_world.py's local metres
    ox, oz = A.get("origin", [0, 0])
    done = total = 0
    for r in D["r"]:
        if r[0] not in CARS or r[3] == "tunnel": continue
        total += 1
        w = width([tuple(map(float, lm.sweref(A["lat"] - (z + oz) / ky, A["lon"] + (x + ox) / kx))) for x, z in r[1]])
        del r[7:]
        if w:
            r.append(w)
            done += 1
    if "NVDB" not in D["attribution"]: D["attribution"] += "; road widths: NVDB, Trafikverket"
    sys.stderr.write(f"{A['name']}: {done} of {total} car roads have an NVDB width\n")


def apply(area):
    path = f"data/{area}.json"
    D = json.load(open(path))
    add(D)
    json.dump(D, open(path, "w"), separators=(",", ":"))


if __name__ == "__main__":
    road = [(5.0, [(0, 0), (100, 0)]), (9.0, [(50, -20), (50, 20)])]  # self-check: the street along the way, not the one crossing it
    assert match((50, 2), (1, 0), road) == 5.0 and match((50, 30), (1, 0), road) is None
    for area in sys.argv[1:]: apply(area)
