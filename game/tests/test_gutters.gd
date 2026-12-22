extends SceneTree
# Gutters and downpipes (#120) in every town: they hang under an eave outside every building, and a pipe ends just over the ground.

func _initialize() -> void:
	var ok := true
	for a in ["moheda", "vrigstad", "jokkmokk", "bracke"]:
		var G := WorldGenerator.new()
		G.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a)))
		var grp: Dictionary = G.out.inst.filter(func(g: Dictionary) -> bool: return g.get("src", "") == "draw" and g.far == Gutters.FAR)[0]
		var bad := 0
		var pipes := 0
		for t: Transform3D in grp.xforms:
			var z := t.basis.z
			if not t.is_finite() or t.basis.determinant() <= 0.0: bad += 1  # a mirrored box is drawn inside out
			if absf(z.normalized().y) < .99: continue
			pipes += 1
			var foot := t.origin.y - absf(z.y) / 2 - G.height(t.origin.x, t.origin.z)
			if foot < .2 or foot > .35 or G.near_building(t.origin.x, t.origin.z, 0.0): bad += 1
		print("%s: %d eaves, %d downpipes, %d pieces" % [a, G.eaves.size(), pipes, grp.xforms.size()])
		if bad or pipes < G.eaves.size() / 2:
			print("FAIL %s: %d pieces inside out, inside a building or ending wrong" % [a, bad])
			ok = false
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
