extends "res://tests/district_depth_019.gd"
## T27 走同一楼层，先喝水再进食。-- --shots 保留动作与确认窗口。

func _frame(label:String)->void:
	if "--shots" in OS.get_cmdline_user_args(): await shot("body-"+label)

func _consume(g,id:String,op:String)->void:
	g.show_page("pack","bag")
	var pack=g.panel.pack
	pack._use_item(op,g.s.inv.items[id])
	await process_frame
	if not is_instance_valid(pack._consumption):
		verify(false,"not available "+op)
		g.panel.clear()
		return
	var modal=pack._consumption
	if op=="drink": modal._set_amount(1500)
	await _frame("measure" if op=="drink" else op)
	modal._ok.pressed.emit()
	verify(not is_instance_valid(pack._consumption),"committed "+op)
	g.panel.clear()
	g._sync()

# 屋顶有独立相机和脚步声相位。按同局三个时点的身体快照重走。
func _roof(g,states:Array,cycles:Array)->void:
	g.s.facilities.expansions.roof=true
	g.s.facilities.units.intake=g.s.facilities._gutter()
	g.command("hall/roof")
	var hall=g.halls
	verify(hall.visible and hall.hall=="roof","roof scene")
	if not hall.visible: return
	for i in 3:
		verify(g.s.body.restore(states[i],g.s.day.day),"roof recovery point")
		for j in 24: g.step(1./60.)
		var start:float=hall.place
		var before:float=hall.gait
		for j in 30: g.step(1./60.,1)
		var distance:float=hall.place-start
		var cycle:float=hall.RUN_CYCLE*cycles[i]/cycles[2]
		var height:float=435.*1.7/hall.CAMERA_SIZE
		verify(absf(distance-159.*[.6,.8,1.][i])<.01,"roof speed")
		verify(absf((hall.gait-before)*cycle-distance)<.01,"roof footfall")
		verify(absf(hall.actor.steps.span-cycle*461./(4.*height))<.01,"roof stride")
		await _frame("roof"+str(i))
	g.command("hall/exit")

func play()->void:
	var g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.panel.quiet_motion=true
	g.command("new")
	var s=g.s
	s.day.day=4
	s.day.cash=60
	s.flow.stage="trading"
	s.inv.opening_kit=false
	for d in [1,2,3]: verify(s.body.sleep(d),"sleep")
	var water:String=s.inv.add("water_large","bag",50,"供应商")
	var meal:String=s.inv.add("dinner","bag",55,"便当")
	s.inv.items[water].proof=3
	s.inv.items[water].quality=95.
	s.level=2
	s.feet=Vector2(535,465)
	g._sync(true)
	var stamina:float=s.body.stamina
	for n in 240: g.step(1./60.)
	verify(s.body.stamina==stamina,"idle")
	var rig=g.world.building.keeper
	var distances:=[]
	var strides:=[]
	var cycles:=[]
	var lifts:=[]
	var lags:=[]
	var states:=[]
	for n in 3:
		if n==1: await _consume(g,water,"drink")
		if n==2: await _consume(g,meal,"eat")
		for j in 24: g.step(1./60.)
		verify(s.body.pace()==[.6,.8,1.][n],"pace")
		verify(s.body.status()==["饥饿  口渴","饥饿",""][n],"body note")
		states.append(s.body.dump())
		var start:float=s.feet.x
		var stride:=0.
		var lift:=0.
		var lag:=0.
		for j in 30:
			g.step(1./60.,1)
			lag=minf(lag,rig.steps.carry)
			if j>=16: lift=maxf(lift,maxf(rig.steps.up.x,rig.steps.up.y))
			var a:Vector3=rig.to_local(rig.joints["Boot-1"].to_global(rig.steps.SOLE))
			var b:Vector3=rig.to_local(rig.joints["Boot1"].to_global(rig.steps.SOLE))
			stride=maxf(stride,a.distance_to(b))
			verify(a.is_finite() and b.is_finite(),"feet")
		print("T27 step ",n," distance ",s.feet.x-start," stride sample ",stride," fatigue posture ",rig.posture.z," HUD ",g.hud._condition)
		print("lift ",lift," lag ",lag)
		verify(g.hud._condition==s.body.status(),"status words only")
		lifts.append(lift)
		lags.append(lag)
		distances.append(s.feet.x-start)
		strides.append(stride)
		cycles.append(g.world.player.cycle_px)
		verify(absf(rig.posture.z-[.8,.4,0.][n])<.01,"posture")
		await _frame("phase"+str(n))
	for i in 3: verify(distances[2]>0 and absf(distances[i]/distances[2]-[.6,.8,1.][i])<.001,"speed")
	print("cycles ",cycles)
	verify(cycles[0]<cycles[1] and cycles[1]<cycles[2],"cycles")
	verify(strides[0]<strides[1] and strides[1]<strides[2],"strides")
	verify(lifts[0]<lifts[1],"less clearance while thirsty")
	verify(lags[0]<lags[1] and lags[1]<lags[2] and is_zero_approx(lags[2]),"delayed push-off")
	verify(not s.inv.items.has(meal),"consumed meal")
	await _roof(g,states,cycles)
	g.queue_free()
	await process_frame
	print("Body motion ",count," checks, ",failed," failures")
	quit(int(failed>0 or count<129))
