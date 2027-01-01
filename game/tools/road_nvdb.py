"""Lays the roads that OpenStreetMap drew off their place (or lm_align.py moved wrongly) on Trafikverket's centre line (NVDB, as road_widths.py reads it), in data/<area>.json.
A road goes there if half of it lies more than OFF metres from the line, or a house stands in it; one that lies right is left alone, and a road that only meets a moved one follows
with its end. At the square's side nothing moves, so it still meets the next square. Run again it moves next to nothing.

Usage (from game/): python3 tools/road_nvdb.py mv01            (moheda:Rågvägen,Sångvägen moves only the streets named: a town where much is set out by hand keeps the rest;
then build_world.py mv01 --buildings adds the houses that were left out because the road lay on them)
"""
import collections, concurrent.futures, json, math, statistics, sys
import numpy as np
import lantmateriet as lm, lm_align, lm_buildings, road_widths as rw

OFF = 3.0
REACH = 16.0  # further off than this it is another road,
FAR = 25.0  # but not where a house stands in this one
STEP = 5.0
EASE = 120.0  # m in from the square's side until a road is all the way on the line


def nearest(p, d, lines, reach):
    """Where the line nearest p that runs roughly along d is, seen from p, or None"""
    best = (reach, None)
    for l in lines:
        for a, b in zip(l, l[1:]):
            u = (b[0] - a[0], b[1] - a[1])
            L = math.hypot(*u)
            if L < .01 or abs(u[0] * d[0] + u[1] * d[1]) < .8 * L: continue
            t = max(0.0, min(1.0, ((p[0] - a[0]) * u[0] + (p[1] - a[1]) * u[1]) / L ** 2))
            v = (a[0] + u[0] * t - p[0], a[1] + u[1] * t - p[1])
            if math.hypot(*v) < best[0]: best = (math.hypot(*v), v)
    return best[1]


def simple(p, tol=.25):
    """A line without the points that lie within tol of it"""
    if len(p) < 3: return p
    a, b = p[0], p[-1]
    L = math.dist(a, b) or 1e-9
    off = [abs((b[0] - a[0]) * (q[1] - a[1]) - (b[1] - a[1]) * (q[0] - a[0])) / L for q in p]
    k = max(range(len(p)), key=lambda i: off[i])
    return simple(p[:k + 1], tol)[:-1] + simple(p[k:], tol) if off[k] > tol else [a, b]


def back(p, i): return sum((p[i][j] - p[i - 1][j]) * (p[i + 1][j] - p[i][j]) for j in (0, 1)) <= 0  # a right angle or sharper at point i


def forward(p, keep):
    """A line without the points, other than keep, where it turns back on itself, as it would in a sharp bend or where a junction slid past one"""
    p = list(p)
    while True:
        gone = [i for i in range(1, len(p) - 1) if p[i] not in keep and back(p, i)]
        if not gone: return p
        del p[gone[0]]


def half_width(road): return (road[7] if len(road) > 7 and road[7] else lm_align.WIDTH.get(road[0], 3)) / 2


def in_road(road, houses): return lm_align.on_house(lm_align.samples(road[1], 1), houses, half_width(road)) > 0


def aside(p, houses, w):
    """p, moved out from a house wall nearer than w, at most 3 m: NVDB's line is a metre or two off too"""
    walls = ((a, b) for i in (-1, 0, 1) for j in (-1, 0, 1) for h in houses.get((int(p[0] // 40) + i, int(p[1] // 40) + j), ()) for a, b in zip(h, h[1:]) if a != b)
    best = (w, None)
    for a, b in walls:
        t = max(0.0, min(1.0, ((p[0] - a[0]) * (b[0] - a[0]) + (p[1] - a[1]) * (b[1] - a[1])) / math.dist(a, b) ** 2))
        q = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
        if .01 < math.dist(p, q) < best[0]: best = (math.dist(p, q), q)
    if not best[1]: return p
    by = min(w - best[0], 3.0) / best[0]
    return [round(p[j] + (p[j] - best[1][j]) * by, 1) for j in (0, 1)]


def align(rows, lines, houses, half, only=None):
    """Moves the roads in place; lines: per road NVDB's lines round it ([] where not asked); only: the names of the streets that may go there, None for all. Returns the indices of those laid on the line."""
    pieces, off = {}, []  # per road: for each stretch between its points [(point, direction, offset or None)]
    for k, r in enumerate(rows):
        reach = FAR if lines[k] and in_road(r, houses) else REACH
        pieces[k] = [[(p, d, nearest(p, d, lines[k], reach)) for p, d in rw.along([tuple(a), tuple(b)], STEP)] for a, b in zip(r[1], r[1][1:])]
        o = [s[2] for s in sum(pieces[k], [])]
        hit = [math.hypot(*v) for v in o if v]
        if len(hit) > .7 * len(o) and hit and (statistics.median(hit) > OFF or in_road(r, houses)) and (not only or r[4] in only): off.append(k)
    ease = lambda p: max(0.0, min(1.0, (half - max(abs(p[0]), abs(p[1]))) / EASE))
    at = collections.defaultdict(list)  # a point -> the roads through it, and where in them
    for k, r in enumerate(rows):
        for i, p in enumerate(r[1]): at[tuple(p)].append((k, i))
    to = {}
    for p, users in at.items():  # a road's points: what its own stretches beside it say, across them. In a junction all its roads have their say, and one that stays holds it on its line
        if not any(k in off for k, _ in users): continue
        M, y = [[.05, 0], [0, .05]], [0, 0]
        for k, i in users:
            for s in pieces[k][max(i - 1, 0):i + 1]:
                near = min((q for q in s if q[2] or k not in off), key=lambda q: math.dist(q[0], p), default=None)
                if not near: continue
                n, v = (-near[1][1], near[1][0]), near[2] if k in off else (0.0, 0.0)
                M.append(n); y.append(n[0] * v[0] + n[1] * v[1])
        v = np.linalg.lstsq(np.array(M, float), np.array(y, float), rcond=None)[0]
        if math.hypot(*v) > FAR: v *= FAR / math.hypot(*v)
        to[p] = [round(float(p[i] + v[i] * ease(p)), 1) for i in (0, 1)]
    for k, r in enumerate(rows):
        pts = [to.get(tuple(p), p) for p in r[1]]
        if k not in off:
            if pts != r[1]: r[1] = forward(pts, [q for i, (p, q) in enumerate(zip(r[1], pts)) if len(at[tuple(p)]) > 1 or p != q or 0 < i < len(pts) - 1 and back(r[1], i)])
            continue
        for i in (0, -1):
            if len(at[tuple(r[1][i])]) == 1 and ease(r[1][i]) > 0: pts[i] = aside(pts[i], houses, half_width(r) + .6)
        joints = [i for i, p in enumerate(r[1]) if i in (0, len(pts) - 1) or len(at[tuple(p)]) > 1]
        new = pts[:1]
        for a, b in zip(joints, joints[1:]):  # between two junctions the road is NVDB's line, sample by sample
            run = [new[-1]] + [[round(p[j] + v[j] * ease(p), 1) for j in (0, 1)] for s in pieces[k][a:b] for p, _, v in s
                               if v and min(math.dist(p, r[1][a]), math.dist(p, r[1][b])) > STEP] + [pts[b]]
            run = [q if q in (pts[a], pts[b]) else aside(q, houses, half_width(r) + .6) for q in run]
            new += simple(forward(run, [pts[a], pts[b]]))[1:]
        r[1] = new
    return off


def main(name):
    name, _, only = name.partition(":")
    D = json.load(open(f"data/{name}.json"))
    ll, half = rw.place_ll(D["area"]), D["height"]["half"]
    local = lm_buildings.flat_fit(ll, half)
    def ask(r):
        if r[0] not in rw.CARS or r[3] in ("tunnel", "bridge"): return []
        found = set()
        for p, d in rw.along([tuple(map(float, lm.sweref(*ll(x, z)))) for x, z in r[1]], 25):
            for to in (0, 14, -14):  # the service answers with what lies some 10 m from the point: nothing there, then a little to each side
                new = {tuple(g) for _, g in rw.segments(p[0] - d[1] * to, p[1] + d[0] * to, layer="Hastighetsgrans", field="")}
                found |= new
                if new and to == 0: break
        return [[local(e, n) for n, e in g] for g in found]
    with concurrent.futures.ThreadPoolExecutor(12) as pool: lines = list(pool.map(ask, D["r"]))
    houses = collections.defaultdict(list)
    for b in D["b"]:
        xs, zs = [p[0] for p in b[1]], [p[1] for p in b[1]]
        for i in range(int(min(xs) // 40), int(max(xs) // 40) + 1):
            for j in range(int(min(zs) // 40), int(max(zs) // 40) + 1): houses[i, j].append(b[1])
    before = sum(in_road(r, houses) for r in D["r"])
    off = align(D["r"], lines, houses, half, only and only.split(","))
    json.dump(D, open(f"data/{name}.json", "w"), separators=(",", ":"))
    print(f"{name}: {len(off)} of {len(D['r'])} roads laid on NVDB's line; a house stood in {before} roads, now in {sum(in_road(r, houses) for r in D['r'])}")
    for k in off: print("  ", k, D["r"][k][0], D["r"][k][4])


def check():
    """A street drawn 8 m off with a side street on it and a true main road at its end"""
    line = [[[0, 0], [100, 0], [200, 30]], [[50, 0], [50, 80]], [[0, -99], [0, 99]]]
    rows = [["residential", [[0, 8], [50, 8], [100, 8], [200, 38]], 0, 0], ["residential", [[50, 8], [50, 80]], 0, 0], ["tertiary", [[0, -99], [0, 8], [0, 99]], 0, 0]]
    assert align(rows, [line] * 3, {}, 1000) == [0]
    assert math.dist(rows[0][1][0], (0, 0)) < 1 and rows[0][1][0] in rows[2][1], rows
    assert rows[1][1][0] in rows[0][1] and math.dist(rows[1][1][0], (50, 0)) < 1 and rows[1][1][1] == [50, 80], rows
    assert aside([10, 0], {(0, 0): [[[0, 1], [20, 1], [20, 9], [0, 9], [0, 1]]]}, 3) == [10, -2]
    assert rows[2][1][0] == [0, -99] and all(abs(p[0]) < .3 for p in rows[2][1]), rows


if __name__ == "__main__":
    check()
    for a in sys.argv[1:]: main(a)
