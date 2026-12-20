extends SceneTree
const Game=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Save=preload("res://core/save_store.gd")
const Device=preload("res://shop/device.gd")
var errors:=0
var checks:=0
var g
var s
var live:=false

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		push_error(msg)
		errors+=1

func shot(name:String)->void:
	var leak:=preload("res://tests/visible_copy.gd").leak(g.panel)
	check(leak.is_empty(),name+" 暴露内部编号 "+leak)
	if not live: return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+name+".png")

func key(code:Key)->void:
	for state in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=state
		root.push_input(e,true)

func hit(cmd:String)->void:
	for b in g.panel._choices:
		if b.get_meta("intent","")==cmd and b.is_visible_in_tree() and not b.disabled:
			for state in [true,false]:
				var e:=InputEventMouseButton.new()
				e.button_index=MOUSE_BUTTON_LEFT
				e.pressed=state
				e.position=b.get_global_rect().get_center()
				e.global_position=e.position
				root.push_input(e,true)
			return
	check(false,"button "+cmd+" in "+g.panel.page+" "+g.panel.arg)

func snapshot(msg:String)->void:
	var store=Save.new("coast_"+str(Time.get_ticks_usec()))
	var data:Dictionary=g._snapshot()
	check(store.save(data),"save "+msg)
	var clone=Session.new()
	check(clone.restore(store.load_latest()),"load "+msg)
	check(clone.day.cash==s.day.cash and clone.coast.dump()==s.coast.dump() and clone.local_trade.dump()==s.local_trade.dump(),"identity "+msg)

func fresh(date:int)->void:
	s.day.day=date
	s.day.hour=7
	s.day.shop="fresh"
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.bench.morning(s)
	s.neighbours.morning(s)

func advance()->void:
	s.day.shop="closed"
	s.day.hour=19
	s.flow.acknowledged=s.day.day
	for kind in ["meal","water"]:
		if s.inv.count_kind(kind)==0: s.inv.add(kind,"kitchen",48,"店内")
	s.body.consume(100,1500)
	check(s.close_day()=="","真实跨日")

func run()->void:
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	s=g.s
	g.panel.quiet_motion=true
	g.panel.instant=true
	s.flow.stage="trading"
	s.flow.rank=1
	s.market.flags.shop_rank=1
	s.day.cash=100
	s.level=1
	s.feet=Vector2(624,615)
	fresh(2)
	var cup:String=s.inv.add("cup","shelf",50,"开店")
	var cloth:String=s.inv.add("cloth","bag",62,"夜探")
	g._sync(true)
	await process_frame
	var old:Dictionary=s.dump()
	old.erase("coast")
	old.erase("local_trade")
	check(Session.new().restore(old),"老店升级")
	key(KEY_P)
	hit("page/shop_rank")
	hit("coast")
	check(g.panel.page=="coast" and g.panel.arg=="local","Lv1 entry")
	check(not g.panel._choices.any(func(b):return b.get_meta("intent","") in ["voyage/sea","voyage/flags"]),"一级店只展示街坊")
	await shot("local")
	hit("voyage/sample:L")
	await shot("sample-list")
	hit("voyage/send:L:"+cup)
	await shot("send-cup")
	key(KEY_ESCAPE)
	check(s.inv.items.has(cup) and g.panel.arg=="sample:L:0","撤销送样")
	hit("voyage/send:L:"+cup)
	hit("voyage/deal:L")
	var money:int=s.day.cash
	g.command("voyage/deal:L")
	check(money>100 and s.day.cash==money and not s.inv.items.has(cup),"送样只一次")
	hit("voyage/gift:L")
	g.command("voyage/gift:L")
	check(s.inv.count_kind("scrap_radio")==1,"试样只领一次")
	check(s.local_trade.handover(s,"R",cloth,2,1)!="" and s.inv.items.has(cloth),"每日上限")
	snapshot("1")
	var diner=Session.new()
	check(diner.restore(s.dump()),"打烊转入食堂")
	diner.day.shop="closed"
	diner.flow.acknowledged=2
	check(diner.local_trade.supper(diner,false)==38,"缺餐缺水真实报价")
	var cash:int=diner.day.cash
	check(diner.close_day(false,10)!="" and diner.day.cash==cash and diner.day.day==2,"过期餐费拒收")
	check(diner.close_day(false,38)!="" and diner.day.day==2 and diner.day.cash==cash,"不再自动购买晚餐")
	check(diner.close_day()=="" and diner.close_day()!="" and diner.day.cash==cash,"拒绝重复夜结")
	key(KEY_ESCAPE)
	check(g.panel.page=="shop_rank","返回手机")
	g.panel.clear()
	s.body.thirst=4500
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	var before_night:Dictionary=s.dump()
	g.show_page("sleep")
	check(root.gui_get_focus_owner().get_meta("intent","")=="back","入睡离港默认取消")
	await shot("sleep-risk")
	key(KEY_ESCAPE)
	check(s.body.thirst==4500 and s.day.day==2 and s.day.cash==money,"睡前预览不结算")
	var preview=Session.new()
	check(preview.restore(before_night) and preview.close_day()=="" and preview.ending.causes==["长期缺水"],"离港预警吻合结算")
	s.body.consume(100,1500)
	advance()
	s.day.cash=999
	s.market.misses.push_front({"id":"2:7","day":2,"name":"柯太","kind":"cloth","qty":1,"q":50,"need":1,"declined":0,"reason":"缺货"})
	g.show_page("shop_rank")
	hit("coast")
	check(not g.panel._choices.any(func(b):return b.get_meta("intent","")=="voyage/sample:M"),"旧缺货单不能变成补送入口")
	g.command("voyage/sample:M")
	check(g.panel.arg=="local" and s.local_trade.stock(s,"M").is_empty(),"旧缺货信息不可交易")
	hit("voyage/sample:R")
	hit("voyage/send:R:"+cloth)
	var offer:int=s.local_trade.quote(s,"R",s.inv.items[cloth])
	hit("voyage/deal:R")
	check(not s.inv.items.has(cloth) and s.day.cash==999+offer and not s.local_trade.missed(s),"普通街坊交易扣货并仅结算一次")
	snapshot("local")
	g.panel.clear()
	s.flow.rank=2
	g.show_page("shop_rank")
	hit("coast")
	hit("voyage/sample:L")
	hit("voyage/shop:L")
	check(g.panel.page=="cart" and g.panel.get_meta("cart")==["bulb"],"按缺料生成草稿")
	hit("add_cart/bulb")
	await shot("sourcing")
	hit("remove_cart/bulb")
	check(g.panel.get_meta("cart")==["bulb"] and s.day.cash==999+offer,"可调数量不扣款")
	hit("remove_cart/bulb")
	check(g.panel.get_meta("cart").is_empty(),"最后一件移除")
	g.panel.clear()
	s.flow.rank=7
	s.market.flags.shop_rank=7
	s.day.cash=4000
	var c=s.coast
	var ids:={}
	var goods:={"L":"lantern","T":"glass_ship","R":"wine"}
	for k in goods: ids[k]=s.inv.add(goods[k],"shelf",86,"自制")
	g.show_page("shop_rank")
	hit("coast")
	await shot("empty-ship")
	var code:String=c.tide(s,s.day.day)
	for k in code:
		hit("voyage/load:"+k+":0")
		hit("voyage/pick:"+k+":"+ids[k])
	await shot("route")
	hit("voyage/drop:"+code[2])
	check(g.panel.get_meta("voyage_draft").size()==2 and s.inv.items.has(ids[code[2]]),"卸货不丢货")
	hit("voyage/load:"+code[2]+":0")
	hit("voyage/pick:"+code[2]+":"+ids[code[2]])
	g.panel.large_type=true
	preload("res://ui/theme.gd").large=true
	g.show_page("coast","sea")
	await shot("route-large")
	s.facilities.expansions.roof=true
	g.show_page("coast","sea")
	hit("voyage/tide:1")
	await shot("tide-large")
	hit("voyage/tide:0")
	s.facilities.expansions.erase("roof")
	g.panel.large_type=false
	preload("res://ui/theme.gd").large=false
	g.show_page("coast","sea")
	for button in g.panel._choices:
		if button.get_meta("intent","")=="voyage/cargo": button.grab_focus()
	key(KEY_ENTER)
	check(g.panel.arg=="cargo","键盘核对")
	await shot("manifest")
	var b:=root.gui_get_focus_owner()
	check(b!=null and b.get_meta("intent","")=="back","不可撤回的运单默认聚焦改配")
	key(KEY_ESCAPE)
	check(s.inv.items.has(ids.L) and not c.voyage,"撤回运单")
	hit("voyage/cargo")
	s.day.cash=10
	hit("voyage/sign")
	check(c.voyage.is_empty() and s.inv.items.has(ids.L),"钱不够")
	s.day.cash=money+2600
	s.market.morning(s)
	var initial:int=s.day.cash
	hit("voyage/cargo")
	hit("voyage/sign")
	g.command("voyage/sign")
	check(c.voyage.size()>0 and s.day.cash==initial-45,"运费扣一次")
	if c.voyage.is_empty():
		quit(1)
		return
	var expected:int=c.net(s,c.voyage.rows,7)
	var invalid:Dictionary=s.dump()
	invalid.coast.voyage.rows[1].uid=ids[code[0]]
	check(not Session.new().restore(invalid),"重复货号")
	snapshot("depart")
	g.panel.clear()
	for i in 3:
		advance()
		var received:int=s.day.cash
		c.morning(s)
		check(s.day.cash==received,"早晨防重")
		if i==0:
			g.show_page("coast","sea")
			await shot("sailing")
			g.panel.clear()
		snapshot("arrival"+str(i))
	check(c.trips==1 and c.best==expected and c.pennants==[code] and c.receipt.won,"得旗")
	check(s.trade.queue.any(func(v): return v.id.begins_with("coast_")) and s.trade.total<=10,"来客名额")
	g.show_page("shop_rank")
	hit("coast")
	await shot("return")
	hit("voyage/claim:L")
	check(s.inv.count_kind("electronic")==1,"回程礼物")
	hit("voyage/charter:mail")
	key(KEY_ESCAPE)
	check(c.mode=="","撤销定籍")
	hit("voyage/charter:fair")
	hit("voyage/choose:fair")
	check(c.mode=="fair" and c.charter(s,"mail")!="","船籍")
	snapshot("fair")
	for rank in 8: check(c.capacity(rank)==[0,0,0,1,2,2,3,3][rank],"分级")
	hit("voyage/flags")
	g.panel.large_type=true
	preload("res://ui/theme.gd").large=true
	hit("voyage/flags:work")
	await shot("large")
	g.panel.clear()
	g.panel.large_type=false
	preload("res://ui/theme.gd").large=false
	for pass_no in 6:
		while c.tide(s,s.day.day) in c.pennants and c.pennants.size()<6: advance()
		var route:String=c.tide(s,s.day.day)
		var draft:=[]
		for k in route: draft.append({"port":k,"uid":s.inv.add(goods[k],"shelf",81,"自制")})
		var rows:Array=c.quote(s,draft)
		check(c.sail(s,draft,rows,s.day.day)=="","再次联运")
		for i in 3: advance()
		check(c.collect(s,"R",c.trips)=="","取回程货")
		check(c.collect(s,"R",c.trips)!="","防重")
	check(c.pennants.size()==6 and c.trips==7,"集齐六旗和继续经营")
	snapshot("full")
	g.show_page("coast","flags")
	await shot("six")
	g.panel.clear()
	print("Coastal ",checks," checks, ",errors," failed")
	g.queue_free()
	await process_frame
	await create_timer(.4).timeout
	quit(int(errors>0))
