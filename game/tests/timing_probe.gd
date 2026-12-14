extends SceneTree
# Where the start-up time goes: the generator's phases for one place (Experiment).  godot --headless --script tests/timing_probe.gd -- vrigstad
func _init() -> void:
	var area := "vrigstad"
	for a in OS.get_cmdline_user_args(): area = a
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % area))
	var g := WorldGenerator.new()
	var t := Time.get_ticks_msec()
	var W := g.build(D)
	print("total ms: ", Time.get_ticks_msec() - t)
	print(g.timings)
	var tri := 0
	for m in W.meshes: tri += m.verts.size() / 3
	var inst := 0
	for i in W.inst: inst += i.xforms.size()
	print("mesh triangles ", tri, ", instances ", inst)
	quit()
