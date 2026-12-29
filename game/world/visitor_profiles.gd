extends RefCounted
## 排队、柜台、取货用同一身份。只为实际登场的八人缓存头模，不按来访次数建新表。
const Hair=preload("res://world/milo_hair.gd")
const PORTRAITS:={
	"milo":"dockworker","patient":"clerk","suqiu":"notice","daughter":"cen",
	"andre":"office","tape_dealer":"liang","aunt_lan":"tailor","coffee_rush":"steward"
}
# 身高、肩宽、胡茬、灰发、日晒、唇色，与 anatomy.gd 中常客使用同一组刻度。
const BUILD:={
	"milo":[173,.98,.078,.033,.083,0.],
	"patient":[170,.92,.12,.015,.015,0.],
	"suqiu":[166,1.04,0.,.26,.19,1.],
	"daughter":[162,.91,0.,.025,.032,1.],
	"andre":[181,1.055,.31,.23,.103,0.],
	"tape_dealer":[167,1.01,.56,.63,.23,0.],
	"aunt_lan":[157,.94,0.,.96,.085,1.],
	"coffee_rush":[175,.99,.18,.35,.12,0.]
}
const DYE:={
	"milo":Vector3(.39,.59,.76),"patient":Vector3(.88,.77,.70),
	"suqiu":Vector3(.75,.87,1.11),"daughter":Vector3(1.12,.82,.43),
	"andre":Vector3(1.06,.96,.88),"tape_dealer":Vector3(.70,.69,.67),
	"aunt_lan":Vector3(.93,.87,.77),"coffee_rush":Vector3(1.07,1.11,1.17)
}
# 复用工坊中已经烘好的分件。8 是头发，9 是带帽檐的呢帽，10 是铜耳环。
const TRIMS:={
	"patient":[["buyer",8]],"suqiu":[["collector",8],["cen",10]],
	"daughter":[["bar",8]],"andre":[["patrol1",8]],
	"tape_dealer":[["liang",8],["clerk",9]],"aunt_lan":[["lan",8],["lan",10]],
	"coffee_rush":[["keeper",8],["office",10]]
}
const SHAPE:={
	# 下颌宽、颧骨宽、鼻梁前量、下巴前量。眼窝和脖子保持在关节原位。
	"patient":Vector4(-.075,-.048,-.9,-.32),"suqiu":Vector4(.062,.077,.66,1.2),
	"daughter":Vector4(-.084,.02,-.4,-1.17),"andre":Vector4(.094,.035,1.,1.29),
	"tape_dealer":Vector4(.067,.02,1.52,.63),"aunt_lan":Vector4(-.031,-.027,.90,.27),
	"coffee_rush":Vector4(.028,.058,.16,-.85)
}
static var _heads:={}

static func clear_hair(actor)->void:
	var locks:=actor.head.get_node_or_null("CounterLocks") as MeshInstance3D
	if locks: locks.free()

static func fit(actor,id:String,cast:Dictionary)->Array:
	if id=="milo":
		var locks:=Hair.new()
		locks.name="CounterLocks"
		actor.head.add_child(locks)
		locks.pose(0.,.64)
	actor.weave=DYE[id]
	if not _heads.has(id):
		var original:Mesh=cast[PORTRAITS[id]][0]
		if id=="milo":
			_heads[id]=original
		else:
			var surface:=SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			var next:=_piece(surface,original,id,0,0)
			for trim in TRIMS[id]: next=_piece(surface,cast[trim[0]][0],id,trim[1],next)
			_heads[id]=surface.commit()
	return [_heads[id]]+BUILD[id]

static func _piece(surface:SurfaceTool,original:Mesh,id:String,part:int,next:int)->int:
	var source:=original.surface_get_arrays(0)
	var points:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
	var shade:PackedVector3Array=source[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=source[Mesh.ARRAY_TEX_UV]
	var uv2=source[Mesh.ARRAY_TEX_UV2]
	var tris:PackedInt32Array=source[Mesh.ARRAY_INDEX]
	var map:=PackedInt32Array()
	map.resize(points.size())
	map.fill(-1)
	for i in points.size():
		var slot:=roundi(uv[i].x)
		if (part==0 and slot not in [4,5]) or (part!=0 and slot!=part): continue
		var p:=points[i]
		var normal:=shade[i]
		if slot==4:
			var shape:Vector4=SHAPE[id]
			var jaw:=smoothstep(-2.,8.,p.y)*(1.-smoothstep(15.,25.,p.y))
			var cheek:=smoothstep(17.,28.,p.y)*(1.-smoothstep(29.,36.,p.y))
			var mask:=1.-smoothstep(-17.,6.,p.x)
			var scale_z:=1.+mask*(shape.x*jaw+shape.y*cheek)
			p.z*=scale_z
			normal.z/=scale_z
			p.x-=mask*(shape.z*cheek*(1.-smoothstep(2.,7.,absf(p.z)))+shape.w*jaw)
		elif slot==8:
			if id=="patient":
				p.z*=1.023
				p.y+=.64*sin(.28*p.z)*smoothstep(47.,59.,p.y)
			if id=="daughter":
				p.y-=3.6*(1.-smoothstep(23.,48.,p.y))
				p.z+=signf(p.z)*1.82*(1.-smoothstep(12.,39.,p.y))
			if id=="andre": p.y+=1.27*smoothstep(53.,66.,p.y)
		elif slot==9 and id=="tape_dealer":
			p.y=45.+.78*(p.y-45.)+.063*p.z
			p.x-=1.4*smoothstep(52.,72.,p.y)
			normal.y/=.78
		map[i]=next
		next+=1
		surface.set_normal(normal.normalized())
		surface.set_uv(uv[i])
		surface.set_uv2(uv2[i] if uv2!=null else Vector2.ZERO)
		surface.add_vertex(p)
	for j in range(0,tris.size(),3):
		var a:=map[tris[j]]
		if a<0: continue
		surface.add_index(a)
		surface.add_index(map[tris[j+1]])
		surface.add_index(map[tris[j+2]])
	return next
