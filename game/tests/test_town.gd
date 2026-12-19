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
	# Test grazing on a level plane, independent of the slope under each animal.
	for kind in Life.GRAZE:
		var a: Dictionary = first[kind]
		var angles: Vector2 = Life.GRAZE[kind]
		a.parts.head.rotation.x = angles.x
		a.parts.skull.rotation.x = angles.y-angles.x
		var skull: MeshInstance3D = a.parts.skull
		var pose: Transform3D = a.parts.head.transform*skull.transform
		var low := INF
		for v in skull.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			low = minf(low,(pose*v).y)
		check(low>=-.005 and low<.09,kind+" grazing height "+str(low))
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
