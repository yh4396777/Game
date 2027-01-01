extends RefCounted
## 纸衬托盘贴在场景里，手上的原件和盘里的散件共用同一盏灯。取件只认原编号。
const T=preload("res://ui/theme.gd")
const D=preload("res://shop/device.gd")
const HARDWARE=preload("res://art/repair_hardware.png")
const DESK=preload("res://art/repair_mat.png")
const TRAY_MAT=preload("res://art/bench_tray.png")
const STUDIES=preload("res://ui/charcoal.gd")
const NOTE=preload("res://art/pickup/receipt.png")
const REGIONS:=[
	Rect2(0,0,412,418),Rect2(416,0,397,415),Rect2(831,0,412,418),
	Rect2(5,490,410,321),Rect2(427,418,394,417),Rect2(838,421,416,414),
	Rect2(22,837,377,417),Rect2(399,864,425,382),Rect2(827,973,425,165)]
const EXIT:=Rect2(1476,27,78,66)
const LEAF:=Rect2(1075,56,140,139)
const BOX:=Rect2(1324,53,156,148)
const TRAY:=Rect2(1074,197,454,464)
const TRAY_RETURN:=Rect2(1066,88,160,76)
const PROGRAM:=Rect2(1231,80,85,100)
const TOOL_NAMES:=["手","软刷","测试笔","烙铁"]
const INSPECT:=Vector2(1301,504)
const JIG:=Rect2(1013,650,521,202)
const JOINT:=Vector2(1276,531)
const TOOL_TIP:=[Vector2.ZERO,Vector2(.18,.20),Vector2(.015,.048),Vector2(.026,.042)]
const INK:=Color("201e1b")
const TIN:="tin"
const PAPER:="leaf"
const ACTUAL:="program"
const RETURN:="return"
const CROSS:="exit"

var plates:Array=[]
var projection:={}
var docked:=""
var weight:MeshInstance3D


static func tool_rect(index:int)->Rect2:
	return Rect2(1066+(index-1)*163,684,141,148)

static func seat(index:int)->Rect2:
	return Rect2(1091+(index%3)*138,211+(index/3)*113,135,96)

static func pad(index:int)->Vector2:
	var x:float=[930.,995.,1060.,1129.,1199.][index]
	return JIG.position+(Vector2(x,1050.)-REGIONS[8].position)/REGIONS[8].size*JIG.size

static func _print(c:Control,index:int,r:Rect2,color:=Color.WHITE,angle:=0.) -> void:
	c.draw_set_transform(r.get_center(),angle)
	var rect:=Rect2(-r.size*.5,r.size)
	c.draw_texture_rect_region(HARDWARE,Rect2(rect.position+Vector2(4,8),rect.size),REGIONS[index],Color(0.,0.,0.,.49*color.a))
	c.draw_texture_rect_region(HARDWARE,rect,REGIONS[index],color)
	c.draw_set_transform(Vector2.ZERO)

static func _leaf(c:Control,d:Dictionary,light:Color)->void:
	if d.model=="radio":
		_print(c,5,LEAF,light,-.08)
		return
	# 每台机器只给它自己的草图，不能在风扇旁摊一份收音机拆解图。
	var sheet:=Rect2(158,360,446,302)
	var cut:Rect2=STUDIES.CROPS[d.kind]
	var area:Vector2=cut.size*minf(106./cut.size.x,108./cut.size.y)
	c.draw_set_transform(LEAF.get_center()+Vector2(5,7),.068)
	c.draw_texture_rect_region(NOTE,Rect2(-69,-55,138,115),sheet,Color("6c6253"))
	c.draw_set_transform(LEAF.get_center(),-.093)
	c.draw_texture_rect_region(NOTE,Rect2(-69,-56,138,115),sheet,light)
	c.draw_texture_rect_region(STUDIES.PACK,Rect2(-area*.5,area),cut,Color("a9b8bb")*light)
	c.draw_set_transform(Vector2.ZERO)

static func _bed(stage,area:Rect2,back:bool)->MeshInstance3D:
	var depth:=4.83 if back else 4.79
	var base:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	var extent:Vector3=(stage.eye.project_position(area.end,depth)-stage.eye.project_position(area.position,depth)).abs()
	quad.size=Vector2(extent.x,extent.y)
	base.mesh=quad
	base.position=stage.eye.project_position(area.get_center(),depth)
	base.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var felt:=StandardMaterial3D.new()
	felt.albedo_texture=TRAY_MAT
	felt.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	felt.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	felt.alpha_scissor_threshold=.48
	felt.albedo_color=Color("0d1010") if back else Color("dedfd7")
	base.material_override=felt
	stage.scene.add_child(base)
	return base

func lay_desk(stage)->void:
	# 仍由工坊的灯给工作垫和机身一起投影。机位角度变化只转机器，不带着桌面一起转。
	var ground:MeshInstance3D=stage.desk_surface
	var plane:=QuadMesh.new()
	var near:=16.3
	var size:Vector3=(stage.eye.project_position(Vector2(1600,900),near)-stage.eye.project_position(Vector2.ZERO,near)).abs()
	plane.size=Vector2(size.x,size.y)
	ground.mesh=plane
	ground.position=stage.eye.project_position(Vector2(800,450),near)
	var leather:=StandardMaterial3D.new()
	leather.albedo_texture=DESK
	leather.albedo_color=Color("d2d4ce")
	leather.metallic_specular=.13
	leather.roughness=.94
	ground.material_override=leather
	ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.light.position=Vector3(-2.71,3.1,7.91)
	stage.light.look_at(Vector3(-1.1,0,-.5))
	stage.light.shadow_blur=2.1
	stage.light.spot_range=23.
	stage.light.light_energy=10.1
	# 机脚贴着随机器转向的局部投影面。倾到机底后自然消失。
	var shade:=GradientTexture2D.new()
	shade.width=128
	shade.height=96
	shade.gradient=Gradient.new()
	shade.fill=GradientTexture2D.FILL_RADIAL
	shade.fill_from=Vector2(.5,.5)
	shade.fill_to=Vector2(1.,.5)
	shade.gradient.colors=PackedColorArray([Color("06080afa"),Color("06080aeb"),Color("06080a97"),Color("06080a00")])
	shade.gradient.offsets=PackedFloat32Array([.0,.48,.68,1.])
	var tint:=StandardMaterial3D.new()
	tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_texture=shade
	var base:=QuadMesh.new()
	base.size={"box":Vector2(5.,3.4),"radio":Vector2(6.1,2.8),"record":Vector2(6.1,4.65),"fan":Vector2(3.7,3.)}[stage.d.model]
	weight=MeshInstance3D.new()
	weight.mesh=base
	weight.material_override=tint
	weight.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.scene.add_child(weight)

static func _row(i:int)->Rect2:
	return Rect2(1062,190+i*113,469,137)

func tray_covers(at:Vector2)->bool:
	for i in range(0,plates.size(),2):
		if plates[i].visible and _row(i/2).has_point(at): return true
	return false

func arrange(h)->void:
	for node in plates: node.free()
	plates.clear()
	docked=""
	var rows:=maxi(1,ceili(h.slots.size()/3.))
	for i in rows:
		var sheet:=_row(i)
		plates.append(_bed(h.stage,Rect2(sheet.position+Vector2(4,6),sheet.size),true))
		plates.append(_bed(h.stage,sheet,false))
	present(h)

func present(h)->void:
	# 烙铁点到哪件，哪件就连同原编号挪到焊架上。松手失败或收起时，原件回原盘。
	weight.transform=h.stage.model.transform*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,h.stage.model.floor_y-.005,0))
	var wanted:String=h.chosen if h._seated() else ""
	if wanted!=docked:
		if docked!="" and h.stage.anchors.has(docked): h.stage.place_at(docked,h.stage.anchors[docked])
		docked=wanted
		if docked!="": h.stage.place_at(docked,JOINT,211. if h.selected_part.slot=="plug" else 288.)
	var inspect:bool=h.stage.held!="" and h.stage.held_at.x>=1010 and h.stage.held_at.y>355
	var raised:bool=inspect or docked!=""
	var flat:bool=not h.stage.exploded and not h.disc_out and h.drag!="disc"
	for i in plates.size():
		plates[i].visible=flat and (i<2 or not raised)
	for pid in h.stage.on_table:
		var item:Node3D=h.stage.on_table[pid]
		item.visible=flat and pid!=h.stage.held and (not raised or pid==docked or h.slots[pid].get_center().y<320)

static func _project(h,local:Vector3)->Vector2:
	return h.stage.eye.unproject_position(h.stage.model.to_global(local))

# 以机身局部坐标的深度和遮挡为准。转到背面后面板开关不再响应。
func controls(h)->void:
	projection.clear()
	var d:Dictionary=h.d
	var stage=h.stage
	for tag in stage.model.caps:
		var cap:MeshInstance3D=stage.model.caps[tag]
		if not cap.has_meta("depth"): cap.set_meta("depth",cap.position.z)
		var selected:bool=h.running if tag=="power" else (stage.mode==1 if tag=="band" else tag=="record:"+str(stage.mode))
		var press:=.059 if h.pending_press==tag else (.031 if selected else 0.)
		cap.position.z=float(cap.get_meta("depth"))-press
	if stage.exploded or h.disc_out or stage.held!="" or h.tool!=0: return
	if stage.face("body") and d.parts.has("knob"):
		projection.knob=_project(h,stage.pivots.knob+Vector3.BACK*.17)
	for tag in stage.model.caps:
		var cap:MeshInstance3D=stage.model.caps[tag]
		var head:=cap.to_global(Vector3.BACK*cap.get_aabb().end.z)
		if cap.global_basis.z.dot(stage.eye.position-head)<=.0: continue
		projection[tag]=stage.eye.unproject_position(head)

func machine(h,mesh:String,point:Vector2)->String:
	if mesh=="knob" and projection.has("knob"): return mesh
	if mesh!="body": return ""
	for tag in h.stage.model.caps:
		if not projection.has(tag): continue
		var cap:MeshInstance3D=h.stage.model.caps[tag]
		if cap==h.stage.contact: return tag
		# 圆盘中心是所有扇面共享的顶点。射线正落在接缝时，在同一像素内复核可见表面。
		if point.distance_squared_to(projection[tag])<=1.:
			for offset in [Vector2(.42,.31),Vector2(-.42,-.31)]:
				if h.stage.pick(point+offset)=="body" and h.stage.contact==cap: return tag
	return ""

static func on_dial(h,pos:Vector2)->bool:
	var at:Vector3=h.stage.pivots.knob+Vector3.BACK*.16
	var r:float={"record":.308,"box":.252,"fan":.161,"radio":.367}[h.d.model]
	var left:=_project(h,at-Vector3.RIGHT*r)
	var right:=_project(h,at+Vector3.RIGHT*r)
	return pos.distance_to(_project(h,at))>maxf(10.,left.distance_to(right)*.23)

static func lower_ink(c:Control,at:Vector2,width:float)->void:
	var y:=at.y
	c.draw_line(Vector2(at.x-width*.47,y),Vector2(at.x+width*.5,y-1.6),T.FOCUS,2.,true)
	c.draw_line(Vector2(at.x-width*.31,y+3.),Vector2(at.x+width*.45,y+1.4),Color(T.FOCUS,.48),1.,true)

static func _bright(hot:bool)->Color:
	return Color(1.07,1.06,1.01) if hot else Color("e4e4dd")

func stationery(h)->void:
	var c:Control=h.ink
	var title:String=h.machine_name()
	T.shade(c,Rect2(-414,-115,1690,281),Vector2(.48,.37),.85)
	var height:=T.px(T.TITLE)
	var extent:=T.FONT.get_string_size(title,0,-1,height).x
	T.text(c,title,85,84,height,T.PAPER)
	if h.d.owner in h.b.CLIENTS:
		T.text(c,h.b.CLIENTS[h.d.owner]+"寄存",115+extent,82,T.px(T.LINE_ITEM),T.SOFT)
	var center:=EXIT.get_center()
	var tint:=T.PAPER if h.hot==CROSS else T.SOFT
	for side in [-1,1]:
		var tip:=Vector2(10,10*side)
		c.draw_line(center-tip,center+tip,tint,2.8,true)
	if h.disc_out or h.drag=="disc": return
	if h.box and not h.stage.exploded:
		c.draw_texture_rect(TRAY_MAT,TRAY_RETURN,false,_bright(h.hot==RETURN or h.stage.held!=""))
		if h.hot==RETURN or h.stage.held!="": lower_ink(c,TRAY_RETURN.get_center()+Vector2(1,41),69.)
	elif h.stage.held=="": _leaf(c,h.d,_bright(h.hot==PAPER or h.stage.exploded))
	if h.stage.exploded: return
	if h._program_action()!="":
		_print(c,6 if h.d.parts.has("cover") else 7,PROGRAM,_bright(h.hot==ACTUAL),.11)
	var stocked:bool=h.box and not h.b.box.is_empty()
	var extent_box:=BOX if stocked else Rect2(BOX.position+Vector2(0,28),Vector2(BOX.size.x,117))
	_print(c,4 if stocked else 3,extent_box,_bright(h.hot==TIN or h.stage.held!="" and not h.box))
	if h.hot==TIN or h.box:
		lower_ink(c,Vector2(BOX.get_center().x,BOX.end.y-3),74.)
	for pid in h.slots:
		var r:Rect2=h.slots[pid]
		if h.stage.held!="" and h.stage.held_at.x>1010 and r.position.y>328: continue
		if pid==h.stage.held or pid==docked: continue
		if h.hot=="part:"+pid or h.chosen==pid:
			var tip:=Vector2(r.get_center().x,r.end.y-2.)
			c.draw_line(tip-Vector2(38,-1.4),tip+Vector2(39,0),INK,2.1,true)
	if h.stage.held!="" or h.drag=="lift": return
	if h._seated():
		_print(c,8,JIG)
		for i in mini(5,h.seam):
			var target:=pad(i)
			c.draw_circle(target,13.,Color("777876"),true,-1.,true)
			c.draw_circle(target-Vector2(1.6,2.),10.,Color("d6d1be"),true,-1.,true)
			c.draw_circle(target-Vector2(4.,4.),4.,Color("fff5df"),true,-1.,true)
	else:
		for i in range(1,4):
			var r:=tool_rect(i)
			var active:bool=i==h.tool
			var under:bool=h.hot=="tool:"+str(i)
			var over:bool=active and h.pointing and not r.has_point(h.pointer)
			var high:=active or under
			var delta:=Vector2(0,-7 if high and not T.reduced else 0)
			if over:
				c.draw_texture_rect_region(HARDWARE,r,REGIONS[i-1],Color(.025,.029,.033,.46))
			else: _print(c,i-1,Rect2(r.position+delta,r.size),_bright(high))
			if high: lower_ink(c,Vector2(r.get_center().x,r.end.y+10.),65.)

func tool_in_hand(h)->void:
	if h.stage.exploded or h.drag in ["pan","orbit"] or h.stage.held!="" or h.tool==0: return
	var source:int=h.tool
	var place:Vector2=h.pointer
	if not h.pointing:
		if source==1: place=h.stage.dust_point(h.wipe_point)
		elif source==2 and h.focus!="" and h.stage.face(h.focus): place=h.stage.project(h.focus)
		elif source==3 and h._seated(): place=pad(mini(4,h.seam))
		else: return
	elif tool_rect(source).has_point(place) and not (source==3 and h._seated()): return
	var dim:=Vector2.ONE*(165 if source==1 else 187)
	var angle:=1.97 if h.drag=="solder" or place.x>1410. else 0.
	var handle:Vector2=(dim*(Vector2(.5,.5)-TOOL_TIP[source])).rotated(angle)
	_print(h.ink,source-1,Rect2(place+handle-dim*.5,dim),Color(1.,1.,1.,.95),angle)
