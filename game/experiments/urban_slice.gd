extends Node3D
# Same synthetic map, production generator + WorldView, two isolated roots.
# No main scene, tile cache, save data or additional shipping place.
const Fixture := preload("res://experiments/urban_fixture.gd")
const VIEWS := [
	[Vector3(-66,1.65,0), Vector3(-35,1.65,0), "Street"],
	[Vector3(24,1.65,0), Vector3(-18,1.65,5), "Square"],
	[Vector3(-30,1.65,24), Vector3(-30,3,7), "Courtyard / park"],
	[Vector3(-24,48,55), Vector3(-24,0,0), "Overview"]
]
var variants: Array[WorldView] = []
var stats := []
var camera := Camera3D.new()
var readout := Label.new()
var debug := Node3D.new()
var selected := 0
var view_index := 0
var zoom := false
var red_on := true
var ready_to_compare := false

func _ready() -> void:
	_lighting()
	add_child(camera)
	camera.current = true
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.far = 300
	_ui()
	_pose()
	for candidate in [false, true]:
		var data := Fixture.data()
		var generator := WorldGenerator.new()
		if candidate: generator.urban_district = Fixture.DISTRICT
		var time := Time.get_ticks_msec()
		var world := generator.build(data)
		var ms := Time.get_ticks_msec() - time
		if world.is_empty():
			readout.text = "Generator returned no data"
			return
		var view := WorldView.new(self, ShaderMaterial.new())
		view.keep_build = true
		var tile := {k = Vector2i.ZERO, gen = generator, o = Vector2.ZERO, half = 120.0,
			sides = [], water = PackedVector3Array(), mats = [], grids = {solids = {}, walls = {}, obst = {}},
			map = {r = data.r, b = data.b, poi = data.poi, rail = data.rail, base = 0.0}}
		view._fit(world, tile, generator)
		await view._finish({t = tile, W = world, ms = ms})
		view.gen = generator
		view.root.visible = not candidate
		var triangles := 0
		for m in world.meshes: triangles += int(m.verts.size() / 3)
		stats.append({ms = ms, tris = triangles, buildings = world.solids.size(),
			plots = generator.plots.size(), candidates = generator.urban_report.get("rows", {}).size()})
		variants.append(view)
		if candidate: _mark_frontages(generator)
	add_child(debug)
	ready_to_compare = true
	_show_variant(1)
	print("Urban slice ready: ", stats)

func _lighting() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#99b2c2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .5
	env_node.environment = env
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	var direction := Vector3(-.6,.8,-.25).normalized()
	sun.look_at_from_position(Vector3.ZERO, -direction, Vector3.UP)
	sun.shadow_enabled = true
	# Fixed neutral daylight. Production world shader, but deliberately no
	# game post-processing or changing weather in this geometry comparison.
	for pair in [
		["g_sun_dir", direction], ["g_sun", Vector3(1.0,.95,.9)],
		["g_amb", Vector3(.65,.68,.72)], ["g_gnd", Vector3(.3,.3,.28)],
		["g_bounce", Vector3(.1,.1,.08)], ["g_grass", Vector3(.35,.47,.23)],
		["g_leaf_a", Vector3(.23,.36,.15)], ["g_leaf_b", Vector3(.36,.44,.2)],
		["g_gm", 1.0], ["g_lm", 1.0], ["g_bare", 0.0], ["g_snow", 0.0],
		["g_sky_hor", Vector3(.65,.72,.8)], ["g_sky_top", Vector3(.35,.5,.75)],
		["g_ibl_r", Vector4(.7,0,0,0)], ["g_ibl_g", Vector4(.7,0,0,0)],
		["g_ibl_b", Vector4(.7,0,0,0)], ["g_cover", .15], ["g_fx", 1.0]]:
		RenderingServer.global_shader_parameter_set(pair[0], pair[1])

func _mark_frontages(g: WorldGenerator) -> void:
	# Red-first overlay on the original exterior facade edges; 40 cm out,
	# 25 cm wide and 70 cm high so even a distant view sees the markers.
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color(1,.02,.02)
	for row in g.urban_report.get("rows", {}).values():
		if not row.get("applied", false): continue
		var a: Vector2 = row.a - row.n * .4
		var b: Vector2 = row.b - row.n * .4
		var m := (a + b) * .5
		var marker := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(a.distance_to(b), .7, .25)
		marker.mesh = mesh
		marker.material_override = red
		marker.position = Vector3(m.x, g.height(m.x,m.y) + .35, m.y)
		marker.rotation.y = -atan2(b.y - a.y, b.x - a.x)
		debug.add_child(marker)

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16,16)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["top","bottom","left","right"]: margin.add_theme_constant_override("margin_" + side,12)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var title := Label.new()
	title.text = "Urban slice / synthetic fixture"
	title.add_theme_font_size_override("font_size",22)
	column.add_child(title)
	var ab := HBoxContainer.new()
	column.add_child(ab)
	_button(ab, "A: Baseline", func(): _show_variant(0))
	_button(ab, "B: Frontage", func(): _show_variant(1))
	var cams := HBoxContainer.new()
	column.add_child(cams)
	for i in VIEWS.size():
		_button(cams, VIEWS[i][2], func(): view_index = i; _pose())
	var opts := HBoxContainer.new()
	column.add_child(opts)
	_button(opts, "24 / 135 mm", func(): zoom = not zoom; _pose())
	_button(opts, "Red markers", func(): red_on = not red_on; _refresh())
	readout.text = "Building two worlds..."
	column.add_child(readout)

func _button(parent: Control, label: String, action: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.pressed.connect(action)
	parent.add_child(b)

func _pose() -> void:
	var v: Array = VIEWS[view_index]
	camera.look_at_from_position(v[0], v[1], Vector3.UP)
	camera.fov = rad_to_deg(2.0 * atan(36.0 / (2.0 * (135.0 if zoom else 24.0))))
	_refresh()

func _show_variant(i: int) -> void:
	if not ready_to_compare: return
	selected = i
	for k in variants.size(): variants[k].root.visible = k == selected
	_refresh()

func _refresh() -> void:
	if not ready_to_compare: return
	debug.visible = selected == 1 and red_on
	var s: Dictionary = stats[selected]
	readout.text = "%s · %s · %d mm\n%d buildings | %d plots | %d frontage candidates\n%d ms CPU build | %d static mesh triangles" % [
		"A: Baseline" if selected == 0 else "B: Frontage", VIEWS[view_index][2], 135 if zoom else 24,
		s.buildings, s.plots, s.candidates, s.ms, s.tris]
