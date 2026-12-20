extends Control
## The modal owns preview copies only. An accepted click rechecks both physical
## objects and the allowed windows in PackPanel before touching inventory.
signal finished(error:String, note:String, changed:bool)
const T = preload("res://ui/theme.gd")
const C = preload("res://pack/consumables.gd")
const TITLES := {"eat":"食用","drink":"饮用","measure":"指定饮用量","pour":"倒入","test":"检测水质","cell":"更换电池"}
var _s
var _access:Callable
var _op:String
var _sample:Dictionary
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
	# Short actions have no quantity controls. Bring the question and actions
	# together while preserving a full line for the risk and another for results.
	var inset:=85 if action in ["eat","drink"] else (46 if action in ["test","cell"] else 0)
	_sheet=Rect2(382,130+inset,836,614-2*inset)
	var title:String=TITLES[action]
	var warning:=C.warning(item) if action in ["drink","measure"] else ""
	var detail:String=session.inv.info(item.kind).name
	if item.has("ml"): detail+="　%d / %d mL"%[item.ml,item.capacity]
	if item.get("liquid","")=="water": detail+="　"+C.proof(item)
	if action=="cell": detail+="　剩余 %d 格电量"%item.get("battery",{}).get("charge",0)
	T.label(self,title,Rect2(428,172+inset,744,52),T.px(28),T.FOCUS)
	T.label(self,detail,Rect2(428,235+inset,744,46),T.px(21))
	_preview=T.label(self,"",Rect2(428,488-inset,744,50),T.px(20))
	_risk=T.label(self,warning,Rect2(428,550-inset,744,48),T.px(19),T.RUST)
	_ok=T.button(self,"还是喝" if warning!="" else ("确认饮用" if action=="measure" else "确认"+title),Rect2(890,630-inset,282,70),_commit,true,T.px(23))
	_cancel=T.button(self,"算了" if warning!="" else "取消",Rect2(428,630-inset,158,70),cancel)
	if action=="test":
		_change=T.button(self,"更换电池",Rect2(621,630-inset,242,70),_switch.bind("cell"),false,T.px(21))
		_drink=T.button(self,"返回饮用",Rect2(890,630-inset,282,70),_switch.bind("drink"),false,T.px(21))
		_change.hide()
		_drink.hide()
	if action in ["pour","test","cell"]:
		_choice=OptionButton.new()
		add_child(_choice)
		_choice.position=Vector2(428,303+inset)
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
					if other.kind!="test_cell": continue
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
		_qty.position=Vector2(944,392)
		_qty.size=Vector2(228,64)
		_qty.min_value=1
		_qty.max_value=item.ml
		_qty.value=item.ml
		_qty.suffix="mL"
		_slider=HSlider.new()
		add_child(_slider)
		_slider.position=Vector2(428,395)
		_slider.size=Vector2(480,54)
		_qty.share(_slider)
		_qty.value_changed.connect(_amount)
		for n in 4:
			var step:int=[100,250,500,-1][n]
			if action=="pour": break
			var button:=T.button(self,"全部" if step<0 else "%d mL"%step,Rect2(428+n*186,304,168,58),_set_amount.bind(step),false,T.px(20))
			button.disabled=step>item.ml
			button.add_theme_stylebox_override("normal",T.box(Color(T.PAPER,.055),T.RULE,1))
		_amount(_qty.value)
	if _choice: _choose(_choice.selected)
	elif action=="eat": _preview.text="吃完这一份，留下空罐头盒。" if item.kind=="beef" else "吃完这一份？"
	elif action=="drink": _preview.text="喝到解渴或瓶里见底。"
	if _choice and _choice.visible and not _choice.disabled: _choice.grab_focus()
	elif _ok.disabled or warning!="": _cancel.grab_focus()
	else: _ok.grab_focus()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(T.DEEP,.72))
	T.carbon(self,_sheet,1.)
	T.rim(self,_sheet)
	for y in [_sheet.position.y+98,_sheet.end.y-131]:
		draw_line(Vector2(428,y),Vector2(1172,y),T.RULE)

func _set_amount(amount:int) -> void:
	_qty.value=amount if amount>0 else _qty.max_value

func _amount(value:float) -> void:
	if _op=="measure":
		_preview.text="饮用 %d mL　瓶中将剩 %d mL"%[value,_sample.ml-value]
	elif _choice.selected>=0 and _choice.selected<_targets.size() and not _ok.disabled:
		var b:Dictionary=_targets[_choice.selected]
		_preview.text="倒入后　原瓶 %d mL　目标瓶 %d mL"%[_sample.ml-value,b.ml+value]

func _choose(index:int) -> void:
	_risk.text=""
	if _targets.is_empty():
		_ok.disabled=true
		_choice.disabled=true
		_preview.text={"test":"请先把检测器放进背包或打开的自有容器。","cell":"没有可用的检测电池。","pour":"请先准备另一只容器。"}[_op]
		return
	var b:Dictionary=_targets[index]
	_ok.disabled=false
	if _op=="test":
		var level:int=C.TESTERS[b.kind]
		var cost:=int(_sample.proof<level)
		var remaining:int=b.get("battery",{}).get("charge",0)
		_preview.text="%s　耗电 %d 格　检测后剩 %d 格"%[C.PRECISION[level],cost,remaining-cost] if remaining>=cost else "%s　耗电 %d 格"%[C.PRECISION[level],cost]
		_ok.text="查看结果" if cost==0 else "确认检测"
		_ok.visible=remaining>=cost
		_drink.visible=cost>remaining
		_change.visible=cost>remaining and _s.inv.items.values().any(func(i):return i.kind=="test_cell" and i.charge>0 and _access.call(i))
		if cost>remaining:
			_ok.disabled=true
			_risk.text="需要 1 格电量，当前没有可用电量。"
	elif _op=="cell":
		_preview.text="旧电池将放回新电池腾出的空位。" if _sample.has("battery") else "将这块电池装入检测器。"
	else:
		var error:=C.pour_error(_s.inv,_sample,b)
		_ok.disabled=error!=""
		_slider.editable=error==""
		_qty.editable=error==""
		_preview.text=error
		if error!="": return
		_qty.max_value=mini(_sample.ml,b.capacity-b.ml)
		_qty.value=_qty.max_value
		_amount(_qty.value)
		if b.ml>0 and b.liquid=="water": _risk.text="混合会改变水质，原检测结果将失效。"

# A flat instrument does not prevent drinking. The fallback opens a new
# confirmation with the original snapshot, never committing either action.
func _switch(action:String) -> void:
	if _done or _op!="test" or _choice.selected<0: return
	var item:Dictionary=_targets[_choice.selected] if action=="cell" else _sample
	if action=="drink" and _s.body.water>=_s.body.WATER: action="measure"
	if not _access.call(item) or _s.inv.items.get(item.id,{})!=item:
		_done=true
		finished.emit("物品已变动，请重新选择。","",false)
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_choice=null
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
		finished.emit("已离开可操作范围。","",false)
		return
	var reason:=""
	var note:=""
	var changed:=true
	match _op:
		"eat":
			reason=C.eat(inv,_s.body,_sample)
			note="吃完了。"
		"drink","measure":
			var before:int=_s.body.illness
			reason=C.drink(inv,_s.body,_sample,int(_qty.value) if _qty else -1)
			if reason=="":
				note="瓶中还剩 %d mL。"%inv.items[_sample.id].ml
				if _s.body.illness>before:
					var line:String=_s.body.ILLNESS_LINES[_s.body.illness]
					_s.day.record(line)
					_s.market.flags.bad_drink=_s.day.day
					if not _s.trade.dialogue_pending():
						note=_s.body.illness_remark(_s.day.day)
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
			note="已装好电池，剩余 %d 格。"%target.charge
	finished.emit(reason,note,changed and reason=="")
