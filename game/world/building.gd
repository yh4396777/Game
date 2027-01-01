extends Node2D
## 横剖面的通道在 z=0，脚点与存档、地标共用 1600×900 坐标。
## 楼梯在后排，扶手在演员和镜头之间，平地行走则从扶手前方经过。

const MID := Vector2(800,450)
const NightFrame = preload("res://world/night_frame.gd")
const UNIT := 0.01
const FOCAL := 1040.0
const REAR := -96.0
const BACK := REAR-48
const Motion = preload("res://world/actor.gd")
const LocalLight = preload("res://world/local_light.gd")
const Ground = preload("res://world/ground_light.gd")
var _projected := Ground.new()
const TREADS := Motion.TREADS
const Keeper = preload("res://world/keeper_3d.gd")
var opening=preload("res://world/opening_performance.gd").new()
const RESIDENTS := {
	"clerk":["buyer",Vector2(815,615),-1,98.],
	"engineer":["buyer",Vector2(1040,615),-1,104.],
	"keeper":["buyer",Vector2(1040,615),1,102.],
	"stallholder":["vendor",Vector2(643,615),-1,105.],
	"neighbour":["buyer",Vector2(584,615),1,97.],
	"liang":["vendor",Vector2(608,315),1,104.],
	"lan":["buyer",Vector2(475,315),1,98.],
	"family":["buyer",Vector2(1268,615),-1,96.],
	"steward":["buyer",Vector2(445,315),1,109.],
	"dealer":["vendor",Vector2(592,765),1,99.],
	"xiaoman":["buyer",Vector2(499,615),1,97.],
	"announcer":["buyer",Vector2(735,465),-1,104.],
	"bar":["buyer",Vector2(816,465),-1,100.]
}
const HEIGHT := 150.0
const SHOP := Vector2(959,1089)
const FLAT := Vector2(896,1065)
const WALL := preload("res://art/facade.png")

var view := SubViewport.new()
var camera := Camera3D.new()
var player_body := Node3D.new()
var keeper = preload("res://world/keeper_3d.gd").new()
var _shadow := Sprite3D.new()
var _contacts := [Sprite3D.new(),Sprite3D.new()]
var _reflected := false
var _foot := Vector2.ZERO
var _splash := 0.0
var _wetness := 0.
var _cast := 1.0
var _image := Sprite2D.new()
var _structure := MultiMeshInstance3D.new()
var _motion := Node2D.new()
var _actors: Array[Dictionary] = []
var _residents := [Motion.new(),Motion.new(),Motion.new(),Motion.new()]
var _receiving_run:=0
var _walls: Array[Sprite3D] = []
var _apartment := -1
var _parts: Array[Transform3D] = []
var _colors: Array[Color] = []
var _pixels := Vector2i.ZERO
var _frame_size := Vector2.ZERO
var _handover
var _cross_arm
var _works:=preload("res://world/yard_machine.gd").new()
var _vertical:=preload("res://world/vertical_pose.gd").new()

static func point(x: float,y: float,z: float) -> Vector3:
	return Vector3(x-MID.x,MID.y-y,z)*UNIT

func setup(map) -> void:
	view.size = Vector2i(1600,900)
	view.msaa_3d = Viewport.MSAA_4X
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	view.add_child(camera)
	camera.position.z = FOCAL*UNIT
	camera.current = true
	view.add_child(_structure)
	view.add_child(_works)
	_image.texture = view.get_texture()
	add_child(_projected)
	add_child(_image)
	add_child(_motion)
	_motion.hide()
	_actor(map.guest)
	for i in map.watchers.size():
		map.watchers[i]._guest_id = "patrol%d" % (i+1)
		_actor(map.watchers[i])
	for person in _residents: _actor(person)
	# 行动步相、脚步声和灯光仍共享一个控制器。主角只由当前世界的三维模型成像。
	_motion.add_child(map.player)
	view.add_child(player_body)
	player_body.add_child(keeper)
	var pool: Texture2D = map._pool([Color("03060aef"),Color("03060ab5"),Color("03060a00")])
	for patch in [_shadow,_contacts[0],_contacts[1]]:
		patch.texture = pool
		patch.pixel_size = UNIT/256.0
		patch.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		view.add_child(patch)

# 控制器保存脚点、光源和步相。人物第一次入镜时才装配关节模型。
func _actor(actor: Motion) -> void:
	_motion.add_child(actor)
	_actors.append({"actor":actor,"model":null,"shade":null,"contacts":[],"ground":null})

func _family_at(s,ids:Array) -> void:
	var here:String=s.harbor.area
	var table:String=s.neighbours.table(s)
	var home:bool=table in ["supper","listening"] or s.market.flags.get("reunion",false) or s.neighbours.father_day>0
	if here==("ferry" if home else "depot"): ids.append("liang")
	if here=="ferry" and not s.harbor.boarded:
		ids.append("lan")
		if s.harbor.informed: ids.append("family")
	if not s.flow.modern or s.flow.stage!="trading": return
	# 今晚谁在秤边，先核对当场约定和还在手里的差事。
	var r=s.records
	if here=="depot" and r.has_evidence() and r.trip>r.evidence_on:
		# 巡楼时已用同一张脸。等人走下楼道，才让他站回秤旁，不能有两个报幕人。
		var in_aisle:bool=s.run.patrols.any(func(a):return a.floor==2 and (not a.gone or a.delay>0.))
		if not in_aisle: ids.append("announcer")
		if r.bar_at_scales(): ids.append("bar")
	# 交完最后一箱也等玩家离开轮渡才换场，避免人从手边突然消失。
	var receiving:bool=_receiving_run==s.run.get_instance_id() or s.run.carrying()
	var visiting:bool=not receiving and r.at_scales(s)
	if here==("depot" if visiting else "ferry"):
		ids.append("xiaoman")
		if here=="ferry": _receiving_run=s.run.get_instance_id()

func _residents_at(m) -> void:
	var harbor = m.s.harbor
	if harbor.area!="ferry": _receiving_run=0
	var ids := []
	if m.s.flow.stage=="walk":
		opening.ship(m)
		ids=["stallholder"]
		if opening.sailor_x<680.: ids.append("neighbour")
	elif m.places.has("old_barrow"):
		ids=["dealer"]
		var visitor:String=m.s.neighbours.theatre.visitor(m.s)
		if visitor!="": ids.append(visitor)
	elif m.s.away():
		match harbor.area:
			"street":
				for key in preload("res://shop/street_contacts.gd").visitors(m.s):
					ids.append(m.s.local_trade.BONDS[key].partner)
			"depot","ferry": _family_at(m.s,ids)
			"club": ids.append("steward")
			"subway": ids.append("dealer")
	for i in _residents.size():
		var resident: Motion = _residents[i]
		resident.visible = i<ids.size()
		if not resident.visible: continue
		var spec: Array = RESIDENTS[ids[i]]
		if resident._guest_id!=ids[i]:
			resident.setup(spec[0])
			resident._guest_id = ids[i]
		var previous:=resident.position.x
		resident.position = spec[1]
		if ids[i]=="neighbour" and opening.sailor_x>0.:
			resident.position.x-=opening.sailor_x
			resident.pose(-1,true)
			resident.travel("walk",absf(previous-resident.position.x))
		else: resident.pose(spec[2],false)
		if m.places.has("old_barrow"):
			resident.position=Vector2(201 if ids[i]=="dealer" else 238,615)
			resident.pose(1,false)
		if ids[i]=="stallholder" and m.lens.speaker=="stall": resident.pose(1,false)
		if harbor.area=="street" and harbor.roaming and not m.stair and m.s.level==1:
			var gap_x:float=m.player.position.x-resident.position.x
			if absf(gap_x)<172.:
				resident.pose(1 if gap_x>0 else -1,false)
				if _addressed(m,ids[i]): resident.travel("reach",0)
		if ids[i]=="liang" and harbor.area=="ferry":
			resident.position=Vector2(832,615)
			resident.pose(-1,false)
		if ids[i] in ["announcer","bar"]:
			resident.pose(1 if m.player.position.x>resident.position.x else -1,false)
		if ids[i]=="xiaoman":
			if harbor.area=="depot":
				resident.position=Vector2(476,465)
				resident.pose(1 if m.player.position.x>476 else -1,false)
			elif harbor.area=="ferry" and (m.lens.speaker=="listening" or m.s.neighbours.table(m.s)!=""):
				resident.position=Vector2(728,615)
				resident.pose(1,false)
				if m.lens.speaker=="listening": resident.travel("reach",0)
			else:
				resident.position=Vector2(610,615)
				resident.pose(-1,false)
				if m.s.run.carrying(): resident.travel("reach",0)
		if ids[i] in ["dealer","steward"] and harbor.city.preview!="":
			resident.travel("reach",0)
		resident.update_light(m)

func _addressed(m,id:String) -> bool:
	var who:String=m.lens.speaker
	if who=="stall": return id==("neighbour" if opening.sailor_talking else "stallholder")
	if not who.begins_with("street_contact_"): return false
	return m.s.local_trade.BONDS.get(who.trim_prefix("street_contact_"),{}).get("partner","")==id

func _stage_actor(m,row: Dictionary,chamber: bool) -> void:
	var actor: Motion = row.actor
	var shown := actor.visible and not chamber
	if not shown and not row.model: return
	if not row.model:
		row.model = Keeper.new()
		view.add_child(row.model)
		row.ground=Ground.new()
		add_child(row.ground)
		move_child(row.ground,_image.get_index())
		row.shade = _shadow.duplicate()
		view.add_child(row.shade)
		for boot in _contacts:
			var pad: Sprite3D = boot.duplicate()
			row.contacts.append(pad)
			view.add_child(pad)
	var model: Keeper = row.model
	model.visible = shown
	model.set_process(shown)
	row.shade.visible = shown
	if not shown: row.ground.hide()
	for pad in row.contacts: pad.visible = shown
	if not shown: return
	var look:String=actor.picture_id
	if actor._guest_id=="neighbour": look="family"
	if actor._guest_id=="patrol3" and m.s.harbor.area=="depot" and m.s.flow.modern:
		look="announcer"
	model.as_guest(actor._character(),actor._guest_id,look)
	model.speaking=_addressed(m,actor._guest_id)
	var water:bool=actor._guest_id=="neighbour" and m.s.flow.stage=="walk" and opening.sailor_x==0.
	model.examining=water or actor._guest_id=="liang" and m.s.harbor.area=="ferry"
	model.study_kind="water" if water else ""
	var feet := actor.position
	# 让出近侧的行走通道，按偏轴镜头反投影楼面，避免后排的靴底浮起。
	var gap:Vector2=actor.position-m.player.position
	var closing:bool=actor._role=="patrol" and actor._phase=="walk" and absf(gap.y)<32. and gap.x*actor._direction<0.
	model.approaching=.82*(1.-smoothstep(155.,241.,absf(gap.x))) if closing else 0.
	var passing:float=(1.-smoothstep(18.,72.,absf(gap.x)))*(1.-smoothstep(45.,115.,absf(gap.y)))
	# A walker yields towards the back landing before the keeper turns
	# onto a stair. One foot plane is retained at both ends of the change.
	# 摊主和街坊站在通道后排。绕行走前排，不能带着街坊左右滑动或缩放。
	var fixed:=actor._guest_id in RESIDENTS or actor._guest_id.begins_with("road_")
	# 立体楼板从 z=-32.5 铺到前沿，居民与巡逻者都要站在板上。
	# 街道和码头只有画出来的地面，保留前后排，再反投影脚点。
	var solid:bool=m.house.visible
	var lane:=-25. if solid else (-72. if fixed else -30.)
	var depth:=lerpf(lane,-132. if fixed else -119.,passing*float(m.stair_depth))
	# 司机在临街的轮胎旁接人，站在车前沿，给老雷留半步错身。
	if actor._guest_id=="road_driver": depth=-12.
	var k := 1.-depth/FOCAL
	var x := MID.x+(feet.x-MID.x)*k-camera.position.x/UNIT*(k-1.)
	var y:=feet.y if solid else MID.y+(feet.y-MID.y)*k+camera.position.y/UNIT*(k-1.)
	model.position=point(x,y,depth)
	var ray := camera.position-model.position
	var yaw := atan2(ray.x,ray.z)
	var height := 103.
	if actor._guest_id in RESIDENTS:
		height = RESIDENTS[actor._guest_id][3]
	model.basis = Basis(Vector3.UP,yaw).scaled_local(Vector3(cos(yaw),1,1)*height*UNIT*k/1.7)
	var reach := .67 if actor._phase=="reach" else 0.
	if actor._phase=="hurt": reach=.92
	model.set_stride(actor.cycle_px,height)
	model.condition(m.s,false,actor._exposed,m.weather.temperature)
	model.perform(actor._phase,actor.stride,actor._direction,reach,false,actor._rain,m.phase)
	actor.illuminate(model,passing)
	_ground(actor,model,row.shade,row.contacts,point(x,y,depth),height*k/108.)

# 鞋底和投影使用同一个关节姿势。横向投影由主灯和窗光决定，近处的阴影随抬脚收淡。
func _ground(actor: Motion, model: Keeper, shadow: Sprite3D, contacts: Array,
		floor_at: Vector3, size: float, depth := 0.) -> void:
	var span := actor._cast*(1.-depth)*size
	var weight := actor.modulate.a
	var support := 1.-.68*depth
	var strength := clampf(.43+.19*actor._power+.13*actor._window_power,.43,.78)
	var height := (11. if actor._rain or size>1.25 else 7.8)*size
	shadow.position = floor_at+Vector3(span*.48,.25,1.)*UNIT
	shadow.scale = Vector3((58.*size+absf(span)*1.34)*support,height*support,1.)
	shadow.modulate.a = strength*weight*support*.60
	for i in 2:
		var boot: Node3D = model.joints["Boot-1" if i==0 else "Boot1"]
		var pad: Sprite3D = contacts[i]
		var sole := boot.to_global(Vector3(-13,-20,0))
		var rise := maxf(0.,(sole.y-floor_at.y)/(UNIT*size))
		var alpha := 1.-smoothstep(1.,9.,rise)
		# 台阶上的每个鞋底都在不同高度。脚跟随着踏板上下移动，不在楼层间留黑斑。
		var cast_y := lerpf(floor_at.y,sole.y,depth)
		pad.position = Vector3(sole.x,cast_y+.24*UNIT,sole.z+.7*UNIT)
		pad.scale = Vector3(24.+(1.-alpha)*9.,4.6+(1.-alpha)*2.,1.)*size
		pad.modulate.a = weight*(.19+.81*alpha)*support

func _resize() -> void:
	var window := get_window().size
	var frame := NightFrame.rect(self).size
	if window==_pixels and frame==_frame_size: return
	_pixels = window
	_frame_size = frame
	var density := minf(window.x/1600.0,window.y/900.0)
	# 保持像素密度，扩展视锥而不拉伸。仅改变镜头远近时不重新分配显存。
	var samples := maxi(100,ceili(density*107.0))*.01
	# 拖动窗口压成极窄长条时，避免按 900 像素的短边申请一张数万像素宽的纹理。
	samples=minf(samples,maxf(1.08*density,3200./maxf(frame.x,frame.y)))
	var height := maxi(1,roundi(frame.y*samples))
	view.size = Vector2i(ceili(height*frame.x/frame.y),height)

func _project(stage: Node2D) -> void:
	_resize()
	var center := stage.to_local(MID)
	var shift := (center-MID)*Vector2(1,-1)
	var pan := shift*0.09
	var near := 0.1
	# 偏轴视锥裁切到屏幕，避免把整栋建筑放大再截取中间一块。
	camera.position = Vector3(pan.x,pan.y,FOCAL)*UNIT
	camera.set_frustum(_frame_size.y*near/(FOCAL*stage.scale.x),(shift-pan)*near/FOCAL,near,30.0)
	_image.position = center
	_image.scale = Vector2.ONE*_frame_size.y/(view.size.y*stage.scale.x)

func screen_point(at: Vector3) -> Vector2:
	return _image.to_global(camera.unproject_position(at)-Vector2(view.size)*.5)

func reframe(map) -> void:
	_project(map.stage)
	# 暂停时没有下一帧行走更新，水面倒影仍须从新纹理的对应位置取样。
	if _projected.visible and _projected.film>.012:
		_projected.sync(map,map.player,keeper,map.stair_depth)
	for row in _actors:
		if row.ground and row.ground.visible and row.ground.film>.012:
			row.ground.sync(map,row.actor,row.model,0.)

func sync(map) -> void:
	var away: bool = map.s.away()
	var mode := 2 if not map.house.visible else int(away)
	if _apartment != mode or _architecture != map.house._area:
		_apartment = mode
		_architecture = map.house._area
		_construct(FLAT if away else SHOP)
	map.player.update_light(map)
	if not map.stage.visible: return
	_project(map.stage)
	_works.sync(map)
	var chamber: bool = map.lens.in_room
	# 站定时镜头仍可切换。移动中的步幅已经在 navigate 里用于推进步相。
	if map.player._phase=="idle":
		var body:float=map.lens.room.SCALE if chamber else 1.
		var pace:float=map.s.body.pace() if map.s.flow.modern else 1.
		map.player.set_cycle(keeper.steps,Motion.CYCLE_PX*body,pace,map.s.body.thirsty())
	_structure.visible = not chamber
	for wall: Sprite3D in _walls: wall.visible = not chamber
	_keeper(map,chamber)
	_residents_at(map)
	map.street.trail_stage.folk.stage(map)
	for row in _actors: _stage_actor(map,row,chamber)
	# 所有手部动作到位后再计算瞬时光源，双方看到的闪光在同一帧。
	LocalLight.apply(keeper,map,map.player.position,map.stair_depth)
	_projected.sync(map,map.player,keeper,map.stair_depth)
	for row in _actors:
		if row.model and row.model.visible:
			LocalLight.apply(row.model,map,row.actor.position)
			row.ground.sync(map,row.actor,row.model,0.)

func _keeper(m, chamber: bool) -> void:
	_vertical.restore(keeper)
	_works.restore(keeper)
	var actor = m.player
	var depth: float = m.stair_depth
	var z := REAR*depth
	var scale_factor: float = m.lens.room.SCALE if chamber else 1.0
	var factor := scale_factor*108.0*UNIT/1.7
	var feet: Vector2 = actor.position
	# 踏板和脚底使用同一高度；模型的抬腿由 IK 处理。
	player_body.position = point(feet.x,feet.y,z)
	# 消去偏轴镜头的横向放大，人物转身由角色骨架完成。
	var ray := camera.position-player_body.position
	var yaw := atan2(ray.x,ray.z)
	var facing := Basis(Vector3.UP,yaw)
	player_body.basis = facing.scaled_local(Vector3(cos(yaw),1,1)*factor)
	var lean: float = m.reach
	var phase: String = actor._phase
	var look: int = m.facing
	var stride: float = actor.stride
	keeper.transit=m.vertical_kind
	keeper.transit_dir=m.stair
	keeper.elevation=m.vertical_progress
	keeper.impact=m.landing_impact
	keeper.condition(m.s,m.quiet,actor._exposed,m.weather.temperature)
	var dispatch:bool=m.s.away() and m.s.run.carrying() and not m.stair
	var contact:bool=m.hand_at in preload("res://raid/wing_routes.gd").WORN_PATHS and m.hand_pull>0. and not dispatch and m.s.away() and not m.stair and m.places.has(m.hand_at) and m.s.run.shaken<=0.
	if _cross_arm and not contact:
		_cross_arm.release(keeper)
		_cross_arm=null
	if _handover and not dispatch:
		_handover.release(keeper)
		_handover=null
	if contact:
		if not _cross_arm:
			_cross_arm=preload("res://world/station_pose.gd").new()
			_cross_arm.action="brace"
			_cross_arm.plane=self
			_cross_arm.pixel=108./461.
			keeper.station=_cross_arm
		var x:float=m.places[m.hand_at][0]
		var grip:=preload("res://world/working_passage.gd").grasp(m.hand_at,feet.x-x,m.hand_pull)
		_cross_arm.sole=feet
		_cross_arm.anchor=Vector2(x,feet.y)+grip
		_cross_arm.facing=1 if _cross_arm.anchor.x>=feet.x else -1
		_cross_arm.t=.43*smoothstep(.0,.26,m.hand_pull)+.21*m.hand_pull
		look=_cross_arm.facing
		phase="idle"
		lean=0.
	if dispatch:
		if not _handover:
			_handover=preload("res://world/station_pose.gd").new()
			_handover.action="crate"
			_handover.plane=self
			m.facing=1 # 小满在配餐台右手边，面向她递箱。
			look=m.facing
			_handover.facing=m.facing
			_handover.pixel=108./461.
			_handover.sole=feet
			_handover.anchor=feet+Vector2(m.facing*23.,-61.)
			_handover.into_store=true
			keeper.station=_handover
		_handover.t=clampf(m.s.run.encounter.time/m.s.run.encounter.SPAN.carry,0.,1.)
		phase="idle"
		lean=0.
	if phase in ["up","down"]:
		var track:=FLAT if m.s.away() and not m.street.visible else SHOP
		var span:float=track.y-track.x
		if m.vertical_kind!="": span=17. if m.vertical_kind=="pipe" else 152.
		keeper.set_stride(2.*span/TREADS,108.*scale_factor,HEIGHT*(1. if phase=="up" else -1.)/TREADS)
	else:
		keeper.set_stride(actor.cycle_px,108.*scale_factor)
	if m.s.away():
		var run = m.s.run
		if run.slip>0:
			phase="evade"
			lean=sin(PI*run.slip/run.SLIP)
		elif run.shaken>0:
			phase="hurt"
			lean=sin(PI*run.shaken/0.26)
		elif run.untimed and run.encounter.cycle=="shot":
			phase="pulse"
			var shot:float=run.encounter.time
			lean=smoothstep(0.,.085,shot)*(1.-smoothstep(.17,.55,shot))
			look=run.pulse_dir
		elif run.untimed and run.encounter.cycle=="chop":
			phase="pulse"
			var chop:float=run.encounter.time
			lean=smoothstep(.14,.34,chop)*(1.-smoothstep(.41,.72,chop))
			look=run.pulse_dir
		elif run.untimed and run.encounter.cycle=="hit":
			phase="pulse"
			var beat:float=run.encounter.time/run.encounter.SPAN.hit
			lean=smoothstep(.03,.35,beat)*(1.-smoothstep(.45,.97,beat))
			look=run.pulse_dir
		elif run.flare>0 and not run.untimed:
			phase="pulse"
			var t: float = 1.-run.flare/run.FLASH
			lean=smoothstep(0.,.25,t)*(1.-smoothstep(.36,1.,t))
			look=run.pulse_dir
		elif run.echo>0:
			phase="call"
			lean=sin(PI*run.echo/run.FADE)
	opening.prepare(self)
	if opening.scene!="" and (phase!="walk" or opening.scene in opening.gear.SPAN):
		look=-1 if opening.scene=="mobile" else 1
		phase="idle"
		if opening.scene in opening.gear.SPAN:
			var t:float=opening.seconds
			lean=.54*smoothstep(.04,.41,t)*(1.-smoothstep(.43,.78,t))
		if opening.scene=="well": lean=.29*opening.bend()
	keeper.perform(phase,stride,look,lean,m.s.lit(),actor._rain,m.phase)
	if m.vertical_kind!="" or m.landing_impact>0.: _vertical.align(self,m)
	opening.pose(self,m)
	_works.hold(m)
	actor.illuminate(keeper)
	_ground(actor,keeper,_shadow,_contacts,point(feet.x,feet.y,z),scale_factor,depth)
	var wet: bool = actor._mirror and not chamber
	if wet or _reflected: queue_redraw()
	_reflected = wet
	_wetness = actor._film
	_foot = feet
	_splash = actor._splash
	_cast = float(m.facing)

func _draw() -> void:
	if not _reflected: return
	if _splash>0:
		var t := 1.0-_splash/0.145
		for j in 12:
			var p := _foot+Vector2(_cast*(11-14*t)+(j-6)*3.6*t,-4*t*(1.0-t)*(3+j%6))
			draw_line(p,p+Vector2(0.22,-1.1),Color("adcede",0.72*_wetness*(1.0-t)),0.72,true)

func _beam(x: float,y: float,z: float,w: float,h: float,d: float,color: Color,angle := 0.0) -> void:
	var basis := Basis(Vector3.BACK,angle).scaled_local(Vector3(w,h,d)*UNIT)
	_parts.append(Transform3D(basis,point(x,y,z)))
	_colors.append(color)

const Frame = preload("res://world/architecture.gd")
var _architecture := ""

func _construct(stairs: Vector2) -> void:
	for wall in _walls: wall.queue_free()
	_walls.clear()
	_parts.clear()
	_colors.clear()
	if _apartment==2:
		_structure.multimesh = null
		return
	var left := stairs.x-13
	var right := stairs.y+23
	if not _apartment:
		# 顶层原画残留的旧扶手。两块不同高度的灰泥绕开窗框和行李。
		_panel(Rect2(987,243,94,72),Rect2(939,124,70,106),Color("eff0f0"))
		_panel(Rect2(1081,279,38,36),Rect2(939,177,54,53),Color("e4e6e5"))
	for level in 4:
		var y := 765.0-level*HEIGHT
		# 梯井留出贯通的净空，前通道的两端与梯口有实际的进深。
		_floor(218,left,y)
		_floor(right,1312,y)
		_trim(left,y,right-left,9,Color("0b0e11"))
		_trim(left,y,right-left,1,Color("393b3c"))
		if level==0: _floor(left,right,y)
		if level<3: _flight(stairs,y)
		if _apartment: Frame.storey(self,_architecture,y,level)
	# 商店钢框和门槛。外出时每种门自带框体，避免横梁截断玻璃门冠饰。
	if not _apartment:
		for x in [275,334]:
			_beam(x,556,-5,3,114,8,Color("171d20"))
			_beam(x+1,556,-1,1,111,1,Color("42494b"))
		_beam(304,499,-5,62,3,8,Color("14181a"))
		_beam(304,615,-9,62,3,16,Color("48494a"))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	var box := BoxMesh.new()
	box.material = material
	box.size = Vector3.ONE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = box
	batch.instance_count = _parts.size()
	for i in _parts.size():
		batch.set_instance_transform(i,_parts[i])
		batch.set_instance_color(i,_colors[i])
	_structure.multimesh = batch
	_parts.clear()
	_colors.clear()

func _floor(left: float,right: float,y: float) -> void:
	var middle := (left+right)*0.5
	_beam(middle,y+4,-17,right-left,8,31,Color("0e1114"))
	_beam(middle,y+0.8,-1,right-left,1.6,2,Color("343638"))
	_beam(middle,y+7,-2,right-left,2,3,Color("070a0e"))

# 以背墙深度反投影墙面和收边，正对镜头时与原画相接。
func _panel(rect: Rect2,source: Rect2,tint: Color) -> void:
	var panel := Sprite3D.new()
	panel.texture = WALL
	panel.region_enabled = true
	panel.region_rect = source
	panel.modulate = tint
	if _architecture=="ferry" and rect.size.x>150:
		panel.texture=preload("res://art/below_deck.png")
		source=Rect2(595,260,334,244)
		panel.region_rect=source
		panel.modulate=Color("9babae")
	var k := 1.0-BACK/FOCAL
	var at := MID+(rect.get_center()-MID)*k
	panel.pixel_size = UNIT
	panel.scale = Vector3(k*rect.size.x/source.size.x,k*rect.size.y/source.size.y,1)
	panel.position = point(at.x,at.y,BACK)
	view.add_child(panel)
	_walls.append(panel)

func _trim(x: float,y: float,w: float,h: float,color: Color) -> void:
	var z := BACK+8
	var k := 1.0-z/FOCAL
	var at := MID+(Vector2(x+w/2,y+h/2)-MID)*k
	_beam(at.x,at.y,z,w*k,h*k,3,color)

func _flight(stairs: Vector2,y: float) -> void:
	var run := stairs.y-stairs.x
	var start := y-HEIGHT
	var pitch := -atan2(HEIGHT,run)
	var length := Vector2(run,HEIGHT).length()
	var center := stairs.x+run*0.5
	var left := stairs.x-13
	var right := stairs.y+28
	var plaster := Rect2(939,20,62,212) if y==615 else Rect2(910,251,80,213)
	_panel(Rect2(left,start,right-left,HEIGHT),plaster,Color("8396ac") if _apartment else Color("b3b5b6"))
	for x in [left,right-5]:
		_trim(x,start,5,HEIGHT,Color("161c20"))
		_trim(x+4,start,1,HEIGHT,Color("303637"))
		for offset in [12,121]:
			_trim(x-1,start+offset,8,3,Color("0f1213"))
	var steel := Frame.metal(_architecture)
	var edge := Frame.trim(_architecture)
	_beam(center,start+HEIGHT*0.5+9,REAR, length,11,54,steel,pitch)
	_beam(center,start+HEIGHT*0.5+6,REAR+28,length,3,3,Color("282c30"),pitch)
	for i in TREADS:
		var t := (i+0.5)/TREADS
		var x := stairs.x+run*t
		var h := start+HEIGHT*t
		_beam(x,h+3,REAR,run/TREADS+1,6,56,Color("171b1e"))
		_beam(x,h+0.7,REAR,run/TREADS+2,1.4,58,edge)
	# 进出平台与楼梯共面，扶手立柱在演员前方。
	for side in [0,1]:
		_beam(stairs[side],start+HEIGHT*side+4,-61,26,8,120,steel)
	var divisions := Frame.sections(_architecture)
	for i in divisions+1:
		var t := float(i)/divisions
		var x := stairs.x+t*run
		var h := start+t*HEIGHT
		_beam(x,h-20,REAR+31,2.0 if i%4 else 3.6,46,3,steel)
		_beam(x+1,h-20,REAR+33,0.9,45,1,edge.darkened(.24))
		if _architecture=="club":
			_beam(x,h-22,REAR+31,4,15,5,steel)
			_beam(x,h-22,REAR+34,5.5,3,1,edge)
	if _architecture in ["factory","ferry","fringe","depot","scrapyard","subway"]:
		_beam(center,start+HEIGHT*.5-22,REAR+30,length,2.1,3,steel,pitch)
		_beam(center,start+HEIGHT*.5-23,REAR+32,length,1,1,edge.darkened(.32),pitch)
	elif _architecture=="office":
		for offset in [11,16,36]:
			_beam(center,start+HEIGHT*.5-offset,REAR+30,length,1.5,2,edge.darkened(.2),pitch)
	_beam(center,start+HEIGHT*0.5-43,REAR+31,length+5,4,5,steel,pitch)
	_beam(center,start+HEIGHT*0.5-45,REAR+31,length+5,1,6,edge,pitch)
