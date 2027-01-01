extends RefCounted
## 随身外捆只取排水渠会拦下的第一件。原格、耐久和通行仍由库存与街道处理。
const ReturnLoad=preload("res://pack/return_load.gd")
const Air=preload("res://raid/air.gd")
const T=preload("res://ui/theme.gd")
const Seams=preload("res://world/keeper_seams.gd")
const Parts=preload("res://art/loose_parts.gd")
const Device=preload("res://shop/device.gd")
const STRAP=Color(.50,.318,.158,0.)
const BRASS=Color(.59,.383,.156,0.)
const STEEL=Color(.46,.51,.50,0.)
const SEAL=Color(.057,.061,.056,0.)

var cargo:MeshInstance3D
var uid:=""
var kind:=""
var _owner:=0
var _street:=""
var _foot:=Vector2.ZERO
var _elapsed:=0.
var bracing:=false
var side:=0
var grip:=0.
static var _meshes:={}

func _release() -> void:
	bracing=false
	side=0
	grip=0.
	_elapsed=0.

func clear() -> void:
	_release()
	uid=""
	kind=""
	_owner=0
	if is_instance_valid(cargo):
		cargo.visible=false
		cargo.mesh=null

func observe(m,s) -> void:
	var held:Dictionary={}
	if m.rucksack and m.rucksack.visible and Air.active(s) and s.run.active(s):
		# 沿用 blocked_drain 的顺序。按背包下标重新排序会在放回时指错原物。
		for id in s.inv.items:
			var item:Dictionary=s.inv.items[id]
			if item.loc=="bag" and item.kind in ReturnLoad.BULKY:
				held=item
				break
	if held.is_empty():
		if uid!="": clear()
		return
	if _owner!=s.get_instance_id() or held.id!=uid or held.kind!=kind:
		_release()
		_owner=s.get_instance_id()
		uid=held.id
		kind=held.kind
		if not is_instance_valid(cargo):
			cargo=MeshInstance3D.new()
			cargo.name="Lashing"
			cargo.material_override=m.surface
			m.rucksack.add_child(cargo)
		cargo.mesh=_shape(held)
		cargo.visible=true
		cargo.position=Vector3(30,-55,0)
		# 长木靠一侧斜绑，贴墙转身时上端留在耳后，两条皮带也随之转。
		cargo.rotation.x=.34 if kind=="wood" else 0.
	if bracing and (s.harbor.area!="street" or s.harbor.trail.at!=_street or s.feet.distance_squared_to(_foot)>4. or not s.harbor.trail.road.is_empty()):
		_release()

# 只由真实尝试触发。涨潮先挡住井盖，背带不会跟着受力。
func blocked(m,s,access:Dictionary) -> void:
	if access.get("kind")!="drain" or s.harbor.tide(s.day.day)=="east": return
	if not s.harbor._close(s,access.x,access.level) or s.run.carrying(): return
	observe(m,s)
	if uid=="" or bracing: return
	_street=s.harbor.trail.at
	_foot=s.feet
	bracing=true

func pose(m,phase:String,reach:float,dt:float,lamp:bool,tool:bool) -> float:
	if uid=="": return 0.
	# 攀管时胸向墙，负重沿绑带下坠，靠肩的一端稍向外摆。
	var drop:=smoothstep(.24,.77,m.root.basis.orthonormalized().x.z)
	cargo.position=Vector3(30.+drop*4.,-55.-drop*13.,0.)
	cargo.rotation.z=-.19*drop
	if not bracing: return 0.
	# 点击井口时，到达信号在最后一步内发出。等鞋底落稳才屈膝。
	if phase=="walk" and _elapsed==0.: return 0.
	_elapsed+=dt
	if (_elapsed>=.97 or phase!="idle" or reach>0. or m.transit!="" or m.impact>0. or m.station
			or m.speaking or m.examining or m.playing_echo or m.seated>0. or m.bed_rest>0.
			or m.vault>0. or m.tools.beat!=""):
		_release()
		return 0.
	# 先屈膝探身，包身一滞，提肩再放松。保留脚点及两腿的解算。
	var t:=_elapsed
	var crouch:=smoothstep(0.,.30,t)*(1.-smoothstep(.44,.93,t))
	var tug:=smoothstep(.235,.36,t)*(1.-smoothstep(.38,.64,t)) if not T.reduced else 0.
	var hold:=smoothstep(.01,.235,t)*(1.-smoothstep(.56,.97,t))
	var bend:=minf(.33*crouch-.143*tug,maxf(0.,.65-m.spine.rotation.z))
	m.spine.rotation.z+=bend
	m.spine.rotation.y+=m.direction*(.10*crouch+.145*tug)
	m.head.rotation.z+=.19*crouch-.105*tug
	m.rucksack.rotation.z+=.115*tug-.058*crouch
	side=0 if m.strain.guard>0. or (tool and lamp) else (1 if lamp else (-1 if tool else -m.direction))
	grip=hold if side!=0 else 0.
	return (25.-10.*m.strain.tired)*crouch-5.*tug

func brace(m) -> void:
	# 扣环在胸骨前，袖口和衣襟一起转，手指留在皮带外面。
	m._rest_hand(Vector3(-50.,78.+6.*grip,32.*side),grip,side)

# 手作台的机身、护网、扇叶、唱盘和唱臂沿用同一组尺寸及枢轴。
# 只取可见铸件做一张远景网格。省掉铭牌、灯效和内部电路的独立绘制。
class Casts extends "res://world/bench_models.gd":
	func _block(parent:Node3D,at:Vector3,size:Vector3,tint:String,r:=.008,coat:=MATTE,wall:=0.,bevel:=.035) -> MeshInstance3D:
		var node:=MeshInstance3D.new()
		node.position=at
		parent.add_child(node)
		if size.length()>.3:
			node.set_meta("casting",[size,Color(tint),r,coat,wall,bevel])
		return node

	func _ink(_parent:Node3D,_at:Vector3,_caption:String,_size:float,_tint:String,_back:=false) -> Label3D:
		return null

static func _shape(it:Dictionary) -> ArrayMesh:
	var key:String=it.kind
	var parts:Dictionary=it.get("device",{}).get("parts",{})
	if Device.MODELS.has(it.kind) and it.has("device"):
		for slot in Device.SLOTS[Device.MODELS[it.kind]]:
			if not parts.has(slot): key+="/"+slot
		if parts.get("board",{}).get("variant")=="quiet": key+="/quiet"
	if _meshes.has(key): return _meshes[key]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match it.kind:
		"wood","metal": _stock(st,it.kind=="wood")
		"desk_fan","turntable":
			var model:=Casts.new()
			model.build(Device.MODELS[it.kind],parts)
			if it.has("device"):
				for slot in Device.SLOTS[Device.MODELS[it.kind]]:
					if not parts.has(slot) and model.pieces.has(slot): model.pieces[slot].visible=false
			var fan:bool=it.kind=="desk_fan"
			var axes:=Basis.IDENTITY if fan else Basis(Vector3.RIGHT,PI*.5)*Basis(Vector3.UP,PI*.5)
			var origin:=Vector3(40,5,0) if fan else Vector3(38,0,6)
			_extract(st,model,Transform3D(axes.scaled(Vector3.ONE*25.),origin))
			model.free()
			if fan:
				_bind(st,11.,77.,33.)
				_bind(st,-35.,71.,23.)
			else:
				_bind(st,31.,74.,27.)
				_bind(st,-33.,74.,27.)
		"dynamo","field_dynamo": _dynamo(st,it.kind=="field_dynamo")
	st.index()
	_meshes[key]=st.commit()
	return _meshes[key]

static func _extract(st:SurfaceTool,node:Node3D,pose:Transform3D) -> void:
	if not node.visible: return
	if node.has_meta("casting"):
		var spec:Array=node.get_meta("casting")
		var color:Color=spec[1].lerp(Color(.46,.43,.39),.07)
		var coat:=5 if spec[3]==Casts.METAL else 4
		_cast(st,pose,spec[0],color,spec[2],coat,spec[4],spec[5])
	for child in node.get_children(): _extract(st,child,pose*child.transform)

# 沿原来的倒角截面压低周向采样数。开孔保留内壁，转到侧面仍能看见厚度。
static func _cast(st:SurfaceTool,pose:Transform3D,size:Vector3,color:Color,r:float,coat:=5,wall:=0.,bevel:=1.2) -> void:
	var radius:=clampf(r,.0001,.4999*minf(size.x,size.y))
	var h:=size.z*.5
	var lip:=minf(bevel,minf(.8*h,.77*radius))
	if wall>0.: lip=minf(lip,wall*.39)
	var steps:=4 if radius>.36*maxf(size.x,size.y) else 2
	var rings:=[]
	for band in [[lip,-h,.62],[0.,lip-h,.79],[0.,h-lip,1.],[lip,h,1.15]]:
		var row:=[]
		var path:=Casts._section(Vector2(size.x,size.y)-2.*band[0]*Vector2.ONE,radius-band[0],steps)
		for p in path:
			var dye:Color=color*band[2]
			dye.a=0.
			row.append([pose*Vector3(p.x,p.y,band[1]),dye,Vector2(coat,.53),Vector2(-1.,-1.)])
		rings.append(row)
	Seams.sew(st,rings,1.,true)
	var inner:=Casts._section(Vector2(size.x,size.y)-2.*wall*Vector2.ONE,maxf(.0001,radius-wall),steps) if wall>0. else PackedVector2Array()
	var count:int=rings[0].size()
	for face in [-1,1]:
		var row:Array=rings[0 if face<0 else -1]
		var n:Vector3=pose.basis.z.normalized()*face
		st.set_uv(Vector2(-1.,-1.))
		st.set_uv2(Vector2(coat,.45))
		st.set_normal(n)
		for j in count:
			var k:=(j+1)%count
			var a:Vector3=row[j][0]
			var b:Vector3=row[k][0]
			var dye:Color=color*(.95+.08*sin(j*4.32))
			dye.a=0.
			st.set_color(dye)
			if wall>0.:
				var c:=pose*Vector3(inner[j].x,inner[j].y,h*face)
				var d:=pose*Vector3(inner[k].x,inner[k].y,h*face)
				for p in [a,c,b,b,c,d]: st.add_vertex(p)
			else:
				for p in [a,pose*Vector3(0,0,h*face),b]: st.add_vertex(p)
	if wall>0.:
		var bore:=[]
		for face in [-1.,1.]:
			var row:=[]
			for p in inner:
				row.append([pose*Vector3(p.x,p.y,h*face),Color(color*.52,0.),Vector2(coat,.2),Vector2(-1.,-1.)])
			bore.append(row)
		Seams.sew(st,bore,-1.,true)

static func _rod(st:SurfaceTool,a:Vector3,b:Vector3,r:float,pigment:Color,coat:=5) -> void:
	var axes:=Basis(Quaternion(Vector3.BACK,a.direction_to(b)))
	_cast(st,Transform3D(axes,(a+b)*.5),Vector3(r*2,r*2,a.distance_to(b)+.36),pigment,r,coat)

static func _stock(st:SurfaceTool,wood:bool) -> void:
	var size:=Vector3(40,237,26) if wood else Vector3(67,108,10)
	var pigment:=Color(.56,.302,.135,0.) if wood else STEEL
	var center:=Vector3(size.x*.5,-61 if wood else 0,0)
	_cast(st,Transform3D(Basis.IDENTITY,center),size,pigment,2.7,4 if wood else 5)
	# 锯口、钉孔和锈斑按机架那面取样，背面沿用同一处孔位。
	var sheet:=Parts.SHEET.get_image()
	var corner:=[Vector2(1178,203),Vector2(1275,215),Vector2(1448,101),Vector2(1501,107)] if wood else [
		Vector2(105,422),Vector2(328,421),Vector2(45,606),Vector2(307,606)]
	var cols:=14 if wood else 24
	var bands:=63 if wood else 32
	if sheet and not sheet.is_empty():
		for side_id in [-1.,1.]:
			var rows:=[]
			for j in bands+1:
				var row:=[]
				var v:=float(j)/bands
				for i in cols+1:
					var u:=float(i)/cols
					var a:Vector2=corner[0].lerp(corner[1],u)
					var b:Vector2=corner[2].lerp(corner[3],u)
					var sample:Vector2=a.lerp(b,v)
					var dye:=sheet.get_pixelv(Vector2i(sample)).lerp(pigment,.12)
					dye.a=0.
					var x:=lerpf(1.2,size.x-1.2,u)
					var y:=center.y+lerpf(size.y*.5-1.2,-size.y*.5+1.2,v)
					var p:=Vector3(x,y,(size.z*.5+.14+dye.r*.51)*side_id)
					row.append([p,dye,Vector2(4 if wood else 5,.5),Vector2(-1.,-1.)])
				rows.append(row)
			Seams.sew(st,rows,-side_id)
	if wood:
		for z in [-13.65,13.65]:
			_rod(st,Vector3(19.7,-178,z),Vector3(19.7,56,z),.59,SEAL,4)
	_bind(st,20.,size.x+2.,size.z*.5+1.)
	_bind(st,-24.,size.x+2.,size.z*.5+1.)

static func _dynamo(st:SurfaceTool,mobile:bool) -> void:
	var centre:=Vector3(37,-5,0)
	_cast(st,Transform3D(Basis.IDENTITY,centre),Vector3(71,70,47),Color(.195,.209,.19,0.),5.)
	for y in [-39.,29.]:
		_cast(st,Transform3D(Basis.IDENTITY,Vector3(37,y,0)),Vector3(74,6,50),STEEL*.6,2.)
	for x in [9.,23.,51.,65.]:
		_cast(st,Transform3D(Basis.IDENTITY,Vector3(x,-5,0)),Vector3(3,65,50),STEEL*.51,1.)
	for x in [21.,38.,55.]:
		_rod(st,Vector3(x,32,0),Vector3(x,40,0),6.,STEEL)
		_rod(st,Vector3(x,37,0),Vector3(x,43,0),4.,SEAL,4)
	for side_id in [-1.,1.]:
		var mid:=Vector3(37,-5,side_id*26.)
		_rod(st,mid,mid+Vector3.BACK*side_id*2.,14.,BRASS)
		mid.z+=side_id*2.3
		_rod(st,mid,mid+Vector3.BACK*side_id,11.,Color(.74,.682,.483,0.),4)
		mid.z+=side_id*1.65
		_rod(st,mid+Vector3.DOWN*4.,mid+Vector3(6 if mobile else -6,6,0),1.2,SEAL,4)
	if mobile:
		var strap:=[Vector3(6,27,0),Vector3(9,50,0),Vector3(16,55,0),Vector3(57,55,0),Vector3(63,50,0),Vector3(66,27,0)]
		for i in strap.size()-1: _rod(st,strap[i],strap[i+1],3.2,STRAP,1)
	_bind(st,19.,76.,26.)
	_bind(st,-27.,76.,26.)

# 两条皮带从帆布侧缝拉到货物背面，再折回另一侧。
static func _bind(st:SurfaceTool,y:float,width:float,depth:float) -> void:
	var path:=[Vector2(-19,30),Vector2(-8,maxf(25.,depth)),Vector2(3,depth),Vector2(width-4,depth),Vector2(width,depth-3),
		Vector2(width,3-depth),Vector2(width-4,-depth),Vector2(3,-depth),Vector2(-8,-maxf(25.,depth)),Vector2(-19,-30)]
	var rows:=[]
	for point:Vector2 in path:
		var row:=[]
		for dy in [-4.,-3.,0.,3.,4.]:
			var p:=Vector3(point.x,y+dy,point.y+signf(point.y)*(1.-absf(dy)/4.)*.86)
			var color:Color=STRAP*(1.56 if absf(dy)==3. else (.37 if absf(dy)>3. else .74))
			row.append([p,color,Vector2(1,.38),Vector2(-1.,-1.)])
		rows.append(row)
	Seams.sew(st,rows,-1.)
	for sign_id in [-1.,1.]:
		var clasp:=Vector3(width*.58,y,sign_id*(depth+1.04))
		_cast(st,Transform3D(Basis.IDENTITY,clasp),Vector3(10,10,2.8),BRASS,1.8,5,1.7)
		_rod(st,clasp,clasp+Vector3.RIGHT*6.,.82,BRASS)
