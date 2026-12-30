extends "res://tests/trail_walk.gd"
## 出门、停表、换区、读档和退回沿用实际会话与视口。关闭窗口及计时测试不碰玩家存档。
const Air=preload("res://raid/air.gd")
const Roads=preload("res://raid/avenues.gd")
const Store=preload("res://core/save_store.gd")

func night():
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=8
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	settle()
	return s

func clone(s):
	var data:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var copy:=Session.new()
	check(copy.restore(data) and is_equal_approx(copy.run.remaining,s.run.remaining) and copy.away()==s.away(),"读档保留滤罐余量")
	check(copy.run.air_capacity==s.run.air_capacity,"续玩容量不变")
	return copy

func reject(data:Dictionary,why:String) -> void:
	check(not Session.new().restore(data.duplicate(true)) and not Store.new()._valid(data),why)

func opening() -> void:
	g.command("new")
	var s=g.s
	s.flow.flags.merge({"mobile":true,"read_tip":true,"bag":true})
	check(s.enter("street")=="" and s.flow.stage=="walk" and not Air.active(s),"首日白天不用滤罐")
	var before:float=s.run.remaining
	check(s.run.tick(600.,s.feet.x,s.level,false)=="" and before==s.run.remaining,"首日可以慢慢学")

func filters() -> void:
	var s=night()
	var a:String=s.inv.add("spare_filter","bag",80,"备用滤芯")
	var b:String=s.inv.add("spare_filter","bag",90,"备用滤芯")
	check(a!="" and b!="" and Air.capacity(s)==165.,"两枚只预览一次加时")
	key(KEY_E)
	key(KEY_ESCAPE)
	check(s.inv.items.has(a) and s.inv.items.has(b),"取消出发不扣")
	s.flow.acknowledged=0
	check(s.enter("trail")!="" and s.inv.items.has(a) and s.inv.items.has(b),"不符合出发条件不扣")
	s.flow.acknowledged=s.day.day
	check(s.enter("trail")=="" and s.run.remaining==165. and Air.capacity(s)==165.,"装入一枚")
	check(not s.inv.items.has(a) and s.inv.items.has(b),"优先用低品质")
	s.run.tick(42.25,s.feet.x,s.level,false)
	Air.start(s)
	check(s.run.remaining==122.75 and s.inv.items.has(b) and s.enter("trail")!="","不能再次装填")
	var copy=clone(s)
	check(copy.inv.items.has(b) and not copy.inv.items.has(a),"读档不扣第二次")
	var data:Dictionary=s.dump()
	for field in ["air_capacity","time"]:
		var broken:=data.duplicate(true)
		broken.run.erase(field)
		reject(broken,"缺字段 "+field)
	for cap in [0.,104.,105.,106.,164.,166.,360.,450.,481.]:
		var broken:=data.duplicate(true)
		broken.run.air_capacity=cap
		reject(broken,"异常容量 "+str(cap))
	for air in [0.,165.1,-1.]:
		var broken:=data.duplicate(true)
		broken.run.time=air
		reject(broken,"异常余量 "+str(air))
	check(copy.run.tick(500.,copy.feet.x,copy.level,true)=="failed" and copy.run.remaining==0.,"长帧到零只触发一次")
	check("滤罐" in copy.finish(true) and not copy.harbor.last_return.success and copy.inv.items.has(b),"余量为零时确认回店仍是撤回")
	check(copy.finish(false)=="" and copy.day.hour==22 and not Air.active(copy),"只结算一次")
	clone(copy)

func timing() -> void:
	var s=night()
	check(Air.cost(s,1.,Air.Locomotion.RUN,true)==0.,"店内无额外消耗")
	check(s.enter("trail")=="","计时出发")
	check(Air.cost(s,1.,Air.Locomotion.SPRINT,false)==1. and Air.cost(s,1.,Air.Locomotion.WALK,true)==1.,"静止和步行按实际秒数")
	check(Air.cost(s,1.,Air.Locomotion.RUN,true)==1.35 and Air.cost(s,1.,Air.Locomotion.SPRINT,true)==1.65,"跑步与冲刺消耗不同")
	for hz in [30,60,144]:
		var hold:=Session.Run.new()
		hold.air_capacity=Air.BASE
		hold.remaining=Air.BASE
		for mode in [Air.Locomotion.WALK,Air.Locomotion.RUN,Air.Locomotion.SPRINT]:
			for frame in hz*10: hold.breathe(Air.cost(s,1./hz,mode,true))
		check(hold.remaining==65.,"走、跑、冲刺各十秒，帧率不改变消耗 "+str(hz))
		for seconds in [Air.BASE,Air.BASE+Air.BONUS]:
			var trip:=Session.Run.new()
			trip.air_capacity=seconds
			trip.remaining=seconds
			for frame in (int(seconds)-19)*hz: trip.breathe(1./hz)
			check(trip.remaining==19.,"剩余整秒无浮点尾差 "+str(hz))
			for frame in 19*hz-1: trip.breathe(1./hz)
			check(trip.remaining>0. and trip.breathe(1./hz) and trip.remaining==0.,"恰好用完最后一帧 "+str(hz))

func pace() -> void:
	var s=night()
	key(KEY_E)
	key(KEY_E)
	settle()
	# 按方向键走完一段，再切换跑步和冲刺。实测游戏步进，防止只更新预览或重扣一次。
	for mode in [Air.Locomotion.WALK,Air.Locomotion.RUN,Air.Locomotion.SPRINT]:
		g.step(1./60.,1,mode)
		var air:float=s.run.remaining
		var x:float=s.feet.x
		for frame in 60: g.step(1./60.,1,mode)
		check(s.feet.x>x and is_equal_approx(air-s.run.remaining,[1.,1.35,1.65][mode]),"实际移动耗气 "+str(mode))
	var left:float=s.run.remaining
	g.step(.5,0,Air.Locomotion.SPRINT)
	check(is_equal_approx(left-s.run.remaining,.5),"松开方向键立即恢复平常耗气")
	g.world.quiet=true
	left=s.run.remaining
	for frame in 60: g.step(1./60.,-1,Air.Locomotion.SPRINT)
	check(is_equal_approx(left-s.run.remaining,1.),"潜行时按冲刺也不会多扣")
	g.world.quiet=false
	clone(s)

func walk() -> void:
	var s=night()
	var mine:String=s.inv.add("cloth","bag",79,"店中旧布")
	var capacity:=Air.capacity(s)
	key(KEY_E)
	key(KEY_E)
	check(Air.active(s) and capacity==105. and s.run.remaining==105.,"基础滤罐免费")
	settle(8)
	check(g.world.transitioning() and s.run.remaining==105.,"过场不耗")
	settle(30)
	var air:float=s.run.remaining
	g.step(1.)
	check(is_equal_approx(s.run.remaining,air-1.),"待在原地也消耗")
	# 门口拉把手仍在街上。即使轻点后未松开，也不能靠门口停住滤罐。
	key(KEY_E)
	air=s.run.remaining
	check(not g.panel.visible and s.away() and g.grip.focus_id=="exit","不弹离开确认")
	g.step(.25)
	key(KEY_ESCAPE)
	check(is_equal_approx(s.run.remaining,air-.25) and s.away() and not g.paused and not g.panel.visible,"松手退回街上，原地照常耗气")
	for code in [KEY_TAB,KEY_P,KEY_F1]:
		key(code)
		air=s.run.remaining
		check(g.panel.visible,"打开面板 "+OS.get_keycode_string(code))
		g.step(1.)
		key(KEY_ESCAPE)
		check(s.run.remaining==air and s.away(),"面板阅读不消耗")
	g.focus_lost=true
	g.step(1.)
	g.focus_lost=false
	check(s.run.remaining==air,"失焦不扣")
	check(s.flow.sleep_error(s)!="" and s.enter("trail")!="","途中不能结算睡眠或重开")
	key(KEY_T)
	check(not g.panel.visible and s.away(),"原地就寝快捷键无效")
	approach("street_contact_R")
	air=s.run.remaining
	g.step(2.)
	check(s.run.remaining==air and g.panel.page=="street_talk","街头交谈不扣")
	press("street_accept")
	cross_edge(1,"laundry")
	air=s.run.remaining
	check(air<Air.BASE,"巷里沿用出门时的滤罐")
	approach("path_site")
	check(s.harbor.area=="apartment" and s.run.remaining<=air,"进楼不补气")
	s.level=1
	s.feet=Vector2(s.harbor.BACK_DOORS.apartment,615)
	g._sync(true)
	g._crossing("to_street")
	check(s.harbor.area=="street" and s.run.remaining<=air,"回街不补气")
	settle(48)
	var box:String=s.harbor.trail.current().bin
	var item:String=s.inv.list_at(box)[0].id
	check(s.inv.move(item,"bag")=="","拿取现场物资")
	pick("laundry","story_coat")
	key(KEY_M)
	air=s.run.remaining
	g.step(3.)
	check(g.panel.page=="night" and g.panel.arg=="papers" and s.run.remaining==air,"翻看旧纸图时不扣")
	key(KEY_ESCAPE)
	air=s.run.remaining
	key(KEY_W)
	settle(240)
	check(s.level==2 and s.run.remaining<air,"楼梯行走消耗")
	clone(s)
	s.run.remaining=.25
	key(KEY_TAB)
	g.step(2.)
	check(s.away() and s.run.remaining==.25,"背包内不超时")
	key(KEY_ESCAPE)
	g.step(.26,-1)
	check(not s.away() and s.day.raid=="returned" and s.day.hour==22 and s.run.remaining==0.,"超时回店")
	check(s.inv.items[mine].loc=="bag" and s.inv.items[item].loc==box and s.harbor.last_return.count==0,"自带品留在包内，本趟货物回原箱")
	check(s.flow.counter_book.arrivals.is_empty() and "滤罐" in g.notice.text and "滤罐" in s.day.log.back(),"不入账，说明原因")
	check(s.enter("trail")!="","今夜不能重开")
	clone(s)

func stations() -> void:
	var s=night()
	check(s.enter("trail")=="","出发去站台")
	var t=s.harbor.trail
	t.arrive("laundry")
	t.arrive("pump")
	s.run.tick(17.,s.feet.x,1,true)
	Roads.enter(s,0,true)
	g._sync(true)
	check(s.run.remaining==Air.BASE-17.,"到长街不补气")
	for i in 500:
		g.step(1./60.,1)
		if t.road.index==Roads.PLATFORM: break
	check(t.road.index==Roads.PLATFORM,"亲自走到站台")
	var air:float=s.run.remaining
	var copy=clone(s)
	check(copy.harbor.trail.road==t.road and air<Air.BASE-17.,"跨街区和续玩不补气")
	approach("road_stop")
	check(s.away() and g.panel.arg=="station","等车时仍在街上")
	press("board_home")
	check(not s.away() and s.harbor.last_return.success and s.run.remaining<air,"站台成功回店")
	check(not t.platform.is_empty() and s.run.air_capacity==0.,"结算后不再有活动滤罐")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	opening()
	filters()
	timing()
	pace()
	walk()
	stations()
	g.queue_free()
	await create_timer(.3).timeout
	print("Night air ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<60))
