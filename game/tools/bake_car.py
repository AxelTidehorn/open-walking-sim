# Meshy car GLB with a flat-colour texture -> game/assets/<name>.car, the part lists world/car_models.gd draws (B Gl K C Pl T H).
#   python3 tools/bake_car.py in.glb assets/estate90.car <length in metres>
# The texture must be flat colours (docs/MESHY_CARS.md): magenta body, black glass, dark grey rubber, light grey rims, white lamps, red tail lamps.
# Each triangle takes the class of the texture colour at its centre, then dark is sorted into windows and rubber by place (below). Output (little endian): per part in B Gl K C Pl T H, u32 vertex count then f32 xyz.
# The car is turned to the game's frame (length along z, nose to +z, wheels on y = 0, centred) and scaled to the given length. Needs numpy and Pillow.
import io, json, struct, sys
import numpy as np
from PIL import Image

src, dst, length = sys.argv[1], sys.argv[2], float(sys.argv[3])
BADGE_W = .42  # widest patch taken for a badge
b = open(src, "rb").read()
jl = struct.unpack("<I", b[12:16])[0]
j = json.loads(b[20:20 + jl]); o = 20 + jl + 8
def acc(i, dt, n):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
    return np.frombuffer(b, dt, a["count"] * n, o + v.get("byteOffset", 0) + a.get("byteOffset", 0))
p = j["meshes"][0]["primitives"][0]
pos = acc(p["attributes"]["POSITION"], "<f4", 3).reshape(-1, 3)
uv = acc(p["attributes"]["TEXCOORD_0"], "<f4", 2).reshape(-1, 2)
idx = acc(p["indices"], "<u4" if j["accessors"][p["indices"]]["componentType"] == 5125 else "<u2", 1).astype(int).reshape(-1, 3)
bv = j["bufferViews"][j["images"][j["textures"][j["materials"][p["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["bufferView"]]
img = np.asarray(Image.open(io.BytesIO(b[o + bv.get("byteOffset", 0):o + bv.get("byteOffset", 0) + bv["byteLength"]])).convert("RGB")).astype(int)
h, w, _ = img.shape
c = uv[idx].mean(1)  # triangle centres in UV
rgb = img[np.clip((c[:, 1] % 1 * h).astype(int), 0, h - 1), np.clip((c[:, 0] % 1 * w).astype(int), 0, w - 1)]
KEY = {"B": (255, 0, 255), "Gl": (0, 0, 0), "K": (64, 64, 64), "C": (200, 200, 200), "T": (255, 0, 0), "H": (255, 255, 255)}
names = list(KEY)
cls = np.argmin(((rgb[:, None] - np.array([KEY[n] for n in names])[None]) ** 2).sum(2), 1)
# model: length along x with the nose at -x; game: length along z with the nose at +z (a turn about y, not a mirror)
lo, hi = pos.min(0), pos.max(0)
s = length / (hi[0] - lo[0])
g = np.stack([pos[:, 2], pos[:, 1] - lo[1], -pos[:, 0]], 1) * s
g[:, 0] -= (g[:, 0].min() + g[:, 0].max()) / 2; g[:, 2] -= (g[:, 2].min() + g[:, 2].max()) / 2
tri = g[idx]
# Meshy paints windows, tyres and underside in black or dark grey, in either order. Below 45 % of the height dark is rubber (K); above it the
# windows are whichever dark covers more area there (the rest, roof rails and trim, is K). Red is a tail lamp only in the rear half.
GL, K, ym = names.index("Gl"), names.index("K"), tri[:, :, 1].mean(1)
n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
area = np.linalg.norm(n, axis=1) / 2
dark, up = (cls == GL) | (cls == K), ym >= .45 * g[:, 1].max()
win = GL if area[dark & up & (cls == GL)].sum() >= area[dark & up & (cls == K)].sum() else K
cls[dark] = np.where(up[dark] & (cls[dark] == win), GL, K)
cls[(cls == names.index("T")) & (tri[:, :, 2].mean(1) > 0)] = names.index("C")
# The belt line is the bottom of the big side windows (glass facing across the car, > 0.04 m2). Dark bits below it (door handles, wheel arch
# and lamp trim) are K, or the cabin shader would draw seats in them.
side = (cls == GL) & (np.abs(n[:, 0]) > 1.4 * area)
belt = tri[side & (area > .04)][:, :, 1].min()
cls[(cls == GL) & (ym < belt - .03)] = K
# ---------- clean-up (docs/MESHY_CARS.md): lamps only at the ends and whole, no glass in the mirrors, no badges, a lens over each lamp ----------
B, C, T, H = (names.index(k) for k in ("B", "C", "T", "H"))
cx, cz = tri[:, :, 0].mean(1), tri[:, :, 2].mean(1)
zlo, zhi = g[:, 2].min(), g[:, 2].max()
nu = n / (2 * area[:, None] + 1e-12)  # unit normals
end = np.minimum(zhi - cz, cz - zlo)  # how far a triangle is from the nearer end of the car
# neighbours across shared edges, on positions welded to 1 mm (Meshy splits vertices along UV seams)
_, uniq_first, wid_v = np.unique(np.round(g * 1000).astype(np.int64), axis=0, return_index=True, return_inverse=True)
wid_v = wid_v.reshape(-1); wid = wid_v[idx]  # welded id per vertex and per triangle corner
edges = {}
for t, (a, b2, c2) in enumerate(wid):
    for e in ((a, b2), (b2, c2), (c2, a)): edges.setdefault((min(e), max(e)), []).append(t)
nb = [[] for _ in idx]
for ts in edges.values():
    for t in ts: nb[t] += [u for u in ts if u != t]
def comps(mask):  # connected groups of the triangles in mask
    seen, out = ~mask.copy(), []
    for t in np.flatnonzero(mask):
        if seen[t]: continue
        st, grp = [t], []; seen[t] = True
        while st:
            u = st.pop(); grp.append(u)
            for v in nb[u]:
                if not seen[v]: seen[v] = True; st.append(v)
        out.append(np.array(grp))
    return out
def around(grp, skip):  # the class most of a group's outside neighbours have, by area, ignoring the classes in skip
    inn, w = set(grp.tolist()), {}
    for u in grp:
        for v in nb[u]:
            if v not in inn and cls[v] not in skip: w[cls[v]] = w.get(cls[v], 0) + area[v]
    return max(w, key=w.get) if w else B
def nearby(grp, r=.06):  # the class covering most of the end face round a patch (by area): a badge may be an island that shares no edge
    P = tri[grp].reshape(-1, 3); lo2, hi2 = P.min(0) - r, P.max(0) + r
    m = np.all((tri.mean(1) > lo2) & (tri.mean(1) < hi2), 1) & (np.sign(cz) == np.sign(cz[grp].mean())); m[grp] = False
    w = np.bincount(cls[m], area[m], len(names))
    return int(np.argmax(w)) if w.sum() else B
def flush(grp):  # press a badge flat into the body round it: its vertices onto the plane through the ring of vertices about it
    inner = set(wid[grp].ravel().tolist())
    ring = {w for u in grp for v in nb[u] for w in wid[v] if w not in inner}
    if len(ring) < 3: return
    R = np.array([g[uniq_first[w]] for w in ring]); c0 = R.mean(0)
    nrm = np.linalg.svd(R - c0)[2][2]
    m = np.isin(wid_v, list(inner))
    g[m] -= ((g[m] - c0) @ nrm)[:, None] * nrm
cls[((cls == H) | (cls == T)) & (end > .5)] = C  # white or red away from the ends is wheel rims and trim, not a lamp
if not (cls == H).any():  # Meshy painted the headlamps grey: the larger forward-facing light grey patches off the middle
    for grp in comps((cls == C) & (zhi - cz < .5) & (nu[:, 2] > .5)):
        if abs(cx[grp].mean()) > .35 and area[grp].sum() > .01: cls[grp] = H
xw = np.abs(tri[side & (area > .04)][:, :, 0]).max()
cls[(cls == GL) & (np.abs(cx) > xw + .03)] = K  # mirror glass stands out past the side windows: no cabin in it
for L in (H, T):  # a black patch joined to a lamp, on the same end face and within its height, is the lamp's dark part (Meshy's smoked lenses)
    lamp = cls == L
    for grp in comps((cls == K) & (end < .3) & (np.abs(nu[:, 2]) > .5)):
        touch = [v for u in grp for v in nb[u] if lamp[v]]
        if not touch or area[grp].sum() > .06 or np.abs(tri[grp][:, :, 0]).min() < .25: continue  # not the grille or plate between the lamps
        ly = tri[touch][:, :, 1]
        if tri[grp][:, :, 1].min() > ly.min() - .03 and tri[grp][:, :, 1].max() < ly.max() + .03: cls[grp] = L
for _ in range(3):  # fill dark wedges and gaps in a lamp: a triangle with two neighbours of one lamp is lamp
    for t in np.flatnonzero((cls != H) & (cls != T) & (end < .5)):
        for L in (H, T):
            if sum(cls[v] == L for v in nb[t]) >= 2: cls[t] = L
for L in (H, T):  # specks
    for grp in comps(cls == L):
        if area[grp].sum() < .004: cls[grp] = around(grp, {H, T})
# a black blot in the paint on one side only: the models are symmetric, so a blot with no like twin across the car is a fault, not a handle or vent
blots = [grp for grp in comps((cls == K) & (np.abs(nu[:, 0]) > .7) & (ym > .55)) if {cls[v] for u in grp for v in nb[u]} - {K} == {B}]
at_ = np.array([[cx[q].mean(), ym[q].mean(), cz[q].mean(), area[q].sum()] for q in blots]).reshape(-1, 4)
for grp, (x_, y_, z_, a_) in zip(blots, at_):
    twin = (np.linalg.norm(at_[:, :3] - [-x_, y_, z_], axis=1) < .12) & (at_[:, 3] > a_ / 2) & (at_[:, 3] < a_ * 2)
    if a_ > .008 and not twin.any():
        print("blot at x %.2f y %.2f z %.2f, %.3f m2" % (cx[grp].mean(), ym[grp].mean(), cz[grp].mean(), area[grp].sum()))
        cls[grp] = B
for X in (C, K):  # badges: small compact chrome or black patches on the middle of the front or back (not grille slats), chrome first: a
    for grp in comps(cls == X):  # badge in a grille becomes grille, then a black badge (or a chrome one on black, now black) becomes paint
        P = tri[grp].reshape(-1, 3)
        bw, bh = np.ptp(P[:, 0]), np.ptp(P[:, 1])
        if end[grp].mean() < .45 and abs(cx[grp].mean()) < .2 and P[:, 1].mean() > .45 and (max(bw, bh) < .1 or (bw < BADGE_W and bh < .3 and min(bw, bh) > .35 * max(bw, bh))):
            print("badge", names[X], "at x %.2f y %.2f z %.2f, %.2f x %.2f m" % (P[:, 0].mean(), P[:, 1].mean(), P[:, 2].mean(), bw, bh))
            cls[grp] = nearby(grp)
            flush(grp)
def hull(P):  # 2D convex hull, counter-clockwise
    P = sorted(set(map(tuple, np.round(P, 5))))
    def half(pts):
        h2 = []
        for q in pts:
            while len(h2) >= 2 and (h2[-1][0] - h2[-2][0]) * (q[1] - h2[-2][1]) - (h2[-1][1] - h2[-2][1]) * (q[0] - h2[-2][0]) <= 0: h2.pop()
            h2.append(q)
        return h2
    return np.array(half(P)[:-1] + half(P[::-1])[:-1])
tri = g[idx]  # badges pressed flat moved vertices
# A lens over each lamp: the outline of the lamp's triangles (convex, on the plane they face) a few mm in front of everything inside it, with
# walls back to the body, so the lamp is whole, its edge straight and nothing pokes through. One on its end and top faces, and per 0.35 m
# piece of it, so a long or curved lamp (a bar across the boot, one up a pillar) follows the body; a piece too curved for that keeps its triangles.
def lens(sub, f):
    nv = (nu[sub] * area[sub, None]).sum(0); nv /= np.linalg.norm(nv)
    ref = tri[sub].reshape(-1, 3).mean(0)
    a1 = np.cross([0, 1, 0] if f != 1 else [1, 0, 0], nv); a1 /= np.linalg.norm(a1); a2 = np.cross(nv, a1)
    uvp = lambda Q: np.stack([(Q - ref) @ a1, (Q - ref) @ a2], -1)
    ring = hull(uvp(tri[sub].reshape(-1, 3)))
    if len(ring) < 3: return []
    V = g[np.abs((g - ref) @ nv) < .12]  # the body near the plane and inside the outline: the lens goes in front of all of it
    q, e1 = uvp(V), np.roll(ring, -1, 0) - ring
    ins = np.all(e1[None, :, 0] * (q[:, None, 1] - ring[None, :, 1]) - e1[None, :, 1] * (q[:, None, 0] - ring[None, :, 0]) >= -1e-4, 1)
    d = (V[ins] - ref) @ nv
    top, bot = (d.max() if len(d) else 0) + .006, ((tri[sub].reshape(-1, 3) - ref) @ nv).min() - .004
    if top - bot > .05: print("no lens", names[cls[sub[0]]], "at y %.2f z %.2f: %.3f m deep" % (ref[1], ref[2], top - bot)); return []
    at = lambda r, k: ref + r[0] * a1 + r[1] * a2 + k * nv
    out = [[at(ring[0], top), at(ring[i], top), at(ring[i + 1], top)] for i in range(1, len(ring) - 1)]
    for r0, r1 in zip(ring, np.roll(ring, -1, 0)): out += [[at(r0, top), at(r1, top), at(r1, bot)], [at(r0, top), at(r1, bot), at(r0, bot)]]
    return out
lenses = {H: [], T: []}
for L in (H, T):
    for grp in comps(cls == L):
        face = np.argmax(np.abs(nu[grp]) * [1, .7, 1], 1)  # x side, y top, z end
        for f in (1, 2):  # not on a lamp's sides, where it wraps a corner: a lens there stands out past the body
            pf = grp[face == f]
            cell = np.floor(tri[pf].mean(1)[:, [a for a in range(3) if a != f]] / .35).astype(int)
            for key in {tuple(k) for k in cell}:
                sub = pf[np.all(cell == key, 1)]
                if area[sub].sum() >= .003: lenses[L] += lens(sub, f)
# the greenhouse for the cabin shader (world.gdshader CT): tail z, z scale onto the 2.45 m reference cabin, belt y, y scale onto its 0.54 m of glass;
# its length from the side windows, so the sloped screens and thin dark trim along the hood do not stretch it
sv = tri[side & (ym >= belt - .03)].reshape(-1, 3)
z0, z1 = sv[:, 2].min(), sv[:, 2].max()
print("cabin vec4(%.2f,%.3f,%.2f,%.3f)" % (z0, 2.45 / (z1 - z0), belt, .54 / (tri[cls == GL][:, :, 1].max() - belt)))
with open(dst, "wb") as f:
    for n in ["B", "Gl", "K", "C", "Pl", "T", "H"]:
        t = tri[cls == names.index(n)] if n in names else np.zeros((0, 3, 3))
        if n in ("H", "T") and lenses[names.index(n)]: t = np.concatenate([t, np.array(lenses[names.index(n)])])
        f.write(struct.pack("<I", t.size // 3)); f.write(t.astype("<f4").tobytes())
        print(n, len(t), "triangles")
print("length", g[:, 2].max() - g[:, 2].min(), "width", g[:, 0].max() - g[:, 0].min(), "height", g[:, 1].max())
