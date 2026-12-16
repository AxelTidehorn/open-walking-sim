# Specific to the rest pose of npc_base.glb. Keep clothes and hair on one skinned surface.
extends RefCounted

enum Style { TEE, SWEATER, JACKET, SHIRT, SUIT, COAT, DRESS, LONG_SLEEVE_DRESS }
const OUTFIT = preload("res://people/outfit.gdshader")
const SKIN = ["f2c5a1", "dba47e", "c88e66", "a76746", "844c35", "633927"]
const HAIR = ["251e20", "432b25", "714434", "bd8852", "d7b87e", "91422b", "8f8780"]
const TOPS = ["b64d34", "406574", "d7ac52", "415947", "643852", "28435e", "b98470", "357e79", "8d3e40", "d4c9ac"]
const PANTS = ["2c3441", "425775", "695d51", "303938", "756343", "363238"]
const ACCENTS = ["efe5cb", "e4a654", "bbcbd1", "d5dfc2"]

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var indices := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var coords := PackedVector2Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var head: int


func pick(options: Array, rng: RandomNumberGenerator) -> Color:
	return Color(options[rng.randi_range(0, options.size()-1)])


func dress(mi: MeshInstance3D, identity: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = identity
	var mat := ShaderMaterial.new()
	mat.shader = OUTFIT
	var style := posmod(identity, Style.size())
	var cut := rng.randi_range(0, 7)
	if style >= Style.DRESS and cut >= 6: cut -= 3
	var shorts := style == Style.TEE or (style == Style.SWEATER and rng.randf() < .25)
	mat.set_shader_parameter("style", style)
	mat.set_shader_parameter("shorts", shorts)
	mat.set_shader_parameter("beard", style < Style.DRESS and cut != 4 and cut != 5 and rng.randf() < .36)
	var palettes := {"skin": SKIN, "shirt": TOPS, "trousers": PANTS, "hair": HAIR, "shoes": PANTS, "accent": ACCENTS}
	for key in palettes:
		mat.set_shader_parameter(key, pick(palettes[key], rng))
	mat.set_shader_parameter("face", mi.mesh.surface_get_material(0).albedo_texture)
	var data := mi.mesh.surface_get_arrays(0)
	vertices = data[Mesh.ARRAY_VERTEX]
	normals = data[Mesh.ARRAY_NORMAL]
	indices = data[Mesh.ARRAY_INDEX]
	bones = data[Mesh.ARRAY_BONES]
	weights = data[Mesh.ARRAY_WEIGHTS]
	uv = data[Mesh.ARRAY_TEX_UV]
	var waist := rng.randf_range(-.12, .26)
	var shoulders := rng.randf_range(-.13, .12)
	var hips := rng.randf_range(-.06, .16)
	# Vary the silhouette independently of the clothing palette.
	var shape := rng.randf()
	if shape < .4:
		shoulders -= .15
		waist -= .09
		hips += .16
	elif shape > .78:
		waist += .16
		shoulders += .12
	for i in vertices.size():
		var p := vertices[i]
		var y := p.y
		var x := absf(p.x)
		coords.append(Vector2(p.x, y))
		colors.append(Color(1, 1, p.z+.5))
		var arm := smoothstep(.17, .245, x - (1.25-y)*.34) * smoothstep(.79, .9, y)
		# Leave skin at the neckline and hands. Draw the body inside the
		# garment to prevent flicker where several joints influence a vertex.
		if x < .29 and arm < .5 and y > .79 and y < 1.475:
			p.x *= .84
			p.z *= .78
		if arm >= .5 and y > (1.25 if style in [Style.TEE, Style.DRESS] else .995):
			var axis := Vector3(signf(p.x)*(.19+(1.40-y)*.61),y,-.055)
			p = axis.lerp(p,.76)
		if x < .29 and y < .82 and y > .135 and !shorts and style < Style.DRESS:
			var axis := Vector3(signf(p.x)*(.19 - (y-.12)*.11),y,-.04)
			p = axis.lerp(p,.68)
		if y > 1.53 and y < 1.61 and shape < .4:
			p.x *= .86+.14*smoothstep(1.54,1.61,y)
		if y < .135:
			# Tuck the original bare foot inside the closed shoe.
			var ankle := Vector3(signf(p.x)*.19, .092, -.06)
			p = ankle.lerp(p, smoothstep(.05,.135,y))
		vertices[i] = p
	head = -1
	for i in mi.skin.get_bind_count():
		if mi.skin.get_bind_name(i) == &"mixamorig_Head":
			head = i
		if mi.skin.get_bind_name(i) == &"mixamorig_LeftFoot": sneaker(i, 1)
		if mi.skin.get_bind_name(i) == &"mixamorig_RightFoot": sneaker(i, -1)
	assert(head >= 0)
	if style == Style.SUIT: mat.set_shader_parameter("shirt", mat.get_shader_parameter("trousers"))
	if style == Style.SHIRT: mat.set_shader_parameter("shirt",pick(["dde4df","b3c9dc","e9d8c6"],rng))
	outfit(style,shorts,waist*.13,shoulders*.10,hips*.083,rng.randf_range(.078,.095))
	haircut(cut)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = indices
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV2] = coords
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mi.mesh = mesh
	mi.material_override = mat


# An elliptical stack of rings, skinned to the head in bind space.
func locks(center: Vector3, size: Vector3, slot := 1, fringe := false) -> void:
	const N := 10
	var start := vertices.size()
	for j in 6:
		var lat := PI*(j/5.0-.5)
		for i in N:
			var a := TAU*i/N
			var n := Vector3(sin(a)*cos(lat), sin(lat), cos(a)*cos(lat))
			var p := center + size*n
			if fringe and j < 3:
				p.y += maxf(0.,cos(a))*.081*(1.-j/3.)
			vertices.append(p)
			normals.append((n/size).normalized())
			bones.append_array([head,0,0,0])
			weights.append_array([1.,0.,0.,0.])
			colors.append(Color.WHITE)
			coords.append(Vector2(0,-slot))
			uv.append(Vector2.ZERO)
			if j == 0: continue
			var k := start+(j-1)*N+i
			var l := start+(j-1)*N+(i+1)%N
			if j > 1: indices.append_array([k,k+N,l])
			if j < 5: indices.append_array([l,k+N,l+N])


func haircut(cut: int) -> void:
	if cut == 0: return
	var hat := cut >= 6
	locks(Vector3(0,1.705,-.026),Vector3(.101,.09,.124),2 if hat else 1,true)
	match cut:
		2:
			locks(Vector3(-.018,1.747,.028), Vector3(.089,.06,.085))
		3:
			for i in 8:
				var a := TAU*i/8
				locks(Vector3(.069*sin(a),1.715+.012*sin(3*a),-.017+.079*cos(a)),Vector3(.049,.059,.051))
		4:
			locks(Vector3(0,1.567,-.097),Vector3(.105,.156,.064))
			for side in [-1,1]:
				locks(Vector3(side*.081,1.595,-.027),Vector3(.030,.135,.071))
		5:
			locks(Vector3(0,1.765,-.11),Vector3(.069,.073,.068))
		6:
			locks(Vector3(0,1.684,.072),Vector3(.101,.014,.096),2)
		7:
			locks(Vector3(0,1.738,-.025),Vector3(.106,.093,.122),2)
			locks(Vector3(0,1.83,-.019),Vector3(.041,.041,.041),3)


# Shoe outline in the bind pose. The heel, toe and sole rotate with the ankle.
const OUTLINE := [Vector2(-.051,-.14), Vector2(.051,-.14), Vector2(.065,-.095),
	Vector2(.068,.105), Vector2(.052,.15), Vector2(.022,.172),
	Vector2(-.042,.172), Vector2(-.066,.143), Vector2(-.071,.058), Vector2(-.06,-.095)]


static func sole_point(q: Vector2, side: int) -> Vector3:
	return Vector3(side*(.2+.145*q.y+q.x), .002, q.y)


func sneaker(foot: int, side: int) -> void:
	var start := vertices.size()
	var count := OUTLINE.size()
	for j in 5:
		for i in count:
			var q: Vector2 = OUTLINE[i]
			var t := smoothstep(-.068,.131,q.y)
			var y: float = [.002,.029,.054,lerpf(.134,.066,t),.144][j]
			var z: float = q.y if j < 4 else -.06 + .36*q.y
			var x: float = .2 + .145*z + q.x*[1.,1.,.98,.87,.71][j]
			vertices.append(sole_point(q,side) if j == 0 else Vector3(side*x,y,z))
			normals.append(Vector3(side*q.x*2.,.01 if j<3 else .15,q.y).normalized())
			bones.append_array([foot,0,0,0])
			weights.append_array([1.,0.,0.,0.])
			colors.append(Color(1,1,z+.5))
			coords.append(Vector2(side*x,y if j<4 else .129))
			uv.append(Vector2.ZERO)
			if j == 0: continue
			var k := start+(j-1)*count+i
			var l := start+(j-1)*count+(i+1)%count
			var quad := [k,l,k+count,l,l+count,k+count]
			if side < 0: quad.reverse()
			indices.append_array(quad)
	for j in [0,4]:
		var base: int = start+j*count
		for i in range(2,count):
			var tri := [base,base+i-1,base+i]
			if (j == 0) == (side > 0): tri.reverse()
			indices.append_array(tri)


# Each pair of rings is a panel. Vertex colours encode the garment and
# the shade of its seams. The two joint weights vary along each limb.
const N := 12
const LEG := .2
const BODY := .4
const SLEEVE := .6


func ring(center: Vector3, width: float, depth: float, piece: float, joint: int,
		other: int, blend: float, shade := 1., tilt := 0., first := false, skirt := false) -> void:
	var start := vertices.size()
	for i in N:
		var angle := TAU*i/N
		var u := sin(angle)
		var v := cos(angle)
		var radial := Vector3(u*cos(tilt), u*sin(tilt), v)
		var p := center + radial*Vector3(width,width,depth)
		vertices.append(p)
		normals.append(radial)
		coords.append(Vector2(p.x,center.y))
		colors.append(Color(piece,shade,p.z+.5))
		uv.append(Vector2.ZERO)
		if skirt:
			# The hem follows both thighs. Spread the blend across the
			# front and back panels instead of stretching one centre seam.
			var left := smoothstep(-.65,.65,u)
			bones.append_array([0,16,20,0])
			weights.append_array([1.-blend,blend*left,blend*(1.-left),0.])
		else:
			bones.append_array([joint,other,0,0])
			weights.append_array([1.-blend,blend,0.,0.])
		if not first:
			var a := start+i
			var b := start+(i+1)%N
			indices.append_array([a-N,a,b-N,b-N,a,b])


func pants(side: int, shorts: bool, ease: float) -> void:
	var thigh := 16 if side == 1 else 20
	var low := .60 if shorts else .112
	var width := .106 if shorts else ease
	var bottom := Vector3(side*(.15 if shorts else .19),low,.014 if shorts else -.054)
	var joint := thigh if shorts else thigh+1
	ring(bottom,width*.68,width*.72,LEG,joint,0,0.,.5,0.,true)
	ring(bottom,width,width*1.14,LEG,joint,0,0.,.76)
	ring(bottom+Vector3.UP*.024,width,width*1.14,LEG,joint,0,0.)
	if not shorts:
		ring(Vector3(side*.172,.375,-.029),ease+.004,.093,LEG,thigh+1,0,0.)
		ring(Vector3(side*.155,.50,.017),ease+.002,.097,LEG,thigh+1,thigh,.45)
		ring(Vector3(side*.15,.588,.019),.098,.106,LEG,thigh+1,thigh,.92)
	ring(Vector3(side*.123,.752,.003),.111,.126,LEG,thigh,0,.12)
	ring(Vector3(side*.102,.849,.001),.112,.135,LEG,thigh,0,.66)
	ring(Vector3(side*.096,.94,.001),.102,.117,LEG,thigh,0,1.)


func sleeve(side: int, short: bool, loose: float) -> void:
	var upper := 9 if side == 1 else 13
	var lower := upper+1
	var tilt := side*.53
	var cuff := Vector3(side*.276,1.257,-.062) if short else Vector3(side*.444,.994,-.046)
	var joint := upper if short else lower
	var r := .085 if short else .056
	ring(cuff,r*.58,r*.58,SLEEVE,joint,0,0.,.55,tilt,true)
	ring(cuff,r,r,SLEEVE,joint,0,0.,.72,tilt)
	if not short:
		ring(Vector3(side*.422,1.025,-.05),.06,.061,SLEEVE,lower,0,0.,.76,tilt)
		ring(Vector3(side*.41,1.044,-.051),.074+loose,.076+loose,SLEEVE,lower,0,0.,1.,tilt)
		ring(Vector3(side*.322,1.171,-.065),.079+loose,.083+loose,SLEEVE,lower,upper,.48,1.,tilt)
	ring(Vector3(side*.259,1.284,-.058),.089+loose,.096+loose,SLEEVE,upper,0,0.,1.,tilt)
	ring(Vector3(side*.199,1.403,-.045),.092+loose,.106+loose,SLEEVE,upper,upper-1,.46,1.,tilt)
	ring(Vector3(side*.158,1.444,-.043),.047,.078,SLEEVE,upper-1,3,.43,1.,tilt)
	ring(Vector3(side*.113,1.438,-.04),.024,.04,SLEEVE,upper-1,3,.75,1.,tilt)


func outfit(style: int, shorts: bool, waist: float, shoulders: float, hips: float, ease: float) -> void:
	var dress := style >= Style.DRESS
	var long_coat := style == Style.COAT
	var loose := .014 if style in [Style.SWEATER, Style.JACKET, Style.COAT] else 0.
	for side in [-1,1]:
		if not dress: pants(side,shorts,ease)
		sleeve(side,style in [Style.TEE, Style.DRESS],loose)
	if not dress and not long_coat:
		ring(Vector3(0,.808,.0),.202+hips,.129,LEG,0,0,0.,.88,0.,true)
		ring(Vector3(0,.906,.0),.219+hips,.152,LEG,0,0,0.)
		ring(Vector3(0,1.032,.0),.189+hips,.136,LEG,0,1,.21)
	var hem: float = [.946,.927,.88,1.01,.874,.574,.559,.673][style]
	var width := .226+hips+loose
	var depth := .166+loose
	if dress or long_coat:
		width += .102 if dress else .075
		depth += .062
	var follow := .86 if hem < .7 else 0.
	ring(Vector3(0,hem,.0),width-.026,depth-.025,BODY,0,0,follow,.48,0.,true,true)
	ring(Vector3(0,hem,.0),width,depth,BODY,0,0,follow,.78,0.,false,true)
	ring(Vector3(0,hem+.026,.0),width,depth,BODY,0,0,follow,1.,0.,false,true)
	if dress or long_coat:
		ring(Vector3(0,.833,.0),.255+hips,.188,BODY,0,0,.28,1.,0.,false,true)
		ring(Vector3(0,.943,.0),.229+hips,.165,BODY,0,0,0.)
	var middle := .199+waist+loose
	if dress: middle -= .023
	ring(Vector3(0,1.107,-.004),middle,.145+waist*.6+loose,BODY,1,0,.13)
	ring(Vector3(0,1.304,-.009),.224+shoulders+loose,.168+loose,BODY,2,3,.42)
	ring(Vector3(0,1.403,-.025),.249+shoulders+loose,.152+loose,BODY,3,2,.09)
	ring(Vector3(0,1.473,-.032),.152,.107,BODY,3,4,.34)
	ring(Vector3(0,1.493,-.035),.085,.078,BODY,3,4,.72,.74)
	if style >= Style.JACKET and style <= Style.COAT:
		ring(Vector3(0,1.526,-.035),.092,.085,BODY,3,4,.9,.91)
