# GLB with a base-colour texture -> game/assets/<name>.mesh: the game draws vertex colour only (world.gdshader), so the texture is baked into the vertices.
#   python3 tools/bake_model.py in.glb assets/jaguar.mesh
# Format (little endian): u32 vertex count, u32 index count, f32 xyz per vertex, u8 rgb per vertex, u32 indices. Needs numpy and Pillow (build step only).
import io, json, struct, sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1:3]
b = open(src, "rb").read()
jl = struct.unpack("<I", b[12:16])[0]
j = json.loads(b[20:20 + jl])
bin0 = 20 + jl + 8
def acc(i, dt, n):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
    return np.frombuffer(b, dt, a["count"] * n, bin0 + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n) if n > 1 else np.frombuffer(b, dt, a["count"], bin0 + v.get("byteOffset", 0))
p = j["meshes"][0]["primitives"][0]
pos = acc(p["attributes"]["POSITION"], "<f4", 3)
uv = acc(p["attributes"]["TEXCOORD_0"], "<f4", 2)
idx = acc(p["indices"], "<u4" if j["accessors"][p["indices"]]["componentType"] == 5125 else "<u2", 1).astype("<u4")
bv = j["bufferViews"][j["images"][j["textures"][j["materials"][p["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["bufferView"]]
img = np.asarray(Image.open(io.BytesIO(b[bin0 + bv["byteOffset"]:bin0 + bv["byteOffset"] + bv["byteLength"]])).convert("RGB"))
h, w, _ = img.shape
x = np.clip((uv[:, 0] % 1 * w).astype(int), 0, w - 1); y = np.clip((uv[:, 1] % 1 * h).astype(int), 0, h - 1)  # glTF UV origin is top-left
# average a 9x9 texel patch: the texture is 4096 px for 10k vertices, one sample would be noise
acc_c = np.zeros((len(pos), 3))
for dy in range(-4, 5):
    for dx in range(-4, 5): acc_c += img[np.clip(y + dy, 0, h - 1), np.clip(x + dx, 0, w - 1)]
col = acc_c / 81
# The texture carries photographic light: highlights on the bonnet, sky reflected in the glass. The world lights itself, so each vertex is snapped to one
# of the flat colours of the hand-made cars (world/generator.gd) and keeps only a little baked shading. Bright vertices (highlights) take the class
# of their neighbours in the mesh, so a reflection in the glass stays glass and a highlight on the bonnet stays paint.
lum = col @ [.3, .59, .11] / 255
def hexc(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)
PAL = np.array([hexc(h) for h in ("#24423a", "#1a2029", "#101114", "#a9aeb2", "#d8d6cc", "#b8742a")])  # paint, glass, rubber, rim, lamp, amber
cls = np.full(len(pos), -1)
green = (col[:, 1] - col[:, 0]) > 10
cls[(lum <= .35) & green] = 0
dk = (lum <= .2) & ~green & (lum <= .35)
cabin = (pos[:, 1] > .05) & (pos[:, 0] > -.35) & (pos[:, 0] < .6)  # the greenhouse; dark vertices elsewhere above the sills are shadowed paint
cls[dk] = np.select([cabin[dk], pos[dk, 1] > -.05], [1, 0], 2)
cls[(lum > .2) & ~green & (lum <= .35)] = 3
cls[(col[:, 0] > 100) & (col[:, 0] > col[:, 1] * 1.5)] = 5
bright = lum > .35
cls[bright & (pos[:, 1] < -.05)] = 3  # wheels
cls[bright & (pos[:, 1] >= -.05) & (np.abs(pos[:, 0]) > .8)] = 4  # lamps and grille at the ends
e = np.concatenate([idx.reshape(-1, 3)[:, [0, 1]], idx.reshape(-1, 3)[:, [1, 2]], idx.reshape(-1, 3)[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]])
for _ in range(12):  # unknown vertices vote with their known neighbours
    votes = np.zeros((len(pos), 6)); k = cls[e[:, 1]] >= 0
    np.add.at(votes, (e[k, 0], cls[e[k, 1]]), 1)
    u = (cls < 0) & (votes.sum(1) > 0); cls[u] = votes[u].argmax(1)
cls[cls < 0] = 0
shade = (.85 + .3 * np.clip((np.minimum(lum, .3) - .1) / .2, 0, 1))[:, None]
col = np.clip(PAL[cls] * np.where((cls == 0)[:, None], shade, 1), 0, 255).astype("u1")
with open(dst, "wb") as f:
    f.write(struct.pack("<II", len(pos), len(idx))); f.write(pos.astype("<f4").tobytes()); f.write(col.tobytes()); f.write(idx.tobytes())
print(len(pos), "vertices", len(idx) // 3, "triangles", "texture", w, h, "->", dst)
