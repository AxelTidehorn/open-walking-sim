# The parked and driving cars: Meshy models split into parts by tools/bake_car.py (docs/MESHY_CARS.md), one assets/<type>.car each.
# Each model is a dict of triangle lists by part: B body, Gl glass, K black, C chrome, Pl plates, T tail lamps, H headlamps.
class_name CarModels

# Volvo 240-like sedan, Passat-like estate, Golf-like hatch, E46-like coupe, V70-like estate, Mondeo-like sedan, 2000s SUV (shapes only, no badges).
# The order is the cabin table in world.gdshader (CT), indexed by the glass's instance alpha (WorldGenerator._seat).
const TYPES := ["sedan240", "estate90", "hatch00", "coupe", "estate00", "sedan90", "suv00"]
const SHARE := [.2, .15, .2, .07, .16, .1, .12]  # how common each is in the street


static func pick(r: float) -> String:  # r in [0, 1)
	for i in TYPES.size():
		r -= SHARE[i]
		if r < 0: return TYPES[i]
	return TYPES[-1]


static func model(type: String) -> Dictionary:
	var o := {B = PackedVector3Array(), Gl = PackedVector3Array(), K = PackedVector3Array(), T = PackedVector3Array(), H = PackedVector3Array(), C = PackedVector3Array(), Pl = PackedVector3Array()}
	var f := FileAccess.open("res://assets/%s.car" % type, FileAccess.READ)
	for part in ["B", "Gl", "K", "C", "Pl", "T", "H"]:
		var n := f.get_32()
		var xyz := f.get_buffer(n * 12).to_float32_array()
		for i in n: o[part].append(Vector3(xyz[i * 3], xyz[i * 3 + 1], xyz[i * 3 + 2]))
	o.tl = 0.0  # z of the tail: tail lamp lights sit just behind it (generator.gd)
	for v in o.B: o.tl = minf(o.tl, v.z)
	return o
