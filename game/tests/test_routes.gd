extends SceneTree
# Every walk in tests/routes/ replayed twice through main.gd's own input path (#63), fixed 1/60 s steps: each must pass (or fail
# where its fixture says it should) and end in exactly the same place both times. Builds Moheda and Sälka once each, ~2-3 min.
# Run: godot --headless --path game --script res://tests/test_routes.gd

func _init() -> void:
	var fail := 0
	var by_area := {}
	for f in DirAccess.get_files_at("res://tests/routes"):
		if not f.ends_with(".json"): continue
		var fx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/routes/" + f))
		fx.file = "res://tests/routes/" + f
		if not by_area.has(fx.area): by_area[fx.area] = []
		by_area[fx.area].append(fx)
	for area in by_area:
		var sv := SubViewport.new()
		sv.size = Vector2i(1600, 900)
		root.add_child(sv)
		var m = load("res://main.gd").new()
		m.shot = {area = area, trace = "user://test_route.json"}  # as automation: the place is built at once
		sv.add_child(m)
		await process_frame
		for fx in by_area[area]:
			var ends := []
			for run in 2:
				m.start_route(fx)
				while m.route != null: await process_frame
				var r: Dictionary = m.route_out
				ends.append(r.end)
				if not r.ok: print("FAIL %s: %s" % [r.route, r.fail]); fail += 1
			print("%s: %s, ends %s" % [fx.name, "ok" if m.route_out.ok else "FAIL", ends[0]])
			if ends[0] != ends[1]: print("FAIL %s not repeatable: %s / %s" % [fx.name, ends[0], ends[1]]); fail += 1
		sv.queue_free()
		await process_frame
	print("PASS" if fail == 0 else "FAILED: %d" % fail)
	quit(1 if fail else 0)
