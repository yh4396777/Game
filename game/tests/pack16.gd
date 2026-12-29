extends SceneTree
## Real inventory, sale quotes and commits in an isolated session. No saves.
const Main=preload("res://main.gd")
const KeyMap=preload("res://ui/keymap.gd")
const Session=preload("res://core/session.gd")
const Grid=preload("res://pack/grid.gd")
const Sale=preload("res://ui/sale_grid.gd")
const Pack=preload("res://ui/pack_panel.gd")
const T=preload("res://ui/theme.gd")
var checks:=0
var failed:=0

class Host extends Control:
	signal command(op:String)
	signal preview(kind:String)
	var s
	var sale_ids:Array=[]
	var show_keys:=true

func _initialize() -> void:
	run.call_deferred()

func check(value:bool,note:String) -> void:
	checks+=1
	if value: return
	failed+=1
	push_error(note)

func shot(label:String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var dir:=ProjectSettings.globalize_path("res://../build/cast-qa").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir.path_join(label+".png"))

func tap(panel,where:Vector2,button:=MOUSE_BUTTON_LEFT,double:=false) -> void:
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=where
		ev.pressed=down
		ev.double_click=double
		ev.button_index=button
		panel._gui_input(ev)

func run() -> void:
	var host:=Host.new()
	root.add_child(host)
	host.size=Vector2(1600,900)
	host.s=Session.new()
	host.s.start(2)
	await _pack(host)
	_restock(host)
	await _sale(host,500)
	await _sale(host,350)
	await _warnings(host)
	host.free()
	await _keys()
	print("PACK16 ",checks," checks ",failed," failures")
	quit(1 if failed else 0)

func _pack(host) -> void:
	var s=host.s
	s.flow.fresh(s)
	var inv=s.inv
	check(inv.dimensions("bag")==Vector2i(5,4) and inv.limit()==25000,"starter")
	s.flow.walk(s)
	var pack:=Pack.new()
	host.add_child(pack)
	pack.setup(inv,"opening_box","旧街木箱",T.FONT)
	pack.connect_actions(s,Callable())
	await shot("opening-box")
	key(KEY_E)
	key(KEY_E)
	pack._process(.5)
	var item:Dictionary=inv.list_at("opening_box").front()
	pack._center_on(item.id)
	tap(pack,pack._pointer,MOUSE_BUTTON_RIGHT)
	check(not pack._menu.is_empty() and pack._menu[0][0]=="move","context pickup")
	tap(pack,pack._menu_origin+Vector2(80,24))
	check(inv.items[item.id].loc=="bag","pickup through context menu")
	pack._take_all()
	inv.finish_run(true)
	check(s.flow.complete(s),"kit fits the starter bag")
	var original_id:=""
	for piece in inv.list_at("bag"):
		if piece.kind=="open_plate":
			original_id=piece.id
			check(inv.move(original_id,"kitchen")=="","keep the original sign")
		else: inv.remove(piece.id)
	var raw:String=inv.add("raw","bag",45,"河")
	var cap:String=inv.add("cap","bag",51,"街")
	check(inv.items[cap].x==1 and inv.items[cap].y==0,"L notch")
	pack.setup(inv,"bag","背包",T.FONT)
	pack.connect_actions(s,Callable())
	var area:Rect2=pack._grids.bag.area
	check(pack._select_cells(Rect2(area.position+Vector2(65,0),Vector2(65,65)),"bag")==[cap],"notch box")
	check(pack._windows.gear.rect.size==pack._windows.bag.rect.size and not pack._windows.gear.rect.intersects(pack._windows.bag.rect),"two windows")
	# Keep the bag pinned at a different scale while opening a cabinet.
	tap(pack,pack._windows.bag.pin_rect.get_center())
	pack._windows.bag.scale=1.5
	pack._remember()
	pack.setup(inv,"kitchen","副柜",T.FONT)
	pack.connect_actions(s,Callable())
	pack._windows.kitchen.scale=.8
	pack._layout_windows()
	check(pack._windows.bag.pin and pack._grids.bag.step==98 and pack._grids.kitchen.step==52,"two scales")
	var original:Dictionary=inv.items[raw].duplicate()
	pack._center_on(raw)
	pack._pick(raw)
	pack._rot=Grid.mirror(pack._rot)
	pack._pointer=pack._grids.kitchen.area.end-Vector2(10,10)
	pack._drop()
	check(inv.items[raw]==original and pack._held=="" and pack._grids.bag.step==98,"cross-scale rollback")
	check(not pack._can_restock(),"opening cannot restock")
	s.flow.stage="trading"
	s.level=1
	s.feet.x=420
	check(not pack._can_restock(),"sale area is manual")
	s.level=2
	check(not pack._can_restock(),"stale floor access denied")
	pack.setup(inv,"bag","背包",T.FONT)
	pack.connect_actions(s,Callable())
	check(pack._can_restock(),"upper floor")
	check(pack._windows.bag.scale==1. and not pack._windows.bag.pin,"scene layout isolation")
	check(inv.hold(cap)=="" and inv.equip(cap)=="" and inv.held=="" and not inv.owned().any(func(i):return i.id==cap),"real equipment")
	check(s.wearing_glasses() and inv.add("shades","bag",42,"港口")=="","the opening pair cannot be duplicated")
	for kind in ["boots","raincoat","gloves","compass"]:
		check(inv.equip(inv.add(kind,"bag",42,"港口"))=="","wear "+kind)
	for k in ["coffee","fitting","electronic","energy","filter","pipe","seal","distilled","rainwater","disc_night"]: inv.add(k,"bag",42,"街")
	inv.hold(raw)
	var card:String=inv.add("card","bag",51,"旧街")
	var b:String=inv.add("card","bag",51,"旧街")
	inv.items[card].cost=35
	check(inv.merge_stack(card,b)=="" and inv.stack(card).size()==2,"merge")
	var copied=JSON.parse_string(JSON.stringify(inv.dump()))
	check(inv.restore(copied) and inv.stack(card).size()==2 and inv.held==raw,"reload")
	check(inv.split_stack(card)=="" and inv.stack(card).size()==1 and inv.purchase_price(card)==-1,"split")
	inv.items[raw].cost=60
	check(inv.purchase_price(raw)==60,"purchase price")
	inv.items[raw].material="P00001"
	check(inv.purchase_price(raw)==-1,"production basis is not a purchase")
	pack._center_on(raw)
	pack._hover_id=raw
	pack._hover_time=.25
	await shot("pack-gear")
	inv.items[raw].lock=true
	check(inv.tidy("bag")=="" and inv.items[raw].x==0,"lock")
	inv.items[raw].erase("lock")
	inv.items[raw].order="tomorrow"
	check(inv.transfer([raw],"kitchen",true,s,"bag").moved==0 and inv.held==raw,"restock leaves an order tag alone")
	check(inv.move(raw,"shelf")=="" and inv.held=="","manual placement overrides soft mark")
	check(inv.move(raw,"bag")=="" and inv.hold(raw)=="" and inv.discard(raw)=="" and inv.held=="","discard soft mark")
	check(inv.move(original_id,"bag")=="" and inv.add("open_plate","bag",22,"街边")=="","retrieve same sign")
	check(inv.discard(original_id)!="" and inv.items.has(original_id),"story original")
	inv.hold(card)
	pack._batch=[card,original_id]
	pack._show_menu(card)
	tap(pack,pack._menu_origin+Vector2(60,48*pack._menu.size()-24))
	check(pack._hint.contains("不能丢弃") and pack._menu.is_empty() and inv.items.has(card) and inv.held==card,"no mixed discard confirmation")
	check(inv.discard_batch([card,original_id])!="" and inv.items.has(card) and inv.items.has(original_id),"mixed discard is atomic")
	pack._batch=[card,b]
	pack._show_menu(card)
	pack._menu_action("discard")
	check(floori((pack._pointer.y-pack._menu_origin.y)/48)==1,"discard defaults to the safe option")
	var select_all:=InputEventKey.new()
	select_all.ctrl_pressed=true
	select_all.keycode=KEY_A
	select_all.pressed=true
	pack._input(select_all)
	check(pack._batch==[card,b],"select all cannot change confirmed quantity")
	check(pack._menu[0][0]=="destroy" and inv.move(b,"kitchen")=="","move after confirmation opens")
	pack._menu_action("destroy")
	check(inv.items.has(card) and inv.items[b].loc=="kitchen" and inv.held==card,"recheck full selection at commit")
	check(inv.move(b,"bag")=="" and inv.discard_batch([card,b])=="" and not inv.items.has(card) and not inv.items.has(b) and inv.held=="","discard both and release hand")
	inv.remove(original_id)
	for k in 4: check(inv.upgrade_bag()=="","upgrade")
	check(inv.bag_offer()=={} and inv.dimensions("bag")==Vector2i(9,8),"max")
	var current:Dictionary=inv.dump()
	for field in current:
		var missing:=current.duplicate(true)
		missing.erase(field)
		check(not inv.restore(missing) and inv.dump()==current,"拒绝缺少库存字段 "+field)
	for field in current.field:
		var missing:=current.duplicate(true)
		missing.field.erase(field)
		check(not inv.restore(missing) and inv.dump()==current,"拒绝缺少外出记录 "+field)
	pack.free()

func _restock(host) -> void:
	var s=host.s
	s.flow.fresh(s)
	s.flow.stage="trading"
	s.day.raid="fresh"
	var inv=s.inv
	var pack:=Pack.new()
	host.add_child(pack)
	pack.setup(inv,"bag","背包",T.FONT)
	pack.connect_actions(s,Callable())
	var ids:=[]
	for i in 12: ids.append(inv.add("seal","bag",50,"到货"))
	for i in 15: inv.add("card","kitchen",50,"存货")
	inv.rename_bin("私人柜")
	check(inv.bin_name()=="私人柜" and inv.can_restock(s,"bag"),"a title cannot change location permissions")
	for dest in ["bag","shelf","store"]:
		check(inv.transfer(ids,dest,true,s,"bag").moved==0,"never target "+dest)
	s.level=1
	s.feet.x=640
	check(inv.transfer(ids,"kitchen",true,s,"bag").moved==0,"sales area blocked")
	s.feet.x=977
	check(not pack._can_restock() and inv.can_restock(s,"bag"),"old floor window invalid, backyard accessible")
	s.day.raid="away"
	check(not inv.can_restock(s,"bag"),"outdoors blocked")
	s.day.raid="fresh"
	s.level=2
	inv.hold(ids.back())
	var last:Dictionary=inv.items[ids.back()].duplicate()
	pack._batch=ids.duplicate()
	pack._target=ids.front()
	pack._menu_action("stock")
	check(pack._hint.contains("副柜补了 9 件，还剩 3 件") and inv.list_at("kitchen").size()==24 and inv.list_at("shelf").is_empty(),"partial restock goes only to the ordinary cabinet")
	check(inv.items[ids.back()]==last and inv.held==ids.back() and inv.list_at("bag").size()==3,"rejected items and hand unchanged")
	var one:String=inv.add("card","bag",50,"通行卡")
	check(inv.transfer([one],"kitchen",true,s,"bag").moved==1 and inv.occupied("kitchen").size()==24,"merge before searching free cells")
	check(inv.restore(JSON.parse_string(JSON.stringify(inv.dump()))) and inv.bin_name()=="私人柜","bin title survives load")
	inv.set_mark([ids.back()],"personal",true)
	inv.remove(ids.front())
	check(inv.transfer([ids.back()],"kitchen",true,s,"bag").moved==0 and inv.held==ids.back(),"personal reserve")
	pack.free()

func _sale(host,budget:int) -> void:
	var s=host.s
	s.flow.fresh(s)
	var inv=s.inv
	T.large=budget==350
	var guest:={"id":"test","name":"街坊","budget":budget,"seller":false,"story":false,
		"qty":1,"kind":"beef","food_or_drink":true,"min_q":1,"rate":105,"preference":1.25/1.1,"line":"吃的喝的都成。"}
	s.day.shop="open"
	s.trade.queue=[guest]
	s.trade.event_driven=true
	s.trade.serving=true
	s.trade.patience=59
	host.sale_ids.clear()
	inv._catalog.beef.price=80 if budget==500 else 72
	inv._catalog.bread.price=72
	inv._catalog.juice.price=97
	var ids:=[]
	var stock:=[["beef","bag"],["juice","bag"],["bread","shelf"],["beef","kitchen"]] if budget==500 else [["beef","bag"],["bread","shelf"],["beef","shelf"],["juice","kitchen"]]
	for row in stock:
		ids.append(inv.add(row[0],row[1],28,"店内"))
	inv.items[ids[0]].cost=55
	check(inv.purchase_price(ids[0])==55 and inv.purchase_price(ids[3 if budget==500 else 2])==-1,"T09 only the bought can has a cost")
	inv.hold(ids[0])
	var before:int=s.day.cash
	var commands:=[]
	var on_command:=func(cmd):
		if cmd=="sell_group": commands.append(s.trade.sell_group(s,host.sale_ids))
	host.command.connect(on_command)
	var grid:=Sale.new()
	grid.setup(host)
	var all:=Rect2(0,0,1800,2200)
	if not grid._grids.has("bag"): tap(grid,grid._clip.position+grid._headers.bag.get_center())
	grid._select(grid._box_ids(all))
	grid._select(grid._box_ids(all))
	check(host.sale_ids==ids,"repeat box de-duplicates in grid order")
	tap(grid,grid._clip.position+grid._headers.bag.get_center())
	check(host.sale_ids==ids and not grid._grids.has("bag"),"collapse retains selection")
	if budget==500:
		check(grid._quote.price==420 and grid._quote.error=="","105+95+105+115")
	else:
		tap(grid,grid.CONFIRM.get_center())
		check(commands.is_empty() and s.day.cash==before and inv.held==ids.front(),"block excess")
		tap(grid,grid.TRIM.get_center())
		check(grid._quote.price==285 and host.sale_ids==ids.slice(0,3),"reverse to budget")
		tap(grid,grid.TRIM.get_center())
		check(host.sale_ids==ids and commands.is_empty(),"undo trim")
		tap(grid,grid.TRIM.get_center())
	await shot("sale-"+str(budget))
	tap(grid,grid.CONFIRM.get_center(),MOUSE_BUTTON_RIGHT)
	check(commands.is_empty() and s.day.cash==before and not host.sale_ids.is_empty(),"right click cannot submit a sale")
	tap(grid,grid.CONFIRM.get_center())
	tap(grid,grid.CONFIRM.get_center(),MOUSE_BUTTON_LEFT,true)
	check(commands==[""] and inv.held=="" and s.day.cash==before+(420 if budget==500 else 285),"one group sale")
	host.command.disconnect(on_command)
	grid.free()

func _warnings(host) -> void:
	var s:=Session.new()
	host.s=s
	s.new_game(23)
	s.flow.stage="trading"
	s.day.shop="open"
	s.trade.patience=s.trade.WAIT
	s.trade.event_driven=true
	s.trade.queue=[{"id":"keeper","name":"旅店掌柜","kind":"meal","both":true,"budget":500,"seller":false,"story":false,"line":"有吃的和水吗？"}]
	check(s.trade.start_service()=="","serve food and water")
	var meal:String=s.inv.add("meal","bag",50,"旧街")
	var bottle:String=s.inv.add("water","shelf",50,"送货")
	var spare:String=s.inv.add("water","kitchen",50,"备用")
	s.inv.items[meal].personal=true
	s.inv.items[bottle].order_tags=["water"]
	s.inv.items[bottle].proof=2
	s.inv.items[spare].proof=1
	s.market.orders={
		"water":{"id":"water","kind":"water","name":"陶叔","min_q":1,"qty":1,"due":4,"deposit":10,"total":40},
		"meal":{"id":"meal","kind":"meal","name":"食堂","min_q":1,"qty":1,"due":3,"deposit":25,"total":75}}
	host.sale_ids.clear()
	var grid:=Sale.new()
	grid.setup(host)
	grid._select([bottle])
	check(grid._quote.notice=="订单标记 1 件","spare covers the order")
	grid._select([spare])
	check(grid._quote.notice=="卖出后，陶叔的水还差 1 瓶　·　订单标记 1 件" and grid._quote.items.size()==2,"whole sale depletes the last eligible spare")
	await shot("sale-one-risk")
	grid._select([meal])
	check(grid._quote.error=="" and grid._quote.items.size()==3 and grid._quote.notice=="卖出后，陶叔的水还差 1 瓶　·　食堂的口粮还差 1 份　·　订单标记 1 件　·　自留 1 件","actual order shortages and soft marks from all cabinets")
	await shot("sale-mixed-risk")
	grid._select([spare],true)
	check(grid._quote.items.size()==2 and not host.sale_ids.has(spare),"deselect releases the spare")
	var can:String=s.inv.add("beef","bag",50,"晚餐")
	grid._requote()
	check(can!="" and grid._quote.items.size()==2 and not host.sale_ids.has(can),"unselected food is not automatically added")
	check(s.trade.sell_group(s,host.sale_ids)=="" and s.inv.items.has(spare) and s.market.orders.size()==2,"soft sale leaves both contracts open")
	grid.free()

func key(code:Key) -> void:
	var k:=InputEventKey.new()
	k.keycode=code
	for down in [true,false]:
		k.pressed=down
		root.push_input(k,true)

func _keys() -> void:
	var game:=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.panel.quiet_motion=true
	game.command("pause")
	game.command("keymap")
	check(game.panel.page=="keymap","pause opens bindings")
	var view=game.panel.card.find_children("*","Control",true,false).filter(func(n):return n is KeyMap).front()
	await shot("scene-keymap")
	tap_view(view._buttons[KEY_C])
	key(KEY_P)
	check(view._waiting==KEY_C and KeyMap.resolve(KEY_P)==KEY_P,"reserved key conflict")
	key(KEY_G)
	check(view._waiting==0 and KeyMap.resolve(KEY_G)==KEY_C and KeyMap.resolve(KEY_C)==0,"translated camera key")
	check(KeyMap.hint(KEY_C,"切换镜头",true)=="G  切换镜头" and KeyMap.hint(KEY_C,"切换镜头",false)=="切换镜头","prompts follow bindings and hidden keys")
	tap_view(view._buttons[KEY_A])
	key(KEY_Z)
	var ev:=InputEventKey.new()
	ev.keycode=KEY_Z
	check(InputMap.action_has_event("harbor_left",ev),"remapped movement")
	var saved:Dictionary=game._snapshot().settings
	KeyMap.restore({})
	game._apply_access(JSON.parse_string(JSON.stringify(saved)))
	check(KeyMap.resolve(KEY_G)==KEY_C and KeyMap.resolve(KEY_Z)==KEY_A,"binding persistence")
	tap_view(view._buttons[KEY_D])
	key(KEY_ESCAPE)
	check(game.panel.page=="keymap" and not view._waiting,"escape cancels capture")
	game.command("back")
	game.command("back")
	var camera:bool=game.world.follow
	key(KEY_C)
	check(game.world.follow==camera,"previous camera key unbound")
	key(KEY_G)
	check(game.world.follow!=camera,"new camera key works")
	game.panel.large_type=true
	game.command("pause")
	game.command("keymap")
	await shot("scene-keymap-large")
	KeyMap.restore({})
	game._apply_access({})
	game.free()

func tap_view(b:Button) -> void:
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=b.get_global_rect().get_center()
		ev.global_position=ev.position
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		root.push_input(ev,true)
