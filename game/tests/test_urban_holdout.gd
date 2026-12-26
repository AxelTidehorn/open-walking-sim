extends SceneTree
# Negative control on the already shipped Moheda observations. No world build
# or invented map data. Run from game/; optional --world=... is for local copies.
const Urban := preload("res://world/urban_frontage.gd")

func _init() -> void:
	var path := "res://data/moheda.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--world="): path = arg.trim_prefix("--world=")
		else: push_error("Unknown argument: " + arg); quit(2); return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("b") is Array or not data.get("r") is Array:
		push_error("Moheda building/road observations required"); quit(2); return
	var all_rows := {}
	var groups := 0
	# Overlapping 500 m windows around the built-up centre; not a whole-town proof.
	for x in [-500, -250, 0, 250]:
		for z in [-500, -250, 0, 250]:
			var district := Rect2(x, z, 500, 500)
			var report := Urban.inspect(data.b, data.r, district, func(e: Array) -> float:
				var r := e.duplicate()
				r[0] = WorldGenerator.CLASS_AS.get(r[0], r[0])
				return WorldGenerator.width(r))
			if report.skipped != "": push_error(report.skipped); quit(1); return
			groups += report.groups.size()
			all_rows.merge(report.rows)
	print("MOHEDA_CONTROL ", JSON.stringify({source_buildings = data.b.size(), source_roads = data.r.size(), windows = 16, unique_candidates = all_rows.size(), groups_with_repeats = groups, rows = all_rows.keys()}))
	quit(0 if all_rows.is_empty() else 1)
