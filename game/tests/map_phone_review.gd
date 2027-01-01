extends SceneTree
## 从机身进入手记、旧纸图、街区图与夜探撤回。用隔离会话重放输入，旧命令不应越过现场。
const Main=preload("res://main.gd")
const Fixture=preload("res://tests/trading_fixture.gd")
const Book=preload("res://ui/journal.gd")
const Keys=preload("res://ui/keymap.gd")
const Copy=preload("res://tests/visible_copy.gd")
const District=preload("res://ui/block_map.gd")
const Type=preload("res://ui/theme.gd")
var g
var checks:=0
var failed:=0
var _bindings:Dictionary

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(message)

func key(code:int)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)

func held(code:int,down:bool)->void:
	var e:=InputEventKey.new()
	e.pressed=down
	e.keycode=code
	e.physical_keycode=code
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func click(at:Vector2,which:=MOUSE_BUTTON_LEFT)->void:
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down
		e.button_index=which
		e.position=at
		e.global_position=at
		root.push_input(e,true)

func button(id:String)->Button:
	for b in g.panel._choices:
		if b.get_meta("intent","")==id and b.is_visible_in_tree() and not b.disabled: return b
	return null

func tap(id:String)->void:
	var b:=button(id)
	check(b!=null,"缺少按钮 "+id+" 于 "+g.panel.page)
	if b: click(b.get_global_transform()*(b.size*.5))

func closed()->bool:
	return not g.panel.visible

func at(page:String)->bool:
	return g.panel.visible and g.panel.page==page

func steps(n:=4)->void:
	for i in n: g._process(1./60.)

func fresh(large:=false)->void:
	if is_instance_valid(g): g.free()
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.s.day.hour=18
	g.s.day.day=4
	g.s.day.shop="closed"
	Fixture.prepare(g.s)
	g.world.markers=false
	g.panel.instant=true
	g._apply_access({"show_keys":false,"large":large,"ink":large,"quiet_motion":true})
	g._sync(true)
	steps(20)
	await process_frame

func shot(id:String)->void:
	check(Copy.leak(g.panel).is_empty(),"界面和朗读不泄露内部编号 "+id)
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if folder.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(id+".png"))==OK,"写入视口图 "+id)

func no_walk(origin:String)->void:
	var feet:Vector2=g.s.feet
	var facing:int=g.world.facing
	var page:String=g.panel.page
	var items:Dictionary=g.s.inv.dump().duplicate(true)
	for b in g.panel._choices:
		var intent:String=b.get_meta("intent","")
		check(not intent.begins_with("go_stock/") and not intent.begins_with("walk/") and not intent.begins_with("depart/"),origin+" 不出现代走入口 "+intent)
	for place in ["delivery","till","kitchen","handbench","desk","bed","exit","shelf"]:
		g.command("go_stock/"+place)
	check(g.panel.page==page and g.s.feet==feet and g.world.facing==facing and g.world.goal=="" and g.s.inv.dump()==items,origin+" 旧代走命令不能挪脚、换页或交货")

func visible_copy()->String:
	var result:=""
	for line in g.panel.find_children("*","Label",true,false):
		if line.is_visible_in_tree(): result+=line.text.replace("\n","")
	return result

func journal_loop()->void:
	await fresh()
	var feet:Vector2=g.s.feet
	g.s.day.record("阿莫斯托我明早留一袋米。")
	g.s.day.record("第一班车走了。")
	key(KEY_P)
	check(at("mobile") and not button("atlas") and not button("page/retreat"),"店内没有捡过图，不出现纸图和撤回")
	no_walk("机身")
	for cmd in ["desk","skills","industry","build","page/retreat","page/desk","page/delivery"]:
		g.command(cmd)
		check(at("mobile") and g.world.goal=="","机身不能发出旧指令 "+cmd)
	tap("page/bulletin")
	check(at("bulletin"),"点日志进入有来由的记录")
	tap("page/bulletin:1")
	check(g.panel.arg=="1","先翻上条记录")
	no_walk("日志")
	var previous:String=g.panel.arg
	await shot("01-bulletin")
	tap("journal")
	check(at("journal"),"点手记翻到纸上")
	if not at("journal"): return
	no_walk("手记")
	var book:Book
	for child in g.panel.card.get_children():
		if child is Book: book=child
	check(book!=null and book.floors!=null,"在店内能从手记看楼层图")
	if not book or not book.floors: return
	await shot("02-journal")
	click(book.floors.get_global_transform()*(book.floors.size*.5))
	check(book.chart!=null,"现场楼层图能打开")
	if book.chart==null: return
	await shot("03-floor")
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(book.chart==null and at("journal") and g.world.goal=="" and g.s.feet==feet,"楼层图点一处只收图")
	click(book.floors.get_global_transform()*(book.floors.size*.5))
	if book.chart and not book.chart._labels.is_empty():
		var label:Rect2=book.chart._labels.values()[0]
		click(book.chart.get_global_transform()*book.chart._sheet.transform*label.get_center())
	check(book.chart==null and at("journal") and g.world.goal=="" and g.s.feet==feet,"点楼层图上的地名不替人走路")
	check(Keys.rebind(KEY_A,KEY_LEFT)=="","手记翻页和行走用同一枚按键")
	held(KEY_LEFT,true)
	key(KEY_ESCAPE)
	check(at("bulletin") and g.panel.arg==previous,"手记退回原先那条日志")
	if at("bulletin"): key(KEY_ESCAPE)
	check(at("mobile"),"日志退到原机身")
	if at("mobile"): tap("phone_close")
	steps()
	held(KEY_LEFT,false)
	Keys.restore(_bindings)
	check(closed() and g.world.goal=="" and g.s.feet==feet,"收机后还在铺内原地")
	key(KEY_J)
	check(at("bulletin"),"现场快捷键能直接翻日志")
	tap("journal")
	key(KEY_ESCAPE)
	check(at("bulletin"),"由现场日志翻进手记，再回到当前日志")
	if at("bulletin"): key(KEY_ESCAPE)
	check(closed(),"从场景直开的日志回到场景")
	check(Keys.rebind(KEY_J,KEY_O)=="","现场日志改绑")
	key(KEY_J)
	check(closed(),"旧日志键不能再开界面")
	key(KEY_O)
	check(at("bulletin"),"改绑后的日志能从现场打开")
	key(KEY_O)
	check(closed(),"新的日志键同样可收起")
	Keys.restore(_bindings)

func enter(route:String)->void:
	check(g.s.enter(route)=="","准备路线 "+route)
	g._sync(true)
	g.world.quiet=true
	steps(20)

func pick(place:String,id:String)->void:
	var t=g.s.harbor.trail
	t.arrive(place)
	var spot:Dictionary=t.stories.props(g.s)[id]
	g.s.level=spot.level
	g.s.feet=Vector2(spot.x,765-150*spot.level)
	g._sync(true)
	var old:int=t.stories.maps().size()
	key(KEY_E)
	check(at("field_detail") and t.stories.maps().size()==old+1,"到实物旁才收到纸 "+id)
	key(KEY_ESCAPE)

func read_same_save()->void:
	var feet:Vector2=g.s.feet
	var pages:Array=g.s.harbor.trail.stories.map_ids().duplicate()
	var data:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	await fresh(true)
	check(g.s.restore(data),"同版新会话能读回存档")
	g._sync(true)
	g.world.quiet=true
	steps(20)
	check(g.s.feet==feet and g.world.goal=="" and g.s.harbor.trail.stories.map_ids()==pages,"读回原地与已得纸，未自动选路")

func trail_loop()->void:
	await fresh()
	enter("trail")
	key(KEY_P)
	check(at("mobile") and not button("atlas") and button("page/retreat"),"未拾取纸图的夜路只有撤回")
	key(KEY_M)
	check(at("mobile"),"在机身上不能翻出未得的图")
	key(KEY_P)
	pick("laundry","story_coat")
	pick("chain","story_oar")
	key(KEY_P)
	tap("atlas")
	check(at("night") and g.panel.arg=="papers" and button("clip_paper")!=null,"拾图后手机能翻两张纸")
	key(KEY_1)
	key(KEY_C)
	check(button("clip_paper")!=null and button("clip_paper").get_meta("marked"),"夹住第一张")
	no_walk("旧纸图")
	key(KEY_M)
	check(at("mobile"),"收图回机身")
	tap("phone_close")
	await read_same_save()
	if not g.s.away(): return
	check(Keys.rebind(KEY_M,KEY_U)=="" and Keys.rebind(KEY_P,KEY_I)=="" and Keys.rebind(KEY_A,KEY_LEFT)=="","改绑看纸、手机和左移")
	var feet:Vector2=g.s.feet
	var face:int=g.world.facing
	key(KEY_M)
	key(KEY_P)
	check(closed(),"旧按键不再开图或手机")
	key(KEY_I)
	await shot("04-mobile")
	key(KEY_U)
	check(at("night") and g.panel.arg=="papers","同版续玩改绑键从机身打开旧图")
	if button("clip_paper"):
		check(not button("clip_paper").get_meta("marked") and not button("clip_paper").get_meta("distant"),"新会话不继承上回临时夹子")
	await shot("05-papers")
	held(KEY_LEFT,true)
	key(KEY_U)
	check(at("mobile"),"改绑收纸回机身")
	key(KEY_I)
	steps()
	held(KEY_LEFT,false)
	check(closed() and g.s.feet==feet and g.world.facing==face and g.world.goal=="","按住翻页键合上纸与机身不走动")
	key(KEY_U)
	check(not button("back"),"不在摊开的图上额外印收起字样")
	click(Vector2(770,465),MOUSE_BUTTON_RIGHT)
	check(closed() and g.s.feet==feet,"直接开图从纸上收起回现场")
	Keys.restore(_bindings)

func retreat_loop()->void:
	await fresh(true)
	enter("trail")
	var item:Dictionary=g.s.inv.list_at("fridge")[0]
	var own:String=g.s.carried("flashlight").id
	check(g.s.inv.move(item.id,"bag")=="" and not g.s.inv.pending_loot().is_empty(),"这趟新拾的一件货放在包里")
	var cash:int=g.s.day.cash
	var feet:Vector2=g.s.feet
	var items:Dictionary=g.s.inv.dump().duplicate(true)
	key(KEY_P)
	tap("page/retreat")
	check(at("retreat") and button("back")!=null and button("back").has_focus() and button("return_now")!=null,"撤回时默认先取消")
	var message:=visible_copy()
	check("归还" in message and "未用" in message and "保留" in message and "不退款" in message and "今晚不能再出门" in message,"点撤回时说清搜获物、买下的物品、钱和当晚的去留")
	await shot("06-retreat")
	key(KEY_ESCAPE)
	check(at("mobile") and g.s.away(),"取消撤回后回到发起撤回的机身")
	g.command("return_now")
	check(g.s.away() and g.s.feet==feet and g.s.inv.dump()==items,"取消后旧确认不能结算")
	if closed(): key(KEY_P)
	tap("page/retreat")
	tap("back")
	check(at("mobile") and g.s.away() and g.s.inv.dump()==items,"鼠标取消也保留这趟货")
	if closed(): key(KEY_P)
	tap("page/retreat")
	key(KEY_ENTER)
	check(at("mobile") and g.s.away() and g.s.inv.dump()==items,"按默认确认键只取消，不提前撤回")
	if closed(): key(KEY_P)
	tap("page/retreat")
	g._background(true)
	check(g.focus_lost,"引擎发出退到后台信号")
	g.command("return_now")
	check(g.s.away() and g.s.feet==feet,"失焦不替玩家撤回")
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	if at("retreat"): key(KEY_ESCAPE)
	if closed(): key(KEY_P)
	tap("page/retreat")
	tap("return_now")
	check(not g.s.away() and g.s.day.raid!="fresh","亲手确认才结束当晚")
	check(g.s.inv.items.has(item.id) and g.s.inv.items[item.id].loc=="fridge" and g.s.inv.items[own].loc=="bag" and g.s.day.cash==cash,"撤回退还本趟原物，自带手电和现金不丢")
	var after:Dictionary=g.s.dump().duplicate(true)
	g.command("return_now")
	check(g.s.dump()==after,"重复确认不会再次结算")

func paid_retreat()->void:
	await fresh()
	var s=g.s
	s.day.cash=5000
	for place in s.harbor.STREET_DOORS: s.harbor.shortcuts[place]=true
	enter("subway")
	s.level=0
	s.feet=Vector2(760,765)
	g._sync(true)
	var rows:Array=s.records.counter.quotes(s).filter(func(row): return row.kind=="test_cell")
	check(not rows.is_empty(),"站前有一件能实际付款买下的货")
	if rows.is_empty(): return
	var price:int=-rows[0].amount
	s.records.counter.deal(s,rows[0].id,-price)
	var cell:Dictionary=s.carried("test_cell")
	check(price>0 and not cell.is_empty() and s.day.cash==5000-price,"先按现场报价成交一次")
	if cell.is_empty(): return
	key(KEY_P)
	tap("page/retreat")
	tap("back")
	check(at("mobile") and s.away() and s.day.cash==5000-price and s.inv.items.has(cell.id),"撤回前先反悔不倒买卖")
	tap("page/retreat")
	tap("return_now")
	check(not s.away() and s.inv.items.has(cell.id) and s.inv.items[cell.id].cost==price and s.day.cash==5000-price,"手机撤回留住原件和付款记录，无退款")
	check(s.enter("trail")!="","撤回后同晚不能再出门")

func _district_names()->void:
	var h=g.s.harbor
	var taken:Array[Rect2]=[]
	for b in g.panel._choices:
		var op:String=b.get_meta("intent","")
		if not op.begins_with("routes/"): continue
		var site:=op.get_slice("/",1)
		var name:String=h.ROUTES[site].name
		var risk:String=h.ROUTES[site].risk
		var size:=Type.print_face().get_string_size(name,0,-1,Type.px(Type.LINE_ITEM))
		var chip:=Rect2(District.PINS[site]+Vector2(-size.x*.5,4),size)
		check(District.AREA.encloses(chip) and b.get_rect().encloses(chip),name+" 纸上字号与实际热区")
		check(name in b.accessibility_name and risk in b.accessibility_name,name+" 地名和风险一起读")
		check(Type.print_face().get_string_size(name,0,-1,Type.px(Type.ITEM)).x<=256 and Type.print_face().get_string_size(risk,0,-1,Type.px(Type.LINE_ITEM)).x<=116,name+" 与右边风险各有一列")
		for other in taken: check(not chip.grow(4).intersects(other),name+" 不压邻近地点")
		taken.append(chip)
	var closes:Array=g.panel.card.find_children("*","Button",false,false).filter(func(b):return b.accessibility_name=="收起" and b.is_visible_in_tree() and not b.disabled)
	check(button("bag")!=null and closes.size()==1,"背包和合图仍在")

func district_loop()->void:
	await fresh()
	enter("walk_factory")
	await read_same_save()
	if not g.s.away(): return
	var feet:Vector2=g.s.feet
	var face:int=g.world.facing
	var marked:String=g.s.harbor.marked
	key(KEY_P)
	check(at("mobile") and button("atlas")!=null and button("atlas").text.contains("街区图"),"非连续街区行程只看街区图")
	tap("atlas")
	check(at("night") and g.panel.arg==marked,"街区图跟着已选地标")
	no_walk("街区图")
	for cmd in ["routes/ghost","mark/ghost","desk","go_stock/handbench","depart/trail","page/retreat","return_now"]:
		g.command(cmd)
		check(at("night") and g.panel.arg==marked and g.s.harbor.marked==marked and g.world.goal=="" and g.s.feet==feet,"街区图不能接受无效动作 "+cmd)
	await shot("07-block")
	for style in ["normal","large","deep"]:
		g._apply_access({"large":style!="normal","ink":style=="deep","show_keys":false,"quiet_motion":true})
		tap("routes/depot")
		_district_names()
		check(g.panel.arg=="depot" and g.s.harbor.marked==marked and feet==g.s.feet,style+" 仓库预览不动原标记")
		await shot("08-depot-"+style)
		tap("routes/street")
		_district_names()
		check(button("mark/exit")!=null and button("mark/street")==null and g.s.harbor.marked==marked,"查看街门不擦掉机厂的标记")
		await shot("09-street-"+style)
		tap("routes/subway")
		await shot("10-subway-"+style)
	tap("routes/apartment")
	check(at("routes") and g.panel.arg=="apartment" and g.s.harbor.marked==marked and g.s.feet==feet and g.world.goal=="","点楼只看图，不代走也不标记")
	tap("bag")
	check(at("pack"),"街区图翻到随身背包")
	key(KEY_ESCAPE)
	check(at("routes") and g.panel.arg=="apartment","背包收起回到原先看的那栋楼")
	key(KEY_ESCAPE)
	check(at("mobile") and g.s.harbor.marked==marked,"街区图返回机身不改标记")
	tap("phone_close")
	check(Keys.rebind(KEY_A,KEY_LEFT)=="","街区图改绑左移")
	key(KEY_M)
	held(KEY_LEFT,true)
	key(KEY_M)
	steps()
	held(KEY_LEFT,false)
	check(closed() and g.s.feet==feet and g.world.facing==face and g.world.goal=="","街区图直接开关不把方向带到场景")
	Keys.restore(_bindings)
	key(KEY_M)
	tap("routes/apartment")
	tap("mark/apartment")
	check(closed() and g.s.harbor.marked=="apartment" and g.world.goal=="" and g.s.feet==feet,"只有明确标记才改地标，人物不走")
	g.command("mark/factory")
	check(closed() and g.s.harbor.marked=="apartment" and g.world.goal=="","收图后迟来的标记无效")
	key(KEY_M)
	tap("routes/street")
	tap("mark/exit")
	check(closed() and g.s.harbor.marked=="exit" and g.s.away() and g.s.feet==feet,"明确指路回店不代走、不结算")
	key(KEY_M)
	tap("mark/street")
	check(closed() and not g.s.harbor.marked and g.s.away() and g.s.feet==feet,"在街门取消刚画的回店路线")

func stale_commands()->void:
	for op in ["depart/trail","aid","claim","routes/factory"]:
		await fresh()
		g.s.day.pressure=3
		g.s.harbor.rewards.append({"kind":"custom","q":100,"day":2})
		key(KEY_P)
		var before:Dictionary=g.s.dump().duplicate(true)
		g.command(op)
		check(at("mobile") and g.s.dump()==before and g.world.goal=="","机身不能执行铺门残留动作 "+op)
	await fresh()
	enter("trail")
	pick("laundry","story_coat")
	g.s.finish(true)
	check(not g.s.away() and not g.s.harbor.trail.stories.maps().is_empty(),"上趟带回旧图")
	g.s.day.day+=1
	g.s.day.hour=18
	g.s.flow.acknowledged=g.s.day.day
	g.s.day.shop="closed"
	g.s.day.raid="fresh"
	g.s.day.pressure=3
	g.s.harbor.rewards.append({"kind":"custom","q":100,"day":2})
	g._sync(true)
	key(KEY_P)
	tap("atlas")
	check(at("night") and g.panel.arg=="papers","新一晚坐在店内看上次带回的纸")
	var state:Dictionary=g.s.dump().duplicate(true)
	for op in ["mark/exit","board_home","filter_offer/5","return_now","go_stock/kitchen","claim"]:
		g.command(op)
		check(at("night") and g.panel.arg=="papers" and g.s.dump()==state and g.world.goal=="","看旧纸不能触发上回留下的动作 "+op)

func run()->void:
	_bindings=Keys.dump()
	await journal_loop()
	await trail_loop()
	await retreat_loop()
	await paid_retreat()
	await district_loop()
	await stale_commands()
	Keys.restore(_bindings)
	g.queue_free()
	await create_timer(.2).timeout
	print("Map phone review ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<140))
