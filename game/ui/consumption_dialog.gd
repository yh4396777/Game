extends Control
## The modal owns preview copies only. An accepted click rechecks both physical
## objects and the allowed windows in PackPanel before touching inventory.
signal finished(error:String, note:String, changed:bool)
const T = preload("res://ui/theme.gd")
const C = preload("res://pack/consumables.gd")
const ItemText = preload("res://ui/item_text.gd")
const ItemView = preload("res://ui/item_view.gd")
const TITLES := {"eat":"食用","drink":"饮用","pour":"倒入","test":"检测水质","cell":"更换电池"}
var _s
var _access:Callable
var _op:String
var _sample:Dictionary
var _water:Dictionary={}
var _draft:Variant=null
var _targets:Array=[]
var _choice:OptionButton
var _qty:LineEdit
var _unit:Label
var _maximum:=0
var _ml:=0
var _preview:Label
var _risk:Label
var _ok:Button
var _cancel:Button
var _change:Button
var _drink:Button
var _sheet:Rect2
var _done:=false

func open(session,action:String,item:Dictionary,access:Callable,target:String="") -> void:
	_s=session
	_access=access
	_op=action
	_sample=item.duplicate(true)
	theme=T.controls()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	# 物名与余量同一行。只有要手选的量或工具才占据中段。
	var inset:=85 if action=="eat" else (0 if action=="pour" else 46)
	var liquid:=action in ["drink","pour"]
	var start:=576 if liquid else 428
	_sheet=Rect2(382,198+inset,836,510-2*inset)
	var title:String=session.inv.info(item.kind).name
	var detail:=""
	if item.has("ml"):
		detail="%d mL"%item.ml if item.ml==item.capacity else "%d / %d mL"%[item.ml,item.capacity]
	if item.get("liquid","")=="water": detail+="　"+C.proof(item)
	if action=="cell": detail="余电 %d 格"%item.battery.charge if item.has("battery") else "未装电池"
	if action=="eat": detail=C.freshness(item)
	var warning:=C.warning(item) if action=="drink" else ""
	var measure_width:=T.FONT.get_string_size(detail,0,-1,T.px(19)).x
	var title_x:=start if liquid else 500
	var w:=1166.-title_x-measure_width
	var px:=T.px(ItemText.NAME_PX)
	var item_title:=T.label(self,title,Rect2(title_x,224+inset,w,56),px)
	item_title.add_theme_font_override("font",T.story())
	if detail!="": T.label(self,detail,Rect2(1172-measure_width,224+inset,measure_width,56),T.px(19),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
	_preview=T.label(self,"",Rect2(start,463-inset,1172-start,50),T.px(20))
	_risk=T.label(self,warning,Rect2(start,519-inset,1172-start,48),T.px(19),T.RUST)
	var verb:String={"drink":"喝下","pour":"倒入","eat":"吃掉","cell":"装入电池","test":"检测水质"}[action]
	_ok=T.button(self,"还是喝" if warning!="" else verb,Rect2(890,601-inset,282,70),_commit,warning=="",T.px(T.ACTION))
	_ok.add_theme_font_override("font",T.FONT)
	_cancel=T.button(self,"算了" if warning!="" else "取消",Rect2(428,601-inset,158,70),cancel)
	if action=="test":
		_change=T.button(self,"更换电池",Rect2(621,601-inset,242,70),_switch.bind("cell"))
		_drink=T.button(self,"返回饮用",Rect2(890,601-inset,282,70),_switch.bind("drink"))
		_change.hide()
		_drink.hide()
	elif action=="drink" and item.get("liquid","")=="water" and item.proof==0:
		if session.inv.items.values().any(func(i):return C.TESTERS.has(i.kind) and access.call(i)):
			_change=T.button(self,"先验水",Rect2(621,601-inset,242,70),_switch.bind("test"),true,T.px(T.BODY))
			_change.add_theme_font_override("font",T.FONT)
	if action in ["pour","test","cell"]:
		_choice=OptionButton.new()
		add_child(_choice)
		_choice.position=Vector2(start,298+inset)
		_choice.size=Vector2(1172-start,60)
		_choice.add_theme_font_override("font",T.FONT)
		var menu:=_choice.get_popup()
		menu.add_theme_font_override("font",T.FONT)
		menu.add_theme_font_size_override("font_size",T.px(19))
		menu.add_theme_color_override("font_color",T.PAPER)
		menu.add_theme_color_override("font_hover_color",T.FOCUS)
		menu.add_theme_stylebox_override("panel",T.box(T.INK))
		menu.add_theme_stylebox_override("hover",T.box(Color(T.MINT,.13)))
		_choice.add_theme_font_size_override("font_size",T.px(19))
		_choice.add_theme_stylebox_override("normal",T.box(Color(T.PAPER,.055),T.RULE,1))
		_choice.add_theme_stylebox_override("focus",T.box(Color(T.MINT,.08),T.FOCUS,2))
		var preferred:=-1
		for other in session.inv.items.values():
			if not access.call(other) or item.id==other.id: continue
			if target!="" and target!=other.id: continue
			var line:String=session.inv.info(other.kind).name
			match action:
				"test":
					if not C.TESTERS.has(other.kind): continue
					line+="　剩余 %d 格"%other.get("battery",{}).get("charge",0)
					if other.get("battery",{}).get("charge",0)>0 and (preferred<0 or other.id==session.inv.held):
						preferred=_targets.size()
				"cell":
					if other.kind!="test_cell" or other.charge<=0: continue
					line+="　剩余 %d 格"%other.charge
					if other.charge>0 and preferred<0: preferred=_targets.size()
				"pour":
					if not other.has("ml"): continue
					line+="　可装 %d mL"%(other.capacity-other.ml)
					if other.liquid=="water": line+="　"+C.proof(other)
			_targets.append(other.duplicate(true))
			_choice.add_item(("随身包" if other.loc=="bag" else "柜内")+"　"+line)
		if _targets.size()<=1:
			_choice.hide()
			if _targets.size()==1:
				T.label(self,_choice.get_item_text(0),_choice.get_rect(),T.px(19),T.SOFT)
		else:
			for n in _targets.size(): _choice.set_item_text(n,"%d　%s"%[n+1,_choice.get_item_text(n)])
		if preferred>=0: _choice.select(preferred)
		_choice.item_selected.connect(_choose)
	if liquid:
		_amount_field(start)
		_show_vessel()
	if _choice: _choose(_choice.selected)
	elif action=="eat":
		var food:Array=C.FOOD[item.kind]
		var gap:=ceili(session.body.FOOD-session.body.food)
		var gain:=mini(food[0],gap)
		var water:=mini(food[1],ceili(session.body.WATER-session.body.water))
		_preview.text="今天已经吃饱"
		if gain:
			_preview.text="饱腹 +%d"%gain+("，还差 %d"%(gap-gain) if gain<gap else "，吃完就饱了")
		if water: _preview.text+="　补水 %d mL"%water
		if item.kind in ["beef","peach"]: _preview.text+="　留下空罐"
	elif action=="drink":
		var gap:=ceili(session.body.WATER-session.body.water)
		_maximum=item.ml
		if _draft!=null:
			_qty.text=_draft
			_typed(_qty.text)
		elif gap<=0:
			_typed("")
		elif warning!="" and gap<item.ml:
			# 未知的补水率不能换算成确切数字。没有手填时仍按实际水质喝够为止。
			_qty.placeholder_text="按需"
			_unit.hide()
			_ml=-1
			_preview_drink(-1)
		else: _set_amount(mini(item.ml,gap))
	if not _risk.text and action in ["eat","drink","pour"]:
		var kept:=preload("res://ui/item_text.gd").order_notes(session,item)
		if kept: _risk.text="这份留给了客人，用了可能得另备一份。"
		elif item.get("personal",false): _risk.text="这是自留的。"
	_risk.visible=_risk.text!=""
	if not _risk.visible: _preview.position.y=_sheet.end.y-229
	_describe()
	if _choice and _choice.visible and not _choice.disabled: _choice.grab_focus()
	elif _ok.disabled or _risk.visible: _cancel.grab_focus()
	else: _ok.grab_focus()

func _draw() -> void:
	draw_rect(preload("res://world/night_frame.gd").backdrop(self),Color(T.DEEP,.72))
	T.carbon(self,_sheet,1.)
	if not _qty: preload("res://ui/icons.gd").draw_item(self,_sample.kind,Rect2(424,_sheet.position.y+22,62,62))
	var y:=_sheet.end.y-122
	draw_line(Vector2(428,y),Vector2(1172,y),T.RULE)

func _show_vessel()->void:
	# 取检视模型的单帧。图集里的满瓶不能代表刚分装过的余量。
	var view:=ItemView.new()
	add_child(view)
	var tall:bool=_sample.vessel not in ["empty_jug","flask","empty_can"]
	var height:=265 if tall else 164
	var center:=Vector2(483,_sheet.get_center().y-59)
	view.setup(_sample,Rect2(center-Vector2(83,height*.5),Vector2(166,height)),0)
	view.scene.msaa_3d=Viewport.MSAA_4X
	view.camera.environment.ambient_light_energy=.54
	for light in view.scene.get_children():
		if light is DirectionalLight3D: light.light_energy*=1.42
	view.angle=Vector2(-.24,.25)
	view._pose()

func _amount_field(x:int)->void:
	var y:=344 if _op=="drink" else 375
	var label:="饮用量" if _op=="drink" else "分装量"
	T.label(self,label,Rect2(x,y,148,58),T.px(20),T.SOFT)
	_qty=LineEdit.new()
	add_child(_qty)
	_qty.position=Vector2(x+153,y)
	_qty.size=Vector2(209,58)
	_qty.alignment=HORIZONTAL_ALIGNMENT_CENTER
	_qty.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER
	_qty.select_all_on_focus=true
	_qty.accessibility_name=label+"，毫升"
	_qty.add_theme_font_override("font",T.FONT)
	_qty.add_theme_font_size_override("font_size",T.px(T.BODY))
	for state in ["normal","focus"]:
		var box:=T.box(Color(T.PAPER,.055))
		box.border_width_bottom=2
		box.border_color=T.FOCUS if state=="focus" else T.SOFT
		_qty.add_theme_stylebox_override(state,box)
	_qty.add_theme_color_override("font_placeholder_color",T.SOFT)
	_qty.text_changed.connect(_typed)
	_qty.text_submitted.connect(func(_text):
		_sync_input()
		if _ok.disabled: return
		if _risk.visible: _cancel.grab_focus()
		else: _ok.grab_focus())
	for control in [_cancel,_ok,_change]:
		if control: control.focus_neighbor_top=control.get_path_to(_qty)
	_unit=T.label(self,"mL",Rect2(x+382,y,82,58),T.px(20),T.SOFT)

func _set_amount(amount:int)->void:
	_qty.text=str(amount)
	_typed(_qty.text)

func _input(event:InputEvent)->void:
	if _done or not _qty or not _qty.editable or _qty.has_focus() or not is_visible_in_tree(): return
	# 第一次点数字就可覆盖。再点一次才把光标放进数字中间。
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if not _qty.get_global_rect().has_point(event.position): return
		_qty.grab_focus()
		_qty.select_all()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.is_command_or_control_pressed() and not event.alt_pressed:
		if event.unicode>=48 and event.unicode<=57:
			_qty.grab_focus()
			_qty.select_all()

func _sync_input()->void:
	# LineEdit 会把 text_changed 合并到帧末。输入和确认落在同一帧时也只能按眼前的量。
	if not _qty or not _qty.editable: return
	if _qty.text=="" and _ml<0: return
	_typed(_qty.text)

func _typed(value:String)->void:
	if _done or not _qty or _qty.text!=value: return
	_qty.placeholder_text=""
	_unit.show()
	_ml=int(value) if value.length()<=6 and value.is_valid_int() and not value.begins_with("+") else 0
	_ok.disabled=_ml<=0 or _ml>_maximum
	if _ok.disabled:
		_preview.text="今天的水已经够了。" if value=="" and _op=="drink" and _s.body.water>=_s.body.WATER else "填 1 到 %d 毫升。"%_maximum
	elif _op=="drink": _preview_drink(_ml)
	else:
		var b:Dictionary=_targets[_choice.selected]
		_preview.text="倒完　原瓶 %d mL　另一瓶 %d mL"%[_sample.ml-_ml,b.ml+_ml]
	_describe()

func _describe()->void:
	_ok.accessibility_description=_preview.text+"　"+_risk.text
	if _qty:
		var amount:="按需" if _ml<0 else ("未填" if _qty.text=="" else _qty.text+" 毫升")
		_ok.accessibility_description=amount+"　"+_ok.accessibility_description
		_qty.accessibility_description="最多 %d 毫升。"%_maximum+_ok.accessibility_description

func _vessel()->String:
	match _sample.vessel:
		"empty_jug","flask": return "壶"
		"empty_can": return "罐"
	return "瓶"

func _preview_drink(amount:int)->void:
	var gap:=ceili(_s.body.WATER-_s.body.water)
	var left:int=_sample.ml-amount
	if C.warning(_sample)!="":
		# 没验清的水不能按 1 mL 抵 1 mL 预告，也不能泄露真实水质。
		_preview.text="今天还缺 %d mL 水"%gap if gap else "今天已喝够水"
		if left>0:
			_preview.text+="　喝多少取决于水质" if amount<0 else "　喝后%s里剩 %d mL"%[_vessel(),left]
			return
	else:
		_preview.text="喝后还缺 %d mL 水"%(gap-amount) if gap>amount else ("今天的水就够了" if gap else "今天已喝够水")
	_preview.text+=("　%s里剩 %d mL"%[_vessel(),left] if left else "　这%s会喝完"%_vessel())

func _choose(index:int) -> void:
	_risk.text=""
	_risk.show()
	_preview.position.y=_sheet.end.y-245
	if _targets.is_empty():
		_ok.disabled=true
		_choice.disabled=true
		_preview.text={"test":"把检测器装进包，或打开存放它的柜子。","cell":"得找一块有电的检测电池。","pour":"再找一只瓶子来接。"}[_op]
		return
	var b:Dictionary=_targets[index]
	_ok.disabled=false
	if _op=="test":
		var level:int=C.TESTERS[b.kind]
		var cost:=int(_sample.proof<level)
		var remaining:int=b.get("battery",{}).get("charge",0)
		_preview.text="%s　耗电 %d 格　检测后剩 %d 格"%[C.PRECISION[level],cost,remaining-cost] if remaining>=cost else "%s　耗电 %d 格"%[C.PRECISION[level],cost]
		_ok.text="查看结果" if cost==0 else "检测水质"
		_ok.visible=remaining>=cost
		_drink.visible=cost>remaining
		_change.visible=cost>remaining and _s.inv.items.values().any(func(i):return i.kind=="test_cell" and i.charge>0 and _access.call(i))
		if cost>remaining:
			_ok.disabled=true
			_change.text="更换电池" if b.has("battery") else "装入电池"
			_risk.text="电池没电了。" if b.has("battery") else "还没装电池。"
			if not _change.visible: _risk.text+="得找一块有电的检测电池。"
	elif _op=="cell":
		_preview.text="旧电池会放进刚腾出的格子。" if _sample.has("battery") else "装好后，选中水瓶就能验水。"
	else:
		var error:=C.pour_error(_s.inv,_sample,b)
		_ok.disabled=error!=""
		_qty.editable=error==""
		_preview.text=error
		if error!="":
			_ok.accessibility_description=error
			return
		_maximum=mini(_sample.ml,b.capacity-b.ml)
		_set_amount(_maximum)
		if b.ml>0 and b.liquid=="water": _risk.text="两瓶混在一起，水质就得重测。"
	_risk.visible=_risk.text!=""
	_describe()

# 验水、装电池、继续饮用都要单独确认。切换时仍核对原来的水瓶和仪器。
func _switch(action:String) -> void:
	if _done: return
	if action=="test":
		if _op!="drink": return
		_sync_input()
		_draft=_qty.text if _ml>=0 else null
	elif _op!="test" or _choice.selected<0: return
	var item:Dictionary=_targets[_choice.selected] if action=="cell" else _sample
	if action=="cell": _water=_sample
	if not _access.call(item) or _s.inv.items.get(item.id,{})!=item:
		_done=true
		finished.emit("手里的东西换过了，再挑一次。","",false)
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_choice=null
	_qty=null
	_unit=null
	_change=null
	_drink=null
	_targets=[]
	open(_s,action,item,_access)
	queue_redraw()

func cancel() -> void:
	if _done: return
	_done=true
	finished.emit("","",false)

func _commit() -> void:
	if _done: return
	_sync_input()
	if _ok.disabled: return
	_done=true
	var inv=_s.inv
	var target:Dictionary=_targets[_choice.selected] if _choice else {}
	if not _access.call(_sample) or (not target.is_empty() and not _access.call(target)):
		finished.emit("够不着了，先把东西拿到手边。","",false)
		return
	var reason:=""
	var note:=""
	var changed:=true
	var load_limit:=preload("res://pack/return_load.gd")
	var limit:=load_limit.bare_limit(_s)
	var saving:float=_s.Run.water_saving(_s)
	match _op:
		"eat":
			reason=C.eat(inv,_s.body,_sample)
			if reason=="":
				var gap:=ceili(_s.body.FOOD-_s.body.food)
				note="饱腹还差 %d 点。"%gap if gap else "今天吃饱了。"
				if _sample.kind in ["beef","peach"]: note+="留下一个空罐。"
		"drink":
			var before:int=_s.body.illness
			reason=C.drink(inv,_s.body,_sample,_ml)
			if reason=="":
				var gap:=ceili(_s.body.WATER-_s.body.water)
				var left:int=inv.items[_sample.id].ml
				note="%s里还剩 %d mL，"%[_vessel(),left] if left else "%s空了，"%_vessel()
				note+="还缺 %d mL 水。"%gap if gap else "今天的水喝够了。"
				if _s.body.illness>before:
					var line:String=_s.body.ILLNESS_LINES[_s.body.illness]
					_s.day.record(line)
					_s.market.flags.bad_drink=_s.day.day
					if not _s.trade.dialogue_pending():
						var remark:String=_s.body.illness_remark(_s.day.day)
						if remark!="": note=remark+("还缺 %d mL 水。"%gap if gap else "")
		"pour":
			reason=C.pour(inv,_sample,target,_ml)
			note="已倒入 %d mL。"%_ml
		"test":
			reason=C.test_portable(inv,_sample,target)
			if reason=="":
				note=C.proof(inv.items[_sample.id])
				changed=_sample.proof!=inv.items[_sample.id].proof
		"cell":
			reason=C.replace_cell(inv,_sample,target)
			note="电池装好了，还剩 %d 格电。"%target.charge
	if reason=="" and _s.day.raid!="returned":
		if load_limit.bare_limit(_s)>limit: note+="攀管能多背 %d kg。"%(load_limit.MEAL_BONUS/1000)
		if _s.Run.water_saving(_s)>saving: note+="侧闪省 %d 点体力。"%int(_s.Run.WATER_SAVING)
	finished.emit(reason,note,changed and reason=="")
