extends "res://tests/conversation_paths_019.gd"
## 控制营业日与站位。回访从真实名单抽取，问话、撤回、交货走柜台输入。
const Book=preload("res://story/journal.gd")
const Grid=preload("res://ui/sale_grid.gd")

func _entry_text(s)->String:
	var before:Dictionary=s.dump()
	var rows:=Book.new().collect(s)
	check(before==s.dump(),"翻手记不替老雷回答")
	for row in rows:
		if row.title=="黑雨衣": return row.body
	return ""

func _visiting(s,date:int)->int:
	g.panel.clear()
	g._freeze(false)
	s.day.day=date
	s.day.shop="fresh"
	s.day.hour=7
	s.flow.report.clear()
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	s.prepare_counter()
	g._sync(true)
	return s.trade.queue.find_custom(func(v):return v.id=="rain_return")

func _meet_again(s,date:int,kind:String)->bool:
	var at:=_visiting(s,date)
	check(at>=0,"黑雨衣带着自己的来由上门 "+kind)
	if at<0: return false
	preload("res://tests/shop_gesture.gd").open(g)
	at=s.trade.queue.find_custom(func(v):return v.id=="rain_return")
	check(at>=0 and s.trade.queue[at].kind==kind,"开门仍是原来那一位 "+kind)
	if at<0: return false
	s.trade.queue.push_front(s.trade.queue.pop_at(at))
	return _till()

func _offer(s,uid:String,mouse:bool,proof:bool)->void:
	_choose("goods")
	for i in 24: g.step(1./60.)
	var grid=root.gui_get_focus_owner()
	check(g.panel.page=="retail" and grid is Grid,"看实物再决定")
	if not grid is Grid: return
	if mouse:
		var at:Vector2=grid._clip.position+grid._grid_point(s.inv.items[uid])+Vector2.ONE*grid._grids.shelf.step*.5-Vector2(0,grid._scroll)
		click(at)
	else:
		for i in grid._stock.size():
			if grid._cursor==uid: break
			key(KEY_RIGHT)
		key(KEY_SPACE)
	check(g.panel.sale_ids==[uid] and s.inv.items.has(uid),"选中原件")
	if proof:
		check("录下证词" in grid._quote.notice and "丢饭碗" in grid.accessibility_description,"选中后仍讲清录音的风险")

func _branch(answer:int,ask_cup:bool,sell_cup:bool,ask_why:bool,sell_cell:bool)->void:
	var s=_day(4)
	g._apply_access({"show_keys":false,"instant":true,"quiet_motion":true,"large":answer==2,"ink":answer==2})
	g.world.markers=false
	if not _open("rain") or not _till(): return
	_choose("rain_answer/%d"%answer)
	_read()
	check("铜缝" in g.panel._spoken and "邱平" not in g.panel._spoken,"陌生人认得镜腿")
	_choose("conclude")
	check("邱平" not in _entry_text(s),"没有提前认人")
	var cup:String=s.inv.add("cup","shelf",55,"旧街")
	if not _meet_again(s,8,"cup"): return
	check(s.trade.RAIN_MEMORY[answer] in g.panel._spoken,"还记得老雷当时的口气")
	if ask_cup:
		_choose("more")
		_read()
		check("邱平" in g.panel._spoken and "铁管" in g.panel._spoken and "派车单" not in g.panel._spoken,"问起伤手那晚才听到敲管声")
		if answer==0: await shot("rain-cup")
	if sell_cup:
		_offer(s,cup,false,false)
		key(KEY_ENTER)
	else: _choose("dismiss")
	check((not s.inv.items.has(cup))==sell_cup,"问话不代收款")
	var note:=_entry_text(s)
	check(("敲铁管" in note)==ask_cup and ("买了杯子" in note)==sell_cup,"手记分开记录问话和买卖")
	check(_visiting(s,9)<0,"没去过旧货摊，暂没有录音机")
	s.records.counter.visited=true
	if not (ask_cup or sell_cup):
		check(_visiting(s,10)<0,"没做买卖也没打听，不上门托事")
		return
	var at:=_visiting(s,10)
	check(at>=0,"问过杯子或卖过后，旧货商有了来往")
	if at<0: return
	s.trade.queue.push_front(s.trade.queue.pop_at(at))
	check(s.trade.open(s.day)=="" and s.trade.early_close(s.day)=="" and not s.trade.memories.has("rain_statement"),"没打招呼就关门不算见面")
	check("作证" not in _entry_text(s),"排进名单不提前记证词")
	var cell:String="" if not sell_cell else s.inv.add("cell","shelf",58,"旧街")
	if not _meet_again(s,11,"cell"): return
	check(("你卖我的" in g.panel._spoken)==sell_cup and "丢饭碗" in g.panel._spoken,"先说清录音代价，不凭空添交易")
	if answer==2: await shot("rain-question")
	if ask_why:
		_choose("more")
		_read()
		check("换班" in g.panel._spoken and "透析" in g.panel._spoken and "派车单" in g.panel._spoken,"老雷与两户人家的难处")
		if answer==2: await shot("rain-statement")
	var before:int=s.day.cash
	if sell_cell:
		_offer(s,cell,true,true)
		key(KEY_ESCAPE)
		_read()
		check(s.day.cash==before and s.inv.items.has(cell) and not s.trade.memories.has("rain_statement"),"撤回不录音")
		var clone=_restore(s)
		check(clone.trade.current().kind=="cell" and clone.trade.current().get("heard",false)==ask_why,"同版续上这次谈话")
		_offer(s,cell,false,true)
		if answer==2: await shot("rain-confirm")
		click(Grid.KEYS.get_center())
		g.command("sell_group")
		check(s.day.cash>before and not s.inv.items.has(cell),"卖出才收款")
		check(s.day.log.filter(func(line):return "按下红键" in line).size()==1,"成交一次，证词一次")
	else:
		_choose("goods")
		key(KEY_ESCAPE)
		_read()
		_choose("dismiss")
		check(s.day.cash==before,"没电池不收钱")
	var saved=_restore(s)
	note=_entry_text(saved)
	check(("透析" in note)==ask_why and ("敲铁管" in note)==ask_cup,"两次追问不相互代替")
	check(("按下红键" in note)==sell_cell and ("没卖成" in note)!=sell_cell,"没卖电池不捏造拒绝或口供")
	var invalid:Dictionary=saved.dump().duplicate(true)
	invalid.records.counter.visited=false
	check(not Session.new().restore(invalid),"没有夜市来往拒读")
	invalid=saved.dump().duplicate(true)
	invalid.trade.memories.rain_statement.erase("asked")
	check(not Session.new().restore(invalid),"不能代猜是否听了证词原委")
	invalid=saved.dump().duplicate(true)
	invalid.trade.memories.erase("rain_return")
	check(not Session.new().restore(invalid),"证词缺少问杯的来由拒读")
	check(_visiting(s,12)<0,"不重复索取电池")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	await process_frame
	await _branch(0,true,false,true,false)
	await _branch(1,false,true,false,true)
	await _branch(2,true,true,true,true)
	await _branch(2,false,false,false,false)
	print("Raincoat story ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<100))
