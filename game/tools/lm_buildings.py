"""What each building is, from Lantmäteriet's Byggnader (CC-BY-4.0, a GeoPackage per municipality): OSM calls nearly all of them "yes".
Finds the municipalities that touch the area in the open STAC catalogue and reads their files from dl1.lantmateriet.se (the same Geotorget login as
the heights, with the product ordered). Only the purpose is taken: the footprints stay OSM's. Needs numpy.
"""
import collections, io, json, math, os, sqlite3, struct, tempfile, time, urllib.error, urllib.request, zipfile
import lantmateriet as lm

STAC = "https://api.lantmateriet.se/stac-vektor/v1/search?collections=byggnader&bbox="
# the purpose (andamal1) -> the code written as a building row's fourth value
CODE = {"Bostad;Småhus friliggande": "villa", "Bostad;Småhus med flera lägenheter": "villa", "Bostad;Småhus kedjehus": "linked", "Bostad;Småhus radhus": "row",
        "Bostad;Flerfamiljshus": "flats", "Komplementbyggnad": "shed", "Ekonomibyggnad": "farm"}
GROUP = {"Industri": "industry", "Verksamhet": "business", "Samhällsfunktion": "public"}


def load(url):
    for k in range(6):  # dl1 answers an odd request with 403 even with a valid login
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "somewhere-dev"}), timeout=120) as r: return r.read()
        except urllib.error.HTTPError as e:
            if e.code not in (403, 429, 500, 502, 503) or k == 5: raise
            time.sleep(.5 * 2 ** k)


def rings(b):
    """The outer rings of a GeoPackage (multi)polygon: a header, an envelope, then WKB."""
    def geom(o):
        e = "<" if b[o] else ">"
        t, n = struct.unpack_from(e + "II", b, o + 1)
        o += 9
        dim = {0: 2, 1: 3, 2: 3, 3: 4}[t // 1000]
        out = []
        assert t % 1000 in (3, 6), f"expected a polygon, not WKB type {t}"
        for i in range(n):
            if t % 1000 == 6:
                r, o = geom(o)
                out += r
            else:
                m = struct.unpack_from(e + "I", b, o)[0]
                a = struct.unpack_from(e + "%dd" % (m * dim), b, o + 4)
                o += 4 + 8 * m * dim
                if i == 0: out.append([(a[k * dim], a[k * dim + 1]) for k in range(m)])
        return out, o
    assert b[:2] == b"GP"
    return geom(8 + (0, 32, 48, 48, 64)[(b[3] >> 1) & 7])[0]


def area(p): return abs(sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in range(len(p)))) / 2
def centre(p): return sum(q[0] for q in p[:-1]) / (len(p) - 1), sum(q[1] for q in p[:-1]) / (len(p) - 1)  # closed ring


def inside(x, y, p):
    r = False
    for i in range(len(p)):
        (a, b), (c, d) = p[i - 1], p[i]
        if (b > y) != (d > y) and x < (c - a) * (y - b) / (d - b) + a: r = not r
    return r


def read(ll, half):
    """[(code, ring in SWEREF99 TM (east, north), area, centre)] within the square"""
    (la0, lo0), (la1, lo1) = ll(-half, half), ll(half, -half)
    items = json.loads(load(f"{STAC}{lo0:.5f},{la0:.5f},{lo1:.5f},{la1:.5f}"))["features"]
    n0, e0 = map(float, lm.sweref(*ll(0, 0)))
    out = []
    for it in items:
        z = zipfile.ZipFile(io.BytesIO(load(it["assets"]["data"]["href"])))
        with tempfile.TemporaryDirectory() as d:
            path = z.extract(next(n for n in z.namelist() if n.endswith(".gpkg")), d)
            db = sqlite3.connect(path)
            for g, a in db.execute("select geometri, andamal1 from byggnad"):
                r = max(rings(g), key=area)
                e, n = centre(r)
                a = (a or "").rstrip(";")
                if max(abs(e - e0), abs(n - n0)) < half * 1.1: out.append((CODE.get(a) or GROUP.get(a.split(";")[0], ""), r, area(r), (e, n)))
            db.close()
    return out


def tag(rows, ll, half):
    """Writes each row's code as its fourth value; returns what to say about it."""
    L = read(ll, half)
    grid = collections.defaultdict(list)
    for l in L: grid[int(l[3][0] // 50), int(l[3][1] // 50)].append(l)
    near = lambda e, n: (l for i in (-1, 0, 1) for j in (-1, 0, 1) for l in grid.get((int(e // 50) + i, int(n // 50) + j), ()))
    P = []
    for b in rows:
        r = [tuple(map(float, lm.sweref(*ll(x, z))))[::-1] for x, z in b[1]]
        P.append((r, area(r), centre(r)))
    # OSM may be traced from imagery that lies off (Moheda, some 12 m): the shift that most buildings of like size agree on
    votes = collections.defaultdict(list)
    for r, A, (e, n) in P:
        for l in near(e, n):
            de, dn = l[3][0] - e, l[3][1] - n
            if max(abs(de), abs(dn)) < 30 and A > 0 and abs(math.log(max(l[2], 1) / A)) < .12: votes[round(de / 4), round(dn / 4)].append((de, dn))
    around = lambda k: [v for i in (-1, 0, 1) for j in (-1, 0, 1) for v in votes.get((k[0] + i, k[1] + j), ())]
    best = around(max(list(votes), key=lambda k: len(around(k))))
    se, sn = (sorted(v[i] for v in best)[len(best) // 2] for i in (0, 1))
    seen, count = set(), collections.Counter()
    for b, (r, A, (e, n)) in zip(rows, P):
        e, n = e + se, n + sn
        r = [(x + se, y + sn) for x, y in r]
        hits = [l for l in near(e, n) if inside(e, n, l[1]) or inside(*l[3], r)]
        del b[3:]
        if not hits: count["unknown"] += 1; continue
        l = min(hits, key=lambda l: abs(math.log(max(l[2], 1) / max(A, 1))))
        seen.add(id(l))
        count[l[0] or "other"] += 1
        if l[0]: b.append(l[0])
        if l[0] == "industry" and b[0] == "yes" and A >= 250: b[0] = "industrial"  # as build_world.py makes of a big one on industrial land
    rest = collections.Counter(l[0] or "other" for l in L if id(l) not in seen and max(abs(l[3][0] - lm.sweref(*ll(0, 0))[1]), abs(l[3][1] - lm.sweref(*ll(0, 0))[0])) < half)
    return f"Byggnader: OSM shifted by {-se:.1f} m east, {-sn:.1f} m north of it; {dict(count.most_common())}; not in OSM: {dict(rest.most_common())}"
