# Experiment (#58): the X2000 exterior model standing still on Moheda's railway, on the stretch nearest the spawn, to see it in the place.
# Each vehicle goes on the track at its own distance along it (its pivot is at rail-head height midway between its bogies), turned to the
# track there. shortcut: no collision (you can walk through it) and no movement; the passing train in #58 replaces this.
extends RefCounted

const RAIL_HEAD := .57  # above the formation: generator.gd's rail bar is centred .5 up and .14 high


static func place(world: WorldView) -> Node3D:
	var rails: Array = world.gen.terrain.rails
	if rails.is_empty(): return null
	var sp := Vector2(world.spawn.x, world.spawn.y)  # spawn: x, z, yaw
	var best := [INF, 0, 0.0]  # distance to the spawn, rail, arc length there
	for ri in rails.size():
		var p: PackedVector2Array = rails[ri].p
		var s := 0.0
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			var q := Geometry2D.get_closest_point_to_segment(sp, p[i], p[i + 1])
			if q.distance_to(sp) < best[0]: best = [q.distance_to(sp), ri, s + p[i].distance_to(q)]
			s += l
	var rail: Dictionary = rails[best[1]]
	var train: Node3D = load("res://assets/trains/x2000.glb").instantiate()
	var length := 0.0
	for i in rail.p.size() - 1: length += rail.p[i].distance_to(rail.p[i + 1])
	var s0 := clampf(best[2] + 84.0, 168.0, length)  # the consist (167.5 m, power car leading) centred on that point, all of it on the rail
	for v: Node3D in train.get_children():
		var at := _along(rail, s0 + v.position.z)  # the coaches stand at -z behind the power car
		v.transform = Transform3D(Basis(Vector3.UP, atan2(at[1].x, at[1].y)) * v.basis, at[0])
	# the world's own shader, light and palette; the model's vertex colours are its paint, linear in glTF, sRGB in the world shader
	var mat := world.material(WorldGenerator.SOLID, false, false)
	var done := {}  # the five coaches share one mesh
	for mi: MeshInstance3D in train.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		if done.has(mi.mesh): mi.mesh = done[mi.mesh]; continue
		var am := ArrayMesh.new()
		for si in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(si)
			var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
			for i in c.size(): c[i] = c[i].linear_to_srgb()
			a[Mesh.ARRAY_COLOR] = c
			am.add_surface_from_arrays(mi.mesh.surface_get_primitive_type(si), a)
		done[mi.mesh] = am
		mi.mesh = am
	world.root.add_child(train)
	return train


static func _along(rail: Dictionary, s: float) -> Array:  # [position at rail-head height, direction] at arc length s
	var p: PackedVector2Array = rail.p
	var f: PackedFloat32Array = rail.f
	for i in p.size() - 1:
		var l := p[i].distance_to(p[i + 1])
		if s <= l or i == p.size() - 2:
			var t := clampf(s / l, 0, 1)
			var q := p[i].lerp(p[i + 1], t)
			return [Vector3(q.x, lerpf(f[i], f[i + 1], t) + RAIL_HEAD, q.y), (p[i + 1] - p[i]) / l]
		s -= l
	return []
