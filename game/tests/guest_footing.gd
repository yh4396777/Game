extends SceneTree
## 横版顾客的脚下距离以场景像素计。读真实靴底，不用 IK 目标点代替网格。
const Rig=preload("res://world/keeper_3d.gd")
const Actor=preload("res://world/actor.gd")
const BOOTS:=["Boot-1","Boot1"]
const TOUCH:=.025
var soles:Array[PackedVector3Array]=[]
var rig:Rig
var actor:Actor
var checks:=0
var failed:=0
var contacts:=0

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		if failed<24: push_error(label)

func _sole(joint:Node3D) -> PackedVector3Array:
	var points:=PackedVector3Array()
	for part:MeshInstance3D in joint.find_children("*","MeshInstance3D",true,false):
		var relative:=joint.global_transform.affine_inverse()*part.global_transform
		for surface in part.mesh.get_surface_count():
			var vertices:PackedVector3Array=part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for p in relative*vertices:
				if p.y<=-10.: points.append(p)
	return points

func _land() -> void:
	contacts+=1

func _walk(height:float,speed:float,direction:int,rate:int,turn:bool,passing:bool) -> void:
	var label:="%s %d Hz %d %.0f"%[rig.guest_name,rate,direction,speed]
	rig.initialized=false
	rig.previous_time=-1.
	actor.setup("patrol" if rig.role=="patrol" else "customer")
	actor.position=Vector2.ZERO
	var previous:Array[PackedVector3Array]=[PackedVector3Array(),PackedVector3Array()]
	var anchors:=[{},{}]
	var length:=ceili(3.*actor.cycle_px*rate/speed)
	var air:=0.
	var buried:=0.
	var shift:=0.
	var pause:=0.
	var lifted:=Vector2.ZERO
	var planted:=0
	var active:=true
	var time:=0.
	var dt:=1./rate
	contacts=0
	for n in range(-rate/2,length+rate/2):
		var walking:=n>=0 and n<length
		var face:=-direction if turn and n<0 else direction
		var step:=direction*speed*dt if walking else 0.
		actor.position.x+=step
		actor.pose(face,walking)
		if walking and rig.role!="patrol": actor.travel("walk",absf(step))
		var size:=height
		if passing: size*=1.-.07*(1.-smoothstep(18.,72.,absf(actor.position.x-120.*direction)))
		rig.position.x=actor.position.x
		rig.scale=Vector3.ONE*size/1.7
		rig.set_stride(actor.cycle_px,size)
		time+=dt
		rig.perform(actor._phase,actor.stride,face,0.,false,false,time)
		active=active and rig.steps.walk.active==walking
		var low:=INF
		var shared:=false
		for side in 2:
			var boot:Node3D=rig.joints[BOOTS[side]]
			var points:PackedVector3Array=boot.global_transform*soles[side]
			var touch:Dictionary={}
			var bottom:=INF
			for k in points.size():
				var p:=points[k]
				bottom=minf(bottom,p.y)
				if absf(p.y)>TOUCH: continue
				# 只比较落地期间的同一个点。滚到靴尖后另记支点。
				touch[k]=anchors[side].get(k,p.x)
				if not anchors[side].has(k): continue
				shared=true
				if walking:
					shift=maxf(shift,absf(p.x-touch[k]))
				else:
					pause=maxf(pause,absf(p.x-previous[side][k].x))
			low=minf(low,bottom)
			if walking: lifted[side]=maxf(lifted[side],bottom)
			previous[side]=points
			anchors[side]=touch
		air=maxf(air,low)
		buried=maxf(buried,-low)
		if walking and shared: planted+=1
	print(label," lift=",lifted," air=",air," below=",buried," drift=",shift," stop=",pause)
	check(active and planted>=length*.82,label+" 平地全程有承重脚")
	check(lifted.x>3. and lifted.y>3.,label+" 两只脚交替迈开")
	check(air<.01 and buried<.01,label+" 鞋底贴地")
	check(shift<(.7 if passing else .095),label+" 连续接地时无横滑")
	check(pause<.21,label+" 驻足承重脚稳定")
	check(contacts==6,label+" 三轮六次落脚")
	check(actor._phase=="idle" and rig.last_phase=="idle" and rig.steps.pivot<0,label+" 站稳后卸下支点")
	if rig.role=="tao":
		check(rig.joints.Hand1.has_node("Basket"),label+" 手里的篮子还在")

func _guard() -> void:
	# 同一条路上巡逻、闻铃折返、原地警戒都可能打断任一拍。
	const DT:=1./60.
	const SPEED:=154.
	var t:=0.
	var worst:=0.
	var lowest:=INF
	rig.scale=Vector3.ONE*95.79/1.7
	rig.set_stride(Actor.CYCLE_PX,95.79)
	for beat in 16:
		for turn in [false,true]:
			rig.initialized=false
			actor.setup("patrol")
			actor.position=Vector2.ZERO
			actor.pose(1,false)
			actor._phase="walk"
			actor.stride=fposmod(beat/16.-6.*DT*SPEED/actor.cycle_px,1.)
			for n in range(-6,24):
				var walking:bool=n<0 or turn
				var face:=-1 if turn and n>=0 else 1
				if walking: actor.position.x+=face*DT*SPEED
				actor.pose(face,walking)
				if not walking: actor.travel("reach",0.)
				rig.position.x=actor.position.x
				t+=DT
				rig.perform(actor._phase,actor.stride,face,0. if walking else .67,false,false,t)
				if n<0: continue
				var low:=INF
				for side in 2:
					var boot:Node3D=rig.joints[BOOTS[side]]
					for p in boot.global_transform*soles[side]: low=minf(low,p.y)
				worst=maxf(worst,absf(low))
				lowest=minf(lowest,rig.hips.position.y)
			check(rig.last_phase==("walk" if turn else "reach"),"巡逻时第 %d 拍换向或警戒"%beat)
	check(worst<.01 and lowest>180.,"掉头与警戒都要留一只脚接地，不能突然跪倒")
	print("巡逻急停与折返 | 受力靴底偏差 ",worst," | 最低髋位 ",lowest)

func _picture(id:String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_environment("FOG_TRAIL_SHOTS")
	if path=="": path=OS.get_environment("APPDATA")
	check(root.get_texture().get_image().save_png(path.path_join(id+".png"))==OK,id)

func _visit() -> void:
	if not InputMap.has_action("harbor_left"): InputMap.add_action("harbor_left")
	var map=load("res://world/map.gd").new()
	var s=load("res://core/session.gd").new()
	s.start(2)
	s.level=1
	s.feet=Vector2(524,615)
	map.follow=false
	root.add_child(map)
	map.setup(s)
	map.at_desk=false
	s.trade.open(s.day)
	map.refresh(false)
	for frame in 80:
		map.update_view(1./60.,true)
		if frame in [3,11,19,27,35,43,51,55,63,79]: await _picture("entry-%02d"%frame)
	var row:Dictionary=map.building._actors[0]
	check(map.guest.position==map.guest.DESK and row.model.last_phase=="idle","客人实际走到柜台")
	s.trade.start_service()
	var water:Dictionary=s.inv.owned().filter(func(item):return item.kind=="water")[0]
	check(s.trade.sell(s.day,s.inv,water.id)=="","当面交易")
	for frame in 43:
		map.update_view(1./60.,true)
		if frame in [0,3,6,9,12,15,18,23,27,34,42]: await _picture("leave-%02d"%frame)
	check(row.model.direction==-1 and row.model.steps.walk.active,"提篮转身离开")
	map.queue_free()
	await process_frame

func _counter() -> void:
	if not InputMap.has_action("harbor_left"): InputMap.add_action("harbor_left")
	var map=load("res://world/map.gd").new()
	var s=load("res://core/session.gd").new()
	s.start(2)
	s.level=1
	s.feet=Vector2(524,615)
	map.follow=true
	root.add_child(map)
	map.setup(s)
	map.at_desk=false
	s.trade.open(s.day)
	map.refresh(false)
	var c=map.closeup
	soles.clear()
	for scene in ["in","out"]:
		var old:=[{},{}]
		var jump:=0.
		var slip:=0.
		var air:=0.
		var visible:=0
		var active:=true
		for frame in (80 if scene=="in" else 45):
			map.update_view(1./60.,true)
			if not c.visible or not c.visitor or not c.visitor.visible: continue
			var visitor:Rig=c.visitor
			active=active and visitor.steps.walk.active==(visitor.last_phase=="walk")
			if soles.is_empty():
				for tag in BOOTS: soles.append(_sole(visitor.joints[tag]))
			visible+=1
			var origin:=visitor.position
			var low:=INF
			for side in 2:
				var fresh:={}
				var boot:Node3D=visitor.joints[BOOTS[side]]
				var points:PackedVector3Array=boot.global_transform*soles[side]
				for k in points.size():
					var point:=points[k]
					var y:float=(point.y-origin.y)/c._unit(-origin.z)
					low=minf(low,y)
					if absf(y)>TOUCH: continue
					var x:float=point.x/c._unit(-point.z)
					var start:Vector2=old[side].get(k,Vector2(x,x))
					jump=maxf(jump,absf(start.y-x))
					slip=maxf(slip,absf(start.x-x))
					fresh[k]=Vector2(start.x,x)
				old[side]=fresh
			air=maxf(air,absf(low))
			if frame in [0,6,12,18,24,34,44,56,79]: await _picture("counter-%s-%02d"%[scene,frame])
		print("柜台近景 ",scene," jump=",jump," drift=",slip," air=",air)
		check(active and visible>=44 and air<.01 and jump<.27 and slip<2.,"柜台斜走与落脚 "+scene)
		if scene=="in":
			check(c.visible and c.guest_x==613. and c.visitor.last_phase=="idle","到柜停稳")
			s.trade.start_service()
			var water:Dictionary=s.inv.owned().filter(func(item):return item.kind=="water")[0]
			check(s.trade.sell(s.day,s.inv,water.id)=="","近景当面交易")
		else:
			check(c.visible and c.guest_x<613. and c.visitor.direction==-1 and c.visitor.steps.walk.active,"近景转身离开")
	map.queue_free()
	await process_frame

func _run() -> void:
	rig=Rig.new()
	root.add_child(rig)
	actor=Actor.new()
	root.add_child(actor)
	actor.planted.connect(_land)
	for config in [["buyer","family",97.,128.],["vendor","liang",103.,144.],["tao","tao",103.,156.],["patrol","patrol1",103.,66.],["patrol","patrol2",95.79,154.]]:
		rig.as_guest(config[0],config[1],config[1])
		soles.clear()
		for tag in BOOTS: soles.append(_sole(rig.joints[tag]))
		check(not soles[0].is_empty() and not soles[1].is_empty(),"两只鞋有鞋底 "+config[1])
		for direction in [-1,1]:
			_walk(config[2],config[3],direction,60,direction<0,false)
		if rig.role=="patrol":
			_walk(config[2],config[3],1,120,true,false)
			_walk(config[2],config[3],-1,30,false,true)
	_guard()
	rig.free()
	actor.free()
	await _visit()
	await _counter()
	print("街坊步态 ",checks," checks, ",failed," failed")
	quit(1 if failed else 0)
