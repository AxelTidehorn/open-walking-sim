extends Node3D

const Person = preload("res://people/person.gd")
var people := []
var camera := Camera3D.new()
var selection := -1
var mode := 0
var paused := false
var batch := 0
var angle := 0.
var parade := false
var label := Label.new()


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#dfe6e4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = .9
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-53,-33,0)
	sun.light_energy = .95
	sun.shadow_enabled = true
	sun.shadow_opacity = .38
	sun.shadow_blur = .3
	sun.directional_shadow_max_distance = 30.
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15,56,0)
	fill.light_energy = .42
	fill.light_color = Color("#dbeaff")
	add_child(fill)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(100,100)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#c7d4d1")
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(label)
	label.position = Vector2(18,14)
	get_viewport().size_changed.connect(refresh)
	label.add_theme_color_override("font_color",Color("#203338"))
	regenerate()


func regenerate() -> void:
	for p in people: p.queue_free()
	people.clear()
	for i in 20:
		var p := Person.new()
		add_child(p)
		p.build(137+batch*20+i)
		people.append(p)
	refresh()


func refresh() -> void:
	for i in people.size():
		var p = people[i]
		p.visible = selection < 0 or selection == i
		p.position = Vector3((i%5-2)*2.65,0,(floori(i/5.)-1.5)*3.45) if selection < 0 else Vector3.ZERO
		p.rotation.y = angle + (.38*sin(i*1.35) if selection < 0 else 0.)
		var active: int = (floori(i/5.)%2)+1 if parade else mode
		if p.motion != active: p.set_motion(active)
		if parade:
			p.position = Vector3((i%5-2)*3.2,0,(floori(i/5.)-1.5)*3.45)
			p.rotation.y = PI*.5 if floori(i/5.)%2 else -PI*.5
	var aspect := get_viewport().get_visible_rect().size.aspect()
	camera.size = maxf(9.2,12.6/aspect) if selection < 0 else 2.26
	var center := Vector3(0,.92,0)
	camera.position = center+Vector3(0,9 if selection < 0 else 1.3,14)
	camera.look_at(center)
	label.add_theme_font_size_override("font_size",clampi(int(get_viewport().get_visible_rect().size.x/75.),10,18))
	label.text = "%s   /   %s     ·     1 Idle    2 Walk    3 Run    4 Street    Space Pause    ← → Inspect    A/D Turn    G Grid    R Shuffle" % ["20 people" if selection < 0 else "Person %02d"%(selection+1), "Street" if parade else ["Idle","Walk","Run"][mode]]


func _process(delta: float) -> void:
	if paused: return
	for p in people:
		if not p.visible: continue
		p.animate(delta)
		if parade:
			var speed: float = 1.3 if p.motion == Person.Motion.WALK else 3.2
			p.position.x = wrapf(p.position.x+sin(p.rotation.y)*speed*p.cadence*p.scale.x*delta,-9.,9.)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	if event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_G,KEY_A,KEY_D]: parade = false
	match event.keycode:
		KEY_1, KEY_2, KEY_3:
			mode = event.keycode-KEY_1
			parade = false
		KEY_4:
			selection = -1
			parade = true
		KEY_SPACE:
			paused = !paused
			return
		KEY_LEFT: selection = posmod(selection-1 if selection >= 0 else 19,20)
		KEY_RIGHT: selection = (selection+1)%20
		KEY_A: angle -= PI/6
		KEY_D: angle += PI/6
		KEY_G: selection = -1
		KEY_R:
			batch += 1
			regenerate()
			return
		_: return
	refresh()
