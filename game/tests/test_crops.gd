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
	var got := Crops.assign(12, 57.0, func(i: int) -> float: return fposmod(sin(i * 12.9898) * 43758.5453, 1.0))
	var kinds := {}
	for k in got: kinds[k] = true
	_check("every crop on a dozen parcels in Småland", kinds.size() == Crops.NAMES.size())
	var nk := {}
	for k in Crops.assign(30, 66.6, func(i: int) -> float: return fposmod(sin(i * 3.1) * 43758.5453, 1.0)): nk[k] = true
	_check("only northern crops in Norrland", not nk.has(3) and not nk.has(4) and not nk.has(5))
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
	_check("g_crops image: a column per crop, three rows", img.get_width() == Crops.NAMES.size() and img.get_height() == 3)
	print("crop checks passed" if ok else "CROP CHECKS FAILED")
	quit(0 if ok else 1)
