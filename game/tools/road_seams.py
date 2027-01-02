"""After tools/road_join.py (D-037, D-038): what goes over a side between two squares must cross it at the same point in both, and a bridge by the side be known to both. OSM's ways do, but where
OSM lay off its place each square moved its small roads for itself (lm_buildings.py). The square further along the road gives way; the towns' data is never touched.

Usage (from game/): python3 tools/road_seams.py            (changes data/mvNN.json, vjNN.json, vxNN.json, vkNN.json and vnNN.json; run again it moves nothing)
"""
import json, math

# The road from Moheda to Vrigstad (D-037, D-038), roads 126 and 30: rows of squares from Moheda's north side to Vrigstad's south side, two abreast where the road
# slants. [row, centre x] in the game's metres (Moheda's, its zero in the middle of Moheda), on a 10 m grid so squares meet point for point. world/areas.gd ROADS has the same.
ROAD_HALF, ROAD_AT = 1290, [(0, -625), (1, -650), (1, 1930), (2, 2520), (3, 3500), (4, 1900), (5, -490), (5, 2090), (6, -200), (7, -50)]
ROAD = {f"mv{i + 1:02}": (x, -1300 - ROAD_HALF * (2 * row + 1)) for i, (row, x) in enumerate(ROAD_AT)}
VRIGSTAD_AT = (-100, -23240)  # Vrigstad's centre in the same metres
# And on to Jönköping, road 30 and the E4: two squares west of Vrigstad, where the road leaves it, then north. Centres in Vrigstad's metres
ROAD |= {f"vj{i + 1:02}": (VRIGSTAD_AT[0] + x, VRIGSTAD_AT[1] + z) for i, (x, z) in enumerate([(-2590, -910), (-5170, -910), (-4700, -3490), (-5230, -6070), (-6340, -8650), (-7320, -11230),
    (-7590, -13810), (-7590, -16390), (-7500, -18970)])}
JONKOPING_AT = (-7190, -44800)
# And the other way, from Moheda to Växjö: county road 738 east past Ör as it is, then road 30 south (D-038)
VAXJO_AT = (14450, 10940)
ROAD |= {"vx01": (1950, 2590), "vx02": (4530, 2000), "vx03": (7110, 1900), "vx04": (8200, 4480), "vx05": (9310, 7060), "vx06": (9280, 9640), "vx07": (11860, 10230)}
# And from Växjö on to Kalmar, road 25 east (D-038). Centres in Växjö's metres; vk12 is the north half of Nybro, beside the road
ROAD |= {f"vk{i + 1:02}": (VAXJO_AT[0] + x, VAXJO_AT[1] + z) for i, (x, z) in enumerate([(2590, -230), (5170, 570), (7750, 1800), (10330, 1980), (10330, 4560), (10330, 7140), (12910, 7220), (15490, 8000),
    (18070, 8400), (20650, 7550), (23230, 7200), (23230, 4620), (25810, 7630), (28390, 8300), (30970, 8930), (33550, 8410)])}
KALMAR_AT = (50590, 20290)
# And west, to Värnamo: road 126 south to Alvesta (vn01-vn04; vn04 is the town's south half, beside the road), then road 27 (D-038)
VARNAMO_AT = (-17730, -13170)
ROAD |= {f"vn{i + 1:02}": at for i, at in enumerate([(-630, 2590), (-630, 5170), (-630, 7750), (-630, 10330), (-3210, 6100), (-5790, 4900), (-5160, 2320), (-7740, 2320), (-8700, -260), (-9800, -2840),
    (-9790, -5420), (-12370, -5420), (-12370, -8000), (-14950, -8000), (-14950, -10580), (-17530, -10580)])}
# And from Värnamo on north to Stigamo, the E4 (D-038): ve01 beside the town, then Skillingaryd (ve05) and Vaggeryd (ve08, ve09), and east to Hok's square. Centres in Värnamo's metres
ROAD |= {f"ve{i + 1:02}": (VARNAMO_AT[0] + x, VARNAMO_AT[1] + z) for i, (x, z) in enumerate([(2590, 10), (2590, -2570), (2650, -5150), (2900, -7730), (2600, -10310), (2700, -12890), (3200, -15470),
    (3590, -18050), (6170, -18050), (2570, -20630), (5150, -20630), (7730, -20630)])}
# And from Alvesta straight on to Växjö, road 25/27 (D-038): av01 and av02, av03 to Räppe, and av04, Alvesta's east side, under av01
ROAD |= {"av01": (1950, 6560), "av02": (4530, 6810), "av03": (6700, 9390), "av04": (1950, 9140)}
# These lie between two towns that stand a little nearer each other than in reality, and no cut is needed: the country between is pressed together evenly, 5 %, so that every road meets its
# own on both sides. [[game's x where it begins, how far the land there is moved (x, z), from Moheda's metres], the same where it ends, and how much it is lifted over Moheda's zero, from
# x to x: it only rises or falls where there is no lake, since a lake must lie level]
PRESSED = {k: ((660, 680, -2920), (7990, 328.5, -2762.5), ((660, 18.9), (3720, 18.9), (5400, 8.2), (5720, 8.2), (7060, -.3), (7290, -.3), (7870, -4.0))) for k in ("av01", "av02", "av03", "av04")}
WHOLE = {k: "moheda" for k in ("mv01", "mv02", "mv03", "mv04", "vx01", "vx02", "vx03", *PRESSED)} | {f"vn{i:02}": "varnamo" for i in range(6, 17)} | {"ve01": "varnamo"}  # these are the country as it is, built one by one (build_world.py), in this town's metres
# The stretches of real country the road is put together of, south to north, chosen by road_plan.py; the squares in WHOLE are not made of them. Each moves in one piece by
# "by" from its real place, never turned. [from where in the game (z) it goes on, by (x, z), whose metres its real place is in, the country to fetch: centre there and half width]
PARTS = {"south0": (11600, VAXJO_AT, "vaxjo", (-3850, -1990, 2690)), "south1": (6500, (0, 0), "moheda", (8750, 4900, 2010)),
    "part0": (-1300, (0, 0), "moheda", (3500, -10330, 1290)), "part1": (-10240, (580, 2920), "moheda", (2120, -14400, 2150)), "part2": (-12720, (860, 3800), "moheda", (-60, -18040, 2600)),
    "part3": (-15760, (3260, 8640), "moheda", (-2460, -26480, 2600)), "part4": (-19920, VRIGSTAD_AT, "vrigstad", (50, 2310, 1400)),
    "north0": (-22860, VRIGSTAD_AT, "vrigstad", (-3875, -1870, 2620)), "north1": (-26460, (4960, -14640), "vrigstad", (-11070, -15400, 4480)),
    "north2": (-33620, (9330, -4680), "vrigstad", (-16890, -30210, 2170)), "north3": (-36160, JONKOPING_AT, "jonkoping", (-450, 5400, 4150)),
    "east0": (-15750, VAXJO_AT, "vaxjo", (2870, 170, 2570)), "east1": (-18890, (470, 2470), "vaxjo", (20500, 9660, 3080)), "east2": (-23050, (-3110, 1860), "vaxjo", (27870, 13590, 4060)),
    "east3": (-26470, (-25410, 350), "vaxjo", (55080, 18400, 4200)), "east4": (-32870, (-29030, 2080), "vaxjo", (65980, 15370, 5080)), "east5": (-41030, KALMAR_AT, "kalmar", (-5430, -1070, 5130)),
    "alve0": (11600, (680, -2920), "moheda", (-1310, 10500, 4130)), "alve1": (4200, (0, 0), "moheda", (-630, 3000, 1900)),  # road 126, south of the cut and north of it
    "stig0": (-14450, VARNAMO_AT, "varnamo", (2600, -2500, 2200)), "stig1": (-16570, (-17653, -7350), "varnamo", (2600, -10080, 2200)),
    "stig2": (-18290, (-18380, -4270), "varnamo", (3450, -14860, 2200)), "stig3": (-19970, (-18320, 3345), "varnamo", (5740, -30840, 7700)),
    "west0": (6000, VARNAMO_AT, "varnamo", (13430, 19270, 1900)), "west1": (3885, (680, -2920), "moheda", (-3890, 9020, 1500))}  # road 27, west of the cut and east of it: Alvesta's land again
EAST = tuple(p for p in PARTS if p[:4] == "east")  # these go on eastwards: "from where" is then the game's -x
TURNED = EAST + ("west0", "west1")  # and so is it here, where the road comes from the west
# Each leg road_join.py makes: its stretches, its squares, the country they lie in (x from, to, z from, to), and the town it starts in, if that does not stand at its real height over Moheda: how high (areas.gd ROADS)
LEGS = {"vrigstad": ([p for p in PARTS if p[:4] == "part"], list(ROAD)[4:10], (-2400, 5400, -22000, -9000), None),
    "jonkoping": ([p for p in PARTS if p[:5] == "north"], list(ROAD)[10:19], (-9100, -1300, -43600, -22700), ("vrigstad", 44.8)),
    "kalmar": (list(EAST), [k for k in ROAD if k[:2] == "vk"], (9300, 21200, -49400, -15600), ("vaxjo", 4.7)),
    "moheda": (["south0", "south1"], [k for k in ROAD if k[:2] == "vx"][3:], (6800, 13250, 3100, 11600), ("vaxjo", 4.7)),
    "alvesta": (["alve0", "alve1"], ["vn01", "vn02", "vn03", "vn04"], (-1960, 700, 1260, 11660), ("moheda", 18.9)),
    "stigamo": (["stig0", "stig1", "stig2", "stig3"], [f"ve{i:02}" for i in range(2, 13)], (-16480, -8680, -35120, -14420), ("varnamo", -56.4)),
    "rydaholm": (["west0", "west1"], ["vn05"], (4770, 7430, 1880, 4540), ("moheda", -49.8))}  # so high that the last stretch, Moheda's own land, is not lifted
# Where the railway has no partner anywhere near across the line (the main line leaves the road for Nässja there): drawn by hand between the lakes, from the line to where it is on its real
# way again. road_join.py lays it in the squares, build_world.py --overview on the paper map
RAIL = {"part3": [(1515, -16100), (1470, -16270), (1425, -16525), (1405, -16780), (1590, -17400), (2000, -17790), (2670, -18080), (3330, -18420), (4170, -18600), (5125, -19042)],
    "east2": [(13390, -23250), (13440, -23420), (13580, -23600), (13850, -23720), (14200, -23760), (14600, -23790), (15040, -23880), (15265, -23995), (15432, -24092), (15617, -24198)]}  # past the lake by Hovmantorp, turned like its leg
# Where a motorway cannot go on, since the land it comes from is left out (the E4 from Vaggeryd, west of road 30): from this point, heading so many degrees west of south, it turns off to the
# west with this radius (m) for so many degrees more, and out over the side of the square
OFF = {"north2": (-8215, -34410, 21.9, 700, 53)}

RANK = ["motorway", "trunk", "primary", "secondary", "tertiary", "unclassified", "residential"]
REACH = 40.0  # further apart than this are two roads, not one
BANK = 60.0
EASE = 150.0  # a road moved at the side is back in its own place this far in
SQUARES = {"moheda": (0, 0, 1300), **{k: (x, z, ROAD_HALF) for k, (x, z) in ROAD.items()}, "vrigstad": (*VRIGSTAD_AT, 1300), "jonkoping": (*JONKOPING_AT, 1300), "vaxjo": (*VAXJO_AT, 1300), "kalmar": (*KALMAR_AT, 1300), "varnamo": (*VARNAMO_AT, 1300)}
TOWNS = ("moheda", "vrigstad", "jonkoping", "vaxjo", "kalmar", "varnamo")  # their own data is never touched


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
                keep, give = (b, a) if b in TOWNS else (a, b)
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
    for k in ROAD: json.dump(data[k], open(f"data/{k}.json", "w"), separators=(",", ":"))


if __name__ == "__main__": main()
