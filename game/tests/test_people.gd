extends SceneTree

const Preview = preload("res://people/preview.tscn")
var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _initialize() -> void:
	await process_frame
	var demo := Preview.instantiate()
	root.add_child(demo)
	demo.set_process(false)
	check(demo.people.size() == 20, "Expected 20 people")
	var signatures := {}
	var first: PackedVector3Array
	var styles := {}
	var female_styles := {}
	var bases := {}
	for p in demo.people:
		var mi: MeshInstance3D = p.actor.find_children("*","MeshInstance3D",true,false)[0]
		var data := mi.mesh.surface_get_arrays(0)
		var count: int = data[Mesh.ARRAY_VERTEX].size()
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		check(mi.mesh.get_surface_count() == 1, "Expected one surface")
		check(data[Mesh.ARRAY_WEIGHTS].size() == 4*count, "Missing weights")
		check(data[Mesh.ARRAY_BONES].size() == 4*count, "Missing bones")
		check(data[Mesh.ARRAY_TEX_UV2].size() == count, "Missing garment coordinates")
		check(data[Mesh.ARRAY_INDEX].size() < 10500, "Over 3500 triangles")
		for i in count:
			check(data[Mesh.ARRAY_VERTEX][i].is_finite(), "Invalid vertex")
			var total := 0.0
			for j in 4: total += weights[4*i+j]
			check(absf(total - 1.) < .001, "Unnormalized skin weights")
		signatures[hash(data[Mesh.ARRAY_VERTEX])] = true
		var style: int = mi.material_override.get_shader_parameter("style")
		styles[style] = true
		bases[p.actor.scene_file_path] = true
		if p.female:
			female_styles[style] = true
			check(p.actor.scene_file_path == "res://assets/people/npc_female.glb", "Wrong base model")
		check(p.skeleton.get_bone_count() == 24, "Unexpected Meshy rig")
		check(p.player.has_animation("Walking") and p.player.has_animation("Running"), "Missing motion clips")
		if first.is_empty(): first = data[Mesh.ARRAY_VERTEX]
		for mode in 3:
			p.set_motion(mode)
			var before: Transform3D = p.skeleton.get_bone_global_pose(5)
			for i in 12:
				p.animate(.05)
				check(absf(p.actor.position.y) < .15, "Excessive ground correction")
			check(not before.is_equal_approx(p.skeleton.get_bone_global_pose(5)), "Static head")
	check(signatures.size() == 20 and styles.size() == 8, "Expected varied models and outfits")
	check(bases.size() == 2 and female_styles.size() == 8, "Missing base or outfit")
	demo.regenerate()
	var repeat: MeshInstance3D = demo.people[0].actor.find_children("*","MeshInstance3D",true,false)[0]
	check(first == repeat.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], "Unstable identity")
	for key in [KEY_RIGHT,KEY_2,KEY_A,KEY_G,KEY_4]:
		var event := InputEventKey.new()
		event.pressed = true
		event.keycode = key
		demo._unhandled_key_input(event)
	var start: float = demo.people[0].position.x
	demo._process(.1)
	check(demo.people[0].position.x < start, "Street mode should move people")
	demo.queue_free()
	await process_frame
	print("FAIL" if failed else "PASS")
	quit(1 if failed else 0)
