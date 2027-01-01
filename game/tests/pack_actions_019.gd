extends "res://tests/trade_019.gd"
## Exercise modern UI transactions using the live catalog and an isolated run.
const Stock=preload("res://shop/supplies.gd")
const Box=preload("res://ui/delivery.gd")
var g
var p

func _new() -> void:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.market.flags.shop_rank=3
	s.day.day=9
	s.day.cash=5000
	s.inv.opening_kit=false
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	_at(524)
	# Avoid carrying the opening monologue into later-day screenshots.
	for frame in 40: g.step(.1)

func _at(x:int,level:=1) -> void:
	g.s.level=level
	g.s.feet=Vector2(x,765-150*level)
	g._sync(true)
	g.step(.6)

func _pack(loc:="bag") -> void:
	g.show_page("pack",loc)
	p=g.panel.pack
	check(p!=null and p._loc==loc,"open "+loc)

func _mouse(at:Vector2,button:=MOUSE_BUTTON_LEFT,ctrl:=false) -> void:
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=at
		e.global_position=at
		e.button_index=button
		e.ctrl_pressed=ctrl
		e.pressed=down
		root.push_input(e,true)

func _item(id:String,ctrl:=false) -> void:
	p._center_on(id)
	_mouse(p.get_global_transform()*p._pointer,MOUSE_BUTTON_RIGHT,ctrl)

func _ops(id:String) -> Array:
	p._clear()
	_item(id)
	var ops:Array=p._menu.map(func(row):return row[0])
	check(not ops.has("inspect") and not ops.has("rotate"),"no detail or rotation in context menu")
	return ops

func _action(op:String) -> void:
	var row:int=p._menu.find_custom(func(entry):return entry[0]==op)
	check(row>=0,"available "+op+" "+str(p._menu))
	if row>=0: _mouse(p.get_global_transform()*(p._menu_origin+Vector2(78,24+48*row)))

func _shot(label:String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/pack-actions-"+label+".png")==OK,"shot "+label)

func _drag(grid,a:Vector2,b:Vector2,reverse:=false) -> void:
	var e:=InputEventMouseButton.new()
	e.pressed=true
	e.button_index=MOUSE_BUTTON_RIGHT if reverse else MOUSE_BUTTON_LEFT
	e.position=a
	grid._gui_input(e)
	var m:=InputEventMouseMotion.new()
	m.position=b
	grid._gui_input(m)
	for i in 160: grid._process(1./60.)
	e.position=b
	e.pressed=false
	grid._gui_input(e)

func _sale() -> void:
	_new()
	var s=g.s
	s.trade.queue=[{"id":"test","name":"街坊","budget":500,"seller":false,"story":false,"qty":1,
		"kind":"beef","food_or_drink":true,"min_q":1,"rate":105,"preference":1.25/1.1,"line":"吃的喝的都成。","offers":[]}]
	check(s.trade.open(s.day,s.market.orders)=="" and s.trade.start_service()=="","T06 live service")
	var ids:=[]
	for row in [["beef","bag"],["juice","bag"],["bread","shelf"],["beef","kitchen"]]:
		ids.append(s.inv.add(row[0],row[1],28,"店内"))
	s.inv.items[ids.front()].cost=55
	s.inv.hold(ids.front())
	g._sync(true)
	g.step(.55)
	var counter=g.world.closeup
	check(counter._shown.has("bread") and counter._bays.any(func(b):return b.density>0),"T06 bread on counter")
	await _shot("before")
	var tray:=PackedByteArray()
	if DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args():
		tray=counter._stock.get_viewport().get_texture().get_image().get_data()
		check(not tray.is_empty(),"T06 rendered display layer")
	g.show_page("dialog")
	g.show_page("retail")
	var grid=g.panel.get_children().filter(func(node):return node is Grid).front()
	for repeat in 2:
		grid._scroll_by(-grid._end)
		_drag(grid,grid._clip.position+grid._grids.bag.area.position+Vector2(3,1),grid._clip.get_rect().end-Vector2(16,2))
		check(g.panel.sale_ids==ids,"T06 repeat box "+str(g.panel.sale_ids))
	grid._scroll_by(-grid._end)
	var area:Rect2=grid._grids.bag.area
	_drag(grid,grid._clip.position+area.position+Vector2.ONE,grid._clip.position+area.end-Vector2.ONE,true)
	check(g.panel.sale_ids==ids.slice(2),"T06 right drag removes only bag")
	_drag(grid,grid._clip.position+area.position+Vector2.ONE,grid._clip.position+area.end-Vector2.ONE)
	check(g.panel.sale_ids.size()==4 and ids.all(func(id):return g.panel.sale_ids.has(id)),"T06 reselect bag")
	grid._scroll_by(grid._end)
	var selected:Array=g.panel.sale_ids.duplicate()
	var total:=0
	for uid in ids: total+=s.trade.unit_offer(s.inv,uid)
	check(total>0 and total<=500 and grid._quote.price==total and grid._quote.error=="","T06 real quote "+str(grid._quote))
	check(s.trade.unit_offer(s.inv,ids.front())==s.trade.unit_offer(s.inv,ids.back()),"same goods same quote")
	var where:Vector2=grid._clip.position+grid._headers.kitchen.get_center()-Vector2(0,grid._scroll)
	_mouse(where)
	check(not grid._grids.has("kitchen") and g.panel.sale_ids==selected and grid._quote.price==total,"T06 folded selection")
	await _shot("folded")
	var cash:int=s.day.cash
	_mouse(grid.CONFIRM.get_center())
	g.command("sell_group")
	check(s.day.cash==cash+total and s.inv.held=="" and ids.all(func(id):return not s.inv.items.has(id)),"T06 one payment")
	g.panel.clear()
	g._sync()
	g.step(.55)
	check(not counter._shown.has("bread") and not counter._bays.any(func(b):return b.density>0),"T06 refreshed counter")
	await _shot("after")
	if not tray.is_empty():
		var empty:PackedByteArray=counter._stock.get_viewport().get_texture().get_image().get_data()
		check(tray.size()==empty.size() and tray!=empty,"T06 pixels of counter goods changed")
	print("T06 real catalog total ",total)

func _details(id:String,purchased:bool) -> void:
	for compact in [false,true]:
		var plan:Dictionary=p._detail_plan(g.s.inv.items[id],compact)
		var text:String=plan.title+" "+plan.first+" "+" ".join(plan.lines)
		check(("购入" in text)==purchased and "均价" not in text,"T09 price "+text)
		for banned in ["占用","占格","格子","宽度","高度","形状","1×1","1×2","2×1","2×2"]:
			check(banned not in text,"T09 dimensions "+text)

func _prices() -> void:
	_new()
	var s=g.s
	var inv=s.inv
	_at(Stock.DELIVERY_X)
	check(Stock.checkout(s,["beef","card","card"],0)=="","T09 live purchase")
	s.day.day=s.flow.deliveries[0].eta
	for uid in [1,2,3]: check(Stock.collect(s,uid,false)=="","T09 pickup "+str(uid))
	var bought:String=inv.list_at("bag").front().id
	var cards:Array=inv.list_at("bag").filter(func(i):return i.kind=="card").map(func(i):return i.id)
	var found:String=inv.add("beef","opening_box",inv.items[bought].q,"旧街木箱")
	_pack("opening_box")
	check(_ops(found)==["move"],"T09 loot menu")
	_action("move")
	check(inv.items[found].loc=="bag" and inv.items[found].home=="opening_box","T09 loot picked up")
	inv.finish_run(true)
	g.panel.clear()
	check(inv.purchase_price(bought)==Stock.STOCK.beef and inv.purchase_price(found)==-1,"T09 purchased only")
	check(inv.merge_stack(cards[0],cards[1])=="","T09 join")
	_pack()
	_details(bought,true)
	_details(found,false)
	_details(cards[0],false)
	check("split" in _ops(cards[1]),"T09 split menu")
	_action("split")
	for id in cards:
		check(inv.stack(id)==[id] and inv.purchase_price(id)<0,"T09 singleton")
		_details(id,false)
	check("split" not in _ops(cards[0]),"T09 no singleton split")
	p._clear()
	check("hold" in _ops(bought),"T09 carry")
	_action("hold")
	check(inv.held==bought,"held")
	_details(bought,true)
	_item(bought,true)
	check(inv.items[bought].loc=="kitchen" and inv.held=="" and inv.purchase_price(bought)==Stock.STOCK.beef,"T09 retain purchase on restock")
	g.panel.clear()

func _stock() -> void:
	_new()
	var s=g.s
	var inv=s.inv
	var ids:=[]
	for i in 12: ids.append(inv.add("seal","bag",50,"到货"))
	for i in 15: inv.add("card","kitchen",50,"存货")
	_pack()
	check("stock" not in _ops(ids[0]),"T11 no retail menu")
	p._clear()
	_item(ids[0],true)
	check(inv.list_at("bag").size()==12,"T11 retail shortcut blocked")
	_at(716,2)
	check(not p._can_restock(),"T11 stale level")
	g.panel.clear()
	_pack()
	check("stock" in _ops(ids[0]),"T11 upstairs menu")
	p._clear()
	var area:Rect2=p._grids.bag.area
	_drag(p,area.end-Vector2.ONE,area.position+Vector2.ONE)
	check(p._batch.size()==12,"T11 box 12")
	p._menu.clear()
	var old:Dictionary=inv.items[ids.back()].duplicate(true)
	inv.hold(ids.back())
	_item(ids.front(),true)
	check(p._hint.contains("副柜补了 9 件，还剩 3 件") and inv.list_at("kitchen").size()==24,"T11 partial "+p._hint)
	check(inv.items[ids.back()]==old and inv.held==ids.back() and inv.list_at("bag").size()==3 and not inv.list_at("shelf"),"T11 retain hand/pose")
	g.panel.clear()
	inv.remove(ids.front())
	_at(Stock.DELIVERY_X)
	check(Stock.checkout(s,["water_small"],0)=="","T11 order")
	s.day.day=s.flow.deliveries[0].eta
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	_at(Stock.DELIVERY_X)
	g.interact("delivery")
	await process_frame
	var box:Box=g.panel.get_node_or_null("DeliveryBox")
	check(box!=null,"T11 open delivery")
	if box:
		var item:Dictionary=box.rows[1]
		var at:Vector2=box.clip.position+box._origin(item)+(Vector2(box._cells(item)[0])+Vector2(.5,.5))*box.step-Vector2(0,box.top)
		_mouse(at,MOUSE_BUTTON_RIGHT,true)
		check(s.flow.deliveries.is_empty() and inv.list_at("kitchen").any(func(i):return i.kind=="water_small"),"T11 delivery Ctrl right")
	g.panel.clear()
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	for site in s.harbor.STREET_DOORS: s.harbor.shortcuts[site]=true
	check(s.enter("subway")=="","T11 enter black market")
	_at(760,0)
	_pack()
	var before:Dictionary=inv.dump()
	check("stock" not in _ops(ids.back()),"no market restock")
	p._clear()
	_item(ids.back(),true)
	check(not p._can_restock() and inv.dump()==before and p._hint.contains("到店里柜台后面，挑件货补进副柜"),"T11 black market blocked")
	g.panel.clear()

func _esc() -> void:
	var key:=InputEventKey.new()
	key.keycode=KEY_ESCAPE
	key.pressed=true
	root.push_input(key,true)

func _access() -> void:
	_new()
	var s=g.s
	var inv=s.inv
	var food:String=inv.add("beef","shelf",60,"陈列")
	var drink:String=inv.add("raw","bag",40,"水样")
	var probe:String=inv.add("tester_pro","bag",55,"专业检测器")
	var juice:String=inv.add("juice","bag",60,"果饮")
	var order:={"id":"food","kind":"beef","qty":1,"min_q":1,"name":"街坊","due":14,"total":95,"deposit":20}
	s.market.orders.food=order
	_pack("shelf")
	var ops:=_ops(food)
	check("move" in ops and "eat" in ops and "orders" in ops and "hold" not in ops and "stock" not in ops and "discard" not in ops,"03.18 display actions")
	_action("orders")
	_action("tag/food")
	check(s.market.tagged(inv.items[food],"food") and Lines.stock(inv,order)==1,"soft tag keeps stock")
	check("orders" in _ops(food),"remove order")
	await _shot("food")
	_action("orders")
	_action("tag/food")
	check(not s.market.tagged(inv.items[food],"food"),"removed order")
	check("orders" not in _ops(juice) and "test" not in _ops(juice),"no matching tag, no testing juice")
	check("test" in _ops(drink) and "drink" in _ops(drink) and "measure" not in _ops(drink),"water testing can report a flat battery alongside one drink option")
	check("cell" not in _ops(probe),"no replacement without a cell")
	var cell:String=inv.add("test_cell","bag",55,"电池")
	inv.items[cell].charge=0
	check("cell" not in _ops(probe),"depleted battery is not a replacement")
	g.panel.clear()
	_pack()
	check(p._primary(probe)=="","E also ignores depleted cells")
	inv.items[cell].charge=10
	check(p._primary(probe)=="cell","E offers a usable replacement")
	g.panel.clear()
	_pack("shelf")
	check("cell" in _ops(probe),"replacement after finding battery")
	_action("cell")
	_esc()
	check(g.panel.page=="pack" and not is_instance_valid(p._consumption) and inv.items.has(cell),"Esc closes action only")
	check("personal" in _ops(food),"marking")
	_action("personal")
	check(inv.items[food].personal and inv.sellable(inv.items[food]),"personal reserve remains sellable")
	_ops(food)
	_action("orders")
	_action("tag/food")
	check("move" in _ops(food),"prepare old menu")
	s.feet.x=1140
	_action("move")
	check(inv.items[food].loc=="shelf","old main case cannot reach new room")
	if inv.items[food].loc=="shelf":
		check(_ops(food).is_empty(),"no disabled cabinet menu")
		s.feet.x=524
		_ops(food)
		_action("move")
	check(inv.items[food].loc=="bag","nearby transfer")
	g.panel.clear()
	_at(716,2)
	_pack()
	check("stock" not in _ops(food),"personal not auto stocked")
	_action("personal")
	check("stock" in _ops(food),"soft order mark does not block restock")
	_action("stock")
	check(inv.items[food].loc=="kitchen" and s.market.tagged(inv.items[food],"food") and Lines.stock(inv,order)==1,"restock keeps original tagged UID")
	var b:String=inv.add("bread","bag",51,"货架")
	_ops(b)
	check(inv.move(b,"shelf")=="","parallel window moved item")
	_action("personal")
	check(not inv.items[b].get("personal",false),"old menu never marks a moved UID")
	g.panel.clear()
	var f=s.facilities
	check(f.buy(s,"cabinet")=="","buy storage plan")
	var parts:=[]
	for kind in ["metal","metal","screw","screw"]: parts.append(inv.add(kind,"bag",55,"原料"))
	check(f.place(s,"cabinet",parts,809,2,1,false)=="","install cabinet")
	var unit:="unit_%d"%f.serial
	var apple:String=inv.add("apple",unit,55,"二楼柜")
	_at(821,2)
	_pack(unit)
	var legal:=_ops(apple)
	check("stock" in legal and "move" in legal and "eat" in legal and "hold" not in legal,"nearby cabinet actions")
	s.feet.x=920
	_action("stock")
	check(inv.items[apple].loc==unit and _ops(apple).is_empty(),"expired cabinet menu")
	s.feet.x=821
	_item(apple,true)
	check(inv.items[apple].loc=="kitchen","actual installed cabinet as source")
	g.panel.clear()

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.panel.quiet_motion=true
	await _sale()
	_prices()
	await _stock()
	await _access()
	await process_frame
	print("Pack actions 019 ",checks," checks, ",failures," failures")
	quit(int(failures>0 or checks<230))
