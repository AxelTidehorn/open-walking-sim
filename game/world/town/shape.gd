# Small, flat-coloured meshes in metres. +Z is the front. Each separately moving
# part has a local origin so the same mesh can be reused at many positions.
extends RefCounted

const INK := "202633"
const TYRE := "292934"
const TRIM := "555d65"
const STEEL := "a5afb0"
const GLASS := "324c5e"
const SKY := "638394"
const CREAM := "f3efdb"
const RED := "ac3831"
const WOOD := "926140"
const PLANK := "be9060"
const GREEN := "346552"
const GOLD := "f1b833"
const LIGHT := "fff3c5"
const SIDES := [-1, 1]

var parts := {}
var current: Dictionary


func _init() -> void:
	part("body")


func part(key: String, pivot := Vector3.ZERO) -> void:
	current = {pivot = pivot, v = PackedVector3Array(), c = PackedColorArray()}
	parts[key] = current


func add(col: String, vertices: PackedVector3Array) -> void:
	var color := Color(col)
	for v in vertices:
		current.v.append(v - current.pivot)
		current.c.append(color)


func box(col: String, p: Vector3, size: Vector3, angle := Vector3.ZERO) -> void:
	add(col, Transform3D(Basis.from_euler(angle), p) * MeshKit.cbox(size.x, size.y, size.z))


func oval(col: String, p: Vector3, size: Vector3, pitch := 0.0, coarse := false) -> void:
	add(col, Transform3D(Basis(Vector3.RIGHT, pitch) * Basis.from_scale(size), p) * MeshKit.icosphere(coarse))


func bar(col: String, a: Vector3, b: Vector3, w: float, h := -1.0) -> void:
	add(col, MeshKit.bar(a, b, w, h))


func drum(col: String, p: Vector3, radius: float, height: float, top := -1.0, sides := 12) -> void:
	add(col, Transform3D(Basis(), p) * MeshKit.cylinder(radius if top < 0 else top, radius, height, sides))


func text(col: String, label: String, p: Vector3, px: float, yaw := 0.0) -> void:
	add(col, Transform3D(Basis(Vector3.UP, yaw), p) * StreetProps._text(label, -(label.length()*3-.5)*px, -3.5*px, px, 0))


func warning(p: Vector3) -> void:
	for i in 2:
		var r := .15 - .031*i
		var c := p + Vector3.BACK*.004*i
		add(INK if not i else GOLD, [c+Vector3(-r,-.65*r,0), c+Vector3(r,-.65*r,0), c+Vector3(0,1.08*r,0)])
	bar(INK, p+Vector3(.013,.072,.01), p+Vector3(-.026,0,.01), .019)
	bar(INK, p+Vector3(-.026,0,.01), p+Vector3(.025,.01,.01), .019)
	bar(INK, p+Vector3(.025,.01,.01), p+Vector3(-.009,-.058,.01), .019)


func ring(col: String, p: Vector3, radius: float, width: float, upright := false) -> void:
	for i in 24:
		var a := Vector2.from_angle(i*TAU/24)*radius
		var b := Vector2.from_angle((i+1)*TAU/24)*radius
		var color := CREAM if upright and i%6 < 2 else col
		bar(color, p+Vector3(a.x,a.y,0) if upright else p+Vector3(a.x,0,a.y),
			p+Vector3(b.x,b.y,0) if upright else p+Vector3(b.x,0,b.y), width)
