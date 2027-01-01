extends "res://tests/visitor_stage.gd"
## 检查最终视锥中的鞋底。平面原画按地面像素，立体楼板按有厚度的承重面。
const MOVE=preload("res://world/locomotion.gd")
const FEET=["Boot-1","Boot1"]
var footprints:={}
var peak:={}
var sample_count:=0

func _picture(id:String)->void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_environment("FOG_TRAIL_SHOTS")
	if path=="": path=OS.get_environment("APPDATA")
	check(root.get_texture().get_image().save_png(path.path_join(id+".png"))==OK,id)

func _sole(joint:Node3D)->PackedVector3Array:
	if footprints.has(joint): return footprints[joint]
	var points:=PackedVector3Array()
	for part:MeshInstance3D in joint.find_children("*","MeshInstance3D",true,false):
		var relative:=joint.global_transform.affine_inverse()*part.global_transform
		for surface in part.mesh.get_surface_count():
			var vertices:PackedVector3Array=part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for p in relative*vertices:
				if p.y<=-10.: points.append(p)
	check(not points.is_empty(),"找到靴底网格")
	footprints[joint]=points
	return points

func _sample(actor,body,ground,label:String)->void:
	var b=m.building
	var flat:bool=not m.house.visible or m.lens.in_room
	var feet:Vector2=actor.position
	var at:Vector3=body.global_position
	var target:Vector3=b.point(feet.x,feet.y,0.)
	if not flat: target=Vector3(at.x,target.y,at.z)
	var support:Vector2=m.stage.to_local(b.screen_point(target))
	var depth:float=-at.z/b.UNIT
	var bottom:=INF
	var reach_y:=-INF
	var touch:=0.
	for tag in FEET:
		var shoe:Node3D=body.joints[tag]
		for p in shoe.global_transform*_sole(shoe):
			bottom=minf(bottom,(p.y-target.y)/b.UNIT)
			reach_y=maxf(reach_y,m.stage.to_local(b.screen_point(p)).y)
	for pad in ground.soles: touch=maxf(pad.z,touch)
	var projected:float=support.y-reach_y
	var plane:float=absf((m.stage.to_local(b.screen_point(at))-support).y)
	var stats:Dictionary=peak.get(label,{"count":0,"root":0.,"gap":0.,"sink":0.,"depth":0.,"boot":0.,"touch":1.})
	stats.count+=1
	stats.root=maxf(stats.root,plane)
	stats.gap=maxf(stats.gap,projected)
	stats.sink=maxf(stats.sink,-projected)
	if not flat:
		stats.boot=maxf(stats.boot,absf(bottom))
		stats.depth=maxf(stats.depth,depth)
	stats.touch=minf(stats.touch,touch)
	peak[label]=stats
	sample_count+=1

func _station(label:String)->void:
	var b=m.building
	_sample(m.player,b.keeper,b._projected,label)
	for row in b._actors:
		if row.model and row.model.visible:
			_sample(row.actor,row.model,row.ground,label+" "+row.actor._guest_id)

func _night()->void:
	m.queue_free()
	await process_frame
	footprints.clear()
	s=Session.new()
	s.new_game(31)
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=8
	s.level=1
	s.feet=Vector2(305,615)
	m=Map.new()
	root.add_child(m)
	m.setup(s)
	m.markers=false
	m.refresh(true)
	check(s.enter("trail")=="","亲自出门")
	s.harbor.trail.arrive("shop")
	s.level=1
	s.feet=Vector2(769,615)
	s.harbor.TrailRun._land(s)
	m.refresh(true)
	_step(52)
	check(m.street.visible and m.building._residents[0].visible,"街坊在门外")
	_station("street")
	await _picture("street")
	for frame in 96:
		m.navigate(1./60.,1 if frame<44 else -1,false,MOVE.RUN)
		m.update_view(1./60.,true)
		if frame%3==0: _station("run")
		if frame in [7,22,43,53,71]: await _picture("run-%02d"%frame)
	for frame in 32:
		m.navigate(1./60.,0,false)
		m.update_view(1./60.,true)
		_station("brake")
	await _picture("stop")

func _run()->void:
	if not InputMap.has_action("harbor_left"): InputMap.add_action("harbor_left")
	m=Map.new()
	s.start(2)
	s.level=1
	s.feet=Vector2(524,615)
	m.follow=false
	root.add_child(m)
	m.setup(s)
	m.markers=false
	m.at_desk=false
	s.trade.open(s.day)
	m.refresh(false)
	for i in 84:
		m.update_view(1./60.,true)
		if i%4==3: _station("shop")
		if i in [35,79]: await _picture("visitor-%02d"%i)
	s.trade.queue.clear()
	s.day.shop="closed"
	_home(712,3)
	_station("room")
	await _picture("room")
	_home(372,1)
	for i in 92:
		m.navigate(1./60.,1,false,MOVE.WALK)
		m.update_view(1./60.,true)
		_station("walk")
		if i in [18,39,60]: await _picture("walk-%02d"%i)
	_home(1089,1)
	m.player.planted.connect(_stair_sound)
	for side in [1,-1]:
		m.stairs(side)
		for frame in 204:
			m.navigate(1./60.,0,false)
			m.update_view(1./60.,true)
			if frame in [12,32,56]: await _picture(("up-" if side==1 else "down-")+str(frame))
			if not m.stair: break
		check(not m.stair and m.stair_depth==0.,"出梯井后恢复平台")
		_station("landing")
		await _picture("landing-"+str(s.level))
	check(stair_steps==26,"上行下行共二十六个踏点")
	m.player.planted.disconnect(_stair_sound)
	for loc in [["depot",714,3],["club",522,3],["subway",665,0],["ferry",564,3]]:
		_location(loc[0],loc[1],loc[2])
		_station(loc[0])
		await _picture(loc[0])
	await _night()
	for label in peak:
		var result:Dictionary=peak[label]
		print("floor ",label," ",result)
		check(result.root<.13,label+" 脚点与地面同高")
		check(result.depth<=32.5,label+" 站在实际楼板范围内")
		check(result.gap<2.6 and result.sink<3.6,label+" 鞋底随步态接触画面")
		check(result.boot<.35,label+" 楼面上至少一只脚承重")
		check(result.touch>.72,label+" 脚下有接触影")
	check(sample_count>220,"停步、走跑转身、街坊与上下层")
	m.queue_free()
	await process_frame
	print("Ground contact ",sample_count," poses ",passed+failed," checks, ",failed," failed")
	quit(int(failed>0))
