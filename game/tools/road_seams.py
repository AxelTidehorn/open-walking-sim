"""After tools/build_world.py mv01..mv18 (D-037): what goes over a side between two squares must cross it at the same point in both, and a bridge by the side be known to both. OSM's ways do, but where
OSM lay off its place each square moved its small roads for itself (lm_buildings.py). The square further along the road gives way; the towns' data is never touched.

Usage (from game/): python3 tools/road_seams.py            (changes data/mvNN.json; run again it moves nothing)
"""
import json, math

# The road from Moheda to Vrigstad (D-037), roads 126 and 30: rows of squares from Moheda's north side to Vrigstad's south side, each row moved sideways to
# follow the road, two abreast where it slants. All in Moheda's metres and from its height zero, on its 5 m grid, so squares meet point for point; over the
# last one the metres go over to Vrigstad's own (road_widths.py place_ll). [row, centre x]; world/areas.gd ROADS has the same.
ROAD_HALF, ROAD_AT = 1290, [(0, -625), (1, -650), (1, 1930), (2, 2520), (3, 3685), (4, 3275), (5, 1995), (6, -1075), (6, 1505), (7, -3240), (7, -660), (8, -3515), (9, -3775),
    (10, -3265), (11, -3050), (12, -5305), (12, -2725), (13, -5620)]
VRIGSTAD_AT = (-5980, -38720)  # Vrigstad's centre in the same metres
ROAD = {f"mv{i + 1:02}": (x, -1300 - ROAD_HALF * (2 * row + 1)) for i, (row, x) in enumerate(ROAD_AT)}

# A stretch taken out (road_cut.py): north of this line the game has what really lies further on, moved by CUT_BY. All above is where the squares really lie
CUT_LINE, CUT_BY, CUT_OUT = -6168, (-1318, 2580), "mv04"

RANK = ["trunk", "primary", "secondary", "tertiary", "unclassified", "residential"]
REACH = 40.0  # further apart than this are two roads, not one
BANK = 60.0
EASE = 150.0  # a road moved at the side is back in its own place this far in
def moved(x, z): return (x + CUT_BY[0], z + CUT_BY[1]) if z < CUT_LINE - CUT_BY[1] else (x, z)


SQUARES = {"moheda": (0, 0, 1300), **{k: (*moved(*c), ROAD_HALF) for k, c in ROAD.items() if k != CUT_OUT}, "vrigstad": (*moved(*VRIGSTAD_AT), 1300)}  # and where they lie in the game


def crossings(D, o, axis, at, lo, hi):  # [road, its place in the way, how far along the side], in the road's metres
    out = []
    for r in D["r"]:
        for i, (a, b) in enumerate(zip(r[1], r[1][1:])):
            u, v = a[axis] + o[axis] - at, b[axis] + o[axis] - at
            if u * v < 0 or u == 0 != v:
                w = a[1 - axis] + o[1 - axis] + (b[1 - axis] - a[1 - axis]) * u / (u - v)
                if lo < w < hi: out.append((r, i, w))
    return out


def main():
    data = {k: json.load(open(f"data/{k}.json")) for k in SQUARES}
    names = list(SQUARES)
    for n, a in enumerate(names):
        for b in names[n + 1:]:
            A, B = SQUARES[a], SQUARES[b]
            for axis in (0, 1):
                d = B[axis] - A[axis]
                lo, hi = max(A[1 - axis] - A[2], B[1 - axis] - B[2]), min(A[1 - axis] + A[2], B[1 - axis] + B[2])
                if abs(abs(d) - A[2] - B[2]) > 1 or hi - lo < 1: continue
                at = A[axis] + math.copysign(A[2], d)
                keep, give = (b, a) if b == "vrigstad" else (a, b)
                fixed, own = (crossings(data[k], SQUARES[k], axis, at, lo, hi) for k in (keep, give))
                o, left, worst = SQUARES[give], list(fixed), 0.0
                moved = {}
                for r, i, w in own:
                    near = [f for f in left if f[0][0] == r[0] and abs(f[2] - w) < REACH]
                    if not near: print(f"{a}-{b}: a {r[0]} at {w:.0f} has nothing to meet in {keep}"); continue
                    f = min(near, key=lambda f: abs(f[2] - w))
                    left.remove(f)
                    by = f[2] - w
                    if len(f[0]) > 7: r[7:8] = [f[0][7]]  # and as wide as there
                    worst = max(worst, abs(by))
                    rank = RANK.index(r[0]) if r[0] in RANK else len(RANK)
                    for q in r[1]: moved.setdefault(tuple(q), []).append((rank, by, abs(q[axis] + o[axis] - at)))
                for f in left: print(f"{a}-{b}: a {f[0][0]} at {f[2]:.0f} has nothing to meet in {give}")
                for r in data[give]["r"]:  # a junction goes with its biggest road, which never gives way to a small one
                    for q in r[1]:
                        if tuple(q) not in moved: continue
                        _, by, off = min(moved[tuple(q)], key=lambda m: (m[0], -abs(m[1])))
                        q[1 - axis] = round(q[1 - axis] + by * max(0.0, 1 - max(0.0, off - 100) / EASE), 1)
                for k, to in ((a, b), (b, a)):  # a road's bank up to a bridge just over the side reaches into this square too, so it has to know of the bridge
                    if to not in ROAD: continue
                    K, T = SQUARES[k], SQUARES[to]
                    for r in data[k]["r"]:
                        if r[3] != "bridge" or min(abs(q[axis] + K[axis] - at) for q in r[1]) > BANK: continue
                        line = [[round(q[0] + K[0] - T[0], 1), round(q[1] + K[1] - T[1], 1)] for q in r[1]]
                        if not any(e[3] == "bridge" and math.dist(e[1][0], line[0]) < 1 for e in data[to]["r"]): data[to]["r"].append([r[0], line] + r[2:]); print(f"{to}: knows of {k}'s bridge at {line[0]}")
                print(f"{a}-{b}: {len(own)} roads over the side, the furthest off by {worst:.1f} m")
    for k in SQUARES.keys() & ROAD.keys(): json.dump(data[k], open(f"data/{k}.json", "w"), separators=(",", ":"))


if __name__ == "__main__": main()
