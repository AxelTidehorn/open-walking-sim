extends SceneTree
# Headless A/B runner for the synthetic fixture or a local, already-built
# small JSON sample from the normal data builder. No writes or network.
const Fixture := preload("res://experiments/urban_fixture.gd")

func _init() -> void:
	var source := ""
	var bounds := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--world="): source = arg.trim_prefix("--world=")
		elif arg.begins_with("--district="): bounds = arg.trim_prefix("--district=")
		else:
			push_error("Unknown urban compare argument: " + arg); quit(2); return
	var data := Fixture.data()
	var district := Fixture.DISTRICT
	if source != "":
		if not FileAccess.file_exists(source):
			push_error("Local world JSON not found: " + source); quit(2); return
		var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
		if not loaded is Dictionary or not _valid_sample(loaded):
			push_error("Expected a complete centred compact-world sample at most 650 m wide."); quit(2); return
		var v := bounds.split(",")
		if v.size() != 4 or not Array(v).all(func(s: String) -> bool: return s.is_valid_float() and is_finite(s.to_float())):
			push_error("Supply --district=x,z,width,height in local metres for a real sample."); quit(2); return
		district = Rect2(v[0].to_float(),v[1].to_float(),v[2].to_float(),v[3].to_float())
		var half := float(loaded.height.step) * (int(loaded.height.n) - 1) / 2.0
		if not district.has_area() or not Rect2(-half,-half,2*half,2*half).encloses(district):
			push_error("District must have positive area and lie inside the sample."); quit(2); return
		data = loaded
	elif bounds != "":
		push_error("--district is only used with --world."); quit(2); return

	var a := WorldGenerator.new()
	var b := WorldGenerator.new()
	b.urban_district = district
	var t := Time.get_ticks_msec()
	var wa := a.build(data.duplicate(true))
	var a_ms := Time.get_ticks_msec() - t
	t = Time.get_ticks_msec()
	var wb := b.build(data.duplicate(true))
	var b_ms := Time.get_ticks_msec() - t
	if wa.is_empty() or wb.is_empty():
		push_error("World build failed."); quit(1); return
	var rows := []
	for i in b.urban_report.get("rows", {}):
		var r: Dictionary = b.urban_report.rows[i]
		rows.append({source_row = i, group = r.group, setback_m = r.setback, observed_levels = r.levels,
			suggested_levels = r.suggested_levels, level_basis = r.level_basis,
			applied = r.get("applied", false), plot_suppressed = r.get("plot_suppressed", false),
			inferred_levels_applied = r.get("inferred_levels_applied", false),
			facade_recipe = r.get("facade_recipe", ""), street_bands = r.get("street_bands", 0),
			shallow_entries = r.get("shallow_entries", 0)})
	var same_footprints: bool = wa.solids == wb.solids
	var report := {source = "synthetic fixture" if source == "" else source,
		district = [district.position.x,district.position.y,district.size.x,district.size.y],
		baseline = _metrics(wa,a,a_ms), candidate = _metrics(wb,b,b_ms),
		same_footprints = same_footprints, candidates = rows,
		groups = b.urban_report.get("groups", []), skipped = b.urban_report.get("skipped", "")}
	print("URBAN_COMPARE ", JSON.stringify(report))
	quit(0 if same_footprints else 1)

func _valid_sample(d: Dictionary) -> bool:
	# Validate basic shape/extent, not arbitrary malformed map geometries.
	for key in ["b","r","areas","rail","platform","water","river","stream","forest","signals","towers","poi","stops"]:
		if not d.get(key) is Array: return false
	var h: Variant = d.get("height")
	if not h is Dictionary: return false
	for key in ["x0","n","step","dm"]:
		if not h.has(key): return false
	if not h.dm is Array or not h.n is float and not h.n is int or not h.step is float and not h.step is int:
		return false
	if not h.x0 is float and not h.x0 is int: return false
	var side := (float(h.n)-1.0)*float(h.step)
	return h.n >= 2 and h.n == int(h.n) and float(h.step) > 0.0 and side <= 650.0 and is_equal_approx(float(h.x0), -side/2.0) and h.dm.size() == int(h.n)*int(h.n)

func _metrics(w: Dictionary, g: WorldGenerator, ms: int) -> Dictionary:
	var tris := 0
	var instances := 0
	for m in w.meshes: tris += int(m.verts.size()/3)
	for m in w.inst: instances += m.xforms.size()
	return {cpu_build_ms = ms, static_mesh_triangles = tris, instances = instances,
		buildings = w.solids.size(), plots = g.plots.size(), walls = w.walls.size()}
