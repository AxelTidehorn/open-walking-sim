class_name Signs
# Lit shop signs (build 50, new lettering and names in build 51, Experiment). Most are what hung over a Swedish small town's shops: a flat box lit from inside with
# vinyl letters on its face. A few are neon, a few free-standing lit letters. No real shop or chain is named: `name_of` gives a chain its stand-in, always the
# same, and any other shop a name after what it sells (D-033), which is how the 1960s signed
# their shops too: "Konditori", "Frisör". After pictures of Swedish towns, among them an inventory of the neon in Östersund (2012). Everything here is class NEON: painted plastic by day, lit when the street lamps are
# (world.gdshader); the vertex alpha says how it burns.
const TUBE := 1.0
const BOX := .8  # plexiglass lit from behind
const CEILING := .6  # a painted ceiling, white by day, that takes the colour of the lamps in it
const FAULTY := .4  # a tube that flickers
const CHASE := .2  # bulbs that run round a cinema's board
const DULL := 0.0  # not lit at all
# A shop's sign may go out late in the evening. Its hour, 0 (never) to 3 (the first), is taken off the vertex alpha in steps of SHUT_STEP (world.gdshader)
const SHUT_STEP := .02
const SHUTS := [22.5, 23.5, 25.0]  # when the first, the second and the third of them go
const OPENS := 6.0


static func shut(hour: float) -> int:  # how many of the hours have gone
	return SHUTS.filter(func(h: float) -> bool: return (hour if hour >= OPENS else hour + 24.0) >= h).size()


static func burns(late: int, shut_now: int) -> bool: return late + shut_now <= 3 or late == 0


static func late_of(h: float) -> int: return 0 if h < .4 else 1 + mini(int((h - .4) / .2), 2)


# The figures on pumps and price boards. Points on a grid, two characters each: x, then y in hexadecimal; the baseline is y 2, small letters reach 6, capitals 8. "!" keeps the corners sharp.
const GLYPHS := {
	"0": ["0802424808"], "1": ["!162822"], "2": ["084845050242"], "3": ["08484202", "1545"], "4": ["!32380444"], "5": ["480805454202"], "6": ["480802424505"], "7": ["!084812"], "8": ["0802424808", "0545"],
	"9": ["450508484202"], ",": ["0301"]}
# what a trade hangs out, on a grid of 8 x 8 (y 0 at the bottom)
const ICONS := {
	cross = ["!3252558587575A3A3707053532"], scissors = ["!2A63", "!6A23", "2305030105250323", "6385838165"], cup = ["1822626818", "68787464", "393B", "595B"],
	flower = ["3638585636", "3858595A3A3938", "4642", "!446544"], fork = ["2A22", "1A18383A", "6A62", "6A787666"], camera = ["0803838808", "3436565434", "283A5A68"], film = ["0A02828A0A", "2A22", "6A62", "2666"]}
const WORDS := {scissors = ["salong", "frisör", "barber", "hår", "klipp", "studio k"], flower = ["blom", "florist"], cup = ["kondit", "café", "cafe", "bageri", "fika"], camera = ["foto"], fork = ["grill", "pizz", "krog", "thai", "restaurang", "trattoria"]}

const SEVENTIES := [["#6a2c10", "#ffb03a", "#f07020", "#ffe6b0"], ["#e86414", "#fff0c8", "#ffc030", "#7a2c10"], ["#f0a818", "#5a2408", "#e05a18", "#fff0c8"], ["#5e6e1e", "#fff0c0", "#f0a020", "#c8501a"], ["#a82a1a", "#ffe8b8", "#ff9a28", "#ffd060"]]
# [the name, the line under it]: what the old neon of a Swedish town is, red and green and often both on one sign
const NEONS := [["#ff1a0a", "#1cee68"], ["#1cee68", "#ff1a0a"], ["#ff1a0a", "#ff1a0a"], ["#ff1a0a", "#1cee68"], ["#1cee68", "#1cee68"], ["#1cee68", "#ff1a0a"], ["#ffb428", "#ff1a0a"]]
const VINYL := ["#1f6fd0", "#c8201c", "#1d7a3c", "#f2bc18", "#e05a14", "#5a2c14", "#173a78", "#0f7f86", "#8a1f4a"]  # the sheets a sign maker had on the shelf
const PALE := Color("#fff6e2")
const INK := Color("#1c1a1c")

# The typefaces (assets/fonts, free licences) and their capitals' height for a font size of 1. Letters like Helvetica's are the commonest: all the first Swedish
# vinyl cutters could cut
const CAPS := {arimo = .688, "archivo-black" = .6875, anton = .875, poppins = .6875, caprasimo = .676, "paytone-one" = .6875, righteous = .719, lobster = .75, "kaushan-script" = .806, "abril-fatface" = .7, limelight = .6875}

# A real chain by the first letters of a word in its name -> [its stand-in, its colour]. The same chain is the same stand-in in every place
const CHAINS := {
	ica = ["TORGHALLEN", "#c8202a"], coop = ["GRÖNA KORGEN", "#1a7a3c"], hemk = ["NÄRBODEN", "#e06a1a"], willys = ["STORKÖPET", "#d8a020"], lidl = ["BLÅ HALLEN", "#1a4a9a"],
	circle = ["RONDO", "#c8202a"], okq8 = ["TRIO", "#1a4a9a"], preem = ["MILO", "#1a8a3a"], qstar = ["SOLO", "#d8a020"], st1 = ["SOLO", "#e8c020"], shell = ["SOLO", "#d8b020"], ingo = ["RONDO", "#c8202a"], tanka = ["TRIO", "#1a4a9a"],
	systembolaget = ["VINBODEN", "#1a5a38"], pressbyr = ["KIOSKEN", "#1a4a9a"], kronans = ["APOTEK", "#1a7a4a"], apotek = ["APOTEK", "#1a7a4a"], sportringen = ["SPORTBODEN", "#173a78"], intersport = ["SPORTBODEN", "#173a78"], sportia = ["SPORTBODEN", "#173a78"],
	colorama = ["FÄRGBODEN", "#e05a14"], swedol = ["VERKTYGSBODEN", "#173a78"]}
# Everybody else by trade, the first whose word is in the name: [words, names]. "|" parts a small line from the big one; a sign may set it over, under or beside
const TRADES := {
	hair = ["salong|frisör|barber|hår|klipp|studio k|keratin", ["Salong|Linnea", "Dam & Herr|FRISÖR", "Hår & Form", "Salong|Lockelock", "HERRFRISÖR", "Hårateljé|Vivi", "FRISÖR", "DAMFRISERING"]],
	beauty = ["skönhet|hud|nagel|spa", ["Hud & Skönhet", "Salong|Violett"]],
	flower = ["blom|florist", ["Birgits|Blommor", "Blomsterboden", "Buketten|BLOMMOR", "BLOMMOR"]],
	pizza = ["pizz|napoli|verona|trattoria", ["Pizzeria|Milano", "Pizzeria|Roma", "PIZZERIA|Bella Vista"]],
	thai = ["thai|kowloon|sushi|wok", ["Restaurang|Orkidén", "Restaurang|Jasmin", "Restaurang|Lotus"]],
	grill = ["grill|korv|kebab", ["Kalles|GRILL", "GATUKÖKET", "KORV & MOS", "GRILL"]],
	cafe = ["kondit|café|cafe|kafé|bageri|fika|glass", ["Konditori|Rosen", "Konditori|Solsidan", "Café|Vetekransen", "KONDITORI"]],
	iron = ["järn|bygg|färg", ["JÄRN & FÄRG", "BYGG & JÄRN", "Bygdens|JÄRNHANDEL"]],
	yarn = ["garn|stuv|tyg|väv|sticka", ["Monas|GARN", "Garn & Tyger", "SY & VÄV"]],
	second = ["erikshjälpen|röda korset|second|beg|antik|loppis|myrorna", ["SECOND HAND", "Antik & Kuriosa", "GAMLA SAKER"]],
	funeral = ["fonus|begravning", ["Begravningsbyrå"]],
	photo = ["foto", ["Hallbergs|FOTO", "FOTOEXPRESS"]],
	car = ["motor|bil|däck", ["BILSERVICE", "MOTOR & SKOG", "Lindqvists|BIL"]],
	craft = ["tenn|slöjd|hantverk|stoorstalka|hemslöjd", ["Sten & SILVER", "Hemslöjd"]],
	books = ["bok|papper", ["BOK & PAPPER"]],
	general = ["livs|handelsbod|direkten|närköp|market", ["TOBAK & SPEL", "Hörnans|LIVS", "Perssons|LIVS", "Handelsboden", "KIOSK"]],
	pub = ["krog|opera|bar", ["Krogen|Kvarnen", "Restaurang|Strand"]]}
const ANY := ["RADIO & TV", "Berits|MODE", "SKOHUSET", "UR & OPTIK", "BOSÄTTNING", "EKIPERING", "LEK & HOBBY", "PRESENTBODEN"]  # a shop whose name says nothing of its trade
# A shop called after its owner gets another surname, with what it sells under it if that is known
const SURNAMES := ["Lindqvists", "Bergströms", "Hallbergs", "Sandbergs", "Åkessons", "Forsbergs", "Engströms", "Holmgrens", "Nordins", "Wikströms", "Eklunds", "Sjöbergs"]
const GOODS := {hair = "FRISÖR", flower = "BLOMMOR", pizza = "PIZZERIA", grill = "GRILL", cafe = "KONDITORI", iron = "JÄRN", yarn = "GARN", second = "ANTIK", photo = "FOTO", car = "BIL & MOTOR", craft = "SLÖJD", books = "BOK", general = "LIVS", pub = "KROG", funeral = "BEGRAVNINGSBYRÅ"}
const KINDS := {cinema = ["SAGA", "RIO", "GRAND", "FORUM"], dentist = ["TANDLÄKARE"], clinic = ["VÅRDCENTRAL"], pharmacy = ["APOTEK"], museum = ["MUSEUM"], fuel = ["TAPPEN", "MACKEN", "BENSIN"], restaurant = ["Restaurang|Kvarnen", "Värdshuset|Gästis", "Restaurang|Strand"]}
const FOOD := ["TORGHALLEN", "GRÖNA KORGEN", "NÄRBODEN", "STORKÖPET", "BLÅ HALLEN"]  # the food chains: lit letters and a plate
const SOFT := ["hair", "beauty", "flower", "cafe", "pub", "thai", "pizza", "craft"]  # trades that like a written hand


static func chain_of(name: String) -> Array:  # [stand-in, colour], or [] for a shop of its own
	var n := " " + name.to_lower() + " "
	for k in CHAINS: if n.contains(" " + k): return CHAINS[k]
	return []


static func trade_of(name: String) -> String:
	var n := name.to_lower()
	for k in TRADES: for w: String in TRADES[k][0].split("|"): if n.contains(w): return k
	return ""


static func name_of(kind: String, name: String, h: float) -> String:  # what the sign says in the real name's place; h: 0..1, the shop's own number
	var c := chain_of(name)
	if not c.is_empty(): return c[0]
	var t := trade_of(name) if kind in ["shop", "restaurant"] else ""
	var owner: String = SURNAMES[int(h * 577.0) % SURNAMES.size()]
	if name.begins_with(owner): owner = SURNAMES[(SURNAMES.find(owner) + 1) % SURNAMES.size()]
	# the owner's: a first word in the genitive. shortcut: a place's genitive is known by its ending; upgrade with the place's own name
	if kind in ["shop", "restaurant"] and RegEx.create_from_string("^(?!.*(stads|mokks|köpings|hems) ?)[A-ZÅÄÖ][a-zåäö]{3,}s( |$)").search(name):
		var goods: String = GOODS.get(t, "KROG" if kind == "restaurant" else "")
		return goods + "|" + owner if goods != "" else owner
	if kind == "shop" and t == "" and int(h * 311.0) % 3 == 0: return owner  # not every other shop says what it sells
	var pool: Array = TRADES[t][1] if t != "" else KINDS.get(kind, ANY)
	return pool[int(h * 991.0) % pool.size()]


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


static var _fonts := {}


# A line in a typeface, centred on x = 0, its baseline on y0, its capitals `cap` metres high, facing +z
static func type(s: String, face: String, cap: float, y0: float, z: float, at_x := 0.0, slant := 0.0) -> PackedVector3Array:
	if not _fonts.has(face): _fonts[face] = load("res://assets/fonts/%s.woff2" % face)
	if face in ["lobster", "kaushan-script"]: s = s.left(1) + s.substr(1).to_lower()  # a written hand has no capitals but the first
	var m := TextMesh.new()
	m.font = _fonts[face]
	m.font_size = 33 if face == "abril-fatface" and s.contains("å") else 32  # at 32 px Godot 4.7.2 drops the å from this face
	m.pixel_size = 1.0 / m.font_size
	m.depth = 0.0
	m.curve_step = 2.5
	m.text = s
	var v: PackedVector3Array = m.get_mesh_arrays()[Mesh.ARRAY_VERTEX]
	var x0 := INF
	var x1 := -INF
	for p in v: x0 = minf(x0, p.x); x1 = maxf(x1, p.x)
	m.text = "H"  # it stands on the baseline: that says where the line's is
	var foot := INF
	for p: Vector3 in m.get_mesh_arrays()[Mesh.ARRAY_VERTEX]: foot = minf(foot, p.y)
	var k: float = cap / CAPS[face]
	var o := PackedVector3Array()
	for i in range(0, v.size(), 3):
		var q: Array[Vector2] = []
		for j in 3:
			var y := (v[i + j].y - foot) * k
			q.append(Vector2((v[i + j].x - (x0 + x1) / 2) * k + at_x + (y - cap / 2) * slant, y + y0))
		_tri(o, q[0], q[1], q[2], z)
	return o


static func _wide(t: PackedVector3Array) -> float:
	var x0 := INF
	var x1 := -INF
	for p in t: x0 = minf(x0, p.x); x1 = maxf(x1, p.x)
	return maxf(x1 - x0, 0.0)


static func tubes(t: PackedVector3Array, hw: float, z: float) -> PackedVector3Array:  # glass bent round the edge of lettering: every side only one triangle has
	var n := {}
	for i in t.size():
		var a := Vector2(t[i].x, t[i].y).snapped(Vector2(.0005, .0005))
		var j := i + 1 if i % 3 < 2 else i - 2
		var b := Vector2(t[j].x, t[j].y).snapped(Vector2(.0005, .0005))
		if n.has([b, a]): n.erase([b, a])
		else: n[[a, b]] = true
	var o := PackedVector3Array()
	for e in n: if e[0].distance_to(e[1]) > .004: o.append_array(ribbon(PackedVector2Array([e[0], e[1]]), hw, z, true))
	return o


static func _path_of(p: Array) -> PackedVector2Array:  # a bent line through the first and last of four points
	var o := PackedVector2Array()
	for i in 13: o.append(p[0].bezier_interpolate(p[1], p[2], p[3], i / 12.0))
	return o


static func _bend(t: PackedVector3Array, w: float, lift: float, arch: bool) -> PackedVector3Array:  # what stood on a straight line, on a curve that rises `lift`
	var o := PackedVector3Array()
	for p in t:
		var u := clampf(2.0 * p.x / w, -1.1, 1.1)
		var y := lift * (1.0 - u * u) if arch else lift * (.5 + .5 * u + .16 * sin(PI * u))
		var slope := (lift * (-2.0 * u) if arch else lift * (.5 + .16 * PI * cos(PI * u))) * 2.0 / w
		o.append(Vector3(p.x - p.y * slope * .6, p.y + maxf(y, 0.0), p.z))  # and the letters lean with it
	return o


static func _rect(x0: float, x1: float, y0: float, y1: float, z: float) -> PackedVector3Array:
	return _fan(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), z)


static func icon(kind: String, r: float, hw: float, z: float, round_ := .8) -> PackedVector3Array:  # centred on the origin, r half its size
	var o := PackedVector3Array()
	for g: String in ICONS[kind]:
		var p := _path(g, round_)
		for i in p.size(): p[i] = (p[i] - Vector2(4, 4)) * r / 4.0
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


# A shop's sign on its front, back on z = 0, bottom on y = 0, centred on x = 0. h: 0..1, its own number.
# -> {parts = [[colour, triangles]], name, w, h, light = the colour it throws on the street}. The first part is its face, the last its lettering
static func shop(real: String, kind: String, max_w: float, h: float) -> Dictionary:
	var name := name_of(kind, real, h)
	var chain := chain_of(real)
	var trade_ := trade_of(real)
	if not chain.is_empty(): h = fposmod(name.hash() / 1009.0, 1.0)  # a chain's signs are all of one make
	var v := int(h * 97.0)
	var small := name.get_slice("|", 0) if name.contains("|") else ""
	var big := name.get_slice("|", 1) if name.contains("|") else name
	var soft := trade_ in SOFT
	var out := {parts = [], name = name, light = Color.WHITE}
	var put := func(col: Color, burn: float, t: PackedVector3Array) -> void: out.parts.append([Color(col, burn), t])
	var cap := .42 * (1.5 if max_w > 20.0 else 1.0)
	var W: float
	var H: float
	var pick := func(a: Array) -> Variant: return a[v % a.size()]
	var col := Color(chain[1]) if not chain.is_empty() else Color(pick.call(VINYL))
	var ink := INK if col.get_luminance() > .45 else PALE
	var public := kind in ["pharmacy", "clinic", "dentist", "museum"]  # soberly signed
	# which kind of sign: mostly boxes
	var style := "box"
	if kind == "cinema": style = "cinema"
	elif chain.is_empty() and not public and v % 5 == 1: style = "neon"
	elif name in FOOD or (chain.is_empty() and v % 8 == 6): style = "letters"
	elif chain.is_empty() and not public and v % 6 == 2: style = "stripes"
	match style:
		"cinema":  # deco letters edged with tubes on a dark board, bulbs all round
			var c := Color(pick.call(["#ff3420", "#38f07a", "#ffb428"]))
			cap *= 1.5
			var t := type(big, "limelight", cap, .24, .13)
			W = _wide(t) + cap * 1.3
			H = cap * 1.35 + .32
			out.parts.append_array(_board(W, H, H * .5, .1, Color("#14121c"), DULL))
			var f := _outline(W, H, H * .5, .05)
			for i in f.size() - 1:
				var n := maxi(1, roundi(f[i].distance_to(f[i + 1]) / .16))
				for k in n: put.call(Color("#ffd88a"), CHASE, _fan(_disc(f[i].lerp(f[i + 1], float(k) / n), .035, 6), .15))
			put.call(c.darkened(.62), BOX, t)  # the letters' own plate, lit by their tubes
			put.call(c, FAULTY if v % 11 == 0 else TUBE, tubes(t, .013, .16))
			out.light = c.lerp(Color("#ffd88a"), .3)
		"neon":  # as in Östersund: painted tin letters straight on the wall with the glass in them, the name written in a slanting hand, on a curve, underlined or with its trade beneath
			var pair: Array = pick.call(NEONS)
			var c := Color(pair[0])
			var under := Color(pair[1])
			cap *= 1.55
			var foot := .16 + cap * (.8 if small != "" else .5)
			var t := type(big, pick.call(["kaushan-script", "kaushan-script", "lobster"]), cap, foot, .15, 0.0, .16)
			var s := type(small.to_upper(), "poppins", cap * .34, .1, .15, 0.0, .16) if small != "" else PackedVector3Array()
			W = maxf(_wide(t), _wide(s)) + .16
			H = foot + cap * 1.35
			var line := PackedVector3Array()
			if small == "":  # a stroke of the pen from the last letter back under the name
				var y := foot - cap * .3
				line = ribbon(_path_of([Vector2(W * .47, foot + cap * .1), Vector2(W * .5, y), Vector2(-W * .3, y - cap * .06), Vector2(-W * .46, y - cap * .16)]), .024, .15)
			for part: PackedVector3Array in [t, s, line]:
				if part.is_empty(): continue
				var lit := c if part == t else under
				var tin := tubes(part, .022, .12)  # a rim round the glass
				tin.append_array(MeshKit.xf(part, Transform3D(Basis(), Vector3(0, 0, -.03))))
				put.call(lit.darkened(.55), DULL, tin)
				put.call(lit.darkened(.75), DULL, MeshKit.xf(tin, Transform3D(Basis(), Vector3(.012, -.014, -.06))))  # its side
			if not line.is_empty(): put.call(under, TUBE, line)
			if small != "": put.call(under, TUBE, s)
			put.call(c, FAULTY if v % 11 == 0 else TUBE, t)
			var lift: float = W * pick.call([.09, .12, .07])  # all of it written along a curve: an arch, or a wave that climbs
			for p in out.parts: p[1] = _bend(p[1], W, lift, v % 2 == 0)
			var lo := INF
			H = 0.0
			for p in out.parts: for q: Vector3 in p[1]: lo = minf(lo, q.y); H = maxf(H, q.y); W = maxf(W, absf(q.x) * 2.0)
			for p in out.parts: p[1] = MeshKit.xf(p[1], Transform3D(Basis(), Vector3(0, -lo, 0)))
			H -= lo
			out.light = c
		"letters":  # each letter a lit box of its own, and what the shop is on a plate beside them
			var face: String = pick.call(["archivo-black", "poppins", "arimo"]) if not soft else pick.call(["caprasimo", "poppins"])
			var tag := small if chain.is_empty() else "LIVSMEDEL"
			var t := type(big, face, cap * 1.2, .16, .16)
			var tw := _wide(t)
			var s := type(tag, "arimo", cap * .5, .16 + cap * .35, .17) if tag != "" else PackedVector3Array()
			var sw := _wide(s) + cap * .7 if tag != "" else 0.0
			W = tw + (sw + cap * .4 if tag != "" else 0.0)
			H = cap * 1.2 + .34
			put.call(Color("#2a2c30"), DULL, MeshKit.box(-W / 2, W / 2, .3, .36, 0, .06))
			var lit := Color.from_hsv(col.h, col.s, maxf(col.v, .8)) if v % 2 or not chain.is_empty() else PALE  # a dark sheet would let no light through
			if tag != "":
				var x := W / 2 - sw / 2
				put.call(lit, BOX, MeshKit.box(x - sw / 2, x + sw / 2, .16, .16 + cap * 1.2, 0, .16))
				put.call(INK if lit.get_luminance() > .45 else PALE, BOX, MeshKit.xf(s, Transform3D(Basis(), Vector3(x, 0, 0))))
			var L := Transform3D(Basis(), Vector3(-W / 2 + tw / 2, 0, 0))
			for k in 3: put.call(lit.darkened(.72), DULL, MeshKit.xf(t, L.translated(Vector3(.012 * k, -.014 * k, -.04 * (k + 1)))))  # their sides
			put.call(lit, BOX, MeshKit.xf(t, L))
			out.light = lit
		"stripes":  # the 70s: fat round letters on orange and brown, three stripes that turn up at the end
			var c: Array = SEVENTIES[v % SEVENTIES.size()].map(func(x: String) -> Color: return Color(x))
			var t := type(big, pick.call(["caprasimo", "paytone-one", "righteous"]), cap, .2, .17)
			var s := type(small, "poppins", cap * .36, .2 + cap * 1.45, .17) if small != "" else PackedVector3Array()
			H = cap * (2.15 if small != "" else 1.4) + .3
			var tw := maxf(_wide(t), _wide(s)) + cap
			W = tw + 1.5 * H
			out.parts.append_array(_board(W, H, H * .16, .16, c[0], BOX))
			for k in 3:
				var x0 := -W / 2 + tw - cap * .3
				var x1 := W / 2 - H * .2 - k * H * .13
				var y := H * (.2 + .13 * k)
				put.call(c[[2, 3, 1][k]], BOX, ribbon(PackedVector2Array([Vector2(x0, y), Vector2(x1 - .1, y), Vector2(x1 - .03, y + .03), Vector2(x1, y + .1), Vector2(x1, H * .985)]), H * .05, .17, true))
			var L := Transform3D(Basis(), Vector3(-W / 2 + tw / 2, 0, 0))
			if small != "": put.call(c[1], BOX, MeshKit.xf(s, L))
			put.call(c[1], BOX, MeshKit.xf(t, L))
			out.light = c[0].lerp(c[2], .6)
		_:  # vinyl on a box
			var face: String = pick.call(["lobster", "kaushan-script", "abril-fatface", "caprasimo", "poppins"]) if soft else pick.call(["arimo", "archivo-black", "arimo", "anton", "poppins", "arimo"])
			var lay: int = [0, 3, 1, 0, 2, 3][int(h * 613.0) % 6] if small != "" else [1, 0, 2, 1][int(h * 613.0) % 4]
			var t := type(big, face, cap, 0.0, .17)
			var tw := _wide(t)
			var s := type(small, "arimo", cap * .46, 0.0, .17) if small != "" else PackedVector3Array()
			var sw := _wide(s)
			var move := func(p: PackedVector3Array, x: float, y: float) -> PackedVector3Array: return MeshKit.xf(p, Transform3D(Basis(), Vector3(x, y, 0)))
			if lay == 0:  # a line for a frame that the words break
				W = maxf(tw, sw) + cap * 1.5
				H = cap * (2.7 if small != "" else 2.25)
				out.parts.append_array(_board(W, H, .1, .16, col, BOX))
				var e := cap * .3
				var x := W / 2 - e
				var top := H - e
				var sx := x - cap * .45 - sw / 2  # the small line stands in the top one
				if small == "": put.call(ink, BOX, ribbon(PackedVector2Array([Vector2(-x, e), Vector2(x, e), Vector2(x, top), Vector2(-x, top), Vector2(-x, e)]), cap * .035, .17))
				else: for l in [[Vector2(-x, cap * 1.65), Vector2(-x, top), Vector2(sx - sw / 2 - .08, top)], [Vector2(sx + sw / 2 + .08, top), Vector2(x, top), Vector2(x, e), Vector2(-x, e), Vector2(-x, cap * .42)]]:
					put.call(ink, BOX, ribbon(PackedVector2Array(l), cap * .035, .17, true))
				if small != "": put.call(ink, BOX, move.call(s, sx, top - cap * .23))
				put.call(ink, BOX, move.call(t, 0.0, cap * (.62 if small != "" else .6)))
				out.light = col
			elif lay == 1:  # coloured letters on white, a coloured edge along the foot that says what they sell
				var foot := cap * (.95 if small != "" else .28)
				W = maxf(tw, sw) + cap * 1.2
				H = foot + cap * 1.75
				var on := PALE if chain.is_empty() else col
				var word := col if chain.is_empty() else ink
				if on == PALE and col.get_luminance() > .45: word = INK
				out.parts.append_array(_board(W, H, .05, .16, on, BOX))
				put.call(col if chain.is_empty() else ink, BOX, _rect(-W / 2 + .02, W / 2 - .02, .02, foot, .165))
				if small != "": put.call(ink, BOX, move.call(s, 0.0, foot / 2 - cap * .2))
				put.call(word, BOX, move.call(t, 0.0, foot + cap * .32))
				out.light = on.lerp(col, .3)
			elif lay == 2:  # a square with the trade's mark, and the name beside it
				H = cap * (2.85 if small != "" else 2.1)
				W = H + maxf(tw, sw) + cap * .9
				out.parts.append_array(_board(W, H, .05, .16, PALE, BOX))
				put.call(col, BOX, _rect(-W / 2 + .02, -W / 2 + H, .02, H - .02, .165))
				var mark := trade(kind, real)
				var at := Vector2(-W / 2 + H / 2, H / 2)
				if mark != "": put.call(ink, BOX, move.call(icon(mark, H * .3, H * .032, .17), at.x, at.y))
				else: put.call(ink, BOX, move.call(type(big.left(1).to_upper(), face, H * .5, 0.0, .17), at.x, at.y - H * .25))
				var x0 := -W / 2 + H + cap * .45
				if small != "": put.call(INK, BOX, move.call(s, x0 + sw / 2, H - cap * .78))
				put.call(col if col.get_luminance() < .45 else INK, BOX, move.call(t, x0 + tw / 2, cap * (.42 if small != "" else .5)))
				out.light = PALE.lerp(col, .3)
			else:  # one colour, a big name with the small line under it between two rules
				W = maxf(tw, sw + cap * 1.6) + cap * 1.2
				H = cap * 2.75
				out.parts.append_array(_board(W, H, .05, .16, col, BOX))
				for d: float in [-1.0, 1.0]: put.call(ink, BOX, _rect(minf(d * (sw / 2 + cap * .25), d * (W / 2 - cap * .5)), maxf(d * (sw / 2 + cap * .25), d * (W / 2 - cap * .5)), cap * .58, cap * .65, .17))
				put.call(ink, BOX, move.call(s, 0.0, cap * .4))
				put.call(ink, BOX, move.call(t, 0.0, cap * 1.32))
				out.light = col
	var k := minf(minf(1.0, max_w / W), 1.35 / H if style == "neon" else 1.0)  # no taller than the wall between two storeys' windows; drawn at its own size, then fitted
	if k < 1.0: for p in out.parts: p[1] = MeshKit.xf(p[1], Transform3D(Basis().scaled(Vector3(k, k, 1)), Vector3.ZERO))
	out.w = W * k
	out.h = H * k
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
		var ink := icon(icon_name, r * .62, .024 if tube else .05, .08) if icon_name != "" else type(letter, "archivo-black", r, -r * .5, .08)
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
	var word := type(name.replace("|", " "), "archivo-black", .5, cap + .6, .15)
	word = MeshKit.xf(word, Transform3D(Basis().scaled(Vector3(minf(1.0, (w * 2 - .4) / _wide(word)), 1, 1)), Vector3.ZERO))
	for s in 2:
		var T := Transform3D(Basis(Vector3.UP, PI * s), Vector3.ZERO)
		var face := func(c: Color, burn: float, t: PackedVector3Array) -> void: add.call(c, burn, MeshKit.xf(t, T))
		var plate := func(x0: float, x1: float, y0: float, y1: float, z: float) -> PackedVector3Array: return _fan(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), z)
		face.call(col, BOX, plate.call(-w + .07, w - .07, cap + .05, H - .05, .14))
		face.call(ink, BOX, word)
		for k in 3: face.call([Color("#fff8ea"), col.lightened(.35), col.darkened(.3)][k], BOX, plate.call(-w + .07, w - .07, cap + .13 + k * .09, cap + .19 + k * .09, .15))
		for k in rows.size():
			var y := cap - (k + 1) * .62
			face.call(Color("#fff8ea"), BOX, plate.call(-w + .07, -.12, y + .04, y + .58, .14))
			face.call(Color("#0c0c10"), DULL, plate.call(-.1, w - .07, y + .04, y + .58, .14))
			face.call(Color("#1c2a5a"), BOX, type(rows[k][0], "anton", .3, y + .16, .15, -w + .53))
			face.call(Color("#ffa01e"), TUBE, text(rows[k][1], y + .13, .36 / 6.0, .42, .15, .7, 0.0, Vector2(.5, 0)))
	return parts


static func prices(h: float) -> Array:  # kronor a litre, as in the 00s; our guess of a level, the same at a station every time
	var a := 11.29 + int(h * 60.0) / 100.0
	return [["95", ("%.2f" % a).replace(".", ",")], ["98", ("%.2f" % (a + .5)).replace(".", ",")], ["DIESEL", ("%.2f" % (a - .74)).replace(".", ",")]]


# How a station glows: [the band's foot, its top, the strip under it]. After film pictures of filling stations at night
const GLOWS := [["#ffd428", "#e0560c", "#f02a18"], ["#a8f020", "#3c9a10", "#fff0d8"], ["#ff5a28", "#8a1010", "#ffb02a"], ["#38c8ff", "#0c3a9a", "#b8f0ff"]]
const STRIPED := ["#ff9a3a", "#f07a1e", "#2f4fe0"]  # orange over a blue stripe: only the station that asks for it (known_houses.gd pumps)
const TUBES := ["#8cffd0", "#48dcf0", "#ffe6a8", "#b8dcff", "#98ff9c", "#ffb468"]  # the lamps under the roof, no two makes of tube alike: mint, cyan, warm white, cold white, green, tungsten


static func glow_of(col: Color, h: float) -> Array:  # the band nearest the station's own colour, and the light under its roof
	var best: Array = GLOWS[0]
	if col == Color(STRIPED[1]): best = STRIPED
	else: for g in GLOWS: if _far(col, Color(g[0]).lerp(Color(g[1]), .5)) < _far(col, Color(best[0]).lerp(Color(best[1]), .5)): best = g
	return (best + [TUBES[int(h * TUBES.size())]]).map(func(x: String) -> Color: return Color(x))


static func _far(a: Color, b: Color) -> float: return minf(absf(a.h - b.h), 1.0 - absf(a.h - b.h))


# The roof over the pumps: a band of light round its edge, lamps in a pale ceiling, the station's name on a dark plate that stands up over the edge. Two raised
# islands with two pumps each, hoops at their ends and number flags on the pillars. Origin on the forecourt, x along the roof
const LAMPS := [Vector2(-4.2, -2.1), Vector2(-4.2, 2.1), Vector2(-1.4, 0.0), Vector2(1.4, 0.0), Vector2(4.2, -2.1), Vector2(4.2, 2.1), Vector2(-1.4, -2.5), Vector2(1.4, 2.5)]
const PUMP_Z := 1.4  # the pump islands, either side of the middle
const LANE_Z := 3.2  # where a car stands beside one
static func canopy(name: String, col: Color, h: float) -> Array:
	var parts := []
	var add := func(c: Color, burn: float, t: PackedVector3Array) -> void: parts.append([Color(c, burn), t])
	var glow := glow_of(col, h)
	var white := Color("#e8e6de")
	var dark := Color("#1a1c22")
	add.call(dark, DULL, MeshKit.box(-6.0, 6.0, 4.66, 5.62, -3.5, 3.5))
	add.call(glow[3].darkened(.6), CEILING, MeshKit.box(-5.9, 5.9, 4.63, 4.66, -3.4, 3.4))
	for x in range(-5, 6): add.call(glow[3].darkened(.7), CEILING, MeshKit.box(x - .02, x + .02, 4.62, 4.63, -3.4, 3.4))  # the ceiling's sheets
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
			var t := type(name, "archivo-black", .46, 5.02, z + .1, at, .12)
			var w := _wide(t) + .5
			add.call(dark, DULL, MeshKit.xf(MeshKit.box(at - w / 2, at + w / 2, 4.6, 5.9, z - .1, z + .08), T))
			add.call(Color("#fff4dc"), TUBE, MeshKit.xf(t, T))
			add.call(glow[0], TUBE, plate.call(at - w / 2 + .12, at + w / 2 - .12, 4.8, 4.85, z + .1))
	for l: Vector2 in LAMPS: add.call(Color("#f4fff8"), TUBE, MeshKit.box(l.x - .3, l.x + .3, 4.57, 4.62, l.y - .18, l.y + .18))
	var number := 0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x := sx * 5.2
			var z := sz * PUMP_Z  # in line with the pumps, clear of the cars' lanes
			add.call(white, DULL, MeshKit.box(x - .2, x + .2, -.7, 4.63, z - .2, z + .2))
			add.call(Color("#3a3e42"), DULL, MeshKit.box(x - .22, x + .22, -.7, .3, z - .22, z + .22))
	for sz: float in [-1.0, 1.0]:
		var z := sz * PUMP_Z
		add.call(Color("#b4b2aa"), DULL, MeshKit.box(-2.1, 2.1, -.5, .24, z - .42, z + .42))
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
				var F := Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3(sx * 5.2, 0, sz * PUMP_Z))
				var side := .42 if s * sz < 0 else -.42
				add.call(Color("#ffe04a"), BOX, MeshKit.xf(MeshKit.box(side - .2, side + .2, 2.7, 3.06, -.02, .02), F))
				add.call(dark, DULL, MeshKit.xf(text(str(number), 2.77, .22 / 6.0, .55, .025, 1.2, 0.0, Vector2(side, 0)), F))
	return parts
