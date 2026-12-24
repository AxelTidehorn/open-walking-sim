extends SceneTree
# The moose comes only to somebody standing still on a misty morning, once a day, out of the trees and into view; and goes when you come near.
# godot --headless --path game --script res://tests/test_moose.gd

func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var world := WorldView.new(holder, ShaderMaterial.new())
	world.stream = false
	world.build("moheda")
	var M = load("res://moose.gd")
	var day := range(150, 200).filter(func(d: int) -> bool: return WorldGenerator._hash(d, 1.5, 760) < .33)[0] as int
	var bad := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var met := 0
	var tried := 0
	var worst := 0
	for i in 40000:
		if tried >= 60: break
		var p := Vector2(rng.randf_range(-900, 900), rng.randf_range(-900, 900))
		var a := rng.randf() * TAU
		var m = M.new(world)
		m.rng.seed = i
		if m._wood(p) or not m._open(p) or not m._wood(p + Vector2(-sin(a), -cos(a)) * 80.0):  # facing a wood 80 m off
			m.node.free()
			continue
		tried += 1
		var eye := Vector3(p.x, world.height(p.x, p.y) + 1.6, p.y)
		for j in 100: m.tick(.5, eye, a, day, 1.0, 1.4)
		for j in 100: m.tick(.5, eye, a, day, 0.0, 0.0)
		m.still = 0.0
		for j in 78: m.tick(.5, eye, a, day, 1.0, 0.0)
		if m.node.visible: bad += 1; print("FAIL it came to a walker, without mist or too soon")
		for j in 60:
			var us := Time.get_ticks_usec()
			m.tick(.05, eye, a, day, 1.0, 0.0)
			worst = maxi(worst, Time.get_ticks_usec() - us)
		if m.node.visible:
			met += 1
			if met <= 6: print("AT %.1f,%.1f,%.0f day %d stands %s from %s" % [p.x, p.y, fposmod(-rad_to_deg(a), 360.0), day, m.out, m.inside])
			for j in 1000:
				if m.state == M.THERE: break
				m.tick(.05, eye, a, day, 1.0, 0.0)
			if m.state != M.THERE or m.at.distance_to(p) < 36.0: bad += 1; print("FAIL it never got there: state %d, %.0f m off" % [m.state, m.at.distance_to(p)])
			var near: Vector2 = m.at + (p - m.at).normalized() * 24.0
			for j in 1000: m.tick(.05, Vector3(near.x, eye.y, near.y), a, day, 1.0, 1.4)
			if m.node.visible: bad += 1; print("FAIL it stayed though you came near")
			for j in 200: m.tick(.5, eye, a, day, 1.0, 0.0)
			if m.node.visible: bad += 1; print("FAIL twice in a day")
		m.node.free()
	print("facing a wood across open ground in %d places, met in %d; slowest frame %.1f ms" % [tried, met, worst / 1000.0])
	if met < 6: bad += 1; print("FAIL it hardly ever finds a way out")
	print("PASS" if bad == 0 else "FAILED")
	world.close()
	quit(bad)
