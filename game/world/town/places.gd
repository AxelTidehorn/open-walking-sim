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


func plan(view: WorldView) -> Array:
	world = view
	g = view.gen
	limit = view.tiles[0].half-10
	rng.seed = 318219
	for kind in SIZE: counts[kind] = 0
	graveyards()
	driveways()
	yards()
	rivers()
	roadsides()
	fields()
	return sites


func clear(p: Vector2, drive := false, crossing := false) -> bool:
	if maxf(absf(p.x),absf(p.y))>limit or world.blocked(p.x,p.y): return false
	if p.distance_squared_to(Vector2(world.spawn.x,world.spawn.y))<2.25: return false
	if not crossing and (g.in_street(p,.16,not drive) or g._in_sight(p)): return false
	if g._wet(p.x,p.y): return false
	var track := g.terrain.near_rail(p)
	return track.is_empty() or track[0]>4


func fits(p: Vector2, size: Vector2, yaw: float, drive := false, tolerance := .14) -> bool:
	if not clear(p,drive): return false
	var h := g.height(p.x,p.y)
	var n := Vector2i((size/.6).ceil())
	for i in n.x+1:
		for j in n.y+1:
			var q := p+((Vector2(float(i)/n.x,float(j)/n.y)-Vector2(.5,.5))*size).rotated(-yaw)
			if not clear(q,drive) or absf(g.height(q.x,q.y)-h)>tolerance: return false
	return true


func obstacle(p: Vector2, size: Vector2, yaw: float) -> void:
	var b := {x=p.x,z=p.y,hw=size.x*.5,hl=size.y*.5,r=yaw}
	WorldView._bin(world.obstacle_cells,Rect2(p,Vector2.ZERO).grow(size.length()*.5+.5),WorldView.WALL_CELL,b)


func place(kind: String, p: Vector2, yaw: float, solid := false, y := INF, path := Vector2.ZERO) -> void:
	if solid: obstacle(p,Vector2(.16,.16) if kind=="torkvinda" else SIZE[kind],yaw)
	if y==INF: y = g.height(p.x,p.y)
	sites.append({kind=kind,at=Vector3(p.x,y,p.y),yaw=yaw,path=path})
	counts[kind] += 1


func graveyards() -> void:
	for poly in g.graveyards:
		var centre := WorldGenerator._centre(poly)
		for row in 4:
			for col in 6:
				var p := centre+Vector2((col-2.5)*1.8,(row-1.5)*3.1)
				if WorldGenerator.in_poly(p,poly) and fits(p,SIZE.lykta,0): place("lykta",p,0,true)


func driveways() -> void:
	var seen := {}
	var kinds := ["slap","husvagn","batslap","epa","postnord","dhl","glassbil"]
	for cell in g.drive_grid.values():
		for d in cell:
			if seen.has(d[0]): continue
			seen[d[0]] = true
			var kind: String = kinds[rng.randi_range(0,kinds.size()-1)]
			if counts[kind]>=(4 if kind in ["slap","husvagn","batslap","epa"] else 1): continue
			var dir: Vector2 = d[1].direction_to(d[0])
			var p: Vector2 = d[1]+dir*(.5*SIZE[kind].y+.25)
			var yaw := atan2(dir.x,dir.y)
			if fits(p,SIZE[kind],yaw,true): place(kind,p,yaw,true)


func yards() -> void:
	var kinds := ["holk","matare","vedbod","vaxthus","torkvinda","gardesgard","katt","klippare","fjaril","humla"]
	for i in g.solid_kind.size():
		if g.solid_kind[i]!="house" or rng.randf()>.55: continue
		var kind: String = kinds[rng.randi_range(0,kinds.size()-1)]
		if counts[kind]>=12: continue
		var centre := WorldGenerator._centre(g.out.solids[i])
		var dir := Vector2.from_angle(rng.randf()*TAU)
		var p := centre+dir*rng.randf_range(9,15)
		var yaw := atan2(-dir.x,-dir.y)
		if kind=="klippare":
			if fits(p,Vector2(.81,5),yaw): place(kind,p+dir*2,yaw,false,INF,-dir*4)
		elif kind in ["fjaril","humla"]:
			if clear(p): place(kind,p,yaw,false,g.height(p.x,p.y)+.79)
		elif fits(p,SIZE[kind],yaw):
			place(kind,p,yaw,kind!="katt")
			if kind=="gardesgard": place("katt",p,yaw,false,g.height(p.x,p.y)+1.171)


func roadsides() -> void:
	var small := ["atervinning","anslag","trafo","postnord","dhl","glassbil"]
	var large := ["timmerbil","sopbil","mjolk","traktor"]
	for road in g.drive_ways:
		var cls: String = road[0]
		var line: PackedVector2Array = road[1]
		var next := rng.randf_range(6,37)
		for i in line.size()-1:
			var a := line[i]
			var dir := a.direction_to(line[i+1])
			var length := a.distance_to(line[i+1])
			while next<length:
				var q := a+dir*next
				next += 37
				var n := dir.orthogonal()*(1 if rng.randf()<.5 else -1)
				var verge := WorldGenerator._verge(cls,.74)
				var rural := cls in ["secondary","tertiary","unclassified"]
				if rural and counts.sno<210:
					for s in [-1,1]:
						var stake: Vector2 = q+n*s*verge
						if clear(stake): place("sno",stake,0)
				var pool := large if rural or cls=="service" else small
				var k: String = pool[rng.randi_range(0,pool.size()-1)]
				if counts[k]<(5 if k in ["anslag","mjolk","trafo"] else 1):
					var faces: bool = SIZE[k].x>SIZE[k].y
					var yaw := atan2(-n.x,-n.y) if faces else atan2(dir.x,dir.y)
					var p := q+n*(verge+.5*minf(SIZE[k].x,SIZE[k].y)+.6)
					if fits(p,SIZE[k],yaw,false,.19): place(k,p,yaw,true)
				if counts.hare<11 and cls!="service" and rng.randf()<.12:
					var v := n*(verge+1.4)
					if lane(q-v,v*2,true): place("hare",q-v,atan2(n.x,n.y),false,INF,v*2)
			next -= length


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
	for trial in 2500:
		if counts.hage>=4 and counts.radjur>=9: break
		var p := Vector2(rng.randf_range(-limit,limit),rng.randf_range(-limit,limit))
		if g.cover_at(p.x,p.y) not in FIELD or not clear(p): continue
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
					var edge := road_point + n * WorldGenerator._verge(road[0], .7)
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
		var size: Vector2 = SIZE[prop[0]]
		if not fits(p, size, angle, false, .115): return false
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
