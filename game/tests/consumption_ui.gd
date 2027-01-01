extends SceneTree
## Real PackPanel menus and modal controls, with a throwaway session and no disk saves.
const Session=preload("res://core/session.gd")
const Pack=preload("res://ui/pack_panel.gd")
const T=preload("res://ui/theme.gd")
const Main=preload("res://main.gd")
const Sale=preload("res://ui/sale_grid.gd")
const Supplies=preload("res://shop/supplies.gd")
const KeyMap=preload("res://ui/keymap.gd")
var s:=Session.new()
var panel:=Pack.new()
var checks:=0
var failed:=0
var commits:=0

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,note:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(note)

func _tap(at:Vector2,button:=MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=at
		event.pressed=down
		event.button_index=button
		panel._gui_input(event)

func _menu(uid:String,op:String) -> void:
	panel._center_on(uid)
	_tap(panel._pointer,MOUSE_BUTTON_RIGHT)
	var row:=panel._menu.find_custom(func(entry):return entry[0]==op)
	check(row>=0,"menu "+op)
	if row>=0: _tap(panel._menu_origin+Vector2(87,24+48*row))

func _escape() -> void:
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_ESCAPE
	panel._input(key)

func _key(code:Key) -> void:
	var key:=InputEventKey.new()
	key.keycode=code
	for down in [true,false]:
		key.pressed=down
		root.push_input(key,true)

func _digits(text:String)->void:
	for digit in text:
		var key:=InputEventKey.new()
		key.keycode=digit.unicode_at(0)
		key.unicode=digit.unicode_at(0)
		for down in [true,false]:
			key.pressed=down
			root.push_input(key,true)

func _click_button(button:Control)->void:
	var at:=button.get_global_rect().get_center()
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=at
		event.global_position=at
		event.pressed=down
		event.button_index=MOUSE_BUTTON_LEFT
		root.push_input(event,true)

func _shot(label:String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:="user://pack-"+label+".png"
	check(root.get_texture().get_image().save_png(path)==OK,"capture "+label)
	print(root.size," ",ProjectSettings.globalize_path(path))

func _layout(dialog:Control) -> void:
	var visible:Array[Rect2]=[]
	var fits:=true
	var title:Label=dialog.get_child(0)
	var px:=T.px(Pack.ItemText.NAME_PX)
	check(title.get_theme_font("font")==T.story() and title.get_theme_font_size("font_size")==px and T.story().get_string_size(title.text,0,-1,px).x<=title.size.x,"确认时物名沿用背包字体且完整显示 "+title.text)
	for child in dialog.get_children():
		if not child is Control or not child.visible: continue
		var rect:Rect2=child.get_rect()
		if child is Button or child is LineEdit or child is Label and child!=title:
			check(child.get_theme_font("font")==T.FONT and child.get_theme_font_size("font_size")>=T.px(18),"深墨操作与余量共用背包正文字 "+dialog._op)
		if child is OptionButton:
			var menu:PopupMenu=child.get_popup()
			check(menu.get_theme_font("font")==T.FONT and menu.get_theme_font_size("font_size")==child.get_theme_font_size("font_size"),"验水工具的列表与选中项同字")
		if not dialog._sheet.encloses(rect): fits=false
		for other in visible:
			if other.intersects(rect): fits=false
		visible.append(rect)
	check(fits,"modal controls fit without overlap: "+dialog._op)
	check(dialog.is_ancestor_of(root.gui_get_focus_owner()),"modal owns keyboard focus")
	if dialog._op in ["eat","drink","pour"]:
		for control in [dialog._preview,dialog._ok]:
			var font:Font=control.get_theme_font("font")
			var width:=font.get_string_size(control.text,0,-1,control.get_theme_font_size("font_size")).x
			check(width<=control.size.x,"吃喝预览与确认按钮完整显示 "+control.text)

func _opening() -> void:
	var state:=Session.new()
	state.new_game(31)
	state.flow.walk(state)
	var view:=Pack.new()
	root.add_child(view)
	view.setup(state.inv,"opening_box","旧街木箱",T.FONT)
	view.connect_actions(state,Callable())
	await process_frame
	await _shot("opening")
	_key(KEY_E)
	_key(KEY_E)
	view._process(.5)
	var unit:Dictionary=state.inv.list_at("opening_box").front()
	view._center_on(unit.id)
	view._show_menu(unit.id)
	check(view._menu==[["move","拿取"]],"unowned goods only offer pickup")
	_key(KEY_ESCAPE)
	_key(KEY_F)
	check(state.flow.complete(state) and state.inv.list_at("opening_box").is_empty(),"one keyboard action for opening kit")
	view.setup(state.inv,"bag","随身包",T.FONT)
	view.connect_actions(state,Callable())
	await process_frame
	check(not view._windows.has("gear"),"旧街先整理清仓物件，未出现空装备栏")
	var seen:=[]
	view.inspect_requested.connect(func(id):seen.append(id))
	_key(KEY_V)
	_key(KEY_H)
	check(seen.is_empty() and state.inv.held=="","快捷键不能提前打开检视或装备")
	var water:Dictionary=state.inv.list_at("bag").filter(func(it):return it.kind=="water").front()
	view._center_on(water.id)
	var mouse:=InputEventMouseButton.new()
	mouse.position=view._pointer
	mouse.button_index=MOUSE_BUTTON_RIGHT
	mouse.pressed=true
	view._gui_input(mouse)
	mouse.pressed=false
	view._gui_input(mouse)
	check(view._menu.map(func(entry):return entry[0])==["drink"],"清仓饮用只有一个入口，暂不出现售货、固定和丢弃")
	await _shot("opening-water")
	_key(KEY_ESCAPE)
	state.inv.finish_run(true)
	state.flow.stage="setup"
	for step in ["prints","till","shelf"]: state.flow.do_step(state,step)
	state.flow.flags.view_shelf=true
	var plate:String=state.carried("open_plate").id
	check(state.inv.move(plate,"shelf")=="" and not state.flow.displayed(state),"薄柜里的营业牌不算商品")
	state.flow.do_step(state,"sign")
	check(state.flow.stage=="setup" and state.inv.move(plate,"bag")=="","还有可卖的货时，先陈列再挂牌")
	view.setup(state.inv,"shelf","薄柜",T.FONT)
	view.connect_actions(state,Callable())
	# The physical desktop cursor may overlap the test window at some sizes.
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	check(view._primary(view._focus_id())=="display" and state.inv.items[view._focus_id()].kind=="beef","首次陈列优先选首客需要的罐头")
	await _shot("shelf")
	_key(KEY_E)
	check(state.inv.list_at("shelf").size()==1 and state.flow.displayed(state),"display selected item")
	view.free()

func _gear() -> void:
	var state:=Session.new()
	state.new_game(32)
	state.flow.stage="trading"
	state.inv.opening_kit=false
	var gun:String=state.inv.add("slug_pistol","bag",55,"商贩")
	var water:String=state.inv.add("water","bag",55,"商贩")
	check(state.inv.equip(gun)=="","initial weapon")
	var prior:=panel
	panel=Pack.new()
	root.add_child(panel)
	panel.setup(state.inv,"bag","随身包",T.FONT)
	panel.connect_actions(state,Callable())
	await process_frame
	_menu(water,"hold")
	check(not panel._replacement.is_empty() and state.inv.held=="" and state.inv.equipped["武器"]==gun,"hand requires explicit replacement")
	_escape()
	check(panel._replacement.is_empty() and state.inv.items[gun].loc=="worn","escape keeps weapon equipped")
	while state.inv.add("document","bag",40,"街角")!="": pass
	_menu(water,"hold")
	_tap(panel._menu_origin+Vector2(70,72))
	check(state.inv.held=="" and state.inv.equipped.get("武器","")==gun and panel._hint.contains("背包"),"full bag swap: %s / %s / %s"%[state.inv.held,state.inv.equipped,panel._hint])
	for item in state.inv.list_at("bag"):
		if item.kind=="document": state.inv.remove(item.id)
	_menu(water,"hold")
	_tap(panel._menu_origin+Vector2(70,72))
	check(state.inv.held==water and state.inv.items[gun].loc=="bag" and not state.inv.equipped.has("武器"),"confirmed swap returns weapon")
	_menu(gun,"wear")
	check(state.inv.held=="" and state.inv.equipped["武器"]==gun,"real weapon clears temporary reference")
	var before:Dictionary=state.inv.items.duplicate(true)
	for side in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var original:Rect2=panel._windows.gear.rect
		var at:Vector2=original.get_center()+side*(original.size*.5-Vector2(12,12))
		var down:=InputEventMouseButton.new()
		down.position=at
		down.button_index=MOUSE_BUTTON_LEFT
		down.pressed=true
		panel._gui_input(down)
		var move:=InputEventMouseMotion.new()
		move.position=at+side*26
		panel._gui_input(move)
		down.position=move.position
		down.pressed=false
		panel._gui_input(down)
		var win:Dictionary=panel._windows.gear
		check(win.open and win.rect.size.y>original.size.y and win.rect.size==panel._windows.bag.rect.size,"resize grip "+str(side))
		down.pressed=true
		down.double_click=true
		down.position=win.rect.position+Vector2(80,30)
		down.shift_pressed=side==Vector2(1,1)
		panel._gui_input(down)
		check(win.scale==1. and panel._windows.bag.scale==1.,"title reset")
	check(state.inv.items==before and not panel._snap,"resize does not change possessions")
	panel.setup(state.inv,"bag","随身包",T.FONT)
	panel._snap=true
	panel.connect_actions(state,Callable())
	check(not panel._snap,"snapping preference survives reopening")
	var locked:String=state.inv.add("fitting","kitchen",40,"街角")
	var loose:String=state.inv.add("apple","kitchen",40,"街角")
	state.inv.move(locked,"kitchen",5,3)
	state.inv.move(loose,"kitchen",4,3)
	state.inv.set_mark([locked],"lock",true)
	state.level=1
	state.feet=Vector2(Pack.Places.SHOP.kitchen[0],615)
	panel.setup(state.inv,"kitchen","副柜",T.FONT)
	panel.connect_actions(state,Callable())
	_tap(panel._sort_area("kitchen").get_center())
	check(state.inv.items[locked].x==5 and state.inv.items[locked].y==3 and state.inv.items[loose].x==0 and state.inv.items[loose].y==0,"cabinet sort preserves locked goods")
	panel.free()
	panel=prior

func _mending() -> void:
	var state:=Session.new()
	state.new_game(119)
	state.flow.stage="trading"
	state.flow.rank=1
	state.inv.opening_kit=false
	state.day.cash=0
	var prior:=panel
	panel=Pack.new()
	root.add_child(panel)
	panel.setup(state.inv,"bag","随身包",T.FONT)
	panel.connect_actions(state,Callable())
	var spare:=state.inv.add("spare_filter","bag",55,"手作台")
	panel._selected=spare
	await process_frame
	_key(KEY_E)
	check(state.inv.items[spare].get("personal",false) and Pack.ReturnFilter.available(state)=="","出发前用键盘自留")
	_menu(spare,"personal")
	check(Pack.ReturnFilter.available(state)==spare and panel._focus_id()==spare,"右键取消自留，不扣滤芯")
	panel._pinned=true
	await _shot("filter-ready")
	for pair in [["gloves","patch"],["fire_axe","kit"]]:
		var gear:=state.inv.add(pair[0],"bag",70,"随身")
		var part:=state.inv.add(pair[1],"bag",47,"手作台")
		state.inv.items[gear].uses_left=0
		panel._center_on(gear)
		_tap(panel._pointer,MOUSE_BUTTON_RIGHT)
		check(panel._menu.any(func(entry):return entry[0]=="mend" and "47" in entry[1]),"显示实际消耗和品质")
		await _shot("mend-"+pair[1])
		state.inv.items[part].marked=true
		panel._menu_action("mend")
		check(state.inv.items.has(part) and state.inv.items[gear].uses_left==0,"临时标记时旧报价失效")
		state.inv.items[part].erase("marked")
		_menu(gear,"mend")
		panel._menu_action("mend")
		check(not state.inv.items.has(part) and not state.inv.items[gear].has("uses_left") and state.day.cash==0,"用实物修好原件，重复输入不收费")
		state.inv.remove(gear)
	panel.free()
	panel=prior

func _intake_feedback() -> void:
	var state:=Session.new()
	state.new_game(119)
	state.flow.stage="trading"
	var prior:=panel
	var large:=T.large
	T.large=true
	panel=Pack.new()
	root.add_child(panel)
	panel.setup(state.inv,"bag","随身包",T.FONT)
	panel.connect_actions(state,Callable())
	var bottle:=state.inv.add("water","bag",60,"旧街")
	var tall:=state.inv.add("water_large","bag",60,"旧街")
	state.inv.items[bottle].proof=2
	state.inv.items[tall].proof=2
	var beef:=state.inv.add("beef","bag",60,"旧街")
	var meal:=state.inv.add("meal","bag",60,"旧街")
	await process_frame
	_menu(bottle,"drink")
	var dialog:=panel._consumption
	check(dialog._qty.text=="500" and "还缺 1000 mL" in dialog._preview.text,"500 mL 不承诺解渴")
	await _shot("half-litre")
	dialog._ok.pressed.emit()
	check(state.inv.items[bottle].ml==0 and panel._hint=="瓶空了，还缺 1000 mL 水。","空瓶报告真实缺口")
	_menu(tall,"drink")
	dialog=panel._consumption
	check(dialog._qty.text=="1000" and "瓶里剩 500 mL" in dialog._preview.text,"够喝时只取所需分量")
	_layout(dialog)
	dialog._ok.pressed.emit()
	check(state.inv.items[tall].ml==500 and "还剩 500 mL" in panel._hint and "喝够了" in panel._hint,"喝够后说明余量")
	_menu(tall,"drink")
	dialog=panel._consumption
	check(not dialog._qty.text and dialog._ok.disabled,"不渴时可以再喝，但不能默认喝完整瓶")
	dialog._set_amount(150)
	check(dialog._qty.text=="150" and "瓶里剩 350 mL" in dialog._preview.text and "已喝够" in dialog._preview.text,"手调分量同步说明余量")
	_escape()
	state.body.water=0
	_menu(beef,"eat")
	dialog=panel._consumption
	check("饱腹 +60，还差 40" in dialog._preview.text and "空罐" in dialog._preview.text,"罐头吃后仍有缺口")
	_layout(dialog)
	await _shot("beef-hunger")
	dialog._ok.pressed.emit()
	check(state.inv.items[beef].kind=="empty_beef" and "饱腹还差 40 点" in panel._hint,"罐头只抵实际饱腹")
	_menu(meal,"eat")
	dialog=panel._consumption
	check("饱腹 +40" in dialog._preview.text and "吃完就饱了" in dialog._preview.text,"只显示可补的饱腹")
	dialog._ok.pressed.emit()
	check(state.body.food==100 and "吃饱" in panel._hint,"足量后报告吃饱")
	var raw:=state.inv.add("water","bag",60,"街角")
	state.body.water=1300
	_menu(raw,"drink")
	var unknown:String=panel._consumption._preview.text
	check(panel._consumption._qty.placeholder_text=="按需" and panel._consumption._ml==-1,"不根据未知水质猜出默认毫升")
	await _shot("unknown-auto")
	_escape()
	state.inv.items[raw].quality=10.
	_menu(raw,"drink")
	dialog=panel._consumption
	check(dialog._preview.text==unknown and "水质" in unknown and dialog._ok.text=="还是喝","未检测时不泄露污染程度")
	check(root.gui_get_focus_owner()==dialog._cancel,"危险饮用仍需主动选择")
	dialog._ok.pressed.emit()
	check(state.body.water==1500 and state.inv.items[raw].ml==100 and state.body.ILLNESS_LINES[2] in panel._hint,"实际少补水时保留生病反馈")
	panel.free()
	panel=prior
	T.large=large

# 从背包菜单经引擎输入框、确认按钮到原瓶结算。只在过量时限制确定，不改写玩家输入。
func _single_amount(large:bool)->void:
	var state:=Session.new()
	state.new_game(102)
	state.flow.stage="trading"
	var prior:=panel
	var style:=[T.large,T.deep,T.hints]
	T.large=large
	T.deep=large
	T.hints=false
	panel=Pack.new()
	root.add_child(panel)
	panel.setup(state.inv,"bag","随身包",T.FONT)
	panel.connect_actions(state,Callable())
	panel._large=large
	var water:=state.inv.add("water","bag",60,"旧街")
	var bottle:=state.inv.add("bottle","bag",50,"回收")
	state.inv.items[water].quality=70.
	var suffix:="-large" if large else "-normal"
	await process_frame
	panel._center_on(water)
	_tap(panel._pointer,MOUSE_BUTTON_RIGHT)
	var ops:=panel._menu.map(func(row):return row[0])
	check(ops.count("drink")==1 and "measure" not in ops and "pour" in ops,"饮用与倒入各一次")
	await _shot("one-drink"+suffix)
	_escape()
	panel._center_on(water)
	_key(KEY_E)
	await process_frame
	var d:=panel._consumption
	_layout(d)
	check(d._op=="drink" and d._qty.text=="500" and d._cancel.has_focus(),"未知水 E 只预览，默认放回")
	check(d.get_children().any(func(c):return c is Pack.ConsumptionDialog.ItemView and c.notes.get("液面","").contains("500 mL")),"瓶中液面取自这瓶水")
	check(d.find_children("*","LineEdit",true,false).size()==1 and d.find_children("*","Slider",true,false).is_empty(),"只有一个毫升输入框")
	for b in d.find_children("*","Button",true,false):
		check("mL" not in b.text and b.text!="全部","无固定档位")
	_key(KEY_ENTER)
	check(not is_instance_valid(panel._consumption) and state.inv.items[water].ml==500 and state.body.water==0,"默认回车不喝未知水")
	_menu(water,"pour")
	panel._center_on(bottle)
	_tap(panel._pointer)
	await process_frame
	d=panel._consumption
	_layout(d)
	_key(KEY_UP)
	check(d._qty.has_focus(),"分装量可从确认键上移直达")
	_digits("430")
	await process_frame
	check(d._qty.text=="430" and "原瓶 70 mL" in d._preview.text and "另一瓶 430 mL" in d._ok.accessibility_description,"键入 430，两瓶数量同步显示与朗读")
	await _shot("pour-430"+suffix)
	_key(KEY_ENTER)
	check(d._ok.has_focus() and state.inv.items[water].ml==500,"编辑回车只结束输入")
	_key(KEY_ENTER)
	check(state.inv.items[water].ml==70 and state.inv.items[bottle].ml==430,"确认后原件只分装一次")
	_menu(water,"drink")
	await process_frame
	d=panel._consumption
	check(d._qty.text=="70" and "没测过" in d._risk.text and d._cancel.has_focus(),"七十毫升保留风险和原瓶")
	check(d.get_children().any(func(c):return c is Pack.ConsumptionDialog.ItemView and c.notes.get("液面","").contains("70 mL")),"分装后同一瓶的液面降低")
	_layout(d)
	await _shot("seventy"+suffix)
	_key(KEY_UP)
	_digits("71")
	await process_frame
	check(d._ok.disabled and d._qty.text=="71" and "70" in d._preview.text,"超量不能替玩家改成喝完")
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	check(not is_instance_valid(panel._consumption) and state.inv.items[water].ml==70 and panel._focus_id()==water,"取消回到本瓶")
	_menu(water,"pour")
	panel._center_on(bottle)
	_tap(panel._pointer)
	d=panel._consumption
	var before:=state.inv.dump().duplicate(true)
	_key(KEY_UP)
	_digits("17")
	await process_frame
	check("重测" in d._risk.text and d._qty.text=="17","混水前说明水质证明作废")
	panel.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	d._ok.pressed.emit()
	check(not is_instance_valid(panel._consumption) and before==state.inv.dump(),"失焦后残留确定事件不能动任何一瓶")
	_menu(water,"drink")
	await process_frame
	d=panel._consumption
	_key(KEY_UP)
	_digits("23")
	await process_frame
	check("47 mL" in d._preview.text and "23 毫升" in d._qty.accessibility_description and "没测过" in d._ok.accessibility_description,"未知水只预览物理余量")
	_key(KEY_ENTER)
	check(d._cancel.has_focus() and before==state.inv.dump(),"风险饮用输完仍停在算了")
	_click_button(d._ok)
	d._ok.pressed.emit()
	check(state.inv.items[water].ml==47 and state.body.water==23 and state.inv.items[bottle].ml==430,"主动喝 23，不重扣")
	state.inv.items[water].proof=2
	_menu(water,"drink")
	await process_frame
	d=panel._consumption
	check(d._qty.text=="47" and d._ok.has_focus(),"已验过的余量仍可直接确认")
	_key(KEY_ENTER)
	check(state.inv.items[water].ml==0 and state.inv.items[water].kind=="empty_bottle" and state.body.water==70,"喝完留下原瓶")
	panel._center_on(water)
	_tap(panel._pointer,MOUSE_BUTTON_RIGHT)
	check(not panel._menu.any(func(row):return row[0] in ["drink","pour"]),"空瓶不再提供喝或倒")
	_escape()
	_menu(bottle,"drink")
	await process_frame
	d=panel._consumption
	_click_button(d._qty)
	check(d._qty.has_focus() and d._qty.has_selection(),"点分装瓶的数字可直接替换")
	_digits("31")
	_click_button(d._ok)
	check(state.inv.items[bottle].ml==399 and state.body.water==101,"同帧键入并确认不沿用旧数量")
	_menu(bottle,"drink")
	await process_frame
	d=panel._consumption
	_click_button(d._qty)
	_digits("400")
	_click_button(d._ok)
	check(is_instance_valid(panel._consumption) and state.inv.items[bottle].ml==399 and d._ok.disabled,"同帧超量也禁止喝下")
	_escape()
	panel.free()
	panel=prior
	T.large=style[0]
	T.deep=style[1]
	T.hints=style[2]

func _cabinet_provisions() -> void:
	var state:=Session.new()
	state.new_game(119)
	state.flow.stage="ready"
	state.inv.opening_kit=false
	state.flow.before_sleep(state)
	state.level=1
	state.feet=Vector2(Pack.Places.SHOP.kitchen[0],615)
	var prior:=panel
	panel=Pack.new()
	root.add_child(panel)
	panel.setup(state.inv,"kitchen",state.inv.bin_name(),T.FONT)
	panel.connect_actions(state,Callable())
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var meal:=panel._focus_id()
	var gift:=state.inv.list_at("kitchen")
	check(gift.size()==4 and panel._windows.kitchen.open and panel._provision_op(meal)=="eat","次日站在副柜旁，开业礼可见并可选食用")
	check(panel._primary(meal)=="take" and state.body.food==0,"只选中口粮，E 仍为拿取")
	var old_large:=T.large
	var old_deep:=T.deep
	for style in [[false,false,1.,"normal"],[true,false,.6,"large"],[true,true,1.,"ink"]]:
		T.large=style[0]
		T.deep=style[1]
		panel._large=T.large
		panel._dark=T.deep
		panel._surface=panel.StockGrid.surface(T.deep)
		panel._windows.kitchen.scale=style[2]
		panel._layout_windows()
		panel.queue_redraw()
		var area:=panel._provision_area()
		check(panel._windows.kitchen.rect.encloses(area) and not panel._grids.kitchen.area.intersects(area)
			and not area.intersects(panel._sort_area("kitchen")) and not area.intersects(panel._take),"食用与整理、全取各有位置")
		for op in ["eat","drink"]:
			check(T.FONT.get_string_size(Pack.ConsumptionDialog.TITLES[op],0,-1,T.px(22)).x+28<=area.size.x,"柜边操作文字完整 "+op)
		await _shot("gift-"+style[3])
		_tap(area.get_center())
		check(is_instance_valid(panel._consumption) and panel._consumption._op=="eat","点食用先看分量")
		if not is_instance_valid(panel._consumption): continue
		_layout(panel._consumption)
		_key(KEY_ESCAPE)
		check(not is_instance_valid(panel._consumption) and panel._focus_id()==meal and state.inv.list_at("kitchen")==gift,"取消保留整份礼物")
	if meal!="":
		_tap(panel._provision_area().get_center())
		state.feet.x=500
		panel._consumption._ok.pressed.emit()
		_key(KEY_F)
		check(state.inv.list_at("kitchen")==gift and state.body.food==0 and "够不着" in panel._hint,"柜旁开窗后离开，旧确认和全取都失效")
		state.feet.x=Pack.Places.SHOP.kitchen[0]
		_tap(panel._provision_area().get_center())
		panel._consumption._ok.pressed.emit()
		var water:=panel._focus_id()
		check(state.body.food==100 and not state.inv.items.has(meal) and panel._provision_op(water)=="drink","吃掉一份后只选中可饮水")
		_tap(panel._provision_area().get_center())
		panel._consumption._ok.pressed.emit()
		check(state.body.water==500 and state.inv.items[water].kind=="empty_bottle" and state.inv.items[water].loc=="kitchen","柜旁饮水，原位留空瓶")
		var other:=panel._focus_id()
		_key(KEY_E)
		check(state.inv.items[other].loc=="bag" and state.body.water==500,"另一瓶可用 E 带走，不会代喝")
	var left:=Supplies.local_left(state,"water")
	check(Supplies.local_buy(state,"water",state.day.day,left)=="","旧街补进一瓶")
	state.feet.x=624
	panel.setup(state.inv,"kitchen",state.inv.bin_name(),T.FONT)
	panel.connect_actions(state,Callable())
	var purchase:=panel._focus_id()
	check(panel._provision_op(purchase)=="drink" and state.inv.items[purchase].origin=="旧街摊","前场打开副柜能找到新送的水")
	var menu_key:=InputEventKey.new()
	menu_key.pressed=true
	menu_key.shift_pressed=true
	menu_key.keycode=KEY_F10
	panel._input(menu_key)
	check(panel._menu.any(func(row):return row[0]=="drink"),"键盘菜单仍可主动饮用")
	_escape()
	state.inv.set_mark([purchase],"marked",true)
	check(panel._first_provision()=="" and panel._provision_op(purchase)=="","给人留的水不做快捷推荐")
	state.inv.set_mark([purchase],"marked",false)
	state.inv.items[purchase].proof=0
	check(panel._first_provision()=="","未经检测的水不自动选中")
	panel._selected=purchase
	_tap(panel._provision_area().get_center())
	check(is_instance_valid(panel._consumption) and root.gui_get_focus_owner()==panel._consumption._cancel,"自己选未检水时仍需确认风险")
	_escape()
	state.inv.items[purchase].proof=1
	var stock:=state.inv.list_at("kitchen")
	state.feet.x=831
	_key(KEY_E)
	check(panel._primary(purchase)=="" and not panel._can_take_all() and state.inv.list_at("kitchen")==stock,"离开前场不能凭旧窗口继续拿取")
	state.feet.x=624
	state.day.raid="away"
	_key(KEY_F)
	check(not panel._cabinet_access() and panel._provision_op(purchase)=="" and state.inv.list_at("kitchen")==stock,"夜探不能隔空喝水或转移库存")
	panel.free()
	panel=prior
	T.large=old_large
	T.deep=old_deep

func _counter() -> void:
	var saved:=KeyMap.dump()
	var game:=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	KeyMap.restore({})
	var state=game.s
	state.flow.stage="trading"
	state.flow.rank=2
	state.day.day=3
	state.day.cash=100
	state.market.flags.shop_rank=2
	state.level=1
	state.feet=Vector2(624,615)
	game._sync(true)
	state.body.hunger=300
	state.body.thirst=3000
	state.body.water=1300
	var a:String=state.inv.add("water","bag",44,"商贩")
	var b:String=state.inv.add("water","shelf",44,"商贩")
	var instrument:String=state.inv.add("tester_pro","bag",44,"商贩")
	state.inv.add("test_cell","bag",44,"商贩")
	for uid in [a,b]:
		state.inv.items[uid].quality=70
		state.inv.items[uid].proof=1
	state.trade.generate(state.day,state.draw_seed,state.market.flags,state.market.orders)
	state.trade.queue=[{"id":"keeper","name":"街坊","kind":"water","story":false,"seller":false,
		"line":"家里断水了。","more":"能喝的。","offers":[],"rate":100,"water_min":60,"budget":100}]
	check(state.trade.open(state.day,state.market.orders)=="" and state.trade.start_service()=="","visit")
	game.show_page("dialog")
	game.panel._responses_view()
	_key(KEY_TAB)
	check(game.panel.page=="pack","Tab during conversation")
	_key(KEY_TAB)
	check(game.panel.page=="dialog" and game.panel._responses,"return to replies")
	game.show_page("retail")
	var grid=game.panel.get_children().filter(func(node):return node is Sale).front()
	grid._select([a,b])
	check(grid._quote.price==80,"quote before drink")
	_key(KEY_TAB)
	check(game.panel.page=="pack","Tab during sale")
	panel=game.panel.pack
	await process_frame
	check(panel._windows.gear.open and state.body.status().contains("饥饿") and state.body.status().contains("口渴"),"gear status")
	_menu(a,"drink")
	panel._consumption._set_amount(200)
	panel._consumption._ok.pressed.emit()
	check(state.body.status()=="饥饿" and state.inv.items[a].ml==300,"thirst clears immediately")
	_menu(instrument,"cell")
	panel._consumption._ok.pressed.emit()
	check(KeyMap.rebind(KEY_TAB,KEY_Y)=="","remap")
	_key(KEY_Y)
	check(game.panel.page=="retail" and game.panel.sale_ids==[b],"revoke consumed bottle only")
	grid=game.panel.get_children().filter(func(node):return node is Sale).front()
	grid._select([a])
	check(grid._quote.price==64,"partial drink repriced")
	_key(KEY_TAB)
	check(game.panel.page=="retail","former binding disabled")
	_key(KEY_Y)
	check(game.panel.page=="pack","remapped opening")
	panel=game.panel.pack
	await process_frame
	_menu(a,"test")
	_key(KEY_Y)
	check(game.panel.page=="pack" and state.inv.items[a].proof==1,"remapped cancel stays in pack")
	_menu(a,"test")
	panel._consumption._ok.pressed.emit()
	_key(KEY_Y)
	check(game.panel.page=="retail" and game.panel.sale_ids==[b] and state.inv.items[a].proof==3,"revoke retested bottle only")
	check(state.trade.serving and state.trade.current().budget==100 and state.day.cash==100,"preserve visit and budget")
	game.queue_free()
	await process_frame
	await create_timer(.25).timeout
	KeyMap.restore(saved)

func _run() -> void:
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots"):
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--capture-size="):
				var sizes:=arg.trim_prefix("--capture-size=").split("x")
				root.borderless=true
				root.size=Vector2i(int(sizes[0]),int(sizes[1]))
	await _opening()
	await _gear()
	await _mending()
	await _intake_feedback()
	for large in [false,true]: await _single_amount(large)
	await _cabinet_provisions()
	s.new_game(42)
	s.flow.stage="trading"
	root.add_child(panel)
	panel.setup(s.inv,"bag","随身包",T.FONT)
	panel.connect_actions(s,Callable())
	panel.changed.connect(func():commits+=1)
	var water:String=s.inv.add("water_large","bag",55,"商贩")
	var soup:String=s.inv.add("soup","bag",55,"商贩")
	var bottle:String=s.inv.add("bottle","bag",55,"商贩")
	var instrument:String=s.inv.add("tester_pro","bag",55,"商贩")
	var cell:String=s.inv.add("test_cell","bag",55,"商贩")
	T.large=true
	panel._large=true
	await process_frame
	panel._selected=water
	check(panel._primary(cell)=="fit_cell" and panel._primary(instrument)=="cell","电池和检测器两端都能装入")
	_menu(cell,"fit_cell")
	check(panel._consumption._sample.id==instrument and panel._consumption._targets[0].id==cell,"从电池打开正确的检测器")
	_escape()
	check(s.inv.items.has(cell) and commits==0,"装入前可以反悔")
	panel._selected=water
	check(panel._primary(water)=="drink","uncharged instrument does not hide drinking")
	_key(KEY_E)
	await process_frame
	_layout(panel._consumption)
	check(root.gui_get_focus_owner()==panel._consumption._cancel,"risky action is opt-in")
	check(panel._consumption._change.visible and panel._consumption._change.text=="先验水" and "1500 mL" in panel._consumption._preview.text,"可从风险处直接验水")
	await _shot("risk")
	panel._consumption._change.pressed.emit()
	await process_frame
	_layout(panel._consumption)
	check(panel._consumption._op=="test" and panel._consumption._change.text=="装入电池","缺电时指向装入操作")
	await _shot("no-cell")
	panel._consumption._change.pressed.emit()
	await process_frame
	_layout(panel._consumption)
	check(panel._consumption._op=="cell" and s.inv.items.has(cell),"仍须确认装入")
	await _shot("insert")
	_key(KEY_ESCAPE)
	check(root.gui_get_focus_owner()==panel and panel._focus_id()==water,"cancel returns keyboard focus to water")
	_menu(water,"drink")
	await process_frame
	_layout(panel._consumption)
	await _shot("measure")
	check(panel._consumption._ok.text=="还是喝" and panel._consumption._risk.text.contains("没测过"),"unknown warning")
	panel._consumption._set_amount(700)
	check(panel._consumption._qty.text=="700" and panel._consumption._preview.text.contains("800 mL"),"amount and projection")
	check(panel._consumption._ok.accessibility_description.contains("800 mL"),"accessible preview follows the selected amount")
	panel._consumption._change.pressed.emit()
	panel._consumption._drink.pressed.emit()
	check(panel._consumption._op=="drink" and panel._consumption._qty.text=="700","去验水再返回，仍是刚挑的分量")
	_escape()
	check(not is_instance_valid(panel._consumption) and s.inv.items[water].ml==1500 and commits==0,"cancel does not consume")
	_key(KEY_E)
	panel._consumption._change.pressed.emit()
	panel._consumption._change.pressed.emit()
	await process_frame
	_layout(panel._consumption)
	panel._consumption._ok.pressed.emit()
	check(not s.inv.items.has(cell) and commits==1,"battery replacement")
	check(panel._focus_id()==water and s.inv.items[water].proof==0,"装好后选回水瓶，尚未耗电")
	check(panel._primary(water)=="test","charged instrument gives a test action for unknown water")
	_menu(water,"test")
	var modal:=panel._consumption
	await process_frame
	_layout(modal)
	await _shot("test")
	modal._ok.pressed.emit()
	modal._ok.pressed.emit()
	check(s.inv.items[water].proof==3 and s.inv.items[instrument].battery.charge==9 and commits==2,"one sample, one charge")
	_menu(water,"drink")
	panel._consumption._set_amount(700)
	panel._consumption._ok.pressed.emit()
	check(s.inv.items[water].ml==800 and s.body.water==700 and commits==3,"measured consumption")
	_menu(water,"pour")
	_key(KEY_RIGHT)
	for step in 5:
		if panel._focus_id()==bottle: break
		_key(KEY_RIGHT)
	_key(KEY_ENTER)
	await process_frame
	_layout(panel._consumption)
	check(panel._consumption._maximum==800,"limit")
	panel._consumption._set_amount(310)
	panel._consumption._ok.pressed.emit()
	check(s.inv.items[bottle].ml==310 and s.inv.items[water].ml==490 and commits==4,"choose bottle")
	_menu(water,"pour")
	panel._center_on(bottle)
	_tap(panel._pointer)
	check("混在一起" in panel._consumption._risk.text and "水质就得重测" in panel._consumption._risk.text,"mixing reminder")
	_escape()
	check(s.inv.items[bottle].proof==3 and commits==4,"cancel retains proof")
	panel._batch=[soup,water]
	_menu(soup,"eat")
	await process_frame
	_layout(panel._consumption)
	check("饱腹 +45" in panel._consumption._preview.text and "300 mL" in panel._consumption._preview.text,"先看汤能补多少")
	await _shot("soup")
	panel._consumption._ok.pressed.emit()
	check(not s.inv.items.has(soup) and s.inv.items[water].ml==490 and commits==5,"only requested food")
	_menu(water,"drink")
	s.flow.report={"date":1}
	panel._consumption._ok.pressed.emit()
	check(s.inv.items[water].ml==490 and commits==5,"report gate checked at commit")
	panel._show_menu(water)
	check(not panel._menu.any(func(entry):return entry[0] in ["drink","test","measure","pour"]),"report hides options")
	await process_frame
	panel.free()
	T.large=false
	await _counter()
	print("背包弹窗：%d / %d"%[checks-failed,checks])
	quit(1 if failed or checks<80 else 0)
