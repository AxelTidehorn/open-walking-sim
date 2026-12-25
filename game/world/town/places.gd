# The first (town) tile, in the same metres as the walker. Try a bounded
# number of sites and leave an asset out when there is no suitable site.
extends RefCounted

const Models := preload("models.gd")
const SIZE := Models.SIZE
const FIELD := [3,4232,4233]

var world: WorldView
var g: WorldGenerator
var rng := RandomNumberGenerator.new()
var sites := []
var counts := {}
var limit: float
var why := ""  # why the last clear() or fits() said no
var rejects := {}  # kind -> {reason: tries}, the placements that fell through (handbook part 2, 21.6)


func here(p: Vector2, k: int) -> void: rng.seed = Pick.u32(318219, roundi(p.x * 10), roundi(p.y * 10), k)  # as WorldGenerator.here: what is drawn next depends on this spot only


func plan(view: WorldView) -> Array:
	world = view
	g = view.gen
	limit = view.tiles[0].half-10
	for kind in SIZE: counts[kind] = 0
	graveyards()
	driveways()
	yards()
	rivers()
	worksites()
	roadsides()
	centre()
	fields()
	lakeside()
	plots()  # last, so the rest of the town keeps its draws
	outhouses()  # no draws
	return sites


func clear(p: Vector2, drive := false, crossing := false) -> bool:
	why = "edge"
	if maxf(absf(p.x),absf(p.y))>limit: return false
	why = "occupied"
	if world.blocked(p.x,p.y): return false
	why = "spruce"
	if g.town_tree != null and p.distance_to(g.town_tree) < 3.2: return false
	why = "spawn"
	if p.distance_squared_to(Vector2(world.spawn.x,world.spawn.y))<2.25: return false
	why = "street"
	if not crossing and (g.in_street(p,.16,not drive) or g._in_sight(p)): return false
	why = "water"
	if g._wet(p.x,p.y): return false
	why = "rail"
	var track := g.terrain.near_rail(p)
	return track.is_empty() or track[0]>4


func fits(p: Vector2, size: Vector2, yaw: float, drive := false, tolerance := .14) -> bool:
	if not clear(p,drive): return false
	var h := g.height(p.x,p.y)
	var n := Vector2i((size/.6).ceil())
	for i in n.x+1:
		for j in n.y+1:
			var q := p+((Vector2(float(i)/n.x,float(j)/n.y)-Vector2(.5,.5))*size).rotated(-yaw)
			if not clear(q,drive): return false
			if absf(g.height(q.x,q.y)-h)>tolerance:
				why = "slope"
				return false
	return true


func tried(kind: String, ok: bool, reason := "") -> bool:  # count a placement that fell through, and why
	if not ok:
		var r: String = reason if reason else why
		if not rejects.has(kind): rejects[kind] = {}
		rejects[kind][r] = rejects[kind].get(r, 0) + 1
	return ok


func report() -> String:  # placed / turned down by reason, per kind
	var keys := rejects.keys()
	keys.sort()
	var out := []
	for k in keys:
		var parts := []
		for r in rejects[k]: parts.append("%s %d" % [r, rejects[k][r]])
		out.append("%s: %d placed, %s" % [k, counts.get(k, 0), ", ".join(parts)])
	return "\n".join(out)


func house_at(p: Vector2, far := 25.0) -> int:  # the house nearest p by its walls: whose garden p is in, roughly (-1: none within far)
	var best := far
	var who := -1
	for c in g._cells(Rect2(p, Vector2.ZERO).grow(far)):
		for i in g.solid_grid.get(c, []):
			if g.solid_kind[i] != "house": continue
			var poly: PackedVector2Array = g.out.solids[i]
			for j in poly.size():
				var d := WorldGenerator.seg_dist(p, poly[j], poly[(j + 1) % poly.size()])
				if d < best:
					best = d
					who = i
	return who


func own_drive(i: int, centre: Vector2) -> Array:  # [road end, inner end] of the driveway into house i's plot, or []
	for c in g._cells(Rect2(centre, Vector2.ZERO).grow(20)):
		for drive in g.drive_grid.get(c, []):
			if drive[1].distance_to(centre) < 25 and house_at(drive[1]) == i: return drive
	return []


func near_cover(q: Vector2, n: Vector2, classes) -> bool:  # land cover of this kind 8-40 m behind the verge
	for d: float in [8.0, 20.0, 40.0]:
		var c := q + n * d
		if classes.has(g.cover_at(c.x, c.y)): return true
	return false


func errand(k: String, q: Vector2, n: Vector2) -> bool:  # a big vehicle stops where its work is (handbook part 1, 17.5 and 20.8)
	if g.cover.is_empty(): return true  # no land cover to go on: as before
	match k:
		"traktor": return near_cover(q, n, FIELD)
		"mjolk": return near_cover(q, n, FIELD) and g.near_building(q.x + n.x * 20, q.y + n.y * 20, 25)
		"timmerbil": return near_cover(q, n, WorldGenerator.CONIFER)
		"sopbil": return g._built_up(q)
	return true


func obstacle(p: Vector2, size: Vector2, yaw: float) -> void:
	var b := {x=p.x,z=p.y,hw=size.x*.5,hl=size.y*.5,r=yaw}
	WorldView._bin(world.obstacle_cells,Rect2(p,Vector2.ZERO).grow(size.length()*.5+.5),WorldView.WALL_CELL,b)


func place(kind: String, p: Vector2, yaw: float, solid := false, y := INF, path := Vector2.ZERO) -> void:
	if solid: obstacle(p,Vector2(.16,.16) if kind=="torkvinda" else SIZE[kind],yaw)
	if y==INF: y = g.height(p.x,p.y)
	sites.append({kind=kind,at=Vector3(p.x,y,p.y),yaw=yaw,path=path})
	counts[kind] += 1


# Staged equipment behind the pavement. Layout entries give the prop,
# metres along the road, metres back from the verge and yaw offset.
const WORKS := [
	[["gravmaskin", -.95, 4.95, 1.33], ["rorpaket", 2.87, 8.19, -.19],
	 ["bygggrind", -2.35, 1.16, -.09], ["bygggrind", .17, 1.16, .09],
	 ["trafikkon", 2.23, 1.33, 0], ["kabeltrumma", -4.27, 1.92, .21]],
	[["hjullastare", -2.53, 4.86, .51], ["byggbod", 2.73, 7.98, -.13],
	 ["byggflak", 3.45, 3.02, -.22], ["trafikkon", 1.13, 1.05, 0]],
	[["byggsignal", -2.42, 1.09, .49], ["bygggrind", 0, 1.46, 0],
	 ["vagmarke", 2.34, 1.08, -.57], ["markvibrator", .81, 3.12, .59],
	 ["sidomarkering", -1.68, 2.21, .22], ["trafikkon", 1.67, .81, 0]]
]


func worksites() -> void:
	var plots := []
	var spawn := Vector2(world.spawn.x,world.spawn.y)
	for road in g.drive_ways:
		if road[0] not in ["service","unclassified","secondary","tertiary"]: continue
		var line: PackedVector2Array = road[1]
		for i in range(1, line.size()):
			var dir := line[i-1].direction_to(line[i])
			for j in range(4, int(line[i-1].distance_to(line[i])), 7):
				var mid := line[i-1] + dir*j
				for side in [-1,1]:
					var n: Vector2 = dir.orthogonal()*side
					var verge := mid + n*WorldGenerator._verge(road,.67)
					var p := verge + n*5
					if not g.industrial.any(func(zone): return zone[1].has_point(p) and WorldGenerator.in_poly(p,zone[0])): continue
					plots.append([verge,atan2(-n.x,-n.y),p.distance_squared_to(spawn)])
	plots.sort_custom(func(a,b): return a[2] < b[2])
	var used: Array[Vector2] = []
	for layout in WORKS:
		for plot in plots:
			if used.any(func(p): return p.distance_to(plot[0]) < 30): continue
			if work_plot(plot[0], plot[1], layout):
				used.append(plot[0])
				break


func work_plot(edge: Vector2, yaw: float, layout: Array) -> bool:
	var group := []
	for prop in layout:
		var p := edge + Vector2(prop[1], -prop[2]).rotated(-yaw)
		var turn: float = yaw + prop[3]
		if not tried(layout[0][0], fits(p, SIZE[prop[0]], turn, false, .137)): return false
		group.append([prop[0],p,turn])
	for prop in group:
		var at: Vector2 = prop[1]
		var turn: float = prop[2]
		place(prop[0], at, turn, prop[0] != "gravmaskin")
		if prop[0] == "gravmaskin":
			# Walk beneath the boom, but stop at the tracks and the bucket.
			obstacle(at + Vector2(0,-1.89).rotated(-turn), Vector2(2.61,3.54), turn)
			obstacle(at + Vector2(.307,2.935).rotated(-turn), Vector2(1.17,1.51), turn)
	return true


func graveyards() -> void:
	for poly in g.graveyards:
		var mine: Array = g.churches.graves.filter(func(it: Array) -> bool: return WorldGenerator.in_poly(it[0],poly))
		for i in range(0,mine.size(),maxi(1,mine.size()/24)):  # a lantern in front of a stone here and there
			var it: Array = mine[i]
			var p: Vector2 = it[0]+Vector2(sin(it[1]),cos(it[1]))*.9
			if fits(p,SIZE.lykta,it[1]): place("lykta",p,it[1],true)


func driveways() -> void:
	var seen := {}
	var kinds := ["slap","husvagn","batslap","epa","postnord","dhl","glassbil"]
	for cell in g.drive_grid.values():
		for d in cell:
			if seen.has(d[0]): continue
			seen[d[0]] = true
			here(d[0], 0)
			var kind: String = kinds[rng.randi_range(0,kinds.size()-1)]
			if counts[kind]>=(4 if kind in ["slap","husvagn","batslap","epa"] else 1): continue
			var dir: Vector2 = d[1].direction_to(d[0])
			var p: Vector2 = d[1]+dir*(.5*SIZE[kind].y+.25)
			var yaw := atan2(dir.x,dir.y)
			if tried(kind, fits(p,SIZE[kind],yaw,true)): place(kind,p,yaw,true)


const BACK := ["vedbod","vaxthus","torkvinda"]  # behind or beside the house, not in the front garden


func yards() -> void:
	var kinds := ["holk","matare","vedbod","vaxthus","torkvinda","gardesgard","katt","klippare","fjaril","humla"]
	for i in g.solid_kind.size():
		if g.solid_kind[i]!="house": continue
		var centre := WorldGenerator._centre(g.out.solids[i])
		here(centre, 1)
		if rng.randf()>.55: continue
		var kind: String = kinds[rng.randi_range(0,kinds.size()-1)]
		if counts[kind]>=12: continue
		var dir := Vector2.from_angle(rng.randf()*TAU)
		var p := centre+dir*rng.randf_range(9,15)
		var yaw := atan2(-dir.x,-dir.y)
		if not tried(kind, house_at(p) == i, "neighbour"): continue  # in this house's garden, not the one next door
		if kind in BACK and not tried(kind, not g.in_street(p, 6), "front"): continue
		if kind=="klippare":
			for k in 8:  # a mower needs a 5 m strip of lawn, and sheds and trees leave few: look round the house for one
				if house_at(p) == i and tried(kind, fits(p,Vector2(.81,5),yaw)):
					place(kind,p+dir*2,yaw,false,INF,-dir*4)
					break
				dir = dir.rotated(TAU / 8)
				p = centre+dir*centre.distance_to(p)
				yaw = atan2(-dir.x,-dir.y)
		elif kind in ["fjaril","humla"]:
			if tried(kind, clear(p)): place(kind,p,yaw,false,g.height(p.x,p.y)+.79)
		elif tried(kind, fits(p,SIZE[kind],yaw)):
			place(kind,p,yaw,kind!="katt")
			if kind=="gardesgard": place("katt",p,yaw,false,g.height(p.x,p.y)+1.171)


func roadsides() -> void:
	var small := ["atervinning","anslag","trafo","postnord","dhl","glassbil"]
	var large := ["timmerbil","sopbil","mjolk","traktor"]
	for road in g.drive_ways:
		var cls: String = road[0]
		var line: PackedVector2Array = road[1]
		here(line[0]+line[-1], 2)
		var next := rng.randf_range(6,37)
		for i in line.size()-1:
			var a := line[i]
			var dir := a.direction_to(line[i+1])
			var length := a.distance_to(line[i+1])
			while next<length:
				var q := a+dir*next
				next += 37
				var n := dir.orthogonal()*(1 if rng.randf()<.5 else -1)
				var verge := WorldGenerator._verge(road,.74)
				var rural := cls in ["secondary","tertiary","unclassified"]
				var pool := large if rural or cls=="service" else small
				var k: String = pool[rng.randi_range(0,pool.size()-1)]
				if counts[k]<(5 if k in ["anslag","mjolk","trafo"] else 1) and tried(k, errand(k,q,n), "no errand"):
					var faces: bool = SIZE[k].x>SIZE[k].y
					var yaw := atan2(-n.x,-n.y) if faces else atan2(dir.x,dir.y)
					var p := q+n*(verge+.5*minf(SIZE[k].x,SIZE[k].y)+.6)
					if tried(k, fits(p,SIZE[k],yaw,false,.19)): place(k,p,yaw,true)
				if counts.hare<11 and cls!="service" and rng.randf()<.12:
					var v := n*(verge+1.4)
					if lane(q-v,v*2,true): place("hare",q-v,atan2(n.x,n.y),false,INF,v*2)
			next -= length


# Each block has a preferred kind of business, then offsets parallel to
# the road and back from the kerb. Leave the pavement free for walkers.
const CENTRE := [
	{near = ["restaurant","cafe"], props = [
		["kafebord", -1.53, 3.26, -.21], ["kafebord", 1.53, 3.26, .24],
		["blomlada", -1.53, 1.28, 0], ["glasskylt", 2.71, 1.23, -.28]]},
	{near = ["shop"], prefer = "supermarket", props = [
		["pantstation", -.92, 1.99, 0], ["kundvagnar", 1.17, 1.97, -.09]]},
	{near = ["station","fast_food"], props = [
		["korvkiosk", 0, 3.79, 0], ["korvmeny", -2.31, 1.52, .31], ["stabord", 2.84, 1.75, 0]]},
	{near = ["shop","marketplace"], props = [
		["torgstand", -.68, 3.14, 0], ["snittblommor", 1.91, 2.48, -.35]]}
]


func centre() -> void:
	var used: Array[Vector2] = []
	for block in CENTRE:
		var options := []
		for poi in g.poi:
			if poi[0] not in block.near: continue
			var target := Vector2(poi[2], poi[3])
			if poi[0] == "shop" and not central_shop(target): continue
			var preferred: bool = block.has("prefer") and block.prefer in poi[1].to_lower()
			shop_verges(options, target, preferred)
		options.sort_custom(func(a, b): return a[2] < b[2])
		for option in options:
			var edge: Vector2 = option[0]
			if used.any(func(p): return p.distance_to(edge) < 19): continue
			if frontage(edge, option[1], block.props):
				used.append(edge)
				break


func central_shop(target: Vector2) -> bool:
	for poi in g.poi:
		if poi[0] in ["restaurant","station","cafe"] and target.distance_to(Vector2(poi[2],poi[3])) < 180:
			return true
	return false


func shop_verges(options: Array, target: Vector2, preferred: bool) -> void:
	const RADIUS := 65.0
	for road in g.drive_ways:
		var line: PackedVector2Array = road[1]
		var verge := WorldGenerator._verge(road, .65)
		for i in range(1, line.size()):
			var a := line[i-1]
			var b := line[i]
			if WorldGenerator.seg_dist(target, a, b) > RADIUS+verge: continue
			var dir := a.direction_to(b)
			var n := dir.orthogonal()
			if (target-a).dot(n) < 0: n = -n
			for j in range(0, ceili(a.distance_to(b)), 3):
				var edge := a + dir*j + n*verge
				var d := edge.distance_to(target)
				if d <= RADIUS:
					options.append([edge, atan2(-n.x,-n.y), d-RADIUS if preferred else d])


func frontage(edge: Vector2, yaw: float, layout: Array) -> bool:
	var group := []
	for prop in layout:
		var p := edge + Vector2(prop[1], -prop[2]).rotated(-yaw)
		var turn: float = yaw + prop[3]
		if not tried(layout[0][0], fits(p, SIZE[prop[0]], turn, false, .105)): return false
		if prop[0] in ["korvkiosk","torgstand","pantstation"]:
			var front := p + Vector2(0, SIZE[prop[0]].y*.5+.7).rotated(-turn)
			if not tried(layout[0][0], clear(front), "approach"): return false
		group.append([prop[0],p,turn])
	for prop in group:
		place(prop[0], prop[1], prop[2], prop[0] != "kafebord")
		if prop[0] == "kafebord": obstacle(prop[1], Vector2(2.13, .94), prop[2])
	return true


func lane(p: Vector2, path: Vector2, crossing: bool) -> bool:
	var steps := ceili(path.length()/.49)
	var last := g.height(p.x,p.y)
	for i in steps+1:
		var q := p+path*(float(i)/steps)
		if not clear(q,false,crossing and i>1 and i<steps-1): return false
		var h := g.height(q.x,q.y)
		if absf(h-last)>.26: return false
		last = h
	return true


func fields() -> void:
	if g.cover.is_empty(): return
	here(Vector2.ZERO, 3)
	for trial in 2500:
		if counts.hage>=4 and counts.radjur>=9: break
		var p := Vector2(rng.randf_range(-limit,limit),rng.randf_range(-limit,limit))
		if g.cover_at(p.x,p.y) not in FIELD or not clear(p): continue
		if g.crop_at(p) not in [-1,0,7]: continue  # grazing and deer on ley or pasture, not in a standing crop
		if counts.hage<4 and trial%4==0 and fits(p,SIZE.hage,0,false,.18):
			place("hage",p,0)
			var kind := "ko" if counts.hage%2 else "hast"
			for s in [-1,1]:
				obstacle(p+Vector2(0,6*s),Vector2(12,.11),0)
				obstacle(p+Vector2(6*s,0),Vector2(.11,12),0)
				place(kind,p+Vector2(2*s,s),rng.randf()*TAU)
			continue
		if counts.radjur>=9: continue
		for j in 8:
			var path := Vector2.from_angle(j*TAU/8)*22
			var q := p+path
			if not WorldGenerator.CONIFER.has(g.cover_at(q.x,q.y)): continue
			if lane(p,path,false):
				place("radjur",p,atan2(path.x,path.y),false,INF,path)
				break
	farms()


# Local X across the verge, distance into the field, turn from facing the road.
const FARMS := [
	[["gardsbod", 0, 3.8, 0], ["griffel", -2.35, 1.45, .38],
	 ["appellador", 2.46, 3.09, -.16], ["blomtunna", -1.86, 2.92, .13]],
	[["honung", 0, 2, .08], ["bikupor", -3.72, 6.8, .51]],
	[["balvagn", 0, 5, 1.48], ["hassja", -5.44, 9.2, -.21]],
	[["vattentank", 0, 4.5, 1.85], ["ensilage", 4.95, 6.3, -.25]]
]


func farms() -> void:
	var plots := []
	var spawn := Vector2(world.spawn.x, world.spawn.y)
	for road in g.drive_ways:
		if road[0] not in ["unclassified", "tertiary", "secondary", "service", "track"]: continue
		var line: PackedVector2Array = road[1]
		for i in range(1, line.size()):
			var dir := line[i-1].direction_to(line[i])
			var length := line[i-1].distance_to(line[i])
			for step in range(4, int(length), 12):
				var road_point := line[i-1] + dir * step
				for side in [-1, 1]:
					var n: Vector2 = dir.orthogonal() * side
					var edge := road_point + n * WorldGenerator._verge(road, .7)
					var centre := edge + n * 4
					var field := edge + n * 18
					# Require cropland (NMD 3) behind the verge, even on a grassy margin.
					if g.cover_at(field.x, field.y) != 3: continue
					if g.near_building(centre.x, centre.y, 14): continue
					if g.cover_at(centre.x, centre.y) not in FIELD: continue
					plots.append([edge, atan2(-n.x, -n.y), centre.distance_squared_to(spawn)])
	plots.sort_custom(func(a, b): return a[2] < b[2])
	var used: Array[Vector2] = []
	for layout in FARMS:
		for plot in plots:
			if used.any(func(p): return p.distance_to(plot[0]) < 190): continue
			if farm_plot(plot[0], plot[1], layout):
				used.append(plot[0])
				break


func farm_plot(edge: Vector2, yaw: float, layout: Array) -> bool:
	var group := []
	for prop in layout:
		var p := edge + Vector2(prop[1], -prop[2]).rotated(-yaw)
		var angle: float = yaw + prop[3]
		if g.cover_at(p.x, p.y) not in FIELD: return false
		if g.crop_at(p) not in [-1, 0, 7]: return false  # on ley or the headland, not among grain, maize or potatoes (Crops)
		var size: Vector2 = SIZE[prop[0]]
		if not tried(layout[0][0], fits(p, size, angle, false, .115)): return false
		# Field animals already have routes. Keep the new solid props off them.
		for site in sites:
			if site.path == Vector2.ZERO: continue
			var start := Vector2(site.at.x, site.at.z)
			if WorldGenerator.seg_dist(p, start, start + site.path) < size.length()*.5 + .6: return false
		group.append([prop[0], p, angle])
	for prop in group:
		place(prop[0], prop[1], prop[2], true)
	return true


func rivers() -> void:
	here(Vector2.ZERO, 5)
	for river in g.terrain.water_lines:
		if river[1]<3.5: continue
		var line: PackedVector2Array = river[0]
		var last := Vector2.INF
		for i in range(1,line.size()-1):
			var p := line[i]
			if p.distance_to(last)<62 or maxf(absf(p.x),absf(p.y))>limit: continue
			var w := g.terrain.near_water(p)
			if w.is_empty() or w[0]>-1 or g.in_street(p,10) or g.on_deck(p,12): continue
			last = p
			var dir := line[i-1].direction_to(line[i+1])
			var n := dir.orthogonal()*(1 if rng.randf()<.5 else -1)
			var y: float = w[1]
			if counts.fisk<17: place("fisk",p,atan2(dir.x,dir.y),false,y)
			if counts.trollslanda<18: place("trollslanda",p+n*2,0,false,y+.46)
			if counts.brygga>=5: continue
			var shore := p-n*float(w[0])
			for j in 3:
				var sample := g.terrain.near_water(shore)
				if sample.is_empty(): break
				shore -= n*float(sample[0])
			var foot := shore+n*1.32
			if g.in_street(foot,2) or world.blocked(foot.x,foot.y) or absf(g.height(foot.x,foot.y)-y-.27)>.35: continue
			var boat := shore-n*2.85+dir*2.43
			var room := true
			for offset in [-2,0,2]:
				var depth := g.terrain.near_water(boat+dir*offset)
				if depth.is_empty() or depth[0]>-1 or absf(depth[1]-y)>.12: room = false
			if not room: continue
			place("brygga",shore,atan2(-n.x,-n.y),false,y)
			g.add_dock(shore+n*.55,shore-n*3.1,y+.361)
			place("eka",boat,atan2(dir.x,dir.y),false,y)


func plots() -> void:  # a few trailers, caravans and boat trailers on the lawn beside a house's driveway, drawbar towards the road
	var kinds := ["slap","husvagn","batslap"]
	var left := 10
	var houses := []  # [a number of its own, index, centre]: taken in that order, so another house gone does not change who is asked
	for i in g.solid_kind.size():
		if g.solid_kind[i]!="house": continue
		var c := WorldGenerator._centre(g.out.solids[i])
		houses.append([WorldGenerator._hash(c.x,c.y,143), i, c])
	houses.sort()
	for house in houses.slice(0, 400):
		if left == 0: return
		var i: int = house[1]
		here(house[2], 6)
		var kind: String = kinds[rng.randi_range(0,kinds.size()-1)]
		var centre: Vector2 = house[2]
		var first := 1.0 if rng.randf()<.5 else -1.0
		var drive := own_drive(i, centre)  # backed in from the plot's own driveway (handbook part 1, 7.7)
		if not tried(kind, not drive.is_empty(), "no way in"): continue
		var out: Vector2 = drive[1].direction_to(drive[0])
		var yaw := atan2(out.x,out.y)
		var size: Vector2 = SIZE[kind]
		for side in [first,-first]:
			var p: Vector2 = drive[1]+out*(.5*size.y-1)+out.orthogonal()*side*(1.5+.5*size.x+.5)
			if not tried(kind, house_at(p) == i, "neighbour"): continue
			if not tried(kind, clear(p+out*(.5*size.y+1.2),true), "hitch"): continue
			if tried(kind, fits(p,size,yaw)):
				place(kind,p,yaw,true)
				left -= 1
				break


# A woodshed on some plots where the map shows no outbuilding, more often by old houses (Region.OUTHOUSE). It is just under 8 m², which is where
# tools/lm_buildings.py stops, so it never contradicts the map; mapped outbuildings stay where they are. The region's plan says where on the plot.
func outhouses() -> void:
	var where: String = g.region_plan.get("outhouses", "")
	if where == "": return
	var has := {}  # houses that yards() gave one
	for s in sites: if s.kind == "vedbod": has[house_at(Vector2(s.at.x, s.at.z))] = true
	for i in g.yard:
		var look: Dictionary = g.solid_look[i]
		if look.get("kind", "") != "house" or g.sheds.has(i) or has.has(i): continue
		var c := WorldGenerator._centre(g.out.solids[i])
		if WorldGenerator._hash(c.x, c.y, 135) >= Region.OUTHOUSE[look.age]: continue
		var ok := false
		why = "no side"
		for s in outhouse_spots(i, where):
			var p: Vector2 = s[1]
			var yaw := atan2(s[2].x, s[2].y)
			if house_at(p) != i: why = "neighbour"; continue
			if where != "on_street" and g.in_street(p, 6): why = "front"; continue
			if not fits(p, SIZE.vedbod, yaw) or not clear(p + s[2] * (SIZE.vedbod.y / 2 + 1.0)): continue  # and room to stand at the door
			place("vedbod", p, yaw, true)
			ok = true
			break
		tried("vedbod", ok)


func outhouse_spots(i: int, where: String) -> Array:  # [cost, point, the way the door faces], the best first: along the back, a side or the street
	var c := WorldGenerator._centre(g.out.solids[i])
	var plot: PackedVector2Array = g.yard[i][0]
	var street: Vector2 = (g.yard[i][1] - c).normalized()
	var spots := []
	for k in plot.size():
		var a := plot[k]
		var b := plot[(k + 1) % plot.size()]
		var u := a.direction_to(b)
		var n := u.orthogonal()
		if not WorldGenerator.in_poly((a + b) / 2 + n * .2, plot): n = -n
		var facing := -n.dot(street)  # 1: the side by the street, -1: the back
		if (absf(facing) > .7) if where == "in_yard" else (facing < .7) if where == "on_street" else (facing > -.7): continue
		var length := a.distance_to(b)
		for s in range(3, int(length) - 2):  # deep in the yard, or near a corner
			var p := a + u * s + n * (SIZE.vedbod.y / 2 + .8)
			spots.append([(p - c).dot(street) if where == "in_yard" else minf(s, length - s), p, n])
	spots.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return spots


# Grouped around a clear approach to the water. Offsets in metres along
# shore and inland, then the turn from facing the water. Try both banks.
const BEACH := [
	["badhytt", -3.1, 7.1, .14], ["kanotstall", 3.64, 6.78, -.21],
	["livboj", -1.93, 3.47, .39], ["badskylt", 1.19, 9.18, PI]
]
const CAMP := [
	["vindskydd", -2.04, 8.86, .17], ["grill", -1.49, 4.81, 0],
	["talt", 4.02, 8.62, -.7], ["rastbord", 2.67, 4.57, -.31],
	["ledmarke", 1.14, 11.55, PI]
]


func lakeside() -> void:
	var banks := []
	var spawn := Vector2(world.spawn.x, world.spawn.y)
	for lake in g.terrain.wpolys:
		var line: PackedVector2Array = lake[0]
		var inward := 1.0 if Geometry2D.is_polygon_clockwise(line) else -1.0
		var last := Vector2.INF
		for i in range(2, line.size() - 2):
			var p := line[i]
			if p.distance_to(last) < 5 or maxf(absf(p.x), absf(p.y)) > limit - 16: continue
			last = p
			var n := line[i-2].direction_to(line[i+2]).orthogonal() * inward
			if g.on_deck(p, 18) or g.in_street(p, 6): continue
			if not clear_of_graves(p - n * 6): continue
			banks.append([p, n, p.distance_squared_to(spawn)])
	banks.sort_custom(func(a, b): return a[2] < b[2])
	var beach := Vector2.INF
	for bank in banks:
		var p: Vector2 = bank[0]
		var n: Vector2 = bank[1]
		var raft := p + n * 10
		var water := g.terrain.near_water(raft)
		if water.is_empty() or water[0] > -3.2 or not g.terrain.in_water_area(raft): continue
		if g.in_street(raft, 5) or g.on_deck(raft, 7): continue
		if not clear_of_graves(raft) or not clearing(p, n, BEACH): continue
		place("badflotte", raft, atan2(-n.x, -n.y), false, water[1])
		# Overlap the rounded jetty strips to cover the square raft.
		for strip in [-1, 0, 1]:
			var centre: Vector2 = raft + n.orthogonal() * (.65 * strip)
			g.add_dock(centre - n * .65, centre + n * .65, water[1] + .362)
		beach = p
		break
	for bank in banks:
		if bank[2] < 500 * 500 or beach.distance_to(bank[0]) < 160: continue
		if clearing(bank[0], bank[1], CAMP): break


func clear_of_graves(p: Vector2) -> bool:
	for poly: PackedVector2Array in g.graveyards:
		if WorldGenerator.in_poly(p, poly): return false
		for i in poly.size():
			if WorldGenerator.seg_dist(p, poly[i-1], poly[i]) < 32: return false
	return true


func clearing(shore: Vector2, water: Vector2, layout: Array) -> bool:
	var yaw := atan2(water.x, water.y)
	if not clear(shore - water * 5): return false
	if not g.terrain.in_water_area(shore + water * 2): return false
	# Reject steep or occupied centres before checking each footprint.
	# Reserve the whole group only once every piece fits.
	for side in [-1, 1]:
		var group := []
		for row in layout:
			var p := shore + Vector2(row[1] * side, -row[2]).rotated(-yaw)
			var angle: float = yaw + row[3] * side
			if world.blocked(p.x, p.y) or g.in_street(p, .4): break
			var span: Vector2 = SIZE[row[0]] * .5
			var h := g.height(p.x, p.y)
			var corner := p + span.rotated(-angle)
			if absf(g.height(corner.x, corner.y) - h) > .105: break
			group.append([row[0], p, angle])
		if group.size() != layout.size(): continue
		if not group.all(func(a): return fits(a[1], SIZE[a[0]], a[2], false, .105)): continue
		for prop in group:
			place(prop[0], prop[1], prop[2], prop[0] != "vindskydd")
			if prop[0] == "vindskydd":
				for s in [-1, 1]:
					obstacle(prop[1] + Vector2(s * 1.86, 0).rotated(-prop[2]), Vector2(.16, 2.81), prop[2])
				obstacle(prop[1] + Vector2(0, -1).rotated(-prop[2]), Vector2(3.76, .68), prop[2])
		return true
	return false
