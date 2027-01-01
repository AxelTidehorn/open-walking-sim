# The parked and driving cars: separate body, trim and wheel meshes (docs/MESHY_CARS.md), one assets/<type>.car each.
# Each model is a dict of triangle lists by part: B body, Gl glass, K black, C chrome, Pl plates, T tail lamps, H headlamps. W and R are one tyre and rim centred on the axle.
# normals: one per corner of B and Gl, evened out by tools/car_smooth.py; without them every dent in a door shows as triangles.
class_name CarModels

# The order is the cabin table in world.gdshader (CT), indexed by the glass's instance alpha (WorldGenerator._seat).
const TYPES := ["sedan240", "estate90", "hatch00", "coupe", "estate00", "sedan90", "suv00",
	"bruks80", "svep90", "tur00", "hojd10", "vind90", "lill00"]
# Keep the original seven in their previous proportions within 70% of the fleet.
const SHARE := [.14, .105, .14, .049, .112, .07, .084,
	.04, .05, .07, .07, .02, .05]


static func glass_alpha(type: String, moving := false) -> float:
	# A moving car sits a quarter step below its cabin index, so the glass stays frost-free.
	return (TYPES.find(type) - (.25 if moving else 0.0)) / (TYPES.size() - 1)


static func pick(r: float) -> String:  # r in [0, 1)
	for i in TYPES.size():
		r -= SHARE[i]
		if r < 0: return TYPES[i]
	return TYPES[-1]


static func model(type: String, moving := false) -> Dictionary:
	var o := {}
	var f := FileAccess.open("res://assets/%s.car" % type, FileAccess.READ)
	for part in ["B", "Gl", "K", "C", "Pl", "T", "H", "W", "R"]:
		o[part] = PackedVector3Array()
		if f.get_position() == f.get_length(): continue  # older bake with fixed wheels
		var n := f.get_32()
		var xyz := f.get_buffer(n * 12).to_float32_array()
		for i in n: o[part].append(Vector3(xyz[i * 3], xyz[i * 3 + 1], xyz[i * 3 + 2]))
	o.hubs = PackedVector3Array()
	if not o.W.is_empty():
		var rear := f.get_float()
		var front := f.get_float()
		var track_half := f.get_float()
		var radius := f.get_float()
		for z in [rear, front]:
			for x in [-track_half, track_half]:
				var hub := Vector3(x, radius, z)
				o.hubs.append(hub)
				if not moving:  # keep the parked fleet batched by material
					var at := Transform3D(Basis.IDENTITY, hub)
					o.K.append_array(at * o.W)
					o.C.append_array(at * o.R)
	o.normals = {}
	for part in ["B", "Gl"]:
		var xyz := f.get_buffer(o[part].size() * 12).to_float32_array()
		var n := PackedVector3Array()
		for i in xyz.size() / 3: n.append(Vector3(xyz[i * 3], xyz[i * 3 + 1], xyz[i * 3 + 2]))
		o.normals[part] = n
	o.tl = 0.0  # z of the tail: tail lamp lights sit just behind it (generator.gd)
	for v in o.B: o.tl = minf(o.tl, v.z)
	return o
