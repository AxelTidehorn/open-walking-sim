class_name Signs
# Lit shop signs (build 50, Experiment). Letters are strokes, not pictures, so one alphabet gives fat round 70s lettering, 80s neon tubes, slanted 90s capitals on a
# white box and the free-standing lit letters of the 00s. Which decade a shop has comes from a hash of where it stands. A name is written out in our lettering:
# no logotypes. Everything here is class NEON: painted plastic by day, lit when the street lamps are (world.gdshader); the vertex alpha says how it burns.
const TUBE := 1.0
const BOX := .8  # plexiglass lit from behind
const CEILING := .6  # a painted ceiling, white by day, that takes the colour of the lamps in it
const FAULTY := .4  # a tube that flickers
const CHASE := .2  # bulbs that run round a cinema's board
const DULL := 0.0  # not lit at all

# Points on a grid, two characters each: x, then y in hexadecimal; the baseline is y 2, small letters reach 6, capitals 8. "!" keeps the corners sharp.
const GLYPHS := {
	"A": ["!022842", "1434"], "B": ["0208", "08383505", "05454202"], "C": ["48080242"], "D": ["0208", "08484202"], "E": ["48080242", "0535"], "F": ["480802", "0535"],
	"G": ["480802424525"], "H": ["0802", "4842", "0545"], "I": ["0802"], "J": ["38320204"], "K": ["0802", "!480542"], "L": ["080242"], "M": ["!0208254842"], "N": ["!02084248"],
	"O": ["0802424808"], "P": ["0208", "08484505"], "Q": ["0802424808", "!2451"], "R": ["0208", "08484505", "!2542"], "S": ["480805454202"], "T": ["0848", "2822"], "U": ["08024248"],
	"V": ["!082248"], "W": ["!0812263248"], "X": ["!0842", "!0248"], "Y": ["!082548", "2522"], "Z": ["!08480242"],
	"Å": ["!022842", "1434", "1B19393B1B"], "Ä": ["!022842", "1434", "0A0A", "4A4A"], "Ö": ["0802424808", "1A1A", "3A3A"], "É": ["48080242", "0535", "!193B"],
	"a": ["0602323606", "3632"], "b": ["0802", "06363202"], "c": ["36060232"], "d": ["36060232", "3832"], "e": ["043436060232"], "f": ["381812", "0636"], "g": ["36060232", "363000"],
	"h": ["0802", "063632"], "i": ["0602", "0808"], "j": ["161000", "1818"], "k": ["0802", "!360432"], "l": ["0802"], "m": ["0602", "062622", "264642"], "n": ["0602", "063632"],
	"o": ["0602323606"], "p": ["0600", "06363202"], "q": ["3630", "36060232"], "r": ["0602", "030626"], "s": ["360604343202"], "t": ["181232", "0636"], "u": ["060232", "3632"],
	"v": ["!062246"], "w": ["!0612253246"], "x": ["!0632", "!0236"], "y": ["060232", "363000"], "z": ["!06360232"],
	"å": ["0602323606", "3632", "1A18282A1A"], "ä": ["0602323606", "3632", "0808", "3838"], "ö": ["0602323606", "0808", "3838"], "é": ["043436060232", "!182A"],
	"0": ["0802424808"], "1": ["!162822"], "2": ["084845050242"], "3": ["08484202", "1545"], "4": ["!32380444"], "5": ["480805454202"], "6": ["480802424505"], "7": ["!084812"], "8": ["0802424808", "0545"],
	"9": ["450508484202"], "&": ["!421718383704023244"], "-": ["0535"], ".": ["0202"], ",": ["0301"], "'": ["0807"], "!": ["0804", "0202"], "/": ["!0248"], "+": ["0535", "2723"]}
# what a trade hangs out, on a grid of 8 x 8 (y 0 at the bottom)
const ICONS := {
	cross = ["!32353505083838"], scissors = ["!2A63", "!6A23", "2305030105250323", "6385838165"], cup = ["1822626818", "68787464", "393B", "595B"],
	flower = ["3638585636", "3858595A3A3938", "4642", "!446544"], fork = ["2A22", "1A18383A", "6A62", "6A787666"], camera = ["0803838808", "3436565434", "283A5A68"], film = ["0A02828A0A", "2A22", "6A62", "2666"]}
const WORDS := {scissors = ["salong", "frisör", "barber", "hår", "klipp", "studio k"], flower = ["blom", "florist"], cup = ["kondit", "café", "cafe", "bageri", "fika"], camera = ["foto"], fork = ["grill", "pizz", "krog", "thai", "restaurang", "trattoria"]}

const SEVENTIES := [["#6a2c10", "#ffb03a", "#f07020", "#ffe6b0"], ["#e86414", "#fff0c8", "#ffc030", "#7a2c10"], ["#f0a818", "#5a2408", "#e05a18", "#fff0c8"], ["#5e6e1e", "#fff0c0", "#f0a020", "#c8501a"], ["#a82a1a", "#ffe8b8", "#ff9a28", "#ffd060"]]
const EIGHTIES := [["#ff2a7a", "#22d8ff"], ["#28e0ff", "#ff3a9a"], ["#ff5a1e", "#ffd23a"], ["#ff3030", "#fff0d0"], ["#a050ff", "#38f0c0"], ["#3cff8a", "#ff4a9a"]]
const NINETIES := [["#0a4ab0", "#18b8b0", "#ffc81e"], ["#c01838", "#1a3a8a", "#f0a01e"], ["#0a8a80", "#e83a7a", "#6a3ab0"], ["#5a2a9a", "#f07a1a", "#18b0a0"], ["#148a3a", "#f0c01a", "#0a4a8a"]]
const NOUGHTIES := ["#fff6e4", "#ff2e22", "#2a86ff", "#35d060", "#ff7a18", "#fff6e4"]


# ---------- drawing ----------
static func _pt(s: String, i: int) -> Vector2: return Vector2(s[i].hex_to_int(), s[i + 1].hex_to_int() - 2)


static func _path(s: String, round_: float) -> PackedVector2Array:  # one stroke, its corners rounded
	if s[0] == "!": s = s.substr(1); round_ *= .12
	var p := PackedVector2Array()
	for i in range(0, s.length() - 1, 2): p.append(_pt(s, i))
	var closed := p.size() > 3 and p[0] == p[-1]
	if p.size() < 3 or round_ <= 0.0: return p
	var o := PackedVector2Array()
	if not closed: o.append(p[0])
	for i in range(0 if closed else 1, p.size() - 1):
		var a := p[i - 1] if i > 0 else p[p.size() - 2]
		var b := p[i]
		var c := p[i + 1]
		var u := (a - b).limit_length(minf(round_, a.distance_to(b) * .5))
		var v := (c - b).limit_length(minf(round_, c.distance_to(b) * .5))
		for t: float in [0.0, .35, .65, 1.0]: o.append((b + u).lerp(b, t).lerp(b.lerp(b + v, t), t))
	o.append(o[0] if closed else p[-1])
	return o


static func ribbon(p: PackedVector2Array, hw: float, z := 0.0, flat := false) -> PackedVector3Array:  # a line drawn hw wide each side, facing +z; its ends round, or cut square
	var o := PackedVector3Array()
	var q := PackedVector2Array()
	for v in p: if q.is_empty() or q[-1].distance_to(v) > 1e-4: q.append(v)
	if q.size() == 1: return _fan(_disc(q[0], hw * 1.15), z)
	var closed := q[0].distance_to(q[-1]) < 1e-3
	var side := PackedVector2Array()
	for i in q.size():
		var d0 := (q[i] - q[i - 1]).normalized() if i > 0 else ((q[-1] - q[-2]).normalized() if closed else (q[1] - q[0]).normalized())
		var d1 := (q[i + 1] - q[i]).normalized() if i < q.size() - 1 else ((q[1] - q[0]).normalized() if closed else d0)
		var n := (d0.orthogonal() + d1.orthogonal()).normalized()
		side.append(n * hw / maxf(n.dot(d0.orthogonal()), .5))
	for i in q.size() - 1: _quad(o, q[i] - side[i], q[i + 1] - side[i + 1], q[i + 1] + side[i + 1], q[i] + side[i], z)
	if not closed and not flat:
		for e in [[q[0], (q[0] - q[1]).normalized()], [q[-1], (q[-1] - q[-2]).normalized()]]:
			var n: Vector2 = e[1].orthogonal()
			o.append_array(_fan(PackedVector2Array([e[0] + n * hw, e[0] + (n + e[1]) * hw * .72, e[0] + e[1] * hw, e[0] + (e[1] - n) * hw * .72, e[0] - n * hw]), z))
	return o


static func _quad(o: PackedVector3Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2, z: float) -> void:
	for t in [[a, b, c], [a, c, d]]: _tri(o, t[0], t[1], t[2], z)


static func _tri(o: PackedVector3Array, a: Vector2, b: Vector2, c: Vector2, z: float) -> void:  # always wound to face +z
	if (b - a).cross(c - a) < 0.0: var s := b; b = c; c = s
	for v: Vector2 in [a, b, c]: o.append(Vector3(v.x, v.y, z))


static func _fan(p: PackedVector2Array, z: float) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in range(1, p.size() - 1): _tri(o, p[0], p[i], p[i + 1], z)
	return o


static func _disc(c: Vector2, r: float, n := 8) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n: o.append(c + Vector2.from_angle(TAU * i / n) * r)
	return o


static func _outline(w: float, h: float, r: float, inset := 0.0) -> PackedVector2Array:  # a rounded rectangle standing on y = 0, centred on x = 0, closed
	var o := PackedVector2Array()
	r = minf(r, minf(w, h) / 2) - inset
	for k in 4:
		var c := Vector2((w / 2 - inset - r) * (1 if k in [0, 3] else -1), h / 2 + (h / 2 - inset - r) * (1 if k < 2 else -1))
		for j in 4 if r > .01 else 1: o.append(c + Vector2.from_angle(PI / 2 * (k + j / 3.0)) * maxf(r, 0.0))
	o.append(o[0])
	return o


static func text_width(s: String, wide: float) -> float:  # in grid units, with the letters' own width and the room between them
	var x := 0.0
	for c in s: x += _adv(c, wide)
	return maxf(x - wide, .1)


static func _adv(c: String, wide: float) -> float:
	if not GLYPHS.has(c): return 2.0 + wide * .4
	var m := 0
	for g: String in GLYPHS[c]: for i in range(1 if g[0] == "!" else 0, g.length() - 1, 2): m = maxi(m, g[i].hex_to_int())
	return m + wide


# One line of lettering, centred on x = 0 with its baseline on y0; px: the size of a grid unit in metres
static func text(s: String, y0: float, px: float, hw: float, z: float, round_: float, slant := 0.0, off := Vector2.ZERO, wide := 0.0) -> PackedVector3Array:
	if wide == 0.0: wide = hw * 2 + .75
	var o := PackedVector3Array()
	var x := -text_width(s, wide) / 2
	for c in s:
		for g: String in GLYPHS.get(c, []):
			var p := _path(g, round_)
			for i in p.size(): p[i] = Vector2((p[i].x + x + p[i].y * slant - 3.0 * slant) * px, p[i].y * px + y0) + off
			o.append_array(ribbon(p, hw * px, z))
		x += _adv(c, wide)
	return o


static func icon(kind: String, r: float, hw: float, z: float, round_ := .8) -> PackedVector3Array:  # centred on the origin, r half its size
	var o := PackedVector3Array()
	for g: String in ICONS[kind]:
		var p := _path(g, round_)
		for i in p.size(): p[i] = (p[i] + Vector2(-4, -2)) * r / 4.0
		o.append_array(ribbon(p, hw, z))
	return o


static func _board(w: float, h: float, r: float, d: float, col: Color, burn: float) -> Array:  # a box on the wall: its face, and a darker frame round it that never burns
	var f := _outline(w, h, r)
	var rim := PackedVector3Array()
	for i in f.size() - 1:
		var a := Vector3(f[i].x, f[i].y, d)
		var b := Vector3(f[i + 1].x, f[i + 1].y, d)
		var a0 := Vector3(a.x, a.y, 0)
		var b0 := Vector3(b.x, b.y, 0)
		rim.append_array([a, a0, b0, a, b0, b])
	return [[Color(col, burn), _fan(f, d)], [Color(col.darkened(.65), DULL), rim]]


# ---------- the signs ----------
static func trade(kind: String, name: String) -> String:  # the icon a shop hangs out, or "" for its initial
	if kind == "pharmacy": return "cross"
	if kind == "cinema": return "film"
	var n := name.to_lower()
	for k in WORDS: if WORDS[k].any(func(w: String) -> bool: return n.contains(w)): return k
	return "fork" if kind == "restaurant" else ""


# A shop's name on its front, back on z = 0, bottom on y = 0, centred on x = 0. h: 0..1, its own number; chain: a colour it must have, or "".
# -> {parts = [[colour, triangles]], w, h, light = the colour it throws on the street}
static func shop(name: String, kind: String, max_w: float, h: float, chain := "") -> Dictionary:
	var style := int(h * 4.0) if chain == "" else 2 + int(h * 2.0)
	if kind == "cinema": style = 1
	var v := int(h * 97.0)
	var lines := [name]
	var low := style == 0 or (style == 1 and v % 3 == 0) or (style == 3 and v % 2 == 0)
	if not low: lines = [name.to_upper()]
	var hw: float = [.62, .3, .58, .5][style]
	var wide := hw * 2 + .75
	var size: float = [.4, .5, .42, .5][style] * (1.55 if max_w > 20.0 else 1.0) / 6.0  # a grid unit: a capital is six
	if text_width(lines[0], wide) * size > max_w * .8 and name.contains(" "):  # two lines, split at the space nearest the middle
		var t: String = lines[0]
		var best := -1
		for i in t.length(): if t[i] == " " and (best < 0 or absi(i - t.length() / 2) < absi(best - t.length() / 2)): best = i
		lines = [t.substr(0, best), t.substr(best + 1)]
	var tw: float = lines.map(func(l: String) -> float: return text_width(l, wide)).max()
	var slashes := 1.6 * (10.5 * lines.size() + 1.5) if style == 2 else 0.0  # the room its slashes take
	var px := minf(size, max_w / (tw + 4.0 + slashes))
	var row := 10.5 * px
	var H := row * lines.size() + 1.5 * px
	var W := tw * px + 4.0 * px
	var out := {parts = [], light = Color.WHITE}
	var put := func(col: Color, burn: float, tris: PackedVector3Array) -> void: out.parts.append([Color(col, burn), tris])
	var write := func(col: Color, burn: float, z: float, r: float, slant := 0.0, off := Vector2.ZERO, fat := 0.0) -> void:
		for i in lines.size(): put.call(col, burn, text(lines[i], H - (i + 1) * row + (.8 if RegEx.create_from_string("[ÅÄÖÉ]").search(lines[i]) else 1.6) * px, px, hw + fat, z, r, slant, off, wide))
	match style:
		0:  # the 70s: fat round small letters on orange and brown, three stripes that turn up at the end
			var c: Array = SEVENTIES[v % SEVENTIES.size()].map(func(x: String) -> Color: return Color(x))
			var room := minf(max_w - W, 1.7 * H)
			var left := maxf(room, 0.0) / 2 if room > .7 * H else 0.0
			out.parts.append_array(_board(W + left * 2, H, H * .3, .16, c[0], BOX))
			write.call(c[1], BOX, .17, 1.9, 0.0, Vector2(-left, 0))
			if left > 0.0:
				for k in 3:
					var x0 := W / 2 - left + .3 * px
					var x1 := W / 2 + left - H * .3 - k * H * .13
					var y := H * (.2 + .13 * k)
					var bend := PackedVector2Array([Vector2(x0, y), Vector2(x1 - .1, y), Vector2(x1 - .03, y + .03), Vector2(x1, y + .1), Vector2(x1, H * .985)])
					put.call(c[[2, 3, 1][k]], BOX, ribbon(bend, H * .05, .17, true))
				W += left * 2
			out.light = c[0].lerp(c[2], .6)
		1:  # the 80s: glass tubes on a dark board
			var c: Array = EIGHTIES[v % EIGHTIES.size()].map(func(x: String) -> Color: return Color(x))
			out.parts.append_array(_board(W, H, .06 if v % 2 else H * .5, .1, Color("#14121c"), DULL))
			var slant := .22 if not low else .3
			write.call(c[0], FAULTY if v % 11 == 0 else TUBE, .16, 1.9 if low else .9, slant)
			if kind == "cinema":  # bulbs all round
				var f := _outline(W, H, H * .5, .04)
				for i in f.size() - 1:
					var n := maxi(1, roundi(f[i].distance_to(f[i + 1]) / .16))
					for k in n: put.call(Color("#ffd88a"), CHASE, _fan(_disc(f[i].lerp(f[i + 1], float(k) / n), .035, 6), .15))
			else:
				put.call(c[1], TUBE, ribbon(_outline(W, H, .06 if v % 2 else H * .5, .06), .014, .15))
				if v % 3 != 1: put.call(c[1], TUBE, ribbon(PackedVector2Array([Vector2(-W * .36, .95 * px), Vector2(W * .36, .95 * px)]), .014, .15))
			out.light = c[0].lerp(c[1], .25)
		2:  # the 90s: slanted capitals with a shadow on a white box, a slash of colour behind
			var c: Array = NINETIES[v % NINETIES.size()].map(func(x: String) -> Color: return Color(x))
			var bg := Color("#fff8ea")
			var ink: Color = c[0]
			if chain != "":
				bg = Color(chain)
				ink = Color("#1c1e20") if bg.get_luminance() > .45 else Color("#fff8ea")
				c = [ink, bg.lightened(.25), bg.darkened(.35)]
			W += slashes * px
			out.parts.append_array(_board(W, H, .05, .16, bg, BOX))
			for k in 2:  # two slashes at the left end
				var x := -W / 2 + H * (.16 + .34 * k)
				put.call(c[1 + k], BOX, _fan(PackedVector2Array([Vector2(x, 0.012), Vector2(x + H * .22, 0.012), Vector2(x + H * .52, H - .012), Vector2(x + H * .3, H - .012)]), .165))
			var off := Vector2(H * .42, 0)
			write.call(bg.darkened(.28), BOX, .17, 1.2, .2, off + Vector2(.45, -.45) * px)
			write.call(ink, BOX, .18, 1.2, .2, off)
			out.light = bg.lerp(c[1], .35)
		3:  # the 00s: each letter a lit box of its own on a rail
			var ink := Color(NOUGHTIES[v % NOUGHTIES.size()])
			if chain != "": ink = Color(chain).lightened(.12) if Color(chain).get_luminance() > .12 else Color("#fff6e4")
			put.call(Color("#2a2c30"), DULL, MeshKit.box(-W / 2, W / 2, H * .3, H * .3 + .05, 0, .05))
			write.call(Color("#1a1c20"), DULL, .1, 1.5, 0.0, Vector2.ZERO, .22)
			write.call(ink, BOX, .14, 1.5)
			out.light = ink
	out.w = W
	out.h = H
	return out


# What hangs out from the wall: a lit disc or a square, the same on both sides. x = 0 is the wall, it reaches out along +x; its middle at y = 0
static func blade(icon_name: String, letter: String, h: float, col: Color) -> Dictionary:
	var r := .42
	var parts := []
	var disc := h < .6
	var tube := icon_name != "" and h > .3
	var face := Color("#14121c") if tube else Color("#fff8ea")
	var c := Vector2(.25 + r, -r)  # _outline stands on y = 0
	for s: float in [1.0, -1.0]:
		var T := Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3(c.x, 0, 0))
		var f := _outline(r * 2, r * 2, r if disc else .08)
		for i in f.size(): f[i].y -= r
		parts.append([Color(face, DULL if tube else BOX), MeshKit.xf(_fan(f, .07), T)])
		parts.append([Color(col, TUBE if tube else BOX), MeshKit.xf(ribbon(f, .02), T.translated_local(Vector3(0, 0, .085)))])
		var ink := icon(icon_name, r * .62, .024 if tube else .05, .08) if icon_name != "" else text(letter, -r * .5, r / 6.0, .7, .08, 1.4)
		parts.append([Color(col, TUBE if tube else BOX), MeshKit.xf(ink, T)])
		if s > 0:
			for i in f.size() - 1:  # the rim
				var a := f[i] + Vector2(c.x, 0)
				var b := f[i + 1] + Vector2(c.x, 0)
				parts.append([Color(Color("#2a2c30"), DULL), PackedVector3Array([Vector3(a.x, a.y, .07), Vector3(a.x, a.y, -.07), Vector3(b.x, b.y, -.07), Vector3(a.x, a.y, .07), Vector3(b.x, b.y, -.07), Vector3(b.x, b.y, .07)])])
	parts.append([Color(Color("#2a2c30"), DULL), MeshKit.box(0, .3, -.03, .03, -.03, .03)])
	return {parts = parts, light = col}


# A pylon by the road, 0 on the ground, its faces along z both ways. rows: [[label, figures]]: a petrol station's prices, or none
static func pylon(name: String, col: Color, rows: Array, H: float) -> Array:
	var parts := []
	var w := 1.15  # half
	var add := func(c: Color, burn: float, t: PackedVector3Array) -> void: parts.append([Color(c, burn), t])
	for x: float in [-1.0, 1.0]: add.call(Color("#9aa0a4"), DULL, MeshKit.box(x * w - .07, x * w + .07, 0, H, -.09, .09))
	var cap := H - 1.5
	add.call(col.darkened(.5), DULL, MeshKit.box(-w, w, cap - rows.size() * .62 - .08, H, -.13, .13))
	var ink := Color("#1c1e20") if col.get_luminance() > .45 else Color("#fff8ea")
	var words := name.to_upper().split(" ", false)
	var first: String = words[0]
	if first.length() < 3 and words.size() > 1: first += " " + words[1]
	var px := minf(.62 / 6.0, (w * 2 - .3) / (text_width(first, 2.0) + .8))
	for s in 2:
		var T := Transform3D(Basis(Vector3.UP, PI * s), Vector3.ZERO)
		var face := func(c: Color, burn: float, t: PackedVector3Array) -> void: add.call(c, burn, MeshKit.xf(t, T))
		var plate := func(x0: float, x1: float, y0: float, y1: float, z: float) -> PackedVector3Array: return _fan(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), z)
		face.call(col, BOX, plate.call(-w + .07, w - .07, cap + .05, H - .05, .14))
		face.call(ink, BOX, text(first, cap + .55, px, .62, .15, 1.4, .1))
		for k in 3: face.call([Color("#fff8ea"), col.lightened(.35), col.darkened(.3)][k], BOX, plate.call(-w + .07, w - .07, cap + .13 + k * .09, cap + .19 + k * .09, .15))
		for k in rows.size():
			var y := cap - (k + 1) * .62
			face.call(Color("#fff8ea"), BOX, plate.call(-w + .07, -.12, y + .04, y + .58, .14))
			face.call(Color("#0c0c10"), DULL, plate.call(-.1, w - .07, y + .04, y + .58, .14))
			face.call(Color("#1c2a5a"), BOX, text(rows[k][0], y + .17, minf(.28 / 6.0, .8 / text_width(rows[k][0], 2.0)), .6, .15, 1.0, 0.0, Vector2(-w + .55, 0)))
			face.call(Color("#ffa01e"), TUBE, text(rows[k][1], y + .13, .36 / 6.0, .42, .15, .7, 0.0, Vector2(.5, 0)))
	return parts


static func prices(h: float) -> Array:  # kronor a litre, as in the 00s; our guess of a level, the same at a station every time
	var a := 11.29 + int(h * 60.0) / 100.0
	return [["95", ("%.2f" % a).replace(".", ",")], ["98", ("%.2f" % (a + .5)).replace(".", ",")], ["DIESEL", ("%.2f" % (a - .74)).replace(".", ",")]]


# How a station glows: [the band's foot, its top, the strip under it]. After film pictures of filling stations at night
const GLOWS := [["#ffd428", "#e0560c", "#f02a18"], ["#a8f020", "#3c9a10", "#1c62c8"], ["#ff5a28", "#8a1010", "#fff0d8"], ["#38c8ff", "#0c3a9a", "#ff4a20"]]
const TUBES := ["#8cffd0", "#48dcf0", "#ffe6a8", "#b8dcff", "#98ff9c", "#ffb468"]  # the lamps under the roof, no two makes of tube alike: mint, cyan, warm white, cold white, green, tungsten


static func glow_of(col: Color, h: float) -> Array:  # the band nearest the station's own colour, and the light under its roof
	var best: Array = GLOWS[0]
	for g in GLOWS: if _far(col, Color(g[0]).lerp(Color(g[1]), .5)) < _far(col, Color(best[0]).lerp(Color(best[1]), .5)): best = g
	return (best + [TUBES[int(h * TUBES.size())]]).map(func(x: String) -> Color: return Color(x))


static func _far(a: Color, b: Color) -> float: return minf(absf(a.h - b.h), 1.0 - absf(a.h - b.h))


# The roof over the pumps: a band of light round its edge, lamps in a pale ceiling, the station's name on a dark plate that stands up over the edge. Two raised
# islands with two pumps each, hoops at their ends and number flags on the pillars. Origin on the forecourt, x along the roof
const LAMPS := [Vector2(-4.2, -2.1), Vector2(-4.2, 2.1), Vector2(-1.4, 0.0), Vector2(1.4, 0.0), Vector2(4.2, -2.1), Vector2(4.2, 2.1), Vector2(-1.4, -2.5), Vector2(1.4, 2.5)]
static func canopy(name: String, col: Color, h: float) -> Array:
	var parts := []
	var add := func(c: Color, burn: float, t: PackedVector3Array) -> void: parts.append([Color(c, burn), t])
	var glow := glow_of(col, h)
	var white := Color("#e8e6de")
	var dark := Color("#1a1c22")
	add.call(dark, DULL, MeshKit.box(-6.0, 6.0, 4.66, 5.62, -3.5, 3.5))
	add.call(glow[3].darkened(.6), CEILING, MeshKit.box(-5.9, 5.9, 4.63, 4.66, -3.4, 3.4))
	for x in range(-5, 6): add.call(glow[3].darkened(.7), CEILING, MeshKit.box(x - .02, x + .02, 4.62, 4.63, -3.4, 3.4))  # the ceiling's sheets
	var words := name.to_upper().split(" ", false)
	var label: String = words[0] if words[0].length() > 2 or words.size() < 2 else words[0] + " " + words[1]
	var at := -3.6 if h < .6 else 0.0
	for s in 4:
		var long := s % 2 == 0
		var half := 6.04 if long else 3.54
		var T := Transform3D(Basis(Vector3.UP, PI / 2 * s), Vector3.ZERO)
		var z := 3.54 if long else 6.04
		var plate := func(x0: float, x1: float, y0: float, y1: float, zz: float) -> PackedVector3Array: return MeshKit.xf(_fan(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), zz), T)
		add.call(glow[2], TUBE, plate.call(-half, half, 4.64, 4.82, z))
		for k in 6: add.call(glow[0].lerp(glow[1], pow(k / 5.0, 1.3)).darkened(k * .06), BOX, plate.call(-half, half, 4.84 + k * .1, 4.945 + k * .1, z))  # a tube at its foot lights the band from below
		if long:
			var px := .42 / 6.0
			var w := text_width(label, 2.1) * px + .5
			add.call(dark, DULL, MeshKit.xf(MeshKit.box(at - w / 2, at + w / 2, 4.6, 5.9, z - .1, z + .08), T))
			add.call(Color("#fff4dc"), TUBE, MeshKit.xf(text(label, 5.05, px, .6, z + .1, 1.4, .12, Vector2(at, 0)), T))
			add.call(glow[0], TUBE, plate.call(at - w / 2 + .12, at + w / 2 - .12, 4.8, 4.85, z + .1))
	for l: Vector2 in LAMPS: add.call(Color("#f4fff8"), TUBE, MeshKit.box(l.x - .3, l.x + .3, 4.57, 4.62, l.y - .18, l.y + .18))
	var number := 0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x := sx * 5.2
			var z := sz * 2.8
			add.call(white, DULL, MeshKit.box(x - .2, x + .2, 0, 4.63, z - .2, z + .2))
			add.call(Color("#3a3e42"), DULL, MeshKit.box(x - .22, x + .22, 0, .3, z - .22, z + .22))
	for sz: float in [-1.0, 1.0]:
		var z := sz * 1.4
		add.call(Color("#b4b2aa"), DULL, MeshKit.box(-2.1, 2.1, .08, .24, z - .42, z + .42))
		for x: float in [-1.95, 1.95]:  # a steel hoop at each end keeps bumpers off the pumps
			for y: Vector3 in [Vector3(0, 0, -.3), Vector3(0, 0, .3)]: add.call(white, DULL, MeshKit.bar(Vector3(x, .2, z + y.z), Vector3(x, .85, z + y.z), .08))
			add.call(white, DULL, MeshKit.bar(Vector3(x, .85, z - .3), Vector3(x, 1.0, z - .15), .08))
			add.call(white, DULL, MeshKit.bar(Vector3(x, 1.0, z - .15), Vector3(x, 1.0, z + .15), .08))
			add.call(white, DULL, MeshKit.bar(Vector3(x, 1.0, z + .15), Vector3(x, .85, z + .3), .08))
		for x: float in [-.9, .9]:
			number += 1
			add.call(white, DULL, MeshKit.box(x - .38, x + .38, .24, 1.75, z - .24, z + .24))
			add.call(glow[0], DULL, MeshKit.box(x - .39, x + .39, .24, .72, z - .25, z + .25))
			add.call(glow[2], DULL, MeshKit.box(x - .395, x + .395, .72, .8, z - .255, z + .255))
			add.call(glow[2], BOX, MeshKit.box(x - .5, x + .5, 1.75, 2.05, z - .28, z + .28))
			for s: float in [-1.0, 1.0]:
				var F := Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3(x, 0, z))
				add.call(Color("#ffe04a"), BOX, MeshKit.xf(MeshKit.box(.16, .48, 1.77, 2.03, .28, .29), F))
				add.call(dark, DULL, MeshKit.xf(text(str(number), 1.81, .18 / 6.0, .55, .295, 1.2, 0.0, Vector2(.32, 0)), F))
				add.call(Color("#fff8ea"), BOX, MeshKit.xf(MeshKit.box(-.42, .08, 1.86, 1.93, .28, .29), F))
				add.call(Color("#15181c"), DULL, MeshKit.xf(MeshKit.box(-.3, .3, 1.02, 1.64, .24, .255), F))
				add.call(Color("#c8f8e8"), BOX, MeshKit.xf(MeshKit.box(-.22, .22, 1.4, 1.58, .25, .265), F))
				for k in 3: add.call([Color("#ffe04a"), Color("#fff8ea"), glow[2]][k], BOX, MeshKit.xf(MeshKit.box(-.22 + k * .16, -.1 + k * .16, 1.12, 1.24, .25, .265), F))
				var hose := [Vector3(.4, 1.62, .12), Vector3(.6, 1.2, .2), Vector3(.62, .6, .24), Vector3(.52, .4, .24), Vector3(.44, .6, .2), Vector3(.43, 1.05, .16)]
				for i in 5: add.call(Color("#15181c"), DULL, MeshKit.xf(MeshKit.bar(hose[i], hose[i + 1], .04), F))
				add.call(Color("#1a8a3a") if s > 0 else Color("#c82018"), DULL, MeshKit.xf(MeshKit.box(.38, .48, 1.0, 1.26, .12, .2), F))
			var sx := signf(x)  # its number again, a flag on the pillar over it
			for s: float in [-1.0, 1.0]:
				var F := Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3(sx * 5.2, 0, sz * 2.8))
				var side := .42 if s * sz < 0 else -.42
				add.call(Color("#ffe04a"), BOX, MeshKit.xf(MeshKit.box(side - .2, side + .2, 2.7, 3.06, -.02, .02), F))
				add.call(dark, DULL, MeshKit.xf(text(str(number), 2.77, .22 / 6.0, .55, .025, 1.2, 0.0, Vector2(side, 0)), F))
	return parts
