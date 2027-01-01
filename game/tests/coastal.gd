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
	preload("res://tests/visible_copy.gd").review(root,name,check)
	var leak:=preload("res://tests/visible_copy.gd").leak(g.panel)
	check(leak.is_empty(),name+" 暴露内部编号 "+leak)
	if g.panel.page=="quay":
		check(g.panel._choices.is_empty() and g.panel.card.find_children("*","Button",true,false).is_empty(),name+" 栈桥不叠操作表")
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

const Trip=preload("res://tests/pilot_approach.gd")
const Shore=preload("res://world/quay.gd")
const Coast=preload("res://shop/coastal.gd")

func start_sea(date:=8,rank:=7,large:=false,deep:=false)->void:
	g.command("new")
	s=g.s
	g._apply_access({"show_keys":false,"quiet_motion":true,"large":large,"ink":deep})
	g.world.markers=false
	g.panel.instant=true
	s.flow.stage="trading"
	s.flow.rank=rank
	s.flow.flags.sale_days=1
	s.market.flags.shop_rank=rank
	s.inv.opening_kit=false
	s.day.cash=4000
	s.level=1
	s.feet=Vector2(524,615)
	fresh(date)
	g._sync(true)

func _farewell(label:String)->void:
	print(label," ",checks," checks, ",errors," failed")
	g.queue_free()
	await process_frame
	await create_timer(.4).timeout
	quit(int(errors>0))

func _visit(port:String)->bool:
	var cash:int=s.day.cash
	var stock:Dictionary=s.inv.items.duplicate(true)
	var arrived:=Trip.visit(g,port)
	check(arrived,"掌舵并系缆到 "+port+"，停在 "+g.panel.page+" / "+s.coast.landing)
	check(stock==s.inv.items and (port=="" or cash==s.day.cash),"靠岸不收走货或预扣运费")
	if arrived and port!="": g.panel.card.set_process(false)
	return arrived

func _altered(field:String,value:Variant)->void:
	var data:Dictionary=s.dump()
	data.coast[field]=value
	check(not Session.new().restore(data),"拒读不符的 "+field+" "+str(value).left(35))

func run()->void:
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	start_sea(2,1)
	await process_frame
	for section in ["coast","local_trade"]:
		var broken:Dictionary=s.dump()
		broken.erase(section)
		check(not Session.new().restore(broken),"不能补造缺失的账册 "+section)
	check(not g.world.places.has("pilot"),"没有修船前不显示舷梯")
	key(KEY_P)
	hit("page/shop_rank")
	g.command("coast")
	check(g.panel.page=="shop_rank" and not g.world.goal,"手机不传送")
	g.command("back")
	g.panel.clear()
	start_sea()
	var c=s.coast
	for rank in 8: check(c.capacity(rank)==[0,0,0,1,2,2,3,3][rank],"分级")
	var code:String=Coast.tide(s,s.day.day)
	var kinds:={"L":"lantern","R":"wine","T":"watch"}
	var ids:={}
	for k in kinds:
		var uid:String=s.inv.add(kinds[k],"bag",80,"本店手作")
		check(uid!="","货带在身上 "+k)
		if not uid:
			await _farewell("Coastal")
			return
		s.inv.items[uid].cost=25
		ids[k]=uid
	var spare:String=s.inv.add(kinds[code[0]],"shelf",80,"留在店里")
	check(c.offer(s,ids.L).is_empty() and not c.land(s,"","L"),"柜台位置不登艇、不报价")
	check(g.world.places.has("pilot") and c.dock_open(s) and not c.launch_ready(s),"从远处看见船，需要走过去")
	for obsolete in ["coast","coast/sea","voyage/local","voyage/sign","voyage/deal:L","pilot/land","pilot/hoist","quay/board"]:
		g.command(obsolete)
		check(not g.panel.visible and c.landing=="" and not c.voyage and s.day.cash==4000,"无远程入口 "+obsolete)
	g.show_page("coast","sea")
	g.show_page("pilot")
	g.show_page("quay")
	check(not g.panel.visible,"外部入口不穿墙")
	var baseline:=4000
	var expected:=0
	if not _visit(code[0]):
		await _farewell("Coastal")
		return
	snapshot("空手刚靠岸")
	_altered("landing","home")
	_altered("foot",0)
	_altered("foot",1.5e5)
	var arrival:Dictionary=s.dump()
	arrival.world.x=500
	check(not Session.new().restore(arrival),"外港和柜台不能同时占用")
	for i in 3:
		var port:String=code[i]
		if i and not _visit(port):
			await _farewell("Coastal")
			return
		var uid:String=ids[port]
		check(c.offer(s,uid).is_empty() and not c.by_customer(s),"舷梯上不成交")
		await shot("shore-"+port)
		g.command("shop/shop")
		g.command("night")
		g.command("bag")
		g.command("pause")
		check(g.panel.page=="pause","外港可从系统暂停")
		g.command("back")
		check(g.panel.page=="quay" and c.landing==port and c.foot==Coast.BOARD,"暂停恢复仍站在原地")
		if not Trip.meet(g):
			check(false,"走到眼前的买家 "+port)
			await _farewell("Coastal")
			return
		var table=g.panel.card.trade
		check(not c.offer(s,spare) and spare not in table.items,"只能交易带来的货")
		await shot("meet-"+port)
		if i==0:
			check(Trip.offer(g,uid),"当面报价")
			var stale:Dictionary=table.quote.duplicate(true)
			s.inv.items[uid].q-=1
			check(c.sell(s,stale)!="" and s.day.cash==baseline and s.inv.items.has(uid),"同一件品相发生变化，旧报价失效")
			g.panel.card.advance(.01)
			check(not table.quote,"去掉作废报价")
			s.inv.items[uid].q+=1
			check(Trip.offer(g,uid),"重新询价")
			g._background(true)
			key(KEY_E)
			g._background(false)
			check(not table.quote and s.inv.items.has(uid) and s.day.cash==baseline,"失焦收回原件")
			check(Trip.offer(g,uid),"可再次议价")
			key(KEY_ESCAPE)
			check(table.visible and not table.quote and s.inv.items.has(uid) and not c.voyage,"反悔不成交")
		if not Trip.offer(g,uid):
			check(false,"实物谈价 "+port)
			await _farewell("Coastal")
			return
		var shown_row:Dictionary=table.quote.duplicate(true)
		check(shown_row.row.current and shown_row.fare==15,"顺潮与泊位费")
		await shot("price-"+port)
		snapshot("未接受的报价不保存")
		key(KEY_E)
		expected+=shown_row.net
		check(c.voyage and c.visited()==code.left(i+1) and s.day.cash==baseline+expected and not s.inv.items.has(uid),"收钱当场交原件 "+port)
		if not c.voyage:
			await _farewell("Coastal")
			return
		check(c.sell(s,shown_row)!="" and s.day.cash==baseline+expected and c.offer(s,spare).is_empty(),"撤掉重复收钱机会")
		for n in 26: g.panel.card.advance(.04)
		if i==0:
			await shot("gift-"+port)
			var kind:String=Coast.PORTS[port]["return"]
			key(KEY_E)
			check(c.voyage.gift.get("kind")==kind and c.take_gift(s,kind)!="","收下一件回礼后不能再取")
		else: check(c.gifts(s).is_empty(),"一趟只有一份回礼")
		key(KEY_ESCAPE)
		snapshot("已付现 "+port)
		for field in ["received","fare","uid","special","current","craft","kind","source"]:
			var missing:Dictionary=s.dump()
			missing.coast.voyage.rows[i].erase(field)
			check(not Session.new().restore(missing),"拒绝残缺交割 "+field)
		var early:Dictionary=s.dump()
		early.coast.voyage.rows[i].received+=1
		check(not Session.new().restore(early),"伪造款额")
		early=s.dump()
		early.coast.voyage.gift.uid=spare
		check(not Session.new().restore(early),"伪造回礼")
		if i:
			var repeat:Dictionary=s.dump()
			repeat.coast.voyage.rows[i].uid=repeat.coast.voyage.rows[0].uid
			check(not Session.new().restore(repeat),"重复货号")
	var bonus:int=c.bonus(c.voyage.rows,7)
	if not _visit(""):
		await _farewell("Coastal")
		return
	check(not c.voyage and c.receipt.route==code and c.receipt.cost==75 and c.receipt.won,"只记发生过的航线、成本与航旗")
	check(c.pennants==[code] and c.trips==1 and c.earned==expected+bonus and s.day.cash==baseline+c.earned,"实收、泊位费与联运奖各一次")
	check("小满" not in c.letter(s),"陌生时不替小满说话")
	s.trade.clues["met:foley"]=true
	check("小满" in c.letter(s) and "录音" not in c.letter(s),"见过但未录音")
	s.trade.clues.erase("met:foley")
	snapshot("亲自返港")
	var prior:int=s.day.cash
	c.morning(s)
	check(s.day.cash==prior and s.inv.items.has(spare),"次日不再代收钱或交货")
	await _farewell("Coastal")
