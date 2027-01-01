extends SceneTree
## 从同一份手记核对认人、交货与夜路上的反应。所有会话只活在内存。
const Session=preload("res://core/session.gd")
const Journal=preload("res://story/journal.gd")
const Contacts=preload("res://shop/street_contacts.gd")
const Coast=preload("res://shop/coastal.gd")
const Supplies=preload("res://shop/supplies.gd")
const Goods=preload("res://pack/consumables.gd")
const TrailRun=preload("res://raid/trail_run.gd")
const SHOP:="临街的小店"
const POST:="守夜的人"
var checks:=0
var errors:=0

func _initialize() -> void:
	_local()
	_water()
	_sea()
	_doors()
	_people()
	_roads()
	print("West Lane story ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<60))

func check(ok:bool,line:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(line)

func _shop():
	var s=Session.new()
	s.new_game(11)
	s.flow.stage="trading"
	s.flow.flags.sign=true
	s.flow.rank=2
	s.market.flags.shop_rank=2
	s.trade.queue.clear()
	s.day.cash=800
	s.day.day=4
	s.day.shop="closed"
	s.day.hour=18
	s.inv.opening_kit=false
	s.flow.acknowledged=s.day.day
	s.level=1
	s.feet=Vector2(305,615)
	return s

func _read(s,title:=SHOP) -> String:
	var rows:=Journal.new().collect(s).filter(func(row):return row.title==title)
	if rows.size()>1: check(false,"同一件事写了两页 "+title)
	return rows[0].body if rows else ""

func _send(s,uid:String) -> void:
	var a=s.local_trade
	var t=s.trade
	s.feet=Vector2(524,615)
	s.level=1
	s.day.hour=8
	s.day.shop="fresh"
	s.market.morning(s)
	t.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	t.queue.clear()
	t.total=0
	t.vendor=false
	preload("res://shop/walk_ins.gd")._neighbours(s)
	if not t.queue:
		check(false,"邮差来店")
		return
	check(t.open(s.day,s.market.orders)=="" and t.start_service()=="","按营业牌接待")
	t.greet(s)
	var q:int=a.quote(s,"R",s.inv.items[uid])
	var cash:int=s.day.cash
	check(t.sell_group(s,[uid],{uid:t.snapshot(s.inv,uid)})=="" and not s.inv.items.has(uid) and s.day.cash==cash+q,"邮差在柜台取走原件，当面收钱")
	s.day.shop="closed"
	s.day.hour=18

func _local() -> void:
	var s=_shop()
	var t=s.harbor.trail
	for candidate in 100:
		if "cloth" in t.cargo(t.LAUNDRY_BOX,s.day.day,candidate):
			s.draw_seed=candidate
			break
	var start:=_read(s)
	check("西巷九号" in start and "楼下原来空着" in start and "上城" not in start and "雨巷邮局" not in start and _read(s,POST)=="","没见到的人和没走过的街不出现")
	check(s.enter("trail")=="" and "雨巷邮局" not in _read(s),"出门不等于问过邮局")
	s.feet.x=Contacts.SPOTS.R
	check(Contacts.accept(s,"R") and "雨巷邮局" in _read(s) and "晾衣巷" not in _read(s),"当面说了店址才记下，尚不知货源")
	s.feet.x=t.gates().trail_laundry.x
	check(s.harbor.cross(s,"trail_laundry")=="" and t.at=="laundry","走到有旧料的木架")
	var cloth:Array=s.inv.list_at(t.LAUNDRY_BOX).filter(func(item):return item.kind=="cloth")
	check(not cloth.is_empty(),"地段的实物来自当晚货箱")
	if not cloth: return
	var uid:String=cloth.front().id
	check(s.inv.move(uid,"bag")=="" and "带回" not in _read(s),"尚在路上不能当作已入库")
	s.finish(true)
	var before:Dictionary=s.dump().duplicate(true)
	var line:=_read(s)
	check("晾衣巷" in line and s.inv.info("cloth").name in line and "等人上门" in line,"亲手带回来，和街坊的需求对上")
	check(_read(s)==line and s.dump()==before,"翻手记不触发买卖或承诺")
	s.inv.items[uid].personal=true
	check("晾衣巷" not in _read(s),"不劝卖自留的东西")
	s.inv.items[uid].personal=false
	_send(s,uid)
	check(s.local_trade.claimed.has("R") and s.inv.count_kind("umbrella")==1,"当面收回礼")
	check("下回" in _read(s) and "作保" not in _read(s),"同一天不劝再交，未认手艺不担保")
	for kind in ["cord","raincoat","raincoat"]:
		s.day.day+=1
		_send(s,s.inv.add(kind,"bag",76,"试样"))
		match s.local_trade.progress.R:
			2: check("知道咱们铺子" in _read(s) and s.market.partners.has("clerk"),"收货人已有来由")
			3: check("雨衣" in _read(s) and Coast.referral(s,"R")=="","要看实物，尚未作保")
			4: check("外港作保" in _read(s) and Coast.referral(s,"R")=="雨巷邮局" and "苇湾" not in _read(s),"真有作保，未发船不透露目的港")
	s.flow.rank=3
	check("后栈桥" in _read(s),"船修好后才写到栈桥，能到现场")

func _water() -> void:
	var s=_shop()
	s.flow.flags.port=true
	check("肯接单" in _read(s) and "钱先付了" not in _read(s),"通了电话不等于下单")
	check(Supplies.checkout(s,["water","wire"],s.flow.supply_serial)=="","水和铜线拼成一箱")
	check("2 天后" in _read(s) and "配送箱" not in _read(s),"预付按真实合箱时长，不虚报到货")
	s.feet.x=Supplies.DELIVERY_X
	var parcel:Dictionary=s.flow.deliveries[0]
	check(Supplies.collect(s,parcel.uid)!="" and "钱先付了" in _read(s),"早到领不出")
	s.day.day=parcel.eta
	check("一楼配送箱" in _read(s) and "到手" not in _read(s),"到楼下不等于进柜")
	check(Supplies.collect(s,parcel.uid)=="" and "自己测过" in _read(s),"到手了，水质还没测过")
	var uid:String=s.inv.owned().filter(func(i): return i.kind=="water" and i.origin.begins_with("港口配送"))[0].id
	s.day.shop="fresh"
	s.day.hour=8
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	var guest:Dictionary=preload("res://shop/walk_ins.gd")._buyer(s,"keeper","water")
	s.trade.queue=[guest]
	s.trade.buyers=1
	s.trade.total=1
	check(s.trade.open(s.day,s.market.orders)=="" and s.trade.start_service()=="","开张待客")
	s.trade.greet(s)
	check(guest.name not in _read(s),"有人上门还不算卖出")
	check(s.trade.sell_group(s,[uid])!="" and guest.name not in _read(s),"没测的水卖不出去")
	var instrument:String=s.inv.add("tester_basic","bag",60,"自用")
	var cell:String=s.inv.add("test_cell","bag",60,"自用")
	check(Goods.replace_cell(s.inv,s.inv.items[instrument],s.inv.items[cell])=="","装入检测电池")
	check(Goods.test_portable(s.inv,s.inv.items[uid],s.inv.items[instrument])=="" and "能喝" in _read(s),"检出饮用级才记可卖")
	var err:String=s.trade.sell_group(s,[uid])
	check(err=="" and guest.name in _read(s) and "买走" in _read(s),"柜台真实成交后才记下买水的人 "+err)
	s.day.day+=1
	check("今天" not in _read(s),"不把上次交易当成今天")

func _sea() -> void:
	var s=_shop()
	var c=s.coast
	s.flow.rank=7
	var goods:={"R":"grain","L":"cell","T":"chime"}
	for n in 6:
		while Coast.tide(s,s.day.day) in c.pennants: s.day.day+=1
		var code:=Coast.tide(s,s.day.day)
		s.feet=Vector2(1497,615)
		for port in code:
			var uid:String=s.inv.add(goods[port],"bag",85,"试航")
			c.foot=c.BOARD
			check(c.land(s,c.landing,port),"靠泊 "+port)
			if not c.voyage:
				var pending:=_read(s)
				check(Coast.PORTS[code[0]].name in pending and Coast.PORTS[code[1]].name not in pending and "到手" not in pending,"只记当前港口，不预告结果")
			c.foot=c.MEET
			check(c.sell(s,c.offer(s,uid))=="","交货 "+port)
			var one:=_read(s)
			check(Coast.PORTS[port].buyer in one and "到手" in one,"老雷只记发生过的买卖")
		c.foot=c.BOARD
		check(c.land(s,c.landing,"") and c.receipt.won and "回程只捎" not in _read(s),"亲自返港挂旗，不遥领")
		if n==0:
			check("长差" in _read(s) and c.charter(s,"mail")!="","有旗但不在现场，不能接差")
			check(c.land(s,"","R"),"再去苇湾")
			c.foot=c.WORK
			check(c.charter(s,"mail")=="","上岸拿起邮袋才接下邮路")
			c.foot=c.BOARD
			check(c.land(s,"R",""),"邮船回家")
		if n<5: check("捎信" in _read(s) and "挂满" not in _read(s),"沿用选定的邮路")
	check("六面旗" in _read(s) and "西巷写上货单" in _read(s),"六条潮序跑完才收束")

func _visit(s,id:String,x:=820) -> void:
	s.harbor.trail.arrive(id)
	s.level=TrailRun.Layout.base(id)
	s.feet=Vector2(x,765-150*s.level)
	TrailRun._land(s)

func _doors() -> void:
	for how in ["pipe","smash"]:
		var s=_shop()
		check(s.enter("trail")=="","出门 "+how)
		_visit(s,"laundry")
		check("水管" in _read(s,POST) and "泵房" not in _read(s,POST),"现场能看见绕行路，尚不知门后是什么")
		var gate:="bypass_pipe" if how=="pipe" else "trail_pump"
		var route:Dictionary=TrailRun.Access.routes(s)[gate]
		s.level=route.level
		s.feet=Vector2(route.x,765-150*s.level)
		TrailRun.cross(s,gate,how)
		check(s.harbor.trail.at=="pump" and s.run.patrols.size()==1,"过门仍然有人值班")
		if s.run.patrols:
			check(s.run.patrols[0].peaceful==(how=="pipe") and ("撞坏了" in _read(s,POST))==(how=="smash"),"撞坏门才敌对 "+how)

func _people() -> void:
	var s=_shop()
	var t=s.harbor.trail
	check(s.enter("trail")=="","出门查证")
	_visit(s,"drydock")
	check(s.run.patrols.size()==1 and "不认得" in _read(s,POST),"陌生人会被拦")
	s.trade._remember({"id":"dockworker","kind":"meal","outcome":"sold"},3)
	_visit(s,"drydock")
	check(not s.run.patrols and "港口工人" in _read(s,POST),"卖了口粮，放行")
	_visit(s,"mill_watch")
	check(_read(s,POST)=="" and not s.run.patrols,"初到不泄露工牌")
	_visit(s,"mill_evidence")
	check("工牌" in t.Cases.use(s,"case_read",true),"读到工单")
	_visit(s,"mill_watch")
	check(s.run.patrols.size()==1 and "拆机队" in _read(s,POST) and "工程师" not in _read(s,POST),"怀疑工牌外泄才拦人")
	s.trade._remember({"id":"engineer","kind":"receiver","outcome":"skipped","heard":true},3)
	check("退休工程师" in _read(s,POST) and t.People.hostile(s),"见过不等于肯说情")
	s.trade._remember({"id":"engineer","kind":"receiver","outcome":"sold"},4)
	_visit(s,"mill_watch",658)
	check(not s.run.patrols and "他说" not in _read(s,POST),"成交免战，没交谈不转述")
	check("拆机队" in t.People.talk(s) and "他说" in _read(s,POST),"亲口说过才引用")
	_visit(s,"salon_watch")
	check(not s.run.patrols and "名单" not in _read(s,POST),"初见侍者不揭底")
	t.cases.salon=7
	_visit(s,"salon_watch")
	check(s.run.patrols.size()==1 and "收债人" in _read(s,POST) and "管家" not in _read(s,POST),"有名单，没接单")
	s.market.orders["city-club-7"]={"kind":"glass_ship","qty":1,"min_q":1}
	_visit(s,"salon_watch")
	check(not s.run.patrols and "玻璃船" in _read(s,POST) and "员工门" not in _read(s,POST),"在办的玻璃船单子能放行")
	s.market.orders.clear()
	_visit(s,"salon_watch")
	check(t.People.hostile(s) and "玻璃船" not in _read(s,POST),"订单结束不再借名过路")

func _roads() -> void:
	var s=_shop()
	var t=s.harbor.trail
	check(s.enter("trail")=="","走旧街")
	var count:=0
	for line in t.Roads.LINKS.size():
		t.arrive(t.Roads.LINKS[line][0])
		t.Roads.enter(s,line,true)
		check(_read(s,POST)=="","普通路口没有凭空冒出来的巡逻")
		for index in t.Roads.COUNT:
			if not t.People.road_watch(s,line,index): continue
			count+=1
			t.road.index=index
			s.level=TrailRun.Decks.street(s)
			t.Roads._arrive(s)
			var entry:=_read(s,POST)
			var guard:Dictionary=s.run.patrols[0]
			check(s.harbor.title() in entry and ("我走我的路" in entry)==guard.peaceful,"值夜和拦路分开 "+s.harbor.title())
			if not guard.peaceful:
				var deck:Dictionary=TrailRun.Decks.profile(t.road,index)
				check(("上头" if deck.offset>0 else "底下") in entry and "能绕" in entry,"夹层方向来自实景")
				s.level+=deck.offset
				check(TrailRun.Decks.valid(s) and "错开" in _read(s,POST),"已经换层不再指回街面")
				s.level-=deck.offset
			guard.gone=true
			check(_read(s,POST)=="","巡街的人已走，不说他还拦路")
	check(count==26,"五条街上全部值守位置")
	var site:Dictionary=TrailRun.Yards.SITES.keel
	t.road={"line":site.line,"index":site.stop*t.Roads.SPAN+site.watch}
	s.level=TrailRun.Decks.street(s)
	s.harbor.patrols.clear()
	t.yards.keel=site.work.size()
	t.Roads._arrive(s)
	check(_read(s,POST)=="","正常摘钩不用跟人动手")
	t.breaches.keel=true
	t.Roads._arrive(s)
	check("弄断" in _read(s,POST) and not s.run.patrols[0].peaceful,"破坏卡扣才惹人来查")
