extends SceneTree

const PhotoCameraScript = preload("res://photo_camera.gd")

# Keep the fixture shader small but declare the uniforms PhotoCamera.apply() writes.
const TEST_SHADER_CODE := """
shader_type canvas_item;
uniform float cam_on;
uniform float f_m;
uniform float fnum;
uniform bool af;
uniform float prism;
uniform float rf;
uniform float focus_d;
uniform vec2 af_uv;
uniform float expo;
uniform float iso_n;
uniform float flare;
uniform float swirl;
uniform float bubble;
uniform float veil;
uniform vec3 tint;
uniform float ca;
uniform float vig;
uniform float dist_k;
uniform float glow;
uniform float soft;
uniform float fringe;
uniform float grain;

void fragment() {
	COLOR = vec4(1.0);
}
"""


func _init() -> void:
	var ok := true
	ok = _test_lens_aperture_limits() and ok
	ok = _test_automatic_exposure() and ok
	ok = _test_manual_exposure_triangle() and ok
	ok = _test_camera_bodies_and_focus() and ok
	ok = _test_compensation() and ok
	ok = _test_saved_settings() and ok
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _test_lens_aperture_limits() -> bool:
	var ok := true
	for lens_index in PhotoCameraScript.CAM_LENSES.size():
		var rig := _make_rig()
		rig.photo.lens = lens_index
		rig.photo.ap = 0
		rig.camera.apply(10.0)

		var minimum_f: float = PhotoCameraScript.CAM_LENSES[lens_index].n0
		var expected_index: int = PhotoCameraScript.APERTURES.find(minimum_f)
		ok = _check(
			"lens %d enforces minimum aperture f/%s" % [lens_index, str(minimum_f)],
			rig.photo.ap == expected_index
		) and ok
		_dispose_rig(rig)

	var bounds := _make_rig()
	bounds.photo.auto = false
	bounds.photo.ap = 999
	bounds.photo.sh = 999
	bounds.camera.apply(10.0)
	ok = _check(
		"manual aperture and shutter indices stay within their tables",
		bounds.photo.ap == PhotoCameraScript.APERTURES.size() - 1
		and bounds.photo.sh == PhotoCameraScript.SHUTTERS.size() - 1
	) and ok
	_dispose_rig(bounds)
	return ok


func _test_automatic_exposure() -> bool:
	var ok := true
	var rig := _make_rig()
	rig.photo.lens = 0
	rig.photo.ap = 3 # f/2.8
	rig.photo.iso = 0 # ISO 100
	rig.photo.auto = true
	var ev := log(2.8 * 2.8 * 125.0) / log(2.0) # f/2.8, 1/125 s, ISO 100

	rig.camera.apply(ev)
	ok = _check("auto mode selects 1/125 s at ISO 100", rig.photo.sh == 5) and ok
	ok = _check("auto mode meters the selected exposure to 1x", is_equal_approx(rig.photo.expo, 1.0)) and ok

	rig.photo.iso = 2 # ISO 400: two stops more sensitive
	rig.camera.apply(ev)
	ok = _check("auto mode selects 1/500 s at ISO 400", rig.photo.sh == 3) and ok
	ok = _check("ISO change keeps the auto exposure metered", is_equal_approx(rig.photo.expo, 1.0)) and ok

	rig.photo.iso = 0
	rig.photo.ap = 5 # f/5.6: two stops smaller than f/2.8
	rig.camera.apply(ev)
	ok = _check("stopping down to f/5.6 selects 1/30 s", rig.photo.sh == 7) and ok
	ok = _check("aperture change stays within 0.1 stop of the meter target", absf(log(rig.photo.expo) / log(2.0)) < 0.1) and ok
	_dispose_rig(rig)
	return ok


func _test_compensation() -> bool:  # #42
	var ok := true
	var rig := _make_rig()
	rig.photo.lens = 0
	rig.photo.iso = 0
	var ev := log(2.8 * 2.8 * 125.0) / log(2.0) + .3  # between two whole stops
	rig.camera.apply(ev)
	var plain: float = rig.photo.expo
	var sh := -1
	for c in range(-PhotoCameraScript.COMP, PhotoCameraScript.COMP + 1):
		rig.photo.comp = c
		rig.camera.apply(ev)
		ok = _check("compensation %d: every third shows, a longer time the lighter" % c, is_equal_approx(rig.photo.expo, plain * pow(2.0, c / 3.0)) and rig.photo.sh >= sh) and ok
		sh = rig.photo.sh
	rig.photo.busy = true
	rig.camera.apply(ev)
	ok = _check("it holds while the shutter is open", is_equal_approx(rig.photo.expo, plain * 4.0)) and ok
	rig.photo.busy = false
	rig.camera.apply(-3.0)
	var dark: float = rig.photo.expo
	rig.photo.comp = 0
	rig.camera.apply(-3.0)
	ok = _check("no more light than the longest time gives", rig.photo.sh == PhotoCameraScript.SHUTTERS.size() - 1 and is_equal_approx(rig.photo.expo, dark)) and ok
	rig.photo.auto = false
	rig.photo.sh = 5
	rig.camera.apply(ev)
	var manual: float = rig.photo.expo
	rig.photo.comp = 3
	rig.camera.apply(ev)
	ok = _check("manual exposure ignores it", rig.photo.expo == manual and rig.photo.sh == 5) and ok
	_dispose_rig(rig)
	return ok


func _test_manual_exposure_triangle() -> bool:
	var rig := _make_rig()
	rig.photo.lens = 0
	rig.photo.ap = 3 # f/2.8
	rig.photo.sh = 5 # 1/125 s
	rig.photo.iso = 0 # ISO 100
	rig.photo.auto = false
	var ev := log(2.8 * 2.8 * 125.0) / log(2.0)

	rig.camera.apply(ev)
	var ok := true
	ok = _check("manual mode preserves the selected shutter", rig.photo.sh == 5) and ok
	ok = _check("reference exposure is 1x", is_equal_approx(rig.photo.expo, 1.0)) and ok

	rig.photo.iso = 1 # ISO 200, one stop more sensitive
	rig.camera.apply(ev)
	ok = _check("doubling ISO doubles exposure", is_equal_approx(rig.photo.expo, 2.0)) and ok

	rig.photo.iso = 0
	rig.photo.sh = 6 # 1/60 s; 125/60 times as much exposure as 1/125 s
	rig.camera.apply(ev)
	ok = _check(
		"slower shutter increases exposure by its duration ratio",
		is_equal_approx(rig.photo.expo, (1.0 / 60.0) / (1.0 / 125.0))
	) and ok

	rig.photo.sh = 5
	rig.photo.ap = 4 # f/4
	rig.camera.apply(ev)
	ok = _check(
		"stopping down from f/2.8 to f/4 reduces exposure by the aperture ratio",
		is_equal_approx(rig.photo.expo, (2.8 / 4.0) * (2.8 / 4.0))
	) and ok
	_dispose_rig(rig)
	return ok


func _test_camera_bodies_and_focus() -> bool:
	var rig := _make_rig()
	rig.photo.on = true
	rig.photo.body = 0
	rig.photo.af = true
	rig.photo.afp = 3
	rig.camera.apply(10.0)

	var ok := true
	ok = _check("autofocus body enables AF", rig.post.get_shader_parameter("af") == true) and ok
	ok = _check("autofocus body does not show the manual prism", is_equal_approx(rig.post.get_shader_parameter("prism"), 0.0)) and ok
	ok = _check(
		"selected focus point reaches the shader",
		rig.post.get_shader_parameter("af_uv") == PhotoCameraScript.AF_POINTS[3]
	) and ok

	rig.photo.body = 1
	rig.photo.af = true # the MF body must not expose AF even if the shared flag is set
	rig.camera.apply(10.0)
	ok = _check("manual-focus body disables AF", rig.post.get_shader_parameter("af") == false) and ok
	ok = _check("manual-focus body shows the split-prism", is_equal_approx(rig.post.get_shader_parameter("prism"), 1.0)) and ok

	rig.photo.busy = true
	rig.camera.apply(10.0)
	ok = _check("split-prism is hidden while the shutter is busy", is_equal_approx(rig.post.get_shader_parameter("prism"), 0.0)) and ok

	rig.photo.body = 2
	rig.photo.busy = false
	rig.camera.apply(10.0)
	ok = _check("rangefinder finder shows the patch", is_equal_approx(rig.post.get_shader_parameter("rf"), 1.0)) and ok
	ok = _check("rangefinder finder has no depth of field", rig.post.get_shader_parameter("fnum") > 100.0) and ok
	ok = _check("rangefinder finder has no lens vignetting on screen", is_equal_approx(rig.view.get_shader_parameter("vig"), 0.0)) and ok
	ok = _check("rangefinder photo keeps the lens vignetting", rig.accumulator_material.get_shader_parameter("vig") > 0.0) and ok
	rig.photo.busy = true
	rig.camera.apply(10.0)
	ok = _check("rangefinder exposes through the lens", is_equal_approx(rig.post.get_shader_parameter("rf"), 0.0) and rig.post.get_shader_parameter("fnum") < 100.0) and ok
	_dispose_rig(rig)
	return ok


func _make_rig() -> Dictionary:
	var photo := {
		"body": 0,
		"on": true,
		"lens": 1,
		"ap": 3,
		"sh": 6,
		"iso": 1,
		"auto": true,
		"comp": 0,
		"af": true,
		"focus": 5.0,
		"afp": 7,
		"af_uv": Vector2(0.5, 0.5),
		"busy": false,
		"expo": 1.0,
		"tripod": false
	}

	var shader := Shader.new()
	shader.code = TEST_SHADER_CODE

	var post := ShaderMaterial.new()
	post.shader = shader
	var view := ShaderMaterial.new()
	view.shader = shader
	var accumulator := SubViewport.new()
	var accumulator_rect := TextureRect.new()
	var accumulator_material := ShaderMaterial.new()
	accumulator_material.shader = shader
	accumulator_rect.material = accumulator_material

	var camera = PhotoCameraScript.new(photo, post, view, accumulator, accumulator_rect)
	return {
		"photo": photo,
		"camera": camera,
		"post": post,
		"view": view,
		"accumulator_material": accumulator_material,
		"accumulator": accumulator,
		"accumulator_rect": accumulator_rect
	}


func _test_saved_settings() -> bool:  # #36: a save from an older or damaged game cannot index past a table
	var ok := true
	var bad := {body = 7, lens = -3, ap = 99, sh = 40.0, iso = -1, afp = 15, auto = 1.0, comp = -9, af = true, focus = 0.0}
	PhotoCameraScript.sane(bad)
	ok = _check("indices clamped into their tables", bad.body == PhotoCameraScript.BODIES.size() - 1 and bad.lens == 0 and bad.ap == PhotoCameraScript.APERTURES.size() - 1
		and bad.sh == PhotoCameraScript.SHUTTERS.size() - 1 and bad.iso == 0 and bad.afp == PhotoCameraScript.AF_POINTS.size() - 1) and ok
	ok = _check("MF-7 loads without autofocus, focus within the ring", bad.af == false and bad.focus == .4 and bad.auto == true and bad.comp == -PhotoCameraScript.COMP) and ok
	var good := {body = 0, lens = 2, ap = 4, sh = 6, iso = 1, afp = 3, auto = false, comp = 2, af = true, focus = 12.0}
	var copy := good.duplicate()
	PhotoCameraScript.sane(copy)
	ok = _check("valid settings unchanged", copy == good) and ok
	var rig := _make_rig()
	rig.camera.apply(15.0)  # sets transient keys, which a save must not carry
	var saved := {}
	for k in PhotoCameraScript.SAVED: saved[k] = rig.photo[k]
	ok = _check("a save holds only settings", not saved.has("busy") and not saved.has("on") and not saved.has("tripod") and not saved.has("af_uv") and not saved.has("expo")) and ok
	_dispose_rig(rig)
	return ok


func _dispose_rig(rig: Dictionary) -> void:
	rig.camera = null
	var accumulator_rect: TextureRect = rig.accumulator_rect
	var accumulator: SubViewport = rig.accumulator
	accumulator_rect.free()
	accumulator.free()
	rig.clear()


func _check(description: String, condition: bool) -> bool:
	print(("ok   " if condition else "FAIL ") + description)
	return condition
