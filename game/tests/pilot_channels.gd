extends SceneTree
## 不依赖商店、存档或预先指定的运单。舵手只在回归里发真实键鼠输入。
## 应用层交接另由 pilot 验。-- --shots 将驾驶舱原生画面写到隔离的 APPDATA。
const Launch=preload("res://ui/pilot.gd")
const Run=preload("res://world/pilot_run.gd")

class Berth extends Control:
	signal command(id:String)
	var page:=""
	var card:Control
	var s=self
	var coast=self
	var inv=self
	var landing:=""
	var day:={"hour":9}
	var sound
	var quiet_motion:=false
	var cargo:=0
	var weather:="晴"
	var allowed:=true
	var hoists:=0
	var arrivals:=0
	var destination:="?"
	var refused:=0

	func launch_ready(_s)->bool: return allowed
	func weather_name()->String: return weather
	func list_at(room:String)->Array: return range(cargo) if room=="bag" else []
	func clear()->void:
		page=""
		if is_instance_valid(card): card.queue_free()
		card=null

	func receive(id:String)->void:
		if id=="back": clear()
		elif id=="pilot/hoist" and card.can_hand_off():
			hoists+=1
			card.transferred()
		elif id=="pilot/land" and card.can_land():
			arrivals+=1
			destination=card.destination()
		else:
			refused+=1

var panel:=Berth.new()
var boat:Launch
var fails:=0
var checks:=0
var shots:=false

func _initialize()->void:
	call_deferred("_test")

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		fails+=1
		printerr("FAIL ",why)

func _launch(origin:String,cargo:=0)->void:
	panel.clear()
	panel.landing=origin
	panel.page="pilot"
	panel.allowed=true
	panel.hoists=0
	panel.arrivals=0
	panel.refused=0
	panel.destination="?"
	panel.cargo=cargo
	panel.day.hour=19 if origin=="R" else 10
	panel.quiet_motion=origin=="L"
	panel.weather="雾" if origin=="T" else "晴"
	boat=Launch.new()
	boat.setup(panel)
	boat.set_process(false)

func frame(label:String)->void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if not shots: return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.save_png(OS.get_environment("APPDATA").path_join(label+".png"))==OK,"截图 "+label)

func key(k:int,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=down
	root.push_input(e,true)

func click(where:Vector2,down:bool,k:=MOUSE_BUTTON_LEFT)->void:
	var e:=InputEventMouseButton.new()
	e.position=where
	e.global_position=where
	e.button_index=k
	e.pressed=down
	root.push_input(e,true)

func pull(where:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=where
	e.global_position=where
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func pad(button:int,down:bool)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)

func stick(axis:int,value:float)->void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis
	e.axis_value=value
	root.push_input(e,true)

func _sail(target:String,mouse:bool,label:String)->bool:
	var sim:=boat.course
	var aim:=sim.lane(target)
	var throttle:=false
	var active:=0
	var rim:=Launch.WHEEL-Vector2(0,170)
	if mouse:
		click(Launch.KNOB,true)
		pull(Launch.KNOB-Vector2(0,Launch.AHEAD))
		click(boat.lever(),false)
		click(rim,true)
		check(boat._grab==Launch.Grip.HELM and boat._latched==1.,label+"红柄保留前进挡")
	var half:=false
	var near:=false
	for i in 1200:
		if sim.berthed or sim.bump>0.: break
		var left:=Run.BERTH-Run.BOW-sim.pos.y
		var turn:=atan2(aim-sim.pos.x,maxf(9.,Run.BERTH-sim.pos.y))-sim.yaw-sim.heel*.13
		if mouse:
			var hand:=rim+Vector2(131.*clampf(7.*turn,-1.,1.),0.)
			pull(hand)
			var gear:=roundi(boat._latched*Launch.DETENTS)
			var goal:=Launch.DETENTS if left>11. else 1
			if gear>goal:
				click(hand,true,MOUSE_BUTTON_WHEEL_DOWN)
				click(hand,false,MOUSE_BUTTON_WHEEL_DOWN)
		else:
			var want:=0 if absf(turn)<.024 else (KEY_D if turn>0. else KEY_A)
			if active!=want:
				if active: key(active,false)
				if want: key(want,true)
				active=want
			var drive:=left>10. or sim.speed<1.2
			if drive!=throttle:
				key(KEY_W,drive)
				throttle=drive
		boat.advance(.04)
		if label!="" and not half and sim.pos.y>33.:
			half=true
			await frame(label+"-1-mid")
		if label!="" and not near and left<13.:
			near=true
			await frame(label+"-2-approach")
	if active: key(active,false)
	if throttle: key(KEY_W,false)
	if mouse: click(rim,false)
	for i in 58: boat.advance(.04)
	if not sim.berthed:
		printerr("停船 ",label," 位置",sim.pos," 航向",sim.yaw," 碰撞",sim.impact," 速度",sim.speed)
	return sim.berthed

func _cross(origin:String,target:String,mouse:bool,index:int)->void:
	_launch(origin,0 if index%2==0 else 9)
	var label:=("home" if origin=="" else origin)+"-"+("home" if target=="" else target)
	var proof:=index<12 and (origin=="" or target=="")
	var sim:=boat.course
	var stable:=sim.ports.duplicate()
	check(boat.origin==origin and sim.ports.size()==3 and origin not in sim.ports and target in sim.ports,label+" 只见另外三岸")
	if proof and (origin=="" and target=="L" or origin!="" and target==""):
		await frame(label+"-0-depart")
	panel.command.emit("pilot/hoist")
	panel.command.emit("pilot/land")
	check(panel.refused==2 and not boat.handing_off,label+" 拒绝抢跳")
	var docked:bool=await _sail(target,mouse,label if proof else "")
	check(docked and boat.destination()==target and sim.ports==stable,label+" 全程三岸固定，凭舵位抵达")
	if not docked: return
	check(panel.hoists==0 and panel.arrivals==0 and boat._can_see,label+" 靠岸后必须亲手系缆")
	if proof: await frame(label+"-3-berth")
	var board:Vector2=Launch.BOARDS[target].get_center()
	var hover:=boat._shore(target,board.x,board.y)
	pull(hover)
	check(boat._gloss.line==Launch.TITLES[target],label+" 字牌局部译名")
	if proof and (target=="L" or target==""): await frame(label+"-3-sign")
	pull(hover+Vector2(0,70))
	check(not boat._gloss.visible,label+" 移开即收")
	if mouse:
		click(Launch.HAUL,true)
		pull(boat.cleat())
		click(Vector2(808,255),false)
		check(panel.hoists==0 and boat._grab==Launch.Grip.NONE,label+" 放空无效")
		click(Launch.HAUL,true)
		pull(boat.cleat())
		boat.suspend(true)
		click(boat.cleat(),false)
		boat.suspend(false)
		check(not boat.handing_off and panel.hoists==0,label+" 失焦松开")
		var post:=boat.cleat(-1 if index%4==0 else 1,index%3==0)
		click(Launch.HAUL,true)
		pull(post)
		if proof: await frame(label+"-4-drag")
		click(post,false)
	else:
		key(KEY_E,true)
		for i in 7: boat.advance(.04)
		key(KEY_E,false)
		for i in 8: boat.advance(.04)
		check(sim.line==0. and not boat.handing_off,label+" 过早松手不算")
		key(KEY_E,true)
		for i in 20: boat.advance(.04)
		key(KEY_E,false)
	check(boat.handing_off and panel.hoists==1 and panel.arrivals==0,label+" 只收一次绳")
	if not boat.handing_off: return
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	panel.command.emit("pilot/land")
	boat.suspend(true)
	for i in 44: boat.advance(.04)
	check(panel.arrivals==0 and panel.page=="pilot",label+" 冻结期间不登岸")
	boat.suspend(false)
	for i in 15: boat.advance(.04)
	if proof: await frame(label+"-5-rope")
	for i in 40: boat.advance(.04)
	panel.command.emit("pilot/land")
	check(panel.hoists==1 and panel.arrivals==1 and panel.destination==target and panel.refused==4,label+" land 只发一次")
	check(panel.landing==origin and not boat.can_land() and not boat.can_hand_off(),label+" 驾驶不改岸点")
	print(label," / ",("mouse" if mouse else "keys")," / ",panel.cargo,"件  ",snappedf(sim.time,.1)," s")

func _turn_and_abort()->void:
	_launch("T")
	var horizons:=boat.course.ports.duplicate()
	key(KEY_A,true)
	for i in 14: boat.advance(.04)
	key(KEY_A,false)
	check(boat.course.yaw<-.1 and boat.course.ports==horizons,"左转不换码头")
	await frame("left-window")
	key(KEY_D,true)
	for i in 47: boat.advance(.04)
	key(KEY_D,false)
	check(boat.course.yaw>.1 and boat.course.ports==horizons,"右转不换码头")
	await frame("right-window")
	click(Launch.WHEEL,true)
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	check(panel.card==boat and boat._grab==Launch.Grip.NONE,"第一次退出先松舵")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	check(panel.card==null and panel.landing=="T","第二次退出仍在外港")
	_launch("L")
	click(Vector2(770,470),true,MOUSE_BUTTON_RIGHT)
	check(panel.card==null and panel.landing=="L","右键仍在白塔礁")
	_launch("R")
	panel.allowed=false
	boat.advance(.04)
	check(panel.card==null and panel.landing=="R","无法继续时留在出发岸")
	_launch("R")
	stick(JOY_AXIS_LEFT_X,.04)
	stick(JOY_AXIS_LEFT_Y,-.03)
	boat.advance(.04)
	check(boat.course.pos==Vector2.ZERO,"摇杆死区")
	stick(JOY_AXIS_LEFT_X,-.78)
	stick(JOY_AXIS_LEFT_Y,-1.)
	for step in 24: boat.advance(.04)
	check(boat.course.yaw<-.06 and boat.course.speed>.5,"摇杆驾驶")
	stick(JOY_AXIS_LEFT_X,0.)
	stick(JOY_AXIS_LEFT_Y,0.)
	pad(JOY_BUTTON_X,true)
	for step in 22: boat.advance(.04)
	pad(JOY_BUTTON_X,false)
	check(is_zero_approx(boat.course.speed),"手柄停车")
	pad(JOY_BUTTON_B,true)
	check(panel.card==null and panel.landing=="R","手柄撤回")
	_launch("")
	check(await _sail("R",false,""),"进港后仍可倒车")
	if not boat.course.berthed: return
	pad(JOY_BUTTON_DPAD_DOWN,true)
	for step in 90: boat.advance(.04)
	pad(JOY_BUTTON_DPAD_DOWN,false)
	check(boat.course.berth==-1 and boat.course.pos.y<Run.BERTH-Run.BOW-7. and not boat._can_see,"未系绳可以倒车退出泊位")
	check(await _sail("R",true,""),"重新靠泊")
	if not boat.course.berthed: return
	pad(JOY_BUTTON_A,true)
	for step in 55: boat.advance(.04)
	pad(JOY_BUTTON_A,false)
	check(panel.arrivals==1 and panel.destination=="R","手柄收绳上岸")

func _maneuvers()->void:
	_launch("")
	key(KEY_W,true)
	for i in 420:
		boat.advance(.04)
		if boat.course.impact!=Run.Impact.NONE: break
	key(KEY_W,false)
	var sim:=boat.course
	check(not sim.berthed and sim.impact==Run.Impact.SPEED and sim.speed<0. and panel.hoists==0,"太快撞防舷，弹开不登岸")
	if sim.impact!=Run.Impact.SPEED: return
	await frame("speed-impact")
	key(KEY_S,true)
	for i in 93: boat.advance(.04)
	key(KEY_S,false)
	check(await _sail("R",false,""),"退开再靠")
	if not sim.berthed: return
	var previous:=Launch.KeyMap.dump()
	check(Launch.KeyMap.rebind(KEY_E,KEY_U)=="","改键")
	key(KEY_E,true)
	for i in 25: boat.advance(.04)
	key(KEY_E,false)
	check(not boat.handing_off,"改键后旧 E 不能系缆")
	key(KEY_U,true)
	for i in 25: boat.advance(.04)
	key(KEY_U,false)
	check(boat.handing_off and panel.hoists==1,"改键后 U 系缆")
	Launch.KeyMap.restore(previous)
	panel.allowed=false
	boat.advance(.06)
	check(panel.arrivals==0 and panel.card==null and panel.landing=="","失效时不报到港，不困在船上")
	# 以下为边界单测。模拟船身贴着浮标与码头的局部接触，不用于上岸。
	for row in [[0.,.54,Run.Impact.ANGLE],[-6.,.0,Run.Impact.WEST],[6.,.0,Run.Impact.EAST]]:
		var edge:=Run.new()
		edge.configure("L",0)
		edge.pos=Vector2(row[0],Run.BERTH-Run.BOW*cos(row[1])-.005)
		edge.yaw=row[1]
		edge.speed=1.2
		edge.move(.023,0.,.15,false)
		check(not edge.berthed and edge.impact==row[2] and edge.berth==-1,"斜靠或错位退回 %s"%row[2])
	var float_test:=Run.new()
	float_test.configure("",0)
	float_test.pos=float_test.floats[0]-Vector2(0,Run.BOW+.1)
	float_test.move(.023,0.,.15,false)
	check(float_test.impact==Run.Impact.BUOY and not float_test.berthed,"擦碰浮标")

func _test()->void:
	shots="--shots" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
	root.add_child(panel)
	panel.command.connect(panel.receive)
	var i:=0
	for device in 2:
		for origin in ["","L","R","T"]:
			for target in ["","L","R","T"]:
				if origin==target: continue
				await _cross(origin,target,i%2==device,i)
				i+=1
	await _turn_and_abort()
	await _maneuvers()
	panel.clear()
	panel.queue_free()
	await process_frame
	print("PILOT CHANNELS ",checks," checks / ",fails," failures")
	quit(1 if fails else 0)
