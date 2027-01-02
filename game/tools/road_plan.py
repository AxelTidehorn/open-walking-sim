"""Where a road between two towns can be shortened (D-038, Experiment): finds the places far apart along the real road where the land looks so alike that one can go straight from
the first to the second, and picks the few that leave what one wants to keep. The land between is left out; what remains is real, 1:1. A plan is to be read and then written
into road_seams.py PARTS by hand; road_join.py puts it together.

The road is looked at along lines straight across it (west-east), one every 20 m. A pair of lines costs more the less forest there is by the road, for lakes, houses, tracks, streams and
small roads at the line, where the ground lies differently, and where the land cover differs; most near the road. The cheapest set of pairs that takes out
exactly so much that whole squares are left comes out of dynamic programming; a leg with one end free (moheda) just gets the best single cuts listed.
shortcut: the road has to run mostly south to north and cross each line once, and which places to keep is written here; turn the axes for a cut in a road east-west (of Moheda-Växjö only road 30, north-south, is looked at).

Usage (from game/, needs numpy): python3 tools/road_plan.py <a leg in LEGS> <folder for downloads, one for each> [rows of squares left]       some minutes the first time, then under one
"""
import collections, heapq, math, os, sys
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import lantmateriet as lm
# A leg, by where it leads: the town whose metres it is in, the rows of squares left, what a pair may cost at most, from and to (x, z), the first line looked at (z), where the towns' own squares end and begin (z), the line the downloads follow
# (x, z), and what to keep: z from, to, and what losing it costs
LEGS = {
    "vrigstad": ("mv01", 8, 125, (-850, 300), (-5980, -38000), -600, (-1300, -37420), [(-5980, -38720), (-4500, -33000), (-1500, -20000), (4000, -9500), (-600, 0)],
        # Torpsbruk, where 126 meets 30, the tarn with its stop, Lammhult, Hjälmseryd's church and junctions, the lake at Tödjestorp, Gamla Hjälmseryd, Vrigstad's south side
        [(-1300, -3700, 1000), (-8900, -10200, 1000), (-13150, -13850, 300), (-17300, -18900, 1000), (-26000, -27300, 1000), (-31000, -31700, 45), (-33000, -33700, 50), (-36700, -37420, 1000)]),
    "jonkoping": ("vrigstad", 8, 170, (0, -600), (-19000, -45650), -1340, (380, -45620), [(-19000, -46500), (-17300, -30300), (-11700, -17500), (-9000, -10000), (0, 0)],
        # the road leaves Vrigstad to the west, so the first square lies there. Where 127 turns off, Svenarum, Hok, the lake north of it, where 30 meets the E4, Jönköping's south side
        [(-1340, -1700, 1000), (-12000, -13300, 600), (-16700, -19000, 1000), (-20500, -21500, 150), (-29000, -31500, 1000), (-42800, -45620, 1000)]),
    # road 25 runs east, so this leg is looked at with the map turned a quarter (TURN): x is the real z, z the real -x
    "kalmar": ("vaxjo", 13, 170, (0, 0), (23080, -93500), -1340, (-1300, -93265), [(22900, -94500), (23764, -89402), (20235, -78934), (16519, -68401), (18990, -57904), (15843, -42865), (16627, -31128), (11121, -26741), (9483, -19226), (1141, -11363), (576, -7488), (155, 0)],
        # Växjö's east side, Furuby, Hovmantorp, Lessebo, Eriksmåla, Boda glasbruk, Nybro, Trekanten, Smedby and the E22
        [(-1340, -2500, 1000), (-13000, -14500, 60), (-19000, -21400, 1000), (-27300, -29400, 1000), (-40000, -41400, 60), (-52200, -53900, 800), (-65800, -69600, 1000), (-79000, -80400, 60), (-86200, -87900, 500), (-90500, -93265, 1000)]),
    "moheda": ("moheda", 0, 200, (9525, 11700), (8398, 3300), 11600, None, [(0, 0), (14324, 14600)], []),  # from Växjö, road 30 between Öjaby and Ör; the rest of the way stays whole
    # to Värnamo, one cut in each: road 126 north of Alvesta, and road 27 from west of the town to past Rydaholm (turned). Together they are to move Värnamo some 15 km east, or the E4 could not be built on to Stigamo.
    # Chosen from the list by hand, for that, for the railway by 126 and to keep the two cuts out of each other's squares
    "alvesta": ("moheda", 0, 200, (-1041, 11221), (-318, 2531), 8900, None, [(-600, 1400), (-800, 11300)], []),
    "rydaholm": ("moheda", 0, 200, (-3276, 19635), (9119, 334), 18500, None, [(9119, 300), (9060, 1700), (9952, 5186), (11022, 7367), (8243, 10420), (4875, 13855), (2933, 16035), (554, 17760), (-2400, 19176)], []),
    # the E4 north from Värnamo past Skillingaryd and Vaggeryd. Just so much is taken out that the road and the railway from Vaggeryd to Hok meet the ones in Hok's square
    "stigamo": ("varnamo", 7, 170, (2038, 1486), (4311, -36716), -1280, (-1280, -35880), [(4300, -36900), (3800, -27000), (3900, -19000), (2500, -8000), (2400, 1500)],
        # Klevshult, Skillingaryd, Vaggeryd
        [(-17900, -19300, 500), (-25500, -28600, 1000), (-33000, -35880, 1000)]),
}
TURN = sys.argv[1] in ("kalmar", "rydaholm")
def real(x, z): return (-z, x) if TURN else (x, z)
BASE, ROWS, LIMIT, FROM, TO, FIRST, EDGE, LINE, KEEP = LEGS[sys.argv[1]]
folder, ROWS = sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else ROWS
sys.argv = [sys.argv[0], BASE]
_bw = open("tools/build_world.py").read()
exec(compile(_bw[:_bw.index("def nmd_cover")], "build_world.py", "exec"))  # its fetch, LL, NMD and nmd_classes in the base town's metres, without building anything

STEP20, WIDE, ROW = 20, 2700, 129  # m between lines, m looked at each side of the road, lines in a square
APART = 80  # lines between two seams at least: one to a square
SEAM = 90  # what a seam costs just by being one
MAIN = {"motorway": 1, "trunk": 1, "primary": 1, "motorway_link": 1.1, "trunk_link": 1.1, "primary_link": 1.1, "secondary": 1.3, "tertiary": 1.6}  # what the road may consist of, and how gladly
THING = dict(road=9, small=5, path=1.5, water=60, stream=7, lake=8)


def ways_along():
    os.makedirs(folder, exist_ok=True)
    road = [(np.interp(z, *zip(*[(b, a) for a, b in LINE])), z) for z in range(LINE[0][1] + 220, LINE[-1][1] + 1, 500)]
    want = {(math.floor((LON0 + a / KX) * 20), math.floor((LAT0 - b / KY) * 20)) for x, z in road for dx in range(-WIDE - 1000, WIDE + 1001, (WIDE + 1000) // 2) for a, b in [real(x + dx, z)]}
    at, ways = {}, {}
    for t in (t for b in sorted(want) for t in osm_box(folder, *b)):
        for n in t.iter("node"):
            e, s = (float(n.get("lon")) - LON0) * KX, -(float(n.get("lat")) - LAT0) * KY
            at[n.get("id")] = (s, -e) if TURN else (e, s)
        for w in t.iter("way"):
            g = {q.get("k"): q.get("v") for q in w.findall("tag")}
            if g.keys() & {"highway", "railway", "waterway", "natural", "building"}: ways[w.get("id")] = (g, [q.get("ref") for q in w.findall("nd")])
    return at, ways


def the_road(at, ways):  # the shortest way along the big roads, a point every 5 m, and what road each is
    G, kind = collections.defaultdict(list), {}
    for g, n in ways.values():
        if g.get("highway") in MAIN:
            for a, b in zip(n, n[1:]):
                d = math.dist(at[a], at[b]) * MAIN[g["highway"]]
                kind[a, b] = kind[b, a] = g["highway"].startswith("motorway")
                G[a].append((b, d))
                if g.get("oneway") != "yes" and g["highway"] != "motorway": G[b].append((a, d))
    a, b = (min(G, key=lambda n: math.dist(at[n], q)) for q in (FROM, TO))
    q, best, prev = [(0, a)], {a: 0}, {}
    while q:
        d, u = heapq.heappop(q)
        if u == b: break
        for v, c in G[u]:
            if d + c < best.get(v, 1e18): best[v] = d + c; prev[v] = u; heapq.heappush(q, (d + c, v))
    o = [b]
    while o[-1] != a: o.append(prev[o[-1]])
    o = o[::-1]
    R = np.array([at[i] for i in o])
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(R, axis=0).T))]
    u = np.arange(0, s[-1], 5)
    return np.c_[np.interp(u, s, R[:, 0]), np.interp(u, s, R[:, 1])], np.array([kind[e] for e in zip(o, o[1:])])[np.searchsorted(s, u, "right") - 1], set(zip(o, o[1:]))


def main():
    at, ways = ways_along()
    P, broad, mine = the_road(at, ways)
    zs = np.arange(FIRST, max(TO[1] - 1, P[-1, 1]), -STEP20)
    n = len(zs)
    hit = [np.nonzero((P[:-1, 1] >= z) != (P[1:, 1] >= z))[0] for z in zs]
    over_again = np.array([len(h) != 1 for h in hit])  # the road goes back over these lines: no join there
    assert all(map(len, hit)) and over_again.mean() < .05, "the road does not run that way"
    hit = np.array([h[0] for h in hit])
    x = P[hit, 0]
    def heading(i): a, b = P[np.maximum(0, i - 30)], P[np.minimum(len(P) - 1, i + 30)]; return np.degrees(np.arctan2(b[:, 0] - a[:, 0], a[:, 1] - b[:, 1]))
    head = heading(hit)
    winds = abs(heading(np.maximum(hit - 60, 0)) - head) + abs(heading(np.minimum(hit + 60, len(P) - 1)) - head)
    u = np.arange(-1500, 1501, 20)
    N, E = lm.sweref(*LL(*real(x[:, None] + u - OX, np.repeat(zs[:, None].astype(float), len(u), 1) - OZ)))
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
        hw = g.get("highway")
        k = ("rail" if g.get("railway") == "rail" and not g.get("service") else "road" if hw in ("motorway", "trunk", "primary", "secondary", "tertiary", "unclassified", "residential") else "small" if hw in ("service", "track") else "path" if hw
            else "water" if g.get("waterway") in ("river", "canal") else "stream" if g.get("waterway") in ("stream", "ditch") else "lake" if g.get("natural") == "water" else None)
        if not k: continue
        q = [i for i in ids if i in at]
        for a, b in [(at[a], at[b]) for a, b in zip(q, q[1:]) if (a, b) not in mine and (b, a) not in mine]:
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
        shut[i] = over_again[max(0, i - 15):i + 16].any() or any(k in ("lake", "water") and abs(d) < (350 if k == "lake" else 120) for l in over[max(0, i - 4):i + 5] for k, d, _ in l)
    def things(i, j):
        cost = 0.0
        far = lambda d: math.exp(-abs(d) / 500)
        for k in {q[0] for q in over[i] + over[j]}:
            a, b = ([q[1:] for q in over[m] if q[0] == k] for m in (i, j))
            if k == "water" and len(a) != len(b): cost += 80 * abs(len(a) - len(b)) * far(min(abs(q[0]) for q in a + b))  # a river goes on as a river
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
    seams = collections.defaultdict(list)
    good = np.nonzero((own < LIMIT) & ~shut)[0]
    for i in good:
        j = good[(good > i + 40) & (broad[hit[good]] == broad[hit[i]])]  # never from a motorway to another road
        cost = own[i] + own[j] + .4 * abs(head[i] - head[j]) + 1e3 * (abs(head[i] - head[j]) > 50) + 30 * ((kind[j] != kind[i]) * w).sum(1) + 2 * (abs(lie[j] - lie[i]) * w).sum(1) + .15 * abs(level[j] - level[i])
        for jj, k in zip(j[cost < LIMIT], cost[cost < LIMIT]):
            if (k := k + things(i, jj)) < LIMIT: seams[jj].append((i, k))
    print(sum(map(len, seams.values())), "pairs of places would do")

    if not EDGE:  # one cut, and the town beyond it stands where that puts it: the best places
        shown = []
        for k, i, j in sorted((k, i, j) for j, l in seams.items() for i, k in l):
            if any(abs(i - a) + abs(j - b) < 20 for a, b in shown): continue
            shown.append((i, j))
            print(f"leave the real z {zs[i]} for {zs[j]}: {(hit[j] - hit[i]) * 5 / 1000:.1f} km less, moves by ({x[i] - x[j]:.0f}, {zs[i] - zs[j]}); cost {k:.0f}, road {head[i]:.0f} and {head[j]:.0f} degrees")
            if len(shown) == 25: return

    loss = np.zeros(n)
    for a, b, v in KEEP: m = (zs <= a) & (zs >= b); loss[m] += v / m.sum()
    lost = np.r_[0, np.cumsum(loss)]
    a, b = (round((zs[0] - z) / STEP20) for z in EDGE)
    out = b - a - ROWS * ROW  # lines to take out in all
    best, back = np.full((n, out + 1), 1e9), {}  # the cheapest way to go on from line j with so many taken out already
    pre, came = np.full((n, out + 1), 1e9), np.full((n, out + 1), -1)  # and the best such start at least APART before
    best[max(a, 0), 0] = 0
    r = np.arange(out + 1)
    for j in range(max(a, 0), b + 1):
        for i, k in seams.get(j, []):
            g = j - i
            if i < a + 40 or g > out: continue
            room = (i - a - r[:out + 1 - g]) % ROW
            v = np.where((room >= 18) & (room <= ROW - 18), pre[i, :out + 1 - g] + k + SEAM + lost[j] - lost[i + 1], 1e9)  # no nearer a square's side than 360 m
            for m in np.nonzero(v < best[j, g:])[0]: best[j, g + m] = v[m]; back[(j, g + m)] = (i, m, k)
        if j > max(a, 0): pre[j], came[j] = pre[j - 1], came[j - 1]
        if j - APART >= max(a, 0):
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
