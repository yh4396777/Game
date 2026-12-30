extends RefCounted
## Presentation only. Inventory and the original's registry have already
## advanced together. Skipping or reloading cannot issue a second pair.
var scene:=""
var seconds:=0.
var _ash:Node3D
var _cigar:Node3D
var _glasses:MeshInstance3D
var _start:=Transform3D.IDENTITY
var _fallen:=false
var gear=preload("res://world/opening_gear.gd").new()
const Threshold=preload("res://world/threshold.gd")
const SLIP:=.64
const SPLASH:=1.12
const END_WELL:=2.12
const WATER:=Vector2(494.,600.)
const LENS:=Vector3(-23.,36.,0.)
var _impact:=Callable()
var _stall:Sprite3D
var _notice:Sprite3D
var _name:Label3D
var _walk_id:=0
var _depart:=-1.
var sailor_x:=0.
var sailor_talking:=false

# 汽笛一响，她先回头，再沿来路离开。收回问题可重听，作出决定后读档不重演。
func ship(m)->void:
	var trip:int=m.s.get_instance_id()
	var settled:bool=m.s.flow.flags.has("plan")
	if _walk_id!=trip:
		_walk_id=trip
		_depart=m.phase-8. if settled else -1.
	var host=m.get_parent()
	var speaking:bool=m.lens.speaker=="stall"
	sailor_talking=speaking and "panel" in host and host.panel.arg in ["sailor","lan"]
	if not settled and (not speaking or not "panel" in host or host.panel.arg not in ["crate","notice"]):
		_depart=-1.
	elif _depart<0.:
		_depart=m.phase
	sailor_x=0. if _depart<0. else maxf(0.,m.phase-_depart-.34)*128.

func begin(id:String,impact:=Callable())->void:
	stop()
	scene=id
	seconds=0.
	_fallen=false
	_impact=impact

func stop()->void:
	scene=""
	_impact=Callable()
	for item in [_ash,_cigar,_glasses]:
		if is_instance_valid(item): item.hide()

func tick(m,delta:float)->void:
	if scene=="": return
	if scene=="well":
		if m.s.flow.stage!="walk" or not m.s.flow.flags.has("lost"):
			stop()
			return
		if not m.active: return
		if _impact.is_valid() and (seconds+delta>=SPLASH or m.T.reduced):
			_impact.call()
			_impact=Callable()
	seconds+=delta
	if scene in gear.SPAN and (m.s.flow.stage!="intro" or m.goal!="" or seconds>=gear.SPAN[scene]):
		stop()
		return
	if m.T.reduced or (scene=="intro" and (m.s.flow.stage!="intro" or m.goal!="" or seconds>2.75)) or (scene=="well" and seconds>=END_WELL):
		stop()

func focus()->float:
	return smoothstep(0.,.61,seconds)*(1.-smoothstep(1.32,END_WELL,seconds))

func bend()->float:
	return smoothstep(.03,.63,seconds)*(1.-smoothstep(1.52,END_WELL,seconds))

func _stick(parent:Node,length:float,radius:float,hue:Color)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.height=length
	mesh.top_radius=radius
	mesh.bottom_radius=radius*.93
	mesh.radial_segments=12
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=hue
	mesh.material=mat
	node.mesh=mesh
	parent.add_child(node)
	return node

func prepare(b)->void:
	var k=b.keeper
	gear.restore(k)
	k.seated=1.-smoothstep(1.92,2.72,seconds) if scene=="intro" else 0.
	if scene=="well": k.wear_glasses(seconds<SLIP)
	if k.seated>0.: b.player_body.position.x-=b.UNIT*12.*k.seated

func pose(b,m)->void:
	gear.apply(b,m,scene,seconds)
	_water_stall(b,m)
	if scene=="": return
	var k=b.keeper
	var t:=seconds
	if scene=="intro":
		var pick:=smoothstep(.13,.72,t)
		var tap:=sin(PI*clampf((t-.83)/.19,0.,1.))
		var w:=1.-smoothstep(1.6,2.33,t)
		k._rest_hand((k.head.transform*Vector3(-41.,7.,-12.)).lerp(Vector3(-103.,52.-16.*tap,-25.),pick),w)
		if not _cigar:
			_cigar=_stick(k.joints["Hand-1"],27.,3.8,Color("804a2e"))
			_cigar.position=Vector3(-15.,-13.,-5.)
			_cigar.rotation.z=1.42
			var coal:=_stick(_cigar,3.2,3.7,Color("ff903f"))
			coal.position.y=14.
			_ash=_stick(b.view,.024,.008,Color("cdc3b0"))
		_cigar.visible=w>.18
		_ash.visible=t>.941 and t<1.46
		if t<=.96 or not _fallen:
			_ash.global_position=_cigar.to_global(Vector3(0.,15.,0.))
			_start=_ash.global_transform
			_fallen=true
		if _ash.visible:
			var d:=maxf(t-.96,0.)
			_ash.global_position=_start.origin+Vector3(d*.19,-2.2*d*d,0.)
			_ash.rotation.z=d*6.
		return
	if scene=="well":
		# 义腿在矮栏前卡了两下，镜架滑下。伸手摸空，直起身还回头看一眼。
		var hitch:=sin(PI*clampf((t-.08)/.20,0.,1.))+sin(PI*clampf((t-.34)/.21,0.,1.))
		k.spine.rotation.z+=.23*bend()+.08*hitch
		k.head.rotation.z+=.58*bend()+.21*smoothstep(.8,1.16,t)*(1.-smoothstep(1.48,2.,t))+.06*hitch
		k.head.rotation.y+=.42*sin(PI*clampf((t-1.53)/.59,0.,1.))
		var grasp:=smoothstep(.58,.87,t)*(1.-smoothstep(1.08,1.48,t))
		if grasp>0.:
			var target:Vector3=(k.head.transform*Vector3(-43.,18.,-12.)).lerp(Vector3(-137.,18.,-24.),smoothstep(.8,1.2,t))
			k._rest_hand(target,grasp)
		if not _glasses:
			_glasses=k._frames.duplicate()
			b.view.add_child(_glasses)
		_glasses.visible=t>=SLIP and t<SPLASH
		if t<SLIP or not _fallen:
			_start=k._frames.global_transform
			_fallen=true
		if _glasses.visible:
			# 镜片中心沿抛物线落到井水，旋转轴通过镜架而非父节点的头颈。
			var u:float=(t-SLIP)/(SPLASH-SLIP)
			var origin:=_start*LENS
			var landing:Vector3=b.point(WATER.x,WATER.y,0.)
			var center:=origin.lerp(landing,u)
			center.y=lerpf(origin.y,landing.y,u*u)
			var spin:=Basis(Vector3.FORWARD,u*3.9)*Basis(Vector3.UP,u*1.75)*_start.basis
			_glasses.global_transform=Transform3D(spin,center-spin*LENS)

# 桌子处在行人和摊主之间，与两者共用偏轴相机和深度缓冲。
func _water_stall(b,m)->void:
	if m.s.flow.stage!="walk":
		if _stall: _stall.hide()
		return
	if not _stall:
		_stall=Sprite3D.new()
		_stall.texture=Threshold.Props
		_stall.region_enabled=true
		_stall.region_rect=Rect2(644,15,604,578)
		_stall.modulate=Color("bdaf95")
		_stall.pixel_size=b.UNIT
		_stall.alpha_cut=SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		b.view.add_child(_stall)
		_notice=Sprite3D.new()
		_stall.add_child(_notice)
		_notice.texture=preload("res://art/freight_slip.png")
		_notice.pixel_size=b.UNIT*130./_notice.texture.get_width()
		_notice.modulate=Color("c4b398")
		_notice.alpha_cut=SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		var title:=Label3D.new()
		_notice.add_child(title)
		title.text="CANTEEN   27"
		title.font=preload("res://ui/theme.gd").story()
		title.font_size=23
		title.outline_size=0
		title.pixel_size=b.UNIT
		title.modulate=Color("63271d")
		title.position=Vector3(0,26*b.UNIT,.01)
		_name=Label3D.new()
		_notice.add_child(_name)
		_name.text="V. RANE"
		_name.font=title.font
		_name.font_size=24
		_name.outline_size=0
		_name.pixel_size=b.UNIT
		_name.modulate=Color("211912")
		_name.position=Vector3(0,-37*b.UNIT,.012)
	var signed_name:bool=m.s.water_book.public_name
	_notice.position=Vector3(29.,-82. if signed_name else 12.,0.)*b.UNIT+Vector3(0,0,.08)
	_notice.rotation=Vector3(0. if signed_name else -1.33,0.,-.08)
	_name.visible=signed_name
	const DEPTH:=-36.
	var k:float=1.-DEPTH/b.FOCAL
	var area:Rect2=Threshold.WALK_OBJECTS.stall
	var anchor:Vector3=b.point(area.get_center().x,615.-area.size.y*.5,0.)
	_stall.position=b.camera.position.lerp(anchor,k)
	_stall.scale=Vector3(area.size.x/604.,area.size.y/578.,1.)*k
	_stall.show()

func foreground(c,m)->void:
	if m.s.flow.stage!="walk" or not m.street.visible: return
	if scene!="well" or seconds<SPLASH: return
	var since:=seconds-SPLASH
	for i in 2:
		var progress:=clampf((since-.13*i)/.59,0.,1.)
		if progress<=0. or progress>=1.: continue
		c.draw_set_transform(WATER,.035,Vector2(1.,.22))
		c.draw_arc(Vector2.ZERO,2.+progress*17.,0.,TAU,29,Color("d1dacf",1.-progress),1.6,true)
		c.draw_set_transform(Vector2.ZERO)
	if since<.32:
		for i in [-3,-2,-1,1,2,3]:
			var drop:=WATER+Vector2(i*12.*since,245.*since*since-(78.-abs(i)*7.)*since)
			if drop.y>WATER.y: continue
			c.draw_circle(drop,.83,Color("c3d8d5",1.-since/.32))
