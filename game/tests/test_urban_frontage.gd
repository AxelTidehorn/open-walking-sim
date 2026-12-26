extends SceneTree
const Urban = preload("res://world/urban_frontage.gd")

func _rect(x: float, z: float, w: float, d: float) -> Array:
	return [[x,z], [x+w,z], [x+w,z+d], [x,z+d], [x,z]]

func _b(x: float, z: float, level := 0, kind := "yes") -> Array:
	return [kind, _rect(x,z,12,10), level]

func _inspect(b: Array, r: Array, extent := Rect2(-100,-100,200,200)) -> Dictionary:
	return Urban.inspect(b, r, extent, func(_road: Array): return 6.0)

func _init() -> void:
	var road := [["residential", [[-100,0],[100,0]], "paved", ""]]
	var b := [_b(-19,5,4), _b(-6,5,4), _b(7,5), _b(21,5,0,"detached"),
		_b(42,5), _b(-19,-20), _b(-6,-20), _b(7,-20),
		_b(-19,26), _b(-6,26), _b(7,26)]
	var result := _inspect(b, road)
	var fail := 0
	if result.rows.size() != 3 or result.groups.size() != 1:
		print("FAIL expected one group of three, got: ", result); fail += 1
	elif result.rows[2].suggested_levels != 4 or result.rows[2].level_basis != "nearby_mapped_levels" or result.rows[0].suggested_levels != 0:
		print("FAIL mapped levels and inference"); fail += 1
	var neutral := [_b(-19,5), _b(-6,5), _b(7,5)]
	var n := _inspect(neutral, road)
	if n.rows.size() != 3 or n.rows.get(0, {}).get("suggested_levels") != 3:
		print("FAIL neutral candidate"); fail += 1
	# Split at an OSM way boundary; adjacent buildings are still one group.
	var split := [["residential", [[-100,0],[0,0]], "paved", ""], ["residential", [[0,0],[100,0]], "paved", ""]]
	# Avoid placing the central facade across the split's exact midpoint.
	var split_b := [_b(-30,5), _b(-17,5), _b(-4,5)]
	if _inspect(split_b, split).rows.size() != 3:
		print("FAIL split road"); fail += 1
	# One or two buildings, wide setback, bridge, edit and excessive extent are not a dense row.
	if not _inspect(neutral.slice(0,2), road).rows.is_empty(): print("FAIL only two houses"); fail += 1
	if not _inspect(neutral, [["residential",[[-100,0],[100,0]],"paved","bridge"]]).rows.is_empty(): print("FAIL bridge"); fail += 1
	var edited := neutral.duplicate(true)
	edited[1].append(""); edited[1].append({"plot": []})
	if not _inspect(edited, road).rows.is_empty(): print("FAIL hand edit"); fail += 1
	var villa := neutral.duplicate(true)
	villa[1].append("villa")
	if not _inspect(villa, road).rows.is_empty(): print("FAIL known villa"); fail += 1
	if not _inspect(neutral, road, Rect2(-500,-500,1000,1000)).rows.is_empty(): print("FAIL large district"); fail += 1
	var cross := [_b(-19,5), _b(-6,5), _b(7,-15)]
	if not _inspect(cross, road).rows.is_empty(): print("FAIL opposite sides"); fail += 1
	if not _inspect(neutral, [["service",[[-100,0],[100,0]],"paved",""]]).rows.is_empty(): print("FAIL service driveway"); fail += 1
	var one := [_b(-19,5,1), _b(-6,5,4), _b(7,5,0,"retail")]
	var mixed := _inspect(one, road)
	if mixed.rows.size() != 3 or mixed.rows.get(0,{}).get("suggested_levels") != 0 or mixed.rows.get(2,{}).get("suggested_levels") != 0:
		print("FAIL known one floor or retail"); fail += 1
	print("PASS" if fail == 0 else "FAILED")
	quit(fail)
