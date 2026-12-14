"""Standard review viewpoints for a place, from its data file: prints one `name x z heading` per line (tests/review.sh renders them).
The same kinds of view in every place, so two places can be compared miss by miss (D-008). Local metres, heading 0 = north, 90 = east."""
import sys, json, math, collections

d = json.load(open(f"data/{sys.argv[1]}.json"))
ways = [r for r in d["r"] if r[0] in ("residential", "tertiary", "secondary", "primary", "trunk", "unclassified", "living_street", "service", "pedestrian")]
samples = []  # (x, z, tangent heading) every ~5 m along every way
for r in ways:
    p = r[1]
    for a, b in zip(p, p[1:]):
        n = max(1, int(math.dist(a, b) // 5))
        for k in range(n): samples.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n, math.atan2(b[0] - a[0], -(b[1] - a[1])), r))
heading = lambda a, b: math.degrees(math.atan2(b[0] - a[0], -(b[1] - a[1]))) % 360
centroid = lambda poly: (sum(q[0] for q in poly[:-1]) / (len(poly) - 1), sum(q[1] for q in poly[:-1]) / (len(poly) - 1))
inside = lambda q: abs(q[0]) < 1200 and abs(q[1]) < 1200
out = []

def look_at(name, target, dist=30):  # stand on a way about `dist` m from the target and look at it, clear of buildings
    s = min((s for s in samples if inside(s) and all(math.dist(s[:2], h) > 14 for h in houses)), key=lambda s: abs(math.dist(s[:2], target) - dist), default=None)
    if s: out.append((name, s[0], s[1], heading(s[:2], target)))

def along(name, s):
    out.append((name, s[0], s[1], math.degrees(s[2]) % 360))

houses = [centroid(b[1]) for b in d["b"] if len(b[1]) > 3]
homes = [centroid(b[1]) for b in d["b"] if len(b[1]) > 3 and b[0] != "industrial"]  # the village, without its works
cx, cz = (sum(h[0] for h in houses) / len(houses), sum(h[1] for h in houses) / len(houses)) if houses else (0, 0)
core = sorted(houses, key=lambda h: math.dist(h, (cx, cz)))[:max(1, len(houses) // 4)]  # the densest quarter: the village itself
mid = lambda pts: (sum(h[0] for h in pts) / len(pts), sum(h[1] for h in pts) / len(pts))
# 1 the longest named road in the village, along it
def reach(r): return sum(1 for s in samples if s[3] is r and math.dist(s[:2], mid(core)) < 250) if r[4] else 0  # named, longest within 250 m of the middle
main = max(ways, key=reach)
along("main_street", min((s for s in samples if s[3] is main), key=lambda s: math.dist(s[:2], mid(core))))
# 2 the junction of most ways nearest the middle
deg = collections.Counter((round(q[0]), round(q[1])) for r in ways for q in (r[1][0], r[1][-1]))
j = min((q for q, n in deg.items() if n >= 3), key=lambda q: math.dist(q, mid(core)), default=None)
if j: look_at("junction", j, 15)
# 3-4 churches and shops
ch = [centroid(b[1]) for b in d["b"] if b[0] == "church" and len(b[1]) > 3]
if ch: look_at("church", min(ch, key=lambda c: math.dist(c, mid(core))), 70)
shops = [p[2:4] for p in d["poi"]]
if shops: look_at("shops", mid(sorted(shops, key=lambda s: math.dist(s, mid(core)))[:6]), 25)
# 5 the residential street with most houses beside it
def beside(s): return sum(1 for h in core if abs(h[0] - s[0]) < 25 and abs(h[1] - s[1]) < 25)
res = [s for s in samples if s[3][0] in ("residential", "living_street", "unclassified") and inside(s)]
if res: along("houses", max(res[::3], key=beside))
# 6 the water, from 14 m off
wp = [q for w in d["river"] + d["stream"] for q in w if inside(q)] + [q for w in d["water"] for q in w[:-1] if inside(q)]
if wp:
    w = min(wp, key=lambda q: math.dist(q, mid(core)))
    look_at("water", w, 14)
# 7 the edge of the village, looking out
if core:
    far = max(homes, key=lambda h: math.dist(h, mid(core)) if math.dist(h, (cx, cz)) < 900 else 0)
    look_at("edge", far, 30)
# 8 the railway, if any
if d["rail"]: look_at("rail", d["rail"][0][len(d["rail"][0]) // 2], 20)
for o in out: print(o[0], round(o[1], 1), round(o[2], 1), round(o[3]))
