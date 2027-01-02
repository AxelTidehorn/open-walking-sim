"""The railways whole again where the road's cuts (road_seams.py, D-038) left them in pieces. Two things, both after road_join.py and road_seams.py:
 - the Alvesta-Horda line is laid through the square it has to cross (THROUGH), in a cutting, with the big roads on bridges over it;
 - on the paper map (data/road_map.json) the squares' own tracks are drawn where there are squares, the real ones near them, and further off the lines of the
   drawing of Sweden (sweden_map.json), which hang together. LINKS joins them by hand, and what then still ends nowhere is taken away.

Usage (from game/, needs numpy): python3 tools/rail_links.py      (a square that has its track is left alone; the paper map is done by build_world.py --overview too)
"""
import json, math
import numpy as np
from road_seams import SQUARES

THROUGH = {"vn05": [(-4260, 3330), (-3590, 4810), (-2610, 6650), (-2080, 8890)]}  # on the real line east of Horda, over road 25, and on the real line west of Alvesta
UNDER, GRADE, SIDE = 6.8, .012, 2.0  # m from a road down to the track under it; steepest; the cutting's sides, 1 to this
LINKS = [THROUGH["vn05"],
    [(624, 4150), (627, 5425)],  # the main line south of Moheda, just outside the squares
    [(3500, 11330), (4100, 11850)], [(16750, 12900), (18980, 12370)],  # Alvesta-Växjö, and east of Växjö
    [(25650, 19600), (26900, 22900), (29000, 23300), (30000, 22450)],  # on to Emmaboda
    [(29200, 23600), (28000, 27600)],  # Emmaboda-Karlskrona
    [(46300, 7600), (47330, 4600)],  # north of Kalmar
    [(-3300, 14900), (-8400, 17700)],  # the main line south of Alvesta
    [(4600, -18700), (4800, -20700), (4300, -23000)],  # and north of Lammhult, to Nässjö
    [(-18688, -15745), (-20800, -17300)], [(-18109, -15754), (-17000, -17600)],  # north of Värnamo
    [(-12190, -35200), (-12000, -37250)],  # Vaggeryd-Jönköping, north of the squares
    [(2650, -32990), (4500, -34200), (5340, -34500)], [(500, -42300), (0, -40000), (1500, -37900), (4400, -35800)]]  # to Nässjö from Vaggeryd and from Jönköping
LEFT = (5200, -27000, 16000, -18800)  # the real main line on from the cut there, which LINKS leads to Nässjö instead
NEAR, SHEET = 2600.0, (-21000, -53000, 54000, 32000)


def evenly(p, step):
    p = np.array(p, float)[:, :2]
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    u = np.linspace(0, s[-1], max(2, math.ceil(s[-1] / step) + 1))
    return np.c_[np.interp(u, s, p[:, 0]), np.interp(u, s, p[:, 1])]


def curve(points, a, b, step=20.0):  # an even line through the points; a and b: which way it runs at its two ends
    p = np.array(points, float)
    chord = np.hypot(*np.diff(p, axis=0).T)
    way = [np.array(a, float)] + [(p[i + 1] - p[i - 1]) for i in range(1, len(p) - 1)] + [np.array(b, float)]
    way = [w / np.hypot(*w) for w in way]
    out = []
    for i, l in enumerate(chord):
        u = np.linspace(0, 1, max(8, int(l / step)))[:, None]
        out.append((2 * u**3 - 3 * u**2 + 1) * p[i] + (u**3 - 2 * u**2 + u) * way[i] * l + (3 * u**2 - 2 * u**3) * p[i + 1] + (u**3 - u**2) * way[i + 1] * l)
    return np.vstack([out[0]] + [o[1:] for o in out[1:]])


def join(points, lines):  # from one line to another: starts and ends on them, in their direction
    ends = []
    for q, to in ((points[0], points[1]), (points[-1], points[-2])):
        d, c, t = min((math.dist(q, c), tuple(c), tuple(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])) for p in lines for i in [np.hypot(*(p - q).T).argmin()] for c in [p[i]])
        assert d < 900, f"no railway near {q}: {d:.0f} m"
        ends.append((c, np.array(t) * (1 if np.dot(t, np.subtract(to, c)) > 0 else -1)))
    return curve([ends[0][0], *points[1:-1], ends[1][0]], ends[0][1], -ends[1][1])


def chained(lines):  # pieces that meet end to end made one, where only two meet
    lines = [[tuple(q[:2]) for q in l] for l in lines if len(l) > 1]
    at = {}
    for n, l in enumerate(lines):
        for q in (l[0], l[-1]): at.setdefault(q, []).append(n)
    for q, two in at.items():
        if len(two) != 2 or two[0] == two[1]: continue
        a, b = (lines[n] for n in two)
        l = (a if a[-1] == q else a[::-1]) + (b if b[0] == q else b[::-1])[1:]
        lines[two[0]], lines[two[1]] = l, []
        at[l[-1]] = [two[0] if n == two[1] else n for n in at[l[-1]]]
    return [l for l in lines if l]


assert chained([[(0, 0), (1, 0)], [(2, 0), (1, 0)], [(2, 0), (3, 0)], [(3, 0), (4, 0)], [(3, 0), (3, 1)]])[0] == [(0, 0), (1, 0), (2, 0), (3, 0)]


def soft(p, far=500.0):  # the drawing's corners evened out, the ends where they are
    k = np.exp(-.5 * (np.arange(-75, 76) * 20 / far) ** 2)
    e = np.vstack([2 * p[0] - np.array([p[min(i, len(p) - 1)] for i in range(75, 0, -1)]), p, 2 * p[-1] - np.array([p[max(-1 - i, -len(p))] for i in range(1, 76)])])
    return np.c_[[np.convolve(e[:, i], k / k.sum(), "valid") for i in (0, 1)]].T


def parts(p, keep):
    out, cur = [], []
    for q, k in zip(p, keep):
        if k: cur.append(q)
        elif cur: out.append(cur); cur = []
    return [np.array(c) for c in out + [cur] if len(c) > 1]


def split(p, line, half):  # a road where the line crosses it: [before, the 2 * half metres over it, after], or None
    for i, (a, b) in enumerate(zip(p, p[1:])):
        for c, d in zip(line, line[1:]):
            D = (b[0] - a[0]) * (d[1] - c[1]) - (b[1] - a[1]) * (d[0] - c[0])
            if not D: continue
            t, u = ((c[0] - a[0]) * (d[1] - c[1]) - (c[1] - a[1]) * (d[0] - c[0])) / D, ((c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])) / D
            if not (0 <= t < 1 and 0 <= u < 1): continue
            s = np.r_[0, np.cumsum([math.dist(e, f) for e, f in zip(p, p[1:])])]
            at = s[i] + t * (s[i + 1] - s[i])
            cut = [max(at - half, 0), min(at + half, s[-1])]
            m = [[round(float(np.interp(v, s, [q[k] for q in p])), 1) for k in (0, 1)] for v in cut]
            inside = [q for q, v in zip(p, s) if cut[0] < v < cut[1]]
            return [q for q, v in zip(p, s) if v < cut[0]] + [m[0]], [m[0], *inside, m[1]], [m[1]] + [q for q, v in zip(p, s) if v > cut[1]]


assert split([[0, 0], [100, 0]], [[50, -5], [50, 5]], 10) == ([[0, 0], [40.0, 0.0]], [[40.0, 0.0], [60.0, 0.0]], [[60.0, 0.0], [100, 0]]) and split([[0, 0], [9, 0]], [[50, -5], [50, 5]], 10) is None


def lay(name, line):  # a track through a square that has none
    f = f"data/{name}.json"
    D = json.load(open(f))
    if D["rail"]: return print(f"{name}: has its railway")
    ox, oz, half = SQUARES[name]
    p = np.vstack([evenly(line, 10.0) - (ox, oz)])
    p = parts(p, np.abs(p).max(1) < half + 110)[0]
    G = D["height"]
    n, x0 = G["n"], G["x0"]
    H = np.array(G["dm"], float).reshape(n, n) / 10
    at = lambda q: H[int(np.clip(round((q[1] - x0) / 5), 0, n - 1)), int(np.clip(round((q[0] - x0) / 5), 0, n - 1))]
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    big, roads, over = ("trunk", "primary", "secondary", "tertiary"), [], []
    for r in D["r"]:
        cut = split(r[1], p.tolist(), 26.0 if r[0] in big else 45.0)
        if not cut: roads.append(r); continue
        roads += [[r[0], q, *r[2:]] for q in (cut[0], cut[2]) if len(q) > 1 and math.dist(q[0], q[-1]) > 1]
        if r[0] in big:
            roads.append([r[0], cut[1], r[2], "bridge", *r[4:]])
            mid = np.mean([cut[1][0], cut[1][-1]], 0)
            over.append((s[np.hypot(*(p - mid).T).argmin()], min(at(cut[1][0]), at(cut[1][-1]), at(mid))))
        print(f"  {name}: a {r[0]} " + ("goes over it on a bridge" if r[0] in big else "ends on either side of it"))
    h = np.array([at(q) for q in p])
    k = np.exp(-.5 * (np.arange(-45, 46) / 15) ** 2)
    level = np.convolve(np.pad(h, 45, "edge"), k / k.sum(), "valid")
    for where, road in over: level = np.minimum(level, road - UNDER + GRADE * np.maximum(np.abs(s - where) - 20, 0))
    X, Z = np.meshgrid(*[x0 + 5.0 * np.arange(n)] * 2)
    near = np.full((n, n), 1e9); f_ = np.zeros((n, n))
    for q, v in zip(evenly(p, 2.5), np.interp(np.linspace(0, 1, len(evenly(p, 2.5))), s / s[-1], level)):
        i0, i1, j0, j1 = (int(np.clip((c - x0) / 5 + e, 0, n)) for c, e in ((q[0], -16), (q[0], 17), (q[1], -16), (q[1], 17)))
        d = np.hypot(X[j0:j1, i0:i1] - q[0], Z[j0:j1, i0:i1] - q[1]); m = d < near[j0:j1, i0:i1]
        near[j0:j1, i0:i1][m] = d[m]; f_[j0:j1, i0:i1][m] = v
    m, give = near < 1e8, np.maximum(near - 7, 0) / SIDE
    new = np.where(m, np.clip(H, f_ - give, f_ + give), H)
    print(f"  {name}: {s[-1]:.0f} m of track, {np.abs(np.diff(level) / np.diff(s)).max() * 100:.1f} % at most, the ground cut by up to {(H - new).max():.1f} and filled by up to {(new - H).max():.1f} m")
    G["dm"] = np.round(new * 10).astype(int).ravel().tolist()
    D["r"], D["rail"] = roads, [np.round(p, 1).tolist()]
    far = lambda b: min(np.hypot(*(p - q).T).min() for q in b[1]) > 15
    print(f"  {name}: {len(D['b']) - sum(map(far, D['b']))} houses in its way")
    D["b"] = [b for b in D["b"] if far(b)]
    json.dump(D, open(f, "w"), separators=(",", ":"))


def corners(data):  # a track that only cuts the corner of a square, and that the square next to it alone knew of
    for k, D in data.items():
        x, z, h = SQUARES[k]
        own = [evenly(t, 5.0) + (x, z) for t in D["rail"]]
        new = []
        for o, E in data.items():
            X, Z, H = SQUARES[o]
            if o == k or max(abs(X - x), abs(Z - z)) > h + H + 1: continue
            for t in E["rail"]:
                p = evenly(t, 10.0) + (X, Z)
                if not (np.abs(p - (x, z)).max(1) < h - 5).any(): continue
                alone = [np.abs(q - (x, z)).max() < h and all(np.hypot(*(w - q).T).min() > 4 for w in own + new) for q in p]
                for q in parts(p, alone):
                    if len(q) < 4: continue
                    i, j = (np.hypot(*(p - e).T).argmin() for e in (q[0], q[-1]))
                    new.append(p[max(i - 9, 0):j + 10])  # and on past the side, as the others do
        if not new: continue
        print(f"{k}: {len(new)} tracks it did not know of, at {[np.round(q[len(q) // 2] - (x, z)).astype(int).tolist() for q in new]}")
        D["rail"] += [np.round(q - (x, z), 1).tolist() for q in new]
        json.dump(D, open(f"data/{k}.json", "w"), separators=(",", ":"))


def paper(ways, data, drawn):  # the overview's ways with its railways whole; data: the squares' files, drawn: the drawing's lines
    squares = [(D["rail"], *SQUARES[k]) for k, D in data.items()]
    def off(p): return np.min([np.abs(p - (x, z)).max(1) - h for _, x, z, h in squares], 0)
    sheet = lambda p: (p[:, 0] > SHEET[0]) & (p[:, 1] > SHEET[1]) & (p[:, 0] < SHEET[2]) & (p[:, 1] < SHEET[3])
    own = [q for rail, x, z, h in squares for t in rail for p in [evenly(t, 20.0) + (x, z)] for q in parts(p, np.abs(p - (x, z)).max(1) <= h + 95)]
    left = lambda p: (p[:, 0] > LEFT[0]) & (p[:, 1] > LEFT[1]) & (p[:, 0] < LEFT[2]) & (p[:, 1] < LEFT[3])
    real = [q for t in chained([t for k, _, t in ways if k == "rail"]) for p in [evenly(t, 20.0)] for q in parts(p, sheet(p) & ~left(p) & (off(p) > -20))]
    known = np.vstack(real)[::5]
    far = [q for l in chained(drawn) for p in [evenly(np.array(l) * (1000, -1000), 20.0)] if sheet(p).any() for p in [soft(p)] for q in parts(p, sheet(p) & (off(p) > NEAR) & np.array([np.hypot(*(known - c).T).min() > NEAR / 2 for c in p]))]
    links = [join(l, own + real + far) for l in LINKS]
    at, to, grid = [], [], {}  # the net: its points, 20 m apart, and which hang together
    def near(p, r, last):  # the nearest of the first `last` points within r (up to 130 m)
        i, j = int(p[0] // 130), int(p[1] // 130)
        d = [(math.dist(p, at[n]), n) for a in (-1, 0, 1) for b in (-1, 0, 1) for n in grid.get((i + a, j + b), ()) if n < last]
        return min((e for e in d if e[0] < r), default=(0, None))[1]
    def round_(n, steps):  # the points so few steps away
        seen, edge = {n}, {n}
        for _ in range(steps): edge = {m for e in edge for m in to[e]} - seen; seen |= edge
        return seen
    for p, r in [(p, 30) for p in sorted(own, key=len, reverse=True) + links + real] + [(p, 120) for p in far]:  # a second track beside the first is the same line on this sheet
        was, last = None, len(at)
        for q in p:
            n = near(q, r, last)
            if n is None:
                n = len(at); at.append(tuple(q)); to.append(set()); grid.setdefault((int(q[0] // 130), int(q[1] // 130)), []).append(n)
            if was not in (None, n) and (max(n, was) >= last or n not in round_(was, 8)): to[n].add(was); to[was].add(n)
            was = n
    for n in [n for n in range(len(at)) if len(to[n]) == 1]:  # a little gap
        m = min((m for m in range(len(at)) if abs(at[m][0] - at[n][0]) < 130 and abs(at[m][1] - at[n][1]) < 130 and m not in round_(n, 15)), key=lambda m: math.dist(at[m], at[n]), default=None)
        if m is not None: to[n].add(m); to[m].add(n)
    inside = off(np.array(at)) < -30
    rim = [not (SHEET[0] + 100 < x < SHEET[2] - 100 and SHEET[1] + 100 < z < SHEET[3] - 100) for x, z in at]
    loose, gone = [(n, False) for n in range(len(at)) if len(to[n]) < 2], 0
    while loose:  # what ends nowhere is taken away, back to where it left another; also through a square, if it came from outside it
        n, cut = loose.pop()
        if rim[n] or (inside[n] and not cut) or len(to[n]) > 1: continue
        for m in to[n]: to[m].discard(n); loose.append((m, True)); gone += 20
        to[n] = set()
    whole, stack = {n for n in range(len(at)) if inside[n]}, [n for n in range(len(at)) if inside[n]]
    while stack:  # nor what never comes near the road
        new = to[stack.pop()] - whole; whole |= new; stack += new
    lines, done = [], set()
    for n in sorted(whole, key=lambda n: len(to[n]) == 2):  # from a junction or an end to the next
        for m in to[n]:
            if (n, m) in done: continue
            l = [n, m]
            while len(to[l[-1]]) == 2 and l[-1] != n: l.append(next(k for k in to[l[-1]] if k != l[-2]))
            done |= set(zip(l, l[1:])) | set(zip(l[1:], l))
            lines.append(np.array([at[k] for k in l]))
    print(f"  the paper map: {sum(map(len, lines)) * .02:.0f} km of railway, {gone / 1000:.0f} km that ended nowhere taken away")
    return [w for w in ways if w[0] != "rail"] + [["rail", "", p] for p in lines]


def thin(p, tol=8.0):  # Douglas-Peucker
    if len(p) < 3: return p
    (ax, az), (bx, bz) = p[0], p[-1]
    L = math.hypot(bx - ax, bz - az)
    d = [abs((bx - ax) * (z - az) - (bz - az) * (x - ax)) / L if L else math.dist((x, z), p[0]) for x, z in p[1:-1]]
    k = max(range(len(d)), key=d.__getitem__) + 1
    return thin(p[:k + 1], tol)[:-1] + thin(p[k:], tol) if d[k - 1] > tol else [p[0], p[-1]]


def on_paper(M, data):
    ways = paper(M["ways"], data, json.load(open("tools/sweden_map.json"))["rail"])
    M["ways"] = [[k, ref, [[round(x), round(z)] for x, z in thin(p.tolist())] if k == "rail" else p] for k, ref, p in ways]
    M["rails"] = "linked"  # by rail_links.py: not twice


def main():
    M = json.load(open("data/road_map.json"))
    real = [evenly(w[2], 20.0) for w in M["ways"] if w[0] == "rail"]
    for name, l in THROUGH.items(): lay(name, join(l, real))
    data = {k: json.load(open(f"data/{k}.json")) for k in SQUARES}
    corners(data)
    if M.get("rails") != "linked":
        on_paper(M, data)
        json.dump(M, open("data/road_map.json", "w"), separators=(",", ":"), ensure_ascii=False)


if __name__ == "__main__": main()
