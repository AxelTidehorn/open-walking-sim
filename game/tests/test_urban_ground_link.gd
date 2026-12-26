extends SceneTree
const Fixture := preload("res://experiments/urban_fixture.gd")
const Urban := preload("res://world/urban_frontage.gd")

func _init() -> void:
	var fail := 0
	var d := Fixture.link_data()
	var a := WorldGenerator.new()
	var wa := a.build(d.duplicate(true))
	var b := WorldGenerator.new()
	b.urban_district = Fixture.DISTRICT
	var input := d.duplicate(true)
	var wb := b.build(input)
	var rows: Dictionary = b.urban_report.rows
	var expected := Vector2(-49,4.75)
	if a.ground_kind(expected.x,expected.y) != "grass" or b.ground_kind(expected.x,expected.y) != "road" or not b.in_street(expected, 0.0):
		print("FAIL inferred strip surface/clearance"); fail += 1
	if not is_equal_approx(float(rows[0].get("ground_link_m2",0)), 6.0):
		print("FAIL link area: ", rows[0]); fail += 1
	for q in [Vector2(-36,4.75), Vector2(-23,4.75), Vector2(10,45)]:
		if b.ground_kind(q.x,q.y) != "grass": print("FAIL green or unsupported gap paved: ", q); fail += 1
	if rows[2].has("ground_link") or rows[4].has("ground_link") or input.areas != d.areas or wa.solids != wb.solids:
		print("FAIL source modified or blocked link accepted"); fail += 1
	var actual_mesh := false
	for m in wb.meshes:
		if m.cls != WorldGenerator.GRAVEL: continue
		for k in range(0,m.verts.size(),3):
			var tri := PackedVector2Array()
			for i in range(k,k+3): tri.append(Vector2(m.verts[i].x,m.verts[i].z))
			if Geometry2D.is_point_in_polygon(expected, tri): actual_mesh = true; break
		if actual_mesh: break
	if not actual_mesh: print("FAIL no rendered ground triangle at inferred link"); fail += 1
	var front: Dictionary = rows[0]
	for area in [Fixture.rect(-60,3,24,.5), Fixture.rect(-60,4.5,8,2), Fixture.rect(-60,5.1,24,.5)]:
		if not Urban.narrow_strip(front, Urban._points(area)).is_empty(): print("FAIL oversized, partial or wrong-side link accepted"); fail += 1
	print("GROUND_LINK_TEST ", JSON.stringify({link_m2 = rows[0].get("ground_link_m2", 0), failures = fail}))
	quit(fail)
