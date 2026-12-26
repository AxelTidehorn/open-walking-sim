extends RefCounted
# Both the headless and visual A/B tools accept the same bounded local data.
# This is a trusted compact-world builder output, not arbitrary map validation.
static func load_world(source: String, bounds: String) -> Dictionary:
	if not FileAccess.file_exists(source): return {error = "Local world JSON not found: " + source}
	var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
	if not loaded is Dictionary or not valid(loaded):
		return {error = "Expected a complete centred compact-world sample at most 650 m wide."}
	var v := bounds.split(",")
	if v.size() != 4 or not Array(v).all(func(s: String) -> bool: return s.is_valid_float() and is_finite(s.to_float())):
		return {error = "Supply --district=x,z,width,height in local metres for a real sample."}
	var district := Rect2(v[0].to_float(),v[1].to_float(),v[2].to_float(),v[3].to_float())
	var half := float(loaded.height.step) * (int(loaded.height.n) - 1) / 2.0
	if not district.has_area() or not Rect2(-half,-half,2*half,2*half).encloses(district):
		return {error = "District must have positive area and lie inside the sample."}
	return {data = loaded, district = district, half = half}

static func valid(d: Dictionary) -> bool:
	for key in ["b","r","areas","rail","platform","water","river","stream","forest","signals","towers","poi","stops"]:
		if not d.get(key) is Array: return false
	var h: Variant = d.get("height")
	if not h is Dictionary: return false
	for key in ["x0","n","step","dm"]:
		if not h.has(key): return false
	if not h.dm is Array or not h.n is float and not h.n is int or not h.step is float and not h.step is int: return false
	if not h.x0 is float and not h.x0 is int: return false
	var side := (float(h.n)-1.0)*float(h.step)
	return h.n >= 2 and h.n == int(h.n) and float(h.step) > 0.0 and side <= 650.0 and is_equal_approx(float(h.x0), -side/2.0) and h.dm.size() == int(h.n)*int(h.n)
