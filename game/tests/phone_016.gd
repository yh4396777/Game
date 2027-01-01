extends SceneTree
const Main=preload("res://main.gd")
const Store=preload("res://core/save_store.gd")
const Handset=preload("res://ui/handset.gd")
var g
var errors:=0
var checks:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,msg:String) -> void:
	checks+=1
	if not ok:
		push_error(msg)
		errors+=1

func click(at:Vector2,button:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=button
	for state in [true,false]:
		e.pressed=state
		root.push_input(e,true)

func hit(cmd:String) -> void:
	for b in g.panel._choices:
		if b.get_meta("intent","")==cmd and b.is_visible_in_tree() and not b.disabled:
			click(b.get_global_rect().get_center())
			return
	check(false,"No active button "+cmd+" on "+g.panel.arg)

func _pointer(at:Vector2,pressed:bool) -> void:
	var ev:=InputEventMouseButton.new()
	ev.position=at
	ev.global_position=at
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=pressed
	root.push_input(ev,true)

func _key_center(index:int,origin:=Handset.DEFAULT_AT) -> Vector2:
	# 对照原画的键面中心点击，不能从按钮热区反推命中点。
	var point:Vector2=origin+Vector2([210,305,399][index],770)
	var title:String=["返回","主页","收起"][index]
	var matches:Array=g.panel._choices.filter(func(b):return b.accessibility_name==title)
	check(matches.size()==1 and matches[0].get_global_rect().get_center().distance_to(point)<=1,title+" 贴合机身且唯一")
	check(matches.size()==1 and matches[0].text.is_empty(),title+" 用图标，保留朗读名称")
	return point

func _drag_keys() -> void:
	var title:=Handset.DEFAULT_AT+Vector2(187,51)
	var delta:=Vector2(-264,-6)
	_pointer(title,true)
	var move:=InputEventMouseMotion.new()
	move.position=title+delta
	move.global_position=move.position
	move.relative=delta
	root.push_input(move,true)
	_pointer(move.position,false)
	var moved:=Handset.DEFAULT_AT+delta
	var back:=_key_center(0,moved)
	move=InputEventMouseMotion.new()
	move.position=back
	move.global_position=back
	root.push_input(move,true)
	await shot("handset-hover")
	_pointer(back,true)
	await shot("handset-pressed")
	_pointer(back,false)
	check(g.panel.page=="mobile","挪动机壳后返回手机")
	hit("page/local_stock")
	click(_key_center(1,moved))
	check(g.panel.page=="mobile","旧街补货可直接回手机桌面")
	click(_key_center(2,moved))
	check(not g.panel.visible and g.s.day.shop=="fresh","物理收起键关闭手机，不会开门")
	g.s.inv.window_layout.erase("phone/body")

func on_screen(fragment:String) -> bool:
	for label in g.panel.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and fragment in label.text: return true
	return false

func visit_receipt(place:String,page:String) -> void:
	var origin:String=g.panel.page
	var feet:Vector2=g.s.feet
	var inv:Dictionary=g.s.inv.dump().duplicate(true)
	var deliveries:Array=g.s.flow.deliveries.duplicate(true)
	check(g.panel._choices.all(func(b):return not str(b.get_meta("intent","")).begins_with("go_stock/")),place+" 收据无代走入口")
	g.command("go_stock/"+place)
	check(g.panel.page==origin and g.world.goal=="" and g.s.feet==feet,place+" 旧命令不移动")
	hit("phone_close")
	check(not g.panel.visible and g.world.goal=="" and g.s.feet==feet,place+" 收起手机还在脚下")
	check(preload("res://tests/shop_gesture.gd").walk(g,place),place+" 自己沿街走到实物前")
	check(g.s.inv.dump()==inv and g.s.flow.deliveries==deliveries,place+" 走到不代表领取")
	key(KEY_E)
	check(g.panel.page==page and g.world.nearby()==place,"碰到 "+place+" 才打开 "+page)

func key(code:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	for state in [true,false]:
		e.pressed=state
		root.push_input(e,true)

func focus_intent()->String:
	var owner:=root.gui_get_focus_owner()
	return str(owner.get_meta("intent","")) if owner else ""

func _real_key(code:Key,held:bool)->void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=held
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _pocket_with_direction()->void:
	var bindings:=Main.KeyMap.dump()
	for pair in [[KEY_A,KEY_LEFT,"phone"],[KEY_D,KEY_RIGHT,"page/bulletin"]]:
		check(Main.KeyMap.rebind(pair[0],pair[1])=="","改绑左右移动以复现按住选图标收机")
		var at:Vector2=g.s.feet
		var face:int=g.world.facing
		for b in g.panel._choices:
			if b.get_meta("intent","")=="page/mail": b.grab_focus()
		_real_key(pair[1],true)
		check(focus_intent()==pair[2],"按着方向切换到相邻应用 "+pair[2])
		for i in 3: g._process(1./60.)
		key(KEY_P)
		for i in 4: g._process(1./60.)
		_real_key(pair[1],false)
		check(not g.panel.visible and g.s.feet==at and g.world.facing==face and g.world.goal=="","合上手机不带走一步 "+pair[2])
		key(KEY_P)
		Main.KeyMap.restore(bindings)

func _opening_controls()->void:
	var f=g.s.flow
	f.do_step(g.s,"mobile")
	g._sync()
	key(KEY_P)
	key(KEY_DOWN)
	check(focus_intent()=="page/mobile","从居中的短信向下到机身中键")
	key(KEY_UP)
	check(focus_intent()=="page/mail:opening","按上回通知，不沿机身横跳")
	key(KEY_E)
	check(g.panel.page=="mail" and f.flags.has("read_tip"),"互动键读未读短信")
	check(focus_intent()=="phone_close","读完唯一的短信，直接选中回卧室的收起键")
	key(KEY_E)
	check(not g.panel.visible and not f.flags.has("bag"),"再次确认回到卧室，不循环重读")
	g.world.markers=false
	g.panel.show_keys=false
	key(KEY_P)
	key(KEY_ENTER)
	key(KEY_UP)
	check(focus_intent()=="ask_print","关闭按键提示也能从收起键向上选中发送")
	key(KEY_ENTER)
	check(g.s.water_book.asked_print,"回车发出选中的一句话")
	await shot("opening-sent")
	key(KEY_P)
	g.panel.show_keys=true
	g.world.markers=true
	check(not g.panel.visible and not f.flags.has("bag"),"从短信正文直接收起，不替玩家取包")
	g.panel.clear()
	g.panel.large_type=true
	g.panel.deep_ink=true
	key(KEY_P)
	await shot("opening-notice-deep")
	click(Handset.DEFAULT_AT+Handset.DISPLAY.position+Vector2(227,313))
	check(g.panel.page=="mail" and g.panel.arg=="opening","直接点预览文字打开短信")
	await shot("opening-message-deep")
	key(KEY_HOME)
	check(g.panel.page=="mobile" and focus_intent()=="page/mail:opening","主页快捷键回到原通知")
	key(KEY_ENTER)
	key(KEY_LEFT)
	key(KEY_LEFT)
	key(KEY_LEFT)
	check(focus_intent()=="back","机身最左按钮不绕回收起键")
	key(KEY_RIGHT)
	check(focus_intent()=="page/mobile","机身键左右按实物方向移动")
	key(KEY_RIGHT)
	check(focus_intent()=="phone_close","方向键选中收起")
	await shot("opening-fold-deep")
	key(KEY_ENTER)
	check(not g.panel.visible and not f.flags.has("bag"),"回车执行当前机身键")
	g.panel.clear()
	g.panel.large_type=false
	g.panel.deep_ink=false
	g.panel.quiet_motion=false
	var saved:=Handset.Keys.dump()
	check(Handset.Keys.rebind(KEY_P,KEY_O)=="" and Handset.Keys.rebind(KEY_E,KEY_U)=="","改绑手机和互动键")
	key(KEY_O)
	check(on_screen("U  重读"),"通知随改键更新")
	_key_center(0)
	key(KEY_U)
	check(g.panel.page=="mail","新互动键重读")
	key(KEY_P)
	check(g.panel.page=="mail","旧手机键失效")
	key(KEY_O)
	check(not g.panel.visible,"改键后仍可从正文收起")
	Handset.Keys.restore(saved)
	g.panel.quiet_motion=true
	g.panel.show_keys=false
	key(KEY_P)
	check(on_screen("重读") and not on_screen("E  重读"),"隐藏按键后保留操作")
	click(Handset.DEFAULT_AT+Handset.DISPLAY.position+Vector2(300,364))
	check(g.panel.page=="mail","点击重读指示也能打开")
	click(Vector2(180,280),MOUSE_BUTTON_RIGHT)
	check(g.panel.page=="mobile" and not f.flags.has("bag"),"右键只退一层")
	key(KEY_ESCAPE)
	g.panel.show_keys=true

func _keypad_controls()->void:
	var one:Button=g.panel._choices.filter(func(b):return b.get_meta("intent","")=="pad:1").front()
	one.grab_focus()
	key(KEY_DOWN)
	check(focus_intent()=="pad:4","按下从 1 到 4")
	key(KEY_RIGHT)
	check(focus_intent()=="pad:5","按右从 4 到 5")
	key(KEY_ENTER)
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(on_screen("58  _") and g.panel.arg=="","回车按所选数字，未擅自拨出")
	key(KEY_DOWN)
	key(KEY_RIGHT)
	key(KEY_DOWN)
	check(focus_intent()=="pad:clear","从井号向下到清空")
	key(KEY_ENTER)
	check(on_screen("输入号码"),"清空不触发拨号")
	hit("pad:clear")

func shot(label:String) -> void:
	var leak:=preload("res://tests/visible_copy.gd").leak(g.panel)
	check(leak.is_empty(),label+" 暴露内部编号 "+leak)
	if g.panel.page in Handset.PAGES:
		var body:=roundi(Handset.BODY_PX*(1.5 if g.panel.large_type else 1.0))
		var detail:=roundi(Handset.DETAIL_PX*(1.5 if g.panel.large_type else 1.0))
		for choice:Button in g.panel._choices:
			if choice.text.is_empty(): continue
			check(choice.get_theme_font_size("font_size")==body,label+" 操作字号 "+choice.text)
		for l:Label in g.panel.find_children("*","Label",true,false):
			if not l.is_visible_in_tree() or l.text.is_empty(): continue
			if g.panel.page=="local_stock" and l.text.begins_with("今日余"):
				check(l.get_line_count()==1,label+" 数量和补给值同一行 "+l.text)
			if g.panel.page=="mobile" and l.text.begins_with(g.s.flow.OLD_SLIP):
				check(l.get_line_count()==1,label+" 短信预览不挤入操作行")
			if g.panel.page=="cart":
				var area:=l.get_rect()
				var height:=l.get_minimum_size().y
				check(area.position.y+height<=Handset.DISPLAY.size.y,label+" 清单正文过高 "+l.text)
				for action:Button in g.panel._choices:
					if action.get_parent()!=l.get_parent(): continue
					if not str(action.get_meta("intent","")).begins_with("checkout/"): continue
					check(area.end.y<=action.position.y,label+" 清单遮住付款操作 "+l.text)
			if g.panel.page=="shop_rank":
				check(l.get_line_count()<=1,label+" 店铺报价不换行 "+l.text)
				for b:Button in g.panel._choices:
					if b.get_parent()==l.get_parent() and b.visible:
						check(not l.get_rect().intersects(b.get_rect()),label+" 确认行不压文字 "+l.text)
			var px:=l.get_theme_font_size("font_size")
			var title:bool=l.get_meta("handset_heading",false)
			check(l.get_theme_font("font")==Handset.T.FONT and l.get_theme_color("font_shadow_color").a==0.,label+" 手机单一字体，无重影 "+l.text)
			check(px in [body,detail] or (g.panel.page=="mobile" and px==Handset.CLOCK_PX and l.text.ends_with(":00")),label+" 异常字号 "+str(px)+" "+l.text)
			if l.get_meta("app_title",false):
				check(l.get_line_count()==1 and px==body and l.position.x==55,label+" 固定应用标题 "+l.text)
			if title: check(l.get_line_count()==1 and px==body,label+" 标题与正文同号，单行 "+l.text)
			if l.get_parent() is Control and l.get_parent().size==Handset.DISPLAY.size:
				check(l.position.x>=0 and l.get_rect().end.x<=Handset.DISPLAY.size.x+1 and l.get_rect().end.y<=Handset.DISPLAY.size.y+1,label+" 文字超出机身 "+l.text)
		if g.panel.page=="mobile" and g.s.flow.stage!="intro":
			var centers:={}
			for b:Button in g.panel._choices:
				var action:String=b.get_meta("intent","")
				centers[action]=b.get_rect().get_center()
				var slots:={"phone":0,"page/mail":1,"page/mail:opening":1,"page/bulletin":2,"page/local_stock":3,"page/supply_log":3,"page/suppliers":4,"page/shop_rank":5}
				var pos:int=slots.get(action,-1)
				if action=="page/supply_log" and g.s.flow.stage=="trading": continue
				if pos!=-1: check(centers[action].distance_to(Vector2(88.5+155*(pos%3),262 if pos<3 else 411))<1.,label+" 跨阶段固定入口 "+action)
				check(not action.begins_with("desk/") and action not in ["coast","records","shop/shop","build","page/management","try_shutter"],"桌面不重复现场 "+action)
		var primary:Array=g.panel._choices.filter(func(b):return b.is_visible_in_tree() and not b.disabled and b.get_meta("primary",false))
		check(primary.size()<=1,label+" 手机同屏最多突出一个操作")
	if g.panel.page=="mail" and g.panel.arg!="notices":
		var previous:=Rect2()
		for l in g.panel.find_children("*","Label",true,false):
			if not l.has_theme_stylebox_override("normal") or not l.is_visible_in_tree(): continue
			var frame:Rect2=l.get_rect()
			check(frame.position.y>=previous.end.y and frame.end.y<=l.get_parent().custom_minimum_size.y and frame.end.x<=472,label+" 气泡不重叠并完整落在可滚动信纸中")
			if label in ["opening-message","opening-message-large"]:
				check(frame.end.y+5<=l.get_parent().get_parent().size.y,label+" 首屏直接看到取货地点")
			previous=frame
			for b in g.panel._choices:
				if b.get_parent()==l.get_parent(): check(not b.get_rect().intersects(frame),label+" 按钮不遮住短信")
	if DisplayServer.get_name()=="headless": return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if folder=="": folder=OS.get_environment("APPDATA")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(label+".png"))

func _opening_message() -> void:
	var f=g.s.flow
	key(KEY_P)
	check(not g.panel.visible and not f.flags.has("read_tip"),"没拿手机不能读消息")
	f.do_step(g.s,"mobile")
	g._sync()
	key(KEY_P)
	check(g.panel.page=="mobile" and g.panel._choices.size()==4,"序章手机只有海通的短信和三个机身按键")
	check(on_screen("%02d:00"%g.s.day.hour) and on_screen("未读短信") and on_screen(f.OLD_SLIP),"手机显示当前游戏时刻和真实预览")
	check(root.gui_get_focus_owner().get_meta("intent","")=="page/mail:opening","手机默认选中未读短信")
	await shot("opening-unread")
	g.command("page/bulletin")
	g.command("page/supply_log")
	check(g.panel.page=="mobile" and not f.flags.has("read_tip"),"出门前日志和蓝图不可用")
	key(KEY_ENTER)
	check(g.panel.page=="mail" and f.flags.has("read_tip") and on_screen("右手") and on_screen("门岗"),"回车读拒付理由")
	check(on_screen(f.OLD_SLIP) and on_screen("海通理赔处") and not on_screen("拍卖") and not on_screen("副联"),"先给拒赔依据，不代问")
	var resumed=preload("res://core/session.gd").new()
	check(resumed.restore(JSON.parse_string(JSON.stringify(g.s.dump()))) and resumed.flow.flags.has("read_tip") and not resumed.flow.flags.has("bag"),"读完短信可存读，仍要实际取包")
	await shot("opening-message")
	key(KEY_ESCAPE)
	check(not on_screen("未读短信") and on_screen("已读"),"看完序章短信保留已读通知")
	await shot("opening-read")
	g.panel.large_type=true
	hit("page/mail:opening")
	check(g.panel.page=="mail" and not f.flags.has("bag"),"可重读，仍需实际拿背包")
	await shot("opening-message-large")
	check(not g.s.water_book.asked_print,"读消息不会代问")
	g._background(true)
	g.command("ask_print")
	g._background(false)
	check(not g.s.water_book.asked_print,"切出不代按发送")
	hit("ask_print")
	check(g.s.water_book.asked_print and on_screen("副联") and not f.flags.has("bag"),"点发送才追问凭据")
	check(resumed.restore(JSON.parse_string(JSON.stringify(g.s.dump()))) and resumed.water_book.asked_print,"序章问答可以续玩")
	await shot("opening-sent-large")
	await process_frame
	await process_frame
	var history:ScrollContainer=g.panel.find_children("*","ScrollContainer",true,false).filter(func(node):return node.is_visible_in_tree()).front()
	var end_y:=history.scroll_vertical
	check(end_y>0 and end_y+history.size.y>=history.get_child(0).size.y-1,"长短信先看到最新回信")
	key(KEY_PAGEUP)
	check(history.scroll_vertical==0,"上翻能读到第一条来信")
	key(KEY_PAGEDOWN)
	check(history.scroll_vertical==end_y,"下翻能回到最新回信")
	click(history.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_UP)
	check(history.scroll_vertical==0,"滚轮上翻重读")
	click(history.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	check(history.scroll_vertical==end_y,"滚轮下翻回到最新回信")
	g.command("ask_print")
	check(not g.panel._choices.any(func(b):return b.get_meta("intent","")=="ask_print"),"同一封信不重复发送")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(not g.panel.visible,"Esc 从短信回手机再收起")
	g.panel.large_type=false
	f.do_step(g.s,"bag")
	check(g.s.enter()=="","准备好后出门")
	g._sync(true)
	key(KEY_P)
	check(g.panel._choices.any(func(b):return b.get_meta("intent","")=="page/bulletin") and not g.panel._choices.any(func(b):return b.get_meta("intent","")=="page/supply_log"),"出门后添日志，先不显示蓝图")
	check(on_screen("09:00"),"旧街时刻跟随剧情")
	await shot("opening-walk")
	key(KEY_ESCAPE)
	for step in ["well","stall"]: f.do_step(g.s,step)
	key(KEY_P)
	check(not g.panel._choices.any(func(b):return b.get_meta("intent","")=="page/supply_log"),"没带回营业牌之前不能查图号")
	g.command("page/supply_log")
	check(g.panel.page=="mobile","在旧街不能提前打开图纸")
	await shot("opening-plan")
	key(KEY_ESCAPE)
	for item in g.s.inv.list_at("opening_box"):
		g.s.inv.move(item.id,"bag")
	check(f.return_home(g.s)=="","带齐工具回店")
	g._sync(true)
	key(KEY_P)
	check(root.gui_get_focus_owner().get_meta("intent","")=="page/supply_log","回家收到图纸后，手机先选中开店蓝图")
	hit("page/supply_log")
	check(g.panel.page=="supply_log" and on_screen("图号 27") and on_screen("免费") and g.panel._choices.any(func(b):return b.text=="收下两张图纸") and not f.flags.has("prints"),"图纸有来处，收下后才施工")
	await shot("blueprints")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)

func _local_stock() -> void:
	var stock=preload("res://shop/supplies.gd")
	var s=g.s
	var before:Dictionary=s.dump()
	s.day.cash=100
	key(KEY_P)
	check(g.panel._choices.all(func(b): return b.get_meta("intent","") not in ["phone","page/shop_rank","shop/shop","page/management","page/suppliers"]),"开张前先补日用现货")
	check(root.gui_get_focus_owner().get_meta("intent","")=="page/mail" and "未读" in root.gui_get_focus_owner().accessibility_name,"新消息有未读角标和键盘焦点")
	await shot("street-apps")
	for cmd in ["phone","page/shop_rank","shop/shop","page/management","page/suppliers"]:
		g.command(cmd)
		check(g.panel.page=="mobile","经营入口和命令同步 "+cmd)
	hit("page/mail")
	check(not s.flow.unread(s) and not s.flow.flags.has("reply"),"已读未回取消角标")
	hit("page/mail:opening")
	check(on_screen("七号仓") and on_screen("门岗") and not on_screen("副联") and not on_screen("听说你开店了"),"开店后可回看旧短信")
	click(_key_center(0))
	check(g.panel.page=="mail" and g.panel.arg=="","回到原短信")
	hit("page/mail:opening")
	click(_key_center(1))
	check(g.panel.page=="mobile","机身主页键从旧短信直达桌面")
	check(not g.panel._choices.any(func(b):return "未读" in b.accessibility_name),"重读不增加角标")
	g.panel.large_type=true
	hit("page/mail")
	await shot("street-options-large")
	hit("draft_sms/2")
	check(g.panel.arg=="draft:2" and not s.flow.flags.has("reply"),"先选后发")
	await shot("street-draft-large")
	key(KEY_ESCAPE)
	g.command("sms/2")
	check(g.panel.arg=="" and not s.flow.flags.has("reply"),"放弃草稿后旧动作不能送信")
	hit("draft_sms/0")
	hit("back")
	check(g.panel.arg=="" and not s.flow.flags.has("reply"),"点叉只撤掉草稿")
	hit("draft_sms/1")
	await shot("street-choose-large")
	hit("sms/1")
	await shot("street-reply-large")
	g.panel.large_type=false
	key(KEY_ESCAPE)
	hit("page/mail")
	check(on_screen("旧街摊"),"阿莫斯引荐旧街摊")
	await shot("street-message")
	click(_key_center(0))
	check(g.panel.page=="mobile","回复页机身返回键")
	hit("page/mail")
	click(_key_center(1))
	check(g.panel.page=="mobile" and s.flow.flags.reply==1,"回复页机身主页键保留回复")
	hit("page/mail")
	hit("page/local_stock")
	check(on_screen("直送副柜") and on_screen("今日余 4 水质≥60") and on_screen("500 mL"),"看清送货区域、数量和规格")
	check(on_screen("今日余 2 饱腹+100") and on_screen("今日余 1 饱腹+35"),"能比较口粮和面包补多少")
	check(on_screen("阿莫斯打过招呼"),"开张初次接洽旧街摊")
	await shot("street-goods")
	click(Vector2(1042,240),MOUSE_BUTTON_RIGHT)
	check(g.panel.page=="mail" and s.day.cash==100,"浏览取消回到短信")
	key(KEY_ESCAPE)
	g.panel.large_type=true
	hit("page/local_stock")
	await shot("street-large")
	hit("local_buy/water:2:4")
	g.command("local_buy/water:2:4")
	check(not on_screen("阿莫斯打过招呼"),"首次购买后不再重复引荐")
	var bottles:Array=s.inv.owned().filter(func(i):return i.kind=="water")
	check(bottles.size()==1 and s.day.cash==90 and s.day.receipts.size()==1,"同一报价只进一次")
	check(bottles and s.inv.sellable(bottles[0]) and bottles[0].cost==10 and s.inv.proof_floor(bottles[0])==60,"交给售货区，有进价和饮用证明")
	g._background(true)
	g._background(false)
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(s.inv.count_kind("meal")==1 and s.day.cash==80,"恢复后键盘进一份口粮")
	hit("local_buy/bread:2:1")
	check(s.day.cash==68 and stock.local_left(s,"bread")==0 and on_screen("已送到副柜") and not g.panel._choices.any(func(b):return "已送到副柜" in b.text),"当日补货配额")
	s.day.cash=3
	g.show_page("local_stock",g.panel.arg)
	check(g.panel._choices.any(func(b): return b.disabled and "还差 7 G" in b.text and "10 G" in b.text),"现金不足显示原价和差额")
	await shot("street-short")
	g.command("local_buy/cup:2:1")
	check(s.day.cash==3 and s.inv.count_kind("cup")==0,"现金不足不能进货")
	s.day.cash=68
	g.show_page("local_stock",g.panel.arg)
	var restored=preload("res://core/session.gd").new()
	check(restored.restore(JSON.parse_string(JSON.stringify(s.dump()))) and stock.local_left(restored,"bread")==0 and restored.day.cash==68,"读档不重置配额或收费")
	restored.day.day+=1
	check(stock.local_left(restored,"bread")==1 and stock.local_buy(restored,"bread",2,1)!="","跨日恢复配额，旧报价作废")
	s.day.shop="open"
	check(stock.local_buy(s,"meal",2,1)!="" and s.day.cash==68,"营业中不插入进货")
	s.day.shop="fresh"
	while s.inv.add("cup","kitchen",50,"占位")!="": pass
	var full:Dictionary=s.inv.dump()
	hit("local_buy/cup:2:1")
	check(s.inv.dump()==full and stock.local_left(s,"cup")==1 and s.day.cash==68,"货柜满时不扣款、不发货、不占名额")
	g.step(4.)
	g.show_page("local_stock",g.panel.arg)
	check(on_screen("副柜放不下") and g.panel._choices.any(func(b):return b.disabled and "柜里放不下" in b.text),"再次打开时提前指出满柜")
	await shot("local-full")
	s.inv.set_bin_enabled("kitchen",false)
	g.show_page("local_stock",g.panel.arg)
	visit_receipt("till","counter_stock")
	g.panel.clear()
	s.inv.set_bin_enabled("kitchen",true)
	g.show_page("mobile")
	hit("page/local_stock")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","从主页进入后返回原入口")
	for item in s.inv.list_at("kitchen"):
		if item.origin=="占位": s.inv.remove(item.id)
	hit("page/local_stock")
	hit("local_buy/water:2:3")
	await shot("local-receipt")
	var paid:int=s.day.cash
	visit_receipt("kitchen","pack")
	check(g.panel.arg=="kitchen" and g.panel.pack._cabinet_access() and s.day.cash==paid,"收据写明货柜，走到后不再扣款")
	key(KEY_ESCAPE)
	for date in [13,15,16]:
		s.day.day=date
		g.show_page("bulletin")
		check(not on_screen("咖啡") and not on_screen("蒸馏水") and not on_screen("新单第"),"空店单靠日期不收到预订公告")
	g.panel.clear()
	g.panel.large_type=false
	check(s.restore(before),"恢复电话场景")
	g._sync(true)
	preload("res://tests/shop_gesture.gd").by_sign(g)
	var details:String=g.grip.accessibility_name
	check(not g.panel.visible and "来客" not in details and ("可卖" in details or "都没货" in details or "今天约好取货" in details),"牌边只报现货和已约的取货")
	key(KEY_P)
	hit("page/local_stock")
	check(g.panel.page=="local_stock","牌边打开手机进旧街摊")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile" and s.day.shop=="fresh","备货回手机，尚未开门")
	g.panel.large_type=true
	hit("page/local_stock")
	await _drag_keys()
	g.panel.large_type=false

func run() -> void:
	await _exercise_handset()
	await _bulk_labels()
	g.panel.clear()
	g.audio.end_run()
	await process_frame
	g.queue_free()
	g=null
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		await create_timer(.3).timeout
	print("Handset ",checks," checks, ",errors," failed")
	quit(int(errors>0))

func _bulk_labels()->void:
	g.panel.clear()
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=4
	s.flow.flags={"mobile":true,"read_tip":true,"bag":true,"prints":true,"shelf":true,"till":true,"port":true,"sale_days":6}
	s.day.day=9
	s.day.cash=1234567
	s.level=1
	g._sync(true)
	g.panel.quiet_motion=true
	var basket:=[]
	for i in 10: basket.append("tester_pro")
	basket.append_array(["water_large","meat"])
	var expected:int=s.day.cash-Handset.Stock.cost(basket)-Handset.Stock.FREIGHT
	g.show_page("suppliers")
	g.panel.set_meta("cart",basket)
	hit("supplier/2")
	hit("page/cart")
	hit("checkout/0")
	check(s.day.cash==expected and s.flow.deliveries.size()==12,"三种货同箱付款")
	if not s.flow.deliveries: return
	s.day.day=s.flow.deliveries[0].eta+2
	s.harbor.trail.stories._papers.append("lanes")
	for mode in ["normal","large","ink"]:
		g.panel.large_type=mode!="normal"
		g.panel.deep_ink=mode=="ink"
		g.show_page("mobile")
		hit("page/shop_rank")
		await shot("rank-"+mode)
		hit("review_upgrade/shop:4")
		await shot("rank-pay-"+mode)
		key(KEY_ESCAPE)
		key(KEY_ESCAPE)
		hit("page/suppliers")
		g.panel.set_meta("cart",["meal"])
		hit("supplier/0")
		await shot("bulk-price-"+mode)
		check(on_screen(Handset.T.money(expected)),"保留完整余额")
		for label:Label in g.panel.find_children("*","Label",true,false):
			if label.is_visible_in_tree() and label.text==Handset.T.money(expected):
				check(label.get_line_count()==1,"余额和币种不拆行")
		hit("page/supply_log")
		check(g.panel._choices.all(func(b):return b.get_meta("intent","") not in ["shop/unlocked","shop/owned","shop/stored"]),"配送单不混入无关的安装和图纸")
		await shot("bulk-delivery-"+mode)
		check(on_screen("10 件 · 350 G / 件") and on_screen("已变质"),"同一箱显示数量、单价和变质状态")
		for label:Label in g.panel.find_children("*","Label",true,false):
			if not label.is_visible_in_tree() or not label.text.ends_with("G / 件"): continue
			check(label.get_line_count()==1 and label.get_theme_font_size("font_size")==Handset.T.px(Handset.DETAIL_PX),"运单明细与清单同号且不压下一行")
		key(KEY_ESCAPE)
		check(g.panel.page=="supply" and s.day.cash==expected and s.flow.deliveries.size()==12,"返回保留原货单，未重复付费或领货")
		# 同屏最窄的通知区还要让出旧纸图的点击位置。
		s.facilities.units["stove"]={"plan":"stove","level":1,"tier":1,"batch":{"line":"soup","left":0,"lots":1,"basis":33,"finished":s.day.day-1}}
		g.show_page("mobile")
		await shot("bulk-notice-"+mode)
		var map_rect:=Rect2()
		var notice:=Rect2()
		for b:Button in g.panel._choices:
			if b.get_meta("intent","")=="atlas": map_rect=b.get_rect()
			if b.get_meta("intent","")=="shop/owned" and "今晚到期" in b.text: notice=b.get_rect()
		check(notice.has_area() and map_rect.has_area() and notice.end.x+8<=map_rect.position.x,"临期取货与旧纸图保留间隔")
		s.facilities.units.erase("stove")

func _exercise_handset() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.quiet_motion=true
	await process_frame
	await _opening_message()
	g.command("new")
	g.panel.quiet_motion=true
	await _opening_controls()
	g.command("new")
	g.panel.quiet_motion=true
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.flow.flags.mobile=true
	s.flow.flags.read_tip=true
	s.day.day=2
	s.day.cash=400+s.flow.COST[2]
	s.level=1
	s.feet=Vector2(preload("res://shop/supplies.gd").DELIVERY_X,615)
	s.market.flags.shop_rank=1
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	g._sync(true)
	await process_frame
	await _local_stock()
	s.flow.flags.sale_days=1
	s.trade.clues.number=2
	key(KEY_P)
	check(g.panel.page=="mobile","P opens handset")
	hit("phone")
	check(g.panel._choices.all(func(b):return b.get_meta("intent","")!="pad:06"),"现代手机没有旧版座机的未知联系人")
	_keypad_controls()
	g.command("phone/06")
	check(g.panel.page=="phone" and g.panel.arg=="" and not on_screen("未知联系人"),"旧座机号码不能绕过现代手机的通讯录")
	hit("pad:0")
	hit("pad:clear")
	check(on_screen("输入号码"),"清空保留拨号界面")
	for k in [KEY_6,KEY_8,KEY_2,KEY_3,KEY_0,KEY_1,KEY_7,KEY_ENTER]: key(k)
	check(s.flow.flags.has("port") and not s.flow.flags.has("reply") and g.panel.arg=="6823017","hand dial before SMS")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	# 另一条路径从没打过电话的第二天开始。
	s.flow.flags.erase("port")
	s.trade.clues.erase("number")
	s.day.log.pop_back()
	check(not preload("res://ui/handset.gd").has_port_message({"reply":0}),"仅回短信不能补出供货人号码")
	hit("page/mail")
	hit("page/mail:notices")
	key(KEY_ESCAPE)
	check(g.panel.page=="mail" and g.panel.arg=="","notices to inbox")
	hit("draft_sms/1")
	hit("sms/1")
	g.command("register_port/6823017")
	check(s.flow.flags.get("reply")==1 and not s.flow.flags.has("port") and not on_screen("682-3017"),"reply does not give number")
	hit("page/mobile")
	hit("page/mail")
	check(g.panel.arg=="" and g.panel.page=="mail","reopen SMS from physical home key")
	g.panel.large_type=true
	hit("ask_port")
	check(on_screen("682-3017") and on_screen("旧街摊") and not s.flow.flags.has("port"),"ask for number without calling, keep earlier answer")
	await shot("asked017")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","return from messages")
	hit("phone")
	hit("pad:0")
	hit("pad:1")
	hit("pad:#")
	check(g.panel.page=="phone" and g.panel.arg=="01","food contact")
	hit("phone")
	key(KEY_6)
	key(KEY_2)
	key(KEY_BACKSPACE)
	g._background(true)
	g._background(false)
	for k in [KEY_8,KEY_2,KEY_3,KEY_0,KEY_1,KEY_7,KEY_ENTER]: key(k)
	check(s.flow.flags.has("port") and g.panel.page=="phone" and g.panel.arg=="6823017","中断后拨通并保存供货人号码")
	check(on_screen(s.trade.LEVELS[2]) and not on_screen("Lv.2") and on_screen("50 G") and on_screen("旧街摊"),"供货人说清起批条件、运费和眼下可用的进货途径")
	check(g.panel._choices.any(func(b):return b.get_meta("intent","")=="page/shop_rank" and b.text=="看看扩店条件") and g.panel._choices.any(func(b):return b.get_meta("intent","")=="phone" and b.text=="挂断"),"扩店先看条件，也能直接挂断")
	await shot("contact017")
	var log_size:int=s.day.log.size()
	hit("phone")
	await shot("dial017")
	hit("pad:6823017")
	hit("pad:#")
	g.panel.large_type=false
	check(s.day.log.size()==log_size and g.panel.arg=="6823017","redial without second registration")
	check(g.panel._choices.all(func(b):return b.get_meta("intent","")!="page/suppliers"),"hide suppliers until Lv.2")
	g.command("page/suppliers")
	g.command("supplier/0")
	check(g.panel.page=="phone" and s.shop_level()==1,"registration does not unlock suppliers")
	hit("page/shop_rank")
	await shot("rank-early")
	var expense:int=s.day.cash
	g.command("upgrade_shop/1")
	check(s.day.cash==expense and s.flow.rank==1,"从过期命令不能直接付款")
	hit("review_upgrade/shop:1")
	check(focus_intent()=="back" and s.day.cash==expense,"复核扩店保留原价，默认不付")
	await shot("rank-offer")
	for b:Button in g.panel._choices:
		if b.get_meta("intent","")!="upgrade_shop/1": continue
		var mouse:=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.double_click=true
		mouse.position=b.get_global_rect().get_center()
		mouse.global_position=mouse.position
		for state in [true,false]:
			mouse.pressed=state
			root.push_input(mouse,true)
		break
	check(g.panel.arg=="shop:1" and s.day.cash==expense,"快速双击报价不付款")
	key(KEY_ESCAPE)
	g.command("upgrade_shop/1")
	check(g.panel.page=="shop_rank" and g.panel.arg=="" and s.day.cash==expense,"撤回留在本页，过期付款无效")
	hit("review_upgrade/shop:1")
	g._background(true)
	g.command("upgrade_shop/1")
	g._background(false)
	check(g.panel.page=="shop_rank" and s.day.cash==expense,"失焦不能付款")
	hit("upgrade_shop/1")
	g.command("upgrade_shop/1")
	check(s.shop_level()==2 and s.day.cash==400,"one upgrade")
	s.industry.jobs["legacy"]={}
	g.command("page/management")
	check(g.panel.page=="shop_rank" and g.world.goal=="","经营管理已合入店铺")
	s.industry.jobs.erase("legacy")
	check(not on_screen("员工") and not on_screen("技能"),"removed staff and skill apps")
	check(g.panel._choices.all(func(b):return b.get_meta("intent","")!="industry/queue"),"legacy jobs cannot expose the production queue")
	check(g.panel._choices.any(func(b):return b.get_meta("intent","")=="shop/shop"),"店铺里直接翻设备图纸")
	hit("page/mobile")
	await shot("apps-normal")
	_pocket_with_direction()
	var apps:=root.gui_get_focus_owner()
	for b:Button in g.panel._choices:
		if b.get_meta("intent","")=="page/mail": b.grab_focus()
	key(KEY_DOWN)
	check(root.gui_get_focus_owner().get_meta("intent","") in ["phone","page/suppliers"],"向下进入同一列的经营应用")
	key(KEY_UP)
	check(root.gui_get_focus_owner().get_meta("intent","")=="page/mail","回到同列短信")
	apps.grab_focus()
	hit("page/suppliers")
	await shot("suppliers-normal")
	hit("supplier/0")
	await shot("goods-normal")
	key(KEY_PAGEDOWN)
	check(g.panel.page=="supply" and g.panel.arg=="1","键盘翻到下一页商品")
	click(Handset.DEFAULT_AT+Handset.DISPLAY.get_center(),MOUSE_BUTTON_WHEEL_UP)
	check(g.panel.page=="supply" and int(g.panel.arg)==0 and g.panel.get_meta("cart",[]).is_empty(),"滚轮回到首屏，未加购")
	hit("add_cart/meal")
	hit("add_cart/water")
	hit("page/cart")
	await shot("cart-normal")
	hit("remove_cart/meal")
	hit("remove_cart/water")
	check(g.panel.get_meta("cart",[]).is_empty(),"取消普通字号下的试选")
	var settings:Dictionary=g._options()
	settings.large=true
	g._apply_access(settings)
	hit("page/mobile")
	await shot("street-apps-upgraded")
	hit("page/suppliers")
	check(g.panel._choices.all(func(b):return b.get_meta("intent","")!="supplier/5"),"仅存下号码不会让港口供货人提前进入订货簿")
	for id in ["5","99","-1","other"]:
		g.command("supplier/"+id)
		check(g.panel.page=="suppliers","旧命令不能走进未解锁或不存在的商户 "+id)
	check(on_screen("运费只收 50 G") and on_screen("预计明天到") and not on_screen("预计2 天后到"),"首单先显示所选港口商家的运费和交期")
	check(not on_screen("已订购") and not on_screen("清单 0"),"首次订购不摆空清单和空运单")
	check(g.panel.find_children("*","Label",true,false).filter(func(l):return l.text=="预计明天到").size()==1,"同一到货日只显示一次")
	await shot("suppliers016")
	key(KEY_DOWN)
	key(KEY_DOWN)
	check(root.gui_get_focus_owner().get_meta("intent","")=="supplier/2" and on_screen("预计2 天后到") and not on_screen("预计明天到") and on_screen("运费只收 50 G"),"键盘改选电子市场，交期跟着商号切换")
	await shot("suppliers-electronics")
	var move:=InputEventMouseMotion.new()
	move.position=g.panel._choices.filter(func(b):return b.get_meta("intent","")=="supplier/0").front().get_global_rect().get_center()
	move.global_position=move.position
	root.push_input(move,true)
	check(root.gui_get_focus_owner().get_meta("intent","")=="supplier/0" and on_screen("预计明天到") and not on_screen("预计2 天后到"),"鼠标重新选中港口，只恢复港口报价")
	key(KEY_UP)
	check(not on_screen("预计明天到") and not on_screen("运费只收"),"离开商号时没有悬空报价")
	check(root.gui_get_focus_owner().get_meta("intent","")=="supplier/all","从供货商上移进入商品目录")
	check(g.panel._choices.all(func(b):return b.get_meta("intent","")!="page/local_stock"),"旧街不挤在供货商列表下")
	hit("supplier/all")
	check(g.panel.page=="supply" and g.panel.get_meta("supplier_index")==-1,"从目录跨商号选商品")
	key(KEY_ESCAPE)
	check(g.panel.page=="suppliers","目录退回供货商")
	hit("page/mobile")
	hit("page/local_stock")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","开通批发后仍在桌面原处叫旧街补货")
	settings.ink=true
	g._apply_access(settings)
	hit("page/suppliers")
	check(not root.gui_get_focus_owner().get_meta("handset_key",false),"重回供货商时焦点不留在机身导航上")
	if root.gui_get_focus_owner().get_meta("intent","")=="supplier/all": key(KEY_DOWN)
	check(on_screen("预计明天到"),"深墨模式下仍显示当前商号的交期")
	await shot("suppliers-contrast")
	settings.ink=false
	g._apply_access(settings)
	hit("supplier/4")
	hit("page/supply:1")
	for kind in ["satchel","patch"]:
		check(on_screen(s.inv.info(kind).name) and g.panel._choices.any(func(b):return b.get_meta("intent","")=="add_cart/"+kind and not b.disabled),"旧街制衣 "+kind)
	key(KEY_ESCAPE)
	hit("supplier/2")
	for page in [1,2]: hit("page/supply:"+str(page))
	check(on_screen(s.inv.info("kit").name) and g.panel._choices.any(func(b):return b.get_meta("intent","")=="add_cart/kit" and not b.disabled),"旧城区电子市场 kit")
	key(KEY_ESCAPE)
	hit("supplier/0")
	check(on_screen("500 mL"),"报价区分同名瓶装水")
	await shot("big016")
	hit("add_cart/meal")
	hit("cart_qty/meal")
	key(KEY_2)
	key(KEY_ENTER)
	hit("add_cart/water")
	for pair in [["meal","2 件"],["water","1 件"]]:
		check(g.panel._choices.any(func(b):return b.get_meta("intent","")=="cart_qty/"+pair[0] and b.text==pair[1]),"订购行直接显示件数 "+pair[0])
	check(not on_screen("点 ＋"),"不靠说明文字教加购")
	await shot("cart-quantities")
	key(KEY_ESCAPE)
	hit("page/cart")
	click(_key_center(0))
	check(g.panel.page=="suppliers","从供应商清单返回原入口")
	hit("supplier/0")
	check(s.day.cash==400 and s.flow.deliveries.is_empty(),"no pre-charge")
	hit("page/cart")
	hit("cart_qty/meal")
	key(KEY_1)
	key(KEY_ENTER)
	s.day.cash=68
	g.show_page("cart")
	var blocked:=false
	for b in g.panel._choices:
		if b.get_meta("intent","")=="checkout/0":
			blocked=b.disabled and "还差 1 G" in b.text and "69 G" in b.text
	check(blocked,"insufficient balance blocks checkout and preserves the total")
	await shot("cart-short")
	s.day.cash=30
	g.show_page("cart")
	hit("page/local_stock")
	check(g.panel.page=="local_stock" and s.day.cash==30,"买不起运费时改看有现货的旧街摊")
	key(KEY_ESCAPE)
	check(g.panel.page=="cart" and g.panel.get_meta("cart")==["meal","water"],"回到未付清单，不丢失选货")
	g.panel.set_meta("cart",["meal","water","bread","screw","wood"])
	g.show_page("cart")
	hit("page/cart:1")
	check(on_screen("运费 50 G") and on_screen("燕子铁箱") and on_screen("预计明天到"),"多页清单翻页仍能核价和交期")
	await shot("cart-last-short")
	hit("page/local_stock")
	check(g.panel.page=="local_stock" and s.day.cash==30,"多页清单买不起运费仍能换旧街摊")
	key(KEY_ESCAPE)
	check(g.panel.page=="cart" and g.panel.get_meta("cart").size()==5,"回来时多页清单五种都在")
	g.panel.set_meta("cart",["meal","water"])
	g.show_page("cart")
	hit("cart_qty/meal")
	key(KEY_KP_2)
	key(KEY_KP_ENTER)
	check(g.panel.get_meta("cart").count("meal")==2,"余款不足也能先试算两份")
	s.day.cash=400
	hit("cart_qty/meal")
	key(KEY_1)
	key(KEY_ENTER)
	check(g.panel.get_meta("cart")==["meal","water"],"减量不把仍有余量的货品挪到另一行")
	check(on_screen("预计明天到") and on_screen("燕子铁箱") and on_screen("运费 50 G"),"付款前核对运费、日期和取件地点")
	await shot("cart016")
	click(Vector2(1042,240),MOUSE_BUTTON_RIGHT)
	check(g.panel.page=="supply","right click back")
	hit("page/cart")
	hit("checkout/0")
	g.command("checkout/0")
	check(s.day.cash==331 and s.flow.deliveries.size()==2,"only two orders")
	check(g.panel.page=="supply_log","manifest")
	check(on_screen("一楼右侧雨棚") and on_screen("燕子铁箱") and on_screen("预计明天到") and not g.panel._choices.any(func(b):return b.get_meta("intent","")=="go_stock/delivery"),"付款后给出实际取货位置与日期，未到不可领取")
	check(on_screen("2 件") and not on_screen("已到货") and not on_screen("口粮"),"付款只报这一箱，不展示虚构的到货行")
	await shot("supply-in-transit")
	g.command("go_stock/delivery")
	check(g.panel.page=="supply_log","不能提前去不存在的配送箱")
	hit("page/suppliers")
	check(not on_screen("运费只收"),"首单后不重复拼单引导")
	# 同时有在途货、未付清单和第六家商户。
	var saved_rank:int=s.flow.rank
	s.flow.rank=4
	g.panel.set_meta("cart",["water"])
	g.show_page("suppliers")
	for cmd in ["page/cart","page/supply_log","supplier/all","supplier/5"]:
		check(g.panel._choices.any(func(b):return b.get_meta("intent","")==cmd),"完整名录保留 "+cmd)
	await shot("suppliers-full")
	s.flow.rank=saved_rank
	g.panel.set_meta("cart",[])
	g.show_page("suppliers")
	hit("supplier/0")
	hit("page/supply:1")
	hit("page/supply_log")
	key(KEY_ESCAPE)
	check(g.panel.page=="supply" and g.panel.arg=="1","从送货单返回目录原页")
	click(_key_center(1))
	hit("page/mail")
	hit("page/mail:notices")
	hit("page/supply_log")
	key(KEY_ESCAPE)
	check(g.panel.page=="mail" and g.panel.arg=="notices","从送货单返回通知")
	hit("phone_close")
	check(not g.panel.visible,"put away")
	key(KEY_P)
	hit("page/bulletin")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","handset journal returns to home")
	key(KEY_P)
	key(KEY_J)
	check(g.panel.page=="bulletin","J")
	key(KEY_J)
	key(KEY_TAB)
	check(g.panel.page=="pack","Tab")
	key(KEY_TAB)
	var store=Store.new("mobile016_"+str(Time.get_ticks_usec()))
	check(store.save(g._snapshot()),"save phone")
	var data:Dictionary=store.load_latest()
	var clone=preload("res://core/session.gd").new()
	check(clone.restore(data) and clone.flow.flags.has("port") and clone.flow.flags.get("asked_port",false) and clone.flow.deliveries.size()==2,"load phone")
	g.show_page("delivery")
	g.command("receive/1")
	check(s.flow.deliveries.size()==2,"early collection blocked")
	s.day.shop="closed"
	s.flow.close(s)
	g.show_page("report")
	g._background(true)
	g._background(false)
	check(g.panel.page=="report" and not g.paused,"report interruption")
	g.command("ack")
	check(s.close_day()=="","next day")
	s.feet=Vector2(503,615)
	s.level=1
	g._sync(true)
	g.show_page("mobile")
	hit("page/supply_log")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","从桌面到货提醒返回桌面")
	hit("page/supply_log")
	check(on_screen("已到货") and s.flow.deliveries.size()==2,"到货不等同于已入库")
	check(g.panel.find_children("*","Label",true,false).filter(func(l):return "已到货" in l.text).size()==1,"送达状态整箱只报一次")
	var waiting:Dictionary=s.flow.deliveries[0].duplicate(true)
	waiting.uid=3
	waiting.order=3
	waiting.kind="tester"
	waiting.eta=s.day.day+1
	s.flow.deliveries.append(waiting)
	g.show_page("supply_log")
	check(not on_screen("预计明天到") and not on_screen(s.inv.info("tester").name) and on_screen("已到货"),"取货不混入还在途中的下一批")
	g.show_page("supply_log","paid:3")
	check(on_screen("预计明天到") and on_screen("1 件") and not on_screen("已到货"),"新单回执和已到箱分开")
	s.flow.deliveries.pop_back()
	g.show_page("supply_log")
	check(on_screen("檐下的燕子铁箱") and not on_screen("去一楼配送箱取货"),"送货单标出物件，不代走")
	await shot("supply-arrived")
	visit_receipt("delivery","delivery")
	hit("receive/1")
	g.command("receive/1")
	await shot("delivery016")
	hit("receive_stock/2")
	g.command("receive_stock/2")
	check(s.inv.list_at("kitchen").size()==1 and s.inv.list_at("shelf").is_empty(),"delivery goes to ordinary bin only")
	check(s.inv.count_kind("meal")==1 and s.inv.count_kind("water")==1 and s.flow.deliveries.is_empty(),"claim once")
	await _soup_from_counter()
	s.market.introduce(s,"clerk","旧街")
	g.show_page("phone")
	for k in [KEY_0,KEY_5,KEY_ENTER]: key(k)
	check(g.panel.arg=="05" and g.panel._choices.all(func(b):return b.get_meta("intent","")!="market/buyers"),"05 does not show the customers' board")
	for use_key in [true,false]:
		hit("market/freight")
		check(g.panel.arg=="freight" and g.panel._choices.all(func(b):return b.get_meta("intent","")!="market/counter"),"ship schedule has no shortcut into customer orders")
		if use_key: await shot("call-freight-list")
		var cash_before:int=s.day.cash
		hit("market/freight:lumber")
		check(g.panel.arg=="freight:lumber" and on_screen("木板 × 3") and on_screen("到港") and not on_screen("品质"),"木板核对数量和船期，南堤开柜才验货")
		var cancel:Array=g.panel.card.find_children("*","Button",true,false).filter(func(b):return b.get_meta("intent","")=="back")
		check(cancel.size()==1 and cancel[0].text=="先不订" and cancel[0].has_focus(),"付款前能反悔，回车不会购买")
		if use_key:
			await shot("call-freight-review")
			key(KEY_ENTER)
		elif cancel: click(cancel[0].get_global_rect().get_center())
		check(g.panel.arg=="freight" and s.day.cash==cash_before and s.market.inbound.is_empty(),"放下报价时不扣钱、不派船")
		var card:Control=g.panel.card
		var exits:=card.find_children("*","Button",true,false).filter(func(b):return b.get_meta("intent","")=="back")
		check(exits.size()==1 and exits[0].text=="×","船期页只需合上")
		if use_key: key(KEY_ESCAPE)
		elif exits: click(exits[0].get_global_rect().get_center())
		check(g.panel.page=="phone" and g.panel.arg=="05","return to the call")
	s.flow.flags.lost=true
	s.harbor.drop_shades(s)
	g.show_page("bulletin")
	check(not on_screen("3,000 G"),"no price before inspecting original")
	g.panel.clear()
	s.day.raid="away"
	s.harbor._arrive(s,"subway")
	s.feet=Vector2(653,615)
	g._sync(true)
	g.interact("shades")
	check(g.panel.page=="shades" and s.flow.flags.has("seen_glasses") and not s.flow.flags.has("bought_glasses"),"seeing is not buying")
	g.show_page("bulletin")
	check(on_screen("3,000 G"),"journal now has price")

func _soup_from_counter() -> void:
	var s=g.s
	g.panel.clear()
	g.panel.large_type=false
	s.feet=Vector2(569,615)
	g._sync(true)
	g.interact("counter_phone")
	check(g.panel.page=="phone" and s.shop_level()==2,"counter phone opens the Lv.2 dialler")
	for digit in ["0","1","#"]: hit("pad:"+digit)
	check(on_screen("旧街摊") and g.panel._choices.all(func(b):return b.get_meta("intent","")!="supplier/0"),"扩店后旧街摊没有变成批发公司")
	hit("phone")
	hit("pad:6823017")
	hit("pad:#")
	hit("page/suppliers")
	hit("supplier/0")
	check(g.panel.page=="supply" and g.panel.get_meta("supplier_index")==0,"named supplier")
	hit("add_cart/water")
	for page in [1,2]: hit("page/supply:"+str(page))
	hit("add_cart/meat")
	hit("page/cart")
	var before:int=s.day.cash
	hit("checkout/2")
	g.command("checkout/2")
	check(s.day.cash==before-91 and s.flow.deliveries.size()==2 and s.flow.deliveries[0].eta==4,"one charge and freight from phone")
	hit("phone_close")
	_sleep()
	s.level=1
	s.feet=Vector2(preload("res://shop/supplies.gd").DELIVERY_X,615)
	g._sync(true)
	g.interact("delivery")
	await process_frame
	hit("receive/3")
	hit("receive/4")
	var ingredients:={}
	for item in s.inv.list_at("bag"):
		if item.kind in ["water","meat"]: ingredients[item.kind]=item.id
	check(ingredients.size()==2 and s.flow.deliveries.is_empty(),"both items actually delivered")
	if ingredients.size()!=2: return
	g.panel.clear()
	# Supply the extra 10 G and stove construction parts for this production fixture.
	var f=s.facilities
	s.day.post(10,"其他","零钱")
	check(f.buy(s,"stove")=="","buy stove plan")
	var parts:=[]
	for kind in f.PLANS.stove[3]:
		for n in f.PLANS.stove[3][kind]: parts.append(s.inv.add(kind,"bag",50,"材料"))
	s.feet=Vector2(1176,615)
	check(f.place(s,"stove",parts,1164,1,1,false)=="","install stove")
	g._sync(true)
	g.interact("unit_1")
	hit("facility/fill:unit_1:soup")
	hit("facility/slot:"+ingredients.meat)
	hit("facility/slot:"+ingredients.water)
	check(s.inv.items.has_all(ingredients.values()),"selection leaves ownership alone")
	hit("facility/commit:unit_1")
	check(f.units.unit_1.batch.get("left")==1 and not s.inv.items.has(ingredients.meat) and not s.inv.items.has(ingredients.water),"consume the exact delivery")
	g.panel.clear()
	_sleep()
	s.level=1
	s.feet=Vector2(1176,615)
	g._sync(true)
	g.interact("unit_1")
	hit("facility/claim:unit_1")
	g.command("facility/claim:unit_1")
	var soup:Array=s.inv.list_at("bag").filter(func(i):return i.kind=="soup")
	check(soup.size()==2 and soup.all(func(i):return i.age==0) and f.units.unit_1.batch.is_empty(),"one fresh batch on D5")
	g.panel.clear()

func _sleep() -> void:
	g.s.day.shop="closed"
	g.s.flow.close(g.s)
	g.show_page("report")
	hit("ack")
	g.s.body.consume(200,1500)
	check(g.s.close_day()=="","cross day")
