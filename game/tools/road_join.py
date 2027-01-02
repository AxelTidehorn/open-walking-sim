"""Puts a road between two towns together of stretches of real country (D-038, Experiment). Each stretch (road_seams.py PARTS) is the land as it is, 1:1, moved in one piece
and never turned. Where two meet, along a line straight across in deep forest, this is done and nothing else:
 - the road, the railway and a small road that has a partner across the line go over into it in an even curve, and what lies by them moves along (Curve);
 - the ground is lifted or lowered to its neighbour's over BLEND metres each way; a lake stays level (ground);
 - what has no partner ends in the forest a little before the line (join).
 - a lake the line cuts gets a round shore before it (shores), and a railway with no partner is drawn by hand (RAIL, bank).
The stretches also differ in height above the sea: the next one is lifted whole, so that the road meets (a lake or a railway keeps its slope).

Usage (from game/, needs numpy): python3 tools/build_world.py part0 > <folder>/part0.json  ... for each stretch of the leg (road_seams.py LEGS); then
  python3 tools/road_join.py <vrigstad|jonkoping|kalmar|moheda: the leg> <folder> && python3 tools/road_seams.py      writes the leg's squares; prints how high each stretch and the town stand, for world/areas.gd ROADS
"""
import json, math, sys
import numpy as np
import road_loop
from road_seams import LEGS, OFF, PARTS, RAIL, ROAD, ROAD_HALF, SQUARES, TOWNS, TURNED

BLEND = 300.0
RADIUS = 620.0  # m, the tightest bend the main road gets
PAIR, STOP = 90.0, 45.0  # a small road this near another's end meets it; one that meets nothing ends this far before the line
BESIDE = (25.0, 160.0)  # what lies nearer a road than the first moves with it, past the second not at all
MAIN, CARS = ("primary", "trunk", "motorway"), ("tertiary", "unclassified", "residential", "service", "living_street", "track")
POINTS = {"signals": 0, "towers": 1, "poi": 2, "ctl": 1, "stops": 2, "refs": 1, "limits": 0}  # where in the row x stands
WATER, WET_FOREST = (61, 62), 121  # NMD's classes


def cut(p, z, side):  # a line's parts on one side of z (1: south of it, -1: north); an end on the line lies just on it. Points may carry more than x and z
    out, cur = [], []
    for a, b in zip(p, p[1:] + [None]):
        ina = (a[1] - z) * side > 0
        if ina: cur.append(list(a))
        if b is not None and ina != ((b[1] - z) * side > 0):
            t = (z - a[1]) / (b[1] - a[1])
            cur.append([u + (v - u) * t for u, v in zip(a, b)]); cur[-1][1] = z
            if ina: out.append(cur); cur = []
        elif b is None and cur: out.append(cur)
    return [q for q in out if len(q) > 1]


def cut_area(p, z, side):  # the same for a closed outline
    out, q = [], p[:-1]
    for a, b in zip(q, q[1:] + q[:1]):
        ina, inb = ((s[1] - z) * side >= 0 for s in (a, b))
        if ina: out.append(list(a))
        if ina != inb:
            t = (z - a[1]) / (b[1] - a[1])
            out.append([u + (v - u) * t for u, v in zip(a, b)]); out[-1][1] = z
    return out + [out[0][:]] if len(out) > 2 else []


assert cut([[0, 10], [0, -10], [5, -10], [5, 30]], 0, 1) == [[[0, 10], [0, 0]], [[5, 0], [5, 30]]]
assert cut_area([[0, -5], [4, -5], [4, 5], [0, 5], [0, -5]], 0, 1) == [[4, 0], [4, 5], [0, 5], [0, 0], [4, 0]]


def evenly(p, step=5.0):
    p = np.array(p, float)[:, :2]
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    u = np.linspace(0, s[-1], max(2, round(s[-1] / step) + 1))
    return np.c_[np.interp(u, s, p[:, 0]), np.interp(u, s, p[:, 1])]


def bend(p):  # the tightest radius along it
    if len(p) < 30: return math.inf
    a, b, c = p[:-24], p[12:-12], p[24:]  # over 60 m each way: a mapped line has corners, not bends
    A = abs((b - a)[:, 0] * (c - a)[:, 1] - (b - a)[:, 1] * (c - a)[:, 0])
    return float((np.hypot(*(b - a).T) * np.hypot(*(c - b).T) * np.hypot(*(c - a).T) / np.maximum(2 * A, 1e-6)).min())


class Curve:
    """Two ends that meet at a line, a (south) and b (north), both from the line out, made one even curve: by() says how far a point of either stretch moves."""
    def __init__(self, a, b, reach, tight):
        a, b = evenly(a), evenly(b)
        da, db = (q[min(12, len(q) - 1)] - q[0] for q in (a, b))
        turn = abs(math.remainder(math.atan2(*-da) - math.atan2(*db), math.tau))
        off = a[0] - b[0]
        u = -da / math.hypot(*da)
        side = abs(off[0] * u[1] - off[1] * u[0])  # how far beside the one end the other lies
        s = max(turn * tight / 2.2, math.sqrt(.242 * side * tight), 6.0)  # a corner, or a step, evened out by a bell curve this wide has bends no tighter than `tight`
        s = min(s, reach / 3.5, max(len(a), len(b)) * 5 / 3.5)
        while True:  # wider where the road's own bends come on top of it
            self.ease(a, b, s)
            if s * 1.15 * 3.5 > reach or bend(self.new[abs(self.x) < 2 * s]) > .95 * tight: break
            s *= 1.15
        self.turn, self.side = math.degrees(turn), side

    def ease(self, a, b, s):
        n = int(3.5 * s / 5)
        old = np.vstack([a[:n + 1][::-1], b[:n + 1]])
        x = np.r_[-np.arange(len(a[:n + 1]))[::-1], np.arange(len(b[:n + 1]))] * 5.0
        k = np.exp(-.5 * ((x[:, None] - x[None]) / s) ** 2)
        # straight on past the ends, or they would be pulled inwards
        lo, hi = (2 * old[i] - old[j] for i, j in ((0, slice(int(3 * s / 5), 0, -1)), (-1, slice(-2, -2 - int(3 * s / 5), -1))))
        xl, xh = 2 * x[0] - x[int(3 * s / 5):0:-1], 2 * x[-1] - x[-2:-2 - int(3 * s / 5):-1]
        if len(xl) and len(xh) and len(xl) == len(lo) and len(xh) == len(hi):
            X, P = np.r_[xl, x, xh], np.vstack([lo, old, hi])
            k = np.exp(-.5 * ((x[:, None] - X[None]) / s) ** 2)
        else: P = old
        new = k @ P / k.sum(1)[:, None]
        w = np.clip((3.5 * s - np.abs(x)) / (1.3 * s), 0, 1)[:, None]
        self.move, self.old, self.x = (new - old) * w * w * (3 - 2 * w), old, x
        self.new, self.width = old + self.move, s

    def by(self, p, side):  # p: n x 2; side 1 the south stretch, -1 the north one -> [how far each moves, how much of it is this curve's, and how near it is]
        m = np.arange(len(self.old)) < (self.x == 0).argmax() + 1 if side > 0 else np.arange(len(self.old)) > (self.x == 0).argmax()
        old, move = self.old[m], self.move[m]
        out, near, off = np.zeros(p.shape), np.zeros(len(p)), np.full(len(p), 1e3)
        box = (np.abs(p - old.mean(0)) < np.ptp(old, axis=0) / 2 + BESIDE[1] + 50).all(1)
        for c in np.array_split(np.nonzero(box)[0], max(1, len(p) // 4000)):
            if not len(c): continue
            d = np.hypot(*(p[c][:, None] - old[None]).transpose(2, 0, 1))
            i = d.argmin(1)
            off[c] = d.min(1)
            t = np.clip((BESIDE[1] - d.min(1)) / (BESIDE[1] - BESIDE[0]), 0, 1)
            near[c] = t = t * t * (3 - 2 * t)
            out[c] = move[i] * t[:, None]
        return out, near, off


def rounded(p, skip=0):  # a line drawn by hand, with even bends; skip: how many of its first points (5 m apart) are only there to give it its direction
    q = evenly(p)
    k = np.exp(-.5 * (np.arange(-60, 61) / 20) ** 2)
    far = np.vstack([2 * q[0] - q[60:0:-1], q, 2 * q[-1] - q[-2:-62:-1]])
    return np.c_[[np.convolve(far[:, i], k / k.sum(), "valid") for i in (0, 1)]].T[max(0, skip - 1):]


_c = Curve([[0, 0], [0, 900]], [[0, 0], [-600, -600], [-900, -900]], 900, 500.0)  # a corner of 45 degrees becomes a bend of about that radius, and the ends stay
assert 400 < bend(_c.new) < 700 and np.abs(_c.move[[0, -1]]).max() < .01, bend(_c.new)
_c = Curve([[0, 0], [0, 900]], [[30, 0], [30, -900]], 900, 500.0)
assert bend(_c.new) > 400 and np.hypot(*np.diff(_c.new, axis=0).T).max() < 6


def turned(D, back=False):
    """A leg that runs east (road_seams.py TURNED) is joined with the map turned a quarter, so that it too runs "north": x is then the game's z, and z its -x. back: and home again."""
    q = (lambda e, i=0: e.__setitem__(slice(i, i + 2), [-e[i + 1], e[i]])) if back else (lambda e, i=0: e.__setitem__(slice(i, i + 2), [e[i + 1], -e[i]]))
    for p in [p for k in ("rail", "platform", "forest", "river", "stream", "water") for p in D[k]] + [e[1] for k in ("b", "r", "areas") for e in D[k]]:
        for i, e in enumerate(p): p[i] = e = list(e); q(e)
    for k, i in POINTS.items():
        for e in D[k]: q(e, i)


_t = {k: [] for k in ("rail", "platform", "forest", "river", "stream", "water", "b", "r", "areas", *POINTS)} | {"rail": [[[3, 4, 5]]], "poi": [["a", "b", 3, 4]]}
turned(_t); assert (_t["rail"], _t["poi"]) == ([[[4, -3, 5]]], [["a", "b", 4, -3]])
turned(_t, True); assert (_t["rail"], _t["poi"]) == ([[[3, 4, 5]]], [["a", "b", 3, 4]])


def load(folder, name):  # a stretch in the game's metres
    D = json.load(open(f"{folder}/{name}.json"))
    _, by, _, at = PARTS[name]
    ox, oz = at[0] + by[0], at[1] + by[1]
    for k in ("river", "stream"): D[k] = [[list(q) + [l] for q, l in zip(p, L)] for p, L in zip(D[k], D["levels"][k])]  # a point and its level go together
    D["water"] = [[list(q) + [l] for q, l in zip(p, L + L[:1])] for p, L in zip(D["water"], D["levels"]["water"])]
    to = lambda p: [[q[0] + ox, q[1] + oz, *q[2:]] for q in p]
    for k in ("rail", "platform", "forest", "river", "stream", "water"): D[k] = [to(p) for p in D[k]]
    for k in ("b", "r", "areas"):
        for e in D[k]: e[1] = to(e[1])
    for k, i in POINTS.items():
        for q in D[k]: q[i] += ox; q[i + 1] += oz
    for k, step, v in (("height", 5, "dm"), ("cover", 10, "c")):
        g = D[k]
        a = np.array(g[v], float if k == "height" else int).reshape(g["n"], g["n"])
        a = a / 10 + g["base_masl"] if k == "height" else a
        D[k + "_"] = (g["x0"] + oz, -(g["x0"] + ox + (g["n"] - 1) * step), step, a.T[::-1]) if name in TURNED else (g["x0"] + ox, g["x0"] + oz, step, a)
    if name in TURNED: turned(D)
    return D


def sample(grid, x, z, near=False):  # a stretch's raster at points in the game's metres
    x0, z0, step, a = grid
    i, j = np.clip((x - x0) / step, 0, a.shape[1] - 1), np.clip((z - z0) / step, 0, a.shape[0] - 1)
    if near: return a[np.round(j).astype(int), np.round(i).astype(int)]
    i0, j0 = np.minimum(i.astype(int), a.shape[1] - 2), np.minimum(j.astype(int), a.shape[0] - 2)
    f, g = i - i0, j - j0
    return (a[j0, i0] * (1 - f) + a[j0, i0 + 1] * f) * (1 - g) + (a[j0 + 1, i0] * (1 - f) + a[j0 + 1, i0 + 1] * f) * g


def outside(x, z, p):  # metres from each point to an outline, 0 inside
    d, inside = np.full(x.shape, 1e9), np.zeros(x.shape, bool)
    for a, b in zip(p, p[1:]):
        dx, dz = b[0] - a[0], b[1] - a[1]
        t = np.clip(((x - a[0]) * dx + (z - a[1]) * dz) / max(dx * dx + dz * dz, 1e-6), 0, 1)
        d = np.minimum(d, np.hypot(a[0] + dx * t - x, a[1] + dz * t - z))
        if dz: inside ^= ((a[1] > z) != (b[1] > z)) & (x < dx * (z - a[1]) / dz + a[0])
    return np.where(inside, 0, d)


def clip(D, z, side):
    D["b"] = [b for b in D["b"] if min((q[1] - z) * side for q in b[1]) > 8]
    D["r"] = [[r[0], p, *r[2:]] for r in D["r"] for p in cut(r[1], z, side)]
    for k in ("rail", "river", "stream"): D[k] = [q for p in D[k] for q in cut(p, z, side)]
    for k in ("water", "forest", "platform"): D[k] = [q for p in D[k] if (q := cut_area(p, z, side) if p[0][:2] == p[-1][:2] else (cut(p, z, side) or [[]])[0])]
    D["areas"] = [[a[0], q] for a in D["areas"] if (q := cut_area(a[1], z, side))]
    for k, i in POINTS.items(): D[k] = [q for q in D[k] if (q[i + 1] - z) * side > 0]


def shores(D, z, side, heights, cover):  # a lake the line cuts off ends in a round shore a little before it, with wet forest between; the river past the line is led to it (flow)
    for p in D["water"]:
        q = []
        for a, b in zip(p, p[1:]):
            m = max(1, round(math.dist(a[:2], b[:2]) / 12)) if min(abs(a[1] - z), abs(b[1] - z)) < 200 else 1
            q += [[u + (v - u) * t / m for u, v in zip(a, b)] for t in range(m)]
        edge = [e[0] for e in q if e[1] == z]
        if len(edge) < 2: continue
        lo, hi = min(edge), max(edge)
        mid, half = (lo + hi) / 2, (hi - lo) / 2 + 1
        by = [e[0] for e in q if abs(e[1] - z) < 330]
        for e in q:
            t = min(1.0, abs(e[0] - mid) / half)
            back = 45 + min(130, half * .6) * (1 - math.sqrt(1 - t * t)) + 9 * math.sin(e[0] / 23) + 6 * math.sin(e[0] / 9.7)  # how far before the line the shore lies here
            e[1] = z + side * max(back, (e[1] - z) * side)
        p[:] = [e for e, f in zip(q, q[1:] + q[:1]) if math.dist(e[:2], f[:2]) > .5]
        p.append(p[0][:])
        for grid, water in ((heights, False), (cover, True)):
            x0, z0, step, a = grid
            i0, i1 = (int(np.clip((x - x0) / step, 0, a.shape[1])) for x in (min(by) - 60, max(by) + 60))
            j0, j1 = sorted(int(np.clip((v - z0) / step, 0, a.shape[0])) for v in (z - side * 10, z + side * 330))
            gx, gz = np.meshgrid(x0 + step * np.arange(i0, i1), z0 + step * np.arange(j0, j1))
            d, part = outside(gx, gz, p), a[j0:j1, i0:i1]
            dry = (d > 0) & (np.isin(part, WATER) if water else np.abs(part - p[0][2]) < .4)
            part[dry] = WET_FOREST if water else part[dry] + np.minimum(1.5, d[dry] * .04)


def flow(D, E, z):  # E's rivers that came out of, or ran into, a lake in D cut at the line: on to its new shore
    for w in E["river"] + E["stream"]:
        for i in (0, -1):
            if w[i][1] != z: continue
            near = min((q for p in D["water"] for q in p), key=lambda q: math.dist(q[:2], w[i][:2]), default=None)
            if near and math.dist(near[:2], w[i][:2]) < 220: w.insert(0 if i == 0 else len(w), list(near))


def onward(D, w, p, i, far=1100.0):  # a line from its end at the cut on through what it is joined to, the same kind of road
    q = [s[:2] for s in (p if i == 0 else p[::-1])]
    kin = [e[1] for e in D["r"] if e[0] == w[0]] if isinstance(w[0], str) else D["river"] if any(w is e for e in D["river"]) else D["rail"]
    used = [p]
    while sum(math.dist(a, b) for a, b in zip(q, q[1:])) < far:
        on = [(e, k) for e in kin for k in (0, -1) if not any(e is u for u in used) and math.dist(e[k][:2], q[-1]) < .3]
        if not on: break
        u = np.subtract(q[-1], q[-2])
        e, k = max(on, key=lambda o: float(np.dot(u, np.subtract(o[0][1 if o[1] == 0 else -2][:2], q[-1])) / max(math.dist(o[0][1 if o[1] == 0 else -2][:2], q[-1]), .1)))
        used.append(e)
        q += [s[:2] for s in (e[1:] if k == 0 else e[-2::-1])]
    return q


def turn_off(D, x, z, from_, radius, turn, side):  # a motorway led out over the side of its square (OFF), both carriageways alike
    h, t = math.radians(from_), math.radians(turn)
    ahead, right = np.array([-math.sin(h), math.cos(h)]), np.array([-math.cos(h), -math.sin(h)])  # its way south, and west of it
    def bent(q):
        s, n = np.dot(np.subtract(q[:2], (x, z)), ahead), np.dot(np.subtract(q[:2], (x, z)), right)
        a = min(s / radius, t)
        q = np.array([x, z]) + ahead * radius * math.sin(a) + right * radius * (1 - math.cos(a)) + (s - a * radius) * (math.cos(a) * ahead + math.sin(a) * right)
        return (q + n * (math.cos(a) * right - math.sin(a) * ahead)).tolist()
    X0, Z0, step, C = D["cover_"]  # its old way in the land cover is forest again
    j, i = np.nonzero(C == 53)
    s, n = ((X0 + i * step - x) * v[0] + (Z0 + j * step - z) * v[1] for v in (ahead, right))
    old = (s > 60) & (s < 1500) & (abs(n) < 60)
    C[j[old], i[old]] = 111
    out = []
    for r in D["r"]:
        if r[0] == "motorway" and any(q[1] > z for q in r[1]) and any(abs(q[0] - x) < 1500 and q[1] > z for q in r[1]):
            p = [[a[0] + (b[0] - a[0]) * k / m, a[1] + (b[1] - a[1]) * k / m] for a, b in zip(r[1], r[1][1:]) for m in [max(1, round(math.dist(a[:2], b[:2]) / 25))] for k in range(m)] + [r[1][-1][:2]]
            p = [q if q[1] <= z else bent(q) for q in p]
            r[1] = [q for q in p if q[0] > side]
            if len(r[1]) < 2: continue
            D["b"] = [e for e in D["b"] if outside(*np.array(r[1]).T, e[1]).min() > 25]
        out.append(r)
    D["r"] = out


def join(A, B, z, room, by_hand=()):  # A south of the line and B north of it: which roads and tracks meet, and in what curve
    ends = lambda D: [(w, w[1] if isinstance(w[0], str) else w, i) for w in D["r"] + D["rail"] + D["river"] for i in (0, -1) if (w[1] if isinstance(w[0], str) else w)[i][1] == z]
    rivers = [id(w) for D in (A, B) for w in D["river"]]
    kind = lambda w: "river" if id(w) in rivers else "rail" if not isinstance(w[0], str) else "main" if w[0] in MAIN else "car" if w[0] in CARS else "path"
    a, b = ends(A), ends(B)
    for l, other in ((a, b), (b, a)):  # a road in two carriageways that meets it in one: they run together before the line
        two = [e for e in l if kind(e[0]) == "main"]
        if len(two) != 2 or sum(kind(e[0]) == "main" for e in other) != 1: continue
        mid = (two[0][1][two[0][2]][0] + two[1][1][two[1][2]][0]) / 2
        for w, p, i in two:
            by = mid - p[i][0]
            p[:] = [[u + (v - u) * k / n for u, v in zip(q, s)] for q, s in zip(p, p[1:]) for n in [max(1, round(math.dist(q[:2], s[:2]) / 20))] for k in range(n)] + [p[-1]]
            for q in p: q[0] += by * fall((q[1] - z) * BLEND / 200)
            p[i][0] = mid
        l.remove(two[1])
    for D, l in ((A, a), (B, b)):  # a siding that ends soon ends a little sooner
        for e in [e for e in l if kind(e[0]) == "rail" and len(evenly(onward(D, *e))) < 100]:
            l.remove(e); _, p, i = e
            while len(p) > 1 and abs(p[i][1] - z) < STOP: p.pop(i)
    reach = {"main": 1e9, "rail": 1500.0, "river": 900.0, "car": PAIR, "path": PAIR / 2}
    curves, da, db = [], set(), set()
    order = {}
    for sort in ("main", "rail"):  # carriageways and tracks side by side: the left one meets the left one
        tracks = [sorted((p[i][0], m) for m, (w, p, i) in enumerate(e) if kind(w) == sort) for e in (a, b)]
        if len(tracks[0]) == len(tracks[1]): order |= {(m, n): 0.0 for (_, m), (_, n) in zip(*tracks)}
    for d, m, n in sorted((order.get((m, n), abs(p[i][0] - q[j][0])), m, n) for m, (w, p, i) in enumerate(a) for n, (v, q, j) in enumerate(b) if kind(w) == kind(v) and not (by_hand and kind(w) == "rail") and abs(p[i][0] - q[j][0]) < reach[kind(w)]):
        if m in da or n in db: continue
        da.add(m); db.add(n)
        k = kind(a[m][0])
        c = Curve(onward(A, *a[m]), onward(B, *b[n]), room if k in ("main", "rail") else 700.0 if k == "river" else 250.0, {"main": RADIUS, "rail": 1000.0}.get(k, 60.0))
        c.main = k in ("main", "rail")  # a railway by the road had only what the road left it, on one side less than on the other: a jog of 46 m south of Skillingaryd
        if k == "river": print(f"  a river goes on {c.side:.0f} m aside, at {a[m][1][a[m][2]][2]:.1f} and {b[n][1][b[n][2]][2]:.1f} m")
        curves.insert(0 if k == "main" else len(curves), c)
        if k in ("main", "rail"): print(f"  {k}: turns {c.turn:.0f} degrees, {c.side:.0f} m aside, evened out over {c.width * 7:.0f} m: radius {bend(c.new[abs(c.x) < 2 * c.width]):.0f} m")
    alone = [(D, *e) for D, l, done in ((A, a, da), (B, b, db)) for m, e in enumerate(l) if m not in done]
    through = [p[i][0] for m, (w, p, i) in enumerate(a) if m in da and kind(w) == "main"]  # another main road, far beside the one that goes on, may end (road 31 to Orrefors)
    assert through and not any(kind(e[1]) == "main" and min(abs(e[2][e[3]][0] - x) for x in through) < 1000 for e in alone), [(e[1][0], e[1][4], e[2][e[3]][:2], "south" if e[0] is A else "north") for e in alone if kind(e[1]) == "main"]
    for p, i in [(p, i) for D, w, p, i in alone if D is A and kind(w) == "rail"]:  # the railway goes its own way north of the line
        if not by_hand:  # a second track beside the one that goes on ends
            while len(p) > 1 and abs(p[i][1] - z) < STOP: p.pop(i)
            continue
        q = evenly(onward(A, p, p, i, 400))[::-1]
        B["rail"].append(rounded(np.vstack([q, q[-1] + (q[-1] - q[-9]) * 5, np.add(by_hand, [p[i][0] - tracks[0][0][0], 0])]), len(q)).tolist())
        B["rail"][-1][0] = list(p[i][:2])
        B["b"] = [e for e in B["b"] if outside(*np.array(B["rail"][-1]).T, e[1]).min() > 15]
    lost = [p for D, w, p, i in alone if D is B and kind(w) == "rail"]
    B["rail"] = [p for p in B["rail"] if not any(p is q for q in lost)]
    for e in alone:
        if kind(e[1]) == "river": print(f"  WARNING: a river ends at the line, x {e[2][e[3]][0]:.0f}")
    alone = [e for e in alone if kind(e[1]) not in ("rail", "river")]
    for D, w, p, i in alone:  # it ends in the forest
        while len(p) > 1 and abs(p[i][1] - z) < STOP: p.pop(i)
    print(f"  {len(curves)} roads and tracks meet, {len(alone)} end in the forest: " + ", ".join(f"{e[1][0] if isinstance(e[1][0], str) else 'rail'}" for e in alone))
    for D in (A, B): D["r"], D["rail"] = [r for r in D["r"] if len(r[1]) > 1], [r for r in D["rail"] if len(r) > 1]
    return curves  # the main road first


def mover(curves, side):
    def by(p):
        p = np.asarray(p, float).reshape(-1, 2)
        twins = [c.by(p, side) for c in curves if c.main]  # a motorway's two carriageways, and the railway: each its own, and what lies between them between
        w = [1 / (o * o + .01) for _, _, o in twins]
        total = sum(d * (v / sum(w))[:, None] for v, (d, _, _) in zip(w, twins))
        share = np.max([n for _, n, _ in twins], 0)
        for c in curves:  # the main road first: a small one near it has only what is left
            if c.main: continue
            d, n, _ = c.by(p, side)
            total += d * (1 - share)[:, None]
            share = np.maximum(share, n)
        return total
    return by


def shift(D, by, z, room):  # everything a stretch holds, along with its roads
    near = lambda p: any(abs(q[1] - z) < room + 200 for q in p)
    def line(p):
        if not near(p): return p
        o = [p[0]]
        for a, b in zip(p, p[1:]):
            n = max(1, math.ceil(math.dist(a[:2], b[:2]) / 12)) if min(abs(a[1] - z), abs(b[1] - z)) < room + 50 else 1
            o += [[u + (v - u) * k / n for u, v in zip(a, b)] for k in range(1, n + 1)]
        d = by([q[:2] for q in o])
        return [[q[0] + e[0], q[1] + e[1], *q[2:]] for q, e in zip(o, d.tolist())]
    for k in ("rail", "platform", "forest", "river", "stream", "water"): D[k] = [line(p) for p in D[k]]
    for k in ("r", "areas"):
        for e in D[k]: e[1] = line(e[1])
    for b in D["b"]:  # a house whole
        if near(b[1]):
            d = by([np.mean(np.array(b[1])[:-1], 0)])[0]
            b[1] = [[q[0] + d[0], q[1] + d[1]] for q in b[1]]
    for k, i in POINTS.items():
        for q in D[k]:
            if abs(q[i + 1] - z) < room + 200: d = by([q[i:i + 2]])[0]; q[i] += d[0]; q[i + 1] += d[1]


def fall(d): return .5 + .5 * np.cos(np.pi * np.clip(np.abs(d) / BLEND, 0, 1))  # 1 at the line, 0 at BLEND, level at both ends


def ground(H, B, axes, z, road, south, north, there):  # B's ground past the line z, lifted so that the road meets, and each side eased half way to the other; there: where a point's ground was before it moved with the roads
    xs, zs = axes
    X, Z = np.meshgrid(xs, zs)
    j, r = int(round((z - zs[0]) / 5)), int(BLEND / 5)
    beside = np.arange(-30, 31, 5.0)
    b = sample(B["height_"], *there(X[:j + r + 1], Z[:j + r + 1], -1))
    lift = round(float(np.median(np.interp(road + beside, xs, H[j])) - np.median(np.interp(road + beside, xs, b[j]))), 1)
    b += lift
    for w in (w for k in ("river", "stream", "water") for w in B[k]):
        for q in w: q[2] += lift
    step = b[j] - H[j]
    k = np.exp(-.5 * (np.arange(-30, 31) / 8) ** 2)
    slow = np.convolve(np.pad(step, 30, "edge"), k / k.sum(), "valid")
    zone = slice(j - r, j + r + 1)
    d = Z[zone] - z
    whole = slow * fall(d) + (step - slow) * fall(d * BLEND / 40)  # the lie of the land goes over gently, its bumps at once: else they became ridges
    free = {1: np.ones(d.shape), -1: np.ones(d.shape)}
    for D, side in ((south, 1), (north, -1)):
        for p in D["water"]:  # a lake keeps its level, and the ground round it: the other side then gives way
            q = np.array(p)
            box = (np.abs(X[zone] - q[:, 0].mean()) < np.ptp(q[:, 0]) / 2 + 130) & (np.abs(Z[zone] - q[:, 1].mean()) < np.ptp(q[:, 1]) / 2 + 130)
            if box.any(): free[side][box] *= np.clip((outside(X[zone][box], Z[zone][box], p) - 10) / 110, 0, 1)
    at = {k: np.maximum(v[r], .02) for k, v in free.items()}
    for D, side in ((south, 1), (north, -1)):
        s = np.where(d * side >= 0, side * whole * np.minimum(free[side], at[side]) / (at[1] + at[-1]), 0)
        for w in D["river"] + D["stream"]:
            for q in w:
                if abs(q[1] - z) < BLEND: q[2] += float(s[int(round((q[1] - z) / 5)) + r, int(np.clip(round((q[0] - xs[0]) / 5), 0, len(xs) - 1))])
            for q, e in zip(w, w[1:]): e[2] = min(q[2], e[2])  # it still runs downhill
        if side > 0: H[zone] += s
        else: b[zone] += s
    H[:j + 1] = b[:j + 1]
    v = np.abs(xs - road) < 1000
    print(f"  lifted {lift:.1f} m; the ground then differed by up to {np.abs(slow[v]).max():.0f} m within 1 km of the road, now by {np.abs(H[j + 1] - H[j])[v].max():.1f} m over 5 m")
    return lift


def bank(H, axes, tracks):  # a railway drawn by hand gets what a real one has: an even line, 1.2 % at most, cut and filled through the hills, sides 1 to 2
    xs, zs = axes
    q = evenly(tracks[0], 10)
    q = q[q[:, 1] > zs[0]]
    h = sample((xs[0], zs[0], 5, H), q[:, 0], q[:, 1])
    f = h.copy()
    for _ in range(4000):
        f += .01 * (h - f)
        off = (np.clip(np.diff(f), -.12, .12) - np.diff(f)) / 2
        f[1:] += off; f[:-1] -= off; f[0] = h[0]
    X, Z = np.meshgrid(xs, zs)
    for p in tracks:
        p = evenly(p, 10)[:len(q)]
        for a in range(0, len(p), 20):
            m = np.nonzero((np.abs(X - p[a:a + 20, 0].mean()) < 180) & (np.abs(Z - p[a:a + 20, 1].mean()) < 180))
            d = np.hypot(X[m][:, None] - p[:, 0], Z[m][:, None] - p[:, 1])
            k = d.argmin(1)
            give = np.maximum(d.min(1) - 10, 0) / 2
            H[m] = np.clip(H[m], f[k] - give, f[k] + give)
    print(f"  the railway drawn by hand: the ground is cut or filled by up to {np.abs(f - h)[q[:, 1] > tracks[0][0][1] - 1000].max():.0f} m")


def main():
    global MAIN
    town, folder = sys.argv[1:3]
    names, squares, (x0, x1, z0, z1), start = LEGS[town]
    if town == "alvesta": MAIN = (*MAIN, "secondary")  # road 126 is a county road, and the largest that goes over the line there
    masl = lambda t: json.load(open(f"data/{t}.json"))["height"]["base_masl"]
    base = masl("moheda")
    xs, zs = axes = np.arange(x0, x1 + 1, 5), np.arange(z0, z1 + 1, 5)  # the leg's own raster of heights (5 m) and land cover (10 m)
    X, Z = np.meshgrid(xs, zs)
    CX, CZ = X[::2, ::2], Z[::2, ::2]
    leg = {k: [] for k in ("b", "r", "rail", "river", "stream", "water", "forest", "platform", "areas", *POINTS)}
    D = load(folder, names[0])
    if start:
        up = start[1] - masl(start[0]) + base
        D["height_"] = (*D["height_"][:3], D["height_"][3] + up)
        for w in D["river"] + D["stream"] + D["water"]:
            for q in w: q[2] += up
    H, C = sample(D["height_"], X, Z), sample(D["cover_"], CX, CZ, True)
    for name in names[1:]:
        z = PARTS[name][0]
        room = 1100.0  # nothing past this moves: the squares before and after the ones made here are as they were
        print(f"{name}, on from z {z}, {room:.0f} m of room")
        B = load(folder, name)
        if name in OFF: turn_off(B, *OFF[name], x0 + 300)
        clip(D, z, 1); clip(B, z, -1)
        shores(D, z, 1, (xs[0], zs[0], 5, H), (xs[0], zs[0], 10, C)); shores(B, z, -1, B["height_"], B["cover_"])
        flow(D, B, z); flow(B, D, z)
        curves = join(D, B, z, room, RAIL.get(name, ()))
        curves[1:] = sorted(curves[1:], key=lambda c: -c.width)
        def there(x, z_, side):
            q, near = np.c_[np.ravel(x), np.ravel(z_)].astype(float), np.abs(np.ravel(z_) - z) < room + 200
            by = mover(curves, side)
            q[near] -= by(q[near] - by(q[near] - by(q[near])))
            return q[:, 0].reshape(x.shape), q[:, 1].reshape(x.shape)
        for E, side in ((D, 1), (B, -1)): shift(E, mover(curves, side), z, room)
        # the ground and the land cover go with the roads too, or the old bank lies there in the forest
        south = (zs >= z) & (zs < z + room + 200)
        H[south] = sample((xs[0], zs[0], 5, H.copy()), *there(X[south], Z[south], 1))
        road = next(p[i][0] for r in B["r"] if r[0] in MAIN for p in [r[1]] for i in (0, -1) if math.dist(p[i][:2], curves[0].new[curves[0].x.tolist().index(0)]) < .1)
        ground(H, B, axes, z, road, D, B, there)
        if name in RAIL: bank(H, axes, [w for w in B["rail"] if w[0][1] > z - 5])
        for side, rows, src in ((1, south[::2], (xs[0], zs[0], 10, C.copy())), (-1, CZ[:, 0] <= z, B["cover_"])): C[rows] = sample(src, *there(CX[rows], CZ[rows], side), True)
        ends = lambda E: [w[i] for w in [r[1] for r in E["r"]] + E["rail"] + E["river"] for i in (0, -1) if abs(w[i][1] - z) < 200]
        there = ends(D)
        for q in ends(B):  # the same point to the last decimal, or it is two roads to the game
            for p in there:
                if math.dist(p[:2], q[:2]) < 1: q[:2] = p[:2]
        for k in leg: leg[k] += D[k]
        D = B
    for k in leg: leg[k] += D[k]
    if town in TOWNS:
        tx, tz = SQUARES[town][:2]
        if names[0] in TURNED: tx, tz = tz, -tx
        by = np.array([tx + 50.0]), np.array([tz + 1340.0])  # just outside the town, where the road comes in
        lift = float(sample((xs[0], zs[0], 5, H), *by)[0] - sample(D["height_"], *by)[0])
    if names[0] in TURNED:
        turned(leg, True)
        H, C, axes = H[::-1].T, C[::-1].T, (-zs[::-1], xs)
    if town == "stigamo": road_loop.close(leg, H, C, axes)
    for name in squares: square(leg, H, C, axes, name, *ROAD[name], base, D["attribution"])
    if town in TOWNS[1:]: print(f"{town} stands {masl(town) - base + lift:.1f} m over Moheda's zero (areas.gd ROADS)")


def square(W, H, C, axes, name, ox, oz, base, attribution):  # one of the game's squares out of it, as build_world.py writes them
    xs, zs = axes
    at = lambda q: [round(q[0] - ox, 1), round(q[1] - oz, 1)]
    inside = lambda q, m=0: max(abs(q[0] - ox), abs(q[1] - oz)) <= ROAD_HALF + m
    def runs(p):
        near = [any(inside(q, 100) for q in p[max(0, i - 1):i + 2]) for i in range(len(p))]
        out, cur = [], []
        for q, n in zip(p, near):
            if n: cur.append(q)
            elif cur: out.append(cur); cur = []
        return [q for q in out + [cur] if len(q) > 1 and any(inside(s, 100) for s in q)]
    D = {"b": [[b[0], [at(q) for q in b[1]], *b[2:]] for b in W["b"] if any(map(inside, b[1]))], "r": [[r[0], [at(q) for q in p], *r[2:]] for r in W["r"] for p in runs(r[1])]}
    D["rail"] = [[at(q) for q in p] for w in W["rail"] for p in runs(w)]
    D["levels"] = {}
    for k in ("river", "stream"):
        parts = [p for w in W[k] for p in runs(w)]
        D[k], D["levels"][k] = [[at(q) for q in p] for p in parts], [[round(q[2], 2) for q in p] for p in parts]
    lakes = [p for p in W["water"] if any(map(inside, p))]
    D["water"], D["levels"]["water"] = [[at(q) for q in p] for p in lakes], [[round(q[2], 2) for q in p[:-1]] for p in lakes]
    for k in ("forest", "platform"): D[k] = [[at(q) for q in p] for p in W[k] if any(map(inside, p))]
    D["areas"] = [[a[0], [at(q) for q in a[1]]] for a in W["areas"] if any(map(inside, a[1]))]
    for k, i in POINTS.items(): D[k] = [q[:i] + at(q[i:i + 2]) + q[i + 2:] for q in W[k] if inside(q[i:i + 2])]
    D |= {"bus_lines": [], "bus_lines_source": "", "bus_network": "", "area": {"name": name, "lat": 57.00436, "lon": 14.57281, "tile": [0, 0], "origin": [ox, oz]}, "attribution": attribution}
    i, j, n = int(ox - ROAD_HALF - 30 - xs[0]) // 5, int(oz - ROAD_HALF - 30 - zs[0]) // 5, (2 * ROAD_HALF + 60) // 5 + 1
    h = H[j:j + n, i:i + n]
    assert h.shape == (n, n) and (h > 0).all(), name
    D["height"] = {"x0": -ROAD_HALF - 30, "step": 5, "n": n, "base_masl": base, "src": "lm", "dm": np.round((h - base) * 10).astype(int).ravel().tolist(), "half": ROAD_HALF}
    i, j, n = int(ox - ROAD_HALF - xs[0]) // 10, int(oz - ROAD_HALF - zs[0]) // 10, 2 * ROAD_HALF // 10 + 1
    D["cover"] = {"x0": -ROAD_HALF, "step": 10, "n": n, "c": C[j:j + n, i:i + n].ravel().tolist()}
    json.dump(D, open(f"data/{name}.json", "w"), separators=(",", ":"))
    print(f"{name}: {len(D['b'])} buildings, {len(D['r'])} ways, {len(D['rail'])} tracks, {len(D['water'])} lakes")


if __name__ == "__main__": main()
