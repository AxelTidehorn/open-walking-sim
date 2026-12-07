# Three low-poly period cars from boxes and tapered prisms (no badges, no copied models), ported from experiment 04.
# Each model is a dict of triangle lists by part: B body, Gl glass, K black, C chrome, Pl plates, T tail lamps, H headlamps.
class_name CarModels
# The cars are Meshy models split into parts by tools/bake_car.py (docs/MESHY_CARS.md): assets/<type>.car.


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
