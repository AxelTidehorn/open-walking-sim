extends SceneTree
# Print --at camera positions for quick inspection of generated props. No hand-picked map coordinates.
# godot --headless --path game --script res://tests/wear_views.gd -- moheda

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var area := "moheda" if args.is_empty() else args[0]
	if area not in ["moheda", "vrigstad", "jokkmokk"]:
		push_error("Expected a town name")
		quit(1)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % area))
	var world := WorldGenerator.new()
	var built := world.build(data)
	var cabinet: PackedVector3Array = StreetProps.cabinet().Body
	var bench: PackedVector3Array = StreetProps.bench().Mt
	var shelter: PackedVector3Array = StreetProps.shelter().Mt
	var found := {}
	for group in built.inst:
		if group.cls not in [WorldGenerator.SOLID, WorldGenerator.WOOD]: continue
		var kind := ""
		if group.cls == WorldGenerator.WOOD: kind = "picket"
		elif group.verts == cabinet: kind = "cab"
		elif group.verts == bench: kind = "bench"
		elif group.verts == shelter: kind = "shelter"
		else: continue
		for i in group.xforms.size():
			var t: Transform3D = group.xforms[i]
			var p := t.origin
			var label := kind
			if kind == "picket":
				var slot := roundi(group.cols[i].a * 10)
				if slot < 1 or slot > 9: continue
				p = t * Vector3(.185 + .2 * (slot - 1), 0, 0)
			if kind == "cab":
				var mark := WorldGenerator._hash(p.x, p.z, 102)
				if mark < .07: label = "tag"
				elif mark < .23: label = "sticker"
				elif WorldGenerator._hash(p.x, p.z, 101) < .32: label = "rust"
				else: continue
			if kind == "bench" and WorldGenerator._hash(p.x, p.z, 103) >= .16: continue
			if found.get(label, 0) >= 3: continue
			found[label] = found.get(label, 0) + 1
			var q := p + t.basis.z * (2.6 if kind == "cab" else 4.0)
			var heading := rad_to_deg(atan2(-t.basis.z.x, t.basis.z.z))
			print("%s  godot --path game -- --area=%s --at=%.3f,%.3f,%.2f --stance=1 --hour=13 --cover=.35 --nohud --grain=0" % [label, area, q.x, q.z, heading])
	quit()
