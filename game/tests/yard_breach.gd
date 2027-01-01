extends "res://tests/yard_walk.gd"
## 走主输入和真实装备、弹药、存读档。原有 E 解谜和两端绕路由 yard_walk / road_decks 另测。
const Breach=preload("res://raid/yard_breach.gd")
const Trail=preload("res://raid/trail.gd")

func scene(id:String) -> Dictionary:
	start(9)
	var site:Dictionary=Yards.SITES[id]
	var t=g.s.harbor.trail
	t.arrive(Roads.LINKS[site.line][0])
	Roads.enter(g.s,site.line,true)
	move_to(site,site.work[0],0)
	return site

func arm(rounds:int) -> void:
	var inv=g.s.inv
	var gun:String=inv.add("slug_pistol","bag",61,"测试")
	check(gun!="" and inv.equip(gun)=="","装备真实气枪")
	for i in rounds: check(inv.add("pellet","bag",53,"测试")!="","背包弹药")

func guarding() -> void:
	var site:=scene("relay")
	g.notice.hide()
	var s=g.s
	var t=s.harbor.trail
	key(KEY_K)
	check(not g.notice.visible and t.breaches.is_empty(),"空手不击断")
	arm(0)
	check(Breach.risk(s)=="","缺弹时没有断轴风险")
	key(KEY_K)
	check(not g.notice.visible and t.breaches.is_empty(),"没有弹药")
	for i in 2: s.inv.add("pellet","bag",53,"测试")
	move_to(site,site.work[0],54)
	check(not g._yard_breach.press(g) and Breach.risk(s)=="","超出近距离")
	move_to(site,site.work[0],0)
	var level:int=s.level
	s.level=Decks.street(s)
	check(not g._yard_breach.press(g),"隔层不能击断")
	s.level=level
	s.run.shaken=.1
	check(not g._yard_breach.press(g),"硬直中不消耗")
	s.run.shaken=0.
	var guard:Dictionary={"x":s.feet.x+160.,"dir":-1,"floor":s.level,"gone":false,"state":"walk","delay":0.}
	s.run.patrols.append(guard)
	check(Breach.risk(s)=="","眼前目标为敌人时不串轴销后果")
	key(KEY_K)
	check(s.run.encounter.cycle=="shot" and is_same(s.run.encounter.target,guard),"射程内有敌人时优先战斗")
	check(t.breaches.is_empty() and s.inv.count_kind("pellet")==1,"仅扣战斗弹药")
	scene("tank")
	arm(1)
	check(not g._yard_breach.press(g),"压力阀没有破坏路径")

func noise() -> void:
	var site:=scene("print")
	var s=g.s
	arm(1)
	var guard:Dictionary={"x":s.feet.x+400.,"dir":-1,"floor":s.level,"gone":false,"state":"walk","delay":0.}
	s.run.patrols.append(guard)
	var watch_key:="way:%d/%d"%[site.line,site.stop*Roads.SPAN+site.watch]
	s.harbor.patrols[watch_key]=[{"gone":true,"state":"leave","x":696.,"dir":1}]
	key(KEY_K)
	key(KEY_K)
	check(guard.get("sense",{}).get("task")=="listen","同层射程外也听见枪声")
	check(s.harbor.patrols[watch_key][0].gone,"不重新生成已离场的岗哨")

func opening(id:String) -> void:
	var site:=scene(id)
	var s=g.s
	var t=s.harbor.trail
	arm(2)
	if site.work.size()>1:
		move_to(site,site.work.back(),0)
		check(not g._yard_breach.press(g),id+" 未到操作顺序")
		move_to(site,site.work[0],0)
	if id in ["relay","cinema"]:
		key(KEY_E)
		settle(52)
		check(t.settings.has(id),id+" 保持未完成的原谜题")
	g.notice.hide()
	var note:=Breach.risk(s)
	var rope:="三号索" if site.watch==17 else "一号索"
	check(rope in note and "这头" in note and "秒" not in note and note==g.world.bearings.name_for(g.world,"road_work"),id+" 只在能打断的轴销边说本地后果")
	key(KEY_K)
	check(not Breach.risk(s),id+" 断轴后不再预告")
	check(not g.panel.visible and not g.notice.visible,id+" 单击直接执行，无预告或说明")
	check(s.inv.items[s.inv.equipped["武器"]].uses_left==35,id+" 磨损一次")
	check(t.breaches.has(id) and t.yards.get(id)==site.work.size() and not t.settings.has(id),id+" 持久化并清除旧拨杆")
	check(s.inv.count_kind("pellet")==1 and s.run.flare>0. and s.run.encounter.landed,id+" 一发一击")
	check(g.world.street.trail_stage.machine.broken and not g.world.places.has("road_work"),id+" 现场失去正常操作")
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var restored=Session.new()
	check(restored.restore(snapshot),id+" 命中后立即读档")
	check(restored.harbor.trail.breaches.has(id) and restored.inv.count_kind("pellet")==1,id+" 读档保留代价")
	restored.run.tick(.86,restored.feet.x,restored.level,false)
	check(restored.inv.count_kind("pellet")==1,id+" 回稳不再耗弹")
	settle(48)
	key(KEY_K)
	key(KEY_K)
	check(s.inv.count_kind("pellet")==1 and Yards.use(s)=="",id+" 不允许反复射击修复")
	if site.work.size()>1: move_to(site,site.work.back(),0)
	check(Decks.change(s)!=0 and g.world.places.has("road_steps"),id+" 末端捷径可用")
	if id=="relay":
		var original:int=s.level
		approach("road_steps")
		settle(220)
		check(s.level!=original and not g.world.stair,"击断后实际通过检修管")
	t.road.index=site.stop*Roads.SPAN+site.watch
	s.level=Decks.street(s)
	s.feet=Vector2(790,765-s.level*150)
	Roads._arrive(s)
	g._sync(true)
	check(not Yards.asleep(t) and g.world.places.has("road_device"),id+" 邻段警戒仍在")
	var guard:Dictionary=s.run.patrols[0]
	check(guard.get("sense",{}).get("task")=="listen",id+" 听到邻段机械噪音")
	var edge:=Roads.BASE if site.watch>site.work[0][0] else Roads.BASE+Roads.WIDTH
	check(guard.get("sense",{}).get("point")==edge,id+" 声源来自正确路口")
	s.run.tick(.23,s.feet.x,s.level,false)
	check(guard.get("sense",{}).get("task")=="search",id+" 开始查找声源")
	restore_probe(id+" 岗哨")

func check_breaches() -> void:
	var old:=Trail.new().dump()
	old.erase("breaches")
	var t:=Trail.new()
	check(not t.restore(old),"拒绝缺少破坏记录的存档")
	for value in [null,[],{"relay":false},{"relay":1},{"fake":true},{"tank":true}]:
		check(not Breach.valid(value,{"relay":1,"tank":2}),"拒绝无效标志")
	check(not Breach.valid({"cinema":true},{"cinema":1}),"未全开不能带破坏标志")
	check(not Breach.valid({"relay":true},{}),"无进度不能开启")
	check(Breach.valid({"cinema":true},{"cinema":2.}),"JSON 整数兼容")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	check_breaches()
	guarding()
	noise()
	for id in Breach.PARTS: opening(id)
	print("Yard breach ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0 or checks<120))
