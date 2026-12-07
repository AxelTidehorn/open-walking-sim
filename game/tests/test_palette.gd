extends SceneTree
# Every look x season, in Moheda and on the fjäll, must fit the shader's NP palette slots (pressing Y on Sälka hit the assert). godot --headless --script tests/test_palette.gd

func _init() -> void:
	var at = load("res://atmosphere.gd").new({}, null, null)
	var bad := 0
	for fj in [false, true]:
		for T in at.TOD:
			for S in at.SEASONS:
				var ramps: Array = T.pal + S.get("ramps", []) + [at.GRANITE if fj else at.METAL, at.PEAT] + ([at.ALPINE] if fj else [])
				var out: PackedVector3Array = at.palette(ramps)
				if out.size() != at.NP: bad += 1; print("FAIL ", fj, " ", T.name, " ", S.name, " ", out.size())
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
