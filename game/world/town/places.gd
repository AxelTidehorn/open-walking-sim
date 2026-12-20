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
	centre()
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
		var verge := WorldGenerator._verge(road[0], .65)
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
		if not fits(p, SIZE[prop[0]], turn, false, .105): return false
		if prop[0] in ["korvkiosk","torgstand","pantstation"]:
			var front := p + Vector2(0, SIZE[prop[0]].y*.5+.7).rotated(-turn)
			if not clear(front): return false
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
