# Parking, steering and braking in Moheda. Run with godot --headless --path game --script res://tests/test_moped.gd
extends SceneTree

const Traffic := preload("res://traffic.gd")
const Car := preload("res://car.gd")
const Moped := preload("res://moped.gd")
const DT := 1.0 / 60.0
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL ", what)


func _init() -> void:
	await process_frame  # car audio needs a running scene tree
	var vp := SubViewport.new()
	root.add_child(vp)
	var w := WorldView.new(vp, ShaderMaterial.new())
	w.build("moheda")
	var t = Traffic.new(w)
	one(w, t)
	w.close()
	vp.free()
	await process_frame
	print("bad ", bad)
	quit(1 if bad else 0)


func one(w: WorldView, t) -> void:
	t.near = INF
	var car = Car.new(w, t)
	var bike = Moped.new(w, t)
	print("1189 ", bike.home, " car ", car.home, " spawn ", w.spawn)
	check(not bike.home.is_empty(), "free kerb")
	if bike.home.is_empty(): return
	var start: Vector2 = bike.c.pos
	check(w.blocked(start.x, start.y), "parked obstacle")
	check(bike.near(bike.door()), "reach saddle")
	bike.get_in()
	check(not w.blocked(start.x, start.y), "leave kerb")
	var forward := Vector2(sin(bike.c.yaw), cos(bike.c.yaw))
	var post: Vector2 = start + forward * 1.24 + Vector2(forward.y, -forward.x) * .43
	var obstacle := {x = post.x, z = post.y, hw = .09, hl = .09, r = bike.c.yaw}
	w.block(obstacle)
	bike.gas = 1
	for i in 60: bike.tick(DT, false)
	check(bike.c.pos.distance_to(start) < .24, "deck edge stopped by post")
	w.unblock(obstacle)
	for i in 60: bike.tick(DT, false)
	check(bike.c.pos.distance_to(start) > .3, "ride")
	bike.turn = 1
	var before: float = bike.c.yaw
	for i in 20: bike.tick(DT, false)
	check(bike.c.yaw > before, "steer")
	bike.turn = 0
	bike.gas = -1
	for i in 60:
		bike.tick(DT, false)
		if bike.c.speed <= 0: break
	check(absf(bike.c.speed) < .1, "brake")
	bike.get_out()
	var saved := bike.where()
	bike.put(null)
	check(bike.c.pos == start, "new walk")
	bike.put(saved)
	check(bike.where() == saved and not bike.driving(), "resume parked")
	check(car.where() == car.home, "car remains")
