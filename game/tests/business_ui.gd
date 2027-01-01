extends SceneTree
## The real ledger, with deterministic stock and no player save. -- --shots captures the same views.
const Main=preload("res://main.gd")
var game
var errors:=0
var views:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,msg:String) -> void:
	if ok: return
	push_error(msg)
	errors+=1

func hit(cmd:String) -> void:
	for b in game.panel._choices:
		if b.get_meta("intent","")==cmd and b.is_visible_in_tree() and not b.disabled:
			var e:=InputEventMouseButton.new()
			e.position=b.get_global_rect().get_center()
			e.global_position=e.position
			e.button_index=MOUSE_BUTTON_LEFT
			for state in [true,false]:
				e.pressed=state
				root.push_input(e,true)
			return
	check(false,"No active action "+cmd)

func key(code:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	for state in [true,false]:
		e.pressed=state
		root.push_input(e,true)

func view(path:String,snap:="") -> void:
	game.show_page(path.get_slice("/",0),path.get_slice("/",1))
	var p=game.panel
	views+=1
	var leak:=preload("res://tests/visible_copy.gd").leak(p)
	check(leak.is_empty(),path+" 暴露内部编号 "+leak)
	if path=="skills/pick":
		var notes:=PackedStringArray()
		for node in p.card.find_children("*","Label",true,false): notes.append(node.text)
		check("能挑开锁舌" in notes and "秒" not in "".join(notes),"手艺写能做什么，不预报开锁秒数")
	if path=="industry/item:water":
		check(p.card.find_children("*","Label",true,false).any(func(l):return "原水  →  瓶装水" in l.text),"供水台区分原料和成品")
	var buttons:=[]
	var labels:=[]
	for node in p.card.get_children():
		if not node is Control or not node.visible: continue
		if node is Button:
			for other in buttons:
				check(not node.get_rect().intersects(other.get_rect()),path+" overlapping actions: "+node.text+"/"+other.text)
			buttons.append(node)
		elif node is Label and node.autowrap_mode==TextServer.AUTOWRAP_OFF and node.text!="":
			var r:Rect2=node.get_rect()
			var sz:Vector2=node.get_minimum_size()
			if node.horizontal_alignment==HORIZONTAL_ALIGNMENT_RIGHT: r.position.x=r.end.x-sz.x
			if node.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER: r.position.x=r.get_center().x-sz.x*.5
			r.position.y=r.get_center().y-sz.y*.5
			r.size=sz
			for other in labels:
				check(not r.grow(-5).intersects(other[1].grow(-5)),path+" overlapping values: "+node.text+"/"+other[0])
			labels.append([node.text,r])
		check(node.get_rect().end.x<=p.card.size.x+1 and node.get_rect().end.y<=p.card.size.y+1,path+" bounds "+str(node.get_rect()))
	if path.begins_with("market/"):
		var returns:=buttons.filter(func(b):return b.get_meta("intent","")=="back")
		check(returns.size()<=1,path+" 同一页只留一个返回入口")
		if path=="market/freight" and p.s.market.inbound.is_empty() and p.s.inv.list_at("freight").is_empty():
			check(not labels.any(func(v):return "品质" in v[0] or "成色" in v[0]),"看船期时没有验过货")
			check(buttons.any(func(b):return b.get_meta("intent","")=="market/freight:lumber" and "木板×3" in b.accessibility_name and "25 G" in b.accessibility_name and "品质" not in b.accessibility_name),"读出木板这批的量和价，验货留在南堤")
		if path=="market/freight:lumber" and p.s.market.inbound.is_empty():
			check(labels.any(func(v):return "预计" in v[0] and "到港" in v[0]) and not labels.any(func(v):return "品质" in v[0]),"确认页只按船期报到港时间")
			var safe=root.gui_get_focus_owner()
			check(safe is Button and safe.text=="先不订" and returns.is_empty(),"预付前回车返回补给船")
	for b in buttons:
		if b.text.is_empty(): continue
		var r:Rect2=b.get_rect()
		r.position.x=r.get_center().x-b.get_minimum_size().x*.5
		r.size.x=b.get_minimum_size().x
		for other in labels:
			check(not r.grow(-2).intersects(other[1].grow(-5)),path+" action masks text: "+b.text+"/"+other[0])
	if snap=="" or DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	var dir:=OS.get_environment("FOG_TRAIL_SHOTS")
	if dir=="": dir=ProjectSettings.globalize_path("res://../build/business-ui").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	var suffix:="-150" if p.large_type else "-100"
	check(root.get_texture().get_image().save_png(dir.path_join(snap+suffix+".png"))==OK,snap)

func stock_review(s)->void:
	var p=game.panel
	var m=s.market
	var history:Array=m.history
	var targets:Dictionary=m.targets
	m.history=[]
	m.targets={}
	await view("market/gaps","gaps-none")
	hit("market/goals")
	check(p.arg=="goals","empty stock check leads to targets")
	var shipments:Array=s.flow.deliveries
	s.flow.deliveries=[{"kind":"cloth","eta":s.day.day+1},{"kind":"cloth","eta":s.day.day}]
	m.history=[{"cloth:60":1,"cloth:45":1,"cloth:1":1,"raw:1":1,"lamp:1":1,"metal:1":2,"wire:1":2,"tin:1":2,"watch:1":1}]
	var rows:Array=m.stock_plan(s,true)
	var cloth:=rows.filter(func(r):return r.kind=="cloth")
	check(cloth[0].arrivals.is_empty() and cloth[1].arrivals.size()==2 and cloth[2].arrivals.is_empty(),"incoming stock allocated once to eligible grades")
	check(cloth[1].need==2,"uncollected items are not usable")
	for large in [false,true]:
		p.large_type=large
		await view("market/gaps","gaps-live")
		for node in p.card.get_children():
			if node is Label:
				for source in m.SOURCES.values():
					check(source not in node.text,"gaps must not expose scavenging locations")
		hit("market/gaps:1:0")
		check(p.arg=="gaps:1:0","shortage pages")
		await view("market/gaps:1:0","gaps-pending")
		var pending:=false
		for node in p.card.get_children():
			if node is Label and node.text=="待入库": pending=true
		check(pending,"pending is not counted as ready")
		hit("market/goals")
		key(KEY_ESCAPE)
		check(p.arg=="gaps:1:0","return to the same shortage page")
		hit("market/gaps:0:1")
		check(p.arg=="gaps:0:1","reveal covered targets")
		await view("market/gaps:0:1","gaps-ready")
		hit("market/goals")
		hit("market/gaps:0:1")
		check(p.arg=="gaps:0:1","return to the same ready tab")
		hit("market/gaps:0:0")
		hit("market/goals")
		key(KEY_ESCAPE)
		check(p.arg=="gaps","return to stock check")
	s.flow.deliveries=shipments
	m.history=history
	m.targets=targets

func shared_orders(s)->void:
	var saved:Dictionary=s.market.orders
	var modern:bool=s.flow.modern
	var stage:String=s.flow.stage
	var rank:int=s.flow.rank
	s.flow.stage="trading"
	s.flow.rank=3
	var sample:String=s.inv.add("distilled","bag",60,"蒸馏样品")
	var was_large:bool=game.panel.large_type
	s.flow.modern=true
	s.market.orders={}
	for k in ["a","b"]:
		s.market.orders[k]={"id":k,"name":"街坊" if k=="a" else "邮局","kind":"cloth","min_q":60,"qty":2,"deposit":12,"total":72,"due":s.day.day+int(k=="b")}
	var lot:=[]
	for n in 3: lot.append(s.inv.add("cloth","shelf",82,"一批"))
	for large in [false,true]:
		game.panel.large_type=large
		await view("market/counter:a","order-split")
		var allocation:={}
		for b in game.panel._choices:
			var cmd:String=b.get_meta("intent","")
			if cmd.begins_with("market/counter:"): allocation[cmd]=b.accessibility_name
		check("3 / 2" in allocation.get("market/counter:a","") and "3 / 2" in allocation.get("market/counter:b",""),"both contracts see the same physical stock, neither has been submitted")
		hit("market/counter:b")
		hit("market/tags:b")
		await view("market/tags:b:0:0","tag-order")
		hit("order_item/"+lot[0])
		hit("order_item/"+lot[1])
		check(s.market.locked(s,s.market.orders.b).size()==2,"mark selected IDs")
		hit("order_item/"+lot[1])
		check(s.market.locked(s,s.market.orders.b).size()==1,"undo one mark at a time")
		hit("order_item/"+lot[0])
		check(s.market.locked(s,s.market.orders.b).is_empty() and s.inv.items.has(lot[0]),"removing marks leaves stock")
		key(KEY_ESCAPE)
		check(game.panel.arg=="counter","return to order board")
	for uid in lot: s.inv.remove(uid)
	var date:int=s.day.day
	s.market.orders={}
	for d in [14,18,22]:
		s.day.day=d
		var o:Dictionary=s.market.offer(s)
		s.market.orders[o.id]=o
	var water:String=s.inv.add("water_large","bag",52,"供水台")
	check(water!="","water detail fixture")
	s.inv.items[water].quality=100.
	s.inv.items[water].proof=3
	for large in [false,true]:
		game.panel.large_type=large
		await view("market/counter:lab","order-board")
		await view("market/tags:lab:0:0","order-raw")
		hit("market/tags:lab:0:1")
		check(game.panel.arg=="tags:lab:0:1","water pagination")
		await view("market/tags:lab:0:1","order-volume")
		hit("order_item/"+water)
		check(s.market.locked(s,s.market.orders.lab).size()==1,"mark water by vessel")
		hit("order_item/"+water)
		await view("market/tags:clinic:0:0","order-multiple")
		hit("market/tags:clinic:1:0")
		check(game.panel.arg=="tags:clinic:1:0","second line selected")
	s.day.day=date
	s.inv.remove(water)
	s.inv.remove(sample)
	s.flow.rank=rank
	s.flow.stage=stage
	s.market.orders=saved
	s.flow.modern=modern
	game.panel.large_type=was_large

func hit_staff(worker:String) -> void:
	var a=game.s.industry
	var d=game.s.day
	var cash:int=d.cash
	game.show_page("industry","staff")
	hit("industry/staff:"+worker+":0")
	hit("work/shift:"+worker)
	check(worker in a.duty.values() and d.cash==cash-a.crew[worker].pay,"shift for the selected employee")

func transfer_reviews(s) -> void:
	s.day.day=16
	var water:String=s.inv.add("water","bag",80,"食堂")
	var original:String=s.inv.add("ledger","bag",92,"磅房")
	for large in [false,true]:
		game.panel.large_type=large
		await view("market/canteen","canteen-return")
		var focus=root.gui_get_focus_owner()
		check(focus is Button and focus.text=="返回","捐水前默认留在手里")
		check(game.panel.card.find_children("*","Label",true,false).any(func(l):return "缺两瓶水" in l.text and "0 / 2" not in l.text),"食堂只说还缺多少水")
		key(KEY_ENTER)
		check(s.inv.items.has(water) and s.market.given==0,"回车不捐水")
		await view("market/pass:ledger","handoff")
		focus=root.gui_get_focus_owner()
		check(focus is Button and focus.text=="留着","交出原件前默认留着")
		check(game.panel.card.find_children("*","Label",true,false).any(func(l):return "收走原件" in l.text),"交接前说明原件去向")
		key(KEY_ENTER)
		check(game.panel.arg=="canteen" and s.inv.items.has(original),"回车回食堂，原件还在")

func legacy_watch()->void:
	var hud=game.hud
	var saved=hud.s
	var sample:=Main.Session.new()
	hud.s=sample
	sample.day.shop="open"
	sample.trade.queue.append({"name":"陈渡"})
	sample.trade.patience=9.
	hud.refresh(false)
	check(hud.interact.visible and "陈渡" in hud.interact.text and "秒" not in hud.interact.text,"提醒有人等候，不报离开的秒数")
	sample.day.shop="closed"
	sample.day.raid="away"
	sample.run.remaining=32.
	hud.refresh(false)
	check(hud._on_watch(hud._watch_center()) and not hud._on_watch(Vector2.ZERO) and "0:32" in hud.accessibility_name,"旧怀表只在看表和读屏时给出读数")
	hud.refresh(true,"pack")
	check(hud._on_watch(Vector2(800,57)) and not hud._on_watch(Vector2(1484,87)),"包内只认移动后的怀表")
	hud.refresh(true,"pause")
	check(not hud._on_watch(hud._watch_center()) and hud.accessibility_name=="","暂停收起旧表")
	sample.flow.modern=true
	hud.refresh(false)
	check(not hud._on_watch(hud._watch_center()) and hud.accessibility_name=="","今版没有第二只表")
	hud.s=saved
	hud.refresh(false)

func run() -> void:
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	legacy_watch()
	var s=game.s
	var a=s.industry
	var m=s.market
	var p=game.panel
	p.quiet_motion=true
	s.day.day=8
	s.day.post(12345,"零售","陶叔")
	s.day.exposure=9
	m.flags.landed=true
	for buyer in m.PARTNERS:
		m.introduce(s,buyer,"海燕双轨唱片机")
		m.partners[buyer].next=8
	a.levels={"waterworks":2,"leafhouse":1,"brewery":2,"clinic":1,"crafts":1,"customs":1}
	for id in ["陈渡","林岚","周禾","沈棠","许澄"]: m.legend[id]=true
	for person in a.candidates(s).slice(0,5):
		check(a.execute(s,"hire:"+person.id)=="","staff fixture")
	s.day.day+=1
	for n in 6:
		var id:String=s.inv.add("raw","kitchen",88,"公寓水箱")
		if n==0: check(a.execute(s,"pick:water:"+id)=="","water plan")
	a.execute(s,"schedule:beer:40:need")
	for n in 2: s.inv.add("beer","shelf",89,"酒坊")
	m.history=[{"water:1":2,"raw:1":5,"cloth:1":4,"beer:40":3,"lamp:1":1}]
	game._sync(true)
	game.step(.55)
	await view("market/counter","counter-empty")
	for buyer in ["bar","clerk","engineer"]:
		var o:Dictionary=m.partner_offer(s,buyer)
		check(m.execute(s,"accept:"+o.id)=="","order fixture")
		if buyer=="bar": await view("market/counter","counter-one")
	await stock_review(s)
	await shared_orders(s)
	var first:String=m.orders.keys()[0]
	for large in [false,true]:
		p.large_type=large
		await view("market/counter","counter")
		hit("market/counter:"+m.orders.keys()[1])
		check(p.arg.ends_with(m.orders.keys()[1]),"selected order")
		hit("market/counter:"+first)
		hit("deal/lock:"+first)
		check(m.locked(s,m.orders[first]).size()==1,"reserve once")
		hit("deal/free:"+first)
		check(m.locked(s,m.orders[first]).is_empty(),"withdraw once")
		for tab in ["buyers","partner:tailor","offer","stock","expand","canteen","gaps","goals","books","margins","shortages","archive","workdays","forecast","freight","freight:lumber","freight:charter"]:
			await view("market/"+tab,tab.replace(":","-"))
		var cancel_cash:int=s.day.cash
		await view("market/freight:lumber")
		key(KEY_ENTER)
		check(p.arg=="freight" and s.day.cash==cancel_cash and m.inbound.is_empty(),"放弃预付，回到船期，尚未付款")
		for tab in ["queue","line:brewery::automation","item:water","review","automation","repair","fields","plot:0","sites","site:customs","garden","lab","accounts","rota","staff","hire","hire::1"]:
			await view("industry/"+tab,tab.replace(":","-"))
		await view("industry/automation")
		hit("industry/line:brewery::automation")
		key(KEY_ESCAPE)
		check(p.arg=="automation","line settings return")
		hit("industry/line:waterworks::automation")
		hit("industry/item:water::from_auto")
		key(KEY_ESCAPE)
		check(p.arg=="line:waterworks::automation","materials return to selected machine")
		key(KEY_ESCAPE)
		check(p.arg=="automation","machine return to source tab")
		await view("industry/staff")
		var id:String=a.crew.keys()[0]
		hit("industry/staff:"+id+":0")
		hit("industry/confirm:"+id)
		key(KEY_ESCAPE)
		check(p.arg.begins_with("staff") and a.crew.has(id),"dismiss cancelled")
		for tab in ["pick","warm","assembly"]: await view("skills/"+tab,"skills-"+tab)
		for tab in ["rack","stock","mail","parts","claims"]: await view("desk/"+tab,"desk-"+tab)
		await view("settle","settle")
	var worker:String=a.crew.keys()[1]
	hit_staff(worker)
	await view("industry/review")
	hit("work/submit")
	check(a.plans.is_empty() and a.receipts.rows.size()==1,"one submitted plan")
	await view("industry/review","receipt")
	var bill:Dictionary=m.waybill(s,"lumber")
	var before:int=s.day.cash
	await view("market/freight:lumber")
	hit("deal/freight:lumber:"+str(bill.arrival))
	check(s.day.cash==before-bill.total,"prepaid")
	for n in 10: await view("market/freight")
	check(s.day.cash==before-bill.total,"preview without recharging")
	await view("market/freight","paid")
	s.day.day=bill.arrival
	m._arrival(s)
	await view("market/freight","arrived")
	check(s.inv.list_at("freight").size()==8,"delivery")
	for n in 2: check(m.execute(s,"lock:"+first)=="","prepared delivery")
	var statement:=preload("res://shop/statement.gd").forecast(s)
	check(statement.late==2,"only missing orders default")
	await view("settle","settle-orders")
	m.settle(s)
	check(statement.cash==s.day.cash and statement.rep==s.day.rep,"night forecast includes packed orders")
	await transfer_reviews(s)
	game.queue_free()
	await create_timer(.4).timeout
	print("Ledger: %d views, %d errors"%[views,errors])
	quit(int(errors>0))
