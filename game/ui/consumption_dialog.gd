extends Control
## The modal owns preview copies only. An accepted click rechecks both physical
## objects and the allowed windows in PackPanel before touching inventory.
signal finished(error:String, note:String, changed:bool)
const T = preload("res://ui/theme.gd")
const C = preload("res://pack/consumables.gd")
const ItemText = preload("res://ui/item_text.gd")
const TITLES := {"eat":"食用","drink":"饮用","measure":"喝多少？","pour":"倒入","test":"检测水质","cell":"更换电池"}
var _s
var _access:Callable
var _op:String
var _sample:Dictionary
var _water:Dictionary={}
var _measured:=0
var _targets:Array=[]
var _choice:OptionButton
var _qty:SpinBox
var _slider:HSlider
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
	var inset:=85 if action in ["eat","drink"] else (46 if action in ["test","cell"] else 0)
	_sheet=Rect2(382,198+inset,836,510-2*inset)
	var title:String=session.inv.info(item.kind).name
	var detail:=""
	if item.has("ml"):
		detail="%d mL"%item.ml if item.ml==item.capacity else "%d / %d mL"%[item.ml,item.capacity]
	if item.get("liquid","")=="water": detail+="　"+C.proof(item)
	if action=="cell": detail="余电 %d 格"%item.battery.charge if item.has("battery") else "未装电池"
	if action=="eat": detail=C.freshness(item)
	var warning:=C.warning(item) if action in ["drink","measure"] else ""
	var measure_width:=T.FONT.get_string_size(detail,0,-1,T.px(19)).x
	var w:=666.-measure_width
	var px:=T.px(ItemText.NAME_PX)
	var item_title:=T.label(self,title,Rect2(500,224+inset,w,56),px)
	item_title.add_theme_font_override("font",T.story())
	if detail!="": T.label(self,detail,Rect2(1172-measure_width,224+inset,measure_width,56),T.px(19),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
	_preview=T.label(self,"",Rect2(428,463-inset,744,50),T.px(20))
	_risk=T.label(self,warning,Rect2(428,519-inset,744,48),T.px(19),T.RUST)
	var verb:String={"measure":"喝下","drink":"喝下","pour":"倒入","eat":"吃掉","cell":"装入电池","test":"检测水质"}[action]
	_ok=T.button(self,"还是喝" if warning!="" else verb,Rect2(890,601-inset,282,70),_commit,warning=="",T.px(T.ACTION))
	_ok.add_theme_font_override("font",T.story())
	_cancel=T.button(self,"算了" if warning!="" else "取消",Rect2(428,601-inset,158,70),cancel)
	if action=="test":
		_change=T.button(self,"更换电池",Rect2(621,601-inset,242,70),_switch.bind("cell"),false,T.px(21))
		_drink=T.button(self,"返回饮用",Rect2(890,601-inset,282,70),_switch.bind("drink"),false,T.px(21))
		_change.hide()
		_drink.hide()
	elif action in ["drink","measure"] and item.get("liquid","")=="water" and item.proof==0:
		if session.inv.items.values().any(func(i):return C.TESTERS.has(i.kind) and access.call(i)):
			_change=T.button(self,"先验水",Rect2(621,601-inset,242,70),_switch.bind("test"),true,T.px(21))
	if action in ["pour","test","cell"]:
		_choice=OptionButton.new()
		add_child(_choice)
		_choice.position=Vector2(428,298+inset)
		_choice.size=Vector2(744,60)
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
	if action in ["measure","pour"]:
		_qty=SpinBox.new()
		add_child(_qty)
		_qty.position=Vector2(944,379)
		_qty.size=Vector2(228,64)
		_qty.min_value=1
		_qty.max_value=item.ml
		_qty.value=_measured if action=="measure" and _measured>0 else item.ml
		_qty.suffix="mL"
		_slider=HSlider.new()
		add_child(_slider)
		_slider.position=Vector2(428,382)
		_slider.size=Vector2(480,54)
		_qty.share(_slider)
		_qty.value_changed.connect(_amount)
		for n in 4:
			var step:int=[100,250,500,-1][n]
			if action=="pour": break
			var button:=T.button(self,"全部" if step<0 else "%d mL"%step,Rect2(428+n*186,304,168,58),_set_amount.bind(step),false,T.px(20))
			button.disabled=step>item.ml

		_amount(_qty.value)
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
		_preview_drink(mini(item.ml,gap))
	if not _risk.text and action in ["eat","drink","measure","pour"]:
		var kept:=preload("res://ui/item_text.gd").order_notes(session,item)
		if kept: _risk.text="这份留给了客人，用了可能得另备一份。"
		elif item.get("personal",false): _risk.text="这是自留的。"
	_risk.visible=_risk.text!=""
	if not _risk.visible: _preview.position.y=_sheet.end.y-229
	_ok.accessibility_description=_preview.text+"　"+_risk.text
	if _choice and _choice.visible and not _choice.disabled: _choice.grab_focus()
	elif _ok.disabled or _risk.visible: _cancel.grab_focus()
	else: _ok.grab_focus()

func _draw() -> void:
	draw_rect(preload("res://world/night_frame.gd").backdrop(self),Color(T.DEEP,.72))
	T.carbon(self,_sheet,1.)
	preload("res://ui/icons.gd").draw_item(self,_sample.kind,Rect2(424,_sheet.position.y+22,62,62))
	var y:=_sheet.end.y-122
	draw_line(Vector2(428,y),Vector2(1172,y),T.RULE)

func _set_amount(amount:int) -> void:
	_qty.value=amount if amount>0 else _qty.max_value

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
			_preview.text+="　喝多少取决于水质" if _op=="drink" else "　喝后%s里剩 %d mL"%[_vessel(),left]
			return
	else:
		_ok.text="喝 %d mL"%amount
		_preview.text="喝后还缺 %d mL 水"%(gap-amount) if gap>amount else ("今天的水就够了" if gap else "今天已喝够水")
	_preview.text+=("　%s里剩 %d mL"%[_vessel(),left] if left else "　这%s会喝完"%_vessel())

func _amount(value:float) -> void:
	if _op=="measure":
		_preview_drink(int(value))
	elif _choice.selected>=0 and _choice.selected<_targets.size() and not _ok.disabled:
		var b:Dictionary=_targets[_choice.selected]
		_preview.text="倒完　原瓶 %d mL　另一瓶 %d mL"%[_sample.ml-value,b.ml+value]
	_ok.accessibility_description=_preview.text+"　"+_risk.text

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
		_slider.editable=error==""
		_qty.editable=error==""
		_preview.text=error
		if error!="":
			_ok.accessibility_description=error
			return
		_qty.max_value=mini(_sample.ml,b.capacity-b.ml)
		_qty.value=_qty.max_value
		_amount(_qty.value)
		if b.ml>0 and b.liquid=="water": _risk.text="两瓶混在一起，水质就得重测。"
	_risk.visible=_risk.text!=""
	_ok.accessibility_description=_preview.text+"　"+_risk.text

# 验水、装电池、继续饮用都要单独确认。切换时仍核对原来的水瓶和仪器。
func _switch(action:String) -> void:
	if _done: return
	if action=="test":
		if _op not in ["drink","measure"]: return
		if _op=="measure":
			if _qty.get_line_edit().has_focus(): _qty.apply()
			_measured=int(_qty.value)
	elif _op!="test" or _choice.selected<0: return
	var item:Dictionary=_targets[_choice.selected] if action=="cell" else _sample
	if action=="cell": _water=_sample
	if action=="drink" and (_measured>0 or _s.body.water>=_s.body.WATER): action="measure"
	if not _access.call(item) or _s.inv.items.get(item.id,{})!=item:
		_done=true
		finished.emit("手里的东西换过了，再挑一次。","",false)
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_choice=null
	_qty=null
	_slider=null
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
	if _done or _ok.disabled: return
	_done=true
	if _qty and _qty.get_line_edit().has_focus(): _qty.apply()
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
		"drink","measure":
			var before:int=_s.body.illness
			reason=C.drink(inv,_s.body,_sample,int(_qty.value) if _qty else -1)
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
			reason=C.pour(inv,_sample,target,int(_qty.value))
			note="已倒入 %d mL。"%_qty.value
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
