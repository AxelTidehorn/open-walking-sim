"""Road facts from Trafikverket's national road database (NVDB, open WMS) into data/<area>.json, none of which OpenStreetMap has:
  eighth field   the width in metres (layer Vagbredd; 0 = NVDB does not know, the class width holds) (generator.gd width())
  ninth field    vehicles a day (ADT_total). Counted on the state's roads, so 0 also means a municipal or private road
  tenth field    1 where delineator posts (Kantstolpe) stand along more than half of it
The last two are left out when both are 0. Only through roads (MAIN) are asked for them.
  sixth field    the speed limit most of the road has (Hastighetsgrans), in place of OSM's, which is years old in places; 0 where NVDB has none; service roads are not asked for
and, at the top level, "limits": [x, z, before, after] where the limit changes along a road, before and after in the road's own direction.

Usage (from game/): python3 tools/road_widths.py [--traffic | --limits | --fill] vrigstad [moheda bracke ...]   (needs numpy). --traffic keeps the widths and
reads only the last two, --limits reads only the limits, --fill reads nothing and only fills the gaps in the widths. build_world.py runs it all for every new build.
"""
import concurrent.futures, http.client, json, math, re, statistics, sys, time, urllib.parse, urllib.request
import lantmateriet as lm

WMS = "https://geo-netinfo.trafikverket.se/MapService/wms.axd/NetInfo_1_10"
CARS = ("motorway", "trunk", "primary", "secondary", "tertiary", "unclassified", "motorway_link", "trunk_link", "primary_link", "secondary_link", "tertiary_link", "residential", "living_street", "service")
MAIN = CARS[:6]
STEP = 25.0  # a sample along the road every this many metres
NEAR = 6.0  # NVDB's line and OSM's may lie this far apart
FLOOR = {"motorway": 6.5, "trunk": 5.5, "primary": 5.5, "secondary": 5.0, "tertiary": 5.0, "service": 2.5}  # narrower is a cycle path running beside it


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


def limit(p, d):
    v = match(p, d, segments(*p, "Hastighetsgrans", "Hogsta_tillatna_hastighet"))
    return int(v) if v and v >= 20 else 0  # 5 is walking pace: another sign


def runs(v):
    """[value, first, last] of each stretch of samples; unknown ones (0) go with what is round them, and one odd sample between two alike is a crossing road's"""
    out = []
    for i, x in enumerate(v):
        if not x: continue
        if out and out[-1][0] == x: out[-1][2] = i
        else: out.append([x, i, i])
    i = 1
    while i < len(out) - 1:
        if out[i][1] == out[i][2] and out[i - 1][0] == out[i + 1][0]: out[i - 1:i + 2] = [[out[i - 1][0], out[i - 1][1], out[i + 1][2]]]
        else: i += 1
    return out


def limits(points):
    """(the limit most of a road has or 0, [(point, before, after)] where it changes, found to within a few metres)"""
    S = along(points, 40.0)
    with concurrent.futures.ThreadPoolExecutor(6) as pool: v = list(pool.map(lambda s: limit(*s), S))
    if sum(x > 0 for x in v) * 2 <= len(v): return 0, []
    R = runs(v)
    changes = []
    for a, b in zip(R, R[1:]):
        lo, hi = S[a[2]], S[b[1]]
        path = [lo[0]] + [p for p in points if ahead(points, lo[0]) < ahead(points, p) < ahead(points, hi[0])] + [hi[0]]
        fine = along(path, 5.0)
        i, j = 0, len(fine) - 1
        while j - i > 1:
            m = (i + j) // 2
            if limit(*fine[m]) == b[0]: j = m
            else: i = m
        changes.append((fine[j][0], a[0], b[0]))
    long = {}
    for x, i, j in R: long[x] = long.get(x, 0) + j - i + 1
    return max(long, key=long.get), changes


def ahead(points, p):
    """How far along the road p lies"""
    best, arc = (math.inf, 0.0), 0.0
    for a, b in zip(points, points[1:]):
        l = math.dist(a, b)
        t = max(0.0, min(1.0, ((p[0] - a[0]) * (b[0] - a[0]) + (p[1] - a[1]) * (b[1] - a[1])) / max(l * l, 1e-9)))
        best = min(best, (math.dist(p, (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)), arc + l * t))
        arc += l
    return best[1]


def place_ll(A):
    """Local metres -> lat, lon, for a place's data (its "area")."""
    ky, kx = 110540, 111320 * math.cos(math.radians(A["lat"]))
    ox, oz = A.get("origin", [0, 0])
    a, b = A.get("lean", [0, 0])  # road_seams.py PRESSED: how much further, and further south, the real country goes for each metre east
    return lambda x, z: (A["lat"] - (z + b * x + oz) / ky, A["lon"] + (x + a * x + ox) / kx)


def several(ask, roads):  # {id of the road: what was asked}, four roads at a time: a city has a thousand
    with concurrent.futures.ThreadPoolExecutor(4) as pool: return dict(zip(map(id, roads), pool.map(ask, roads)))


def add_limits(D):
    A = D["area"]
    ll = place_ll(A)
    D["limits"] = []
    known, unknown = 0, []
    found = several(lambda r: limits([tuple(map(float, lm.sweref(*ll(x, z)))) for x, z in r[1]]), [r for r in D["r"] if r[0] in CARS[:-1] and r[3] != "tunnel"])
    for r in D["r"]:
        if r[0] not in CARS[:-1] or r[3] == "tunnel": continue
        local = [tuple(p) for p in r[1]]
        line = [tuple(map(float, lm.sweref(*ll(x, z)))) for x, z in local]
        v, changes = found[id(r)]
        if not v:
            unknown.append(r)
            continue
        known += 1
        r[5] = v
        whole, here = (sum(map(math.dist, q, q[1:])) for q in (line, local))  # not ahead() to the last point: a road that closes on itself has it at its start
        for p, before, after in changes:  # back to local metres by its share of the road's length
            left = ahead(line, p) / whole * here
            for a, b in zip(local, local[1:]):
                l = math.dist(a, b)
                if left <= l: break
                left -= l
            t = min(left / max(l, 1e-9), 1.0)
            D["limits"].append([round(a[0] + (b[0] - a[0]) * t, 1), round(a[1] + (b[1] - a[1]) * t, 1), before, after])
    if known:  # else NVDB does not cover the place at all, and OSM's hold
        for r in unknown: r[5] = 0
    for old in ("road widths: NVDB", "road widths and traffic: NVDB"): D["attribution"] = D["attribution"].replace(old, "road widths, traffic and speed limits: NVDB")
    sys.stderr.write(f"{A['name']}: {known} roads have an NVDB limit, which changes along the way in {len(D['limits'])} places\n")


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
    ll = place_ll(A)
    done = total = counted = posted = 0
    tunnels = [r[1] for r in D["r"] if r[3] == "tunnel"]
    def ask(r):
        line = [tuple(map(float, lm.sweref(*ll(x, z)))) for x, z in r[1]]
        return width(line, FLOOR.get(r[0], 3.0)) if widths else (r[7:8] or [0])[0], *(traffic(line) if r[0] in MAIN else (0, 0))
    found = several(ask, [r for r in D["r"] if r[0] in CARS and r[3] != "tunnel"])
    for r in D["r"]:
        if r[0] not in CARS or r[3] == "tunnel": continue
        total += 1
        if by_tunnel(r[1], tunnels):  # the underpass is shaped for the class width (terrain.gd): so are the roads over and into it
            r[7:] = [0, 0, 0, *r[10:]] if len(r) > 10 else []
            continue
        w, adt, posts = found[id(r)]
        r[7:] = [w, adt, posts, *r[10:]] if len(r) > 10 else [w, adt, posts] if adt else [w] if w else []  # after them what else is known: the map editor's word, one way
        done += w > 0
        counted += adt > 0
        posted += posts
    if "NVDB" not in D["attribution"]: D["attribution"] += "; road widths and traffic: NVDB, Trafikverket"
    sys.stderr.write(f"{A['name']}: {done} of {total} car roads have an NVDB width, {counted} a traffic count, {posted} posts\n")
    if widths:
        fill(D)
        add_limits(D)


def fill(D):
    """A stretch of main road without an NVDB width takes that of the stretch it goes on from, and between two that differ it narrows bit by bit; else the class width makes the road jump wider and narrower. Returns how many did."""
    main = [r for r in D["r"] if r[0] in MAIN[:4] and r[3] != "tunnel"]
    tunnels = [r[1] for r in D["r"] if r[3] == "tunnel"]
    ends, n = {}, 0
    for r in D["r"]:
        if r[0] in CARS:
            for p in (r[1][0], r[1][-1]): ends.setdefault(tuple(p), []).append(r)
    one = lambda r: len(r) > 11 and r[11] > 0
    todo, more = [r for r in main if not (len(r) > 7 and r[7]) and not by_tunnel(r[1], tunnels)], True  # those by a tunnel go by the class width, see add()
    while more:
        now = []
        for r in todo:
            on = [next((o[7] for o in ends[tuple(p)] if len(ends[tuple(p)]) == 2 and o is not r and o[0] == r[0] and one(o) == one(r) and len(o) > 7 and o[7]), 0) for p in (r[1][0], r[1][-1])]
            if any(on): now.append((r, on[0] or on[1], on[1] or on[0]))
        for r, a, b in now:
            P, k = r[1], min(len(r[1]) - 1, math.ceil(abs(a - b) / .3) or 1)  # in steps of 15 cm a side, which no one sees
            at = [round(i * (len(P) - 1) / k) for i in range(k + 1)]
            bits = [[r[0], P[i:j + 1], *r[2:7], round(a + (b - a) * (m + .5) / k, 1), *r[8:]] for m, (i, j) in enumerate(zip(at, at[1:]))]
            D["r"] += bits[1:]
            r[:] = bits[0]
            ends[tuple(P[-1])] = [bits[-1] if o is r else o for o in ends[tuple(P[-1])]]
        todo, n, more = [r for r in todo if not (len(r) > 7 and r[7])], n + len(now), now
    return n


def apply(area, mode):
    path = f"data/{area}.json"
    D = json.load(open(path))
    if mode == "--limits": add_limits(D)
    elif mode == "--fill": sys.stderr.write(f"{area}: {fill(D)} main roads took the width of the one they go on from\n")
    else: add(D, mode != "--traffic")
    json.dump(D, open(path, "w"), separators=(",", ":"))


if __name__ == "__main__":
    road = [(5.0, [(0, 0), (100, 0)]), (9.0, [(50, -20), (50, 20)])]  # self-check: the street along the way, not the one crossing it
    assert match((50, 2), (1, 0), road, 6.0) is None and match((50, 2), (1, 0), road) == 5.0 and match((50, 30), (1, 0), road) is None
    assert runs([40, 40, 0, 40, 70, 70]) == [[40, 0, 3], [70, 4, 5]] and runs([90, 90, 60, 90]) == [[90, 0, 3]] and runs([40, 70]) == [[40, 0, 0], [70, 1, 1]]
    assert ahead([(0, 0), (10, 0), (10, 10)], (11, 4)) == 14.0
    end = lambda x, *w: ["trunk", [[x, 0], [x + 100, 0]], "paved", "", "", 90, 0, *w]
    D = {"r": [end(200), end(100), end(0, 8.2), ["service", [[300, 0], [300, 50]], "", "", "", 0, 0], end(300)]}
    assert fill(D) == 2 and [r[7:] for r in D["r"]] == [[8.2], [8.2], [8.2], [], []], D  # not past the side road
    D = {"r": [end(0, 6.0), ["trunk", [[x, 0] for x in range(100, 201, 20)], "paved", "", "", 90, 0], end(200, 7.2)]}
    assert fill(D) == 1
    R = sorted(D["r"], key=lambda r: r[1][0][0])
    assert all(a[1][-1] == b[1][0] and 0 <= b[7] - a[7] < .35 for a, b in zip(R, R[1:])) and [R[0][7], R[-1][7]] == [6.0, 7.2], R
    mode = next((a for a in sys.argv[1:] if a.startswith("--")), "")
    for area in sys.argv[1:]:
        if not area.startswith("--"): apply(area, mode)
