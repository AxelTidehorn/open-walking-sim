extends SceneTree
# The edits that ship with the game (data/edits, D-013): every place that has some is laid out, checked (world/place_check.gd) and built; an error fails.
# For one's own while building a place, or somebody else's file:  godot --headless --path game --script res://tests/test_shipped_edits.gd -- vrigstad [file.json]

func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var bad := 0
	var places: Array = Areas.ORDER.duplicate()
	for road: Array in Areas.ROADS: for p: Array in road: if not p[0] in places: places.append(p[0])
	for file in DirAccess.get_files_at(Edits.shipped) if DirAccess.dir_exists_absolute(Edits.shipped) else []:
		if file.get_extension() == "json" and not file.get_basename() in places: print("%s: no such place" % file); bad += 1
	for place: String in args.slice(0, 1) if args.size() else places:
		var file := args[1] if args.size() > 1 else "%s/%s.json" % [Edits.shipped, place]
		var all := Edits._file(file) if args.size() != 1 else Edits.read(place)
		if args.is_empty() and not all.there: continue
		if all.error or (args.size() > 1 and not all.there): print("%s: %s cannot be read" % [place, file]); bad += 1; continue
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % place))
		var notes := PlaceCheck.map(D, all)
		Edits.lay(D, all, true)
		var g := WorldGenerator.new()
		notes.append_array(PlaceCheck.whole(g, g.build(D)))
		if place == "moheda":  # the workshop's yard lies level to its edge, though the river's bank starts there (terrain.gd off_paved)
			var hs := range(11).map(func(k: int) -> float: var q := Vector2(-27.9, 336.6).lerp(Vector2(-39.7, 321.7), k / 10.0); return g.height(q.x, q.y))
			if hs.max() - hs.min() > .5 or not g._wet(-24.3, 327.4): bad += 1; print("FAIL the yard by the river falls %.1f m, or the river has moved" % (hs.max() - hs.min()))
		for n in notes: print("%s: %s: %s %s" % [place, n[0], n[1], n[2]])
		bad += notes.filter(func(n: Array) -> bool: return n[0] == PlaceCheck.STOP).size()
		print("%s: checked, %d notes" % [place, notes.size()])
	print("FAILED" if bad else "PASS")
	quit(1 if bad else 0)
