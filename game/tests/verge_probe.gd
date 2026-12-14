extends SceneTree
# How far the ground 3 m beside each road's edge stands above/below the road (m): road on an embankment or in a cutting reads as an uneven road.
# godot --headless --path game --script res://tests/verge_probe.gd -- vrigstad

func _initialize() -> void:
	var area: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "moheda"
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % area))
	var gen := WorldGenerator.new()
	gen.build(D)
	var all := []
	var rows := []
	for e in D.r:
		if e[0] not in ["residential", "secondary", "tertiary", "unclassified", "service", "living_street"] or (e.size() > 3 and e[3] in ["bridge", "tunnel"]): continue
		var src := WorldGenerator.pts(e[1])
		var hw: float = float(WorldGenerator.RW.get(e[0], 3.0)) / 2 + (2.0 if WorldGenerator.SIDEWALK.has(e[0]) else .4) + 3.0
		var worst := 0.0
		var wat := Vector2.ZERO
		for i in src.size() - 1:
			var d := (src[i + 1] - src[i]).normalized()
			var nv := Vector2(-d.y, d.x)
			for s in range(0, int(src[i].distance_to(src[i + 1])), 6):
				var c := src[i] + d * s
				var h := gen.height(c.x, c.y)
				for sd in [-1, 1]:
					var q: Vector2 = c + nv * hw * sd
					var dh := gen.height(q.x, q.y) - h
					all.append(absf(dh))
					if absf(dh) > worst: worst = absf(dh); wat = c
		rows.append([worst, e[0], wat])
	all.sort()
	print("verge height difference: median %.2f  p90 %.2f  p99 %.2f m  (%d samples)" % [all[all.size() / 2], all[all.size() * 9 / 10], all[all.size() * 99 / 100], all.size()])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows.slice(0, 8): print("%.2f m  %s at %s" % [r[0], r[1], str(r[2].snapped(Vector2(1, 1)))])
	quit()
