"""What each building is, from Lantmäteriet's Byggnader (CC-BY-4.0, a GeoPackage per municipality): OSM calls nearly all of them "yes".
Finds the municipalities that touch the area in the open STAC catalogue and reads their files from dl1.lantmateriet.se (the same Geotorget login as
the heights, with the product ordered). OSM's footprints stay and get their purpose; where OSM lies off they are moved (lm_align.py), and the buildings it lacks are added. Needs numpy.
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


def flat_fit(ll, half):
    """SWEREF99 TM (east, north) -> the place's local metres, exact to a centimetre over a place"""
    import numpy as np
    n0, e0 = map(float, lm.sweref(*ll(0, 0)))
    row = lambda e, n: (1, e - e0, n - n0, (e - e0) ** 2 / 1e3, (e - e0) * (n - n0) / 1e3, (n - n0) ** 2 / 1e3)
    P = [(x, z) for x in range(-half, half + 1, half // 5) for z in range(-half, half + 1, half // 5)]
    M = np.linalg.lstsq(np.array([row(*map(float, lm.sweref(*ll(x, z))[::-1])) for x, z in P]), np.array(P, float), rcond=None)[0]
    return lambda e, n: tuple(float(v) for v in np.array(row(e, n)) @ M)


def simple(p):
    """A closed ring without the corners that bend it less than 25 cm, to the decimetre"""
    q = [tuple(v) for v in p[:-1]]
    while len(q) > 4:
        dev = []
        for i in range(len(q)):
            (ax, ay), (bx, by), (cx, cy) = q[i - 1], q[i], q[(i + 1) % len(q)]
            dev.append(abs((bx - ax) * (cy - ay) - (by - ay) * (cx - ax)) / max(math.hypot(cx - ax, cy - ay), .01))
        k = min(range(len(q)), key=dev.__getitem__)
        if dev[k] > .25: break
        del q[k]
    return [[round(x, 1), round(y, 1)] for x, y in q + q[:1]]


def covered(p, others):
    """the share of ring p that lies in the other rings"""
    xs, ys = [q[0] for q in p], [q[1] for q in p]
    n = hit = 0
    for i in range(8):
        for j in range(8):
            q = (min(xs) + (i + .5) / 8 * (max(xs) - min(xs)), min(ys) + (j + .5) / 8 * (max(ys) - min(ys)))
            if inside(*q, p): n += 1; hit += any(inside(*q, o) for o in others)
    return hit / max(n, 1)


def lies_off(P, near, shift):
    """Which of P = [(ring, area, centre)] lie off by the shift. OSM was traced a neighbourhood at a time, so part of a place can be true (Moheda's
    middle: its houses once went into each other and out in the street with the rest). Each is laid where it is and where the shift puts it, over the true houses; those within 80 m weigh in."""
    ev = []
    for r, A, (e, n) in P:
        at = [covered([(x + a, y + b) for x, y in r], [l[1] for l in near(e + a, n + b)]) for a, b in ((0, 0), shift)]
        ev.append(at[1] - at[0])
    out = []
    for k, (_, _, c) in enumerate(P):
        side, weight = 0.0, .5
        for m, (_, _, d) in enumerate(P):
            w = 1 - math.dist(c, d) / 80
            if m != k and w > 0: side += w * ev[m]; weight += w
        out.append(ev[k] + side / weight > 0)
    return out


def tag(out, ll, half):
    """Writes each building's code as its row's fourth value, puts right what OSM drew off its place, and adds the buildings OSM lacks (at the end,
    so the others keep their order). Returns what to say about it. Run again it moves and adds nothing."""
    rows = out["b"]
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
    best = around(max(list(votes), key=lambda k: len(around(k)))) if votes else [(0.0, 0.0)]  # out in the country OSM may have no houses at all
    se, sn = (sorted(v[i] for v in best)[len(best) // 2] for i in (0, 1))
    off = math.hypot(se, sn) > 5  # less is a hand-drawn map's own error: then nothing moves
    if not off: se = sn = 0.0
    local = flat_fit(ll, half)
    lies = lies_off(P, near, (se, sn)) if off else [False] * len(P)
    seen, count, moves, true, doubt = set(), collections.Counter(), [], {}, []  # true: row -> Lantmäteriet's outline instead; doubt: rows it does not know
    for b, (r, A, (e, n)), yes in zip(rows, P, lies):
        me, mn = (se, sn) if yes else (0.0, 0.0)
        e, n = e + me, n + mn
        r = [(x + me, y + mn) for x, y in r]
        hits = [l for l in near(e, n) if (inside(e, n, l[1]) or inside(*l[3], r)) and not (off and id(l) in seen)]
        del b[3:]
        de, dn = me, mn
        if hits:
            l = min(hits, key=lambda l: abs(math.log(max(l[2], 1) / max(A, 1))))
            seen.add(id(l))
            if l[0]: b.append(l[0])
            if l[0] == "industry" and b[0] == "yes" and A >= 250: b[0] = "industrial"  # as build_world.py makes of a big one on industrial land
            if abs(math.log(max(l[2], 1) / max(A, 1))) < .2: de, dn = de + l[3][0] - e, dn + l[3][1] - n  # the same outline: its own place, not the average one
            elif off: true[len(moves)] = simple([local(*q) for q in l[1]])  # another outline: OSM's is as rough as its place here
        else: doubt.append(b)
        count[(l[0] or "other") if hits else "unknown"] += 1
        moves.append((de, -dn))
    said = f"{dict(count.most_common())}"
    import lm_align
    if off:
        at = [(centre(b[1]), b[1]) for b in rows]
        for key, i in (("poi", 2), ("towers", 1)):  # what stands in or by a building goes with it
            for q in out[key]:
                k = min(range(len(at)), key=lambda k: 0 if inside(q[i], q[i + 1], at[k][1]) else math.dist(q[i:i + 2], at[k][0]))
                if inside(q[i], q[i + 1], at[k][1]) or math.dist(q[i:i + 2], at[k][0]) < 20: q[i], q[i + 1] = round(q[i] + moves[k][0], 1), round(q[i + 1] + moves[k][1], 1)
        for k, (b, (dx, dz)) in enumerate(zip(rows, moves)): b[1] = true.get(k) or [[round(x + dx, 1), round(z + dz, 1)] for x, z in b[1]]
        moved = lm_align.roads(out["r"], (se, -sn), [[local(*p) for p in l[1]] for l in L], out["rail"], ll, half)
        said += f"; OSM lay {-se:.1f} m east and {-sn:.1f} m north of its place: {sum(lies)} of {len(rows)} buildings and {len(moved)} of {len(out['r'])} roads moved"
    cells = collections.defaultdict(list)
    def keep(p):
        for i in range(int(min(q[0] for q in p) // 40), int(max(q[0] for q in p) // 40) + 1):
            for j in range(int(min(q[1] for q in p) // 40), int(max(q[1] for q in p) // 40) + 1): cells[i, j].append(p)
    beside = lambda c: [o for i in (-1, 0, 1) for j in (-1, 0, 1) for o in cells.get((int(c[0] // 40) + i, int(c[1] // 40) + j), ())]
    for b in rows:
        if not (off and any(b is d for d in doubt)): keep(b[1])
    if off:  # one that Lantmäteriet does not know, standing on one it does, is gone
        gone = [b for b in doubt if max([covered(b[1], beside(centre(b[1])))] + [covered(o, [b[1]]) for o in beside(centre(b[1]))]) > .15]
        rows[:] = [b for b in rows if not any(b is g for g in gone)]
        for b in doubt: keep(b[1])
    street = collections.defaultdict(list)  # 40 m cell -> (x, z, half the carriageway)
    for road in out["r"]:
        if road[0] in lm_align.WIDTH and road[0] not in ("path", "footway", "track", "cycleway") and not road[3]:
            for x, z, _, _ in lm_align.samples(road[1], 1): street[int(x // 40), int(z // 40)].append((x, z, lm_align.WIDTH[road[0]] / 2))
    added = collections.Counter()
    for l in L:
        p = simple([local(*q) for q in l[1]])
        c = centre(p)
        if id(l) in seen or not l[0] or l[2] < 8 or max(abs(v) for q in p for v in q) > half - 5: continue
        if any(t[0] == "bell_tower" and inside(t[1], t[2], p) for t in out["towers"]): continue  # that is the tower itself
        if covered(p, beside(c)) > .15: continue  # OSM drew it as part of another
        edge = [q for a, b in zip(p, p[1:]) for q in [(a[0] + (b[0] - a[0]) * k / 8, a[1] + (b[1] - a[1]) * k / 8) for k in range(8)]]
        if any(math.dist(q, (x, z)) < w for q in edge for i in (-1, 0, 1) for j in (-1, 0, 1) for x, z, w in street.get((int(q[0] // 40) + i, int(q[1] // 40) + j), ())):
            count["in a road"] += 1  # the road is a hand-drawn line, but cars drive on it
            continue
        rows.append(["industrial" if l[0] == "industry" and l[2] >= 250 else "yes", p, 0, l[0]])
        keep(p)
        added[l[0]] += 1
    return f"Byggnader: {said}; left out in a road {count['in a road']}; added {sum(added.values())}: {dict(added.most_common())}"
