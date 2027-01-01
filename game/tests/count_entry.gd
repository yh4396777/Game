extends "res://tests/counter_growth_ui.gd"
## 两张单子都只在原处写数量。用真实键鼠检查收笔和钱货交接是两件事。

func _action(intent:String)->Button:
	for b:Button in g.panel._choices:
		if b.get_meta("intent","")==intent: return b
	return null

func _paper()->Handset:
	return g.panel.get_child(0) as Handset

func _count(kind:String)->int:
	return g.panel.get_meta("cart",[]).count(kind)

func _market(big:bool)->void:
	g.command("new")
	g._apply_access({"large":big,"ink":big,"keys":false,"quiet_motion":true})
	g.panel.show_keys=false
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=4
	s.flow.flags={"mobile":true,"read_tip":true,"bag":true,"prints":true,"shelf":true,"till":true,"port":true,"sale_days":6}
	s.day.day=9
	s.day.cash=400
	s.level=1
	g._sync(true)
	g.show_page("suppliers")
	hit("supplier/0")

func _buy(big:bool)->void:
	_market(big)
	var s=g.s
	var tag:="-large" if big else ""
	var water:=_action("add_cart/water")
	check(water!=null,"第一屏能挑未检瓶装水")
	if not water: return
	water.grab_focus()
	key(KEY_KP_1)
	key(KEY_2)
	check(_paper().writing_count() and _count("water")==0 and on_screen("货款 108 G"),"目录直接按小键盘，报价随数字变化")
	check(_paper()._prices.water.get_line_count()==1 and on_screen("限12件") and on_screen("未检") and on_screen("9 G"),"目录改数时可同时看清单价、未检和数量上限")
	await shot("catalog-writing"+tag)
	key(KEY_ESCAPE)
	check(not _paper().writing_count() and focus_intent()=="add_cart/water" and _count("water")==0,"目录取消仍在同一件货")
	hit("add_cart/water")
	hit("cart_qty/water")
	key(KEY_7)
	key(KEY_KP_ENTER)
	check(_count("water")==7 and s.day.cash==400,"写七瓶，不收钱")
	hit("page/cart")
	check(g.panel.page=="cart" and _count("water")==7,"核价仍为七瓶")
	await shot("list"+tag)
	hit("cart_qty/water")
	check(on_screen("最多 12 件") and "最多 12 件" in _paper()._entry.accessibility_description,"没超量时也知道这一行可以填几件")
	key(KEY_BACKSPACE)
	check(_paper()._entry.text=="" and _count("water")==7,"退格可留空，不按零瓶处理")
	key(KEY_0)
	key(KEY_ENTER)
	check(_paper().writing_count() and "至少" in _paper()._entry.issue,"零件不能删清单")
	key(KEY_1)
	key(KEY_3)
	check("12 件" in _paper()._entry.issue,"今天的限额写在清单上")
	await shot("cart-limit"+tag)
	key(KEY_BACKSPACE)
	key(KEY_KP_2)
	check(_paper()._entry.text=="12" and _action("checkout/0").disabled and "158 G" in _action("checkout/0").text,"十二瓶货款加一笔运费")
	check(_count("water")==7 and s.day.cash==400 and s.flow.deliveries.is_empty(),"试算没有写进原清单")
	await shot("cart-writing"+tag)
	key(KEY_9)
	key(KEY_ENTER)
	check(_paper().writing_count() and "太大" in _paper()._entry.issue and _count("water")==7,"溢位不能截成十二件自动接受")
	key(KEY_3)
	key(KEY_P)
	key(KEY_M)
	key(KEY_HOME)
	g.command("checkout/0")
	g.command("remove_cart/water")
	check(g.panel.page=="cart" and _count("water")==7 and _paper()._entry.text=="3" and s.day.cash==400,"机身快捷键、旧删单和付款操作不能抢走输入")
	click(Vector2(290,279),MOUSE_BUTTON_RIGHT)
	check(g.panel.page=="cart" and _count("water")==7 and not _paper().writing_count(),"右键只撤销本次编辑")
	hit("cart_qty/water")
	key(KEY_KP_5)
	g._background(true)
	g._background(false)
	check(not _paper().writing_count() and _count("water")==7 and _action("checkout/0").text.contains("113 G"),"失焦还原旧清单与旧总价")
	hit("cart_qty/water")
	key(KEY_1)
	key(KEY_KP_2)
	click(_action("checkout/0").get_global_rect().get_center())
	check(g.panel.page=="cart" and _count("water")==12 and s.day.cash==400 and s.flow.deliveries.is_empty(),"点付款位置先收笔，不穿透成交")
	await shot("cart-review"+tag)
	hit("checkout/0")
	g.command("checkout/0")
	check(g.panel.page=="supply_log" and s.day.cash==242 and s.flow.deliveries.size()==12,"十二瓶 108 G 加 50 G 运费只付一次")
	await shot("cart-paid"+tag)

func _room()->void:
	_market(true)
	var s=g.s
	s.day.cash=20000
	var basket:=[]
	for i in 12: basket.append("tester_pro")
	basket.append_array(["water_large","water","meal","bread"])
	g.panel.set_meta("cart",basket)
	g.show_page("cart")
	check(_paper()._prices.tester_pro.get_line_count()==1,"十二件高单价商品仍只占第二行")
	await shot("cart-four")
	hit("cart_qty/tester_pro")
	check(_paper()._prices.tester_pro.get_line_count()==1 and on_screen("最多 12 件"),"大字下高单价与可填数量不换行")
	key(KEY_ESCAPE)
	hit("page/cart:1")
	hit("cart_qty/bread")
	check(on_screen("最多 9 件") and _paper()._line_limit("bread",basket)==9,"第二页先看本行含原有的一份共能订九份")
	await shot("cart-room")
	key(KEY_1)
	key(KEY_0)
	check("9 件" in _paper()._entry.issue,"其他十五件占了箱位，最多放九份面包")
	await shot("cart-space")
	key(KEY_ENTER)
	key(KEY_KP_9)
	key(KEY_KP_ENTER)
	check(_count("bread")==9 and g.panel.arg=="1" and g.panel.get_meta("cart").size()==24,"清单末页手填正好装满，不跳页")
	hit("remove_cart/bread")
	check(_count("bread")==0 and g.panel.get_meta("cart").size()==15 and int(g.panel.arg)==0 and s.day.cash==20000,"叉号移除整行，回到仍有货的一页")
	hit("cart_qty/meal")
	key(KEY_2)
	s.flow.supply_serial+=1
	key(KEY_ENTER)
	check(_paper().writing_count() and "有变" in _paper()._entry.issue and _count("meal")==1,"清单的旧报价失效")
	key(KEY_ESCAPE)

func _catalog()->void:
	_market(true)
	g.show_page("suppliers")
	hit("supplier/all")
	var available:=Handset.Stock.STOCK.keys().filter(func(kind):return Handset.Stock.allowed(g.s,kind))
	var seen:={}
	for page in ceili(available.size()/5.):
		if page: hit("page/supply:"+str(page))
		if not check_catalog_page(page,seen): return
		await shot("catalog-all-%02d"%page)
	check(seen.size()==available.size(),"目录能翻完所有准售的货")
	# 同一页同时放进清单货和未买的货，让限额与到货日分开。
	g.panel.set_meta("cart",["water","water","bread"])
	for kind in ["water","water_large"]:
		var index:=available.find(kind)
		if index<0: continue
		g.show_page("supply",str(floori(index/5.)))
		if not check_catalog_page(-1,{}): return
		await shot("catalog-remaining-"+kind)

func check_catalog_page(page:int,seen:Dictionary)->bool:
	if not _paper() or g.panel.page!="supply":
		check(false,"货品目录只翻页")
		return false
	for kind in _paper()._products:
		var title:Label=_paper()._products[kind]
		var note:Label=_paper()._prices[kind]
		check(not seen.has(kind) and title.get_line_count()==1,"整份目录中的货名单行且只出现一次 "+title.text)
		check(note.text=="" or note.get_line_count()==1,"单价、余量与到货日不挤下一件 %d %s %s"%[page,title.text,note.text])
		seen[kind]=true
	return true

func _sell(mode:String)->void:
	await _visit_shift(mode)
	if g.panel.page!="retail": return
	var s=g.s
	var grid:SaleGrid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	var cash:int=s.day.cash
	g.panel.show_keys=false
	key(KEY_RIGHT)
	key(KEY_SPACE)
	key(KEY_RIGHT)
	key(KEY_SPACE)
	var chosen:Array=g.panel.sale_ids.duplicate()
	check(chosen.size()==2,"手挑两包")
	if chosen.size()!=2: return
	click(SaleGrid.UNITS.get_center())
	key(KEY_1)
	key(KEY_ENTER)
	check(grid._writing() and "手挑" in grid._count_issue and g.panel.sale_ids==chosen,"输入过小不代替玩家拿掉原件")
	await shot("sale-keep-"+mode)
	key(KEY_1)
	key(KEY_KP_0)
	check("最多带 9" in grid._count_issue,"超出客人能带走的件数")
	key(KEY_ESCAPE)
	key(KEY_KP_5)
	check(grid._writing() and g.panel.sale_ids==chosen and grid._count_quote.get("lot_pay")==28,"五包按实际加价，原先两件没动")
	await shot("sale-writing-"+mode)
	var five:int=grid._count_quote.get("price",0)
	key(KEY_ENTER)
	check(g.panel.page=="retail" and g.panel.sale_ids.size()==5 and g.panel.sale_ids.slice(0,2)==chosen and grid._quote.price==five and cash==s.day.cash,"收笔只把五包摆上台")
	check(grid._picked_as(chosen[0])=="手挑" and grid._picked_as(g.panel.sale_ids.back())=="按数补上" and grid._batch_note(s.inv.items[chosen[0]])=="","两种选法可区分，同料不抄用料")
	await shot("sale-review-"+mode)
	if mode=="normal":
		key(KEY_TAB)
		check(g.panel.page=="pack","同一位客人面前可先翻包")
		key(KEY_ESCAPE)
		check(g.panel.page=="retail","翻包返回原笔交易")
		if g.panel.page!="retail": return
		grid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
		check(grid._picked_as(chosen[0])=="手挑" and grid._picked_as(g.panel.sale_ids.back())=="按数补上","翻包返回仍区分原件选法")
	key(KEY_KP_3)
	grid.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not grid._writing() and g.panel.sale_ids.size()==5 and cash==s.day.cash,"编辑中失焦还原五包")
	key(KEY_3)
	key(KEY_KP_ENTER)
	check(g.panel.sale_ids.size()==3 and g.panel.sale_ids.slice(0,2)==chosen and grid._quote.lot_pay==12,"缩至三包只退还数字补上的货")
	var total:int=grid._quote.price
	var ids:Array=g.panel.sale_ids.duplicate()
	key(KEY_7)
	var other:Dictionary=s.inv.items[grid._stock.back().id]
	other.marked=true
	key(KEY_ENTER)
	check(grid._writing() and "有变" in grid._count_issue and ids==g.panel.sale_ids and s.day.cash==cash,"编辑中改为留用，先拒绝旧数")
	key(KEY_ESCAPE)
	other.marked=false
	click(SaleGrid.CONFIRM.get_center())
	check(g.panel.page=="report" and s.day.cash==cash+total and s.inv.count_kind("kit")==6 and ids.all(func(id):return not s.inv.items.has(id)),"成交只交台上三包，报告与报价一致")
	if g.panel.page=="report":
		hit("ack")
		check(s.day.cash==cash+total,"合单不重复收钱")
	g.panel.clear()

func _mixed()->void:
	await _visit_shift("ink")
	if g.panel.page!="retail": return
	var grid:SaleGrid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	var held:Dictionary=g.s.inv.items[grid._stock.back().id]
	var special:Dictionary=g.s.inv.items[grid._stock[1].id]
	held.marked=true
	special.material="麻布和铜片"
	grid._refresh()
	key(KEY_KP_5)
	key(KEY_KP_ENTER)
	check(grid._writing() and "货色不同" in grid._count_issue and not g.panel.sale_ids,"不同批货不能默选")
	await shot("sale-mixed")
	key(KEY_ESCAPE)
	key(KEY_RIGHT)
	check(grid._batch_note(g.s.inv.items[grid._cursor])=="螺丝、铜线、布料","键盘可以先看原批用料")
	key(KEY_RIGHT)
	check(grid._cursor==special.id and grid._batch_note(special)=="麻布和铜片","逐件换到不同料")
	await shot("sale-material-key")
	var hover:=InputEventMouseMotion.new()
	hover.position=grid._clip.position+grid._grid_point(grid._stock.front())+Vector2(11,11)
	hover.global_position=hover.position
	root.push_input(hover,true)
	grid._process(.2)
	check(grid._hover==grid._stock.front().id and grid._cursor=="","悬停回到普通料，键盘位置不抢光标")
	await shot("sale-material-mouse")
	key(KEY_S)
	key(KEY_RIGHT)
	key(KEY_RIGHT)
	check(grid._shelf.active and "麻布和铜片" in grid.accessibility_description,"实物货架也能对照同一包的料")
	await shot("shelf-material")
	key(KEY_S)
	key(KEY_RIGHT)
	key(KEY_SPACE)
	key(KEY_8)
	check("7 包" in grid._count_issue,"不把另一批或留用的货凑进去")
	key(KEY_ESCAPE)
	key(KEY_7)
	key(KEY_ENTER)
	check(g.panel.sale_ids.size()==7 and special.id not in g.panel.sale_ids and held.id not in g.panel.sale_ids,"按第一包找同批，分清另外两件")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for big in [false,true]: await _buy(big)
	await _room()
	await _catalog()
	for mode in ["normal","large","ink"]: await _sell(mode)
	await _mixed()
	g.panel.clear()
	g.audio.end_run()
	g.queue_free()
	await process_frame
	print("Count entry ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<100))
