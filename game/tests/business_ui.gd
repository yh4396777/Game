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
	var dir:=ProjectSettings.globalize_path("res://../build/business-ui").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	var suffix:="-150" if p.large_type else "-100"
	check(root.get_texture().get_image().save_png(dir.path_join(snap+suffix+".png"))==OK,snap)

func hit_staff(worker:String) -> void:
	var a=game.s.industry
	var d=game.s.day
	var cash:int=d.cash
	game.show_page("industry","staff")
	hit("industry/staff:"+worker+":0")
	hit("work/shift:"+worker)
	check(worker in a.duty.values() and d.cash==cash-a.crew[worker].pay,"shift for the selected employee")

func run() -> void:
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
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
	game.queue_free()
	await create_timer(.4).timeout
	print("Ledger: %d views, %d errors"%[views,errors])
	quit(int(errors>0))
