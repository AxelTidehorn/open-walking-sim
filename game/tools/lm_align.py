"""Where OSM was traced from imagery that lies off, put it right (found in Moheda: its houses and about half of its streets lie 12.5 m too far west,
the rest is true). Each road is tried where it is and moved by the houses' shift: Lantmäteriet's ground model shows a road as a strip that is flat
across, and its true houses and the railway (whose bed is as flat) lie beside a road, not on it. Points shared with a road that stays, stay. Needs numpy."""
import collections, math
import numpy as np
import lantmateriet as lm

WIDTH = {"tertiary": 7, "secondary": 8, "residential": 5.5, "unclassified": 5, "living_street": 4.5, "service": 3.5, "track": 3, "cycleway": 2.5, "footway": 2, "path": 1.4}


def samples(line, step=4):
    out = []
    for p, q in zip(line, line[1:]):
        L = math.hypot(q[0] - p[0], q[1] - p[1])
        for s in np.arange(step / 2, L, step): out.append((p[0] + (q[0] - p[0]) * s / L, p[1] + (q[1] - p[1]) * s / L, -(q[1] - p[1]) / L, (q[0] - p[0]) / L))
    return np.array(out).reshape(-1, 4)


def crossfall(P, ll, w):  # how uneven the ground is across the line at each sample, metres (at most .3: a ditch, not a cliff)
    t = np.linspace(-w, w, 5)[:, None]
    return np.minimum(np.nanstd(lm.sample(*lm.sweref(*ll(P[:, 0] + P[:, 2] * t, P[:, 1] + P[:, 3] * t))).astype(float), axis=0), .3)


def on_house(P, houses, w):  # samples whose carriageway a house stands on; houses: 40 m cell -> outlines
    n = 0
    for x, z, nx, nz in P:
        for t in (-w, 0, w):
            q = (x + nx * t, z + nz * t)
            if any(inside(*q, h) for h in houses.get((int(q[0] // 40), int(q[1] // 40)), ())): n += 1; break
    return n


def on_track(P, track, d):
    return int((np.hypot(*(P[:, None, :2] - track[None]).transpose(2, 0, 1)).min(1) < d).sum()) if len(track) else 0


def inside(x, y, p):
    r = False
    for i in range(len(p)):
        (a, b), (c, d) = p[i - 1], p[i]
        if (b > y) != (d > y) and x < (c - a) * (y - b) / (d - b) + a: r = not r
    return r


def roads(rows, shift, true_houses, rails, ll, half):
    """Moves the roads that lie off, in place; returns their indices."""
    cells = collections.defaultdict(list)
    for h in true_houses:
        xs, zs = [p[0] for p in h], [p[1] for p in h]
        for i in range(int(min(xs) // 40), int(max(xs) // 40) + 1):
            for j in range(int(min(zs) // 40), int(max(zs) // 40) + 1): cells[i, j].append(h)
    track = np.concatenate([samples(l, 2)[:, :2] for l in rails] or [np.zeros((0, 2))])
    ev = []  # per road: evidence that it lies off (positive) or true (negative), and its middle
    for r in rows:
        P = samples(r[1])
        P = P[(abs(P[:, 0]) < half - 30) & (abs(P[:, 1]) < half - 30)] if len(P) else P
        if not len(P) or r[0] not in WIDTH: ev.append((0.0, None)); continue
        w = WIDTH[r[0]] / 2 * .8
        cost = []
        for s in ((0, 0), shift):
            near = []
            for dx, dz in ((0, 0), (2, 0), (-2, 0), (0, 2), (0, -2)):  # a hand-drawn line is a metre or two off anyway
                Q = P + np.array([s[0] + dx, s[1] + dz, 0, 0])
                near.append(crossfall(Q, ll, w).sum() / .05 if w > 1.2 and not r[3] else 0.0)
            cost.append(min(near) + 4.0 * on_house(P + np.array([*s, 0, 0]), cells, w) + 4.0 * on_track(P + np.array([*s, 0, 0]), track, w + 3))
        ev.append((cost[0] - cost[1], P[:, :2]))
    off = []
    for k, (e, P) in enumerate(ev):
        if P is None: continue
        side, weight = 0.0, 1.0  # streets were traced a neighbourhood at a time: those within 120 m weigh in, the nearer the more
        for m, (f, Q) in enumerate(ev):
            if m == k or Q is None: continue
            d = np.hypot(*(P[::3, None] - Q[None, ::3]).transpose(2, 0, 1)).min()
            if d < 120:
                side += max(-20.0, min(20.0, f)) * (1 - d / 120)
                weight += 1 - d / 120
        if e + side / weight > 0: off.append(k)
    keep = {tuple(p) for k, r in enumerate(rows) if k not in off for p in r[1]}
    for k in off: rows[k][1] = [p if tuple(p) in keep else [round(p[0] + shift[0], 1), round(p[1] + shift[1], 1)] for p in rows[k][1]]
    return off
