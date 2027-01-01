extends Control
## 补货牌只认原柜、个人填的件数和当下可投入的实物。
const T=preload("res://ui/theme.gd")
const C=preload("res://shop/facility_catalog.gd")
const Icons=preload("res://ui/icons.gd")
const Count=preload("res://ui/count_entry.gd")
const Sample=preload("res://ui/stock_material.gd")
const PAPER=preload("res://art/stock_slip.png")

class Pencil extends Count:
	# 手写中由输入框接管鼠标，只把位置传回纸上。按键和点击仍交给原来的落笔逻辑。
	func _input(ev:InputEvent)->void:
		if active and ev is InputEventMouseMotion:
			var slip=get_parent()
			if slip._current(): slip._inspect(ev.position-slip.global_position)
		super._input(ev)

static func draft(id:String,info:Dictionary)->String:
	return "auto:%s:%s:%s:%d:%d"%[id,info.line,info.bin,info.target,int(info.refuel)]

const LEAD:=Color("373936")
var _blue:Color
var _panel
var _id:String
var _info:Dictionary
var _field:Button
var _offer:Button
var _cancel:Button
var _fuel:Button
var _cost:Label
var _result:Label
var _stock:Label
var _energy:Label
var _samples:Dictionary={}
var _editor:Count
var _start:=Vector2.INF
var _dragged:=false
var _pencil:=0
var _detail:Label
var _product:String
var _ink:Color
var _red:Color
var _form:=Rect2()

func lay(p,id:String,info:Dictionary,cabinet:String)->void:
	_panel=p
	_id=id
	_info=info
	var s=p.s
	var u:Dictionary=s.facilities.units[id]
	var spec:=C.machine_recipe(u,info.line)
	var large:bool=p.large_type
	var w:=1230 if large else 990
	var h:=roundi(w*2./3.)
	_ink=T.print_ink()
	_red=T.print_ink(T.Ink.WARNING)
	_blue=T.print_ink(T.Ink.ACTION)
	name="StockSlip"
	p.card=self
	p.add_child(self)
	set_meta("own_surface",true)
	mouse_filter=MOUSE_FILTER_IGNORE
	position=Vector2(1518-w,14 if large else 65)
	size=Vector2(w,h)
	_form=Rect2(0,h*.185,w,h*.79)
	var kind:String=spec.out.keys()[0]
	_product=C.material_name(s.inv,kind)
	if info.line in ["fish_soup","soup"]: _product+="（鱼）" if info.line=="fish_soup" else "（肉）"
	var changeable:bool=not info.active and info.reason==""
	var swap:bool=changeable and info.learned.size()>1
	var left:=roundi(w*.041)
	var center:=roundi(w*.16)
	var span:=2*(center-left)
	var tag_y:=roundi(h*.546)
	var side:=roundi(w*.164)
	var goods:=Node2D.new()
	add_child(goods)
	goods.position=Vector2(center-roundi(side*.5),tag_y-side)
	goods.draw.connect(func(): Icons.stock(goods,kind,Rect2(0,0,side,side)))
	var high:=76 if large else 60
	var line:=60 if large else 51
	var bottom:=roundi(h*.793)
	var x:=roundi(w*.326)
	var end:=roundi(w*.931)
	var wide:=end-x
	var top:=roundi(h*.335)
	var editable:bool=changeable and info.bins.size()>1
	if swap:
		var sample:=_button("","recipe:"+id+":1",left,tag_y-side,span,side+high,22)
		sample.accessibility_name=_product+"，换一种货"
		sample.mouse_entered.connect(func():goods.position.y-=4)
		sample.mouse_exited.connect(func():goods.position.y+=4)
		sample.gui_input.connect(_cycle.bind("recipe"))
	_label(_product+("  ›" if swap else ""),left,tag_y,span,high,22,_ink,HORIZONTAL_ALIGNMENT_CENTER,true)
	var time:="当场做好" if not spec.days else "%d 晚"%spec.days
	_label("每批 %d 件 · %s"%[info.amount,time],left,tag_y+high-5,span,line,18,_ink,HORIZONTAL_ALIGNMENT_CENTER)
	_energy=_label("",left,tag_y+high+line-12,span,line,18,_ink,HORIZONTAL_ALIGNMENT_CENTER)
	if editable:
		var aisle:=_button(cabinet+"  ›","bin:"+id+":1",x,top,wide,high,22)
		aisle.alignment=HORIZONTAL_ALIGNMENT_LEFT
		aisle.accessibility_name=cabinet+"，换一只取料和收货的柜子"
		aisle.gui_input.connect(_cycle.bind("bin"))
	else:
		_label(cabinet,x,top,wide,high,22,_ink)
	var row:=roundi(h*.457)
	var num_width:=roundi(w*.147)
	var nx:=x+T.px(70)
	_label("补到",x,row,nx-x,high,24,_ink).add_theme_font_override("font",T.LEI)
	if changeable:
		_field=_button("","write:"+id,nx,row,num_width,high,26)
		_field.add_theme_font_override("font",T.LEI)
		_field.set_meta("entry",true)
		_field.mouse_default_cursor_shape=Control.CURSOR_IBEAM
		_field.gui_input.connect(_quantity_event)
		_field.draw.connect(_rule)
		if not info.target: _field.grab_focus()
	else:
		_label(str(info.target) if info.target else "—",nx,row,num_width,high,26,_blue,HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font",T.LEI)
	_label("件",nx+num_width+T.px(13),row,T.px(44),high,24,_ink).add_theme_font_override("font",T.LEI)
	_stock=_label("",end-roundi(w*.23),row,roundi(w*.23),high,20,_ink,HORIZONTAL_ALIGNMENT_RIGHT)
	var band:=Rect2(x,row+high+6,wide,bottom-line-4-(row+high+6))
	for kind_id in spec.need:
		var width:float=float(wide)/spec.need.size()
		var place:=Rect2(x+width*_samples.size(),band.position.y,width,band.size.y)
		_samples[kind_id]=Sample.new(self,kind_id,place,spec.need.size())
	_cost=_label("",x,roundi(h*.60),wide,line,18,_ink)
	_result=_label("",x,bottom-line-4,wide,line,19,_ink)
	_detail=_label("",x,bottom,wide,high,18,_ink)
	var bw:=T.px(132)
	var retreat:=T.px(78)
	if changeable and (info.voucher or info.refuel):
		var caption:="缺电兑券　1 张换 5 点" if info.refuel else "缺电不兑券"
		_fuel=_button(caption,"refuel:"+id,x,bottom,wide-bw-retreat-28,high,18)
		_fuel.alignment=HORIZONTAL_ALIGNMENT_LEFT
		_fuel.accessibility_name=caption+"，切换是否缺电时用本柜能源券"
		_fuel.text+="  ›"
	elif info.active and info.refuel: _detail.text="缺电兑券　1 张换 5 点"
	_cancel=_button("放下","",end-bw-retreat-14,bottom,retreat,high,20)
	if info.active or info.reason!="": _cancel.grab_focus()
	_offer=_button("摘牌" if info.active else "挂补货牌",("auto_stop:" if info.active else "auto_set:")+id,end-bw,bottom,bw,high,22,true)
	_apply(info)

func _label(body:String,x:int,y:int,w:int,h:int,px:int,tint:Color,alignment:=HORIZONTAL_ALIGNMENT_LEFT,book:=false)->Label:
	var l:=T.label(self,body,Rect2(x,y,w,h),T.px(px),tint,alignment)
	l.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	l.add_theme_font_override("font",T.story() if book else T.print_face())
	return l

func _button(caption:String,op:String,x:int,y:int,w:int,h:int,px:int,seal:=false)->Button:
	var b:Button=_panel._btn(caption,"facility/"+op if op else "back",x,y,w,false,h,T.px(px))
	b.set_meta("custom_focus",true)
	b.set_meta("primary",seal)
	b.add_theme_font_override("font",T.story() if seal else T.print_face())
	if seal:
		b.pivot_offset=Vector2(w,h)*.5
		b.rotation=-.035
	for mode in ["pressed","hover","hover_pressed"]: b.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	for key in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:
		b.add_theme_color_override(key,_red if seal else _blue)
	b.add_theme_color_override("font_disabled_color",T.print_ink(T.Ink.DISABLED))
	b.draw.connect(_mark.bind(b,seal))
	return b

func _mark(b:Button,seal:bool)->void:
	var focus:=not b.disabled and (b.is_hovered() or b.has_focus())
	if b==_field: return
	if seal:
		var r:=Rect2(Vector2(4,4),b.size-Vector2(8,8))
		var color:=Color(LEAD,.43) if b.disabled else Color(_red,1. if focus else .78)
		b.draw_rect(r,color,false,2.3,true)
		if focus: b.draw_rect(r.grow(-4),Color(color,.58),false,1.,true)
	elif focus:
		var length:=b.get_theme_font("font").get_string_size(b.text,0,-1,b.get_theme_font_size("font_size")).x
		if length<1: length=b.size.x*.55
		var x:=0. if b.alignment==HORIZONTAL_ALIGNMENT_LEFT else (b.size.x-length)*.5
		b.draw_line(Vector2(x,b.size.y-4),Vector2(x+length,b.size.y-5),_blue,1.9,true)

func _rule()->void:
	if editing(): return
	var tint:=_blue if _field.has_focus() or _field.is_hovered() else LEAD
	var bottom:=_field.size.y-5
	_field.draw_line(Vector2(0,bottom),Vector2(_field.size.x,bottom-1),tint,2.,true)
	if not _field.text and (_field.has_focus() or _field.is_hovered()):
		var at:=_field.size.x*.5
		_field.draw_line(Vector2(at,bottom-7),Vector2(at,bottom-T.px(29)),_blue,2.)

func _draw()->void:
	var r:=Rect2(Vector2.ZERO,size)
	draw_texture_rect(PAPER,Rect2(Vector2(8,10),size),false,Color("0a0806a0"))
	draw_texture_rect(PAPER,r,false,Color(1.09,1.1,1.1) if T.deep else Color(1.015,1.035,1.05))
	var y:=size.y*.437
	draw_line(Vector2(size.x*.326,y),Vector2(size.x*.932,y-1),Color(LEAD,.42),1.2,true)
	for sample:Sample in _samples.values(): sample.paint(self)

func _current()->bool:
	return is_inside_tree() and is_visible_in_tree() and not is_queued_for_deletion() and _panel.card==self and _panel.page=="facilities"

func editing()->bool:
	return (is_instance_valid(_editor) and _editor.active) or _start!=Vector2.INF

func _quote(target:int)->Dictionary:
	return _panel.s.facilities.auto_info(_panel.s,_id,_info.line,_info.bin,maxi(0,target),_info.refuel)

func _apply(q:Dictionary)->void:
	if not q or not _current(): return
	_info=q
	set_meta("production_offer",q)
	_panel.arg=draft(_id,q)
	if _field:
		_field.text=str(q.target) if q.target>0 else ""
		_field.accessibility_name="补到 %d 件"%q.target if q.target else "补到几件，填写数量"
		_field.accessibility_description="直接输入数字，或在横线上左右拖动。"
		if q.issue: _field.accessibility_description=q.issue
	_preview(q,q.issue)

func _preview(q:Dictionary,issue:String="")->void:
	if not _current() or not q: return
	var s=_panel.s
	var unit:Dictionary=s.facilities.units[_id]
	var busy:bool=not unit.batch.is_empty()
	var spec:=C.machine_recipe(unit,q.line,q.lots if q.ready or busy else 1)
	_stock.text="现有 %d 件"%q.stock
	_offer.set_meta("ink_quote",q)
	_offer.disabled=q.reason!="" or issue!="" or not q.target
	_offer.accessibility_description=""
	for sample:Sample in _samples.values(): sample.reset()
	queue_redraw()
	_energy.text=""
	_cost.text=""
	_result.text=""
	_result.add_theme_color_override("font_color",_ink)
	if q.reason!="":
		_cost.text=q.reason
		_offer.accessibility_description=q.reason
		return
	var covered:bool=not issue and q.target>0 and (q.stock+q.amount>q.target or q.status.begins_with("另有"))
	if busy or covered:
		_cost.text=q.status
		if q.active:
			_result.text="摘牌不退料，这批得来托盘取。" if busy else "摘牌后不再补货。"
			_result.add_theme_color_override("font_color",_red)
		_offer.accessibility_description=_cost.text+"。"+_result.text
		return
	var output:int=q.amount*q.lots
	# 缺电的报价也带着本柜每种可投的件数。按这次实际批数核料，不能按目标倒推。
	var words:=PackedStringArray()
	for kind in spec.need:
		var sample:Sample=_samples[kind]
		words.append(sample.quote(spec.need[kind],q.usable[kind]))
	var waiting:bool=q.energy<1 and not (q.refuel and q.voucher)
	_energy.text="缺 1 点储能" if waiting else "开机耗储能 1 点"
	_energy.add_theme_color_override("font_color",_red if waiting else _ink)
	var shown:bool=q.status=="缺 1 点储能" or q.status.begins_with("柜里缺")
	if q.active:
		_result.text="摘牌后不再补货。" if shown else q.status
	elif issue:
		_result.text=issue
	elif q.target and q.ready:
		var lead:="先兑 1 张能源券，" if q.coupon else ""
		_result.text=lead+"现在做 %d 件"%output
		# 柜位没锁，完工时仍可能放不下。即时工序的完工时间已写在成品旁。
		if spec.days: _result.text+="，预计%s完成"%("明早" if spec.days==1 else " %d 天后"%spec.days)
	elif q.target and not shown: _result.text=q.status
	if issue or q.target and not q.ready and q.stock+q.amount<=q.target:
		_result.add_theme_color_override("font_color",_red)
	var basis:="本次用料" if q.ready else "每批用料"
	var outcome:="挂牌后等凑齐再开工。" if shown and not q.active else _result.text
	_offer.accessibility_description=basis+"，"+"。".join(words)+"。"+_energy.text+"。"+outcome

func _inspect(at:Vector2)->void:
	for sample:Sample in _samples.values():
		if sample.inspect(at): queue_redraw()

func _validate(n:int)->String:
	if n<0: return ""
	if n<_info.amount: return "一批至少 %d 件"%_info.amount
	if n>_info.max: return "空柜最多放 %d 件"%_info.max
	return ""

func write(first:=-1)->void:
	if not _current() or not _field or editing(): return
	_field.grab_focus()
	var entry:=Pencil.new()
	_editor=entry
	entry.digits=2
	entry.face=T.LEI
	entry.ink=_blue
	entry.invalid_ink=_red
	entry.paper=Color.TRANSPARENT
	entry.validate=_validate
	entry.paper_action=_pass_click
	entry.changed.connect(_writing)
	entry.cancelled.connect(_restore)
	entry.committed.connect(_put)
	var previous:=_field.text
	_field.text=""
	entry.begin(self,_field.get_rect(),T.px(26),"","补到几件",previous,first)

func _pass_click(at:Vector2)->int:
	if not _current(): return 0
	if _cancel.get_global_rect().has_point(at): return -1
	if _editor.text=="" or _editor.issue!="" or not _offer.get_global_rect().has_point(at): return 0
	var shown:Dictionary=_offer.get_meta("ink_quote",{})
	return 1 if shown and shown==_quote(int(_editor.text)) else 0

func _writing(n:int,issue:String)->void:
	if _current(): _preview(_quote(n),issue)

func _restore()->void:
	_start=Vector2.INF
	_dragged=false
	if _current(): _apply(_info)

func _put(n:int)->void:
	if not _current(): return
	_apply(_quote(n))
	if not _offer.disabled: _offer.grab_focus()

func _cycle(event:InputEvent,which:String)->void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		_panel.command.emit("facility/"+which+":"+_id+(":-1" if event.button_index==MOUSE_BUTTON_WHEEL_UP else ":1"))

func _quantity_event(ev:InputEvent)->void:
	if editing() or not ev is InputEventMouseButton: return
	if ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		var delta:=1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -1
		_apply(_quote(clampi(_info.target+delta,_info.amount,_info.max)))

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_WM_MOUSE_EXIT]:
		_inspect(Vector2.INF)
		if what!=NOTIFICATION_WM_MOUSE_EXIT and _start!=Vector2.INF: _restore()

func _input(ev:InputEvent)->void:
	if not _current(): return
	if ev is InputEventMouseMotion and _start==Vector2.INF: _inspect(ev.position-global_position)
	elif ev is InputEventKey and ev.pressed: _inspect(Vector2.INF)
	if is_instance_valid(_editor) and _editor.active: return
	# 连点击也先接住按下，避免拖出纸外或失焦后，按钮仍等着一次松手。
	if _field and ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT and _field.get_global_rect().has_point(ev.position):
		get_viewport().set_input_as_handled()
		_field.grab_focus()
		_start=ev.position
		return
	if _start!=Vector2.INF:
		if ev is InputEventMouseMotion and ev.button_mask&MOUSE_BUTTON_MASK_LEFT:
			var distance:float=ev.position.x-_start.x
			if absf(distance)>=6. or _dragged:
				_dragged=true
				_pencil=clampi(_info.target+roundi(distance/10.),_info.amount,_info.max)
				_field.text=str(_pencil)
				_preview(_quote(_pencil))
				get_viewport().set_input_as_handled()
				return
		if (ev is InputEventKey and ev.keycode==KEY_ESCAPE) or (ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT):
			get_viewport().set_input_as_handled()
			_restore()
			return
		if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed:
			_start=Vector2.INF
			get_viewport().set_input_as_handled()
			if _dragged:
				_dragged=false
				if _form.has_point(ev.position-global_position): _put(_pencil)
				else: _restore()
			elif _field.get_global_rect().has_point(ev.position): write()
			return
		if ev is InputEventKey or ev is InputEventMouseButton:
			get_viewport().set_input_as_handled()
			return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT and not _form.has_point(ev.position-global_position):
		get_viewport().set_input_as_handled()
		_panel.command.emit("back")
		return
	if not _field or not ev is InputEventKey or not ev.pressed or ev.echo: return
	var value:=Count.digit(ev)
	if value>=0:
		get_viewport().set_input_as_handled()
		write(value)
	elif ev.keycode in [KEY_BACKSPACE,KEY_DELETE] and _field.has_focus():
		get_viewport().set_input_as_handled()
		_apply(_quote(0))
