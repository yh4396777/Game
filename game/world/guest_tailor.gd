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

# 领肩厚度、腰围增减、衣摆落差。
# 身份键只取下列有限集合，临时订单编号不会增加缓存条目。
const CUTS := {
	"milo":[5,-5,-4],
	"patient":[1,-7,2],
	"suqiu":[4,1,-7],
	"daughter":[-1,-6,14],
	"andre":[5,-3,23],
	"tape_dealer":[6,2,15],
	"aunt_lan":[2,-3,22],
	"coffee_rush":[2,-5,12],
	"tao":[3,-3,7],
	"vendor":[7,4,-8],
	"porter":[1,5,-12],
	"john":[6,4,8],
	"bar":[1,5,22],
	"office":[-2,-6,13],
	"broker":[6,-5,28],
	"engineer":[0,3,-6],
	"collector":[3,-5,24],
	"dockworker":[3,-5,-8],
	"notice":[6,-4,22],
	"cen":[5,-5,-7],
	"liang":[3,-2,-2],
	"lan":[0,-5,18],
	"steward":[2,-4,25],
	"baker":[1,7,18],
	"tailor":[4,-2,28],
	"clerk":[4,-4,12],
	"keeper":[2,8,6],
	"family":[6,-4,16],
	"dealer":[6,-3,11],
	"patrol1":[3,2,-4],
	"patrol2":[6,-3,-10],
	"xiaoman":[2,-6,4],
	"announcer":[3,1,14],
	"first":[1,-1,4],
	"rain":[4,2,17],
	"buyer":[2,0,0]
}
static var fitted:Dictionary={}

static func fit(m,look:String) -> void:
	if look=="rain_return": look="rain"
	var id:String=look if CUTS.has(look) else m.role
	if id=="patrol": id="patrol1" if look.hash()%2 else "patrol2"
	var key:String=m.role+"/"+id
	var parts:Array[MeshInstance3D]=[m.spine.get_node("Coat"),m.hips.get_node("Hem")]
	for part in parts:
		if not part.has_meta("pattern"): part.set_meta("pattern",part.mesh)
	if not fitted.has(key):
		var tailored: Array[ArrayMesh]=[]
		var stretch:float=m.finish.get_shader_parameter("pattern").w
		for part in parts:
			tailored.append(_shape(part.get_meta("pattern"),part.name,CUTS[id],stretch))
		fitted[key]=tailored
	for i in parts.size(): parts[i].mesh=fitted[key][i]
	preload("res://world/garment_layers.gd").fit(m,id,CUTS[id])

static func _shape(pattern:ArrayMesh,piece:StringName,cut:Array,stretch:float) -> ArrayMesh:
	var data:Array=pattern.get_meta("cutting_pattern").duplicate(true)
	var xyz:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var marks:=PackedVector2Array()
	var normals:=PackedVector3Array()
	var bulk:float=cut[0]
	var waist:float=cut[1]
	var drop:float=cut[2]
	for i in xyz.size():
		var p:=xyz[i]
		match piece:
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
				p.y-=flare*(drop+sin(p.z*.086)*1.3)
				p.z*=1.+.09*flare
		# 把肩胸放量落在裁片上，领子和扣子才能量到真正穿在身上的衣面。
		var rise:=1.-smoothstep(.56,1.,uv[i].y)
		p.x*=1.+rise*stretch
		p.z*=1.+rise*stretch*.5*(1.-smoothstep(37.,63.,absf(p.z)))
		xyz[i]=p
		marks.append(Vector2(4.,0.)) # 已放量，袖子仍由着色器处理。
	# 腰省、肩缝和下摆都已改变，只改坐标会让掠射光停在旧版型上。
	var triangles:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var width:int=triangles[1] # 原裁片每圈首个面从同一经线的上、下点起针。
	for i in xyz.size():
		var col:=i%width
		var base:=i-col
		var tangent:=xyz[base+(col+1)%width]-xyz[base+(col+width-1)%width]
		var down:=xyz[i+width if i<xyz.size()-width else i]-xyz[i-width if i>=width else i]
		var normal:=tangent.cross(down).normalized()
		if piece==&"Hem" and (base==0 or base==xyz.size()-width):
			normal=normal.lerp(Vector3.UP if base==0 else Vector3.DOWN,.34).normalized()
		normals.append(normal)
	if piece==&"Hem":
		# 放长的下摆带有起伏，旧裁片从一角拉到对角的封口会翻出亮三角。
		# 从圈心收口，边缘与侧片共用同一圈点。
		var last:=xyz.size()-width
		var colors:PackedColorArray=data[Mesh.ARRAY_COLOR]
		triangles.resize(triangles.size()-6*(width-2))
		for start:int in [0,last]:
			var center:=Vector3.ZERO
			for k in width: center+=xyz[start+k]
			var at:=xyz.size()
			xyz.append(center/width)
			normals.append(Vector3.UP if start==0 else Vector3.DOWN)
			uv.append(uv[start])
			marks.append(marks[start])
			colors.append(colors[start])
			for k in width:
				var a:=start+k
				var b:=start+(k+1)%width
				triangles.append(at)
				triangles.append(a if start==0 else b)
				triangles.append(b if start==0 else a)
		data[Mesh.ARRAY_COLOR]=colors
		data[Mesh.ARRAY_TEX_UV]=uv
		data[Mesh.ARRAY_INDEX]=triangles
	data[Mesh.ARRAY_VERTEX]=xyz
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV2]=marks
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	if piece==&"Coat":
		# 上衣左右对称，留出前半侧的几排点。装领时无需回读显存。
		var front:=[]
		for i in range(0,xyz.size(),width):
			if xyz[i].y<29.: break
			var mid:=i+width/2
			front.append(xyz.slice(mid-width/4,mid+1))
		result.set_meta("front",front)
	return result

static func sample(id: String,node: String,p: Vector2,u: float,v: float,patch: Rect2,z: float) -> Vector2:
	var area: Rect2 = CUT[id][int(node.begins_with("Boot"))]
	return (area.position+area.size*Vector2(u,v))/Vector2(1536,1024)

static func basket(m) -> void:
	var rods := []
	var reed := Color(.21,.15,.09)
	rods.append([Vector3(0,-18,0),Vector3.RIGHT,14,3.,reed])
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
	handle.position.z=-11.
	handle.scale.z=.56
	preload("res://world/keeper_fittings.gd")._piece(handle,m,rods)
