"""The E4 between Vaggeryd and the square west of Stigamo (vj06) is made up, on the owner's word (D-038): the real one runs on north to Jönköping where the game has no land. road_join.py
calls close() on the leg from Värnamo before its squares are cut out. There the leg meets land that is already built, so it also
 - rises evenly on the way, since the land it comes to stands higher in the game than its real height over Värnamo, and the last kilometre goes over into the lie of the land there;
 - leads road 799 and the railway, which are the same ones on both sides, into each other;
 - ends the motorway, and lays a new one in even bends (route), cut and filled, on bridges over what it crosses."""
import json, math
import numpy as np
from rail_links import evenly, split
from road_seams import ROAD_HALF, SQUARES

NEXT, FROM = "vj06", -33130.0  # the square it comes to, and how far north (z) the real motorway is kept
RISE = (-15000.0, -32500.0)  # between these (z) the land rises
WIDE, TURN = 1100.0, 900.0  # m from the side within which the ground goes over, and the two ways turn
RADII, GRADE, SIDE = (1000.0, 1500.0), .025, 2.0  # of the two bends; steepest; its banks, 1 to this
ROOM = {"rail": 7.8, "tertiary": 6.6, "secondary": 6.6, "unclassified": 6.0, "residential": 6.0}  # m from what it goes over up to its own asphalt, or down to it from a small road on a hill. What is not here ends on either side
SMALL, WIDTH = ("unclassified", "residential"), 20.0  # m from its middle out to where the ground beside it begins to rise or fall
LAKE = -33835.0  # the lake at Hok, half of which lies in the next square, where there is none: only the part south of this is kept


def even(v, n):  # a row of levels evened out, n steps wide, its ends as they are
    k = np.exp(-.5 * (np.arange(-3 * n, 3 * n + 1) / n) ** 2)
    return np.convolve(np.pad(v, 3 * n, "reflect", reflect_type="odd"), k / k.sum(), "valid")


def route(a, ha, b, hb, step=10.0):  # from a point and heading (radians from north, clockwise) in a bend, straight on, and in a bend to another
    def arc(h, to, R):
        t, s = np.linspace(h, to, max(2, round(abs(to - h) * R / step) + 1)), 1 if to > h else -1
        return np.c_[s * R * (math.cos(h) - np.cos(t)), -s * R * (np.sin(t) - math.sin(h))]
    h = (ha + hb) / 2
    for _ in range(60):
        p, q = a + arc(ha, h, RADII[0]), arc(h, hb, RADII[1])
        q += b - q[-1]
        h = math.atan2(q[0, 0] - p[-1, 0], p[-1, 1] - q[0, 1])
    n = round(math.dist(p[-1], q[0]) / step)
    return np.vstack([p, p[-1] + (q[0] - p[-1]) * np.linspace(0, 1, n + 1)[1:-1, None], q])


_r = route(np.zeros(2), .2, np.array([5000.0, -900.0]), 1.3)
assert np.allclose(_r[[0, -1]], [[0, 0], [5000, -900]]) and np.hypot(*np.diff(_r, 2, axis=0).T).max() < .12  # no corner anywhere: 10 m on at 1000 m radius is .1


def sample(H, axes, p):
    i, j = ((np.clip((p[..., k] - axes[k][0]) / 5, 0, len(axes[k]) - 1.001)) for k in (0, 1))
    a, b = i.astype(int), j.astype(int); f, g = i - a, j - b
    return (H[b, a] * (1 - f) + H[b, a + 1] * f) * (1 - g) + (H[b + 1, a] * (1 - f) + H[b + 1, a + 1] * f) * g


def bed(H, axes, p, level, flat, side, cut=False):  # the ground level across along a line, flat m to each side, and from there 1 to `side` to the land beside it. cut: only down
    n = len(evenly(p, 2.5)); s = np.linspace(0, 1, n)
    near, f = np.full(H.shape, 1e9), np.zeros(H.shape)
    for q, v in zip(evenly(p, 2.5), np.interp(s, np.linspace(0, 1, len(level)), level)):
        i0, j0 = (max(0, int((q[k] - axes[k][0]) / 5) - 13) for k in (0, 1)); w = (slice(j0, j0 + 28), slice(i0, i0 + 28))
        d = np.hypot(axes[0][w[1]] - q[0], axes[1][w[0]][:, None] - q[1]); m = d < near[w]
        near[w][m] = d[m]; f[w][m] = v
    m, give = near < 65, np.maximum(near - flat, 0) / side
    new = np.where(m, np.clip(H, H if cut else f - give, f + give) if not cut else np.minimum(H, f + give), H)
    print(f"    cut by up to {(H - new).max():.1f} and filled by up to {(new - H).max():.1f} m")
    H[:] = new


def over_side(way, x):  # a way's points from the side x on, 110 m in over it, its first point on the side
    p = evenly(way if way[0][0] < way[-1][0] else way[::-1], 5.0)
    i = int((p[:, 0] > x).argmax()); t = (x - p[i - 1, 0]) / (p[i, 0] - p[i - 1, 0])
    return np.vstack([p[i - 1] + (p[i] - p[i - 1]) * t, p[i:i + 22]])


def close(leg, H, C, axes):
    from road_join import cut, cut_area, outside
    xs, zs = axes
    X, Z = np.meshgrid(xs, zs)
    V = json.load(open(f"data/{NEXT}.json"))
    vx, vz = SQUARES[NEXT][:2]
    side = vx - ROAD_HALF
    g = V["height"]
    vaxes = [o + g["x0"] + 5.0 * np.arange(g["n"]) for o in (vx, vz)]
    VH = np.array(g["dm"], float).reshape(g["n"], g["n"]) / 10 + g["base_masl"]
    there = lambda kind: [over_side(np.add([q[:2] for q in w], (vx, vz)), side) for w in (V["rail"] if kind == "rail" else [r[1] for r in V["r"] if r[0] == kind]) if min(q[0] for q in w) < -ROAD_HALF < max(q[0] for q in w)]

    # the lake
    near = lambda p: max(q[0] for q in p) > side - 700 and min(q[1] for q in p) < LAKE and max(q[1] for q in p) > LAKE - 800
    leg["water"] = [p for p in (cut_area(p, LAKE, 1) if near(p) else p for p in leg["water"]) if p]
    for k in ("river", "stream"): leg[k] = [q for p in leg[k] for q in (cut(p, LAKE, 1) if near(p) else [p])]
    wet = np.isin(C, (61, 62)) & (X[::2, ::2] > side - 700) & (Z[::2, ::2] < LAKE) & (Z[::2, ::2] > LAKE - 1200)
    C[wet] = 121

    # road 799 and the railway: bent to the way they have over the side
    to = {k: min(there(k), key=lambda p: abs(p[0, 1] - vz - 985)) for k in ("tertiary", "rail")}
    own = {k: min((over_side(w, side) for w in (leg["rail"] if k == "rail" else [r[1] for r in leg["r"] if r[0] == k]) if min(q[0] for q in w) < side < max(q[0] for q in w)), key=lambda p: abs(p[0, 1] - to[k][0, 1])) for k in to}
    way = lambda p: (p[10, 1] - p[0, 1]) / (p[10, 0] - p[0, 0])
    off, turn, mid = np.mean([to[k][0, 1] - own[k][0, 1] for k in to]), np.mean([way(own[k]) - way(to[k]) for k in to]), np.mean([own[k][0, 1] for k in to])
    print(f"  road 799 and the railway come {off:.0f} m beside, and turn {math.degrees(math.atan(turn)):.0f} degrees")
    def moved(x, z):  # how far south
        d = np.clip((side - x) / TURN, 0, 1)
        t = np.clip((350 - np.abs(z - mid + .2 * (x - side))) / 250, 0, 1)
        return (off * (1 - d) ** 2 * (1 + 2 * d) + turn * TURN * d * (1 - d) ** 2) * t * t * (3 - 2 * t)
    for p in [p for k in ("rail", "platform", "forest", "river", "stream", "water") for p in leg[k]] + [e[1] for k in ("b", "r", "areas") for e in leg[k]]:
        if max(q[0] for q in p) < side - TURN: continue
        q = np.array([q[:2] for q in p]); d = moved(*(q.T if len(q) else (q, q)))
        for e, v in zip(p, d): e[1] += float(v)
    zone = np.s_[:, int((side - TURN - xs[0]) / 5):]
    back = Z[zone] - moved(X[zone], Z[zone] - moved(X[zone], Z[zone]))
    H[zone] = sample(H, axes, np.stack([X[zone], back], -1))

    # the land's rise, and over into the next square's
    i = int(round((side - xs[0]) / 5))
    rows = (zs >= vz - ROAD_HALF - 30) & (zs <= vz + ROAD_HALF + 30)
    step = np.interp(zs, zs[rows], sample(VH, vaxes, np.c_[np.full(rows.sum(), side), zs[rows]]) - H[rows, i])
    up = float(step[int(round((mid - zs[0]) / 5))])
    rise = even(np.interp(-zs, (-RISE[0], -RISE[1]), (0, up)), 100)
    print(f"  the land rises by {up:.0f} m on the way, {np.abs(np.diff(rise)).max() / 5 * 100:.2f} % at most; at the side it then differs by {np.min((step - rise)[rows]):.0f} to {np.max((step - rise)[rows]):.0f} m")
    left = step - rise; slow = even(left, 10)
    d = np.clip((side - X) / WIDE, 0, 1)
    F = rise[:, None] + slow[:, None] * (1 - d) ** 2 * (1 + 2 * d) + (left - slow)[:, None] * np.clip(1 - (side - X) / 60, 0, 1)
    lakes = []  # those within 60 m of each other rise alike, or a dam grows between them
    for p in leg["water"]:
        q = np.array([e[:2] for e in p]); b = evenly(np.vstack([q, q[:1]]), 20.0); near = [l for l in lakes if np.hypot(*(l[0][:, None] - b[None]).transpose(2, 0, 1)).min() < 60]
        lakes = [l for l in lakes if not any(l is o for o in near)] + [(np.vstack([b, *(l[0] for l in near)]), [p, *(o for l in near for o in l[1])])]
    G, W = F.copy(), np.ones(F.shape)
    for shore, group in lakes:  # a lake stays level, and the land round it goes with it
        v = float(sample(F, axes, shore.mean(0))); print(f"    {len(group)} lakes at {shore.mean(0).round().tolist()} rise by {v:.1f} m, their levels {sorted({round(e[2], 1) for p in group for e in p})[:6]}")
        for p in group:
            q = np.array([e[:2] for e in p])
            a, b = (slice(*(int(np.clip((u - axes[k][0]) / 5, 0, len(axes[k]))) for u in (q[:, k].min() - 160, q[:, k].max() + 165))) for k in (0, 1))
            if G[b, a].size: t = np.clip(outside(X[b, a], Z[b, a], q.tolist()) / 150, 0, 1); t = np.maximum(t * t * (3 - 2 * t), 1e-6); G[b, a] += (1 / t - 1) * v; W[b, a] += 1 / t - 1
            for e in p: e[2] += v
    G /= W
    for w in leg["river"] + leg["stream"]:
        for e in w: e[2] += float(sample(G, axes, np.array(e[:2])))
        for q, e in zip(w, w[1:]): e[2] = min(q[2], e[2])
    H += G
    H[np.ix_(rows, xs >= side)] = sample(VH, vaxes, np.stack([X, Z], -1)[np.ix_(rows, xs >= side)])

    # the real motorway ends
    start = [r for r in leg["r"] if r[0] == "motorway" and min(q[1] for q in r[1]) < FROM <= max(q[1] for q in r[1])]
    assert len(start) == 2, len(start)
    ends = []
    for r in start:
        north = r[1][-1][1] < r[1][0][1]
        p = evenly(r[1] if north else r[1][::-1], 5.0); k = int((p[:, 1] < FROM).argmax())
        ends.append((north, p[:k], (p[k] - p[k - 8]) / np.hypot(*(p[k] - p[k - 8])), r))
    gone = [r for r in leg["r"] if r[0][:8] == "motorway" and min(q[1] for q in r[1]) < FROM - 5]
    lines = [np.array(c) for r in gone for c in cut([q[:2] for q in r[1]], FROM, -1)]
    leg["r"] = [r for r in leg["r"] if not any(r is g for g in gone)]
    for r in leg["r"]:
        if r[3] == "bridge" and any(split([q[:2] for q in r[1]], l.tolist(), 5) for l in lines): r[3] = ""
    h0 = np.mean([sample(H, axes, e[1][-1]) for e in ends])
    print("  the real motorway's bed:")
    for l in lines:
        p = evenly(l, 10.0); u = np.gradient(p, axis=0); u = np.c_[-u[:, 1], u[:, 0]] / np.hypot(*u.T)[:, None]
        bed(H, axes, p, even((sample(H, axes, p + 45 * u) + sample(H, axes, p - 45 * u)) / 2, 4) if len(p) > 14 else sample(H, axes, p + 45 * u), 12, 3.0)
    every = np.vstack([evenly(l, 20.0) for l in lines])
    for k, at in (("refs", 1), ("limits", 0), ("signals", 0), ("ctl", 1)): leg[k] = [e for e in leg[k] if np.hypot(*(every - e[at:at + 2]).T).min() > 60]
    old = np.nonzero(C == 53); old = tuple(o[np.array([np.hypot(*(every - (xs[0] + 10 * i, zs[0] + 10 * j)).T).min() < 45 for j, i in zip(*old)])] for o in old)
    C[old] = 111

    # and the new one
    N, S = (next(e for e in ends if e[0] == north) for north in (True, False))
    a, u = (N[1][-1] + S[1][-1]) / 2, N[2] + S[2]
    e4 = sorted(there("motorway"), key=lambda p: -p[0, 1])  # eastbound, the southern one, first
    assert len(e4) == 2, len(e4)
    b, w = (e4[0][0] + e4[1][0]) / 2, sum((p[8] - p[0]) / np.hypot(*(p[8] - p[0])) for p in e4)
    mid = route(a, math.atan2(u[0], -u[1]), b, math.atan2(w[0], -w[1]))
    t = np.gradient(mid, axis=0); right = np.c_[-t[:, 1], t[:, 0]] / np.hypot(*t.T)[:, None]
    half = np.linspace(np.dot(N[1][-1] - S[1][-1], right[0]) / 2, np.dot(e4[0][0] - e4[1][0], right[-1]) / 2, len(mid))[:, None]
    lanes = [np.vstack([N[1], mid[1:] + (right * half)[1:], [q for q in e4[0] if np.dot(q - mid[-1], t[-1]) > 3]]), np.vstack([S[1], mid[1:] - (right * half)[1:], [q for q in e4[1] if np.dot(q - mid[-1], t[-1]) > 3]])]
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(mid, axis=0).T))]
    f, lie = (even(sample(H, axes, mid), n) for n in (20, 40))
    f += (h0 - f[0]) * np.clip(1 - s / 400, 0, 1) + (sample(H, axes, mid[-1]) - f[-1]) * np.clip(1 - (s[-1] - s) / 400, 0, 1)
    under, ways, decks = [], [], []
    lo, hi = mid.min(0), mid.max(0)
    for kind, rows_ in (("r", leg["r"]), ("rail", leg["rail"])):
        for r in rows_:
            name, p = (r[0], r[1]) if kind == "r" else ("rail", r)
            q = [list(map(float, e[:2])) for e in p]
            box = np.ptp([[*map(min, zip(*q))], [*map(max, zip(*q))], lo, hi], 0) < hi - lo + np.ptp(q, 0)  # only what can cross it
            parts = box.all() and split(q, mid.tolist(), 60.0)
            if not parts or min(np.hypot(*(mid[-1] - q[0])), np.hypot(*(mid[-1] - q[-1]))) < 200: ways.append((kind, r)); continue
            if name not in ROOM:
                print(f"    a {name} ends on either side")
                ways += [(kind, [r[0], c, *r[2:]]) for c in (parts[0], parts[2]) if len(c) > 1 and math.dist(c[0], c[-1]) > 10]; continue
            c = evenly(parts[1], 5.0); k = int(np.hypot(*(mid - c[len(c) // 2]).T).argmin())
            lv = sample(H, axes, c); hill = name in SMALL and lie[k] < lv.mean() - 1
            if hill:
                f = np.minimum(f, lv.min() - ROOM[name] - .9 + GRADE * .3 * np.maximum(np.abs(s - s[k]) - 60, 0))
                t, v = np.ptp(mid[max(k - 2, 0):k + 3], 0), np.ptp(parts[1], 0); b = split(q, mid.tolist(), (WIDTH + SIDE * ROOM[name] + 4) / max(abs(t[0] * v[1] - t[1] * v[0]) / math.hypot(*t) / math.hypot(*v), .4))
                decks.append(evenly(b[1], 5.0))
                ways += [(kind, [r[0], p, r[2], flag, *r[4:]]) for p, flag in zip(b, ("", "bridge", "")) if len(p) > 1]
            else: under.append((name, c, even(lv, 3) if len(c) > 10 else lv, s[k])); ways.append((kind, r))
            print(f"    {'under' if hill else 'over'} a {name} at {c[len(c) // 2].round().tolist()}")
    leg["r"], leg["rail"] = ([r for k, r in ways if k == kind] for kind in ("r", "rail"))
    for name, c, lv, at in under: f = np.maximum(f, lv.max() + ROOM[name] + .6 - GRADE * np.maximum(np.abs(s - at) - 60, 0))
    f = even(f, 7)
    print(f"  the new motorway: {s[-1] / 1000:.1f} km, {np.abs(np.diff(f) / np.diff(s)).max() * 100:.1f} % at most, {np.abs(half).min():.1f}-{np.abs(half).max():.1f} m from its middle to each way's")
    bed(H, axes, mid, f, WIDTH, SIDE)
    for p in decks:  # the hill's top off under the small road's bridge
        lv = np.linspace(*sample(H, axes, p[[0, -1]]), len(p)); bed(H, axes, p[2:-2], lv[2:-2] - .9, 4.0, 1.0, cut=True)
    for name, c, lv, _ in under: bed(H, axes, c, lv, 5.5, 1.0, cut=True)
    for lane, back, src in ((lanes[0], False, N[3]), (lanes[1], True, S[3])):
        q, held = lane.tolist(), []
        along = np.r_[0, np.cumsum(np.hypot(*np.diff(lane, axis=0).T))]
        for name, c, lv, at in under:  # its bridges: [from, to] along it, two near each other made one
            m = split(q, c.tolist(), 1.0)[1]; x = np.subtract(m[-1], m[0]); y = c[-1] - c[0]
            sin = abs(x[0] * y[1] - x[1] * y[0]) / math.hypot(*x) / math.hypot(*y)
            far = ((7.5 if name == "rail" else 13.0) + float(np.interp(at, s, f) - lv.mean())) / max(sin, .4)  # a road keeps clear of the ends of the one above, or terrain.gd takes it up to them
            k = float(along[np.hypot(*(lane - m[0]).T).argmin()]); held.append([k - far, k + far])
        whole = []
        for a, b in sorted(held):
            if whole and a < whole[-1][1] + 30: whole[-1][1] = max(b, whole[-1][1])
            else: whole.append([a, b])
        cuts = [0.0, *[v for w in whole for v in w], float(along[-1])]
        for n, (a, b) in enumerate(zip(cuts, cuts[1:])):
            p = [[round(float(np.interp(v, along, lane[:, k])), 1) for k in (0, 1)] for v in [a, *along[(along > a + 1) & (along < b - 1)], b]]
            leg["r"].append([src[0], p[::-1] if back else p, src[2], "bridge" if n % 2 else "", *src[4:]])
        print(f"    bridges {[round(b - a) for a, b in whole]} m long")
    every = evenly(mid, 10.0)
    homes = len(leg["b"]); leg["b"] = [e for e in leg["b"] if np.hypot(*(every - np.mean([q[:2] for q in e[1]], 0)).T).min() > 50]
    print(f"  {homes - len(leg['b'])} houses in its way")
    for q in every: C[tuple(slice(int((v - o[0]) / 10) - 1, int((v - o[0]) / 10) + 3) for v, o in ((q[1], zs), (q[0], xs)))] = 53

    # over the side everything is the next square's
    for k, line in to.items():
        for n, r in enumerate(leg["rail"] if k == "rail" else leg["r"]):
            p = r if k == "rail" else r[1]
            if (k != "rail" and r[0] != k) or not min(q[0] for q in p) < side < max(q[0] for q in p): continue
            c = over_side(p, side)
            if abs(c[0, 1] - line[0, 1]) > 8: continue
            turned = p[0][0] > p[-1][0]
            new = [q for q in (p[::-1] if turned else p) if q[0] < side - 2] + line.tolist()
            p[:] = new[::-1] if turned else new
            break
        else: raise AssertionError(f"the {k} does not meet over the side")
    for r in leg["r"]:  # a small road that the next square does not know ends before the side
        p = r[1]
        if r[0] == "motorway" or max(q[0] for q in p) < side or (min(q[0] for q in p) < side and abs(over_side(p, side)[0, 1] - to["tertiary"][0, 1]) < 1): continue
        r[1] = [q for q in p if q[0] < side - 45]
    leg["r"] = [r for r in leg["r"] if len(r[1]) > 1]
