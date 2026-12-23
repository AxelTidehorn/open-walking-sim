# Discoveries and the field journal (D-018, Experiment). A few things are only there at their own time: photograph one and it is written
# into the journal, once, with that picture. The game says whether the thing is in the picture, never whether the picture is good.
# In the picture: its middle inside the frame, large enough (`share`) and not hidden (`clear`). For the last one a 32 x 32 pixel camera
# at the same spot, aimed at the thing, looks at the world as it is drawn, so a branch, a fence or a hill hides it just as it does in the photo.
# The journal is one file in the profile, apart from the walks (journeys.gd): {v, found: {id: the photo's note + photo, its file name}}.
extends Node

const Journeys := preload("res://journeys.gd")
const KINDS := {  # at, half: the middle and half size of its box, m, feet at 0 and front to +z; share: its least size, of the picture's height; clear: how much of the box it fills at least
	domherre = {name = "Domherre", text = "Sitter i trädgårdarna från senhöst till vårvinter, oftast på morgonen när det är lugnt.",
		at = Vector3(0, .05, -.015), half = Vector3(.034, .055, .08), share = .05, clear = .2},
	veteranbil = {name = "Veteranbil", text = "En täckt tjugotalsvagn med ekerhjul. Ute på sommarvägarna när det är torrt.",
		at = Vector3(0, 1.0, 0), half = Vector3(.95, .95, 2.3), share = .15, clear = .2},
}
const V := 1
const TRIES := 4  # of the same kind in one picture, the largest first
static var path := "user://journal.json"

var busy := false
var eye: SubViewport
var cam: Camera3D
var mat: ShaderMaterial


static func finches_out(day: int, hour: float, wind: float, precip: float) -> bool:  # November to mid-March, calm and dry; every morning, every third day also after noon
	return (day >= 305 or day <= 75) and wind < 5.0 and precip < .2 and Atmosphere.sun_pos(day, hour).x > -2.0 and (hour < 11.5 or day % 3 == 0)


static func vintage_out(day: int, hour: float, precip: float, moist: float) -> bool:  # mid-May to mid-September, on dry roads in the daytime
	return day >= 135 and day <= 258 and hour >= 9.0 and hour < 20.0 and precip < .05 and moist < .2


static func size_in(view: Transform3D, fov: float, aspect: float, at: Vector3, radius: float) -> float:  # of the picture's height; 0 when its middle is not in the picture
	var p := view.affine_inverse() * at
	var up := -p.z * tan(deg_to_rad(fov) / 2.0)  # half the picture's height, out there
	return radius / up if up > 0.0 and absf(p.y) < up * .97 and absf(p.x) < up * aspect * .97 else 0.0


static func journal() -> Dictionary:  # id -> entry; {err} when the file is there but cannot be read: then nothing is written over it
	if not FileAccess.file_exists(path): return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary or json.data.get("v") != float(V) or not json.data.get("found") is Dictionary: return {err = true}
	return json.data.found


static func enter(id: String, rec: Dictionary, photo: String) -> bool:  # the first time only
	var j := journal()
	if j.has("err") or j.has(id): return false
	var e := rec.duplicate()
	e.photo = photo.get_file()
	j[id] = e
	return Journeys.write(path, {v = V, found = j})


func _init() -> void:
	eye = SubViewport.new()
	eye.size = Vector2i(32, 32)
	eye.render_target_update_mode = SubViewport.UPDATE_DISABLED
	eye.positional_shadow_atlas_size = 0
	add_child(eye)
	cam = Camera3D.new()
	cam.cull_mask = 0xfffff & ~2  # not the picture's own post pass (main.gd)
	cam.near = .3
	cam.environment = Environment.new()  # no glow
	eye.add_child(cam)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	quad.layers = 4
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/probe.gdshader")
	mat.set_shader_parameter("gl_depth", RenderingServer.get_current_rendering_method() == "gl_compatibility")
	quad.material_override = mat
	quad.extra_cull_margin = 16384
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.position = Vector3(0, 0, -1)
	cam.add_child(quad)


# subjects: id -> [Transform3D]. Fills `seen` with the ids in the picture that `photo` (the picture's camera) takes now; busy until then.
func look(photo: Camera3D, aspect: float, subjects: Dictionary, seen: Array) -> void:
	busy = true
	var from := photo.global_transform
	cam.far = photo.far
	for id: String in subjects:
		var K: Dictionary = KINDS[id]
		var radius: float = K.half.length()
		var near := []
		for t: Transform3D in subjects[id]:
			var s := size_in(from, photo.fov, aspect, t * K.at, radius)
			if s >= K.share: near.append([s, t])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for n in near.slice(0, TRIES):
			if await _clear(from.origin, n[1], K, radius) < K.clear: continue
			seen.append(id)
			break
	busy = false


func _clear(from: Vector3, t: Transform3D, K: Dictionary, radius: float) -> float:  # how much of the box shows the thing itself
	var at: Vector3 = t * K.at
	cam.fov = clampf(rad_to_deg(2.0 * asin(minf(radius / from.distance_to(at), .9))), 1.0, 120.0)
	cam.look_at_from_position(from, at, Vector3.UP if absf((at - from).normalized().y) < .99 else Vector3.RIGHT)
	mat.set_shader_parameter("to_box", Projection((t * Transform3D(Basis.from_scale(K.half), K.at)).affine_inverse()))
	eye.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := eye.get_texture().get_image()  # null without a renderer (headless): nothing is seen
	if img == null: return 0.0
	var box := 0
	var hit := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.g > .5: box += 1
			if c.r > .5: hit += 1
	return float(hit) / maxi(box, 1)
