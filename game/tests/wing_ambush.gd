extends "res://tests/yard_walk.gd"
## 真实键盘、模拟脚步、前摇中的存读档和换房都走实机关卡。
const Gear=preload("res://pack/field_gear.gd")

func guard(x:float,floor_id:=1) -> Dictionary:
	return {"x":x,"dir":1,"floor":floor_id,"state":"walk","gone":false,"delay":0.}

func saved():
	var copy=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(g.s.dump()))),"夜探快照可恢复")
	return copy

func change(s,id:String) -> void:
	var door:Dictionary=s.harbor.trail.gates()["trail_"+id]
	s.level=Sections.floor_at(s.harbor.trail.at,door)
	s.feet=Vector2(door.x,765-150*s.level)
	s.harbor.cross(s,"trail_"+id)
	check(s.harbor.trail.at==id,"穿过门槛 "+id)

func success(uid:String) -> void:
	var s=g.s
	settle(220)
	for room in ["villa_watch","mill_watch"]:
		place(room,700,Sections.base(room))
		check(s.run.patrols.is_empty(),room+" 无事由不生成敌哨")
		key(KEY_K)
		check(Gear.left(s.inv.items[uid])==24,room+" 现场人员不能作为敌哨攻击")
	place("mill_evidence",820,Sections.base("mill_evidence"))
	var t=s.harbor.trail
	check(t.Cases.use(s,"case_read",false)!="" and t.cases.get("mill")==1,"取得纵火证物")
	s.trade.memories.engineer={"last":"sold"}
	place("mill_watch",780,1)
	check(s.run.patrols.is_empty() and t.People.resident(s).get("face")=="engineer","有担保人时改为交谈")
	key(KEY_K)
	check(Gear.left(s.inv.items[uid])==24,"担保人不被攻击")
	s.trade.memories.erase("engineer")
	place("mill_watch",700,1)
	check(s.run.patrols.size()==1,"运料轨真实敌哨")
	if s.run.patrols.is_empty(): return
	var a:Dictionary=s.run.patrols[0]
	a.x=807.
	a.dir=1
	s.run.grace=0.
	g.world.quiet=false
	key(KEY_SHIFT)
	for i in 51: g.step(1./60.,1)
	check(g.world.quiet and a.x-s.feet.x<s.run.encounter.AMBUSH_REACH and a.x>s.feet.x and a.state=="walk","从背后静步追上")
	key(KEY_K)
	key(KEY_K)
	settle(11)
	check(not a.gone and s.run.encounter.ambush_room=="mill_watch","落斧前暂不结算")
	check(Gear.left(s.inv.items[uid])==23,"只耗一次耐久")
	await photograph("quiet-windup")
	var mid=saved()
	mid.run.tick(.25,mid.feet.x,mid.level,true)
	check(mid.run.cleared==1 and mid.run.patrols[0].gone and Gear.left(mid.inv.items[uid])==23,"读档接上落斧，不重复计损")
	change(mid,"mill_hall")
	change(mid,"mill_watch")
	check(mid.run.patrols[0].gone and mid.run.patrols[0].delay==0.,"立即折返不重播受击")
	settle(11)
	check(a.gone and a.get("down",false) and s.run.cleared==1,"命中仅一次")
	check(s.run.flare<=0. and not s.run.last_alert and g.world.watchers[0]._phase=="hurt","静默受力，没有照亮房间")
	check(g.audio._last.has("muffled"),"短促闷响")
	await photograph("quiet-contact")
	var x:float=a.x
	settle(45)
	check(is_equal_approx(a.x,x) and not g.world.watchers[0].visible,"不再向前滑步")
	change(s,"mill_hall")
	var after=saved()
	change(after,"mill_watch")
	check(after.run.patrols[0].gone and after.run.cleared==1,"换房读档再进，敌哨不复生")
	change(s,"mill_watch")
	check(s.run.patrols[0].gone,"直接折返不复生")

func cases(uid:String) -> void:
	var s=g.s
	var r=s.run
	if s.carried("flashlight").is_empty(): s.inv.add("flashlight","bag",65,"旧货")
	for room in ["villa_watch","dorm_watch","sewer_watch","salon_watch","tower_watch"]:
		s.harbor.trail.arrive(room)
		var level:=Sections.base(room)
		check(not r.encounter._unseen(s,guard(750.,level),700.,level,true),room+" 未敌对时禁用潜杀")
	s.harbor.trail.arrive("salon_watch")
	s.harbor.trail.cases.salon=7
	check(r.encounter._unseen(s,guard(750.,2),700.,2,true),"查明失窃名单后才出现打手")
	s.market.orders["city-club-test"]={}
	check(not r.encounter._unseen(s,guard(750.,2),700.,2,true),"在办委托让打手撤走")
	s.market.orders.erase("city-club-test")
	s.harbor.trail.cases.erase("salon")
	for mode in ["背向","反向","正面","过远","具名","搜查","亮灯","异层","走街","起身","回头","开灯","踩空","换房","中断","卸斧","末次"]:
		var a:=guard(750.)
		var other:=guard(938.)
		s.harbor.trail.arrive("laundry" if mode=="走街" else "mill_watch")
		s.level=1
		s.feet=Vector2(700,615)
		s.torch=""
		r.encounter.cancel()
		r.patrols=[a,other]
		r.cleared=0
		r.grace=0.
		r.flare=0.
		match mode:
			"反向":
				a.x=650.
				a.dir=-1
			"正面": a.dir=-1
			"过远": a.x=802.
			"具名": a.named=true
			"搜查": a.sense={"task":"search","point":1000.,"time":4.}
			"亮灯": s.switch_light()
			"异层": a.floor=2
			"末次": s.inv.items[uid].uses_left=1
		var before:=Gear.left(s.inv.items[uid])
		var result:String=r.pulse(700.,1,true)
		if mode=="异层":
			check(result!="" and Gear.left(s.inv.items[uid])==before,"异层不起手")
			continue
		check(result=="" and Gear.left(s.inv.items[uid])==before-1,mode+" 消耗")
		r.tick(.14,700.,1,true)
		match mode:
			"回头": a.dir=-1
			"开灯": s.switch_light()
			"卸斧": check(s.inv.unequip("武器")=="","中途卸斧")
			"中断":
				r.encounter.interrupt()
				r.tick(.34,700.,1,true)
				check(not a.gone and r.encounter.ambush_room=="","中断不补判命中")
				continue
			"换房":
				change(s,"mill_hall")
				check(r.encounter.cycle=="" and not a.gone,"换房取消前摇")
				continue
		r.tick(.23,700.,-1 if mode=="踩空" else 1,mode!="起身")
		if mode in ["背向","反向","末次"]:
			check(r.cleared==1 and a.gone and other.sense.task=="pace" and r.flare==0.,mode+" 一击未惊动同层")
		elif mode=="踩空":
			check(r.cleared==0 and not a.gone and a.get("marks",3)==3,"离开楼层不跨层伤人")
		else:
			check(r.cleared==0 and not a.gone and a.marks==2 and other.sense.task=="listen",mode+" 改为常规响斧")
		if mode=="卸斧": check(s.inv.equip(uid)=="","原件重新佩戴")
	check(Gear.left(s.inv.items[uid])==0 and not r.encounter.axe(s),"损坏的斧头不能继续使用")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(4)
	var uid:String=g.s.inv.add("fire_axe","bag",62,"机房")
	check(uid!="" and g.s.inv.equip(uid)=="","穿戴实物")
	if g.s.harbor.trail.SEGMENTS.has("mill_watch"):
		await success(uid)
		cases(uid)
	print("Wing ambush ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	quit(int(failed>0 or checks<36))
