extends SceneTree
## Real input paths and a JSON round trip at each irreversible transition.
const Session = preload("res://core/session.gd")
const Desk = preload("res://shop/stitch.gd")
const Ui = preload("res://ui/stitch.gd")
var s
var ui
var issues := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool,what: String) -> void:
	if ok: return
	issues+=1
	push_error(what)

func _shot(label: String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	await process_frame
	await RenderingServer.frame_post_draw
	var dir:=ProjectSettings.globalize_path("res://../build/stitch/").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	_check(root.get_texture().get_image().save_png(dir.path_join(label+".png"))==OK,"shot")

func _key(code: int) -> void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	ui.handle(e)

func _click(p: Vector2, down:=true) -> void:
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	ui.handle(e)

func _motion(p: Vector2, speed:=0.) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.velocity=Vector2(speed,0)
	ui.handle(e)

func _window() -> void:
	if ui: ui.free()
	ui=Ui.new()
	root.add_child(ui)
	ui.setup(s)

func _resume() -> bool:
	var saved=JSON.parse_string(JSON.stringify(s.dump()))
	var copy:=Session.new()
	if not copy.restore(saved):
		_check(false,"bad save at "+ui._phase())
		return false
	_key(KEY_ESCAPE)
	s=copy
	_window()
	return true

func _fresh() -> void:
	s=Session.new()
	s.start(31)
	s.skills.progress.assembly=0
	_window()

func _supplies() -> void:
	var id: String=s.inv.add("umbrella","bag",70,"雨巷公寓")
	s.inv.items[id].cost=5
	id=s.inv.add("cloth","bag",80,"衣柜")
	s.inv.items[id].cost=6
	_window()

func _keys() -> void:
	_fresh()
	_key(KEY_C)
	_check(not ui.armed and s.day.hour==7,"missing materials")
	await _shot("empty")
	_supplies()
	_key(KEY_R)
	_key(KEY_Q)
	_key(KEY_RIGHT)
	_key(KEY_C)
	_key(KEY_ESCAPE)
	_check(not ui.armed and s.day.hour==7 and s.inv.count_kind("umbrella")==1,"no scissors charge")
	_key(KEY_C)
	_key(KEY_TAB)
	_key(KEY_UP)
	_check(s.stitch.job.is_empty(),"ignore wrong cutting direction")
	_key(KEY_DOWN)
	_check(s.day.hour==8 and s.inv.count_kind("cloth")==0 and s.inv.count_kind("umbrella")==0,"charge once")
	_check(not s.stitch.job.cut[0] and s.stitch.job.cut[s.stitch.corners[0]],"change starting corner")
	_check(s.stitch.job.cut.has(true) and s.stitch.job.cut.has(false),"partial cut")
	var duplicate: Dictionary=s.dump()
	duplicate.stitch.job.inputs[0].id=duplicate.stitch.job.inputs[1].id
	_check(not Session.new().restore(duplicate),"reject duplicate input ID")
	if not _resume(): return
	for i in 55:
		if ui._phase()!="cut": break
		_key(KEY_SPACE)
	_check(ui._phase()=="pin","finish keyboard cut")
	_key(KEY_LEFT)
	for n in 3: _key(KEY_SPACE)
	_check(ui._phase()=="sew","finish keyboard clips")
	_key(KEY_UP)
	_key(KEY_BACKSPACE)
	_check(s.stitch.job.seam.size()==7,"undo stitch")
	for i in 45:
		if ui._phase()!="sew": break
		var idx: int=ui._index()
		var dir: Vector2=s.stitch.track[idx+1]-s.stitch.track[idx]
		var key:=KEY_DOWN if dir.y>0 else KEY_UP
		if absf(dir.x)>absf(dir.y): key=KEY_RIGHT if dir.x>0 else KEY_LEFT
		_key(key)
	_check(ui._phase()=="thread","finish keyboard seam")
	_key(KEY_RIGHT)
	_key(KEY_UP)
	_check(ui._phase()=="ready" and s.stitch.strength()==100,"full keyboard quality")
	_key(KEY_ENTER)
	_check(s.inv.count_kind("raincoat")==1 and s.day.hour==8 and s.skills.progress.assembly==1,"keyboard collect")
	var stock: Array=s.skills.available(s,["raincoat"])
	if stock.is_empty(): return
	_check(stock[0].sewn.seams==100 and stock[0].cost==11,"actual cost and seams")
	_check(s.stitch.collect(s)!="","cannot collect twice")
	var bad: Dictionary=s.dump()
	bad.inventory.items[stock[0].id].sewn.seams=105
	_check(not Session.new().restore(bad),"reject invalid finished seams")

func _constraints() -> void:
	_fresh()
	_supplies()
	var first: Dictionary=ui._first()
	var inputs: Array=ui._inputs()
	_check(s.stitch.cut(s,inputs,Vector2(300,0),0,[0])!="","outside cloth")
	s.inv.items[first.id].order="existing-order"
	_check(s.stitch.cut(s,inputs,Vector2.ZERO,0,[0])!="","reserved cloth")
	s.inv.items[first.id].erase("order")
	s.day.shop="open"
	_check(s.stitch.cut(s,inputs,Vector2.ZERO,0,[0])!="","no full operations at the counter")
	s.day.shop="closed"
	s.day.hour=17
	_key(KEY_C)
	_key(KEY_SPACE)
	_check(s.day.hour==18,"last job started before sunset")
	_check(s.day.wait_until(22)=="" and s.close_day()=="","mid-work overnight")
	if not _resume(): return
	_key(KEY_SPACE)
	_check(s.day.hour==7 and s.stitch.job.day==1,"continue tomorrow without another hour")

func _mouse() -> void:
	_fresh()
	_supplies()
	await _shot("layout")
	_click(Desk.CENTER)
	_motion(Desk.CENTER+Vector2(106,12))
	_click(Desk.CENTER+Vector2(106,12),false)
	_check(ui.at.x==106,"drag stencil")
	_click(Ui.TOOL.get_center())
	var line:=Desk.transform(Desk.CENTER+ui.at,0)*PackedVector2Array(Desk.OUTLINE)
	_click(line[0])
	_motion(line[1])
	ui._notification(Control.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var state: Dictionary=s.stitch.dump()
	_motion(line[2])
	_check(s.stitch.dump()==state,"lose focus with scissors")
	_click(line[1])
	for i in range(2,line.size()):
		_motion(line[i])
		if i==7: await _shot("cut")
	_click(line[-1],false)
	_check(ui._phase()=="pin","mouse scissors")
	if ui._phase()!="pin" or not _resume(): return
	await _shot("clip")
	_click(Desk.CENTER+ui._pocket())
	_motion(Desk.CENTER+Vector2(-65,95))
	_click(Desk.CENTER,false)
	_check(ui._pocket()==Vector2(-65,95),"pocket placement")
	for point in [1,0,2]:
		_click(Ui.BIN)
		_motion(ui._clip_at(point))
		_click(ui._clip_at(point),false)
	_check(ui._phase()=="sew","order independent clips")
	if not _resume(): return
	var indices: Array=s.stitch.bends.duplicate()
	var old_strength:=100
	for offset in indices:
		_click(ui._needle())
		_motion(Desk.CENTER+s.stitch.track[offset],800.0 if offset==indices[0] else 0.)
		_click(ui._needle(),false)
		if offset==indices[0]:
			old_strength=s.stitch.strength()
			_check(old_strength<100,"fast corners")
			_click(Ui.BACK.get_center())
			_check(s.stitch.strength()==100,"repair loose corner")
			_click(ui._needle())
			_motion(Desk.CENTER+s.stitch.track[offset])
			_click(ui._needle(),false)
		if offset==indices[1]:
			await _shot("feed")
			if not _resume(): return
	_check(ui._phase()=="thread","mouse feed")
	if ui._phase()!="thread": return
	_click(ui._needle())
	_motion(Ui.SNIP)
	_click(Ui.SNIP,false)
	_click(Desk.CENTER+Vector2(0,204))
	_motion(Desk.CENTER+Vector2(0,-92))
	_click(Desk.CENTER,false)
	_check(ui._phase()=="ready","mouse thread turn")
	if not _resume(): return
	await _shot("finished")
	var prior: Dictionary=s.inv.dump()
	for dest in ["bag","shelf","kitchen"]:
		while s.inv.add("screw",dest,10,"暂占")!="": pass
	_click(Ui.TOOL.get_center())
	_check(ui._phase()=="ready" and s.inv.count_kind("raincoat")==0,"no storage")
	s.inv.restore(prior)
	_click(Ui.TOOL.get_center())
	_check(s.inv.count_kind("raincoat")==1 and s.inv.count_kind("patch")==1 and s.market.flags.sewn,"issue coat and offcut")

func _night_batch() -> void:
	if s.stitch.sample.is_empty(): return
	s.day.day=8
	s.industry.levels.customs=2
	s.industry.crew.worker={"id":"worker","name":"秦春","role":"farmer","traits":["细心"],"pay":7,"rank":1,"start":5}
	_check(s.industry.execute(s,"shift:worker")=="" and s.day.cash==53,"paid shift")
	var reserved:String=s.inv.add("oilskin","bag",59,Ui.Landed.PRINT_SOURCE)
	s.inv.items[reserved].landed_from=Ui.Landed.PRINT_BIN
	for i in 2:
		for kind in Desk.MODES[1]:
			var id: String=s.inv.add(kind,"bag",71,"平料")
			s.inv.items[id].cost=6
	_window()
	_key(KEY_N)
	_check(ui._plan.rows.size()==2,"staff preview")
	await _shot("batch")
	var due: Dictionary=s.stitch.batch(s,80,40)
	_check(due.rows.is_empty(),"min quality")
	due=s.stitch.batch(s,40,10)
	_check(due.rows.is_empty(),"cost cap")
	_key(KEY_ENTER)
	_check(s.stitch.orders.size()==2 and s.industry.busy(s,"customs")!="" and s.inv.count_kind("oilskin")==1 and s.inv.items.has(reserved),"夜班只取普通油布，蓝印原件还在")
	if not _resume(): return
	_key(KEY_N)
	await _shot("collection-pending")
	_key(KEY_ENTER)
	_click(Ui.TOOL.get_center())
	_click(Ui.TOOL.get_center(),false)
	_check(s.stitch.orders.size()==2 and s.inv.count_kind("raincoat")==1,"衣服没做好，鼠标键盘都不能提前取")
	_key(KEY_N)
	s.day.wait_until(22)
	_check(s.close_day()=="" and s.stitch.orders.is_empty() and s.inv.count_kind("raincoat")==3,"next day staff delivery")
	s.stitch.dawn(s)
	_check(s.inv.count_kind("raincoat")==3,"no duplicate staff deliveries")

func _print_cloth() -> void:
	_fresh()
	var uid:String=s.inv.add("oilskin","bag",64,Ui.Landed.PRINT_SOURCE)
	s.inv.items[uid].landed_from=Ui.Landed.PRINT_BIN
	for kind in ["patch","cord"]: s.inv.add(kind,"bag",60,"衣柜")
	_window()
	_key(KEY_C)
	_check(not ui.armed and s.inv.items.has(uid),"蓝印油布不自动上裁桌")
	await _shot("printed-wait")
	_key(KEY_TAB)
	_key(KEY_BRACKETRIGHT)
	_key(KEY_C)
	_check(ui.armed and ui._inputs()[0].id==uid and s.inv.items.has(uid),"亲手选中才拿剪刀")
	await _shot("printed-chosen")
	_key(KEY_ESCAPE)
	_check(not ui.armed and s.inv.items.has(uid),"落剪前可退")
	_key(KEY_C)
	_key(KEY_SPACE)
	_check(not s.inv.items.has(uid) and s.stitch.job.inputs[0].id==uid,"手选后落剪才能用掉原件")

func _in_game() -> void:
	var game=load("res://main.gd").new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	s=game.s
	s.feet=Vector2(655,465)
	s.level=2
	game._sync(true)
	game.command("build")
	game.command("desk/stock")
	game.command("desk_do/buy:umbrella")
	game.command("desk_do/buy:cloth")
	_check(s.day.cash==50 and s.inv.count_kind("umbrella")==1,"real daily supply")
	game.command("sew")
	_check(game.panel.page=="sew","open sewing from work orders")
	if game.panel.page!="sew": game.free(); return
	ui=game.panel.get_child(0)
	_key(KEY_C)
	_key(KEY_SPACE)
	_key(KEY_ESCAPE)
	_check(game.panel.page=="desk" and s.day.hour==8,"escape back to rack")
	var saves:=preload("res://core/save_store.gd").new("stitch-isolated")
	_check(saves._valid(JSON.parse_string(JSON.stringify(game._snapshot()))),"save envelope at first cut")
	game.command("sew")
	ui=game.panel.get_child(0)
	for i in 55:
		if ui._phase()!="cut": break
		_key(KEY_SPACE)
	var holes:=Desk.holes(s.stitch.job.inputs[0].id)
	_click(Desk.CENTER+ui._pocket())
	_motion(Desk.CENTER+holes[0])
	_click(Desk.CENTER+holes[0],false)
	for i in 3: _key(KEY_SPACE)
	for corner in s.stitch.bends:
		_click(ui._needle())
		_motion(Desk.CENTER+s.stitch.track[corner],40.)
		_click(ui._needle(),false)
	_key(KEY_RIGHT)
	_key(KEY_UP)
	if game.panel._fade: game.panel._fade.custom_step(.2)
	await _shot("from-shop")
	_key(KEY_ENTER)
	_check(game.panel.page=="desk" and s.inv.count_kind("raincoat")==1,"return from tailoring")
	_check(saves._valid(JSON.parse_string(JSON.stringify(game._snapshot()))),"finished coat save")
	var coats: Array=s.skills.available(s,["raincoat"])
	if coats.is_empty(): game.free(); return
	var coat: Dictionary=coats[0]
	_check(coat.sewn.crest and not coat.sewn.pocket and coat.sewn.holes==0,"preserve embroidery and cover tear")
	_check(s.trade.requirement({"purpose":"带兜雨衣","min_q":1},coat)!="","buyer needs a pocket")
	# 对齐下一次裁缝来访的需求，走与普通顾客相同的库存、报价与收款。
	var guest: Dictionary={"story":false,"seller":false,"offers":[],"qty":1,"min_q":1}
	s.trade._contextual(guest,s.market.flags,8)
	s.trade.queue=[guest]
	s.trade.open(s.day)
	s.trade.start_service()
	var price: int=s.trade.quote(s.inv,coat.id)
	_check(price==48 and s.sell(coat.id)=="" and s.day.cash==98,"10 G material, 48 G for embroidered coat")
	_check(s.sell(coat.id)!="" and s.day.cash==98 and not s.inv.items.has(coat.id),"sell only once")
	game.free()

func _run() -> void:
	await _print_cloth()
	_constraints()
	await _keys()
	await _mouse()
	await _night_batch()
	if ui: ui.free()
	await _in_game()
	print("stitch problems = ",issues)
	quit(int(issues>0))
