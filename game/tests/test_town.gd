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
	for layout in Life.Places.FARMS:
		for item in layout:
			var kind: String = item[0]
			var prop := view.root.get_node_or_null(NodePath(kind)) as Node3D
			check(prop != null, "missing farm prop " + kind)
			if prop == null: continue
			var at := prop.position
			check(view.blocked(at.x, at.z), kind + " lacks walker collision")
			check(view.gen.cover_at(at.x, at.z) in Life.Places.FIELD, kind + " outside field")
			if kind in ["gardsbod", "honung"]:
				var front: Vector3 = at + prop.basis.z * (Models.SIZE[kind].y*.5 + .8)
				check(not view.blocked(front.x, front.z), kind + " approach blocked")
	var first := {}
	for a in life.actors:
		if not first.has(a.kind): first[a.kind] = a
	for k in Models.SIZE: check(life.counts.has(k),"missing "+k)
	check(life.counts.slap+life.counts.husvagn+life.counts.batslap>=18,"few trailers on driveways and plots")  # 12 on driveways (places.gd), the rest on plots
	for k in ["husvagn","trafo","sopbil","timmerbil","vedbod","slap","atervinning",
			"badhytt","kanotstall","livboj","badskylt","talt","grill","rastbord","ledmarke"]:
		var prop := view.root.get_node_or_null(NodePath(k)) as Node3D
		check(prop!=null and view.blocked(prop.position.x,prop.position.z),k+" lacks walker collision")
	for deck in view.gen.decks:
		var end: Vector2 = deck[0][-1]
		check(view.walk_height(end.x,end.y)>=deck[2].call(end)-.01,"sunken deck")
	check(not view.blocked(view.spawn.x,view.spawn.y),"spawn obstructed")
	for k in Life.Places.BACK:  # in a garden, behind or beside the house (handbook part 1, 8)
		var prop := view.root.get_node_or_null(NodePath(k)) as Node3D
		if prop == null: continue
		var at := Vector2(prop.position.x, prop.position.z)
		check(life.places.house_at(at) != -1 and not view.gen.in_street(at, 6), k+" not in a back garden")
	var g := view.gen
	var sheds := {}
	var added := 0  # woodsheds beyond the few yards() may put anywhere: on their own plot, never where the map has an outbuilding
	for s in life.places.sites:
		if s.kind != "vedbod": continue
		var at := Vector2(s.at.x, s.at.z)
		var i: int = life.places.house_at(at)
		check(not sheds.has(i), "two woodsheds on one plot")
		sheds[i] = true
		if g.sheds.has(i): continue
		added += 1
		check(not g.yard.has(i) or added <= 12 or WorldGenerator.in_poly(at, g.yard[i][0]), "woodshed off its plot")
	print("woodsheds where the map has no outbuilding: ", added)
	check(added >= 30, "few woodsheds")
	var sides := {back_lane = [0, 0], on_street = [0, 0]}  # the region's rule decides the side of the plot
	for i in g.yard:
		var c := WorldGenerator._centre(g.out.solids[i])
		var street: Vector2 = c.direction_to(g.yard[i][1])
		for where in sides:
			for s in life.places.outhouse_spots(i, where):
				sides[where][int((s[1] - c).dot(street) > 0)] += 1
	print("spots [behind, before] the house: ", sides)
	check(sides.back_lane[0] > 50 * sides.back_lane[1] and sides.on_street[1] > 30 * sides.on_street[0], "outhouse on the wrong side")  # 39 times since 2026-12-28 (50 before): with the houses on their true places 38 of 713 stand so near the street that nothing fits before them
	check_plan(g)
	print("placement, what fell through:\n", life.places.report())
	if failed:
		quit(1)
		return
	var hut := view.root.get_node("vindskydd") as Node3D
	for z in [0, .7, 1.35, 1.75]:
		var p: Vector3 = hut.position + hut.basis.z * z
		check(not view.blocked(p.x, p.z), "shelter blocked")
	for local in [Vector3(1.86,0,0), Vector3(-1.86,0,0), Vector3(0,0,-1)]:
		var p: Vector3 = hut.position + hut.basis * local
		check(view.blocked(p.x, p.z), "shelter wall")
	var raft := view.root.get_node("badflotte") as Node3D
	for x in [-1.25, 0, 1.25]:
		for z in [-1.25, 0, 1.25]:
			var p := raft.position + raft.basis * Vector3(x, 0, z)
			check(view.gen.terrain.in_water_area(Vector2(p.x, p.z)), "raft on land")
			check(absf(view.walk_height(p.x, p.z) - raft.position.y - .362) < .02, "raft deck height")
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
	check(not life.summer.visible,"winter")
	life.tick(.1,deer.origin,0,[])
	check(life.summer.visible,"summer")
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
	check_centre(view, life)
	view.close()
	print("town checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)


func check_plan(g: WorldGenerator) -> void:  # the region's storeys and plot size reach the old houses (a plot grows by whole metres, so somewhat past its size)
	var half := 0
	var larger := 0
	var plan: Dictionary = g.region_plan
	for i in g.yard:
		var look: Dictionary = g.solid_look[i]
		if look.get("kind", "") != "house" or look.age != Region.OLD: continue
		var floor_y := -INF
		for v in g.out.solids[i]: floor_y = maxf(floor_y, g.height(v.x, v.y))
		if absf(g.out.solid_h[i][1] - floor_y - WorldGenerator.FH - .9) < .3: half += 1
		g.region_plan = {}
		var before := WorldGenerator.area(g._plot(i, 9.0))
		g.region_plan = {plot_m2 = [1500, 1500]}
		var after := WorldGenerator.area(g._plot(i, 9.0))
		check(absf(after) > absf(before) - 1 and absf(after) < maxf(absf(before), 1700) + 1, "plot %.0f m2, was %.0f" % [after, before])
		if absf(after) > absf(before) + 50: larger += 1
	g.region_plan = plan
	print("old houses of a storey and a half: ", half, ", plots that grow to 1500 m2 where they can: ", larger)
	check(half > 20, "few houses of a storey and a half")
	check(larger > 20, "plots do not follow the plan")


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


func check_centre(view: WorldView, life: Life) -> void:
	check(life.counts.get("kafebord",0) == 2, "missing second cafe table")
	for block in Life.Places.CENTRE:
		for item in block.props:
			var kind: String = item[0]
			var prop := view.root.get_node_or_null(NodePath(kind)) as Node3D
			if prop == null:
				check(false, "missing " + kind)
				continue
			var p := prop.position
			check(view.blocked(p.x, p.z), kind + " lacks walker collision")
			check(not view.gen.in_street(Vector2(p.x,p.z), .16), kind + " on street")
			if kind in ["korvkiosk","torgstand","pantstation","kafebord"]:
				var reach: float = 1.03 if kind == "kafebord" else Models.SIZE[kind].y*.5+.7
				var front := p + prop.basis.z * reach
				check(not view.blocked(front.x, front.z), kind + " approach blocked")
