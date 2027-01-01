extends "res://tests/phone_016.gd"
## 同一角色从空店到手作、首张图纸和批发报价。每步同时试按钮、旧命令与直接打开页面。
const Access=preload("res://ui/business_access.gd")
const Phone=preload("res://shop/terminal.gd")

func _blocked(page:String,arg:="")->void:
	var p=g.panel
	var before:=[p.page,p.arg,p.visible]
	g.show_page(page,arg)
	check(before==[p.page,p.arg,p.visible],"未解锁的页面 "+page+"/"+arg)

func _ignore(intent:String)->void:
	var p=g.panel
	var before:=[p.page,p.arg,p.visible,g.s.day.cash,g.s.inv.dump(),g.s.flow.flags.duplicate(true)]
	g.command(intent)
	check(before==[p.page,p.arg,p.visible,g.s.day.cash,g.s.inv.dump(),g.s.flow.flags],"旧指令不改页面、库存和现金 "+intent)

func _early(s)->void:
	for page in ["mobile","mail","local_stock","phone","supply","supply_log","cart","desk","management","shop_rank","facilities","build"]:
		_blocked(page)
	_blocked("market","counter")
	s.flow.stage="trading"
	s.flow.rank=1
	s.inv.opening_kit=false
	s.day.day=2
	s.day.hour=8
	s.day.cash=500
	s.level=1
	s.feet=Vector2(524,615)
	s.flow.flags={"mobile":true,"read_tip":true,"bag":true,"prints":true,"shelf":true,"till":true}
	g._sync(true)
	key(KEY_P)
	check(g.panel.page=="mobile" and Access.offered(g.panel,"page/local_stock"),"首次开门只进日用品")
	for cmd in ["desk/rack","build","market/offer","market/freight","page/management","page/supply","page/cart","page/delivery","page/sleep","page/shutter","page/retreat","page/supply_log","shop/shop","shop/expand","phone"]:
		_ignore(cmd)
	for page in ["phone","management","shop_rank","suppliers","supply_log","build","desk","delivery"]: _blocked(page)
	_blocked("facilities","fixed:till")
	_blocked("facilities","fill:till:upgrade")
	s.flow.flags.sale_days=1
	s.trade.clues.number=2
	g.show_page("mobile")
	hit("phone")
	for code in ["02","03","04","05","06"]:
		_blocked("phone",code)
		_ignore("phone/"+code)
	for k in [KEY_0,KEY_5,KEY_ENTER]: key(k)
	check(g.panel.arg=="" and on_screen("查无此号") and not Access.offered(g.panel,"market/freight"),"拨号也不能绕过货单")
	check(Phone.purchase(s,"01","meal",s.day.day)!="" and s.day.cash==500,"座机旧价不能购货")
	key(KEY_ESCAPE)
	s.day.day=3
	s.flow.acknowledged=2
	var thread:String=s.inv.add("cord","bag",66,"公寓衣柜")
	g._sync()
	g.show_page("mobile")
	hit("page/shop_rank")
	check(not on_screen("批量订货") and not on_screen("扩建"),"扩店报价没有未来功能表")
	await shot("shop-current")
	check(not Access.offered(g.panel,"page/management") and not Access.offered(g.panel,"desk/rack"),"店铺里不设第二个工位")
	_ignore("desk/rack")
	check(g.world.goal=="","旧手作命令不能代走")
	check(not Access.offered(g.panel,"build") and not Access.offered(g.panel,"shop/unlocked"),"带回棉绳没买过图纸")
	check(preload("res://tests/shop_gesture.gd").stand(g,"handbench"),"工位在二楼")
	key(KEY_E)
	check(g.panel.page=="desk","站在台灯前才开工")
	_blocked("desk","parts")
	_blocked("desk","stock:0:radio")
	_blocked("desk","make:0:flashlight")
	_ignore("desk_do/buy:radio")
	check(not Access.offered(g.panel,"desk/parts") and not on_screen("寄修"),"没有零件时不亮空盒")
	await shot("shop-craft")
	hit("desk/make")
	hit("desk/make:0:patch")
	hit("desk/stock:0:cloth")
	check(on_screen("斜纹布") and not on_screen("收音机"),"第一次缺布只看眼下所需")
	hit("desk_do/buy:cloth")
	check(s.inv.items.has(thread) and s.inv.count_kind("cloth")==1 and s.day.cash==495 and g.panel.arg=="rack","买布后回到工位")
	_ignore("desk_do/buy:cloth")
	key(KEY_ESCAPE)
	check(not g.panel.visible and g.world.nearby()=="handbench","回到手作台前")

func _shop(s)->void:
	s.flow.flags.sale_days=2
	for mode in ["normal","large","ink"]:
		g.panel.large_type=mode=="large"
		g.panel.deep_ink=mode=="ink"
		g.show_page("mobile")
		hit("page/shop_rank")
		await shot("rank-"+mode)
		check(not Access.offered(g.panel,"page/management") and Access.offered(g.panel,"shop/shop"),"店铺直接翻图纸")
		hit("shop/shop")
		check(on_screen("雨水收集器") and not on_screen("建筑扩建") and not on_screen("工业净水设备"),"一级商城只看能买的设备")
		await shot("shop-blueprints-"+mode)
		for arg in ["expand","furniture","owned","stored","pending","product:sofa","quote:yard","plan:purifier","plan:tailor","fill:till:clean","auto:unit_1"]:
			_blocked("facilities",arg)
		for cmd in ["go:expand:0","product:sofa","quote:roof","plan:purifier","buy:purifier","expand:roof"]:
			_ignore("facility/"+cmd)
		hit("facility/plan:rain")
		key(KEY_ESCAPE)
		check(g.panel.page=="facilities" and g.panel.arg.begins_with("shop"),"取消购买原路返回")
	s.flow.rank=2
	s.day.day=8
	s.trade.queue=[{"id":"first"}]
	_blocked("market","counter")
	_blocked("market","offer")
	s.trade.queue.clear()
	g.show_page("mobile")
	hit("page/suppliers")
	check(Access.offered(g.panel,"supplier/0") and not Access.offered(g.panel,"supplier/5"),"有货单才显示整箱商户")
	_blocked("supply_log")
	_ignore("page/cart")
	_ignore("supplier/5")
	g.show_page("market","counter")
	var offer:Dictionary=s.market.offer(s)
	check(offer and Access.offered(g.panel,"market/offer"),"有实际报价才能签")
	var sign:="deal/accept:"+str(offer.id)
	_ignore(sign)
	check(not s.market.orders,"订单板不能直接收款")
	hit("market/offer")
	hit(sign)
	check(s.market.orders.has(offer.id) and s.day.cash==495+offer.deposit,"核对后接单一次")
	_ignore(sign)
	s.day.shop="open"
	for page in ["local_stock","suppliers","shop_rank","management","build","desk","facilities"]: _blocked(page)

func _directory()->void:
	g.command("new")
	g.panel.clear()
	var s=g.s
	var supply=preload("res://shop/supplies.gd")
	s.flow.stage="trading"
	s.flow.rank=2
	s.flow.flags.mobile=true
	s.inv.opening_kit=false
	s.day.day=8
	s.day.cash=600
	s.day.hour=9
	s.level=1
	s.feet=Vector2(540,615)
	g._sync(true)
	g.show_page("mobile")
	check(not Access.offered(g.panel,"phone"),"日历和店级不能代替联系方式")
	_ignore("phone")
	s.trade.clues.number=2
	g.show_page("phone")
	check(g.panel.page=="phone" and Access.offered(g.panel,"pad:6823017") and not Access.offered(g.panel,"pad:05"),"拿到名片不等于已经通话")
	for code in ["02","03","04","05","06"]:
		_blocked("phone",code)
		_ignore("phone/"+code)
	for k in [KEY_0,KEY_5,KEY_ENTER]: key(k)
	check(g.panel.arg=="" and on_screen("查无此号"),"手输分机仍要有来处")
	_blocked("market","freight")
	_ignore("market/freight")
	var bill:Dictionary=s.market.waybill(s,"lumber")
	check(s.market.execute(s,"freight:lumber:"+str(bill.arrival))!="" and s.day.cash==600,"没接洽不能从结算直接托运")
	await shot("contacts-before")
	hit("pad:6823017")
	hit("pad:#")
	check(s.flow.flags.get("port",false) and on_screen("05"),"港口供货人口述南堤分机")
	await shot("contacts-call")
	hit("phone")
	check(Access.offered(g.panel,"pad:05"),"通话后记下分机")
	await shot("contacts-after")
	g.command("new")
	g.panel.clear()
	s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.flow.flags.mobile=true
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=9
	s.day.cash=600
	s.level=1
	s.feet=Vector2(supply.DELIVERY_X,615)
	g._sync(true)
	check(supply.checkout(s,["water","bread"],0)=="" and not Phone.known(s,"05"),"只付钱没有拿到回单")
	var when:int=s.flow.deliveries.front().eta
	check(supply.collect(s,1)!="" and not Phone.took_delivery(s),"没到货不能收")
	s.day.day=when
	check(not Access.allows(s,"phone") and not Phone.known(s,"02"),"未动过的箱子不能认出分机")
	s.feet.x-=250.
	check(supply.collect(s,1)!="" and not Phone.took_delivery(s),"人不在箱前不能认出分机")
	s.feet.x=supply.DELIVERY_X
	check(supply.collect(s,1)=="" and Phone.took_delivery(s) and not s.flow.flags.has("port"),"领出首件，没冒充通话")
	g.show_page("phone")
	for code in ["01","02","03","04","05"]:
		check(Access.offered(g.panel,"pad:"+code) and Phone.known(s,code),"回单与分机共用来源 "+code)
	check(not Access.offered(g.panel,"pad:6823017") and not Access.offered(g.panel,"pad:06"),"不能补出未拿过的名片")
	await shot("contacts-bill")
	check(supply.collect(s,2)=="" and s.day.log.filter(func(line):return "金燕子送货单" in line).size()==1,"一箱只存一次联系人")
	for k in [KEY_0,KEY_5,KEY_ENTER]: key(k)
	check(g.panel.arg=="05" and Access.offered(g.panel,"market/freight"),"实际拨通南堤")
	g._background(true)
	_ignore("market/freight")
	g._background(false)
	hit("market/freight")
	check(g.panel.page=="market" and g.panel.arg=="freight","恢复后重拨入船期")

func _repair()->void:
	g.command("new")
	g.panel.clear()
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.inv.opening_kit=false
	s.day.day=3
	s.day.hour=8
	s.flow.acknowledged=2
	var radio:String=s.inv.add("scrap_radio","bag",66,"旧磅房")
	s.inv.items[radio].home="tools"
	check(not Access.allows(s,"desk","rack"),"尚未入账的旧机不解锁")
	s.inv.items[radio].home=""
	check(Access.allows(s,"desk","rack") and not Access.allows(s,"desk","make"),"带回旧机只开检修工位")
	s.inv.remove(radio)
	var tone:String=s.inv.add("port_tone","bag",66,"会所")
	g._sync(true)
	g.show_page("mobile")
	hit("page/shop_rank")
	check(not Access.offered(g.panel,"page/management") and not Access.offered(g.panel,"desk/rack"),"店铺里不设第二个工位")
	_ignore("desk/rack")
	check(g.world.goal=="","旧手作命令不能代走")
	check(preload("res://tests/shop_gesture.gd").stand(g,"handbench"),"工位在二楼")
	key(KEY_E)
	check(g.panel.page=="desk","站在台灯前才开工")
	check(not Access.offered(g.panel,"desk/parts"),"音色板还在包里")
	hit("desk_do/receive:"+tone)
	check(g.panel.arg=="parts:0:"+tone and s.bench.box.has(tone),"音色板入盒才露出零件盒")
	key(KEY_ESCAPE)
	check(preload("res://tests/shop_gesture.gd").stand(g,"handbench"),"工位在二楼")
	key(KEY_E)
	check(g.panel.page=="desk","站在台灯前才开工")
	hit("desk/parts")
	check(g.panel.arg=="parts" and s.bench.box.has(tone),"背包空了也能回来取零件")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.clear()
	g.panel.quiet_motion=true
	await process_frame
	await _early(g.s)
	await _shop(g.s)
	await _directory()
	_repair()
	g.queue_free()
	await process_frame
	print("Business access ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<95))
