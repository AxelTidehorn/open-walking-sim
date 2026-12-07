extends SceneTree
# the walker: no faster on the diagonal, stances change pace and eye height, it stops. Run: godot --headless --script tests/test_walker.gd

const WalkerS = preload("res://walker.gd")
func _run(input: Vector2, run := false, stance := 0, secs := 3.0) -> float:
	var w := WalkerS.new()
	w.stance = stance
	var p := Vector2.ZERO
	for i in int(secs * 60): p += w.step(1.0 / 60, input, run, 0.0, 0.0)
	return p.length() / secs

func _init() -> void:
	var fail := 0
	var fwd := _run(Vector2(0, 1))
	var diag := _run(Vector2(1, 1))
	var side := _run(Vector2(1, 0))
	var back := _run(Vector2(0, -1))
	print("forward %.2f diagonal %.2f sideways %.2f back %.2f" % [fwd, diag, side, back])
	if diag > fwd * 1.02: print("FAIL diagonal faster"); fail += 1
	if side > fwd or back > fwd: print("FAIL sideways/back not slower"); fail += 1
	if _run(Vector2(0, 1), true) < fwd * 2: print("FAIL run"); fail += 1
	if _run(Vector2(0, 1), true, 1) > fwd * .6: print("FAIL crouch pace"); fail += 1
	if _run(Vector2(0, 1), false, 2) > fwd * .3: print("FAIL lying pace"); fail += 1
	var w := WalkerS.new()
	w.stance = 2
	for i in 120: w.step(1.0 / 60, Vector2.ZERO, false, 0.0, 0.0)
	if absf(w.eye - WalkerS.EYE[2]) > .05: print("FAIL eye height ", w.eye); fail += 1
	var v := WalkerS.new()
	for i in 60: v.step(1.0 / 60, Vector2(0, 1), false, 0.0, 0.0)
	for i in 60: v.step(1.0 / 60, Vector2.ZERO, false, 0.0, 0.0)
	if v.vel.length() > .01: print("FAIL stop"); fail += 1
	print("PASS" if fail == 0 else "FAILED")
	quit(fail)
