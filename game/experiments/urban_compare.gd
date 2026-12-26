extends SceneTree
# Headless A/B runner for the synthetic fixture or a local, already-built
# small JSON sample from the normal data builder. No writes or network.
const Fixture := preload("res://experiments/urban_fixture.gd")
const Sample := preload("res://experiments/urban_sample.gd")

func _init() -> void:
	var source := ""
	var bounds := ""
	var fixture := "street"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--world="): source = arg.trim_prefix("--world=")
		elif arg.begins_with("--district="): bounds = arg.trim_prefix("--district=")
		elif arg.begins_with("--fixture="): fixture = arg.trim_prefix("--fixture=")
		else:
			push_error("Unknown urban compare argument: " + arg); quit(2); return
	if fixture not in ["street", "joined", "links"] or (source != "" and fixture != "street"):
		push_error("Use --fixture=street|joined|links or --world, not both."); quit(2); return
	var data := Fixture.joined_data() if fixture == "joined" else Fixture.link_data() if fixture == "links" else Fixture.data()
	var district := Fixture.DISTRICT
	if source != "":
		var loaded := Sample.load_world(source,bounds)
		if loaded.has("error"): push_error(loaded.error); quit(2); return
		data = loaded.data
		district = loaded.district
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
			shallow_entries = r.get("shallow_entries", 0), joined_roof = r.get("joined_roof", ""),
			shared_edges = r.get("shared_edges", []), hidden_windows = r.get("hidden_windows", 0),
			exposed_shared_windows = r.get("exposed_shared_windows", 0), ground_link_m2 = r.get("ground_link_m2", 0.0)})
	var same_footprints: bool = wa.solids == wb.solids
	var report := {source = "synthetic fixture: " + fixture if source == "" else source,
		terrain_source = data.height.get("src", "unspecified"), urban_sample = data.get("urban_sample", {}),
		district = [district.position.x,district.position.y,district.size.x,district.size.y],
		baseline = _metrics(wa,a,a_ms), candidate = _metrics(wb,b,b_ms),
		same_footprints = same_footprints, candidates = rows,
		groups = b.urban_report.get("groups", []), skipped = b.urban_report.get("skipped", "")}
	print("URBAN_COMPARE ", JSON.stringify(report))
	quit(0 if same_footprints else 1)

func _metrics(w: Dictionary, g: WorldGenerator, ms: int) -> Dictionary:
	var tris := 0
	var instances := 0
	for m in w.meshes: tris += int(m.verts.size()/3)
	for m in w.inst: instances += m.xforms.size()
	return {cpu_build_ms = ms, static_mesh_triangles = tris, instances = instances,
		buildings = w.solids.size(), plots = g.plots.size(), walls = w.walls.size()}
