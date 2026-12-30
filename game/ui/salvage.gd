extends Control
## 按住才动手，松开只损失实际过去的时间。再次按下从头起手。
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Salvage=preload("res://raid/salvage.gd")
const R=preload("res://raid/receptacles.gd")
const Sheet=preload("res://art/harbor_salvage.png")
const Chalk=preload("res://ui/charcoal.gd")
const Parts=preload("res://art/loose_parts.gd")
const Rack=preload("res://world/rack_parts.gd")
var _kind:=""
var panel
var loc:String
var uid:String
var receipt:String
var _source:Rect2
var _buttons:Array[Button]=[]
var _grip:Button
var _air:Label
var _loose:=false
var _released:=false
var _key:=0
var _elapsed:=0.
var _cable:Dictionary
var _lines:Array=[]
var _slots:Array[Button]=[]
var _drive:Label

func setup(p,id:String) -> void:
	panel=p
	loc=id
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1600,900)
	if id=="street_fixture":
		_freight(p)
		return
	var item:=Salvage.available(p.s,id)
	if not item:
		p.clear()
		return
	uid=item.id
	var style:=R.style(id)
	var part:Dictionary=Salvage.PARTS[style]
	_source=part.src
	var product:=Salvage.title(p.s,item)
	_loose=not Salvage.loose(p.s,id).is_empty()
	receipt=product+"已装进背包。"
	p._area(774,206 if _loose else 154,624,482 if _loose else 592)
	var info:Label=p._label(part.name,38,34,560,68,T.px(T.TITLE))
	info.add_theme_font_override("font",T.display())
	_kind=Parts.piece(item)
	var quality:=preload("res://shop/landed_goods.gd").kept_quality(item,p.s.inv.bag_tier)
	p._label("%s   %d g   带回后 %d 分"%[product,p.s.inv.grams_of(item),quality],120,118,490,76,T.px(T.BODY))
	var why:String=p.s.inv.room_for(item.kind,"bag")
	var risk:String=preload("res://pack/return_load.gd").preview(p.s,item)
	var note:String=Salvage.use_for(p.s,item,style)
	if risk!="": note=risk
	var line:Label=p._label("",43,200,538,100,T.px(T.BODY),T.SOFT if why=="" and risk=="" else T.RUST)
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	line.text=why if why!="" else note
	if _loose:
		_buttons.append(p._btn(Keys.hint(KEY_E,"拿起"+product,p.show_keys),"salvage_take",34,302,538,true,74))
		_controls(p,why!="",-111)
		return
	var hint:=Keys.hint(KEY_E,"按住"+part.verb,p.show_keys)
	_buttons.append(p._btn(hint,"salvage_take",34,305,338,true,74))
	_buttons.append(p._btn("按住慢拆","salvage_quiet",34,400,338,false,74))
	p._label("1.5 秒 · 有响声",386,305,236,74,T.px(T.CAPTION),T.PAPER)
	p._label("3 秒 · 无声",386,400,236,74,T.px(T.CAPTION),T.SOFT)
	_controls(p,why!="")

# 货签只记本站当天的托运物。看单不配货，拉近后才用原来的翻盖、解锁或拆包操作。
func _freight(p) -> void:
	var s=p.s
	_lines=s.harbor.TrailRun.StreetLife.lines_at_winch(s)
	for line in _lines:
		if line.direct: _cable=line
	if not _cable:
		p.clear()
		return
	loc=_cable.loc
	_source=Salvage.PARTS.winch.src
	var t=s.harbor.trail
	if _lines.size()>1:
		_broadcast(p,t.Roads.name_of(t.road))
		return
	var side:="东" if _cable.east else "西"
	var label:=R.label(loc)
	var goods:=_goods(_cable)
	var note:="货签已划掉，"+label+"里没有东西了。" if goods=="" else "货签上写着「"+goods+"」。"
	p._area(774,154,624,592)
	var info:Label=p._label(t.Roads.name_of(t.road)+" · 货运绞盘",38,34,560,68,T.px(T.TITLE))
	info.add_theme_font_override("font",T.display())
	p._label(side+"边货栈的"+label,42,129,537,62,T.px(T.BODY),T.PAPER)
	p._paragraph(note,42,203,537,107,T.px(T.BODY))
	var drive:="已通电" if _cable.powered else "手摇"
	p._label("%s · 拉到跟前要 %d 秒"%[drive,int(_duration())],42,305,540,62,T.px(T.BODY),T.SOFT)
	_buttons.append(p._btn(Keys.hint(KEY_E,"按住拉近",p.show_keys),"haul",34,400,338,true,74))
	_controls(p,goods=="")

func _goods(line:Dictionary) -> String:
	var s=panel.s
	var names:=PackedStringArray()
	for kind in s.harbor.TrailRun.manifest(s,line):
		# 港务台能读出货单，不能隔着包装鉴定夹层里的藏品。
		if preload("res://raid/find_grade.gd").is_red(kind):
			if names.is_empty(): names.append("封装件")
			continue
		var product:String=s.inv.info(kind).name
		const Landed=preload("res://shop/landed_goods.gd")
		if line.loc==Landed.PRINT_BIN and kind=="oilskin": product=Landed.PRINT_CLOTH
		if product not in names: names.append(product)
	return "、".join(names)

func _broadcast(p,station:String) -> void:
	p._area(749,133,708,634)
	var title:Label=p._label(station+" · 货运绞盘",39,19,639,68,T.px(T.TITLE))
	title.add_theme_font_override("font",T.display())
	p._label("港务台报货",113,87,290,60,T.px(T.BODY),T.GOLD)
	if p.show_keys:
		var hint:Label=p._label("←  换索  →",425,87,229,60,T.px(T.CAPTION),T.SOFT)
		hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if p.sound:
		p.sound.tune(p.s.inv.items[_cable.radio].device.freq)
		tree_exiting.connect(p.sound.radio.bind(-1.))
	for line in _lines:
		var goods:=_goods(line)
		var number:="%d 号"%[line.slot+1]
		var label:=R.label(line.loc)
		var b:=T.button(p.card,"",Rect2(34,156+line.slot*76,640,73),_select_line.bind(line.slot))
		b.set_meta("intent","wire_%d"%line.slot)
		b.set_meta("custom_focus",true)
		b.set_meta("empty",goods=="")
		b.accessibility_name=number+label+"　"+(goods if goods!="" else "已空")
		b.focus_entered.connect(p._focus_tick)
		b.mouse_entered.connect(p._hover.bind(b))
		b.draw.connect(_mark_slot.bind(b,line.slot))
		var color:=T.PAPER if goods!="" else T.SOFT
		T.label(b,number,Rect2(48,0,109,73),T.px(T.BODY),color)
		T.label(b,label,Rect2(168,0,152,73),T.px(T.BODY),color)
		T.label(b,goods if goods!="" else "已空",Rect2(316,0,308,73),T.px(T.BODY),color,HORIZONTAL_ALIGNMENT_RIGHT)
		p._choices.append(b)
		_slots.append(b)
	_drive=p._label("",404,407,280,72,T.px(T.CAPTION),T.PAPER)
	_buttons.append(p._btn("按住拉近","haul",34,407,362,true,74))
	_select_line(_cable.slot)
	_controls(p,_buttons[0].disabled,30)

func _mark_slot(b:Button,slot:int) -> void:
	var centre:=Vector2(25,36)
	b.draw_arc(centre,9,0.,TAU,32,T.MINT,1.5,true)
	if _cable.slot==slot: b.draw_circle(centre,5,T.GOLD)
	if b.has_focus() or b.is_hovered():
		Chalk.line(b,Vector2(46,65),Vector2(119,65),T.PAPER,2.)

func _select_line(slot:int) -> void:
	if not is_inside_tree() or not can_process() or panel.salvage!=self or slot<0 or slot>=_slots.size(): return
	var selected:Dictionary=_lines[slot]
	if selected!=panel.s.harbor.TrailRun.StreetLife.cable(panel.s,slot): return
	cancel()
	if panel.sound and selected!=_cable: panel.sound.cue("dial")
	_cable=selected
	loc=selected.loc
	for i in _slots.size():
		_slots[i].accessibility_description="已挂索" if i==slot else "换到这条货索"
		_slots[i].queue_redraw()
	var action:=_buttons[0]
	action.disabled=_slots[slot].get_meta("empty")
	action.text=Keys.hint(KEY_E,"按住拉近 %d 号"%(slot+1),panel.show_keys)
	var drive:="通电" if selected.powered else "手摇"
	_drive.text="" if action.disabled else "%s边　%s %d 秒"%["东" if selected.east else "西",drive,int(_duration())]
	if not action.disabled: action.grab_focus()
	else: _slots[slot].grab_focus()

func _controls(p,disabled:bool,offset:=0) -> void:
	var back:Button=p._btn("留在原处" if _loose else "放下","back",34,503+offset,194,false,62)
	_air=p._label("",250,494+offset,368,80,T.px(T.CAPTION),T.RUST)
	_show_air()
	for button in _buttons: button.disabled=disabled
	if disabled: back.grab_focus()
	else: _buttons[0].grab_focus()

func holding() -> bool:
	return _grip!=null and not _loose

func _show_air() -> void:
	var run=panel.s.run
	_air.visible=run.air_capacity>0. and run.remaining<=10.
	if _air.visible:
		var left:float=run.remaining
		var time:="不足 0.1" if left<.1 else "还剩 %.1f"%left
		_air.text="滤罐%s 秒\n耗尽会撤回，带不走物资。"%time

func quiet() -> bool:
	return _buttons.size()>1 and _grip==_buttons[1]

func hauling() -> bool:
	return not _cable.is_empty()

func cancel() -> void:
	_grip=null
	_released=false
	_key=0
	_elapsed=0.
	queue_redraw()

func _release(inside:bool) -> void:
	if _loose and inside and _grip and _grip.has_focus() and not _grip.disabled:
		_released=true
		panel.command.emit("salvage_lift")
	cancel()

func lifting() -> bool:
	return _loose and _released and _grip!=null and panel.salvage==self

func handle(ev:InputEvent) -> bool:
	if not is_visible_in_tree() or panel.page!="salvage" or process_mode==PROCESS_MODE_DISABLED: return false
	var target:Button
	var code:=0
	if ev is InputEventKey:
		code=ev.keycode
		if not ev.pressed:
			if _key!=code: return false
			_release(true)
			return true
		if Keys.resolve(code)==KEY_E: target=_buttons[0]
		elif _slots and code in [KEY_LEFT,KEY_RIGHT]:
			if not ev.echo: _select_line(posmod(_cable.slot+(1 if code==KEY_RIGHT else -1),_slots.size()))
			return true
		elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			var focus:=get_viewport().gui_get_focus_owner()
			if focus in _buttons: target=focus
		if not target: return false
		if ev.echo: return true
	elif ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		if not ev.pressed:
			if not _grip or _key!=0: return false
			_release(_grip.get_global_rect().has_point(ev.position))
			return true
		for button in _buttons:
			if button.get_global_rect().has_point(ev.position): target=button
	elif ev is InputEventMouseMotion and _grip and _key==0:
		if not _grip.get_global_rect().has_point(ev.position): cancel()
		return true
	if not target: return false
	if not _grip and not target.disabled:
		_grip=target
		_key=code
		_grip.grab_focus()
		queue_redraw()
	return true

func _duration() -> float:
	if hauling(): return 1. if _cable.powered else 4.
	return Salvage.HOLD*(2. if quiet() else 1.)

func step_time(delta:float) -> float:
	return clampf(delta,0.,_duration()-_elapsed)

func advance(delta:float) -> bool:
	if not _grip: return false
	_elapsed+=delta
	_show_air()
	queue_redraw()
	return _elapsed+.00001>=_duration()

func take() -> String:
	if _loose:
		if not lifting() or panel.s.inv.field.loose.get(loc)!=uid: return "东西已经挪走了。"
		cancel()
		return Salvage.take(panel.s,loc,uid,true)
	if not _grip or _elapsed+.00001<_duration(): return "还没拆下来。"
	var silent:=quiet()
	cancel()
	if hauling():
		return "" if panel.s.harbor.TrailRun.haul(panel.s,_cable) else "绞盘没挂牢，货还在原处。"
	return Salvage.take(panel.s,loc,uid,silent)

func _turn(origin:Vector2,k:float,amount:float) -> void:
	# 机架固定。沿轴向投影曲柄，横把随销钉绕轴，越过上死点后反向受光。
	for part in [Rect2(735,25,271,304),Rect2(1006,25,74,84),Rect2(1006,248,74,81)]:
		draw_texture_rect_region(Sheet,Rect2(origin+(part.position-_source.position)*k,part.size*k),part)
	var phase:=TAU*amount*(2. if _cable.powered else 4.)
	var hub:=origin+Vector2(287,69)*k
	var pin:=hub+Vector2(13*sin(phase),106*cos(phase))*k
	draw_line(hub,pin,Color("201f1d"),14*k,true)
	draw_line(hub,pin,Color("5e5145"),9*k,true)
	draw_line(hub-Vector2(3,0),pin-Vector2(3,0),Color("aea799"),2*k,true)
	draw_texture_rect_region(Sheet,Rect2(pin-Vector2(8,13)*k,Vector2(63,26)*k),Rect2(1014,187,63,26))

func _draw() -> void:
	if _source.size.x<=0.: return
	T.shade(self,Rect2(20,8,1560,884),Vector2(.5,.5),.97)
	T.carbon(self,panel.card.get_rect(),.96 if panel.deep_ink else .84)
	if _slots:
		var badge:=Rect2(panel.card.position+Vector2(39,87),Vector2(60,60))
		Chalk.paper(self,badge,Color("b7b7aa"))
		Chalk.item(self,"receiver",badge.grow(-2))
	if _kind!="":
		var sample:=Rect2(panel.card.position+Vector2(40,124),Vector2(66,66))
		Chalk.paper(self,sample,Color("b7b7aa"))
		Chalk.item(self,_kind,sample.grow(-2))
	var progress:=minf(_elapsed/_duration(),1.)
	var art:=_source.size*(453./maxf(_source.size.x,_source.size.y))
	var centre:=Vector2(475,441)
	if _loose:
		var rack:=art*.68
		Rack.base(self,R.style(loc),_source,Rect2(centre-rack*.5-Vector2(55,68),rack),Color("69665e"))
		var piece:=Rect2(410,370,293,293)
		Parts.draw(self,_kind,Rect2(piece.position+Vector2(-12,11),piece.size),Color(0,0,0,.67))
		if _grip and not T.reduced: piece.position+=Vector2(9,-14)
		Parts.draw(self,_kind,piece)
		return
	if _kind!="":
		var rack:=Rect2(centre-art*.5,art)
		var style:=R.style(loc)
		Rack.base(self,style,_source,rack,Color.WHITE.darkened(.38*smoothstep(.5,.95,progress)))
		Rack.in_place(self,style,_source,rack,_kind,Color.WHITE,progress,T.reduced)
	elif not T.reduced and _grip and hauling():
		_turn(centre-art*.5,art.x/_source.size.x,progress)
	else: draw_texture_rect_region(Sheet,Rect2(centre-art*.5,art),_source)
	if _grip:
		var at:=_grip.get_global_rect().end-Vector2(_grip.size.x,4.)
		Chalk.line(self,at,at+Vector2(_grip.size.x*progress,0),T.PAPER,3.)
