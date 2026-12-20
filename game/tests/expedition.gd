extends SceneTree
## Godot --headless --path game --script res://tests/expedition.gd
## 只用内存快照，不访问正式存档。
const Session = preload("res://core/session.gd")
const Map = preload("res://world/map.gd")
const Harbor = preload("res://raid/harbor.gd")
const Gear = preload("res://raid/gear.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	_tests.call_deferred()

func _check(result: bool, label: String) -> void:
	if result:
		passed += 1
	else:
		failed += 1
		push_error("夜探 · "+label)

func _tests() -> void:
	if OS.get_cmdline_user_args().has("--capture"):
		await _capture()
		quit()
		return
	for test in [_thresholds,_ledger,_shipment,_trunk,_referral,_claim,_routing,_walk,_echo,_combat,_gear,_deadline]:
		if test.call()!=true: _check(false,"%s 未完成" % test.get_method())
	await process_frame
	print("Results: %d passed, %d failed" % [passed,failed])
	quit(1 if failed else 0)

func _deadline() -> bool:
	var run=preload("res://raid/run.gd").new()
	for hz in [15,30,60,120,144]:
		for margin in [-.001,0.0,.001]:
			run.prepare(1,[245,1],[],[])
			run.remaining=.5+margin
			run.exit_time=1.5
			var result: String=""
			for k in hz:
				result=run.tick(1.0/hz,245,1,true)
				if result!="": break
			_check(result==("failed" if margin<0 else "escaped"),"时限 %d Hz 偏差 %.3f" % [hz,margin])
			_check(is_equal_approx(run.remaining,maxf(0,margin)),"截断未用时间")
			_check(run.tick(.1,245,1,true)=="","不重放结局")
	# 餐厅东出口，巡逻移至接触边界正好需要 0.5 秒。
	for hz in [1,15,30,60,120,144]:
		for gap in [-1.0,0.0,1.0]:
			run.begin(0)
			run.prepare(1,[1216,1],[1],[])
			run.exit_time=1.5
			run.remaining=.5
			run.health=1
			run.patrols[0].state="rush"
			run.patrols[0].delay=.60
			run.patrols[0].x=1216.0-run.CONTACT-run.RUSH_SPEED*.5-gap
			var result: String=""
			for k in hz:
				result=run.tick(1.0/hz,1216,1,false)
				if result!="": break
			_check(result==("failed" if gap<=0 else "escaped"),"体力与撤离先后 %d Hz %.1f" % [hz,gap])
			_check(run.health==(0 if gap<=0 else 1),"撤离后不追加碰撞")
			_check(run.tick(.1,1216,1,false)=="","未重复提交成功或失败")
	return true

func _capture() -> void:
	var path := ProjectSettings.globalize_path("res://../build/raid-check/").simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	var s = _new()
	InputMap.add_action("harbor_left")
	var m = Map.new()
	root.add_child(m)
	m.setup(s)
	m.follow = false
	for route in ["shop","late","apartment","ferry","depot","street"]:
		if route=="late": s.day.hour=22
		elif route!="shop": _go(s,route,18)
		m.refresh(true)
		m.update_view(0.7,true)
		if route=="apartment":
			s.feet.x = 1358
			m.follow = true
			m.refresh(true)
			m.update_view(0.7,true)
		for i in 10: await process_frame
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image().save_png(path.path_join(route+".png"))
		print("FRAME ",route," ",error_string(result))
		if s.away(): s.finish(true)
		m.follow = false
	s.day.pressure = 3
	s.day.hour = 18
	s.harbor.rewards = [{"kind":"custom","q":82,"day":16}]
	var panel = preload("res://ui/panels.gd").new()
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	overlay.add_child(panel)
	panel.setup(s,null)
	panel.view("routes","depot")
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	print("FRAME routes ",error_string(root.get_texture().get_image().save_png(path.path_join("routes.png"))))
	panel.clear()
	if s.get("gear"):
		s.day.day = 9
		s.day.hour = 8
		s.inv.add("star_tide","bag",81,"南堤仓库 · 旧磅房")
		s.inv.add("cell","bag",45,"测试")
		s.inv.add("wax","bag",45,"测试")
		s.gear.remember(s)
		s.gear.commit(s,"legacy")
		panel.view("gear","night")
		await create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		print("FRAME gear ",error_string(root.get_texture().get_image().save_png(path.path_join("gear.png"))))
	overlay.queue_free()
	await process_frame
	_go(s,"ferry",9)
	s.inv.add("echo","bag",82,"测试")
	s.feet.x = 539
	s.run.patrols[0].x = 659.0
	s.run.tick(0.53,s.feet.x,1,false)
	m.follow = true
	m.refresh(true)
	for i in 32: m.update_view(1.0/30,true)
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	print("FRAME encounter ",error_string(root.get_texture().get_image().save_png(path.path_join("encounter.png"))))
	s.finish(true)
	for day in [2,10,16]:
		_go(s,"street",day)
		if day==16:
			s.day.hour = 21
			s.day.scarce = true
		m.refresh(true)
		_check(_go_to(m,"boat"),"走到码头")
		for x in [655,1196]:
			m.follow = x!=655
			s.feet.x = x
			m.refresh(true)
			for i in 33: m.update_view(1.0/30,true)
			await RenderingServer.frame_post_draw
			var name := "pier-%d-%d.png" % [day,x]
			print(name," ",error_string(root.get_texture().get_image().save_png(path.path_join(name))))
		s.finish(true)
	m.queue_free()
	await process_frame

func _new():
	var s = Session.new()
	s.start(788)
	return s

func _go(s,area: String,day: int) -> bool:
	s.day.day = day
	s.day.hour = 18
	s.day.raid = "fresh"
	if area!="street": s.harbor.shortcuts[area] = true
	return s.enter(area)==""

func _thresholds() -> bool:
	var h := Harbor.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 82731
	for route: String in Harbor.ROUTES:
		h.area = route
		var premium := 0
		for i in 10000: premium += int(h.quality(rng)>=80)
		var expected := {"street":0.0,"pier":0.0,"apartment":0.0,"ferry":0.2,"depot":0.55,
			"factory":0.2,"office":0.55,"subway":0.55,"scrapyard":0.0,"fringe":0.2,"club":0.55}
		_check(absf(premium/10000.0-expected[route])<0.02,route+" 品质分布")
	return true

func _echo() -> bool:
	var s = _new()
	var echo: String = s.inv.add("echo","bag",75,"测试")
	_go(s,"depot",3)
	s.run.health = 1
	s.run.confront(300,1,s)
	_check(s.echo_left()==5,"附近无人不会空耗")
	s.run.confront(s.run.patrol_x,1,s)
	_check(s.echo_left()==4 and s.run.health==1 and s.run.cleared==1,"回声匣优先，体力保底")
	s.run.confront(s.run.patrols[1].x,0,s)
	_check(s.echo_left()==4 and s.run.cleared==1,"冷却中不可重放")
	s.run.grace = 0
	s.inv.items[echo].loops = 0
	s.run.confront(s.run.patrols[1].x,0,s)
	_check(s.run.cleared==1 and s.run.health==1,"耗尽后保留最后体力")
	s.run.health = 2
	s.run.confront(s.run.patrols[1].x,0,s)
	_check(s.run.cleared==2 and s.run.health==1,"耗尽后恢复原有代价")
	return true

func _combat() -> bool:
	for hz: int in [10,30,60]:
		var s = _new()
		_go(s,"ferry",4)
		var x: float = s.run.patrol_x+112
		var dt := 1.0/hz
		for i in hz/2: s.run.tick(dt,x,1,false)
		_check(s.run.patrols[0].state=="alert" and s.run.health==3,"起势先于损失")
		var saved = _new()
		_check(saved.restore(JSON.parse_string(JSON.stringify(s.dump()))),"警觉中断恢复")
		_check(saved.run.patrols[0].state=="alert","预警进度存档")
		for i in hz: s.run.tick(dt,x,1,true)
		_check(s.run.health==3 and s.run.patrols[0].state=="rest","静步避开")
		for i in hz: saved.run.tick(dt,x,1,false)
		_check(saved.run.health==2 and saved.run.grace>0,"追上后短暂保护")
		_check(not saved.run.evade(x,2,-1),"另一层不能借力闪避")
		var dodge = _new()
		_go(dodge,"ferry",4)
		dodge.run.tick(1.10,x,1,false)
		_check(dodge.run.evade(x,1,-1) and not dodge.run.evade(x,1,-1),"闪避需恢复")
		for i in hz: dodge.run.tick(dt,x,1,false)
		_check(dodge.run.health==3 and dodge.run.patrols[0].state=="rest","闪避后脱身")
		dodge.run.forewarn = true
		dodge.run.tick(2,x+400,1,false)
		dodge.run.tick(dt,dodge.run.patrol_x-266,1,false)
		_check(not dodge.run.forewarn and dodge.run.heads_up>0,"一次额外预警")
	return true

func _gear() -> bool:
	var s = _new()
	var g = s.gear
	_go(s,"depot",7)
	_check(s.inv.list_at("manifest").all(func(i):return i.kind!="star_tide"),"首周没有星潮")
	s.finish(true)
	_go(s,"depot",8)
	var found: Array = s.inv.list_at("manifest").filter(func(i): return i.kind=="star_tide")
	_check(found.size()==1,"第八天旧磅房唯一原件")
	if found.is_empty(): return false
	var id: String = found[0].id
	s.inv.move(id,"bag")
	s.finish(false)
	_check(s.inv.items[id].loc=="manifest" and g.serial=="","失败归位，不能解锁")
	_go(s,"depot",9)
	s.inv.move(id,"bag")
	s.finish(true)
	g.remember(s)
	s.day.hour = 8
	s.day.cash = 100
	var wax: String = s.inv.add("wax","bag",45,"测试")
	var cell: String = s.inv.add("cell","bag",61,"测试")
	var before: Dictionary = s.dump()
	var preview: Dictionary = g.preview(s,"night")
	_check(preview.error=="" and preview.balance==88 and s.dump()==before,"预览不消耗")
	_check(g.commit(s,"legacy")=="" and s.inv.items[id].kind=="star_legacy","装配纪念版")
	_check(not s.inv.items.has(wax) and s.inv.items[id].inlay.id==wax,"饰件没有副本")
	_check(g.commit(s,"order")=="" and g.commit(s,"order")!="","唯一收藏委托")
	_check(g.commit(s,"night")=="" and s.inv.items.has(wax) and not s.inv.items.has(cell),"改装归还原件")
	_check(s.market.execute(s,"lock:"+Gear.OFFER)!="","夜航失去委托匹配")
	_check(g.in_bag(s) and s.inv.items[id].q==found[0].q,"原件品质不变")
	if s.get("gear"):
		var saved = _new()
		_check(saved.restore(JSON.parse_string(JSON.stringify(s.dump()))),"定制存档")
		_check(saved.gear.serial==id and saved.gear.in_bag(saved),"存档后编号和用途不变")
		s = saved
		g = saved.gear
	_check(g.commit(s,"base")=="" and s.inv.items.has(cell) and not g.in_bag(s),"拆卸返还原饰件")
	s.day.cash = 0
	before = s.dump()
	_check(g.commit(s,"night")!="" and s.dump()==before,"余额不足撤销")
	s.day.cash = 100
	_check(g.commit(s,"legacy")=="" and s.market.execute(s,"lock:"+Gear.OFFER)=="","委托绑定")
	_check(g.commit(s,"night")!="","预留件不可改")
	_check(s.market.execute(s,"deliver:"+Gear.OFFER)=="" and not s.inv.items.has(id),"收藏家收货")
	_check(g.history.size()==3 and not g.in_bag(s) and g.current(s).is_empty(),"售出后仅留图鉴")
	_go(s,"depot",10)
	_check(s.inv.list_at("manifest").all(func(i):return i.kind!="star_tide"),"售出不重生")
	return true

func _referral() -> bool:
	for use_phone in [true,false]:
		var s = _new()
		_go(s,"ferry",4)
		s.harbor.inspect(s,"boarding")
		_check(not s.harbor.boarded,"先找到转诊簿")
		s.harbor.inspect(s,"referral")
		if use_phone: s.harbor.inspect(s,"phone")
		s.harbor.inspect(s,"boarding")
		s.harbor.inspect(s,"phone")
		_check(s.harbor.boarded and s.harbor.informed==use_phone,"两条送行路线")
		_check(s.market.legend.get("林岚",false),"林岚应邀")
		_check(s.inv.list_at("galley").filter(func(a): return a.kind=="old_map").size()==1,"地契原件")
		s.finish(true)
		_go(s,"depot",5)
		_check(s.inv.list_at("manifest").filter(func(a): return a.kind=="lab_record").size()==1,"停电记录")
	return true

func _claim() -> bool:
	var s = _new()
	_go(s,"ferry",8)
	s.finish(true)
	_check(not s.harbor.last_return.active and s.harbor.rewards.is_empty(),"空手折返无奖励")
	s.day.raid = "fresh"
	s.day.hour = 18
	s.day.day = 17
	s.harbor.rewards = [{"kind":"custom","q":82,"day":16}]
	for i in 48: s.inv.add("screw","bag",30,"测试满包")
	s.harbor.claim(s)
	_check(s.harbor.rewards.size()==1 and s.inv.count_kind("custom")==0,"满包保留纪念品")
	for item in s.inv.list_at("bag"): s.inv.remove(item.id)
	s.harbor.claim(s)
	s.harbor.claim(s)
	_check(s.harbor.rewards.is_empty() and s.inv.count_kind("custom")==1,"凭单仅领取一次")
	return true

func _trunk() -> bool:
	var s = _new()
	_go(s,"apartment",1)
	s.harbor.inspect(s,"trunk")
	_check(s.inv.list_at("trunk").is_empty(),"锁上时不能取物")
	s.market.flags.trunk = true
	s.harbor.inspect(s,"trunk")
	var key: Dictionary = s.inv.list_at("trunk")[0]
	_check(key.kind=="brass","车里有铜钥匙")
	_check(s.inv.move(key.id,"bag")=="","拿出钥匙")
	s.finish(false)
	_check(s.inv.items[key.id]==key,"失败后钥匙归位")
	_go(s,"apartment",2)
	s.harbor.inspect(s,"trunk")
	_check(s.inv.list_at("trunk").size()==5,"不能刷新后备箱")
	s.inv.move(key.id,"bag")
	s.finish(true)
	_go(s,"apartment",3)
	s.harbor.inspect(s,"trunk")
	_check(s.inv.list_at("trunk").size()==4 and s.inv.count_kind("brass")==1,"铜钥匙独件")
	return true

func _ledger() -> bool:
	var s = _new()
	_check(_go(s,"ferry",2),"进入轮渡餐厅")
	var other = _new()
	_go(other,"ferry",2)
	_check(other.inv.list_at("cold")==s.inv.list_at("cold"),"同种子冷藏室")
	var original: Dictionary = s.inv.list_at("office")[0]
	_check(original.kind=="ledger","值班簿只生成一次")
	s.harbor.inspect(s,"office")
	_check(s.inv.move(original.id,"bag")=="","取走原件")
	s.changed()
	_check(not s.harbor.ledger_read,"拿到值班簿不等于看过日期")
	s.harbor.read_ledger(s,original.id)
	_check(s.harbor.ledger_read,"阅读值班簿留下笔录")
	s.run.confront(s.run.patrol_x,1)
	_check(s.run.health==2 and s.run.patrols[0].gone,"驱散巡逻")
	_check(s.run.tick(1.5,s.run.exit_x,1,true)=="","撤离先停留 1.5 秒")
	var restored = _new()
	_check(restored.restore(JSON.parse_string(JSON.stringify(s.dump()))),"中断恢复")
	_check(restored.harbor.ledger_read and restored.run.patrols[0].gone,"笔录和本地巡逻")
	_check(restored.run.tick(0.5,restored.run.exit_x,1,true)=="escaped","剩余停留 0.5 秒")
	restored.finish(true)
	_check(restored.inv.items[original.id].home=="" and restored.harbor.last_return.count==1,"成功后获得实物")
	s.finish(false)
	_check(s.inv.items[original.id]==original and s.harbor.ledger_read,"失败后纸条归位，见闻保留")
	_check(_go(s,"ferry",3) and s.run.patrols[0].gone,"再次到访区域已清静")
	_check(s.inv.list_at("office")==other.inv.list_at("office"),"再次到访不刷新货品")
	return true

func _shipment() -> bool:
	var s = _new()
	_check(_go(s,"depot",18),"到港")
	var batch: Array = s.inv.list_at("shipment")
	_check(batch.size()==10 and s.harbor.shipment==18,"第 18 日到港 3 餐 3 水与零件")
	s.inv.move(batch[0].id,"bag")
	s.harbor.inspect(s,"shelter")
	_check(s.harbor.driver_found and not s.harbor.registered,"找人不等于登记")
	s.finish(true)
	_go(s,"depot",19)
	_check(s.inv.list_at("shipment").size()==9 and s.harbor.shipment==18,"同一班船不刷新")
	s.harbor.inspect(s,"shelter")
	_check(s.harbor.registered,"核对名单")
	s.finish(true)
	_check(not s.harbor.last_return.goods.has("meal"),"自带物不计新获")
	_go(s,"depot",33)
	_check(s.inv.list_at("shipment").size()==10 and s.harbor.shipment==33,"三十日后仍有新船")
	_check(s.inv.items.has(batch[0].id) and not s.inv.items.has(batch[1].id),"换船不收回已获得的货")
	s.finish(true)
	var restocked = _new()
	for day in [31,34,37]:
		_go(restocked,"street",day)
		var boxes: Array = restocked.inv.list_at("shore").map(func(it): return it.kind)
		var n := floori((day-31)/3.0)
		_check("raw" in boxes and ["grain_seed","leaf_seed","grape_seed"][n] in boxes,"长线种源轮换")
		_check(["chem","relic","design"][n] in boxes,"凭证轮换")
		restocked.finish(true)
	return true

func _routing() -> bool:
	var s = _new()
	var m := Map.new()
	root.add_child(m)
	m.setup(s)
	m.follow = false
	for route in ["shop","apartment","ferry","depot","street","factory","office","subway","scrapyard","fringe","club"]:
		if route!="shop": _check(_go(s,route,3),"切换区域 "+route)
		m.refresh(true)
		_check(m._hover_id=="" and m._label_time==0.0,"刚到场景不弹目标名")
		for id: String in m.places:
			_check(m.at_pointer(m.pin(id))==id,route+" "+id+" 圆标和点击重合")
			m.request(id)
			for frame in 650:
				m.navigate(1.0/30,0,false)
				if m.goal=="": break
			_check(m.nearby()==id and m.goal=="",route+" "+id+" 走到跟前")
		if route!="shop":
			var meta: Dictionary = Harbor.ROUTES[route]
			_check(s.run.remaining==meta.time and s.run.patrols.size()==meta.levels.size(),route+" 风险等级")
			_check(s.run.tick(2,s.feet.x,s.level,true)=="",route+" 不能隔层撤离")
			_check(s.run.tick(2,m.places.exit[0],m.places.exit[1],true)=="escaped",route+" 出口对应")
			s.finish(true)
	m.queue_free()
	return true

func _go_to(m, id: String) -> bool:
	var s = m.s
	m.request(id)
	for frame in 800:
		m.navigate(1.0/30,0,false)
		if s.run.tick(1.0/30,m.player.position.x,-1 if m.stair else s.level,true)!="": return false
		if m.goal=="": break
	if m.nearby()!=id: return false
	if s.harbor.is_crossing(id):
		var before: float = s.run.remaining
		s.harbor.cross(s,id)
		_check(s.run.remaining==before,"换区不能送时间")
		m.refresh(true)
	return true

func _walk() -> bool:
	for day in [1,2,3,16]:
		var s = _new()
		s.day.day = day
		s.day.hour = 18
		for area in Harbor.STREET_DOORS:
			_check(s.enter(area)!="" and not s.away(),"近路未修 · "+area)
		_check(s.enter()=="" and s.harbor.area=="street","第一次沿街走")
		var m := Map.new()
		root.add_child(m)
		m.setup(s)
		_check(m.nearby()=="","出门后第一步自行选择")
		s.harbor.cross(s,"to_depot")
		_check(s.harbor.area=="street","禁止远程跳区")
		_check(m.places.has("shore")==(s.harbor.tide(day)=="low"),"退潮才露出货箱")
		if m.places.has("shore"):
			_check(_go_to(m,"shore"),"走到潮滩")
			for it in s.inv.list_at("shore"): s.inv.move(it.id,"bag")
		else:
			for i in 60: m.navigate(1.0/30,1,false)
			_check(m.player.position.x==s.harbor.flood(day).x,"涨潮不能横穿水面")
		if s.harbor.boat(day):
			_check(_go_to(m,"boat") and s.harbor.area=="pier","进入候船室")
			_check(s.harbor.boat(day) and not s.harbor.can_start("pier"),"尚未开船，不能直达码头")
			_check(_go_to(m,"to_street") and m.places.has("boat") and s.level==2,"原路返回不耗船班")
			_check(_go_to(m,"boat") and _go_to(m,"sail") and s.harbor.area=="depot","搭临时渡船")
			_check(s.inv.list_at("shipment").size()>=2,"随船补给")
			_check(_go_to(m,"to_street") and not m.places.has("boat"),"一夜一班")
		for area: String in ["apartment","ferry","depot"]:
			_check(_go_to(m,"to_"+area) and s.harbor.area==area,"进门 "+area)
			if s.inv.count_kind("wood")==0:
				s.inv.add("wood","bag",10,"测试")
				s.inv.add("screw","bag",10,"测试")
			_check(_go_to(m,"fix_"+area) and not s.harbor.can_start(area),"修桥要确认")
			_check(_go_to(m,"fix_"+area) and s.harbor.can_start(area),"修好近路 "+area)
			var stock: int = s.inv.items.size()
			s.run.grace = 0
			s.run.health = 3
			s.run.confront(s.run.patrols[0].x,1)
			var n: int = s.run.cleared
			_check(_go_to(m,"to_street") and s.harbor.area=="street","走回大街")
			_check(s.run.health==2 and s.run.cleared==n and s.run.patrols.is_empty(),"体力和进度共享")
			var other = _new()
			_check(other.restore(JSON.parse_string(JSON.stringify(s.dump()))),"街区读档")
			_check(other.run.patrols.is_empty() and other.harbor.can_start(area),"无巡逻和已修路存档")
			_check(_go_to(m,"to_"+area) and s.run.patrols[0].gone,"巡逻不刷新")
			_check(s.inv.items.size()==stock,"货物不刷新")
			_check(_go_to(m,"to_street"),"再次离开")
			other.finish(true)
			other.day.hour = 18
			other.day.raid = "fresh"
			_check(other.enter(area)=="" and other.harbor.area==area,"次夜可直达")
		_check(_go_to(m,"exit") and s.run.tick(2,s.feet.x,1,true)=="escaped","西口固定回店")
		m.queue_free()
	return true
