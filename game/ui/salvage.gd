extends Control
## 按住才动手，松开只损失实际过去的时间。再次按下从头起手。
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Salvage=preload("res://raid/salvage.gd")
const R=preload("res://raid/receptacles.gd")
const Sheet=preload("res://art/harbor_salvage.png")
const Chalk=preload("res://ui/charcoal.gd")
var _kind:=""
var panel
var loc:String
var uid:String
var receipt:String
var _source:Rect2
var _buttons:Array[Button]=[]
var _grip:Button
var _air:Label
var _key:=0
var _elapsed:=0.
var _cable:Dictionary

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
	var product:String="系缆绳" if style=="winch" else p.s.inv.info(item.kind).name
	receipt=product+"已装进背包。"
	p._area(774,154,624,592)
	var info:Label=p._label(part.name,38,34,560,68,T.px(T.TITLE))
	info.add_theme_font_override("font",T.display())
	_kind=item.kind
	var quality:=preload("res://shop/landed_goods.gd").kept_quality(item)
	p._label("%s   %d g   带回后 %d 分"%[product,p.s.inv.grams_of(item),quality],120,118,490,76,T.px(T.BODY))
	var why:String=p.s.inv.room_for(item.kind,"bag")
	var risk:String=preload("res://pack/return_load.gd").preview(p.s,item)
	var note:String=Salvage.use_for(p.s,item,style)
	if risk!="": note=risk+"\n"+note
	var line:Label=p._label(why if why!="" else note,43,200,538,100,T.px(T.BODY),T.SOFT if why=="" and risk=="" else T.RUST)
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var hint:=Keys.hint(KEY_E,"按住"+part.verb,p.show_keys)
	_buttons.append(p._btn(hint,"salvage_take",34,305,338,true,74))
	_buttons.append(p._btn("按住慢拆","salvage_quiet",34,400,338,false,74))
	p._label("1.5 秒 · 有响声",386,305,236,74,T.px(T.CAPTION),T.PAPER)
	p._label("3 秒 · 无声",386,400,236,74,T.px(T.CAPTION),T.SOFT)
	_controls(p,why!="")

# 货签只记本站当天的托运物。看单不配货，拉近后才用原来的翻盖、解锁或拆包操作。
func _freight(p) -> void:
	var s=p.s
	_cable=s.harbor.TrailRun.StreetLife.cable(s)
	if not _cable:
		p.clear()
		return
	loc=_cable.loc
	_source=Salvage.PARTS.winch.src
	var t=s.harbor.trail
	var side:="东" if _cable.east else "西"
	var label:=R.label(loc)
	var stock:Array=s.inv.list_at(loc)
	var due:bool=t.due(loc,s.day.day)
	var empty:=stock.is_empty() and not due
	var note:="货签已划掉，"+label+"里没有东西了。"
	if not empty:
		var kinds:Array=t.cargo(loc,s.day.day,s.draw_seed) if stock.is_empty() else stock.map(func(it): return it.kind)
		var goods:=PackedStringArray()
		for kind in kinds:
			var product:String=s.inv.info(kind).name
			if product not in goods: goods.append(product)
			if goods.size()==2: break
		note="货签上写着「"+"、".join(goods)+"」。"
	p._area(774,154,624,592)
	var info:Label=p._label(t.Roads.name_of(t.road)+" · 货运绞盘",38,34,560,68,T.px(T.TITLE))
	info.add_theme_font_override("font",T.display())
	p._label(side+"边货栈的"+label,42,129,537,62,T.px(T.BODY),T.PAPER)
	p._paragraph(note,42,203,537,107,T.px(T.BODY))
	var drive:="已通电" if _cable.powered else "手摇"
	p._label("%s · 拉到跟前要 %d 秒"%[drive,int(_duration())],42,305,540,62,T.px(T.BODY),T.SOFT)
	_buttons.append(p._btn(Keys.hint(KEY_E,"按住拉近",p.show_keys),"haul",34,400,338,true,74))
	_controls(p,empty)

func _controls(p,disabled:bool) -> void:
	var back:Button=p._btn("放下","back",34,503,194,false,62)
	_air=p._label("",250,494,368,80,T.px(T.CAPTION),T.RUST)
	_show_air()
	for button in _buttons: button.disabled=disabled
	if disabled: back.grab_focus()
	else: _buttons[0].grab_focus()

func holding() -> bool:
	return _grip!=null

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
	_key=0
	_elapsed=0.
	queue_redraw()

func handle(ev:InputEvent) -> bool:
	if not is_visible_in_tree() or panel.page!="salvage" or process_mode==PROCESS_MODE_DISABLED: return false
	var target:Button
	var code:=0
	if ev is InputEventKey:
		code=ev.keycode
		if not ev.pressed:
			if _key!=code: return false
			cancel()
			return true
		if Keys.resolve(code)==KEY_E: target=_buttons[0]
		elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			var focus:=get_viewport().gui_get_focus_owner()
			if focus in _buttons: target=focus
		if not target: return false
		if ev.echo: return true
	elif ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		if not ev.pressed:
			if not _grip or _key!=0: return false
			cancel()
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
	T.carbon(self,Rect2(774,154,624,592),.96 if panel.deep_ink else .84)
	if _kind!="":
		var sample:=Rect2(814,278,66,66)
		Chalk.paper(self,sample,Color("b7b7aa"))
		Chalk.item(self,_kind,sample.grow(-2))
	var progress:=minf(_elapsed/_duration(),1.)
	var art:=_source.size*(453./maxf(_source.size.x,_source.size.y))
	var centre:=Vector2(475,441)
	if not T.reduced and _grip and hauling():
		_turn(centre-art*.5,art.x/_source.size.x,progress)
	else: draw_texture_rect_region(Sheet,Rect2(centre-art*.5,art),_source)
	if _grip:
		var at:=_grip.get_global_rect().end-Vector2(_grip.size.x,4.)
		Chalk.line(self,at,at+Vector2(_grip.size.x*progress,0),T.PAPER,3.)
