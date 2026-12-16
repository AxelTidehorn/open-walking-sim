extends SceneTree

const Choice := preload("res://world/local_choice.gd")

func _initialize() -> void:
	var place := Vector2(-0.25, 50.5)
	var adjacent_tile := Vector2(-1024, 0) + Vector2(1023.75, 50.5)
	var original := _placements(["ridge", "valley"], place)
	Choice.sample("Sälka", "stone", place, "ridge", "tint")
	var reordered := _placements(["valley", "new", "ridge"], adjacent_tile)
	var checks := {
		"negative metre cell and UTF-8 vector": original.ridge == 1961458422,
		"independent tint vector": Choice.sample("Sälka", "stone", place, "ridge", "tint") == 675546675,
		"coincident sources": original.valley != original.ridge,
		"tile and enumeration independence": original.valley == reordered.valley and original.ridge == reordered.ridge,
		"separate domains": Choice.sample("Sälka", "flower", place, "ridge", "placement") != original.ridge,
	}
	for label in checks:
		if not checks[label]:
			push_error(label)
			quit(1)
			return
	print("Local choice checks passed.")
	quit()

func _placements(sources: Array, place: Vector2) -> Dictionary:
	var choices := {}
	for source in sources:
		choices[source] = Choice.sample("Sälka", "stone", place, source, "placement")
	return choices
