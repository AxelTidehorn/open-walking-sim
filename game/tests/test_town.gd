# godot --headless --path game --script tests/test_town.gd
extends SceneTree

const Life := preload("res://world/town/life.gd")
const Models := Life.Models
var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _initialize() -> void:
	for kind in Models.SIZE:
		if Models.Hoofed.GRAZE.has(kind): continue
		var parts := Models.build(kind)
		for key in parts:
			var p: Dictionary = parts[key]
			var label: String = kind + "/" + key
			check(p.v.size()>0 and p.v.size()%3==0 and p.v.size()==p.c.size(),label+" triangles")
			for v in p.v:
				if not v.is_finite(): check(false,label+" nonfinite vertex")
	await process_frame
	var view := WorldView.new(root,ShaderMaterial.new())
	view.build("moheda")
	var start := Time.get_ticks_msec()
	var life := Life.new(view)
	print("town: %d models, %d actors, placement and meshes in %d ms" % [Models.SIZE.size(),life.actors.size(),Time.get_ticks_msec()-start])
	var first := {}
	for a in life.actors:
		if not first.has(a.kind): first[a.kind] = a
	for k in Models.SIZE: check(life.counts.has(k),"missing "+k)
	for k in ["husvagn","trafo","sopbil","timmerbil","vedbod","slap","atervinning"]:
		var vehicle := view.root.get_node_or_null(NodePath(k)) as Node3D
		check(vehicle!=null and view.blocked(vehicle.position.x,vehicle.position.z),k+" lacks walker collision")
	for deck in view.gen.decks:
		var end: Vector2 = deck[0][-1]
		check(view.walk_height(end.x,end.y)>=deck[2].call(end)-.01,"sunken deck")
	check(not view.blocked(view.spawn.x,view.spawn.y),"spawn obstructed")
	if failed:
		quit(1)
		return
	# Check both coat variants against a level plane, independent of pasture slope.
	var checked := {}
	for actor in life.actors:
		if not actor.has("rig"): continue
		var rig: Models.Hoofed = actor.rig
		if checked.has(rig.skin.mesh): continue
		checked[rig.skin.mesh] = true
		check_grazing(rig, actor.kind)
	check(checked.size() == Models.Hoofed.GRAZE.size() * 2, "missing animal variant")
	check_works(view, life)
	var deer: Dictionary = first.radjur
	var hare: Dictionary = first.hare
	life.tick(0,deer.origin,5,[])
	check(life.winter.visible and not life.summer.visible,"winter")
	life.tick(.1,deer.origin,0,[])
	check(not life.winter.visible and life.summer.visible,"summer")
	check(deer.running and deer.travel>0,"deer flight")
	var before: Vector3 = deer.node.position
	life.tick(0,deer.origin,0,[])
	check(before==deer.node.position,"pause")
	for i in 200: life.tick(.02,deer.origin,0,[])
	check(not deer.running and deer.travel>=deer.path.length()-.001,"deer settles")
	var near := Vector2(hare.origin.x,hare.origin.z)
	life.tick(.1,hare.origin,0,[{pos=near}])
	check(not hare.running,"hare yields to passing car")
	life.tick(.1,hare.origin,0,[])
	check(hare.running and hare.node.position.y>view.height(hare.node.position.x,hare.node.position.z),"hare leaps")
	for actor in first.values(): life.tick(.1,actor.origin,0,[])
	view.close()
	print("town checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)


func check_works(view: WorldView, life: Life) -> void:
	for layout in Life.Places.WORKS:
		for item in layout:
			var kind: String = item[0]
			var prop := view.root.get_node(NodePath(kind)) as Node3D
			var p := prop.position
			check(not view.gen.in_street(Vector2(p.x,p.z), .16), kind + " in street")
			if kind == "gravmaskin":
				for z in [-1.68, 1.15, 3.02]:
					var q: Vector3 = p + prop.basis * Vector3(.307,0,z)
					check(view.blocked(q.x,q.z) == (z != 1.15), "excavator clearance")
			else:
				check(view.blocked(p.x,p.z), kind + " missing collision")
	var lamp := view.root.get_node("byggsignal/amber") as MeshInstance3D
	life.tick(.51, lamp.global_position, 0, [])
	check(not lamp.visible, "amber should switch off")
	life.tick(0, lamp.global_position, 0, [])
	check(not lamp.visible, "amber should stay paused")
	life.tick(.5, lamp.global_position, 0, [])
	check(lamp.visible, "amber should switch on")


# Apply the imported skin's inverse bind matrices and the four weights per vertex.
# A rest-pose AABB cannot detect a muzzle that sinks through the ground.
func check_grazing(rig: Models.Hoofed, kind: String) -> void:
	rig.graze(20.0, 0.0, 1.0, 0.0)
	var skin := rig.skin.skin
	var transforms: Array[Transform3D] = []
	var skull := -1
	for i in skin.get_bind_count():
		var name := skin.get_bind_name(i)
		if name == "skull": skull = i
		var bone := rig.skeleton.find_bone(name)
		transforms.append(rig.skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(i))
	var arrays := rig.skin.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var low := INF
	for i in vertices.size():
		var height := 0.0
		var skull_weight := 0.0
		for j in range(4*i, 4*i+4):
			height += (transforms[bones[j]] * vertices[i]).y * weights[j]
			if bones[j] == skull: skull_weight += weights[j]
		if skull_weight > .95: low = minf(low, height)
	check(low >= 0.0 and low < .04, kind + " grazing height " + str(low))
	rig.reset()
