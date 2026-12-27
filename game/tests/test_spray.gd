extends SceneTree
# Exhaust and road spray share one MultiMesh. As cars join, stop and leave, only the live puffs are drawn.
# godot --headless --path game --script res://tests/test_spray.gd

func _initialize() -> void:
	var spray := Spray.new()
	root.add_child(spray)
	var node := Node3D.new()
	root.add_child(node)
	await process_frame
	var moving := {pos = Vector2(5, 0), speed = 16.0, yaw = 0.0, type = "car", node = node}
	var stopped := {pos = Vector2.ZERO, speed = 0.0, yaw = 0.0, type = "car", node = node}
	var bad := 0
	for road in [Vector2(1, 0), Vector2.ZERO, Vector2(0, 1)]:
		spray.update([moving, stopped], Vector3.ZERO, road.x, road.y, .5, {})
		var count := 2 * Spray.EXHAUST + (0 if road == Vector2.ZERO else Spray.WHEELS)
		if not spray.visible or spray.multimesh.visible_instance_count != count:
			print("FAIL wet/snow ", road, " expected ", count, " got ", spray.multimesh.visible_instance_count)
			bad += 1
	moving.parked = true
	spray.update([moving, stopped], Vector3.ZERO, 1.0, 0.0, .5, {})
	if spray.multimesh.visible_instance_count != Spray.EXHAUST: bad += 1
	spray.update([moving, stopped], Vector3(100, 0, 0), 1.0, 0.0, .5, {})
	if spray.visible: bad += 1
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
