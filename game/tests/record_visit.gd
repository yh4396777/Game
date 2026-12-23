extends "res://tests/trail_walk.gd"
## 从检票亭走到现场。避开巡逻时机，只测门、摊位、原件与交割。
const Book=preload("res://story/journal.gd")

func shot(label:String)->void:
	if "--record-shots" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		await super.shot(label)
		return
	check(Copy.leak(g.panel).is_empty(),label+" 不暴露内部编号")
	for n in 5: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_environment("APPDATA").path_join(label+".png"))==OK,"保存图 "+label)

func _visit(section:String,large:bool) -> void:
	g.command("new")
	g._apply_access({"large":large,"ink":large,"quiet_motion":true})
	g.focus_lost=false
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.inv.opening_kit=false
	s.harbor.drop_shades(s)
	s.flow.flags.lost=true
	s.day.day=9
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	check(s.enter("trail")=="","从临街门出发")
	var t=s.harbor.trail
	t.arrive(section)
	s.level=Sections.base(section)
	s.feet=Vector2(606,765-150*s.level)
	s.harbor.TrailRun._land(s)
	g._sync(true)
	_quiet()

func _quiet() -> void:
	for visitor in g.s.run.patrols: visitor.gone=true
	settle(36)
	g.notice.hide()

func _button(id:String) -> void:
	for b in g.record_desk.controls.get_children():
		if b is Button and b.get_meta("intent","")==id:
			click(b.get_global_rect().get_center())
			return
	check(false,"缺少动作 "+id)

func _read(title:String) -> String:
	var saved:Dictionary=g.s.dump()
	var records:=Book.new().collect(g.s)
	check(saved==g.s.dump(),"日志不改变进度")
	for entry in records:
		if entry.title==title: return entry.body
	return ""

func _market() -> void:
	_visit("booth",true)
	var s=g.s
	var t=s.harbor.trail
	var desk=g.record_desk
	var counter=s.records.counter
	check("3,000" not in _read("丢失的墨镜") and _read("夜市旧货商")=="","看见摊位前不泄露报价或回条")
	approach("trail_rail")
	_quiet()
	check(t.at=="rail","检票亭下西阶")
	approach("trail_tunnel")
	_quiet()
	check(t.at=="tunnel" and t.current().site=="subway","换轨岔口向右到夜市站台")
	approach("path_site")
	_quiet()
	check(s.harbor.area=="subway" and g.world.places.has_all(["shades","broker"]),"沿街进入废线夜市")
	if s.harbor.area!="subway": return
	await shot("market-floor")
	s.day.cash=2985
	approach("shades")
	check(g.panel.page=="shades" and s.flow.flags.has("seen_glasses") and "还差 15 G" in counter.shades_offer(s),"一层只查看，不扣款")
	await shot("market-shades")
	key(KEY_ESCAPE)
	check(not g.panel.visible and s.day.cash==2985 and "3,000 G" in _read("丢失的墨镜"),"取消还能查价")
	var id:String=s.inv.add("cup","bag",84,"家里的杯子")
	var cells:=[]
	for i in 3: cells.append(s.inv.add("cell","bag",70,"备用电池"))
	var amount:int=counter._pay(s,s.inv.items[id])
	var cost:int=counter.buyback(s,s.inv.items[id])
	approach("broker")
	check(desk.visible and desk.page=="broker" and desk.focus_btn.get_meta("intent","")=="quote:0","下楼默认焦点在第一份报价")
	if not desk.visible: return
	await shot("market-stall")
	var raw:Array=counter.quotes(s)
	var group:Dictionary=desk.MarketRows.group(s,raw)
	var first:int=raw.find_custom(func(row):return row.id==cells.front())
	var stock:int=raw.find_custom(func(row):return row.kind=="pellet" and row.amount<0)
	check(group.get(first)==3 and not group.has(first+1) and not group.has(first+2),"同款电池合成一行，保留第一节的编号")
	check(group.get(stock)==3,"摊主同批气枪弹也合成一行")
	s.inv.items[cells[1]].personal=true
	group=desk.MarketRows.group(s,counter.quotes(s))
	check(group.get(first)==2 and group.get(first+1)==1,"有自留标记的电池单独报价")
	s.inv.items[cells[1]].erase("personal")
	key(KEY_PAGEDOWN)
	check(desk.first_row==desk.PAGE_SIZE,"向后翻页")
	key(KEY_PAGEUP)
	check(desk.first_row==0,"退回首页")
	var index:int=counter.quotes(s).find_custom(func(row):return row.id==id)
	_button("quote:"+str(index))
	await shot("market-offer")
	check(desk.selected.get("id")==id and desk.focus_btn.get_meta("intent","")=="deal","鼠标问价，仍可取消")
	s.inv.items[id].personal=true
	key(KEY_ENTER)
	check(s.day.cash==2985 and s.inv.items.has(id),"已标记的物品不能按未标记的旧报价交割")
	_button("quote:"+str(index))
	check("自留" in desk.selected.warning and desk.focus_btn.get_meta("intent","")=="unselect","自留物默认收起报价")
	key(KEY_ENTER)
	check(s.day.cash==2985 and desk.selected.is_empty(),"连按确认不交出自留物")
	_button("quote:"+str(index))
	_button("deal")
	check(s.day.cash==2985+amount and counter.lots.has(id) and "回条" in desk.notes,"明确确认后卖出")
	await shot("market-paid")
	key(KEY_ESCAPE)
	var note:=_read("旧货商的回条")
	check("3 天后截止" in note and "第 12 日" not in note and str(cost)+" G" in note and "夜市站台" in note,"离开仍可查回购期、确价和地点")
	check(counter.expiry(9,11)=="明天截止" and counter.expiry(9,12)=="今晚截止","回条按剩余时间刷新")
	restore_probe("卖出后")
	_quiet()
	await shot("market-counter")
	var point:Vector2=g.world.stage.to_global(g.world.pin("broker"))
	check(g.world.at_pointer(g.world.pin("broker"))=="broker","旧货箱的点击范围和店主区分")
	click(point)
	check(desk.visible and desk.selected.is_empty(),"鼠标再访不会自动续上次确认")
	if not desk.visible: return
	index=counter.quotes(s).find_custom(func(row):return row.id==id)
	_button("quote:"+str(index))
	_button("deal")
	check(s.day.cash==2985+amount-cost and s.inv.items[id].origin=="家里的杯子" and not counter.lots.has(id) and "原来" in desk.notes,"回购原件，关闭旧回条")
	key(KEY_ESCAPE)
	check(_read("旧货商的回条")=="" and "地下一层" in _read("夜市旧货商"),"回条结清后保留店址")
	click(point)
	first=counter.quotes(s).find_custom(func(row):return row.id==cells.front())
	_button("quote:"+str(first))
	await shot("market-stack")
	var cash:int=s.day.cash
	var proceeds:int=desk.selected.amount
	_button("deal")
	check(s.day.cash==cash+proceeds and counter.lots.has(cells[0]) and not s.inv.items.has(cells[0]) and s.inv.items.has(cells[1]) and s.inv.items.has(cells[2]),"合并行只卖一件")
	raw=counter.quotes(s)
	first=raw.find_custom(func(row):return row.id==cells[1])
	check(desk.MarketRows.group(s,raw).get(first)==2,"重新报价后剩两件，原件单独回购")
	_button("quote:"+str(raw.find_custom(func(row):return row.id==cells[0])))
	_button("deal")
	key(KEY_ESCAPE)
	s.day.cash=3000
	approach("shades")
	press("redeem")
	check(s.wearing_glasses() and s.day.cash==0 and not g.world.places.has("shades"),"同一副墨镜只付一次，场景收起")

func _held_goods()->void:
	_visit("tunnel",true)
	var s=g.s
	var desk=g.record_desk
	var counter=s.records.counter
	var wine:String=s.inv.add("wine","bag",79,"旧街摊")
	var disc:String=s.inv.add("disc_night","bag",65,"夜歌")
	s.inv.add("disc_boat","shelf",77,"船")
	s.records.current=["night","boat"]
	check(s.trade.hold(s.inv,wine,"bar")=="","给酒吧老板留酒")
	s.inv.items[wine].order_tags=["wine"]
	s.inv.items[wine].personal=true
	approach("path_site")
	_quiet()
	approach("broker")
	if not desk.visible:
		check(false,"进入旧货商")
		return
	var n:int=counter.quotes(s).find_custom(func(row):return row.id==wine)
	_button("quote:"+str(n))
	check("酒吧老板" in desk.selected.get("warning","") and "订单" in desk.selected.warning and "自留" in desk.selected.warning,"留货和自留、订单分别提示")
	await shot("market-held")
	s.trade.hold(s.inv,wine,"john")
	_button("deal")
	check(s.inv.items.has(wine) and "没成交" in desk.notes,"报价后换熟客，不能按旧状态交货")
	_button("quote:"+str(n))
	check("老约翰" in desk.selected.get("warning",""),"换人后重新展示")
	_button("deal")
	check(s.trade.held_for(wine)=="" and counter.lots.has(wine) and not counter.lots[wine].unit.has("order_tags"),"交割后取消留货，回条不继承标记")
	n=counter.quotes(s).find_custom(func(row):return row.id==disc)
	_button("quote:"+str(n))
	check("拍点" in desk.selected.get("warning",""),"出售当前主片前提醒恢复拍点")
	await shot("market-playing")
	var other:String=s.inv.add("disc_night","shelf",72,"备份")
	_button("deal")
	check(s.inv.items.has(disc) and "没成交" in desk.notes,"报价后新增同曲唱片，按新组合重算")
	_button("quote:"+str(n))
	check(desk.selected.get("warning","")=="" and other!="","有同曲备份，卖掉一张仍在架")
	s.inv.remove(other)
	_button("deal")
	check(s.inv.items.has(disc),"备份消失后重新核对")
	_button("quote:"+str(n))
	_button("deal")
	check(s.records.current.is_empty() and counter.lots.has(disc),"确认卖出最后一张，恢复原拍点")
	key(KEY_ESCAPE)
	restore_probe("旧货留货与唱片离架")

func _record() -> void:
	_visit("silo",false)
	var s=g.s
	var desk=g.record_desk
	approach("path_site")
	_quiet()
	approach("records")
	check(desk.visible and desk.page=="port" and desk.focus_btn.get_meta("intent","")=="wipe","先看空餐票")
	if not desk.visible: return
	key(KEY_ENTER)
	var serial:String=s.records.serial
	check(serial!="" and "take:"+serial in desk.allowed,"翻开后才看到唱片")
	await shot("record-first")
	_button("take:"+serial)
	key(KEY_ESCAPE)
	check("撤回" in _read("唱片匣"),"先带回去，途中不是自己的")
	s.finish(true)
	s.day.cash=50
	s.level=2
	s.feet=Vector2(820,465)
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	g._sync(true)
	_quiet()
	key(KEY_E)
	check(desk.visible and desk.page=="shop" and "trial" not in desk.allowed and "engineer" in desk.allowed,"一张片、无唱机，可以代听")
	await shot("record-custody")
	_button("trade:sell")
	key(KEY_ESCAPE)
	desk._act("bar_commit")
	check(desk.visible and s.inv.items.has(serial) and s.day.cash==50,"取消卖片，旧确认失效")
	_button("trade:sell")
	await shot("record-confirm")
	key(KEY_ENTER)
	check(not s.inv.items.has(serial) and s.day.cash==290 and "260 G" in _read("唱片匣"),"先收款，保留试听和回购")
	_button("trade:redeem")
	_button("bar_commit")
	check(s.inv.items.has(serial) and s.day.cash==30 and s.records.custody=="shop","取回同一张唱片")
	key(KEY_ESCAPE)
	check(not desk.visible and "工程师" in _read("唱片匣"),"退出工坊还能重读下一步")
	check(s.records.journal_place(s)=="","下一步在店里，地图不往旧磅房指")
	var heard:String=s.records.listen(s,"seat","B","engineer")
	check("司机那份呢" in heard and "小满" not in heard,"旧货商找人代听，不虚构同席的小满")
	key(KEY_E)
	check(desk.visible and "engineer" not in desk.allowed,"代听后重进，工程师当天不再代听")
	key(KEY_ESCAPE)
	check("报幕人" in _read("唱片匣") and s.records.journal_place(s)=="depot","代听过后记住下一个人和地点")
	s.records.route="seal"
	var note:=_read("唱片匣")
	check("鱼行后街" in note and "配餐台左边" in note and "送水" not in note,"手记只指向能到达的食堂帮工")
	s.market.flags.canteen=true
	check("品质至少 60" in _read("唱片匣") and "交一箱" not in _read("唱片匣"),"交过货，下一步是带餐")
	s.trade.rain_reply=0
	check("收旧货的捡的" not in _read("黑雨衣"),"不虚构雨衣客的消息来源")
	s.trade.memories.rain_return={"asked":false}
	check("卖给" not in _read("黑雨衣"),"没问过就不补写杯子来历")
	s.trade.memories.rain_return.asked=true
	check("卖给" in _read("黑雨衣"),"追问后记得杯子去向")
	s.records.flags.request=true
	s.records.contract=s.day.day
	var meal:String=s.inv.add("meal","bag",71,"留饭")
	s.inv.items[meal].personal=true
	s.inv.add("meal","bag",72,"晚饭")
	var money:int=s.day.cash
	key(KEY_E)
	_button("contract")
	check(desk.focus_btn.get_meta("intent","")=="keep_meals","取走自留餐食前允许反悔")
	await shot("food-hold")
	key(KEY_ESCAPE)
	check(s.inv.items.has(meal) and not desk._food_quote,"取消交餐不改库存")
	_button("contract")
	s.inv.items[meal].order_tags=["meal"]
	_button("deliver_meals")
	check(s.inv.items.has(meal) and s.day.cash==money,"交餐前新增订单标记，重新核对")
	_button("contract")
	_button("deliver_meals")
	check(not s.inv.items.has(meal) and s.day.cash==money+110,"明确确认后才交餐收款")
	key(KEY_ESCAPE)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await _market()
	await _held_goods()
	await _record()
	g.queue_free()
	await create_timer(.22).timeout
	print("Record visit ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<36))
