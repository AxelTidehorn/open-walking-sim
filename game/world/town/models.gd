extends RefCounted

const Outdoors := preload("outdoors.gd")
const Props := preload("props.gd")
const Centrum := preload("centrum.gd")
const Vehicles := preload("vehicles.gd")
const Works := preload("works.gd")
const Hoofed := preload("hoofed.gd")
const Farm := preload("farm.gd")
const Wildlife := preload("wildlife.gd")

# Local X/Z extents in metres, including the drawbar on trailers.
const SIZE := {
	"gardsbod": Vector2(2.94, 1.98), "griffel": Vector2(.76, .68),
	"blomtunna": Vector2(.8, .68), "appellador": Vector2(1.48, .68),
	"bikupor": Vector2(2.05, 1.03), "honung": Vector2(1.1, .84),
	"balvagn": Vector2(2.46, 6.16), "ensilage": Vector2(3.84, 1.48),
	"hassja": Vector2(5.4, 1.38), "vattentank": Vector2(2.12, 4.22),
	"postnord": Vector2(2.48,5.9), "dhl": Vector2(2.48,5.9), "glassbil": Vector2(2.48,5.9),
	"timmerbil": Vector2(2.94,18.3), "sopbil": Vector2(2.94,9.5), "traktor": Vector2(2.55,4.4),
	"gravmaskin": Vector2(2.84,7.44), "hjullastare": Vector2(2.81,6.99),
	"byggbod": Vector2(5.43,3.55), "byggflak": Vector2(3.64,1.98),
	"rorpaket": Vector2(3.93,1.68), "kabeltrumma": Vector2(1.05,1.37),
	"vagmarke": Vector2(1.06,.78), "bygggrind": Vector2(2.42,.73),
	"trafikkon": Vector2(.46,.46), "sidomarkering": Vector2(.49,.81),
	"byggsignal": Vector2(.91,1.08), "markvibrator": Vector2(.65,1.39),
	"epa": Vector2(2.32,5), "slap": Vector2(1.86,4), "batslap": Vector2(1.86,5), "husvagn": Vector2(2.35,6),
	"atervinning": Vector2(5.2,1.6), "anslag": Vector2(2.2,.37), "trafo": Vector2(3.2,2.7),
	"vaxthus": Vector2(3.2,3.6), "vedbod": Vector2(3.2,2.7), "mjolk": Vector2(1.9,.85),
	"korvkiosk": Vector2(3.92, 3.32), "korvmeny": Vector2(.84, .56),
	"stabord": Vector2(.98, .98), "kafebord": Vector2(2.42, 2.42),
	"blomlada": Vector2(2.06, .48), "glasskylt": Vector2(.66, .57),
	"torgstand": Vector2(3.24, 2.26), "snittblommor": Vector2(1.38, 1.12),
	"pantstation": Vector2(2.15, 1.48), "kundvagnar": Vector2(1.25, 2.09),
	"holk": Vector2(.27,.29), "matare": Vector2(.46,.46), "torkvinda": Vector2(3.3,3.3),
	"klippare": Vector2(.67,.84), "sno": Vector2(.07,.07), "lykta": Vector2(.56,.64),
	"gardesgard": Vector2(3.42,.37), "hage": Vector2(12,12), "brygga": Vector2(2,5.6),
	"eka": Vector2(1.6,4.3), "katt": Vector2(.35,.47), "hare": Vector2(.29,.57),
	"radjur": Vector2(.45,1.68), "ko": Vector2(1,3.3), "hast": Vector2(.92,3.35),
	"humla": Vector2(.04,.03), "fjaril": Vector2(.07,.06), "trollslanda": Vector2(.09,.06),
	"fisk": Vector2(1.5,1.5),
	"badhytt": Vector2(2.16, 2.04), "badskylt": Vector2(.64, .18),
	"livboj": Vector2(1.02, .44), "kanotstall": Vector2(4.85, 1.24),
	"badflotte": Vector2(3.2, 3.2), "vindskydd": Vector2(3.98, 2.84),
	"grill": Vector2(1.27, 1.27), "rastbord": Vector2(2.16, 1.85),
	"talt": Vector2(2.46, 2.34), "ledmarke": Vector2(.98, .21)
}

var meshes := {}
var instances := {}
var solid: Material
var light: Material
var coat: Material
var scenes := {}


func _init(world: WorldView) -> void:
	solid = world.material(WorldGenerator.SOLID,false,false)
	light = world.material(17,false,false)
	coat = world.material(WorldGenerator.COAT, false, false)


static func build(kind: String, alternate := false) -> Dictionary:
	assert(SIZE.has(kind))
	var v := Vehicles.new()
	var p := Props.new()
	var a := Wildlife.new()
	match kind:
		"gravmaskin","hjullastare","byggbod","byggflak","rorpaket","kabeltrumma", \
		"vagmarke","bygggrind","trafikkon","sidomarkering","byggsignal","markvibrator":
			return Works.new().make(kind)
		"postnord","dhl","glassbil": v.van(kind)
		"sopbil","timmerbil": v.truck(kind=="timmerbil")
		"traktor": v.tractor()
		"epa": v.epa()
		"slap","husvagn","batslap":
			v.trailer(kind)
			if kind=="batslap":
				p.skiff()
				v.current.v.append_array(Transform3D(Basis(),Vector3(0,.775,-.46))*p.current.v)
				v.current.c.append_array(p.current.c)
		"gardsbod","griffel","blomtunna","appellador","bikupor","honung","balvagn","ensilage","hassja","vattentank":
			return Farm.new().make(kind)
		"atervinning": p.recycling()
		"anslag": p.notice()
		"trafo","vaxthus","vedbod": p.hut(kind)
		"brygga": p.dock()
		"eka": p.skiff()
		"korvkiosk","korvmeny","stabord","kafebord","blomlada","glasskylt","torgstand","snittblommor","pantstation","kundvagnar":
			return Centrum.new().make(kind)
		"gardesgard": p.fence()
		"hage": p.pasture()
		"katt","hare": a.mammal(kind,alternate)
		"humla","fjaril","trollslanda": a.insect(kind)
		"fisk": a.fish()
		"holk","matare","torkvinda","klippare","mjolk","sno","lykta": p.garden(kind)
		_: return Outdoors.new().make(kind)
	if not v.current.v.is_empty(): return v.parts
	if not a.current.v.is_empty(): return a.parts
	return p.parts


func spawn(world: WorldView, kind: String, parent: Node3D, at: Vector3, yaw: float) -> Dictionary:
	var skinned := Hoofed.GRAZE.has(kind)
	var mammal := skinned or Wildlife.COATS.has(kind)
	var alternate := mammal and int(instances.get(kind, 0)) % 2 == 1
	instances[kind] = int(instances.get(kind, 0)) + 1
	var reach := clampf(SIZE[kind].length() * 56, 22, 195)
	var node := Node3D.new()
	node.position = at
	node.rotation.y = yaw
	node.name = kind
	parent.add_child(node)
	if alternate: node.scale = Vector3.ONE * .942
	var pieces := {}
	var actor := {kind=kind, node=node, parts=pieces, origin=at, yaw=yaw, reach=reach}
	if skinned:
		var path := "res://assets/animals/%s%s.glb" % [kind, "_b" if alternate else ""]
		if not scenes.has(path): scenes[path] = load(path)
		var model: Node3D = scenes[path].instantiate()
		node.add_child(model)
		actor.rig = Hoofed.new(model, kind, coat, reach)
		return actor

	var variant := kind+"2" if alternate else kind
	if not meshes.has(variant):
		var parts := build(kind,alternate)
		meshes[variant] = {}
		for key in parts:
			var part: Dictionary = parts[key]
			var mesh := world._mesh(Mesh.PRIMITIVE_TRIANGLES,part.v,part.c)
			mesh.surface_set_material(0, light if key=="flame" else solid)
			meshes[variant][key] = [mesh,part.pivot]
	for key in meshes[variant]:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[variant][key][0]
		mi.position = meshes[variant][key][1]
		mi.visibility_range_end = reach
		mi.name = key
		node.add_child(mi)
		pieces[key] = mi
	return actor
