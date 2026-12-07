# Meshy car GLB with a flat-colour texture -> game/assets/<name>.car, the part lists world/car_models.gd draws (B Gl K C Pl T H).
#   python3 tools/bake_car.py in.glb assets/estate90.car <length in metres>
# The texture must be flat colours (docs/MESHY_CARS.md): magenta body, black glass, dark grey rubber, light grey rims, white lamps, red tail lamps.
# Each triangle takes the class of the texture colour at its centre. Output (little endian): per part in B Gl K C Pl T H, u32 vertex count then f32 xyz.
# The car is turned to the game's frame (length along z, nose to +z, wheels on y = 0, centred) and scaled to the given length. Needs numpy and Pillow.
import io, json, struct, sys
import numpy as np
from PIL import Image

src, dst, length = sys.argv[1], sys.argv[2], float(sys.argv[3])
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
with open(dst, "wb") as f:
    for n in ["B", "Gl", "K", "C", "Pl", "T", "H"]:
        t = tri[cls == names.index(n)] if n in names else np.zeros((0, 3, 3))
        f.write(struct.pack("<I", t.size // 3)); f.write(t.astype("<f4").tobytes())
        print(n, len(t), "triangles")
print("length", g[:, 2].max() - g[:, 2].min(), "width", g[:, 0].max() - g[:, 0].min(), "height", g[:, 1].max())
