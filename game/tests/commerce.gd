extends SceneTree
## In-memory sessions only. With -- --shots this also captures live panels.
const Main=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Save=preload("res://core/save_store.gd")
const Charter=preload("res://shop/charter.gd")
const Hold=preload("res://ui/charter.gd")
const Device=preload("res://shop/device.gd")
var passed:=0
var failed:=0

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,reason:String) -> void:
	if ok: passed+=1
	else:
		push_error("Commerce: "+reason)
		failed+=1

func fresh(date:int) -> Session:
	var s:=Session.new()
	s.day.day=date
	s.start(2)
	return s

func copy(s:Session) -> Session:
	var data: Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var restored:=Session.new()
	check(Save.new("qa_commerce_no_io")._valid(data) and restored.restore(data),"JSON roundtrip")
	return restored

func sleep_at_home(s:Session) -> void:
	s.inv.add("meal","kitchen",1,"晚餐")
	s.inv.add("water","kitchen",1,"晚餐")
	s.day.wait_until(22)
	check(s.close_day()=="","sleep at home")

func _service() -> bool:
	var s:=fresh(2)
	check(s.trade.queue.any(func(g): return g.get("purpose")=="夜班照明"),"dormitory")
	s.trade.open(s.day)
	s.market.opened(s)
	check(s.market.stock_plan(s).is_empty(),"no prescience")
	while s.trade.current().get("purpose","")!="夜班照明" and s.day.shop=="open":
		s.trade.dismiss(s.day)
	s.trade.start_service()
	s=copy(s)
	s.trade.start_service()
	check(s.trade.requested=={"lantern:1":1},"one expression")
	var light: String=s.inv.add("lamp","bag",50,"样灯")
	check(s.trade.quote(s.inv,s.inv.list_at("kitchen")[0].id)==0,"no off-purpose offers")
	check(s.trade.quote(s.inv,light)==34 and s.sell(light)=="","alternative solves the job")
	check(s.market.misses.is_empty() and s.market.partners.has("porter"),"no false shortage")
	if s.day.shop=="open": s.trade.early_close(s.day)
	check(s.market.partner_count(s)==0,"no premature offer")
	sleep_at_home(s)
	check(s.market.history==[{"lantern:1":1}],"skip and early close ignored")
	s.bench.trust.porter=-1
	check(s.market.partner_count(s)==0,"unresolved claim suspends only this buyer")
	s.bench.trust.porter=0
	var o: Dictionary=s.market.partner_offer(s,"porter")
	check(o.kind=="flashlight" and o.qty==2 and s.market.execute(s,"accept:"+o.id)=="","sign batch")
	check(s.market.execute(s,"accept:"+o.id)!="","no double deposit")
	s=copy(s)
	for n in 2:
		s.inv.add(o.kind,"shelf",60,"工坊")
		check(s.market.execute(s,"lock:"+o.id)=="","reserve one")
	var cash: int=s.day.cash
	s.day.day=o.due
	s.market.settle(s)
	s.market.settle(s)
	check(s.market.kept==1 and s.day.cash==cash+o.total-o.deposit and s.market.orders.is_empty(),"sealed box pays once")
	var g:={"purpose":"带兜雨衣","min_q":40}
	var coat:={"kind":"raincoat","q":75,"sewn":{"pocket":false,"seams":83}}
	check(s.trade.requirement(g,coat)!="","missing pocket")
	coat.sewn.pocket=true
	check(s.trade.requirement(g,coat)=="","pocket holds card")
	coat.sewn.seams=30
	check(s.trade.requirement(g,coat)!="","weak stitching")
	return true

func prepare(s:Session) -> Array:
	var a=s.industry
	a.levels.crafts=2
	s.market.flags.radio_craft=true
	s.market.legend["许澄"]=true
	a.execute(s,"hire:legend_scientist")
	sleep_at_home(s)
	check(a.execute(s,"shift:legend_scientist")=="","paid shift")
	check(a.execute(s,"repair:enabled")=="","instruction")
	var ids:=[]
	for q in [85,55,68,65]:
		var id:String=s.inv.add("scrap_radio","bag",q,"南堤")
		s.inv.items[id].cost=40 if q==68 else 11
		ids.append(id)
		var kit:String=s.inv.add("kit","bag",70,"回收件")
		s.inv.items[kit].cost=18
	return ids

func _night() -> bool:
	var s:=fresh(6)
	var ids:=prepare(s)
	var a=s.industry
	check(a.repair_plan(s).rows.size()==2,"two positions")
	a.used.crafts=s.day.day
	check(a.repair_plan(s).rows.is_empty(),"occupied daytime station")
	a.used.clear()
	s.trade.hold(s.inv,ids[3],"engineer")
	check(a.repair_plan(s).rows.size()==1,"kept original, costly batch and reserved stock excluded")
	s=copy(s)
	sleep_at_home(s)
	s=copy(s)
	var item: Dictionary=s.inv.items[ids[1]]
	check(item.kind=="receiver" and item.cost==29 and Device.state(item.device).runs and Device.state(item.device).clean,"working radio with same serial")
	check(s.inv.count_kind("kit")==3 and s.inv.count_kind("scrap_radio")==3,"single charge")
	check(s.market.options(s,"receiver").is_empty(),"tracked goods excluded from automatic packing")
	var radio:={"purpose":"港务台广播","min_q":1}
	check(s.trade.requirement(radio,item)!="","unheard broadcast")
	Device.listen(item.device,1)
	item.device.freq=936
	check(s.trade.requirement(radio,item)!="","old test does not count as tuned")
	Device.listen(item.device,1)
	check(s.trade.requirement(radio,item)=="","live programme")
	s.trade.queue=[{"id":"engineer","name":"退休工程师","kind":"receiver","min_q":1,"qty":1,
		"seller":false,"story":false,"line":"试机","more":"试试","offers":[],"budget":180}]
	s.trade.open(s.day)
	s.trade.start_service()
	check(s.trade.quote(s.inv,item.id,true)==0 and s.trade.quote(s.inv,item.id)>0,"manual counter only")
	check(s.sell(item.id)=="" and s.bench.outside.has(item.id) and not s.inv.items.has(item.id),"actual holding passes to buyer")
	s=copy(s)
	check(s.bench.outside[item.id].holder=="退休工程师","persist holder")
	return true

func _guard() -> bool:
	var s:=fresh(8)
	var ids:=[]
	var g:={"id":"keeper","name":"旅店掌柜","kind":"desk_fan","min_q":1,"qty":1,"line":"送风","more":"安静",
		"purpose":"客房通风","seller":false,"story":false,"offers":[],"budget":56}
	for q in [52,85]:
		var id:String=s.inv.add("desk_fan","shelf",q,"机厂")
		ids.append(id)
		check(s.bench.receive(s,id)=="","receive fan")
		Device.listen(s.bench.rack[id],1)
		check(s.bench.pack(s,id)=="","pack fan")
	s.trade.queue=[g]
	s.trade.open(s.day)
	s.trade.start_service()
	s=copy(s)
	check(s.trade.quote(s.inv,ids[0])==0 and s.trade.quote(s.inv,ids[1])>0,"same model, different high-speed sound")
	s.market.orders.demo={"id":"demo","name":"仓库","kind":"desk_fan","qty":1,"min_q":1,"due":10,"total":40,"deposit":0}
	check(s.market.execute(s,"lock:demo")!="" and s.market.locked(s,s.market.orders.demo).is_empty(),"order cannot silently take a tracked device")
	var bad:Dictionary=s.dump()
	bad.inventory.items[ids[1]].order="demo"
	check(not Session.new().restore(bad),"refuse forged device reservation")
	check(s.sell(ids[1])=="" and s.inv.items.has(ids[0]) and s.bench.outside.has(ids[1]),"only selected unit leaves")
	for tier in 7:
		for n in 6:
			s.day.exposure=[0,2,3,4,5,7,8][tier]
			var t:=Session.Trade.new()
			t.generate(s.day,n,{"radio_craft":true,"sewn":true,"fan_demo":true},s.market.orders)
			check(t.queue.size()==t.total and t.total in [tier+3,tier+4],"purpose stays inside quota")
	return true

func _cargo() -> bool:
	var s:=fresh(3)
	var m=s.market
	s.day.post(150,"零售","试算")
	check(m.execute(s,"freight:repairs:6")=="","first shipment")
	check(m.arrival_warning(s,{"kind":"wood","qty":2,"min_q":1,"due":5})=="","ignore unrelated shipment")
	check(m.arrival_warning(s,m.offer(s))!="","too late")
	for n in 3: sleep_at_home(s)
	check(m.flags.landed,"first arrival")
	check(m.execute(s,"charter:9:0000")!="","empty last locker first")
	for lot in s.inv.list_at("freight"): s.inv.remove(lot.id)
	var code:=Charter.encode({"turntable":[0,0,0],"kit":[1,2,0],"wire":[0,2,0]})
	var total: int=Charter.invoice(s.inv,code,9,Charter.grade(s,9)).total
	var cash: int=s.day.cash
	for malformed in ["","q000","00000000","00001000","0112x","0330"]:
		check(m.execute(s,"charter:9:"+malformed)!="" and s.day.cash==cash,"invalid layout "+malformed)
	check(m.execute(s,"charter:9:"+code)=="" and s.day.cash==cash-total,"one transfer")
	check(m.execute(s,"charter:9:"+code)!="" and s.day.cash==cash-total,"replayed purchase")
	s=copy(s)
	var bad: Dictionary=s.dump()
	bad.market.inbound.total+=1
	check(not Session.new().restore(bad),"tampered charter")
	for n in 3: sleep_at_home(s)
	var cost:=0
	for item in s.inv.list_at("freight"):
		cost+=int(item.cost)
		check([item.x,item.y,item.rot]==Charter.unpack(s.inv,code)[item.kind],"arrival cell")
	check(cost==total and s.market.last_load==code and s.market.inbound.is_empty(),"landed cost and layout")
	s.day.wait_until(18)
	s.enter("street")
	for item in s.inv.list_at("freight"): s.inv.move(item.id,"bag")
	s.finish(false)
	check(s.inv.count_kind("turntable")==0 and s.inv.list_at("freight").size()==3,"failed extraction")
	return true

func key(value:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=value
	for down in [true,false]:
		e.pressed=down
		root.push_input(e,true)

func mouse(point:Vector2,down:bool,button:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.position=point
	e.global_position=point
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)

func capture(name:String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for n in 3: await process_frame
	await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path("res://../build/commerce/").simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	check(root.get_texture().get_image().save_png(path.path_join(name+".png"))==OK,name)

func _panels() -> bool:
	var game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.panel.quiet_motion=true
	var s=game.s
	s.day.day=6
	s.day.post(250,"零售","试算")
	prepare(s)
	s.market.flags.landed=true
	for key_id in s.market.PARTNERS:
		s.market.introduce(s,key_id,"台灯")
		s.market.partners[key_id].next=6
	game._sync(true)
	game.step(0.55)
	game.command("industry/repair")
	await capture("repair")
	for page in ["counter","buyers","partner:bar","freight","freight:charter"]:
		game.command("market/"+page)
		await capture(page.replace(":","-"))
	var panel=game.panel
	var form=panel.card.get_children().filter(func(c): return c is Hold)[0]
	var cash: int=s.day.cash
	key(KEY_1)
	key(KEY_R)
	key(KEY_ESCAPE)
	check(form.held=="" and form.layout.is_empty() and panel.page=="market","cancel grab")
	var pos:Vector2=form.global_position
	mouse(pos+form.sample_rect(0).get_center(),true)
	mouse(pos+form.grid+Vector2(43,43),false)
	check(form.layout.has("turntable"),"pointer drag")
	key(KEY_4)
	key(KEY_ENTER)
	check(form.held=="cloth" and form.layout.size()==1,"refuse overlap")
	key(KEY_ESCAPE)
	key(KEY_2)
	key(KEY_DOWN)
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(form.layout.has("scrap_radio"),"keyboard load")
	key(KEY_6)
	key(KEY_DOWN)
	key(KEY_DOWN)
	key(KEY_RIGHT)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(form.layout.size()==3 and s.day.cash==cash,"complete preview")
	await capture("packed")
	var button:Vector2=form.price.get_global_rect().get_center()
	mouse(button,true)
	mouse(button,false)
	check(s.market.inbound.get("id")=="charter" and s.day.cash==cash-s.market.inbound.total,"commit shown invoice")
	await capture("paid")
	game.free()
	return true

func _run() -> void:
	for task in [_service,_night,_guard,_cargo,_panels]:
		if await task.call()!=true: check(false,"aborted "+task.get_method())
	await process_frame
	print("Commerce: %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))
