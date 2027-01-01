extends "res://tests/handcraft.gd"
## 同一次进店，留在二楼切换字号。只用页面实际给出的行选原件。
const Work=preload("res://ui/work_orders.gd")
const Gesture=preload("res://tests/shop_gesture.gd")
const Type=preload("res://ui/theme.gd")

func _look(label:String)->void:
	var p=game.panel
	check(p.page=="desk" and not p.show_keys and not game.world.markers,label+" 台灯下")
	var rows:=Work._rows(game.s,p.arg.get_slice(":",0))
	var page:int=int(p.arg.get_slice(":",1))
	var one:bool=rows.size()-page*6==1
	check(one==p.card.has_meta("desk_single"),label+" 只有多件才列清单")
	var labels:Array=p.card.find_children("*","Label",false,false)
	var names:=0
	var last_price:=-1.
	var prices:=0
	for l:Label in labels:
		if not l.text: continue
		if one and l.text==rows[page*6][1]: names+=1
		check(l.get_rect().end.x<=p.card.size.x-32,label+" 页边 "+l.text)
		if l.horizontal_alignment==HORIZONTAL_ALIGNMENT_RIGHT and l.position.x<600:
			if last_price>0: check(is_equal_approx(last_price,l.get_rect().end.x),label+" 金额与状态靠齐")
			last_price=l.get_rect().end.x
			prices+=1
			check(l.get_theme_font_size("font_size")==Type.px(Type.LINE_ITEM),label+" 统一状态字级")
		if l.autowrap_mode!=TextServer.AUTOWRAP_OFF:
			var lines:=l.get_line_count()
			var height:=l.get_line_height()*lines+l.get_theme_constant("line_spacing")*maxi(0,lines-1)
			check(height<=l.size.y+1,label+" 段落高度 "+str(height)+" / "+str(l.size.y)+" "+l.text)
		if l.position.x<600 and l.size.y==64:
			for other:Label in labels:
				if other!=l and other.text and other.position.x<600 and other.position.y==l.position.y:
					check(not l.get_rect().intersects(other.get_rect()),label+" 名称与价格分列 "+l.text+" "+other.text)
	if one:
		check(names==1 and p.card.get_meta("desk_single","")==rows[page*6][0],label+" 单件只有一个名字")
	elif rows.size()>=6 and p.arg.get_slice(":",1) in ["","0"]:
		check(prices==6,label+" 满页六项")
	for b in p._choices:
		var action:String=b.get_meta("intent","")
		check(not action.begins_with("desk/mail") and not action.begins_with("industry/"),label+" 不露旧表")
		if b.text in ["‹","›"]: check(b.accessibility_name in ["上一页","下一页"],label+" 翻页有读名")
	await _save_roster_shot(label)

func _save_roster_shot(label:String)->void:
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if DisplayServer.get_name()=="headless" or not "--shots" in OS.get_cmdline_user_args() or folder=="": return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"截图 "+label)

func _run()->void:
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	game.panel.clear()
	await process_frame
	var s=game.s
	_workshop(s)
	s.bench.handmade=true
	check(Gesture.stand(game,"handbench"),"站在实体手作台前")
	game.world.markers=false
	game._apply_access({"quiet_motion":true,"show_keys":false})
	for i in 48: game.step(1./60.)
	key(KEY_E)
	check(game.panel.page=="desk","从台灯进入")
	var before:Dictionary=s.dump().duplicate(true)
	for retired in ["industry/rota","industry/automation","industry/queue","industry/hire","industry/staff","work/submit"]:
		game.command(retired)
		check(game.panel.page=="desk" and before==s.dump(),"停用的指令 "+retired)
	_press_desk("desk/stock")
	for mode in ["normal","large","ink"]:
		game._apply_access({"large":mode!="normal","ink":mode=="ink","show_keys":false,"quiet_motion":true})
		_press_desk("desk/stock",true)
		await _look(mode+"-stock")
		_press_desk("desk/stock:1")
		await _look(mode+"-pieces")
		_press_desk("desk/stock:2",true)
		await _look(mode+"-last")
		_press_desk("desk/stock:1")
		_press_desk("desk/stock:0",true)
		check(before==s.dump(),"翻页不划款 "+mode)
	var ask:int=s.bench.offer_price(s,"radio")
	var cash:int=s.day.cash
	s.day.cash=ask-1
	_press_desk("desk/stock")
	check(_action("desk_do/radio_test")!="" and _action("desk_do/buy:")=="","开价不够也能看原机和还价")
	_press_desk("desk_do/radio_test",true)
	if not check(game.panel.card.has_meta("radio_deal"),"拿到灯下才看报价"): return
	var tag=game.panel.card.get_meta("radio_deal").tag
	key(KEY_ENTER)
	check(tag.writing and "还差 1 G" in tag.accessibility_description,"差价只留在交钱处")
	await _save_roster_shot("ink-short")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	s.day.cash=cash
	_press_desk("desk/stock",true)
	_press_desk("desk_do/radio_test",true)
	key(KEY_ENTER)
	key(KEY_TAB)
	key(KEY_ENTER)
	if check(s.bench.rack.size()==1 and s.day.cash==cash-ask,"按明价只付一次"):
		var id:String=s.bench.rack.keys()[0]
		for mode in ["normal","large","ink"]:
			game._apply_access({"large":mode!="normal","ink":mode=="ink","show_keys":false,"quiet_motion":true})
			_press_desk("desk/rack",true)
			await _look(mode+"-single")
			check(_action("desk/rack:0:"+id)==_action("desk/rack:0:"+id+":strip") and _action("hands/")=="hands/"+id,"只给真正可做的操作")
		game.notice.hide()
		_press_desk("desk/rack:0:"+id+":strip")
		check(_text_present("装不回去") and root.gui_get_focus_owner().get_meta("intent","")=="desk/rack:0:"+id,"拆料先看损耗，默认留原机")
		await _look("ink-strip")
		key(KEY_ENTER)
		check(s.bench.rack.has(id) and s.day.cash==cash-ask,"键盘撤回原件")
		_press_desk("desk/stock")
		_press_desk("desk/stock:0:fan_a",true)
		_press_desk("desk_do/buy:fan_a")
		await _look("ink-pair")
		_press_desk("desk/rack:0:"+id,true)
		check(_action("hands/")=="hands/"+id,"同一行选回原机")
		key(KEY_ESCAPE)
		check(not game.panel.visible and game.world.nearby()=="handbench","收回灯下")
		key(KEY_E)
		check(game.panel.page=="desk" and s.bench.rack.has(id),"再次进台不重买")
		_press_desk("desk/stock")
		_press_desk("desk/stock:0:tone",true)
		_press_desk("desk_do/buy:tone")
		if check(s.bench.box.size()==1,"到货进盒"):
			_press_desk("desk/parts",true)
			await _look("ink-tone")
			check(_text_present("原属")==false and _text_present("买回来得付"),"本店的零件只报收购与赎回")
			var pid:String=s.bench.box.keys()[0]
			var part:Dictionary=s.bench.box[pid].duplicate(true)
			var balance:int=s.day.cash
			_press_desk("desk_do/part:"+pid,true)
			check(s.day.cash==balance+1 and s.bench.sold.has(pid) and _text_present("已售给旧港乐队") and "卖了 1 G" in game.notice.text and "放进" not in game.notice.text,"成交覆盖入盒回执")
			game.command("desk_do/part:"+pid)
			check(s.day.cash==balance+1 and _action("desk_do/rebuy:")=="desk_do/rebuy:"+pid,"重复输入不卖第二次")
			s.day.cash=7
			_press_desk("desk/parts")
			check(_text_present("购回还差 1 G") and not _action("desk_do/rebuy:"),"赎回差额与实付相同")
			await _look("ink-rebuy")
			key(KEY_ESCAPE)
			key(KEY_E)
			_press_desk("desk/parts",true)
			check(_text_present("已售给旧港乐队") and not s.bench.box,"重进还在买家手里")
			s.day.cash=balance+1
			_press_desk("desk/parts")
			_press_desk("desk_do/rebuy:"+pid)
			check(s.bench.box.get(pid)==part and s.day.cash==balance-7 and "花了 8 G" in game.notice.text,"原物回盒和实付")
			game.command("desk_do/rebuy:"+pid)
			check(s.day.cash==balance-7 and not s.bench.sold,"旧购回操作不再扣钱")
			await _look("ink-returned")
	game.queue_free()
	await process_frame
	print("Desk roster ",passed," passed ",failed," failed")
	quit(int(failed>0))
