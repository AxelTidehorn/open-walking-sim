# Headless self-check of the crop calendar and mix (world/crops.gd): godot --headless --path game -s tests/test_crops.gd
extends SceneTree
const Crops := preload("res://world/crops.gd")
var ok := true


func _check(what: String, cond: bool) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	ok = ok and cond


func _s(name: String, day: int, lat := 57.0) -> Array: return Crops.state(Crops.NAMES.find(name), day, lat)


func _init() -> void:
	for lat in [57.0, 62.75, 66.6]:
		var sum := 0.0
		for w in Crops.mix(lat): sum += w
		_check("shares sum to 1 at %.1f°" % lat, absf(sum - 1.0) < 1e-4)
	var north := Crops.mix(66.6)
	_check("no wheat, rape or maize in Norrland", north[3] == 0 and north[4] == 0 and north[5] == 0)
	var n := PackedInt32Array()
	n.resize(Crops.NAMES.size())
	for i in 10000: n[Crops.pick((i + .5) / 10000.0, 57.0)] += 1
	var w := Crops.mix(57.0)
	var near := true
	for k in n.size(): near = near and absf(n[k] / 10000.0 - w[k]) < .002
	_check("pick() follows the shares in Småland", near)
	var nk := {}
	for i in 1000: nk[Crops.pick(i / 1000.0, 66.6)] = true
	_check("only northern crops in Norrland", not nk.has(3) and not nk.has(4) and not nk.has(5))
	_check("pick() at the top of the range", Crops.pick(.9999999, 66.6) == 7)
	# the game's seasons (Atmosphere.SEASONS days) against what a field looks like then in the highland
	_check("rape in flower in Försommar (5 June)", _s("raps", 156)[5] > .5)
	_check("rape not in flower in Sommar", _s("raps", 186)[5] < .2)
	_check("winter wheat green under the winter", _s("vete", 20)[1] > 0 and _s("vete", 20)[2] < .6)
	_check("spring barley field bare in winter", _s("korn", 20)[2] > .9)
	_check("wheat harvested by Sensommar (20 Aug): stubble", _s("vete", 232)[4] > .5)
	_check("oats still standing in Sensommar", _s("havre", 232)[1] > .5)
	_check("maize over head height in Höst (1 Oct)", _s("majs", 274)[1] > 2.0)
	_check("maize harvested by Senhöst", _s("majs", 305)[1] < .3)
	_check("potato rows in Sommar", _s("potatis", 186)[3] > .5)
	_check("ley cut before Sommar: bales at the edge", _s("vall", 186)[6] > .5)
	_check("no bales on the ley in Vår", _s("vall", 115)[6] < .5)
	_check("the late ley still uncut when the early one is cut", Crops.state(7, 161, 57.0)[1] > .3 and _s("vall", 161)[1] < .1)
	_check("the north is later: barley shorter in Försommar at Jokkmokk", _s("korn", 156, 66.6)[1] < _s("korn", 156)[1])
	var img := Crops.image(186, 57.0)
	_check("g_crops image: a column per crop, three rows", img.get_width() == Crops.COLUMNS and img.get_height() == 3)
	var sward := load("res://world/sward.gd")
	var pts: PackedVector2Array = sward.lattice(Vector2(8, 16), Vector4(3, 5, 1, .7))  # barley
	var across := Vector2(-sin(.7), cos(.7))
	var on_rows := pts.size() > 0
	for p in pts: on_rows = on_rows and absf(fposmod((p - Vector2(3, 5)).dot(across) - .0625 + .1, .375) - .1) < .001 and Rect2(8, 16, 8, 8).has_point(p)
	_check("cereal tufts stand on the parcel's rows, inside their square", on_rows)
	var far: Array = sward.TIERS.map(func(t: Array) -> int: return sward.tuft(t[1], t[2]).surface_get_array_index_len(0) / 3)
	_check("a tuft's triangles by distance: %s" % [far], far[0] <= 27 and far[1] <= 10 and far[2] <= 4)
	_check("wild growth by land cover", sward.wild(4232, 0) == Crops.MEADOW and sward.wild(112, .7) == Crops.BLUEBERRY and sward.wild(111, .9) == Crops.LINGON and sward.wild(112, .1) == -1 and sward.wild(3, .9) == -1)
	_check("berries in August, none in winter", Crops.state(Crops.BLUEBERRY, 210, 57.0)[5] > .5 and Crops.state(Crops.LINGON, 250, 57.0)[5] > .5 and Crops.state(Crops.BLUEBERRY, 20, 57.0)[5] < .5)
	print("crop checks passed" if ok else "CROP CHECKS FAILED")
	quit(0 if ok else 1)
