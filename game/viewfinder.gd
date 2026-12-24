# The eyepiece: black surround, rounded window, focus points and a segmented LCD strip with the light meter.
# Draws `photo` and `state` (dictionaries owned by main.gd, shared by reference); it owns no game state.
class_name Viewfinder
extends Control

var photo: Dictionary
var state: Dictionary


func _init(photo_: Dictionary, state_: Dictionary) -> void:
	photo = photo_
	state = state_
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func frame_rect(k := -1.0) -> Rect2:  # the 3:2 picture in the viewfinder, with the LCD strip under it; k: how far the camera is raised (default: now)
	if k < 0.0: k = photo.eye
	var ws := get_viewport().get_visible_rect().size
	var h := minf(ws.y * .8, ws.x * .92 / 1.5)
	var r := Rect2((ws.x - h * 1.5) / 2, (ws.y - h * 1.1) / 2, h * 1.5, h)
	return Rect2(Vector2.ZERO.lerp(r.position, k), ws.lerp(r.size, k))


func _draw() -> void:  # the eyepiece: black surround, rounded window, focus points, LCD strip with the light meter
	if photo.eye <= 0.0: return
	var ws := size
	var fr := frame_rect()
	var k: float = photo.eye
	var black := Color(0, 0, 0, k)
	draw_rect(Rect2(0, 0, ws.x, fr.position.y), black)
	draw_rect(Rect2(0, fr.end.y, ws.x, ws.y - fr.end.y), black)
	draw_rect(Rect2(0, fr.position.y, fr.position.x, fr.size.y), black)
	draw_rect(Rect2(fr.end.x, fr.position.y, ws.x - fr.end.x, fr.size.y), black)
	var sb := StyleBoxFlat.new()  # rounded corners of the eyepiece window
	sb.draw_center = false
	sb.bg_color = black
	sb.border_color = black
	sb.set_border_width_all(20)
	sb.set_corner_radius_all(34)
	sb.anti_aliasing = true
	draw_style_box(sb, fr.grow(19))
	if k >= 1.0: _dust(fr, 1.0 if photo.body == 1 else .3)  # the old finder is dustier
	if k < 1.0 or not state.hud: return
	var lf: float = PhotoCamera.CAM_LENSES[photo.lens].f
	if photo.body == 2 and lf > PhotoCamera.RF_FINDER_F:  # rangefinder framelines: what the lens takes, inside the wider window
		var s: Vector2 = fr.size * PhotoCamera.RF_FINDER_F / lf
		draw_rect(Rect2(fr.get_center() - s / 2, s), Color(1, .97, .88, .85), false, 1.5)
	for i in PhotoCamera.AF_POINTS.size() if photo.body == 0 else 0:  # the focus points; the chosen one lit, red while the shutter is open
		var a: Vector2 = fr.position + PhotoCamera.AF_POINTS[i] * fr.size
		var on: bool = i == photo.afp and photo.af
		var col := Color(1, .25, .2, .95) if on and photo.busy else Color(.5, 1, .45, .95) if on else Color(1, 1, 1, .35)
		draw_rect(Rect2(a - Vector2(9, 7), Vector2(18, 14)), col, false, 2.0 if on else 1.0)
	var h := fr.size.y * .06  # digit height
	var y := fr.end.y + fr.size.y * .03
	var x := fr.position.x + h * .6
	var t: float = PhotoCamera.SHUTTERS[photo.sh]
	x += seg_text(Vector2(x, y), h, str(roundi(1.0 / t)) if t < .45 else str(t), 4) + h * .1
	lcd_icon(Vector2(x, y), h, "\"", t >= .45)
	x += h * .8
	lcd_icon(Vector2(x, y + h * .62), h, "F", true)
	x += h * .45
	x += seg_text(Vector2(x, y), h, "%.1f" % PhotoCamera.APERTURES[photo.ap] if PhotoCamera.APERTURES[photo.ap] < 10 else str(int(PhotoCamera.APERTURES[photo.ap])), 2) + h * .8
	lcd_icon(Vector2(x, y + h * .62), h, "ISO", true)
	x += h * 1.1
	x += seg_text(Vector2(x, y), h, str(PhotoCamera.ISOS[photo.iso]), 4) + h * .8
	lcd_icon(Vector2(x, y), h, "A", photo.auto)
	lcd_icon(Vector2(x, y + h * .55), h, "M", not photo.auto)
	x += h * 1.2
	var mx := x  # light meter: -2 .. +2 in thirds, a bar of segments from the centre to where the exposure lies
	var mw := fr.size.x * .2
	var my := y + h * .55
	var stops := log(photo.expo) / log(2.0)
	lcd_icon(Vector2(mx - h * .35, y + h * .1), h, "−", true)
	lcd_icon(Vector2(mx + mw + h * .1, y + h * .1), h, "+", true)
	for i in 13:
		var tx := mx + mw * i / 12.0
		draw_rect(Rect2(tx - 1, my - (h * .32 if i % 3 == 0 else h * .16), 2, h * .32 if i % 3 == 0 else h * .16), LCD_ON)
		if i == 6: continue
		var lit := (i > 6 and stops >= (i - 6) / 3.0 - .17) or (i < 6 and stops <= (i - 6) / 3.0 + .17)
		draw_rect(Rect2(tx - mw / 30.0, my + h * .12, mw / 15.0, h * .2), LCD_ON if lit else LCD_OFF)
	lcd_icon(Vector2(mx - h * .55, my + h * .02), h, "◀", stops < -2.1)
	lcd_icon(Vector2(mx + mw + h * .3, my + h * .02), h, "▶", stops > 2.1)
	var rx := fr.end.x - h * 4.2
	lcd_icon(Vector2(rx, y), h, "AF", photo.af)
	lcd_icon(Vector2(rx, y + h * .55), h, "MF", not photo.af)
	lcd_icon(Vector2(rx + h * .7, y + h * .25), h, "●", photo.af)
	seg_text(Vector2(rx + h * 1.2, y), h, ("%.1f" % photo.focus if photo.focus < 10 else str(roundi(photo.focus))) if not photo.af else "", 3)
	lcd_icon(Vector2(rx + h * 3.4, y + h * .62), h, "m", not photo.af)
	lcd_icon(Vector2(fr.end.x - h * 4.2, fr.end.y + fr.size.y * .1), h, "TID 1:1", photo.slow)
	lcd_icon(Vector2(fr.end.x - h * 6.8, fr.end.y + fr.size.y * .1), h, "STATIV", photo.tripod)
	lcd_icon(Vector2(fr.end.x - h * 9.2, fr.end.y + fr.size.y * .1), h, "KOMP" if photo.comp == 0 else "KOMP %s%.1f" % ["+" if photo.comp > 0 else "−", absi(photo.comp) / 3.0], photo.auto and photo.comp != 0)
	draw_string(ThemeDB.fallback_font, Vector2(fr.position.x + h * .6, fr.end.y + fr.size.y * .135), PhotoCamera.CAM_LENSES[photo.lens].name + "  ·  " + PhotoCamera.BODIES[photo.body], HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * .4), Color(LCD_ON, .82))


# dust and fibres on the focusing screen and the eyepiece glass: fixed in the finder, seen against the picture; the same every time
func _dust(fr: Rect2, amount: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var u := fr.size.y / 720.0
	for i in int(46 * amount):
		var c := fr.position + Vector2(rng.randf(), rng.randf()) * fr.size
		var r := (.5 + pow(rng.randf(), 3) * 3.0) * u
		var a := .1 + rng.randf() * .25
		draw_circle(c, r * 2.2, Color(.04, .04, .03, a * .25))  # out of focus: a soft halo round a darker core
		draw_circle(c, r, Color(.03, .03, .02, a))
	for i in roundi(5 * amount):  # fibres
		var p := fr.position + Vector2(rng.randf(), rng.randf()) * fr.size
		var pts := PackedVector2Array([p])
		var d := Vector2.from_angle(rng.randf() * TAU)
		for j in 6:
			d = d.rotated((rng.randf() - .5) * 1.1)
			p += d * (4.0 + rng.randf() * 7.0) * u
			pts.append(p)
		draw_polyline(pts, Color(.04, .04, .03, .45), maxf(1.0, u * 1.1), true)
	for i in 3 if amount >= 1.0 else 0:  # a thumbprint-like haze in one corner of the glass
		var c := fr.position + Vector2(rng.randf() * .25 + (.72 if i % 2 else .03), .78 + rng.randf() * .2) * fr.size
		draw_circle(c, 40.0 * u + rng.randf() * 30.0 * u, Color(1, 1, 1, .035))


# a segmented LCD: digits of seven slanted segments, the unlit ones faintly visible, as on a camera's top plate
const LCD_ON := Color("#e9bc78")
const LCD_OFF := Color(.91, .74, .47, .12)
const SEG := {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcfgd", "-": "g"}
const SEG_AT := {a = [0, 0, 1, 0], b = [1, 0, 1, .5], c = [1, .5, 1, 1], d = [0, 1, 1, 1], e = [0, .5, 0, 1], f = [0, 0, 0, .5], g = [0, .5, 1, .5]}


func seg_text(p: Vector2, h: float, t: String, cells: int) -> float:  # right-aligned in `cells` digit cells; returns the width
	var w := h * .55
	var cell := w + h * .22
	var ch := []  # [character, decimal point after it]
	for c in t:
		if c == "." and ch.size(): ch[-1][1] = true
		else: ch.append([c, false])
	var first := cells - ch.size()
	for k in cells:
		var o := p + Vector2(k * cell, 0)
		var c: Array = ch[k - first] if k >= first else [" ", false]
		for sname in "abcdefg": _seg(o, w, h, SEG_AT[sname], LCD_ON if SEG.get(c[0], "").contains(sname) else LCD_OFF)
		draw_rect(Rect2(o + Vector2(w + h * .06, h * .88), Vector2(h * .1, h * .1)), LCD_ON if c[1] else LCD_OFF)
	return cells * cell


func _seg(o: Vector2, w: float, h: float, s: Array, col: Color) -> void:
	var t := h * .12
	var a := o + Vector2(s[0] * w, s[1] * h)
	var b := o + Vector2(s[2] * w, s[3] * h)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * t / 2
	var g := t * .35
	var pts := PackedVector2Array([a + d * g, a + d * (g + t / 2) + n, b - d * (g + t / 2) + n, b - d * g, b - d * (g + t / 2) - n, a + d * (g + t / 2) - n])
	for i in pts.size(): pts[i].x += (o.y + h - pts[i].y) * .12  # italic slant
	draw_colored_polygon(pts, col)


func lcd_icon(p: Vector2, h: float, t: String, on: bool) -> void:  # a fixed printed segment: lit or faint
	draw_string(ThemeDB.fallback_font, p + Vector2(0, h * .38), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * .38), LCD_ON if on else LCD_OFF)
