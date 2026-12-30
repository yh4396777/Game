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

func shown(words:String)->bool:
	for node in g.panel.card.get_children():
		if node is Label and words in node.text: return true
	return false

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
	s.flow.flags.sale_days=1
	s.market.flags.shop_rank=1
	s.day.cash=100
	s.level=1
	s.feet=Vector2(624,615)
	fresh(2)
	var cup:String=s.inv.add("cup","shelf",50,"开店")
	var cloth:String=s.inv.add("cloth","bag",62,"夜探")
	g._sync(true)
	await process_frame
	for section in ["coast","local_trade"]:
		var incomplete:Dictionary=s.dump()
		incomplete.erase(section)
		check(not Session.new().restore(incomplete),"不能补造缺失的账册 "+section)
	key(KEY_P)
	hit("page/shop_rank")
	check(not g.panel._choices.any(func(b):return b.get_meta("intent","")=="coast"),"店铺页只说运单在哪里")
	g.command("coast")
	check(g.panel.page=="shop_rank" and g.world.goal=="","旧手机直达无效")
	check(preload("res://tests/shop_gesture.gd").open_book(g,KEY_V),"从柜台翻开样单")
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
	s.inv.items[cup].personal=true
	hit("voyage/deal:L")
	check(s.inv.items.has(cup) and s.local_trade.remaining(s)==1,"确认后新增自留，不交货也不扣送样次数")
	s.inv.items[cup].order_tags=["sample"]
	hit("voyage/sample:L")
	hit("voyage/send:L:"+cup)
	check(shown("清除订单标记") and not shown("还差") and shown("自留") and root.gui_get_focus_owner().get_meta("intent","")=="back","送样取消标记但无实际缺口")
	await shot("sample-warning")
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
	check(g.panel.page=="counter_stock" and g.world.nearby()=="till","放下运单回到理货台")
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
	check(preload("res://tests/shop_gesture.gd").open_book(g,KEY_V),"翻开实际柜面运单")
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
	check(preload("res://tests/shop_gesture.gd").open_book(g,KEY_V),"翻开实际柜面运单")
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
	for k in ids: s.inv.items[ids[k]].cost=25
	s.inv.items[ids.T].material="glass"
	check(s.trade.hold(s.inv,ids.R,"bar")=="","备一份熟客留货")
	s.inv.items[ids.R].personal=true
	s.inv.items[ids.R].order_tags=["shipment"]
	check(preload("res://tests/shop_gesture.gd").open_book(g,KEY_V),"翻开实际柜面运单")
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
	hit("voyage/cargo")
	check(shown("葡萄酒　取消给酒吧老板的留货") and shown("清除订单标记") and not shown("订单需另备货") and shown("和自留") and shown("扣运费后"),"大字运单列出留货和实际回款")
	check(shown("预计 3 天送完") and shown("签收") and not shown("日到") and not shown("已收款"),"按潮序只估一趟航时，不预报每一次靠港")
	hit("voyage/account")
	check(shown("货品成本 75 G"),"工坊货显示成本")
	await shot("account-large")
	key(KEY_ESCAPE)
	check(g.panel.card.get_meta("own_surface",false) and not shown("货品成本") and not shown("运费 45"),"单据收起明细后价格和运费不重复")
	for k in code:
		check(shown(c.PORTS[k].name) and shown(s.inv.info(s.inv.items[ids[k]].kind).name),"货名对应目的港 "+k)
	check(root.gui_get_focus_owner().get_meta("intent","")=="back","核价返回默认仍停在重选")
	await shot("manifest-large")
	s.trade.hold(s.inv,ids.R,"")
	hit("voyage/sign")
	check(s.inv.items.has(ids.R) and not c.voyage and s.day.cash==4000,"报价后熟客留货变化，重新核对才可发船")
	check(g.panel.arg=="load:R:0" and shown("葡萄酒") and shown("其余 2 件") and not g.notice.visible,"过期运单保留有效两件，定位到苇湾")
	await shot("repick-large")
	s.inv.items[ids.R].erase("personal")
	s.inv.items[ids.R].erase("order_tags")
	s.inv.items[ids.T].erase("material")
	hit("voyage/pick:R:"+ids.R)
	check(c.route(g.panel.get_meta("voyage_draft"))==code,"补上后保留原航序")
	g.panel.large_type=false
	preload("res://ui/theme.gd").large=false
	g.show_page("coast","sea")
	for button in g.panel._choices:
		if button.get_meta("intent","")=="voyage/cargo": button.grab_focus()
	key(KEY_ENTER)
	check(g.panel.arg=="cargo","键盘核对")
	hit("voyage/account")
	check(shown("进价 75 G") and shown("扣运费后"),"采购进价与回款区分")
	key(KEY_ESCAPE)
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
	check(shown("船家预计明天到") and shown("还剩 3 件") and not shown(c.PORTS[code[1]].name) and not shown(c.PORTS[code[2]].name),"首次在途只看首港，不列未走航段")
	check(not shown("已收货款") and not c.voyage.rows[0].has("received"),"首港未到时没有到账记录")
	await shot("first-leg")
	var invalid:Dictionary=s.dump()
	invalid.coast.voyage.rows[1].uid=ids[code[0]]
	check(not Session.new().restore(invalid),"重复货号")
	for field in ["signed","cost","purchased"]:
		var incomplete:Dictionary=s.dump()
		incomplete.coast.voyage.rows[0].erase(field)
		check(not Session.new().restore(incomplete),"在途运单缺项 "+field)
	var early:Dictionary=s.dump()
	early.coast.voyage.rows[0].received=early.coast.voyage.rows[0].signed
	check(not Session.new().restore(early),"未签收的货款不能提前入账")
	var unpriced:Dictionary=s.dump()
	unpriced.coast.voyage.rows[0].erase("cost")
	unpriced.coast.voyage.rows[0].erase("purchased")
	var pending=Session.new()
	check(pending.restore(unpriced) and pending.coast.costs(pending.coast.voyage.rows).is_empty(),"未记录进价的货物不推算整单利润")
	snapshot("depart")
	g.panel.clear()
	for i in 3:
		advance()
		var received:int=s.day.cash
		c.morning(s)
		check(s.day.cash==received,"早晨防重")
		if i==0:
			var signed:Dictionary=c.voyage.rows[0]
			var posted:Array=s.day.receipts.filter(func(line):return line.kind==signed.kind and line.category=="尾款")
			check(posted.size()==1 and signed.received==posted[0].amount and signed.received==signed.signed,"首港实收按入账凭据落档")
			g.show_page("coast","sea")
			check(shown("还剩 2 件") and shown("已签收") and not shown(c.PORTS[code[2]].name) and not shown("日到") and not shown("待收"),"签收后只列当前航段与实收")
			check(shown("已签收") and not shown("已收货款") and shown(preload("res://ui/theme.gd").money(signed.received,true)),"签收后按凭据展示实际金额")
			for field in ["signed","received"]:
				var incomplete:Dictionary=s.dump()
				incomplete.coast.voyage.rows[0].erase(field)
				check(not Session.new().restore(incomplete),"已签收运单缺项 "+field)
			var mismatch:Dictionary=s.dump()
			mismatch.coast.voyage.rows[0].received+=1
			check(not Session.new().restore(mismatch),"签收实收金额须吻合")
			await shot("sailing")
			g.panel.large_type=true
			preload("res://ui/theme.gd").large=true
			g.show_page("coast","sea")
			await shot("sailing-large")
			g.panel.large_type=false
			preload("res://ui/theme.gd").large=false
			g.panel.clear()
		snapshot("arrival"+str(i))
	check(c.trips==1 and c.best==expected and c.pennants==[code] and c.receipt.won,"得旗")
	check(c.receipt.cost==75 and c.receipt.value==expected and c.receipt.purchased,"返港成本延续，实际款不重复扣费")
	for field in ["cost","purchased"]:
		var incomplete:Dictionary=s.dump()
		incomplete.coast.receipt.erase(field)
		check(not Session.new().restore(incomplete),"返港收据成本与采购标记成对保存 "+field)
	check("小满" not in c.letter(s) and "录音" not in c.letter(s),"未相识不能假定录音")
	s.trade.clues["met:foley"]=s.day.day
	check("小满" in c.letter(s) and "录音" not in c.letter(s),"见过小满但没录过音")
	s.foley.delivered=s.day.day
	check("录音" in c.letter(s),"交过母带后提及录音")
	s.foley.delivered=0
	s.trade.clues.erase("met:foley")
	check(s.trade.queue.any(func(v): return v.id.begins_with("coast_")) and s.trade.total<=10,"来客名额")
	check(preload("res://tests/shop_gesture.gd").open_book(g,KEY_V),"翻开实际柜面运单")
	await shot("return")
	hit("voyage/claim:L")
	check(s.inv.count_kind("electronic")==1,"回程礼物")
	hit("voyage/charter:mail")
	check(not shown("老梁"),"签船籍不预设团聚")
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
		if c.receipt.won and c.pennants.size()==6:
			check("老梁" not in c.letter(s),"未团聚的六旗")
			s.market.flags.reunion=true
			check("老梁" in c.letter(s),"团聚后老梁送船模")
			s.market.flags.erase("reunion")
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
