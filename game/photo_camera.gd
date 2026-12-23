# The photo camera: its fixed specifications (lenses, focus points, the exposure triangle's stops), the exposure and lens
# effects pushed to the shaders, and the shutter. `photo` is main.gd's dictionary, shared by reference with the viewfinder.
class_name PhotoCamera
extends RefCounted

# photo mode lenses. ca: colour fringe (px) · vig: vignetting · dist: barrel (+) / pincushion (-) · flare: sun ghosts · glow: soft halo wide open
# swirl: bokeh stretched round the centre (cat's eyes) · bubble: bright-rimmed bokeh · soft: blurred corners · fringe: purple edges on contrast
# veil: haze toward the sun · tint: the glass's own colour
const CAM_LENSES := [
	{name = "24 mm f/2.8", desc = "vidvinkel, ren", f = 24.0, n0 = 2.8, ca = .3, vig = .3, dist = .05, flare = .25},
	{name = "50 mm f/1.8", desc = "normal, ren", f = 50.0, n0 = 1.8, ca = .2, vig = .3, dist = 0.0, flare = .2},
	{name = "135 mm f/2.8", desc = "tele, ren", f = 135.0, n0 = 2.8, ca = .3, vig = .2, dist = -.02, flare = .2},
	{name = "35 mm f/2.8 gulnad", desc = "gammal: gul ton, mjuka hörn, glöd", f = 35.0, n0 = 2.8, ca = 1.8, vig = .65, dist = .07, flare = 1.0, glow = .7, soft = .8, fringe = .8, veil = .35, tint = [1.06, 1.0, .82]},
	{name = "58 mm f/2 virvel", desc = "virvlande bokeh, glöd på full öppning", f = 58.0, n0 = 2.0, ca = 1.0, vig = .6, dist = .02, flare = 1.2, glow = .9, swirl = .75, veil = .35},
	{name = "100 mm f/2.8 bubbla", desc = "såpbubbelbokeh med ljusa kanter", f = 100.0, n0 = 2.8, ca = .8, vig = .45, dist = .0, flare = .7, glow = 1.0, bubble = 1.0, fringe = .5},
	# appended, not sorted: photo.lens is an index kept in the save file. The menu sorts by focal length.
	{name = "20 mm f/2.8", desc = "bred vidvinkel, lite tunnform", f = 20.0, n0 = 2.8, ca = .4, vig = .4, dist = .08, flare = .3},
	{name = "28 mm f/2", desc = "vidvinkel, ljusstark", f = 28.0, n0 = 2.0, ca = .3, vig = .35, dist = .04, flare = .25},
	{name = "85 mm f/1.4", desc = "porträtt: mycket kort skärpedjup", f = 85.0, n0 = 1.4, ca = .4, vig = .35, dist = 0.0, flare = .25, glow = .25},
	{name = "200 mm f/4", desc = "lång tele, platt perspektiv", f = 200.0, n0 = 4.0, ca = .3, vig = .15, dist = -.03, flare = .2},
	{name = "35 mm f/2", desc = "vardagsvidvinkel, ren", f = 35.0, n0 = 2.0, ca = .25, vig = .3, dist = .02, flare = .22},
]
const BODIES := ["A1 · autofokus", "MF-7 · manuell fokus, prismaskärm", "RF-3 · mätsökare"]  # photo.body: the second has no autofocus, but a split-prism screen and a dusty finder
# the third looks through a window beside the lens: always sharp, no lens character, framelines for the lens, a rangefinder patch to focus
const RF_FINDER_F := 28.0  # the rangefinder window shows what a 28 mm lens sees; longer lenses get framelines inside it
const AF_POINTS := [  # selectable focus points in the frame (uv)
	Vector2(.2, .35), Vector2(.35, .35), Vector2(.5, .35), Vector2(.65, .35), Vector2(.8, .35),
	Vector2(.2, .5), Vector2(.35, .5), Vector2(.5, .5), Vector2(.65, .5), Vector2(.8, .5),
	Vector2(.2, .65), Vector2(.35, .65), Vector2(.5, .65), Vector2(.65, .65), Vector2(.8, .65)]
const APERTURES := [1.4, 1.8, 2.0, 2.8, 4.0, 5.6, 8.0, 11.0, 16.0, 22.0]
const SHUTTERS := [1 / 4000.0, 1 / 2000.0, 1 / 1000.0, 1 / 500.0, 1 / 250.0, 1 / 125.0, 1 / 60.0, 1 / 30.0, 1 / 15.0, 1 / 8.0, 1 / 4.0, 1 / 2.0, 1.0, 2.0, 4.0]
const ISOS := [100, 200, 400, 800, 1600, 3200]

const SAVED := ["body", "lens", "ap", "sh", "iso", "auto", "af", "focus", "afp"]  # what a save keeps; the rest is the moment's state

var photo: Dictionary
var post: ShaderMaterial
var view_mat: ShaderMaterial  # the screen's grain and lens-effect pass
var acc: SubViewport  # the photo: frames of the exposure averaged here, lens effects included
var acc_rect: TextureRect
var gen := 0  # exposures started or cancelled; a shutter coroutine that is no longer the latest gives up
var t_exp := 0.0  # the open exposure's length, fixed when the shutter opens


func _init(photo_: Dictionary, post_: ShaderMaterial, view_mat_: ShaderMaterial, acc_: SubViewport, acc_rect_: TextureRect) -> void:
	photo = photo_
	post = post_
	view_mat = view_mat_
	acc = acc_
	acc_rect = acc_rect_


static func sane(p: Dictionary) -> void:  # settings from an old or damaged save: every index inside its table, MF-7 without autofocus
	p.body = clampi(int(p.body), 0, BODIES.size() - 1)
	p.lens = clampi(int(p.lens), 0, CAM_LENSES.size() - 1)
	p.ap = clampi(int(p.ap), 0, APERTURES.size() - 1)
	p.sh = clampi(int(p.sh), 0, SHUTTERS.size() - 1)
	p.iso = clampi(int(p.iso), 0, ISOS.size() - 1)
	p.afp = clampi(int(p.afp), 0, AF_POINTS.size() - 1)
	p.auto = bool(p.auto)
	p.af = bool(p.af) and p.body == 0
	p.focus = clampf(float(p.focus), .4, 1000.0) if is_finite(float(p.focus)) else 5.0


# exposure: the scene is graded as correctly exposed at the look's EV `ev` (ISO 100); settings away from it brighten or darken the photo
func apply(ev: float) -> void:
	var L: Dictionary = CAM_LENSES[photo.lens]
	while APERTURES[clampi(photo.ap, 0, APERTURES.size() - 1)] < L.n0 - .05: photo.ap += 1
	photo.ap = clampi(photo.ap, 0, APERTURES.size() - 1)
	var N: float = APERTURES[photo.ap]
	var iso: float = ISOS[photo.iso]
	if photo.auto and not photo.busy:  # aperture priority: the shutter follows the meter, and holds once it is open
		var t := N * N / pow(2.0, ev) * 100.0 / iso
		var best := 0
		for i in SHUTTERS.size(): if absf(log(SHUTTERS[i] / t)) < absf(log(SHUTTERS[best] / t)): best = i
		photo.sh = best
	photo.sh = clampi(photo.sh, 0, SHUTTERS.size() - 1)
	var ev_set := log(N * N / SHUTTERS[photo.sh]) / log(2.0) - log(iso / 100.0) / log(2.0)
	photo.expo = pow(2.0, ev - ev_set)
	var on := 1.0 if photo.on else 0.0
	var rf: bool = photo.body == 2 and photo.on and not photo.busy  # looking through the rangefinder window, not the lens
	var open := clampf(1.0 - log(N / L.n0) / log(2.0) / 2.0, 0.0, 1.0)  # stopping down two stops clears vignetting, glow and swirl
	photo.af_uv = AF_POINTS[photo.afp]
	post.set_shader_parameter("cam_on", on)
	post.set_shader_parameter("f_m", L.f / 1000.0)
	post.set_shader_parameter("fnum", 1000.0 if rf else N)  # the finder has no depth of field
	post.set_shader_parameter("af", photo.af and photo.body == 0)
	post.set_shader_parameter("prism", 1.0 if photo.body == 1 and photo.on and not photo.busy else 0.0)
	post.set_shader_parameter("rf", 1.0 if rf else 0.0)
	post.set_shader_parameter("focus_d", photo.focus)
	post.set_shader_parameter("af_uv", photo.af_uv)
	post.set_shader_parameter("expo", 1.0 if rf else photo.expo)  # the finder shows the world as it is; only the meter tells the exposure
	post.set_shader_parameter("iso_n", 0.0 if rf else .015 * sqrt(iso / 100.0))
	var g := 0.0 if rf else 1.0  # lens character only through the lens
	post.set_shader_parameter("flare", L.flare * g)
	post.set_shader_parameter("swirl", L.get("swirl", 0.0) * open * g)
	post.set_shader_parameter("bubble", L.get("bubble", 0.0) * g)
	post.set_shader_parameter("veil", L.get("veil", 0.0) * on * g)
	var tint: Array = L.get("tint", [1, 1, 1]) if not rf else [1, 1, 1]
	post.set_shader_parameter("tint", Vector3(tint[0], tint[1], tint[2]))
	for m in [view_mat, acc_rect.material]:
		on = 1.0 if photo.on and not (rf and m == view_mat) else 0.0  # the photo (acc) always gets the lens; the screen not through the finder
		m.set_shader_parameter("ca", L.ca * on)
		m.set_shader_parameter("vig", L.vig * (.25 + .75 * open) * on)
		m.set_shader_parameter("dist_k", L.dist * on)
		m.set_shader_parameter("glow", L.get("glow", 0.0) * open * on)
		m.set_shader_parameter("soft", L.get("soft", 0.0) * (.3 + .7 * open) * on)
		m.set_shader_parameter("fringe", L.get("fringe", 0.0) * on)
	acc_rect.material.set_shader_parameter("grain", 0.0)


# the shutter: frames over the exposure time averaged (a slow shutter blurs walking and the hand's sway). null if cancel() came first
func expose() -> Image:
	photo.busy = true
	gen += 1
	var me := gen
	post.set_shader_parameter("prism", 0.0)  # the prism is in the finder, not in the picture
	photo.t0 = Time.get_ticks_msec()
	var tree := Engine.get_main_loop() as SceneTree
	t_exp = SHUTTERS[photo.sh]
	var t := t_exp
	var n := clampi(ceili(t * 60.0), 1, 16)  # shortcut: 8-bit averaging, so at most 16 frames; use_hdr_2d would allow more
	var am: ShaderMaterial = acc_rect.material
	for k in n:
		while (Time.get_ticks_msec() - photo.t0) / 1000.0 < t * k / n:
			await tree.process_frame
			if me != gen: return null
		am.set_shader_parameter("alpha", 1.0 / (k + 1))
		acc.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS if k == 0 else SubViewport.CLEAR_MODE_NEVER
		acc.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if me != gen: return null
	var img := acc.get_texture().get_image()  # null without a renderer (headless): no picture, as when cancelled
	if img: img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	_close()
	return img


func cancel() -> void:  # the walk ends or the place changes with the shutter open: no picture, the camera is free again
	if not photo.busy: return
	gen += 1
	_close()


func _close() -> void:
	photo.busy = false
	post.set_shader_parameter("prism", 1.0 if photo.body == 1 and photo.on else 0.0)


func hand_drift() -> Vector3:  # the hand drifts while the shutter is open, ~8 mrad a second; a tripod does not
	if not photo.busy or photo.tripod: return Vector3.ZERO
	var el: float = minf((Time.get_ticks_msec() - photo.t0) / 1000.0, t_exp)  # never more than the exposure, however slow the frames
	return Vector3(sin(el * 2.3 + 1.0), sin(el * 3.1), 0) * .008 * el
