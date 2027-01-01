extends "res://tests/trail_walk.gd"
## 从检票亭走到现场。避开巡逻时机，只测门、摊位、原件与交割。
const Book=preload("res://story/journal.gd")
const Band=preload("res://ui/dialogue_band.gd")

func _look_edge(source:String,down:bool)->void:
	if source=="key":
		gate_key(down,KEY_C)
	elif source=="stick":
		var pad:=InputEventJoypadButton.new()
		pad.button_index=JOY_BUTTON_RIGHT_STICK
		pad.pressed=down
		root.push_input(pad,true)
	else:
		var click_event:=InputEventMouseButton.new()
		click_event.button_index=MOUSE_BUTTON_RIGHT if source=="right" else MOUSE_BUTTON_MIDDLE
		click_event.position=Vector2(993,482)
		click_event.global_position=click_event.position
		click_event.pressed=down
		root.push_input(click_event,true)

func _look_locked(reason:String)->void:
	var desk=g.record_desk
	var parts:Array=desk.controls.get_children().filter(func(p):return p.get_meta("speech_ink",false))
	var page:String=desk.page
	var balance:int=g.s.day.cash
	if page=="shop":
		check(parts.size()>=3 and parts.all(func(p):return p.get_meta("speech_locked",false)),reason+" 整组留在原处")
	else:
		check(parts.is_empty(),reason+" 非对白层没有可藏控件")
	for source in ["key","right","middle","stick"]:
		_look_edge(source,true)
		check(not desk._look.active() and desk.visible and desk.page==page and parts.all(func(p):return p.visible),reason+" 不藏价钱与决定 "+source)
		_look_edge(source,false)
	check(balance==g.s.day.cash,reason+" 不收款")

func _see_person()->void:
	var desk=g.record_desk
	var parts:Array=desk.controls.get_children().filter(func(p):return p.get_meta("speech_ink",false))
	var person=desk.controls.get_node_or_null("Visitors")
	var focus:=root.gui_get_focus_owner()
	check(parts.size()>=3 and person!=null and not parts.has(person),"文字、遮罩与回答独立于人和物")
	for source in ["key","right","middle","stick"]:
		_look_edge(source,true)
		check(desk._look.active() and parts.all(func(p):return not p.visible) and person.visible and person.sleeve!=null,"按住只看人物和片套 "+source)
		if source=="key": await shot("record-clear")
		desk._act("engineer")
		key(KEY_ENTER)
		check(not g.s.records.flags.has("heard") and desk.guest=="engineer","藏起回答后不代听")
		if source=="middle":
			g._background(true)
			g._background(false)
			check(not desk._look.active(),"切出游戏恢复话语")
		if source=="right":
			key(KEY_ESCAPE)
			check(not desk._look.active() and desk.guest=="engineer","退出观察保留原对话")
		_look_edge(source,false)
		check(not desk._look.active() and parts.all(func(p):return p.visible) and root.gui_get_focus_owner()==focus,"恢复当前话和原焦点 "+source)

func _check_dialogue(label:String)->void:
	var desk=g.record_desk
	if not desk.visible or desk.page!="shop" or not desk.guest: return
	var text:Label
	var answers:=[]
	for node in desk.controls.get_children():
		if node is Label and node.position.x==Band.LEFT and node.size.x==Band.WIDTH: text=node
		if node is Button and node.position.x==Band.LEFT: answers.append(node)
	check(text!=null,label+" 人物和实物在场，话留在下沿")
	if not text: return
	var px:=T.px(T.SPEECH)
	check(text.get_theme_font_size("font_size")==px and text.get_theme_font("font")==T.story(),label+" 正文沿用共同字号与笔触")
	check(text.position.y>=Band.TOP and text.get_rect().end.y<=Band.EDGE+1.,label+" 正文不给上方脸和手添遮挡")
	for line in text.text.split("\n",false):
		check(T.story().get_string_size(line,0,-1,px).x<=Band.measure()+1.,label+" 正文按共同墨宽换行")
	var edge:=text.get_rect().end.y
	for b:Button in answers:
		check(b.position.y>=edge and b.get_rect().end.y<=Band.EDGE+1.,label+" 回答与前一行分开")
		var words:Label=b.get_child(0)
		check(words.get_theme_font_size("font_size")==T.px(T.REPLY) and T.story().get_string_size(words.text,0,-1,T.px(T.REPLY)).x<=b.size.x,label+" 回答不越出选区，不单独缩字")
		edge=b.get_rect().end.y

func shot(label:String)->void:
	_check_dialogue(label)
	if "--record-shots" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		await super.shot(label)
		return
	check(Copy.leak(g.panel).is_empty(),label+" 不暴露内部编号")
	for n in 5: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_environment("APPDATA").path_join(label+".png"))==OK,"保存图 "+label)

func _visit(section:String,large:bool) -> void:
	g.command("new")
	g._apply_access({"large":large,"ink":large,"quiet_motion":true,"show_keys":false})
	g.world.markers=false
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

func _ring(to:Vector2,pressed:=true)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=to
	motion.global_position=to
	if pressed: motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)

func _button(id:String) -> void:
	for b in g.record_desk.controls.get_children():
		if b is Button and b.get_meta("intent","")==id:
			click(b.get_global_rect().get_center())
			return
	check(false,"缺少动作 "+id)

func _market_stock()->void:
	const Items=preload("res://ui/icons.gd")
	const Deck=preload("res://ui/record_surface.gd")
	_visit("tunnel",true)
	var s=g.s
	var r=s.records
	for single in r.Beat.TITLE.keys():
		check(Items.JACKETS==Deck.JACKETS and Items.RECORDS["disc_"+single]==Deck.SLEEVES[r.Beat.TITLE.keys().find(single)],"夜市、背包和唱机用同一只片套 "+single)
	var desk=g.record_desk
	for n in 2: s.inv.upgrade_bag()
	s.day.cash=500
	approach("path_site")
	_quiet()
	approach("broker")
	check(desk.visible and desk.page=="broker","夜市旧货商处才有海燕的报价")
	if not desk.visible: return
	var seen:={}
	var edge:=-1.
	var stock_id:="stock-%d-record-turntable"%s.day.day
	var turntable:=""
	for i in 10:
		for b in desk.controls.get_children():
			var intent:String=b.get_meta("intent","")
			if not intent.begins_with("quote:"): continue
			var row:Dictionary=desk._quotes[intent.get_slice(":",1).to_int()]
			if "-record-" not in row.id: continue
			var nameplate:Label=b.get_child(0)
			var price:Label=b.get_child(1)
			var left:float=nameplate.get_global_rect().end.x
			var right:float=price.get_global_rect().end.x
			if edge<0.: edge=right
			check(left<price.get_global_rect().position.x and right==edge,"四种寄售实物的价格沿右边同一列排开")
			check(row.amount==-r.PRICE[row.kind] and price.text==T.money(row.amount,true) and price.text in b.accessibility_name,"成交额、可见报价与朗读一致")
			seen[row.kind]=true
			if row.id==stock_id: turntable=intent
		if turntable in desk.allowed:
			await shot("market-player")
		if "more" not in desk.allowed: break
		key(KEY_PAGEDOWN)
	check(seen.size()==4 and turntable!="","旧货商按原价收售唱机、两张唱片与手电")
	while "previous" in desk.allowed and turntable not in desk.allowed: key(KEY_PAGEUP)
	if turntable not in desk.allowed: return
	_button(turntable)
	var offer:Dictionary=desk.selected.duplicate(true)
	check(offer.get("kind")=="turntable" and s.day.cash==500,"问价不扣款")
	_look_locked("夜市报价")
	var neighbor:Button
	for b in desk.controls.get_children():
		var intent:String=b.get_meta("intent","")
		if intent.begins_with("quote:") and intent!=turntable: neighbor=b
	check(neighbor!=null,"唱机旁还有下一件货")
	if neighbor:
		_ring(neighbor.get_global_rect().get_center(),false)
		check(not desk._stock_hot(neighbor) and desk.focus_btn.has_focus() and desk.focus_btn.get_meta("intent")=="deal","路过别件货不移走报价的焦点")
		neighbor.grab_focus()
		check(desk._stock_hot(neighbor) and desk.selected==offer and s.day.cash==500,"键盘仍能指向其他货签，左边的原报价不变")
		desk.focus_btn.grab_focus()
	await shot("market-machine")
	_button("unselect")
	check(s.day.cash==500 and not r.machine(s),"放回海燕不扣款")
	_button(turntable)
	s.feet.x-=128.
	_button("deal")
	check(s.day.cash==500 and not r.machine(s),"离开摊位不能按旧报价买唱机")
	s.feet.x+=128.
	desk.close()
	approach("broker")
	for i in 8:
		if turntable in desk.allowed: break
		key(KEY_PAGEDOWN)
	_button(turntable)
	key(KEY_ENTER)
	desk._act("deal")
	var uid:String=s.carried("turntable").get("id","")
	check(s.day.cash==444 and r.machine(s) and r.counter.sold_today.has(stock_id) and uid!="","面对同一台唱机只扣一笔 56 G")
	check(not r.counter.quotes(s).any(func(row):return row.id==stock_id),"台上没有卖掉的海燕")
	key(KEY_ESCAPE)
	restore_probe("买下唱机与售完记号")
	s.finish(false)
	check(uid!="" and s.inv.items.has(uid) and s.inv.items[uid].origin=="废线夜市 · 旧货商","撤回保留买来的原机与来源")
	var money:int=s.day.cash
	r.counter.deal(s,stock_id,-56,0,offer)
	check(s.day.cash==money and s.inv.count_kind("turntable")==1,"回到家，旧货商的报价不能再执行")
	s.level=2
	s.feet=Vector2(820,465)
	g._sync(true)
	_quiet()
	key(KEY_E)
	check(desk.visible and desk.page=="shop" and "dealer_address" in desk.allowed and "guest:bar" not in desk.allowed,"只有唱机，没来客时桌上留一张夜市收售签")
	if desk.visible and desk.surface:
		_ring(Vector2(82,677),false)
		check(desk.surface.who()=="","空白处没有翻译")
		await shot("empty-studio")
		_ring(Vector2(1032,458),false)
		check(desk.surface.who()=="dealer_address","指到签上才翻译地点")
		await shot("empty-address")
		click(Vector2(1032,458))
		check(not s.away() and desk.page=="shop" and s.day.cash==money,"签条不会带玩家进夜市")
		key(KEY_ESCAPE)
	s.day.day+=1
	r.daily(s)
	check(not r.counter.sold_today.has(stock_id),"换日清掉昨日的售完记号")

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
	check("配好的那一对" in desk.selected.get("warning","") and not "拍点" in desk.selected.warning,"出售当前主片说明失去配片")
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
	key(KEY_ENTER)
	check(s.inv.items.get(serial,{}).get("loc")=="bag","把露出来的原件亲手装进背包")
	key(KEY_ESCAPE)
	check("撤回" in _read("唱片匣"),"先带回去，途中不是自己的")
	s.finish(true)
	s.day.cash=50
	s.level=2
	s.feet=Vector2(820,465)
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	g._sync(true)
	_quiet()
	key(KEY_E)
	check(desk.visible and desk.page=="shop" and "hall_bell" in desk.allowed and "guest:bar" not in desk.allowed,"没拆签叫人，工坊里没有买家")
	check("工程师" not in _read("唱片匣"),"未碰过修理签，日志没有代听人的身份")
	check("工程师" not in s.records.intro(s) and "修理签" in s.records.intro(s),"旧磅房也不提前写出师傅的身份")
	_ring(Vector2(68,314),false)
	await shot("record-bell")
	_ring(Vector2(504,358),false)
	check(desk.surface.who()=="stamp","移到酒吧章上，只译印章")
	_ring(Vector2(744,354),false)
	check(desk.surface.who()=="tag","指到签条才译修理签")
	await shot("record-tag")
	_ring(Vector2(96,144),false)
	check(desk.surface.who()=="","移开收起译文")
	var ring:=Vector2(1126,618)
	var tug:=ring+Vector2(0,74)
	_left_edge(ring,true)
	_ring(ring+Vector2(0,31))
	_left_edge(ring+Vector2(0,31),false)
	check(not s.records.flags.has("bell"),"拉一半松开，不叫人")
	_left_edge(ring,true)
	_ring(tug)
	await shot("record-chain")
	g._background(true)
	g._background(false)
	_left_edge(tug,false)
	check(not s.records.flags.has("bell"),"切出后再松手，铃链没有误触")
	_left_edge(ring,true)
	_ring(tug)
	_left_edge(tug,false)
	check(s.records.flags.has("bell"),"七号铃请来修唱机的人和酒吧老板")
	check(desk.visible and desk.page=="shop" and "mix" not in desk.allowed and "guest:engineer" in desk.allowed,"一张片、无唱机，能上楼见工程师")
	check("guest:bar" in desk.allowed and "guest:xiaoman" not in desk.allowed and "trade:sell" not in desk.allowed and "engineer" not in desk.allowed,"只见手边的人。没答应食堂，不会有人来领餐")
	desk._act("buy:turntable")
	desk._act("trade:sell")
	desk._act("engineer")
	check(s.day.cash==50 and s.records.in_hand(s) and not s.records.flags.has("heard"),"没开口，无人替我做买卖或试听")
	await shot("record-custody")
	_button("guest:bar")
	check("trade:sell" in desk.allowed and "bar_commit" not in desk.allowed and s.day.cash==50,"老板说明来意后才谈原件")
	_look_locked("老板开价")
	await shot("record-offer")
	_button("trade:sell")
	check(desk.focus_btn.get_meta("intent")=="cancel_bar","卖出前焦点不默认收款")
	key(KEY_ENTER)
	desk._act("bar_commit")
	check(desk.visible and s.inv.items.has(serial) and s.day.cash==50,"取消卖片，旧确认失效")
	_button("trade:sell")
	s.inv.items[serial].personal=true
	_button("bar_commit")
	check(s.inv.items.has(serial) and s.day.cash==50 and desk.guest=="","报价挂出后改为自留，必须重新谈")
	_button("guest:bar")
	_button("trade:sell")
	check("自留" in desk.guest_quote.warning,"重谈时告诉玩家交出去会清掉自留标记")
	_look_locked("签字交出原件")
	await shot("record-confirm")
	_button("bar_commit")
	desk._act("bar_commit")
	check(not s.inv.items.has(serial) and s.day.cash==290 and "260 G" in _read("唱片匣"),"先收款，保留试听和回购")
	await shot("record-paid")
	key(KEY_ESCAPE)
	_button("guest:bar")
	await shot("record-loan")
	_button("trade:borrow")
	check(s.inv.items.has(serial) and s.day.cash==290 and s.records.custody=="loan" and not s.inv.items[serial].get("personal",false),"借回的是同一张，无旧标记")
	key(KEY_ESCAPE)
	_button("guest:bar")
	_button("trade:return")
	key(KEY_ESCAPE)
	check(s.records.custody=="loan" and s.inv.items.has(serial),"归还前可改主意")
	_button("trade:return")
	_button("bar_commit")
	check(s.records.custody=="bar" and not s.inv.items.has(serial),"当面还片")
	key(KEY_ESCAPE)
	_button("guest:bar")
	_button("trade:redeem")
	s.feet.x+=100
	_button("bar_commit")
	check(not s.inv.items.has(serial) and s.day.cash==290 and s.records.custody=="bar","走开后不回购")
	s.feet.x-=100
	desk.close()
	key(KEY_E)
	_button("guest:bar")
	_button("trade:redeem")
	await shot("record-redeem")
	_button("bar_commit")
	check(s.inv.items.has(serial) and s.day.cash==30 and s.records.custody=="shop","取回同一张唱片")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(not desk.visible and "工程师" in _read("唱片匣"),"退出工坊还能重读下一步")
	check(s.records.journal_place(s)=="","下一步在店里，地图不往旧磅房指")
	g._apply_access({"large":false,"ink":false,"quiet_motion":false,"show_keys":false})
	key(KEY_E)
	check(desk.focus_btn.get_meta("intent")=="guest:engineer","键盘可以聚焦到场的人")
	key(KEY_ENTER)
	check(desk.guest=="engineer" and not s.records.flags.has("heard"),"先和工程师说话，不直接播放")
	await shot("record-engineer")
	await _see_person()
	key(KEY_ENTER)
	check(desk.sound.playing and not s.records.flags.has("heard") and not s.records.used.has("engineer"),"请人放片还没听到司机")
	g._background(true)
	var pos:float=desk.sound.get_playback_position()
	await create_timer(.24).timeout
	check(desk.sound.stream_paused and absf(desk.sound.get_playback_position()-pos)<.15,"失焦时停在原声，不结算")
	g._background(false)
	key(KEY_ESCAPE)
	check(not desk.needle.pending and not desk.sound.playing and not s.records.used.has("engineer") and "guest:engineer" in desk.allowed,"没听完可重新请他听")
	_button("guest:engineer")
	_button("engineer")
	await _hear_out(desk)
	var heard:String=desk.notes
	check("司机那份呢" in heard and "小满" not in heard,"工程师听到原话，不虚构同席的小满")
	await shot("record-heard")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_E)
	check(desk.visible and "guest:engineer" not in desk.allowed,"代听后重进，工程师当天不再代听")
	key(KEY_ESCAPE)
	check("报幕人" in _read("唱片匣") and s.records.journal_place(s)=="depot","代听过后记住下一个人和地点")
	s.records.route="seal"
	s.records.settled_on=s.records.trip
	var note:=_read("唱片匣")
	check("封存授权书" in note and "食堂" not in note and "配餐台" not in note,"取得授权书还没听到食堂的人托事")
	s.records.trip+=1
	s.records.flags.canteen_call=true
	note=_read("唱片匣")
	check("鱼行后街" in note and "配餐台左边" in note and "送水" not in note,"手记只指向能到达的食堂帮工")
	s.market.flags.canteen=true
	check("交一箱" not in _read("唱片匣") and "品质至少 60" not in _read("唱片匣"),"只帮食堂交过箱，不能猜出收餐条件")
	s.records.flags.meal_terms=true
	check("品质至少 60" in _read("唱片匣") and "交一箱" not in _read("唱片匣"),"交过货，下一步是带餐")
	s.trade.rain_reply=0
	check("收旧货的捡的" not in _read("黑雨衣"),"不虚构雨衣客的消息来源")
	s.trade.memories.rain_return={"asked":false}
	check("卖给" not in _read("黑雨衣"),"没问过就不补写杯子来历")
	s.trade.memories.rain_return.asked=true
	check("卖给" in _read("黑雨衣"),"追问后记得杯子去向")
	s.records.flags.request=true
	key(KEY_E)
	_button("guest:xiaoman")
	await shot("food-ask")
	key(KEY_ESCAPE)
	check(s.records.contract<0,"小满开口后可以推迟")
	_button("guest:xiaoman")
	_button("contract")
	check(s.records.contract>s.day.day and "contract" not in desk.allowed,"当面约好下个船日，不能连点交餐")
	key(KEY_ESCAPE)
	check("guest:xiaoman" not in desk.allowed,"没到交货日，小满还没回来")
	key(KEY_ESCAPE)
	s.day.day=s.records.contract
	var meal:String=s.inv.add("meal","bag",71,"留饭")
	s.inv.items[meal].personal=true
	var second:String=s.inv.add("meal","kitchen",72,"晚饭")
	var money:int=s.day.cash
	key(KEY_E)
	_button("guest:xiaoman")
	check("contract" not in desk.allowed,"没带出后厨的餐食不能交给小满")
	key(KEY_ESCAPE)
	check(second!="" and s.inv.move(second,"bag")=="","实际装饭")
	_button("guest:xiaoman")
	await shot("food-here")
	_button("contract")
	check(desk.focus_btn.get_meta("intent","")=="keep_meals","取走自留餐食前允许反悔")
	_look_locked("小满来拿自留饭")
	await shot("food-hold")
	key(KEY_ESCAPE)
	check(s.inv.items.has(meal) and not desk._food_quote,"取消交餐不改库存")
	_button("contract")
	s.inv.items[meal].order_tags=["meal"]
	_button("deliver_meals")
	check(s.inv.items.has(meal) and s.day.cash==money,"交餐前新增订单标记，重新核对")
	_button("guest:xiaoman")
	_button("contract")
	_button("deliver_meals")
	desk._act("deliver_meals")
	check(not s.inv.items.has(meal) and s.day.cash==money+110,"明确确认后才交餐收款")
	key(KEY_ESCAPE)
	check("guest:xiaoman" not in desk.allowed,"领餐后不会再来取第二份")
	key(KEY_ESCAPE)
	await _full_room()

func _hear_out(desk)->void:
	var deadline:=Time.get_ticks_msec()+15000
	while desk.needle.pending and Time.get_ticks_msec()<deadline: await process_frame
	check(not desk.needle.pending and not desk.sound.playing,"实际录音自然结束")

func _full_room()->void:
	# 单独拼出五位来客都到齐的存档截面，核对同屏选人和重逢前后的实际出场者。
	var s=g.s
	var desk=g.record_desk
	var r=s.records
	r.route="invite"
	r.flags.invited=true
	r.flags.asked=true
	r.flags.erase("filled")
	r.used.erase("engineer")
	s.market.flags.erase("reunion")
	check(s.inv.add("turntable","shelf",86,"夜市")!="","五位来客时已有唱机")
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	key(KEY_E)
	if desk.page=="deck": _button("shop")
	var stage=desk.controls.get_node_or_null("Visitors")
	if not stage:
		check(false,"五位来客出场")
		return
	var last:=0.
	check(stage.people.size()==5,"重逢前只见小满、报幕人、酒吧老板、工程师和收藏家")
	for person in stage.people.values():
		var rect:Rect2=person.get_global_rect()
		check(rect.position.x>last and rect.end.x<1550.,"每人独立可点，热区不互相盖住")
		last=rect.end.x
	await shot("full-studio")
	_button("guest:announcer")
	stage=desk.controls.get_node_or_null("Visitors")
	check(stage!=null and stage.actors.has("xiaoman") and not stage.actors.has("liang") and not r.flags.has("joined"),"老梁还没找回来，不会凭空出现")
	await shot("invitation")
	key(KEY_ESCAPE)
	s.market.flags.reunion=true
	_button("guest:announcer")
	stage=desk.controls.get_node_or_null("Visitors")
	check(stage!=null and stage.actors.has("liang") and "invite" in desk.allowed,"团聚后老梁和小满一起到")
	await shot("after-reunion")
	_button("invite")
	check(desk.sound.playing and not r.flags.has("joined"),"未到尾声谁也没签名")
	await _hear_out(desk)
	check(r.flags.has("joined") and "invite" not in desk.allowed,"关门听片只登记一次")
	key(KEY_ESCAPE)
	_button("guest:collector")
	check(not r.flags.has("private") and "private" in desk.allowed,"收藏家先开口")
	_button("private")
	check(desk.sound.playing and not r.flags.has("private"),"收藏家刚坐下还没有评价")
	await _hear_out(desk)
	check(r.flags.has("private") and r.in_hand(s),"收藏家只听，原件留下")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await _market()
	await _held_goods()
	await _market_stock()
	await _record()
	g.queue_free()
	await create_timer(.22).timeout
	print("Record visit ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<36))
