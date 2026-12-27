extends SceneTree
# What is drawn stays near zero however far one drives (main.gd _near_zero), and the inside of the car keeps still before the eye (car.gd seat).
# godot --headless --script tests/test_near_zero.gd

const Car := preload("res://car.gd")


func _initialize() -> void:
	await process_frame
	var main: Node = load("res://main.gd").new()  # not in the tree: only what _near_zero touches
	var node := Node3D.new()
	var inside := Node3D.new()
	main.cam = Camera3D.new()
	root.add_child(main.ground)
	main.ground.add_child(main.cam)
	main.ground.add_child(node)
	node.add_child(inside)
	var bad := 0
	for far: float in [0.0, 2900.0, 39000.0]:
		var last := Vector3.INF
		var worst := 0.0
		for i in 100:
			node.transform = Transform3D(Basis(Vector3.UP, .3 + i * .0007), Vector3(far * .15 + i * .4137, 40.0 + i * .0031, -far - i * .031))
			Car.seat(main.cam, node, inside, Transform3D(Basis.from_euler(Vector3(-.03, PI, 0)), Car.Cabin.EYE))
			main._near_zero()
			var at: Vector3 = main.cam.global_transform.affine_inverse() * inside.global_transform * Vector3(.36, .95, .62)  # the dials
			if last.is_finite(): worst = maxf(worst, at.distance_to(last))
			last = at
		var drawn: Vector3 = main.cam.global_position
		print("%5.0f m: drawn %4.0f m from zero, the dials move %.3f mm" % [far, Vector2(drawn.x, drawn.z).length(), worst * 1000.0])
		if Vector2(drawn.x, drawn.z).length() > 2200.0 or worst > .0006 or (drawn - main.ground.position).distance_to(main.cam.position) > .01: bad += 1
	print("FAILED" if bad else "PASS")
	main.ground.free()
	main.free()
	quit(1 if bad else 0)
