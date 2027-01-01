extends "res://world/bench_models.gd"

const TRACKS=preload("res://raid/record_beats.gd")
const CASE:=Vector3(-3.34,-.96,.33)
const DISC:=Vector3(-.487,.641,0)
const TINT:={"night":"aa472c","boat":"28736e","seat":"916635"}
var lid:Node3D
var sleeve:Node3D
var disk:Node3D
var dirt:Node3D
var grid:Node3D
var weight:Node3D
var item:Node3D
var title:Label3D
var labels:=[]
var opened:=false
var lifted:=false
var flipped:=false
var stacked:=false
var locked:=false
var aligned:=0
var playing:=false
var orbit:=-.05
var pitch:=.84
var zoom:=1.
var sleeve_print:StandardMaterial3D
var handle:Node3D
var preview:=""
var fraction:=0.
var ink_offset:=0.
var plate_lift:=0.
var clamp_lift:=0.
var light:OmniLight3D
var _lit:=""
const PLATE:=Vector3(3.26,-.992,.21)
const CAP:=Vector3(-2.23,-.979,1.95)
const NEEDLE:=Vector3(-.218,-.088,1.431)
const STOP:=PI/4.
var camera:Camera3D
var dial_turn:=0.
var grip:=0.

func mount() -> void:
	build("record",{})
	_spin.get_child(0).hide()
	# 整张旧台垫和机脚在同一个透视空间里。边沿以内接住机盒、片套和压片的投影。
	var mat:=MeshInstance3D.new()
	var cloth:=PlaneMesh.new()
	cloth.size=Vector2(10.55,5.82)
	mat.mesh=cloth
	mat.position=Vector3(-.24,-1.095,.06)
	var surface_ink:=StandardMaterial3D.new()
	surface_ink.albedo_texture=preload("res://art/repair_mat.png")
	surface_ink.albedo_color=Color("cecdbe")
	surface_ink.roughness=.97
	surface_ink.metallic_specular=.13
	surface_ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.material_override=surface_ink
	add_child(mat)
	lid=_pivot(self,Vector3(0,.54,-1.34))
	_block(lid,Vector3(0,.58,1.35),Vector3(4,.084,2.72),"754534",.034,WOOD)
	_block(lid,Vector3(0,.27,2.658),Vector3(4,.60,.10),WOOD_DARK,.043,WOOD)
	for side in [-1,1]:
		_block(lid,Vector3(side*1.94,.27,1.31),Vector3(.12,.6,2.64),WOOD_DARK,.036,WOOD)
		_block(lid,Vector3(side*1.22,0,0),Vector3(.27,.13,.10),BRASS,.038,METAL)
	_block(lid,Vector3(0,.512,1.33),Vector3(3.73,.04,2.36),"374749",.025,CLOTH)
	_ink(lid,Vector3(0,.48,1.31),"海   燕     ·    HY 2",.248,CREAM).rotation.x=PI/2.
	# 铜扣随盖子转动，抓点按实际投影取，不在屏幕上写死。
	handle=_pivot(lid,Vector3(0,.265,2.759))
	_block(handle,Vector3.ZERO,Vector3(.61,.317,.075),BRONZE,.04,METAL)
	for side in [-1,1]:
		_rod(handle,Vector3(side*.235,0,.036),Vector3(side*.235,0,.17),.05,BRASS)
	_rod(handle,Vector3(-.243,0,.17),Vector3(.243,0,.17),.055,BRASS)
	_block(lid,Vector3(0,.63,1.31),Vector3(1.75,.026,.427),BRONZE,.014,METAL)
	_ink(lid,Vector3(0,.654,1.31),"海   燕    ·    HY 2",.175,CREAM).rotation.x=-PI/2.
	sleeve=_pivot(self,CASE-Y*.065)
	sleeve.rotation.x=-PI/2.
	_block(sleeve,Vector3.ZERO,Vector3(2.39,2.39,.058),"bfa377",.018,CLOTH)
	title=_ink(sleeve,Vector3(0,-.94,.157),"",.18,CREAM)
	var paper:=MeshInstance3D.new()
	var surface:=QuadMesh.new()
	surface.size=Vector2(2.5,2.5)
	paper.mesh=surface
	paper.position=Z*.129
	sleeve_print=StandardMaterial3D.new()
	sleeve_print.albedo_texture=preload("res://art/record_sleeves.png")
	sleeve_print.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sleeve_print.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sleeve_print.alpha_scissor_threshold=.28
	sleeve_print.roughness=.94
	paper.material_override=sleeve_print
	sleeve.add_child(paper)
	disk=_pivot(self,CASE)
	_disc(disk,Vector3.ZERO,1.11,.029,"101217",VINYL,1.065)
	for sign in [-1,1]:
		for r:float in [1.067,.89,.855,.67,.45]:
			_disc(disk,Z*.017*sign,r,.005,"474147",METAL,.007)
		var face:=_disc(disk,Z*.021*sign,.402,.01,SEA,MATTE,.358)
		var text:=_ink(disk,Z*.032*sign+Y*.17,"",.11,CREAM,sign<0)
		labels.append([face,text])
		_ink(disk,Z*.032*sign-Y*.21,"A" if sign>0 else "B",.15,CREAM,sign<0)
		_block(disk,Z*.026*sign+X*.57,Vector3(.36,.083,.014),BRASS)
	dirt=_pivot(disk,Z*.039)
	for i in 52:
		var point:=Vector3(.265*sin(2.5*i)+.08*cos(.52*i),.237*cos(.5*i),.00051*i)
		var flake:=_disc(dirt,point,.018+.012*(i%5),.002,"b3a488" if i%3==0 else "766658",CLOTH)
		flake.scale.x=.51+.2*(i%8)
		flake.rotation.z=.7*sin(i)
	grid=_pivot(self,PLATE)
	grid.rotation.x=-PI/2.
	var sheet:=_disc(grid,Vector3.ZERO,.976,.022,"85bcc1",MATTE,.93)
	var acetate:=StandardMaterial3D.new()
	acetate.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	acetate.albedo_color=Color(.30,.7,.72,.25)
	acetate.roughness=.25
	sheet.material_override=acetate
	_disc(grid,Z*.012,.946,.009,"afbaad",METAL,.009)
	for i in 16:
		var tick:=_pivot(grid,Z*.016)
		tick.rotation.z=i*TAU/16
		_block(tick,X*.89,Vector3(.096,.009,.006),STEEL)
	_block(grid,X*.84+Z*.02,Vector3(.278,.083,.018),"99f4d2",.004,ENAMEL)
	weight=_pivot(self,CAP)
	weight.rotation.x=-PI/2.
	_disc(weight,Vector3.ZERO,.21,.145,BRONZE,METAL)
	_disc(weight,Z*.092,.172,.074,BRASS,METAL)
	_disc(weight,Z*.133,.137,.02,BAKELITE)
	item=_pivot(self,Vector3(-3.46,-.814,1.965))
	light=OmniLight3D.new()
	light.light_color=Color("ffdb99")
	light.omni_range=2.2
	light.light_energy=0.
	add_child(light)
	camera=Camera3D.new()
	add_child(camera)
	camera.fov=32
	camera.current=true
	angle(0.,0.)
	equipment(false,false)
	reset("boat")

func equipment(star:bool,trim:bool) -> void:
	for old in item.get_children(): old.free()
	var shade:=SEA if trim else IRON
	if star:
		_block(item,Vector3.ZERO,Vector3(1.55,.52,.58),shade,.099,ENAMEL)
		_block(item,Z*.302,Vector3(1.37,.39,.042),WOOD_DARK,.046,WOOD)
		_disc(item,Z*.36,.255,.16,BRASS)
		_disc(item,Z*.445,.205,.045,INK)
		_disc(item,Z*.47,.157,.02,SEA)
		_block(item,Vector3(-.47,.295,.08),Vector3(.28,.105,.27),STEEL)
	else:
		item.rotation.y=-.42
		_rod(item,-X*.7,X*.52,.205,shade,ENAMEL)
		for i in 9:
			_rod(item,X*(-.66+i*.076),X*(-.64+i*.076),.213,BAKELITE)
		_rod(item,X*.385,X*.704,.285,BRONZE)
		_rod(item,X*.69,X*.725,.24,CREAM,ENAMEL)
		_block(item,X*.197+Y*.19,Vector3(.18,.085,.17),RED,.035)

func reset(key:String) -> void:
	title.text=TRACKS.TITLE[key]
	var n:=TRACKS.TITLE.keys().find(key)
	sleeve_print.uv1_scale=Vector3(.46,.46,1.)
	sleeve_print.uv1_offset=Vector3(.024+float(n%2)*.487,.016+floorf(float(n)/2.)*.491,0.)
	unhand()
	_speed=0.
	_angle=0.
	grip=0.
	dial_turn=0.
	plate_lift=0.
	clamp_lift=0.
	ink_offset=PI*.5
	for i in 2:
		labels[i][0].material_override=_finish(TINT[key],MATTE)
		labels[i][1].text=title.text
	lifted=false
	playing=false
	stacked=false
	locked=false
	flipped=false
	aligned=2
	dirt.visible=true

	_pose(0.)

func angle(dx:float,dy:float,dz:=0.) -> void:
	orbit=clampf(orbit+dx,-.56,.56)
	pitch=clampf(pitch+dy,.49,1.35)
	zoom=clampf(zoom+dz,.88,1.53)
	var focus:=Vector3(-.16,.48,.13)
	camera.position=focus+Vector3(sin(orbit)*cos(pitch),sin(pitch),cos(orbit)*cos(pitch))*11.35/zoom
	camera.look_at(focus)

func spot(which:String) -> Vector3:
	match which:
		"lid": return handle.to_global(Z*.16) if not opened else lid.to_global(Vector3(0,.51,1.22))
		"cover": return sleeve.to_global(Z*.14)
		"disc","wipe": return disk.global_position
		"grid","ring": return grid.global_position
		"mark": return grid.to_global(X*.83+Z*.02)
		"weight": return weight.to_global(Z*.12)
		"gear": return item.global_position
		"play": return _arm.to_global(NEEDLE)
		"peg": return DISC+Y*.066
		"rest": return CASE
		"plate": return PLATE
		"cap": return CAP
	return Vector3.ZERO

func point(which:String) -> Vector2:
	return camera.unproject_position(spot(which))

func _ring(at:Vector2,origin:Vector3,r:float) -> bool:
	var ground=Plane(Y,origin.y).intersects_ray(camera.project_ray_origin(at),camera.project_ray_normal(at))
	return ground!=null and origin.distance_to(ground)<=r

func index_angle(at:Vector2)->float:
	var ground=Plane(Y,spot("grid").y).intersects_ray(camera.project_ray_origin(at),camera.project_ray_normal(at))
	if ground==null: return 0.
	var v:Vector3=ground-spot("grid")
	return atan2(-v.z,v.x)

func _box(at:Vector2,node:Node3D,lo:Vector3,hi:Vector3)->bool:
	var cloud:=PackedVector2Array()
	for x in [lo.x,hi.x]:
		for y in [lo.y,hi.y]:
			for z in [lo.z,hi.z]:
				cloud.append(camera.unproject_position(node.to_global(Vector3(x,y,z))))
	return Geometry2D.is_point_in_polygon(at,Geometry2D.convex_hull(cloud))

func pick(at:Vector2,can:Array) -> String:
	if "play" in can:
		var arm:=camera.unproject_position(_arm.global_position)
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at,arm,point("play")))<24.: return "play"
	if "weight" in can and (at.distance_to(point("weight"))<27. or _ring(at,spot("weight"),.29)): return "weight"
	if "grid" in can and _ring(at,spot("grid"),1.07): return "grid"
	if "disc" in can and _ring(at,spot("disc"),1.16): return "disc"
	if "cover" in can and _box(at,sleeve,Vector3(-1.26,-1.25,0),Vector3(1.39,1.25,.17)): return "cover"
	if "lid" in can and (at.distance_to(point("lid"))<34. or _box(at,lid,Vector3(-2.,.01,.03),Vector3(2.,.68,2.78))): return "lid"
	if "gear" in can and item.visible and _box(at,item,Vector3(-.8,-.23,-.3),Vector3(.8,.3,.3)): return "gear"
	return ""

func light_on(key:String)->void:
	_lit=key

func hand(kind:String,progress:float)->void:
	preview=kind
	fraction=progress
	_pose(0.)

func unhand()->void:
	preview=""
	fraction=0.
	_lit=""

func _travel(label:String,now:float,done:bool,speed:float,dt:float)->float:
	if preview==label: return 1.-fraction if done else fraction
	return move_toward(now,float(done),dt*speed)

func _process(dt:float) -> void:
	if not camera: return
	animate(dt,playing,0,playing)
	_pose(dt)

func _pose(dt:float)->void:
	var cover_angle:=_travel("lid",-lid.rotation.x/1.76,opened,2.75,dt)
	lid.rotation.x=-1.76*cover_angle
	grip=_travel("cover",grip,lifted,2.1,dt)
	var progress:=smoothstep(0.,1.,grip)
	sleeve.position=CASE-Y*.065-X*(.26*progress)
	disk.position=(CASE+X*.24).lerp(DISC,progress)+Y*(sin(PI*grip)*1.78+.035)
	dial_turn=PI*_travel("turn",dial_turn/PI,flipped,2.05,dt)
	disk.position.y+=sin(dial_turn)*1.16
	disk.quaternion=Quaternion(Y,_angle)*Quaternion(X,-PI*.5)*Quaternion(Y,dial_turn)
	if dirt.visible:
		var end:=fraction if preview=="wipe" else 0.
		for i in dirt.get_child_count(): dirt.get_child(i).visible=i>=floori(end*dirt.get_child_count())
	plate_lift=_travel("grid",plate_lift,stacked,2.48,dt)
	grid.position=PLATE.lerp(DISC+Y*.095,plate_lift)+Y*sin(plate_lift*PI)*1.39
	if preview=="ring":
		ink_offset=fraction
	else:
		ink_offset=rotate_toward(ink_offset,aligned*STOP,dt*6.9)
	grid.quaternion=Quaternion(Y,(_angle+ink_offset-(PI if flipped else 0.)) if plate_lift>.01 else PI*.20)*Quaternion(X,-PI*.5)
	clamp_lift=_travel("weight",clamp_lift,locked,2.7,dt)
	weight.position=CAP.lerp(DISC+Y*.213,clamp_lift)+Y*sin(clamp_lift*PI)*1.15
	if preview=="play":
		_arm.rotation.y=-.69*(1.-fraction if playing else fraction)
		_arm.position.y=.85+.128*sin(fraction*PI)
	elif _arm and _arm.rotation.y<-.63 and stacked:
		_arm.position.y+=.046
	if _lit!="":
		light.position=spot(_lit)+Y*.82+Z*.25
	light.light_energy=move_toward(light.light_energy,.63 if _lit!="" else 0.,dt*4.1)
