"""Moves the pieces of a road (world/areas.gd ROADS, D-037) together: where one's road leaves its square, the next one's comes in.

Usage (from game/, after tools/build_world.py hjalmseryd > data/hjalmseryd.json): python3 tools/join_road.py
Prints each piece's centre and height for ROADS, and shapes the ground of the pieces between the towns. The road decides: it gets an even line of its
own from one town's road to the other's, and the ground is cut or filled to it. Along a seam the ground takes the town's heights, and within BAND
metres it goes back to its own. A lake or stream the seam cuts goes on into the piece, REACH metres at most. The
towns' own data is never touched. Run it on a freshly built piece, never twice (it stops at water it has put there itself). Needs numpy.
"""
import json, math
import numpy as np

ROAD = [("moheda", None, "tertiary"), ("hjalmseryd", "primary", "primary"), ("vrigstad", "primary", None)]  # name, the class of the road where it comes in from the south, and where it leaves to the north
BAND = 200.0
SEAT = {"vrigstad": .04}  # measured (tests/test_road.gd): the generator evens a road out over less where a way ends, so this town's road came out that much too low
REACH = 150.0
SHORE = 40.0  # the ground beside such water goes back to the piece's own over this
RUN = 60.0  # the road's own line is the ground evened out over about this far along it: it does not follow every bump the laser saw
ROADBED = 10.0  # level this far from the road's middle
SLOPE = 1 / 3  # and from there the ground is cut or filled to the road, never steeper than this


def crossing(D, side, kind):  # [x where the road of that class crosses the south (1) or north (-1) edge, how far x goes per metre z there]
    z = -D["height"]["x0"] * side
    out = [(a[0] + (z - a[1]) / (b[1] - a[1]) * (b[0] - a[0]), (b[0] - a[0]) / (b[1] - a[1])) for r in D["r"] if r[0] == kind for a, b in zip(r[1], r[1][1:]) if (a[1] - z) * (b[1] - z) <= 0 and a[1] != b[1]]
    out = [c for c in out if abs(c[0]) < -D["height"]["x0"]]
    assert len(out) == 1, f"{len(out)} roads of class {kind} over the edge: {out}"
    return out[0]


def grid(D): return np.array(D["height"]["dm"], dtype=float).reshape(D["height"]["n"], -1) / 10


def carried(D, k, side, base):  # the neighbour's water of kind k that the seam on its side (1 south, -1 north) cuts: [points out to REACH, level m a.s.l. per point]
    edge = -D["height"]["x0"]
    ground, xs = grid(D)[-1 if side > 0 else 0] + base, D["height"]["x0"] + np.arange(D["height"]["n"]) * D["height"]["step"]
    out = []
    for i, p in enumerate(D[k]):
        s = [q[1] * side - edge for q in p]
        if not min(s) < 0 < max(s): continue
        at = [a[0] + (b[0] - a[0]) * u / (u - v) for a, b, u, v in zip(p, p[1:], s, s[1:]) if u * v < 0]
        if min(abs(x) for x in at) > edge: continue
        L = D["levels"][k][i] if "levels" in D else [float(np.interp(np.linspace(min(at), max(at), 9), xs, ground).min()) - .5] * len(p)  # Moheda's data has no levels: they stand .5 m under the ground
        q, l = [], []
        for a, b, u, v, m, n in zip(p, p[1:], s, s[1:], L, L[1:]):
            if u <= REACH: q.append(a); l.append(m)
            if (u - REACH) * (v - REACH) < 0:
                f = (REACH - u) / (v - u)
                q.append([round(a[0] + (b[0] - a[0]) * f, 1), round(a[1] + (b[1] - a[1]) * f, 1)]); l.append(m + (n - m) * f)
        if s[-1] <= REACH: q.append(p[-1]); l.append(L[-1])
        if k == "water" and q[0] != q[-1]: q.append(q[0]); l.append(l[0])
        out.append((q, l))
    return out


def off(X, Z, p, solid):  # metres from each grid point to the line p; 0 in it when it is a lake
    d, inside = np.full(X.shape, 1e9), np.zeros(X.shape, bool)
    for a, b in zip(p, p[1:]):
        ex, ez = b[0] - a[0], b[1] - a[1]
        t = np.clip(((X - a[0]) * ex + (Z - a[1]) * ez) / max(ex * ex + ez * ez, 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(X - a[0] - t * ex, Z - a[1] - t * ez))
        if ez: inside ^= ((a[1] > Z) != (b[1] > Z)) & (X < a[0] + ex * (Z - a[1]) / ez)
    return np.where(inside, 0, d) if solid else d


def level(H, x0, step, x, z):  # what the generator makes a road's level at a point: the mean over a disc (world/terrain.gd _roads)
    def h(x, z):
        i, j = (np.clip((v - x0) / step, 0, len(H) - 1.001) for v in (x, z))
        a, b = i.astype(int), j.astype(int)
        u, v = i - a, j - b
        return (H[b, a] * (1 - u) + H[b, a + 1] * u) * (1 - v) + (H[b + 1, a] * (1 - u) + H[b + 1, a + 1] * u) * v
    x, z = np.asarray(x, float), np.asarray(z, float)
    return (h(x, z) + sum(h(x + 9 * math.cos(k * math.tau / 8), z + 9 * math.sin(k * math.tau / 8)) for k in range(8))) / 9


def road_at(D, H, side, kind):  # the level the generator gives the road where it crosses that edge: along it the mean of every 3 m up to 15 m each way
    x, per = crossing(D, side, kind)
    t = np.arange(-5, 6) * 3 / math.hypot(1, per)
    return float(level(H, D["height"]["x0"], D["height"]["step"], x + t * per, side * -D["height"]["x0"] + t).mean())


def wide(D, side, kind):  # how wide the data says that road is at that edge
    return next(r[7] for r in D["r"] if r[0] == kind and min(q[1] * side for q in r[1]) < -D["height"]["x0"] <= max(q[1] * side for q in r[1]))


def line(D, kind):  # the piece's road of that class every 2 m, south to north
    ways = [r[1][:] for r in D["r"] if r[0] == kind]
    ways = [w if w[0][1] > w[-1][1] else w[::-1] for w in ways]
    ways.sort(key=lambda w: -w[0][1])
    p = [q for w in ways for q in w]
    out = []
    for a, b in zip(p, p[1:]):
        n = max(1, math.ceil(math.dist(a, b) / 2))
        out += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
    edge = -D["height"]["x0"]
    return np.array([q for q in out if abs(q[1]) <= edge])


def chain(data, H):  # each piece's centre and height, so that the road meets
    at = {ROAD[0][0]: (0.0, 0.0, 0.0)}
    for (a, _, up), (b, into, _) in zip(ROAD, ROAD[1:]):
        xa, xb = crossing(data[a], -1, up)[0], crossing(data[b], 1, into)[0]
        ox, oz, oy = at[a]
        at[b] = (ox + xa - xb, oz + data[a]["height"]["x0"] + data[b]["height"]["x0"], oy + road_at(data[a], H[a], -1, up) - road_at(data[b], H[b], 1, into) + SEAT.get(b, 0))
    return at


def main():
    data = {n: json.load(open(f"data/{n}.json")) for n, _, _ in ROAD}
    H = {n: grid(D) for n, D in data.items()}
    xs = {n: D["height"]["x0"] + np.arange(D["height"]["n"]) * D["height"]["step"] for n, D in data.items()}
    at = chain(data, H)
    for i, (n, _, _) in enumerate(ROAD):
        if i in (0, len(ROAD) - 1): continue
        D, h = data[n], H[n]
        base = D["height"]["base_masl"]
        assert not (D["river"] or D["stream"] or D["water"]), "has it been joined already? shortcut: a piece with water of its own needs its levels moved with the ground"
        ease = lambda q: 1 - np.clip(q, 0, 1) ** 2 * (3 - 2 * np.clip(q, 0, 1))
        X, Z = np.meshgrid(xs[n], xs[n])
        lift, wet = np.zeros_like(h), []
        for other, mine, row, side in ((ROAD[i - 1][0], -1, 0, -1), (ROAD[i + 1][0], 0, -1, 1)):
            O, dx, dz, dy = data[other], at[other][0] - at[n][0], at[other][1] - at[n][1], at[other][2] - at[n][2]
            step = np.interp(xs[n] - dx, xs[other], H[other][row]) + dy - h[mine]
            past = np.maximum(np.abs(xs[n] - dx) - xs[other][-1], 0) / BAND  # beyond the neighbour's corner nothing has to meet
            d = np.abs(xs[n] - xs[n][mine])
            lift += ease(d / BAND)[:, None] * (step * ease(past))[None, :]
            for k in ("river", "stream", "water"):
                for p, L in carried(O, k, side, O["height"]["base_masl"]):
                    wet.append((k, [[round(q[0] + dx, 1), round(q[1] + dz, 1)] for q in p], [round(l - O["height"]["base_masl"] + dy + base, 2) for l in L]))
            print(f"  to {other}: the ground moves by up to {np.abs(step * ease(past)).max():.1f} m")
        h = h + lift
        inland = lambda m: 1 - ease(np.minimum(Z - xs[n][0], xs[n][-1] - Z) / m)  # 0 at a seam, where the ground is the town's, 1 from m metres in
        for k, p, L in wet:
            D[k].append(p)
            D["levels"][k].append(L)
            h += (np.mean(L) + .5 - base - h) * ease(off(X, Z, p, k == "water") / SHORE) * inland(20)
            print(f"  {k} goes on into it at {p[0]}, {np.mean(L):.1f} m above the sea")
        assert ROAD[i][1] == ROAD[i][2], "shortcut: one road all through the piece"
        way = line(D, ROAD[i][1])
        x0, st = D["height"]["x0"], D["height"]["step"]
        raw = level(h, x0, st, way[:, 0], way[:, 1])
        ends = [road_at(data[ROAD[i - 1][0]], H[ROAD[i - 1][0]], -1, ROAD[i - 1][2]) + at[ROAD[i - 1][0]][2] - at[n][2], road_at(data[ROAD[i + 1][0]], H[ROAD[i + 1][0]], 1, ROAD[i + 1][1]) + at[ROAD[i + 1][0]][2] - at[n][2]]
        s = np.arange(len(way)) * 2.0
        kern = np.exp(-.5 * (np.arange(-90, 91) * 2 / RUN) ** 2)
        off_ = np.interp(s, [0, s[-1]], [raw[0], raw[-1]])  # evened out about the straight line between its ends, so the ends stay
        even = off_ + np.convolve(np.pad(raw - off_, 90, mode="reflect", reflect_type="odd"), kern / kern.sum(), "valid")
        far, who = np.full(h.shape, 1e9), np.zeros(h.shape, int)
        for k, (x, z) in enumerate(way):
            a, b = int((x - x0) / st), int((z - x0) / st)
            w = np.s_[max(b - 30, 0):b + 31, max(a - 30, 0):a + 31]
            d = np.hypot(X[w] - x, Z[w] - z)
            near = d < far[w]
            far[w][near], who[w][near] = d[near], k
        room = np.maximum(far - ROADBED, 0) * SLOPE
        miss = [ends[0] - even[0], ends[1] - even[-1]]
        for _ in range(8):  # until the generator lays the road at the towns' levels at both ends
            even += np.interp(s, [0, BAND, s[-1] - BAND, s[-1]], [miss[0], 0, 0, miss[1]])
            g = np.where(far < 1e8, np.clip(h, even[who] - room, even[who] + room), h)
            g = np.where(far <= ROADBED / 2, g, h + (g - h) * inland(40))
            miss = [ends[0] - road_at(D, g, 1, ROAD[i][1]), ends[1] - road_at(D, g, -1, ROAD[i][2])]
        assert max(map(abs, miss)) < .02, miss
        grade = lambda v: np.abs(np.diff(v[::10]) / 20)
        print(f"  the road: {s[-1]:.0f} m, cut {(h - g).max():.1f} m and filled {(g - h).max():.1f} m at most; steepest {grade(raw).max():.1%} before, {grade(even).max():.1%} now")
        D["height"]["dm"] = [int(round(v * 10)) for v in g.ravel()]
        H[n] = grid(D)
        D["ends"] = [wide(data[ROAD[i + s][0]], s, ROAD[i + s][2 if s < 0 else 1]) for s in (-1, 1)]  # [south, north]: the width the road here has to come to (WorldView._taper)
        json.dump(D, open(f"data/{n}.json", "w"), separators=(",", ":"))
    for n, (x, z, y) in chain(data, H).items(): print(f'["{n}", {-data[n]["height"]["x0"]:.1f}, {x:.1f}, {z:.1f}, {y:.3f}]')  # again: whole decimetres moved the road by some centimetres


main()
