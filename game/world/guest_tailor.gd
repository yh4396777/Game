extends RefCounted
## UV patches measured on each resident's standing pose. A visitor never
## borrows the owner's face, watch or prosthesis.
const CUT := {
	"tao":[Rect2(177,789,22,24),Rect2(194,965,-55,23)],
	"buyer":[Rect2(161,778,15,36),Rect2(209,967,-62,26)],
	"patrol":[Rect2(202,278,14,26),Rect2(161,461,64,16)],
	"vendor":[Rect2(179,278,20,31),Rect2(224,465,-64,18)]
}
const FACES := {
	"tao":Rect2(502,26,-466,571),
	"buyer":Rect2(1103,43,-470,559),
	"patrol":Rect2(1103,43,-470,559),
	"vendor":Rect2(1705,22,-478,607)
}

# 冠部隆起、后脑余量、领肩厚度、腰围增减、衣摆落差、发式。
# 身份键只取下列有限集合，临时订单编号不会增加缓存条目。
const CUTS := {
	"tao":[1,2,3,-3,7,"short"],
	"vendor":[4,1,7,4,-8,"wool"],
	"porter":[2,1,1,5,-12,"short"],
	"john":[4,6,6,4,8,"silver"],
	"bar":[6,6,1,5,22,"bob"],
	"office":[4,1,-2,-6,13,"part"],
	"broker":[-2,0,6,-5,28,"crop"],
	"engineer":[1,1,0,3,-6,"crop"],
	"collector":[6,5,3,-5,24,"knot"],
	"dockworker":[6,3,3,-5,-8,"curl"],
	"notice":[4,2,6,-4,22,"cap"],
	"cen":[3,5,5,-5,-7,"part"],
	"liang":[5,3,3,-2,-2,"wool"],
	"lan":[5,6,0,-5,18,"knot"],
	"steward":[-1,0,2,-4,25,"beard"],
	"baker":[7,8,1,7,18,"bob"],
	"tailor":[3,4,4,-2,28,"knot"],
	"clerk":[5,3,4,-4,12,"cap"],
	"keeper":[2,1,2,8,6,"crop"],
	"family":[5,5,6,-4,16,"wrap"],
	"dealer":[5,6,6,-3,11,"silver"],
	"patrol1":[1,2,7,4,-6,"crop"],
	"patrol2":[5,1,6,-3,-10,"cap"],
	"xiaoman":[4,4,2,-6,4,"knot"],
	"announcer":[1,3,3,1,14,"part"],
	"buyer":[3,1,2,0,0,"short"]
}
static var fitted:Dictionary={}

static func fit(m,look:String) -> void:
	var id:String=look if CUTS.has(look) else m.role
	if id=="patrol": id="patrol1" if look.hash()%2 else "patrol2"
	var key:String=m.role+"/"+id
	var parts:Array[MeshInstance3D]=[m.head.get_node("Skull"),m.spine.get_node("Coat"),m.hips.get_node("Hem")]
	for part in parts:
		if not part.has_meta("pattern"): part.set_meta("pattern",part.mesh)
	if not fitted.has(key):
		var tailored: Array[ArrayMesh]=[]
		for part in parts:
			tailored.append(_shape(part.get_meta("pattern"),part.name,CUTS[id],m.role))
		fitted[key]=tailored
	for i in parts.size(): parts[i].mesh=fitted[key][i]
	preload("res://world/garment_layers.gd").fit(m,id,CUTS[id])

static func _shape(pattern:ArrayMesh,piece:StringName,cut:Array,role:String) -> ArrayMesh:
	var data:Array=pattern.get_meta("cutting_pattern").duplicate(true)
	var xyz:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var crown:float=cut[0]
	var tone:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var paint:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var back:float=cut[1]
	var bulk:float=cut[2]
	var waist:float=cut[3]
	var drop:float=cut[4]
	for i in xyz.size():
		var p:=xyz[i]
		match piece:
			&"Skull":
				var front:=1.-smoothstep(-28.,-7.,p.x)
				var volume:=smoothstep(39.,66.,p.y)
				var nape:=smoothstep(4.,33.,p.x)
				p.x+=back*nape*(1.-.55*volume)
				p.y+=volume*(crown*.52-.032*p.x)+nape*minf(0.,p.y-23.)*back*.043
				p.z*=1.+.017*back*(1.-front)*smoothstep(4.,30.,p.y)
				if cut[5] in ["curl","bob","silver","part"]:
					p.y+=volume*(.64*sin(.24*p.z+.12*p.x)+.53*cos(.25*p.x-.13*p.z))
				elif cut[5] in ["cap","wool","wrap"]:
					var band:=smoothstep(39.,47.,p.y)*(1.-smoothstep(52.,69.,p.y))
					p.z*=1.+band*.13
					p.x+=band*(nape*4.-front*3.)
				if cut[5]=="beard": p.y-=front*6.*(1.-smoothstep(3.,16.,p.y))
				if p.y>=61.:
					# The forehead shader clamps at eye height + 30. Give tall
					# crowns an uncompressed hair patch all the way to the top.
					var atlas:Rect2=FACES[role]
					paint[i].y=(atlas.position.y+atlas.size.y*(.121+.004*absf(p.z)-.013*(p.y-61.)))/887.
					tone[i].a=.1
			&"Coat":
				var shoulder:=smoothstep(68.,114.,p.y)
				var belly:=1.-smoothstep(12.,86.,p.y)
				var dart:=smoothstep(0.,32.,absf(p.x))
				p.x+=signf(p.x)*dart*(bulk*shoulder*.64+waist*belly)
				p.z*=1.+(shoulder*bulk+belly*waist)*.017
				p.y+=bulk*shoulder*(1.-smoothstep(19.,48.,absf(p.z)))
			&"Hem":
				var flare:=smoothstep(0.,23.,-p.y)
				p.z*=1.+waist*.016+flare*drop*.004
				p.x+=signf(p.x)*smoothstep(0.,30.,absf(p.x))*(waist+flare*drop*.2)
				p.y-=flare*(drop+sin(p.z*.086)*2.)
		xyz[i]=p
	data[Mesh.ARRAY_VERTEX]=xyz
	if piece==&"Skull":
		data[Mesh.ARRAY_COLOR]=tone
		data[Mesh.ARRAY_TEX_UV]=paint
		_hair(data,role,cut[5])
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result

# Additional hair masses and visors take paint from the same person's
# portrait and stay on the head mesh. No extra nodes or material passes.
static func _hair(data:Array,role:String,style:String) -> void:
	var shape: Array=[]
	match style:
		"knot":
			shape=[[Vector3(37,21,1),Vector3(14,14,17),Rect2(.10,.16,.16,.36)]]
		"cap":
			shape=[[Vector3(-24,47,0),Vector3(20,3.8,25),Rect2(.34,.08,.51,.073)]]
		"wrap":
			shape=[[Vector3(32,13,-3),Vector3(13,14,14),Rect2(.03,.07,.25,.16)],
				[Vector3(39,1,-8),Vector3(7,21,7),Rect2(.04,.08,.12,.12)]]
		"silver","bob":
			shape=[[Vector3(32,24,1),Vector3(12,21,21),Rect2(.11,.105,.16,.24)]]
			if style=="bob":
				shape.append([Vector3(29,12,1),Vector3(13,15,19),Rect2(.12,.11,.14,.19)])
		"curl":
			shape=[[Vector3(-12,60,5),Vector3(14,7,18),Rect2(.22,.045,.28,.18)],
				[Vector3(-20,57,-3),Vector3(9,8,13),Rect2(.30,.045,.28,.18)]]
		_:
			return
	var original:Rect2=FACES[role]
	for row in shape:
		var uv:Rect2=row[2]
		uv.position=original.position+Vector2(1.-uv.position.x,uv.position.y)*original.size
		uv.size*=original.size*Vector2(-1,1)
		_oval(data,row[0],row[1],Rect2(uv.position/Vector2(1774,887),uv.size/Vector2(1774,887)))

static func _oval(data:Array,center:Vector3,size:Vector3,patch:Rect2) -> void:
	var xyz:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var tint:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var index:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	for i in 9:
		var t:=PI*(i/8.-.5)
		for j in 20:
			var a:=j*TAU/20.
			var n:=Vector3(cos(t)*cos(a),-sin(t),cos(t)*sin(a))
			var k:=xyz.size()
			xyz.append(center+n*size)
			normals.append((n/size).normalized())
			uv.append(patch.position+patch.size*Vector2(.5-.5*n.x,i/8.))
			tint.append(Color(.97,.95,.91,.1))
			if i==0: continue
			var l:=k+1 if j<19 else k-19
			index.append_array(PackedInt32Array([k-20,k,l,l,l-20,k-20]))

static func sample(id: String,node: String,p: Vector2,u: float,v: float,patch: Rect2,z: float) -> Vector2:
	if node=="Head":
		if patch.has_area(): return Vector2(517.-u*250.,148.+41.*v)/Vector2(1774,887)
		var face: Rect2=FACES[id]
		var turn:=clampf(.495+((p.x-191.)*.759+z*.525)/62.,.025,.98)
		# Preserve the cheek width as the mandible narrows. Compressing the
		# texture a second time below the lip used to stretch the chin sideways.
		var jaw:=smoothstep(67.,88.,p.y)
		turn=lerpf(turn,.035+.94*turn,jaw)
		var h:=clampf((p.y-25.)/62.,0.,1.02)
		h-=.044*smoothstep(.08,.44,h)*(1.-smoothstep(.48,.84,h))
		return (face.position+face.size*Vector2(turn,h))/Vector2(1774,887)
	var area: Rect2 = CUT[id][int(node.begins_with("Boot"))]
	return (area.position+area.size*Vector2(u,v))/Vector2(1536,1024)

static func basket(m) -> void:
	var rods := []
	var reed := Color(.21,.15,.09)
	for sign_id in [-1,1]:
		rods.append([Vector3(sign_id*13, -43,0),Vector3(sign_id*-.5,.86,0).normalized(),55,1.5,reed])
	for i in 13:
		var t:=i/12.
		rods.append([Vector3(0,-63.-t*34,0),Vector3.UP,2.8,39.-t*8.,reed*(.72 if i%2 else 1.24)])
	for i in 19:
		var a:=TAU*i/19.
		rods.append([Vector3(35*cos(a),-80,35*sin(a)),Vector3(.23*cos(a),1,.23*sin(a)).normalized(),35,1,reed*1.38])
	var handle:=Node3D.new()
	m.joints.Hand1.add_child(handle)
	handle.name="Basket"
	handle.scale.z=.56
	preload("res://world/keeper_fittings.gd")._piece(handle,m,rods)
