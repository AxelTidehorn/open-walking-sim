# Moheda's rendered strips form chains. Never interpolate across missing pavement.
extends RefCounted

const Person = preload("res://people/person.gd")
const SPACING := 36.0
const RANGE := 105.0
var world: WorldView
var walkers := []


func _init(view: WorldView) -> void:
	world = view
	var links := {}
	for e in view.gen.pedestrian_edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		# Match only coincident strip ends (allow centimetre rounding at mitres).
		var ka := Vector2i((a * 100).round())
		var kb := Vector2i((b * 100).round())
		if ka == kb: continue
		var samples := ceili(a.distance_to(b) / .4)
		var clear := true
		for i in samples + 1:
			var p := a.lerp(b, float(i) / samples)
			if view.blocked(p.x, p.y):
				clear = false
				break
		if not clear: continue
		if not links.has(ka): links[ka] = {}
		if not links.has(kb): links[kb] = {}
		links[ka][kb] = e
		links[kb][ka] = [b, a, e[3], e[2], e[4]]
	for start in links:
		if links[start].size() != 1: continue
		var path := []
		var distances := PackedFloat32Array([0.0])
		var key: Vector2i = start
		while links[key].size() == 1:
			var next: Vector2i = links[key].keys()[0]
			var edge: Array = links[key][next]
			links[key].erase(next)
			links[next].erase(key)
			path.append(edge)
			distances.append(distances[-1] + edge[0].distance_to(edge[1]))
			key = next
		if distances[-1] < 16: continue
		var count := maxi(1, roundi(distances[-1] / SPACING))
		for i in count:
			walkers.append({path = path, distances = distances, d = (i + .5) * distances[-1] / count,
				dir = 1 if walkers.size() % 2 else -1, person = null, id = 137 + walkers.size()})


func tick(dt: float, camera: Vector3) -> void:
	var eye := Vector2(camera.x, camera.z)
	for w in walkers:
		var actor: Node3D = w.person
		var ds: PackedFloat32Array = w.distances
		if actor:
			w.d += dt * w.dir * 1.3 * actor.cadence * actor.scale.x
			if w.d >= ds[-1] or w.d <= 0.0:
				w.d = clampf(w.d, 0, ds[-1])
				w.dir *= -1
		var i := maxi(0, ds.bsearch(w.d) - 1)
		var edge: Array = w.path[i]
		var t := inverse_lerp(ds[i], ds[i+1], w.d)
		var p: Vector2 = edge[0].lerp(edge[1], t)
		if p.distance_to(eye) > RANGE + (15.0 if actor else 0.0):
			if actor:
				actor.queue_free()
				w.person = null
			continue
		var heading: Vector2 = (edge[1] - edge[0]) * w.dir
		var yaw := atan2(heading.x, heading.y)
		if not actor:
			actor = Person.new()
			world.root.add_child(actor)
			actor.build(w.id)
			actor.set_motion(Person.Motion.WALK)
			actor.rotation.y = yaw
			var mesh: MeshInstance3D = actor.actor.find_children("*", "MeshInstance3D", true, false)[0]
			mesh.material_override.set_shader_parameter("outdoors", true)
			w.person = actor
		actor.position = Vector3(p.x, world.walk_height(p.x, p.y) + lerpf(edge[2], edge[3], t), p.y)
		actor.rotation.y = lerp_angle(actor.rotation.y, yaw, 1.0 - exp(-dt * 14.0))
		actor.animate(dt)
