extends "res://tests/return_load.gd"
## 关掉交互标记后，只看外捆、手指和原先的井口。-- --shots 记录游戏视口。
var rig
var loadout

func _street(id:String,x:int,face:int) -> void:
	place(id,x,Sections.base(id))
	for guard in g.s.run.patrols: guard.gone=true
	if g.notice.visible and g.notice.text==g.s.flow.INTRO_LINE: g.notice.hide()
	g.world.markers=false
	g.world.show_keys=false
	g.world.facing=face
	settle(34)

func _feet() -> Array:
	var result:=[]
	for boot in ["Boot1","Boot-1"]:
		result.append(rig.root.to_local(rig.joints[boot].to_global(rig.steps.SOLE)))
	return result

func _on_back(uid:String) -> bool:
	return (loadout.uid==uid and loadout.kind==g.s.inv.items[uid].kind and loadout.cargo
		and loadout.cargo.mesh and loadout.cargo.visible and loadout.cargo.get_parent()==rig.rucksack
		and loadout.cargo.material_override==rig.surface)

func inventory() -> void:
	start(8)
	var s=g.s
	_street("laundry",905,-1)
	var plank:=add_part("plank")
	settle(2)
	check(loadout.uid=="" and Load.blocked_drain(s)=="","短木板不会误绑")
	s.inv.remove(plank)
	for kind in Load.BULKY:
		var uid:=add_part(kind)
		var original:Dictionary=s.inv.items[uid].duplicate(true)
		settle(25)
		check(_on_back(uid) and not loadout.bracing,"只挂外捆 "+kind)
		if not _on_back(uid): continue
		var mesh:ArrayMesh=loadout.cargo.mesh
		var data:=mesh.surface_get_arrays(0)
		var size:Vector3=mesh.get_aabb().size
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var sound:=true
		for p in vertices:
			if not p.is_finite(): sound=false
		print(kind," ",vertices.size()," vertices, ",data[Mesh.ARRAY_INDEX].size()/3," triangles, span ",size)
		check(sound and size.x>24 and size.y>70 and size.z>18,"立体轮廓 "+kind)
		check(_clearance(),"正面净空 "+kind)
		await shot("carry-"+kind)
		g.world.facing=1
		settle(24)
		check(_clearance(),"反面净空 "+kind)
		await shot("reverse-"+kind)
		check(s.inv.items[uid]==original and _on_back(uid),"转向时保留原件 "+kind)
		for face in [-1,1]:
			rig.initialized=false
			rig.perform("idle",0,face,0.,false,false,rig.previous_time+.02)
			rig.transit="pipe"
			for step in 40:
				rig.perform("up",step/40.,face,0.,false,false,rig.previous_time+.016)
				check(_clearance(),"攀管 "+kind+" 朝 "+str(face)+" 拍 "+str(step))
			rig.transit=""
			rig.initialized=false
		g.world.facing=-1
		s.inv.remove(uid)
		settle(2)
		check(not loadout.cargo.visible and not loadout.bracing and loadout.uid=="","卸货消失 "+kind)
	var first:=add_part("wood")
	var second:=add_part("wood")
	var third:=add_part("metal")
	settle(8)
	check(_on_back(first),"两件同类先拦原来的")
	key(KEY_E)
	settle(8)
	check(loadout.bracing,"井口受阻")
	s.inv.remove(first)
	settle(2)
	check(_on_back(second) and not loadout.bracing,"换同类原件后不延续受阻")
	s.inv.remove(second)
	settle(2)
	check(_on_back(third) and "金属板" in Load.blocked_drain(s),"改拦金属板")

func block() -> void:
	start(8)
	var s=g.s
	var uid:=add_part("wood")
	for id in Access.DOORS:
		var route:Dictionary=Access.DOORS[id]
		for index in 2:
			var seg:String=id if index==0 else route.to
			g._apply_access({"quiet_motion":index==1,"ink":index==1,"large":index==1})
			_street(seg,route.drain[index],index*2-1)
			var at:Vector2=s.feet
			var boots:=_feet()
			var hip:float=rig.hips.position.y
			var before:Dictionary=s.inv.items[uid].duplicate(true)
			check(_on_back(uid) and not loadout.bracing and g.world.nearby()=="bypass_drain","走到井口仍可转身 "+seg)
			key(KEY_E)
			settle(17)
			check(loadout.bracing and loadout.grip>.95 and rig.hips.position.y<hip-11.,"屈膝搭肩带 "+seg)
			check(s.feet==at and s.inv.items[uid]==before and not g.world.gate_work and not g.panel.visible,"没有移位或出包 "+seg)
			var soles:=_feet()
			var drift:=maxf(boots[0].distance_to(soles[0]),boots[1].distance_to(soles[1]))
			var side:int=loadout.side
			var handoff:=INF
			if side!=0:
				var palm:Node3D=rig.joints["Hand"+str(side)]
				var center:=palm.to_global(palm.position.normalized()*17.)
				handoff=rig.spine.to_local(center).distance_to(Vector3(-44,84,29*side))
			print(seg," phase ",rig.last_phase," hip ",hip-rig.hips.position.y," boot ",drift," grip ",loadout.grip," hand ",handoff)
			check(drift<3. and handoff<12.,"脚底留在地面，掌心夹住背带 "+seg)
			if id=="laundry": await shot("blocked-"+seg)
			key(KEY_E)
			settle(5)
			check(loadout.grip>.94,"再按不会重新抬手 "+seg)
			if id=="laundry": await shot("pull-"+seg)
			settle(40)
			check(not loadout.bracing and loadout.grip==0. and s.feet==at,"松手后仍在井口 "+seg)
			key(KEY_E)
			settle(8)
			g.step(.03,1)
			check(not loadout.bracing and _on_back(uid),"主动走开归还关节 "+seg)
	start(9)
	add_part("wood")
	_street("laundry",905,1)
	key(KEY_E)
	settle(12)
	check("井盖" in g.notice.text and not loadout.bracing,"先挡潮水，背包没碰到井盖")

func _clearance() -> bool:
	# 在角色横版机位检查眼线前是否出现货物。转身时留在脑后的点不算遮眼。
	var pose:Transform3D=rig.global_transform.affine_inverse()*loadout.cargo.global_transform
	var eyes:Vector3=rig.to_local(rig.head.to_global(Vector3(-26,35,0)))/rig.UNIT
	var vertices:PackedVector3Array=loadout.cargo.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in vertices:
		var p:Vector3=(pose*vertex)/rig.UNIT
		if p.y<0. or p.y>540.: return false
		if p.z>eyes.z and absf(p.x-eyes.x)<25. and absf(p.y-eyes.y)<15.:
			print("eyes ",eyes," p ",p," local ",vertex)
			return false
	return true

func _cross_and_put_back() -> void:
	start(8)
	var s=g.s
	var row:Dictionary=s.harbor.trail.SEGMENTS.forge
	g._apply_access({"quiet_motion":false,"show_keys":false})
	_street("forge",row.box,-1)
	var item:Dictionary=s.inv.items[s.inv.list_at(row.bin)[0].id]
	var before:=item.duplicate(true)
	key(KEY_E)
	check(on_item(row.bin),"在冷炉前拆板")
	if not on_item(row.bin): return
	use_key(true)
	settle(90)
	use_key(false)
	settle(30)
	check(_on_back(item.id) and item.home==row.bin,"原件离开机架才绑好")
	await shot("forge-take")
	# 先走到看得见井口的位置，再直接点画面上的井口，停稳后让背包受力。
	for i in 26: g.step(1./60.,-1)
	settle(12)
	var hatch:Vector2=g.world.stage.to_global(g.world._objects.bypass_drain.get_center())
	click(hatch)
	check(g.world.goal=="bypass_drain","点击地沟，老雷走到井前")
	for n in 300:
		if g.world.goal=="": break
		g.step(1./60.)
	settle(17)
	check(s.harbor.trail.at=="forge" and _on_back(item.id) and loadout.bracing and loadout.grip>.95,"最后一步先停稳，仍然提带")
	check(_clearance(),"受阻不冲过眼线和上层")
	await shot("forge-refused")
	var resumed:=Session.new()
	var restored:bool=resumed.restore(JSON.parse_string(JSON.stringify(s.dump())))
	check(restored,"带原件在井口存读 "+resumed.restore_issue)
	if restored:
		loadout.observe(rig,resumed)
		check(not loadout.bracing and _on_back(item.id) and resumed.inv.items[item.id]==item,"续玩还看得见同一件，但不重播受阻")
		loadout.observe(rig,s)
	var feet:Vector2=s.feet
	g._background(true)
	settle(8)
	g._background(false)
	check(g.paused and s.feet==feet and item.loc=="bag","失焦不搬货")
	key(KEY_ESCAPE)
	for n in 320:
		if s.feet.x>=row.box-4.: break
		g.step(1./60.,1)
	settle(24)
	check(g.world.nearby()==row.bin and not loadout.bracing,"走回同一台架，已松手")
	key(KEY_TAB)
	var pack=g.panel.pack
	check(pack!=null,"回到原处打开背包")
	if not pack: return
	choose(pack,item.id)
	key(KEY_MENU)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	settle(2)
	check(_on_back(item.id) and item.loc=="bag","取消仍保留原物")
	key(KEY_TAB)
	pack=g.panel.pack
	if not pack:
		check(false,"取消后还能打开")
		return
	choose(pack,item.id)
	key(KEY_E)
	key(KEY_ESCAPE)
	settle(27)
	check(item==before and not loadout.cargo.visible and s.inv.field.loose.get(row.bin)==item.id,"放回原格，卸下同一块板")
	await shot("forge-aside")
	approach("bypass_drain")
	settle(12)
	check(s.harbor.trail.at=="turntable" and item==before and loadout.uid=="","再走同一个井口，通过且不复制")
	await shot("forge-passed")

func _occupied_hands() -> void:
	start(8)
	var s=g.s
	var wood:=add_part("wood")
	var lamp:=add_part("flashlight")
	s.inv.hold(lamp)
	_street("laundry",905,1)
	key(KEY_L)
	key(KEY_E)
	settle(17)
	check(rig.emitter().visible and loadout.side==1 and _on_back(wood),"左手照明，右手收带")
	await shot("held-lamp")
	settle(44)
	var weapon:=add_part("fire_axe")
	check(s.inv.equip(weapon)=="","斧头装在义臂")
	key(KEY_E)
	settle(17)
	check(loadout.bracing and loadout.side==0 and rig.emitter().visible and rig.parcel.visible,"两手占用，只屈膝和提肩")
	await shot("occupied")
	rig.transit="pipe"
	for i in 30:
		rig.perform("up",i/30.,1,0.,false,false,rig.previous_time+.016)
		check(_clearance(),"贴墙攀管留出眼线 "+str(i))
	check(not loadout.bracing and not rig.parcel.visible and not rig.emitter().visible,"攀管时让出手")
	rig.transit=""
	s.finish(false)
	g._sync(true)
	settle(4)
	check(not s.away() and loadout.uid=="" and not loadout.cargo.visible,"退出夜探立即卸下")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	rig=g.world.building.keeper
	loadout=rig.field_load
	await inventory()
	await block()
	await _cross_and_put_back()
	await _occupied_hands()
	g.queue_free()
	await create_timer(.2).timeout
	print("Field load ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<670))
