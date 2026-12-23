extends "res://tests/phone_016.gd"
const Prices=preload("res://shop/street_prices.gd")
const Session=preload("res://core/session.gd")
const WalkIns=preload("res://shop/walk_ins.gd")
const Relative=preload("res://core/relative_time.gd")

func _round_trip(s):
	var next:=Session.new()
	check(next.restore(JSON.parse_string(JSON.stringify(s.dump()))),"跨存档保留货价与报价")
	return next

func _row(pack,action:String)->int:
	return pack._menu.find_custom(func(row):return row[0].begins_with("price/"+action+"/"))

func _press(pack,uid:String)->void:
	pack._center_on(uid)
	click(pack.get_global_transform()*pack._pointer,MOUSE_BUTTON_RIGHT)

func _exercise(s,uid:String)->void:
	g.show_page("pack","shelf")
	await process_frame
	var pack=g.panel.pack
	_press(pack,uid)
	check(pack._menu and _row(pack,"sale")==-1,"第一次成交后仍只整理货物")
	key(KEY_ESCAPE)
	s.flow.flags.sale_days=2
	_press(pack,uid)
	var index:=_row(pack,"sale")
	check(index>=0 and _row(pack,"select")>=0,"货架有现货才能就地调价")
	await shot("shelf-actions")
	key(KEY_ESCAPE)
	check(not s.flow.flags.has("placard"),"收起菜单不改价")
	_press(pack,uid)
	if index>=0: click(pack.get_global_transform()*(pack._menu_origin+Vector2(71,24+48*index)))
	check(Prices.active(s,s.day.day).get("mode")=="sale","鼠标挂九折牌")
	await shot("shelf-sign")
	pack._center_on(uid)
	key(KEY_MENU)
	index=_row(pack,"plain")
	check(index>=0,"键盘可摘牌")
	for i in maxi(0,index): key(KEY_DOWN)
	if index>=0: key(KEY_ENTER)
	check(not s.flow.flags.has("placard"),"键盘摘牌")
	pack._center_on(uid)
	key(KEY_MENU)
	s.inv.items[uid].personal=true
	index=_row(pack,"sale")
	for i in maxi(0,index): key(KEY_DOWN)
	if index>=0: key(KEY_ENTER)
	check(index>=0 and not s.flow.flags.has("placard"),"菜单开启后自留，旧操作失效")
	s.inv.items[uid].personal=false
	g.panel.clear()

func _supply(s,uid:String)->void:
	var day:int=s.day.day
	var guest:=WalkIns._buyer(s,"baker","apple")
	check(Prices.demand(s,day).is_empty(),"空店不会自动抬价")
	Prices.observe(s,guest)
	Prices.observe(s,WalkIns._buyer(s,"keeper","cup"))
	check(Prices.demand(s,day+1)=={"apple":6},"有货未成交与没货分开")
	Prices.sold(s,[s.inv.items[uid],s.inv.items[uid]])
	check(Prices.demand(s,day+1).cup==-3 and Prices.demand(s,day+3).apple==2 and Prices.demand(s,day+4).is_empty(),"价格回落和遗忘")
	check(Prices.sign(s,"sale",uid,day-1)!="","旧菜单不跨天生效")
	check(Prices.sign(s,"sale",uid,day)=="","挂牌")
	s.inv.items[uid].personal=true
	check(not Prices.can_tag(s,s.inv.items[uid]) and Prices.active(s,day).get("mode")=="sale","还有同款现货，保留同款九折")
	for item in s.inv.list_at("shelf"): s.inv.items[item.id].personal=true
	check(not Prices.active(s,day),"整批自留后不招客")
	for item in s.inv.list_at("shelf"): s.inv.items[item.id].personal=false
	var data:Dictionary=s.flow.dump()
	data.flags.turnover[0].miss.apple=-1
	check(not Session.new().flow.restore(data,s),"拒绝负数缺货")
	check(not Prices.valid_quote({"market_delta":{"cup":99}},s.inv._catalog),"拒绝越界涨幅")
	var live=_round_trip(s)
	check(Prices.active(live,day).get("mode")=="sale","营业前读档保留挂牌")
	var current:Dictionary=live.inv.items[uid]
	var plain:Dictionary=WalkIns._buyer(live,"porter","cup")
	var base:float=live.trade.price_for(live.inv,uid,plain)
	var event:Dictionary=plain.duplicate(true)
	event.story=true
	live.trade.queue=[plain,event]
	Prices.open(live)
	check(live.trade.price_for(live.inv,uid,plain)==roundf(base*.9) and live.trade.price_for(live.inv,uid,event)==base,"普通散客九折，约定不变")
	check(Prices.sign(live,"select",uid,day)=="","上架精选")
	Prices.open(live)
	check(Prices.multiplier(live.inv,current,"cup",plain)==1.15,"精选品质加价")
	current.q=40
	check(Prices.multiplier(live.inv,current,"cup",plain)==1. and not Prices.active(live,day),"普通同款不能冒充精选")
	s.prepare_counter()
	var visits:Array=s.trade.queue.duplicate(true)
	s.prepare_counter()
	check(s.trade.queue==visits,"重看开门牌不多招客")
	check(s.trade.open(s.day,s.market.orders)=="","开门")
	s.market.opened(s)
	check(Prices.sign(s,"plain",uid,day)!="","营业中不改已承诺的价")
	var reopened=_round_trip(s)
	check(reopened.trade.queue.size()==s.trade.queue.size(),"重载后没有翻倍的额外来客")
	for i in s.trade.queue.size():
		var saved:Dictionary=reopened.trade.queue[i]
		var before:Dictionary=s.trade.queue[i]
		check(saved.id==before.id and saved.kind==before.kind and saved.get("placard",{}).get("mode")==before.get("placard",{}).get("mode"),"来客和价牌保持一致")
		check(is_equal_approx(reopened.trade.price_for(reopened.inv,uid,saved),s.trade.price_for(s.inv,uid,before)),"重载后实际出价保持一致")

func run()->void:
	check(Relative.when(3,2)=="明天" and Relative.when(4,2)=="2 天后" and Relative.when(7,7)=="今天" and Relative.when(6,7)=="昨天","按当前日期重算")
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.quiet_motion=true
	await process_frame
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":1,"last_sale":2,"shelf":true,"till":true}
	s.flow.acknowledged=3
	s.day.day=4
	s.day.hour=8
	s.day.cash=400
	s.level=1
	s.feet=Vector2(509,615)
	s.inv.opening_kit=false
	s.market.flags.shop_rank=1
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	var uid:String=s.inv.add("cup","shelf",64,"旧街")
	for i in 4: s.inv.add("cup","shelf",50,"旧街")
	g._sync(true)
	await process_frame
	await _exercise(s,uid)
	_supply(s,uid)
	g.show_page("shop_rank")
	check(not on_screen("进销簿") and not on_screen("今日来客"),"手机不报未来客人和内部记账")
	await shot("shop-rank")
	g.panel.large_type=true
	s.day.shop="closed"
	s.trade.served=1
	s.flow.rank=3
	s.flow.flags.last_sale=4
	s.flow.flags.sale_days=3
	s.day.cash=352
	s.flow.close(s)
	g.show_page("report")
	check(on_screen("今日现金变化") and on_screen("苹果"),"打烊只报当日现金与未满足的实问")
	await shot("report-shortage")
	g.queue_free()
	await process_frame
	print("Shelf prices · ",checks," checks, ",errors," failed")
	quit(int(errors>0))
