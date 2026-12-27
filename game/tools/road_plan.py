"""Where a road between two towns can be shortened (D-038, Experiment): finds the places far apart along the real road where the land looks so alike that one can go straight from
the first to the second, and picks the few that leave what one wants to keep. The land between is left out; what remains is real, 1:1. A plan is to be read and then written
into road_seams.py PARTS by hand; road_join.py puts it together.

The road is looked at along lines straight across it (west-east), one every 20 m. A pair of lines costs more the less forest there is by the road, for lakes, houses, tracks, streams and
small roads at the line, where the ground lies differently, and where the land cover differs; most near the road. The cheapest set of pairs that takes out
exactly so much that whole squares are left comes out of dynamic programming.
shortcut: the road has to run mostly south to north and cross each line once, and which places to keep is written here; turn the axes for a road east-west (Moheda-Växjö).

Usage (from game/, needs numpy): python3 tools/road_plan.py <folder for downloads> [rows of squares left, 8]       some minutes the first time, then under one
"""
import collections, glob, heapq, math, os, sys, time
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import lantmateriet as lm
folder, ROWS = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 8
sys.argv = [sys.argv[0], "mv01"]
_bw = open("tools/build_world.py").read()
exec(compile(_bw[:_bw.index("def nmd_cover")], "build_world.py", "exec"))  # its fetch, LL, NMD and nmd_classes in Moheda's metres, without building anything

REFS, FROM, TO = ("126", "30"), (-850, 300), (-5980, -38000)
EDGE = (-1300, -37420)  # the towns' own squares end here and begin here
KEEP = [(-1300, -3700, 1000), (-8900, -10200, 1000), (-13150, -13850, 300), (-17300, -18900, 1000), (-26000, -27300, 1000), (-31000, -31700, 45), (-33000, -33700, 50), (-36700, -37420, 1000)]
# Torpsbruk, where 126 meets 30, the tarn with its stop, Lammhult, Hjälmseryd's church and junctions, the lake at Tödjestorp, Gamla Hjälmseryd, Vrigstad's south side: z from, to, and what losing it costs
STEP20, WIDE, ROW = 20, 2700, 129  # m between lines, m looked at each side of the road, lines in a square
APART = 80  # lines between two seams at least: one to a square
SEAM = 90  # what a seam costs just by being one
THING = dict(road=9, small=5, path=1.5, water=60, stream=7, lake=8)


def ways_along():
    os.makedirs(folder, exist_ok=True)
    def box(i, j):
        p = f"{folder}/{i}_{j}.xml"
        if not os.path.exists(p):
            d = fetch(f"https://api.openstreetmap.org/api/0.6/map?bbox={i / 20:.3f},{j / 20:.3f},{(i + 1) / 20:.3f},{(j + 1) / 20:.3f}")
            with open(p, "wb") as f: f.write(d)
    road = [(np.interp(z, [-38720, -33000, -20000, -9500, 0], [-5980, -4500, -1500, 4000, -600]), z) for z in range(-38500, 1, 500)]
    want = {(math.floor((LON0 + (x + dx) / KX) * 20), math.floor((LAT0 - z / KY) * 20)) for x, z in road for dx in (-WIDE - 1000, 0, WIDE + 1000)}
    with ThreadPoolExecutor(2) as pool: list(pool.map(lambda b: box(*b), sorted(want)))
    at, ways = {}, {}
    for p in glob.glob(f"{folder}/*.xml"):
        t = ET.parse(p).getroot()
        for n in t.iter("node"): at[n.get("id")] = ((float(n.get("lon")) - LON0) * KX, -(float(n.get("lat")) - LAT0) * KY)
        for w in t.iter("way"):
            g = {q.get("k"): q.get("v") for q in w.findall("tag")}
            if g.keys() & {"highway", "railway", "waterway", "natural", "building"}: ways[w.get("id")] = (g, [q.get("ref") for q in w.findall("nd")])
    return at, ways


def the_road(at, ways):  # the shortest way along the roads with these numbers, a point every 5 m
    G = collections.defaultdict(list)
    for g, n in ways.values():
        if g.get("highway") in ("primary", "secondary") and g.get("ref", "").split(";")[0] in REFS:
            for a, b in zip(n, n[1:]): d = math.dist(at[a], at[b]); G[a].append((b, d)); G[b].append((a, d))
    a, b = (min(G, key=lambda n: math.dist(at[n], q)) for q in (FROM, TO))
    q, best, prev = [(0, a)], {a: 0}, {}
    while q:
        d, u = heapq.heappop(q)
        if u == b: break
        for v, c in G[u]:
            if d + c < best.get(v, 1e18): best[v] = d + c; prev[v] = u; heapq.heappush(q, (d + c, v))
    o = [b]
    while o[-1] != a: o.append(prev[o[-1]])
    R = np.array([at[i] for i in o[::-1]])
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(R, axis=0).T))]
    u = np.arange(0, s[-1], 5)
    return np.c_[np.interp(u, s, R[:, 0]), np.interp(u, s, R[:, 1])]


def main():
    at, ways = ways_along()
    P = the_road(at, ways)
    zs = np.arange(-600, TO[1] - 1, -STEP20)
    n = len(zs)
    hit = [np.nonzero((P[:-1, 1] >= z) != (P[1:, 1] >= z))[0] for z in zs]
    assert all(len(h) == 1 for h in hit), "the road goes back over a line"
    hit = np.array([h[0] for h in hit])
    x = P[hit, 0]
    def heading(i): a, b = P[np.maximum(0, i - 30)], P[np.minimum(len(P) - 1, i + 30)]; return np.degrees(np.arctan2(b[:, 0] - a[:, 0], a[:, 1] - b[:, 1]))
    head = heading(hit)
    winds = abs(heading(np.maximum(hit - 60, 0)) - head) + abs(heading(np.minimum(hit + 60, len(P) - 1)) - head)
    u = np.arange(-1500, 1501, 20)
    N, E = lm.sweref(*LL(x[:, None] + u - OX, np.repeat(zs[:, None].astype(float), len(u), 1) - OZ))
    if not os.path.exists(f"{folder}/ground.npy"):
        with ThreadPoolExecutor(4) as pool: h = np.vstack(list(pool.map(lambda a: lm.sample(N[a:a + 120], E[a:a + 120]), range(0, n, 120))))
        c = np.zeros(N.shape, int)
        for a in range(0, n, 250):
            e, m = E[a:a + 250], N[a:a + 250]
            e0, n1 = math.floor(e.min() / 10) * 10 - 20, math.ceil(m.max() / 10) * 10 + 20
            k = nmd_classes("LC.LandCoverRaster.Bas.2023.v2.x", NMD, e0, n1, int(e.max() - e0) // 10 + 3, int(n1 - m.min()) // 10 + 3)
            c[a:a + 250] = k[np.floor((n1 - m) / 10).astype(int), np.floor((e - e0) / 10).astype(int)]
        np.save(f"{folder}/ground.npy", np.stack([h, c]))
    h, c = np.load(f"{folder}/ground.npy")
    h = np.apply_along_axis(lambda v: np.convolve(np.pad(v, 2, "edge"), np.ones(5) / 5, "valid"), 1, np.where(np.isnan(h), np.nanmean(h), h))
    kind = np.where((c >= 111) & (c <= 128), 1, np.where((c == 61) | (c == 62), 2, np.where(c == 3, 3, np.where((c >= 51) & (c <= 54), 4, 0))))  # forest, water, field, built, open
    level = h[:, abs(u) <= 20].mean(1)
    lie = h - level[:, None]
    w = np.exp(-abs(u) / 300); w /= w.sum()
    beside = (abs(u) >= 20) & (abs(u) <= 240)

    over = [[] for _ in range(n)]  # what crosses each line: (what, how far from the road, its direction)
    for g, ids in ways.values():
        if g.get("ref", "").split(";")[0] in REFS and g.get("highway") in ("primary", "secondary"): continue
        hw = g.get("highway")
        k = ("rail" if g.get("railway") == "rail" and not g.get("service") else "road" if hw in ("trunk", "primary", "secondary", "tertiary", "unclassified", "residential") else "small" if hw in ("service", "track") else "path" if hw
            else "water" if g.get("waterway") in ("river", "canal") else "stream" if g.get("waterway") in ("stream", "ditch") else "lake" if g.get("natural") == "water" else None)
        if not k: continue
        q = [at[i] for i in ids if i in at]
        for a, b in zip(q, q[1:]):
            lo, hi = sorted((a[1], b[1]))
            for i in range(max(0, math.ceil((zs[0] - hi) / STEP20)), min(n - 1, math.floor((zs[0] - lo) / STEP20)) + 1):
                if a[1] == b[1]: continue
                d = a[0] + (b[0] - a[0]) * (zs[i] - a[1]) / (b[1] - a[1]) - x[i]
                if abs(d) <= (WIDE if k == "rail" else 1500): over[i].append((k, d, math.degrees(math.atan2((b[0] - a[0]) * (1 if b[1] < a[1] else -1), abs(b[1] - a[1])))))
    homes = np.array([at[i[0]] for g, i in ways.values() if "building" in g and i[0] in at])
    own = np.zeros(n)  # what a line costs by itself
    shut = np.zeros(n, bool)
    for i in range(n):
        near = abs(homes[abs(homes[:, 1] - zs[i]) < 130, 0] - x[i])
        own[i] = (45 * (1 - (kind[i][beside] == 1).mean()) + 12 * (1 - (kind[i] == 1) @ w) + 150 * ((kind[max(0, i - 10):i + 11] == 2).any(0) @ w) + .7 * winds[i] + 3 * max(0, abs(head[i]) - 50)
            + sum(6 if d < 250 else 2 if d < 700 else .5 for d in near if d < 1500))
        shut[i] = any(k in ("lake", "water") and abs(d) < (900 if k == "lake" else 600) for l in over[max(0, i - 4):i + 5] for k, d, _ in l)
    def things(i, j):
        cost = 0.0
        far = lambda d: math.exp(-abs(d) / 500)
        for k in {q[0] for q in over[i] + over[j]}:
            a, b = ([q[1:] for q in over[m] if q[0] == k] for m in (i, j))
            if k == "rail":
                if not a or not b: cost += 0 if min(abs(q[0]) for q in a + b) > 1700 else 200; continue
                (d, t), (e, s) = np.mean(a, 0), np.mean(b, 0)
                cost += abs(d - e) / 14 + abs(t - s) * .7 + (400 if abs(d - e) > 600 and min(abs(d), abs(e)) < 1500 else 0)
                continue
            for d, t in sorted(a):
                m = min(((abs(d - e) / 60 + abs(t - s) / 45, (e, s)) for e, s in b), default=(9, 0))
                if m[0] < 1.6: b.remove(m[1])
                cost += THING[k] * far(d) * (.4 * m[0] if m[0] < 1.6 else 1.4)
            cost += sum(THING[k] * 1.4 * far(d) for d, _ in b)
        return cost
    LIMIT = 125
    seams = collections.defaultdict(list)
    good = np.nonzero((own < LIMIT) & ~shut)[0]
    for i in good:
        j = good[good > i + 40]
        cost = own[i] + own[j] + .4 * abs(head[i] - head[j]) + 1e3 * (abs(head[i] - head[j]) > 50) + 30 * ((kind[j] != kind[i]) * w).sum(1) + 2 * (abs(lie[j] - lie[i]) * w).sum(1) + .15 * abs(level[j] - level[i])
        for jj, k in zip(j[cost < LIMIT], cost[cost < LIMIT]):
            if (k := k + things(i, jj)) < LIMIT: seams[jj].append((i, k))
    print(sum(map(len, seams.values())), "pairs of places would do")

    loss = np.zeros(n)
    for a, b, v in KEEP: m = (zs <= a) & (zs >= b); loss[m] += v / m.sum()
    lost = np.r_[0, np.cumsum(loss)]
    a, b = (round((zs[0] - z) / STEP20) for z in EDGE)
    out = b - a - ROWS * ROW  # lines to take out in all
    best, back = np.full((n, out + 1), 1e9), {}  # the cheapest way to go on from line j with so many taken out already
    pre, came = np.full((n, out + 1), 1e9), np.full((n, out + 1), -1)  # and the best such start at least APART before
    best[a, 0] = 0
    r = np.arange(out + 1)
    for j in range(a, b + 1):
        for i, k in seams.get(j, []):
            g = j - i
            if i < a + 40 or g > out: continue
            room = (i - a - r[:out + 1 - g]) % ROW
            v = np.where((room >= 18) & (room <= ROW - 18), pre[i, :out + 1 - g] + k + SEAM + lost[j] - lost[i + 1], 1e9)  # no nearer a square's side than 360 m
            for m in np.nonzero(v < best[j, g:])[0]: best[j, g + m] = v[m]; back[(j, g + m)] = (i, m, k)
        if j > a: pre[j], came[j] = pre[j - 1], came[j - 1]
        if j - APART >= a:
            m = best[j - APART] < pre[j]
            pre[j][m], came[j][m] = best[j - APART][m], j - APART
    j = int(best[:b - 24, out].argmin())
    assert best[j, out] < 1e8, "no such plan"
    plan, m = [], out
    while (j, m) in back: i, m, k = back[(j, m)]; plan.append((i, j, k)); j = came[i, m]
    by = np.zeros(2)
    for i, j, k in plan[::-1]:
        by += [x[i] - x[j], zs[i] - zs[j]]
        print(f"leave the real z {zs[i]} for {zs[j]}: in the game the line is z {zs[j] + by[1]:.0f}, the land past it moves by ({by[0]:.0f}, {by[1]:.0f}); cost {k:.0f}, road {head[i]:.0f} and {head[j]:.0f} degrees")
    print(f"road left between the towns' squares: {(sum(1 for z in P[:, 1] if EDGE[1] < z < EDGE[0]) - sum(1 for z in P[:, 1] for i, j, _ in plan if zs[j] < z < zs[i])) * .005:.1f} km of {sum(1 for z in P[:, 1] if EDGE[1] < z < EDGE[0]) * .005:.1f}")


if __name__ == "__main__": main()
