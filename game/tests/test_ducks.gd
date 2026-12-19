extends SceneTree
# Ducks (ducks.gd), without a world: they swim within their loop round the spot, a group takes off when you come within FLUSH (the
# other group stays), climbs away from you, is gone after ~15 s and back once you are far enough for long enough; frozen: no flight.
# godot --headless --path game -s tests/test_ducks.gd
const Ducks := preload("res://ducks.gd")

func _init() -> void:
	var ok := true
	var D = Ducks.new(null, [[0.0, 0.0, 1.0, 2.0, true, 0], [3.0, 1.0, 1.0, 1.5, false, 0], [200.0, 0.0, 1.0, 3.0, false, 1]])
	var far := Vector3(0, 0, 500)
	var worst := 0.0
	for i in 600:  # ten minutes of swimming, out of reach
		D.tick(1.0, far, false)
		for d in D.ducks: worst = maxf(worst, Vector2(d.pos.x, d.pos.z).distance_to(d.spot) / d.r)
	print("swimming: the farthest from its spot, in loop radii: %.2f" % worst)
	ok = ok and worst <= 1.001 and worst > .5
	var me := Vector3(D.ducks[0].pos.x + 8, 0, D.ducks[0].pos.z)
	D.tick(.1, me, false)
	print("states after you come close: ", D.ducks.map(func(d): return d.state))
	ok = ok and D.ducks[0].state == 1 and D.ducks[1].state == 1 and D.ducks[2].state == 0
	var y0: float = D.ducks[0].pos.y
	var d0: float = Vector2(D.ducks[0].pos.x, D.ducks[0].pos.z).distance_to(Vector2(me.x, me.z))
	for i in 50: D.tick(.1, me, false)
	var up: float = D.ducks[0].pos.y - y0
	var away: float = Vector2(D.ducks[0].pos.x, D.ducks[0].pos.z).distance_to(Vector2(me.x, me.z)) - d0
	print("after 5 s: %.1f m up, %.1f m farther away" % [up, away])
	ok = ok and up > 3.0 and away > 20.0
	for i in 110: D.tick(.1, me, false)
	ok = ok and D.ducks[0].state == 2
	D.tick(100.0, me, false)  # long enough, but you are still near: they stay away
	ok = ok and D.ducks[0].state == 2
	D.tick(1.0, far, false)
	print("back on the water once you are far: ", D.ducks[0].state == 0)
	ok = ok and D.ducks[0].state == 0 and D.ducks[1].state == 0
	D.tick(.1, Vector3(D.ducks[2].pos.x + 1, 0, D.ducks[2].pos.z), true)
	ok = ok and D.ducks[2].state == 0  # frozen: no ducks to flush
	D.free()
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
