extends SceneTree
# Road roughness: along each road's centre line every 2 m, the ground's height against its own 12 m moving average (cm) and the largest change of slope (%) between 2 m steps.
# godot --headless --path game --script res://tests/road_probe.gd -- vrigstad

func _initialize() -> void:
	var area: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "moheda"
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % area))
	var gen := WorldGenerator.new()
	gen.build(D)
	var rows := []
	var tot := 0.0
	var n := 0
	for e in D.r:
		if e[0] not in Terrain.ROAD_CLASSES or (e.size() > 3 and e[3] in ["bridge", "tunnel"]): continue
		var src := WorldGenerator.pts(e[1])
		var h := PackedFloat32Array()
		var at := PackedVector2Array()
		for i in src.size() - 1:
			var L := src[i].distance_to(src[i + 1])
			for s in maxi(1, ceili(L / 2)):
				var q := src[i].lerp(src[i + 1], s / maxf(ceil(L / 2), 1.0))
				at.append(q)
				h.append(gen.height(q.x, q.y))
		if h.size() < 12: continue
		var dev := 0.0
		var worst := 0.0
		var wi := 0
		for i in range(3, h.size() - 3):
			var m := 0.0
			var c := 0
			for j in range(maxi(0, i - 6), mini(h.size(), i + 7)):
				m += h[j]
				c += 1
			dev += absf(h[i] - m / c)
			var kink := absf(h[i - 1] - 2 * h[i] + h[i + 1]) / 2.0 * 100  # % slope change over 2 m
			if kink > worst: worst = kink; wi = i
		dev /= h.size() - 6
		tot += dev; n += 1
		rows.append([dev * 100, worst, e[0], at[wi], h.size() * 2])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("mean deviation %.1f cm over %d roads" % [tot / n * 100, n])
	for r in rows.slice(0, 12): print("%.1f cm  worst kink %.1f %%  %s  at %s  len %d m" % [r[0], r[1], r[2], str(r[3].snapped(Vector2(1, 1))), r[4]])
	quit()
