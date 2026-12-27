"""A stretch of country taken out of the road Moheda-Vrigstad (D-037, Experiment): what lies past the cut moves up to it, as it is and never turned.

South of the line z = LINE the land is the real one, north of it that BY further on. The road has the same direction in both places and lies in forest there.
Heights are never lifted: the country past the cut keeps its real height above the sea, so lakes and railways meet, and the ground (the road with it) climbs
or falls over SOUTH metres instead. West of the road the land is stretched sideways so that the railway meets itself in one wide curve, houses and bridges with it.
Squares, collision, plants, the paper map: nothing else knows of the cut.

Usage (from game/, needs numpy):
  python3 tools/build_world.py mv03 --at=640,-5170,2580 > /tmp/a.json        the country before the cut
  python3 tools/build_world.py mv03 --at=1958,-7750,2580 > /tmp/b.json       the same square BY further on
  python3 tools/road_cut.py /tmp/a.json /tmp/b.json && python3 tools/road_seams.py      writes data/mv02.json and mv03.json
  python3 tools/build_world.py --overview > data/road_map.json && python3 tools/road_cut.py --overview       the paper map
"""
import json, math, sys
import numpy as np
from road_seams import CUT_LINE, CUT_BY, ROAD_HALF, SQUARES

MID, HALF = (640, -5170), 2580  # what both files show, in the game's metres
SOUTH, NORTH = 1000.0, 262.0  # over how far the ground goes from one height to the other each side: north no further than the next square's margin
RAIL_FROM, RAIL_BEND = -430.0, 1600.0  # the railway leaves its own line here, just past the bridge of road 126, in a curve of this radius to the squares' end
RAIL_ROOM = 1400.0  # how far to its west the land gives way
# Road 30 lies 1.4 km further west past the cut and is no part of it: from the line it goes west of the lake and out to its own place (game's metres)
ROAD_30 = [(2786, -6168), (2792, -6090), (2822, -5860), (2848, -5650), (2880, -5460), (2960, -5330), (3080, -5240), (3230, -5170), (3420, -5100), (4000, -4800), (4790, -4069)]
PAIR = 150.0  # a small road that comes to the line this near another one's end joins it, over EASE
EASE = 300.0
STOP = 60.0  # one that meets nothing ends this far before it, in the forest
LINE = CUT_LINE - MID[1]
END = CUT_LINE - 292 - MID[1]  # the squares' north side
MARGIN = 30
BIG = ("trunk", "primary", "secondary")
CARS = BIG + ("tertiary", "unclassified", "residential", "service", "living_street", "track")
POINTS = {"signals": 0, "towers": 1, "poi": 2, "ctl": 1, "stops": 2, "refs": 1, "limits": 0}  # where in the row x stands


def fall(d, reach):  # 1 at the line, 0 at reach, level at both ends
    return .5 + .5 * np.cos(np.pi * np.clip(np.abs(d) / reach, 0, 1))


def cut_line(p, side):  # a way's parts on one side (1: south of the line, -1: north); a part's end on the line lies just on it. Points may carry more than x and z
    out, cur = [], []
    for a, b in zip(p, p[1:] + [None]):
        ina = (a[1] - LINE) * side > 0
        if ina: cur.append(list(a))
        if b is not None and ina != ((b[1] - LINE) * side > 0):
            t = (LINE - a[1]) / (b[1] - a[1])
            cur.append([u + (v - u) * t for u, v in zip(a, b)]); cur[-1][1] = LINE
            if ina: out.append(cur); cur = []
        elif b is None and cur: out.append(cur)
    return [q for q in out if len(q) > 1]


assert cut_line([[0, LINE + 10], [0, LINE - 10], [5, LINE - 10], [5, LINE + 30]], 1) == [[[0, LINE + 10], [0, LINE]], [[5, LINE], [5, LINE + 30]]]


def cut_area(p, side):  # the same for a closed outline (its last point is its first)
    out, q = [], p[:-1]
    for a, b in zip(q, q[1:] + q[:1]):
        ina, inb = ((s[1] - LINE) * side >= 0 for s in (a, b))
        if ina: out.append(list(a))
        if ina != inb:
            t = (LINE - a[1]) / (b[1] - a[1])
            out.append([u + (v - u) * t for u, v in zip(a, b)]); out[-1][1] = LINE
    return out + [out[0]] if len(out) > 2 else []


def dense(p, step=20.0):  # points no further apart than step, where the land moves
    out = [p[0]]
    for a, b in zip(p, p[1:]):
        n = max(1, math.ceil(math.dist(a[:2], b[:2]) / step)) if END - 100 < min(a[1], b[1]) < RAIL_FROM else 1
        out += [[u + (v - u) * k / n for u, v in zip(a, b)] for k in range(1, n + 1)]
    return out


def shore(q, p):  # metres from each point of the grids q = (x, z) to an outline, 0 inside
    x, z = q
    d, inside = np.full(x.shape, 1e9), np.zeros(x.shape, bool)
    for a, b in zip(p, p[1:]):
        dx, dz = b[0] - a[0], b[1] - a[1]
        t = np.clip(((x - a[0]) * dx + (z - a[1]) * dz) / max(dx * dx + dz * dz, 1e-6), 0, 1)
        d = np.minimum(d, np.hypot(a[0] + dx * t - x, a[1] + dz * t - z))
        if dz: inside ^= ((a[1] > z) != (b[1] > z)) & (x < dx * (z - a[1]) / dz + a[0])
    return np.where(inside, 0, d)


def curve(P, step=25.0):  # a smooth line through points (Catmull-Rom)
    P = np.array([2 * np.array(P[0]) - P[1], *P, 2 * np.array(P[-1]) - P[-2]], dtype=float)
    out = [P[1]]
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        for t in np.linspace(0, 1, math.ceil(math.dist(b, c) / step) + 1)[1:]:
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return [[float(x), float(z)] for x, z in out]


def tracks(D, z0, z1):  # where the railway runs, x for z: both tracks' middle
    return np.poly1d(np.polyfit(*np.array([(q[1], q[0]) for w in D["rail"] for q in dense([list(u) for u in w]) if z0 < q[1] < z1]).T, 5))


def rail(A):  # its new line
    old = tracks(A, LINE - 250, RAIL_FROM + 200)
    x, slope = old(RAIL_FROM), -old.deriv()(RAIL_FROM)
    def at(z):
        s = np.maximum(RAIL_FROM - np.asarray(z, dtype=float), 0)
        return x + slope * s - s * s / (2 * RAIL_BEND)
    return at


def stretch(A, side, new):
    z0, z1 = (LINE - 60, RAIL_FROM) if side > 0 else (END - 100, LINE + 60)
    old = tracks(A, z0 - 150, z1 + 150)
    road = sorted((q[1], q[0]) for r in A["r"] if r[0] == "secondary" for q in dense(r[1]) if LINE - 60 < q[1] < RAIL_FROM + 60)
    rz, rx = np.array(road).T
    def moved(x, z):  # the railway to its new line, the land beside it less and less: to the road, or past the line to the next square, which is as it is
        if z >= z1: return x
        z = max(z, z0)
        o = float(old(z))
        stop = max(np.interp(z, rz, rx) - 15 if side > 0 else SQUARES["mv05"][0] - ROAD_HALF - MARGIN - MID[0], o + 1)
        return x + np.interp(x, [o - RAIL_ROOM, o - 6, o + 6 if o + 6 < stop else o, stop], [0, 1, 1, 0]) * (float(new(z)) - o)
    def grid(name, step, near):
        g = A[name]
        key = "dm" if name == "height" else "c"
        v = np.array(g[key], dtype=float).reshape(g["n"], g["n"])
        xs = g["x0"] + g["step"] * np.arange(g["n"])
        for j, z in enumerate(xs):
            if z0 < z < z1:
                at = np.interp(xs, moved(xs, z), xs)  # where the land now at xs lay
                v[j] = v[j][np.clip(np.round((at - xs[0]) / step), 0, len(xs) - 1).astype(int)] if near else np.interp(at, xs, v[j])
        g[key] = v
    grid("height", 5, False)
    grid("cover", 10, True)
    B = A["b"]
    for b in B:
        x, z = np.mean(np.array(b[1])[:-1], 0)
        d = float(moved(x, z)) - x
        b[1] = [[q[0] + d, q[1]] for q in b[1]]
    line = lambda p: [[float(moved(q[0], q[1]))] + list(q[1:]) for q in dense(p)]
    for r in A["r"]: r[1] = line(r[1])
    for k in ("rail", "platform", "forest"): A[k] = [line(p) for p in A[k]]
    for a in A["areas"]: a[1] = line(a[1])
    for k in ("river", "stream"): A[k] = [line(p) for p in A[k]]
    A["water"] = [line(p) for p in A["water"]]
    for k, i in POINTS.items():
        for q in A[k]: q[i] = float(moved(q[i], q[i + 1]))


def bay(p, side, open_):  # a lake's side that the cut made, straight: the shore wanders in from it, but not where water goes on over the line (open_, x)
    out = []
    for a, b in zip(p, p[1:]):
        out.append(a)
        if a[1] != LINE or b[1] != LINE: continue
        n = math.ceil(abs(b[0] - a[0]) / 12)
        for i in range(1, n):
            x = a[0] + (b[0] - a[0]) * i / n
            deep = 34 + 16 * math.sin(x / 61) + 11 * math.sin(x / 27 + 2) + 5 * math.sin(x / 11)
            deep = min(deep, .5 * abs(x - a[0]), .5 * abs(x - b[0])) * min([1.0] + [max(0.0, min(1.0, (abs(x - o) - 25) / 60)) for o in open_])
            out.append([x, LINE + side * deep, a[2] + (b[2] - a[2]) * i / n])
    return out + [p[-1]]


def load(path, side, new=None):
    D = json.load(open(path))
    for k in ("river", "stream"): D[k] = [[list(q) + [l] for q, l in zip(p, L)] for p, L in zip(D[k], D["levels"][k])]  # a point and its level go together
    D["water"] = [[list(q) + [l] for q, l in zip(p, L + L[:1])] for p, L in zip(D["water"], D["levels"]["water"])]
    new = new or rail(D)
    stretch(D, side, new)
    D["b"] = [b for b in D["b"] if (min(q[1] * side for q in b[1]) - LINE * side) > 5]
    out = []
    for r in D["r"]: out += [[r[0], p] + r[2:] for p in cut_line(r[1], side)]
    D["r"] = out
    for k in ("rail", "river", "stream"): D[k] = [q for p in D[k] for q in cut_line(p, side)]
    for k in ("water", "forest", "platform"): D[k] = [q for p in D[k] if (q := cut_area(p, side) if p[0][:2] == p[-1][:2] else (cut_line(p, side) or [[]])[0])]
    D["areas"] = [[a[0], q] for a in D["areas"] if (q := cut_area(a[1], side))]
    for k, i in POINTS.items(): D[k] = [q for q in D[k] if (q[i + 1] - LINE) * side > 0]
    return D, new


def meet(p, road):  # a small road that crosses the new piece of road 30 ends there, in a junction: what went on to the line lay beside it. Returns the road with the junction in it
    for n, (a, b) in enumerate(zip(p, p[1:])):
        for m, (c, d) in enumerate(zip(road, road[1:])):
            u, v, w = (b[0] - a[0], b[1] - a[1]), (d[0] - c[0], d[1] - c[1]), (c[0] - a[0], c[1] - a[1])
            k = u[0] * v[1] - u[1] * v[0]
            if not k: continue
            t, s = (w[0] * v[1] - w[1] * v[0]) / k, (w[0] * u[1] - w[1] * u[0]) / k
            if not (0 <= t <= 1 and 0 <= s <= 1): continue
            q = [a[0] + u[0] * t, a[1] + u[1] * t]
            p[:] = p[:n + 1] + [q] if abs(p[-1][1] - LINE) < abs(p[0][1] - LINE) else [q] + p[n + 1:]
            return road[:m + 1] + [q[:]] + road[m + 1:]
    return road


def join(A, B):  # what comes to the line from both sides meets there
    ends = lambda D, k: [(w, w[1] if k == "r" else w, i) for w in D[k] for i in (0, -1) if (w[1] if k == "r" else w)[i][1] == LINE]
    kind = lambda w: "rail" if not isinstance(w[0], str) else "big" if w[0] in BIG and w[0] == "secondary" else "car" if w[0] in CARS else "path"
    for k in ("rail", "r"):
        a, b = ends(A, k), ends(B, k)
        pairs = sorted((abs(p[i][0] - q[j][0]), m, n) for m, (w, p, i) in enumerate(a) for n, (v, q, j) in enumerate(b) if kind(w) == kind(v))
        da, db = set(), set()
        moves = {}
        for d, m, n in pairs:
            if d > PAIR or m in da or n in db: continue
            da.add(m); db.add(n)
            to, (w, p, i) = b[n][1][b[n][2]][0], a[m]
            print(f"{k} {w[0] if k == 'r' else ''} meets {b[n][0][0] if k == 'r' else ''} at x {to + MID[0]:.0f}, moved {d:.1f} m")
            by = to - p[i][0]
            for q in p: moves[(q[0], q[1])] = by * float(fall(q[1] - LINE, EASE))  # it swings over to it, a junction on it too
        for w in A[k]:
            for q in (w[1] if k == "r" else w): q[0] += moves.get((q[0], q[1]), 0.0)
        for D, e, done in ((A, a, da), (B, b, db)):
            for m, (w, p, i) in enumerate(e):
                if m in done or (k == "r" and w[0] == "primary"): continue
                print(f"{k} {w[0] if k == 'r' else ''} at x {p[i][0] + MID[0]:.0f} meets nothing: it ends in the forest")
                while len(p) > 1 and abs(p[i][1] - LINE) < STOP: p.pop(i)
        if k == "r":
            (w, p, i), = [e for e in b if e[0][0] == "primary"]
            w[2:] = next(r for r in json.load(open("data/mv05.json"))["r"] if r[0] == "primary")[2:]  # as wide and busy as just north of here
            swing = [q for q in curve([(x - MID[0], z - MID[1]) for x, z in ROAD_30]) if q[0] < HALF + 100]
            for r in A[k]: swing = meet(r[1], swing)
            p[len(p) if i else 0:len(p) if i else 0] = swing[1:] if i else swing[:0:-1]
            c = A["cover"]
            CX, CZ = np.meshgrid(*[c["x0"] + c["step"] * np.arange(c["n"])] * 2)
            near = np.min([np.hypot(CX - x, CZ - z) for x, z in dense(swing, 10.0)], 0)
            c["c"][near < 9] = 53  # NMD's class for a road: no field, wall or forest over it
        A[k] = [w for w in A[k] + B[k] if len(w[1] if k == "r" else w) > 1]


def ground(A, B):
    h = A["height"]
    xs = h["x0"] + h["step"] * np.arange(h["n"])
    a, b = A["height"]["dm"] / 10, B["height"]["dm"] / 10 + (B["height"]["base_masl"] - h["base_masl"])
    j = int(round((LINE - xs[0]) / h["step"]))
    lakes = lambda D: [p for p in D["water"] if min(abs(q[1] - LINE) for q in p) < 1 and max(q[0] for q in p) - min(q[0] for q in p) > 100]
    lake = np.zeros(len(xs))  # how near a lake past the line is, along x: there the south takes the whole step, else its share of it
    for p in lakes(B):
        on = [q[0] for q in p if abs(q[1] - LINE) < 1]
        lake = np.maximum(lake, 1 - np.clip(np.maximum(min(on) - xs, xs - max(on)) / 150, 0, 1))
    share = SOUTH / (SOUTH + NORTH)
    share = share + (1 - share) * lake
    k = np.exp(-.5 * (np.arange(-30, 31) / 8) ** 2); k /= k.sum()
    step = b[j] - a[j]
    d = (xs - xs[j])[:, None]
    X, Z = np.meshgrid(xs, xs)
    def up(v, reach):  # the lie of the land goes over gently, its bumps at once: else they became ridges
        slow = np.convolve(np.pad(v, 30, "edge"), k, "valid")
        return slow * fall(d, reach) + (v - slow) * fall(d, 40.0)
    sa, sb = np.where(d >= 0, up(step * share, SOUTH), 0), None
    for D, s in ((A, sa), (B, None)):
        if s is None: s = sb = np.where(d <= 0, up(a[j] + sa[j] - b[j], NORTH), 0)
        for p in D["water"]:  # a lake stays level: it moves in one piece
            x0, x1, z0, z1 = (f(q[i] for q in p) for i in (0, 1) for f in (min, max))
            i0, i1, j0, j1 = (int(np.clip((v - xs[0]) / h["step"], 0, len(xs) - 1)) for v in (x0 - 130, x1 + 130, z0 - 130, z1 + 130))
            box = np.s_[j0:j1 + 1, i0:i1 + 1]
            if not np.abs(s[box]).max() > .05: continue
            w = shore((X[box], Z[box]), p)
            own = 0.0 if D is B and p in lakes(D) else float(np.mean(s[box][w <= 5])) if (w <= 5).any() else None
            if own is None: continue
            keep = 1 - np.clip((w - 10) / 110, 0, 1); keep = keep * keep * (3 - 2 * keep)
            s[box] = s[box] * (1 - keep) + own * keep
            for q in p: q[2] += own
        for w in (w for k in ("river", "stream") for w in D[k]):
            for q in w: q[2] += float(s[int(np.clip(round((q[1] - xs[0]) / h["step"]), 0, len(xs) - 1)), int(np.clip(round((q[0] - xs[0]) / h["step"]), 0, len(xs) - 1))])
            for q, r in zip(w, w[1:]): r[2] = min(q[2], r[2])  # it still runs downhill
    g = np.where(d >= 0, a + sa, b + sb)
    c = A["cover"]
    cz = c["x0"] + c["step"] * np.arange(c["n"])
    c["c"] = np.where((cz >= LINE)[:, None], c["c"], B["cover"]["c"]).astype(int)
    CX, CZ = np.meshgrid(cz, cz)
    open_ = [q[0] for w in A["river"] + A["stream"] for q in (w[0], w[-1]) if q[1] == LINE]
    for D, side in ((A, 1), (B, -1)):
        for p in lakes(D):
            whole = [q[:] for q in p]
            p[:] = bay(p, side, open_)
            dry = lambda x, z: np.where((shore((x, z), whole) == 0) & ((z - LINE) * side >= 0) & (np.abs(z - LINE) < 90), shore((x, z), p), 0)
            row = np.s_[max(0, j - 18):j + 19]
            lift = np.minimum(dry(X[row], Z[row]) * .08, 2.0)  # what was lake bed becomes shore, and forest like that across the line
            edge = lift[18]
            g[row] += np.where((Z[row] - LINE) * side >= 0, lift, edge * fall(Z[row] - LINE, 60.0))
            y, x = np.nonzero(dry(CX, CZ) > 0)
            back = np.clip(np.round((2 * LINE - cz[y] - side * 10 - cz[0]) / c["step"]).astype(int), 0, c["n"] - 1)
            c["c"][y, x] = c["c"][back, x]
    h["dm"] = np.round(g * 10).astype(int)
    print(f"the ground's step at the line: {step.min():.0f} to {step.max():.0f} m; steepest it is moved {max(np.abs(np.diff(sa[j:], axis=0)).max(), np.abs(np.diff(sb[: j + 1], axis=0)).max()) / h['step'] * 100:.0f} %")


def square(W, name):  # one of the game's squares out of it, as build_world.py cuts them
    old = json.load(open(f"data/{name}.json"))
    ox, oz = SQUARES[name][0] - MID[0], SQUARES[name][1] - MID[1]
    at = lambda q: [round(q[0] - ox, 1), round(q[1] - oz, 1)]
    inside = lambda q, m=0: max(abs(q[0] - ox), abs(q[1] - oz)) <= ROAD_HALF + m
    def runs(p):
        near = [any(inside(q, 100) for q in p[max(0, i - 1):i + 2]) for i in range(len(p))]
        out, cur = [], []
        for q, n in zip(p, near):
            if n: cur.append(q)
            elif cur: out.append(cur); cur = []
        return [q for q in out + [cur] if len(q) > 1 and any(inside(s, 100) for s in q)]
    D = dict(old)
    D["b"] = [[b[0], [at(q) for q in b[1]]] + b[2:] for b in W["b"] if any(map(inside, b[1]))]
    D["r"] = [[r[0], [at(q) for q in p]] + r[2:] for r in W["r"] for p in runs(r[1])]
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
    for k, m, v in (("height", MARGIN, "dm"), ("cover", 0, "c")):
        g, o = W[k], dict(old[k])
        i, j = (round((c - ROAD_HALF - m - g["x0"]) / g["step"]) for c in (ox, oz))
        assert o["n"] == 2 * (ROAD_HALF + m) // g["step"] + 1 and i >= 0 and j >= 0
        o[v] = g[v][j:j + o["n"], i:i + o["n"]].ravel().tolist()
        if k == "height": o["base_masl"] = g["base_masl"]
        D[k] = o
    json.dump(D, open(f"data/{name}.json", "w"), separators=(",", ":"))
    print(f"{name}: {len(D['b'])} buildings, {len(D['r'])} ways, {len(D['rail'])} tracks, {len(D['water'])} lakes")


def overview():  # the same cut in the paper map's country round the road, data/road_map.json as build_world.py --overview writes it
    import base64, zlib
    D = json.load(open("data/road_map.json"))
    c = D["cover"]
    v = np.frombuffer(zlib.decompress(base64.b64decode(c["z"])), np.uint8).reshape(-1, c["n"])
    n, row = round(CUT_BY[1] / c["step"]), round((CUT_LINE - c["z0"]) / c["step"])
    past = v[:row - n]
    x = np.arange(c["n"]) - round(CUT_BY[0] / c["step"])
    past = np.where((x >= 0) & (x < c["n"]), past[:, np.clip(x, 0, c["n"] - 1)], 0).astype(np.uint8)  # 0: paper
    c["z0"] += n * c["step"]
    c["z"] = base64.b64encode(zlib.compress(np.vstack([past, v[row:]]).tobytes(), 9)).decode()
    global LINE
    ways = []
    swing = curve(ROAD_30, 200.0)
    for k, ref, p in D["ways"]:
        LINE = CUT_LINE
        if k == "rail": p = [[u + (v - u) * i / n for u, v in zip(a, b)] for a, b in zip(p, p[1:]) for n in [math.ceil(math.dist(a, b) / 100)] for i in range(n)] + [p[-1]]
        for q in cut_line(p, 1):
            if k == "rail": q = [[u - 160 * float(fall(w - CUT_LINE, 570)), w] for u, w in q]  # what stretch() moves the railway
            if ref == "30":
                q = [e for e in q if e[1] > ROAD_30[-1][1]]
                if swing and q: q, swing = (swing[:-1] + q if q[0][1] < q[-1][1] else q + swing[-2::-1]), []
            if len(q) > 1: ways.append([k, ref, q])
        LINE = CUT_LINE - CUT_BY[1]
        for q in cut_line(p, -1): ways.append([k, ref, [[u + CUT_BY[0] + (172 * float(fall(w + CUT_BY[1] - CUT_LINE, 1000)) if k == "rail" else 0), w + CUT_BY[1]] for u, w in q]])
    D["ways"] = [[k, ref, [[round(u), round(w)] for u, w in p]] for k, ref, p in ways]
    json.dump(D, open("data/road_map.json", "w"), separators=(",", ":"), ensure_ascii=False)


def main():
    if sys.argv[1:] == ["--overview"]: return overview()
    A, new = load(sys.argv[1], 1)
    B, _ = load(sys.argv[2], -1, new)
    ground(A, B)
    join(A, B)
    for k in ("b", "river", "stream", "water", "forest", "platform", "areas", *POINTS): A[k] = A[k] + B[k]
    for name in ("mv02", "mv03"): square(A, name)


if __name__ == "__main__": main()
