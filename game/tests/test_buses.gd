# Run after import with godot --headless --path game --script tests/test_buses.gd
extends SceneTree

func _init() -> void:
	var failures := 0
	for name in ["jonkoping", "kronoberg", "skane", "jonkoping_coach", "kronoberg_coach", "coach"]:
		var scene := load("res://assets/buses/%s.glb" % name) as PackedScene
		if scene == null:
			failures += 1
			continue
		var bus := scene.instantiate() as Node3D
		if not _check(bus, 3 if name == "kronoberg" or name.ends_with("coach") else 2, name.ends_with("coach")):
			push_error("Invalid regional bus: " + name)
			failures += 1
		bus.free()
	quit(failures)


func _check(bus: Node3D, axle_count: int, boards: bool) -> bool:
	var body := bus.get_node_or_null("Body") as MeshInstance3D
	if not body or bus.get_child_count() != 1 + 2 * axle_count + (4 if boards else 0): return false
	if boards:  # where traffic.gd writes the line: facing out of the body, upright
		var out := {"Board_F": Vector3.BACK, "Board_B": Vector3.FORWARD, "Board_L": Vector3.RIGHT, "Board_R": Vector3.LEFT}
		for b in out:
			var n := bus.get_node_or_null(b) as Node3D
			if not n or n.basis.z.dot(out[b]) < .95 or n.basis.y.y < .95 or n.position.y < 1.9: return false
	var bounds := body.get_aabb()
	# Coach mirrors extend beyond the bumper. Measure the body without them.
	var front := -INF
	var rear := INF
	for v: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(v.x) > 1.28: continue
		front = maxf(front, v.z)
		rear = minf(rear, v.z)
	if front - rear < 12 or front - rear > 15: return false
	for axle in range(1, axle_count + 1):
		var left := bus.get_node_or_null("Wheel_%d_L" % axle) as MeshInstance3D
		var right := bus.get_node_or_null("Wheel_%d_R" % axle) as MeshInstance3D
		if not left or not right or left.mesh != right.mesh: return false
		if not left.position.is_equal_approx(right.position * Vector3(-1, 1, 1)): return false
		if absf(left.position.y + left.get_aabb().position.y) > .001: return false
		if (left.position.z > 0) != (axle == 1): return false
	for part: MeshInstance3D in bus.find_children("*", "MeshInstance3D", false, false):
		var mesh := part.mesh
		if not (mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR): return false
		var mat := mesh.surface_get_material(0) as StandardMaterial3D
		if not mat or not mat.vertex_color_use_as_albedo: return false
	print(bus.name, " ", bounds, " ", axle_count, " axles")
	return true
