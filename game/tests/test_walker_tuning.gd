extends SceneTree
# Tuning must not leak into another Walker instance or change current defaults.
const WalkerS = preload("res://walker.gd")

func _init() -> void:
	var base := WalkerS.new()
	var test := WalkerS.new()
	var fail := 0
	test.walk_speed = 1.8
	test.run_speed = 5.4
	test.acceleration = 6.0
	test.braking = 9.0
	test.sway_scale = 0.0
	var input := Vector2(0, 1)
	test.step(0.1, input, false, 0, 0)
	base.step(0.1, input, false, 0, 0)
	if not is_equal_approx(test.vel.length(), 0.6) or not is_equal_approx(base.vel.length(), 1.4):
		print("FAIL acceleration or default isolation"); fail += 1
	for i in 120:
		test.step(1.0 / 60, input, false, 0, 0)
		base.step(1.0 / 60, input, false, 0, 0)
	if not is_equal_approx(test.vel.length(), 1.8) or not is_equal_approx(base.vel.length(), 2.2):
		print("FAIL walk speed"); fail += 1
	if test.sway(0.0) != Vector3.ZERO:
		print("FAIL zero sway"); fail += 1
	test.step(0.1, Vector2.ZERO, false, 0, 0)
	if not is_equal_approx(test.vel.length(), 0.9):
		print("FAIL braking"); fail += 1
	for i in 120: test.step(1.0 / 60, input, true, 0, 0)
	if not is_equal_approx(test.vel.length(), 5.4):
		print("FAIL run speed"); fail += 1
	print("PASS" if fail == 0 else "FAILED")
	quit(fail)
