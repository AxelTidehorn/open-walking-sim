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
col = (acc_c / 81).astype("u1")
with open(dst, "wb") as f:
    f.write(struct.pack("<II", len(pos), len(idx))); f.write(pos.astype("<f4").tobytes()); f.write(col.tobytes()); f.write(idx.tobytes())
print(len(pos), "vertices", len(idx) // 3, "triangles", "texture", w, h, "->", dst)
