extends Control
## 打烊时从收银机扯下一张纸。只有收妥后才确认当日账目。
const T=preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const ROLL=preload("res://art/closing_roll.png")
const TEAR:=103.
var _panel
var _date:=0
var _rule_y:=0
var _notes_y:=-1
var _drag:=Vector2.INF
var _origin:=Vector2.ZERO
var _travel:=0.
var _ink:Color
var _seal:Color
var _top:=0
var _action:Button
var _snap:Tween

func setup(p,r:Dictionary)->void:
	_panel=p
	_date=r.date
	name="ClosingRoll"
	p.card=self
	p.add_child(self)
	set_meta("own_surface",true)
	_ink=T.print_ink()
	_seal=T.print_ink(T.Ink.ACTION)
	var sales:int=r.rows["商品销售"]
	var paid:int=r.rows["订单收入"]
	var total:=sales+paid
	var change:int=r.cash-p.s.market.day_start
	var news:=preload("res://shop/street_prices.gd").closing_note(p.s,r.date)
	var width:=722 if p.large_type else 509
	var row:=T.px(39)
	var counts:=PackedStringArray()
	if r.arrived>0: counts.append("接待 %d 人"%r.arrived)
	if r.count>0: counts.append("成交 %d 笔"%r.count)
	if r.get("units",0)>0: counts.append("售出 %d 件"%r.units)
	if r.get("completed",0)>0: counts.append("交单 %d 笔"%r.completed)
	var lines:=[]
	if sales and paid: lines.append(["商品销售",sales])
	if paid: lines.append(["订单收入",paid])
	if not paid or sales: lines.append(["营业收入",total])
	if change!=r.net: lines.append(["今日现金变化",change])
	lines.append(["现有现金",r.cash])
	# 同张账单的金额保留相同基线和字号，大数只扩展纸宽。
	for pair in lines:
		var px:=T.px(T.ACTION)
		var amount:=T.money(pair[1],pair[0]=="今日现金变化")
		width=maxi(width,108+ceili(T.print_face().get_string_size(pair[0]+amount,0,-1,px).x))
	var notes_text:PackedStringArray=[]
	for line in [p.s.flow.counter_book.summary(p.s),p.s.flow.counter_book.extra(r.date),news]:
		if line!="": notes_text.append(line)
	var head:=117 if p.large_type else 87
	_top=head
	var button_h:=74 if p.large_type else 60
	var count:=0
	var summary:Array[String]
	var notes:Array[String]
	# 晚上有货款、交单、街坊留言同时到，先放宽纸幅，再挪行距。字一直按同一字号排。
	while true:
		summary=Reading.rows("　".join(counts),width-88,T.px(19),T.story())
		notes=[]
		for line in notes_text: notes.append_array(Reading.rows(line,width-88,T.px(18),T.story()))
		count=summary.size()+lines.size()+notes.size()
		if head+button_h+84+count*row<=810 or width>=1080: break
		width+=96
	row=mini(row,floori(float(812-head-button_h-84)/count))
	var foot:=head+row*count+53
	size=Vector2(width,foot+button_h+31)
	position=Vector2(1534-width,roundf(450.-size.y*.5))
	_print("第 %d 日  ·  打烊"%r.date,44,17,width-146,head-18,T.TITLE,_ink,true)
	var y:=head
	for line in summary:
		_print(line,44,y,width-88,row,19,_ink,true)
		y+=row
	_rule_y=y+9
	y+=21
	for pair in lines:
		var main:bool=pair[0]=="营业收入" or pair[0]=="订单收入" and not sales
		var amount:=T.money(pair[1],pair[0]=="今日现金变化")
		var name_width:=ceili(T.FONT.get_string_size(pair[0],0,-1,T.px(T.ACTION)).x)+8
		_print(pair[0],44,y,name_width,row,T.ACTION,_seal if main else _ink)
		var tone:=T.print_ink(T.Ink.WARNING) if pair[1]<0 else (_seal if main else _ink)
		_print(amount,55+name_width,y,width-99-name_width,row,T.ACTION,tone).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		y+=row
	if notes: _notes_y=y+10
	for note in notes:
		_print(note,44,y+20,width-88,row,T.CAPTION,T.print_ink(T.Ink.INFO),true)
		y+=row
	var w:=T.px(148)
	_action=p._btn("收好账单","ack",width-w-43,foot,w,true,button_h,T.px(T.BODY))
	_action.set_meta("entry",true)
	_action.set_meta("custom_focus",true)
	_action.accessibility_name="收好账单，确认打烊报告"
	_action.accessibility_description="向下抽出纸条，或按回车收好。"
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		_action.add_theme_color_override(state,_seal)
	_action.draw.connect(_stamp)
	_action.pivot_offset=_action.size*.5
	_action.rotation=-.042

func _print(body:String,x:int,y:int,w:int,h:int,px:int,tint:Color,story:=false)->Label:
	var l:=T.label(self,body,Rect2(x,y,w,h),T.px(px),tint)
	l.add_theme_font_override("font",T.story() if story else T.print_face())
	l.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	return l

func _stamp()->void:
	var at:=Rect2(4,5,_action.size.x-8,_action.size.y-10)
	var hot:=_action.is_hovered() or _action.has_focus() or _travel>=TEAR
	_action.draw_rect(at,Color(_seal,1. if hot else .7),false,1.9,true)
	if hot: _action.draw_rect(at.grow(-4.),Color(_seal,.55),false,1.1,true)

func _draw()->void:
	# 上沿保留收银机印鉴原比例，超长单据只续中间空白纸。
	var source:=Rect2(78,0,964,ROLL.get_height())
	var h:=minf(ceilf(size.x*.196),_top-2.)
	var tone:=Color(1.06,1.08,1.1) if T.deep else Color(.98,1.,1.03)
	for shade in [true,false]:
		var pos:=Vector2(6,8+_travel*.064) if shade else Vector2.ZERO
		var ink:=Color("040404af") if shade else tone
		draw_texture_rect_region(ROLL,Rect2(pos,Vector2(size.x,h)),Rect2(source.position,Vector2(source.size.x,196)),ink)
		draw_texture_rect_region(ROLL,Rect2(pos+Vector2(0,h),Vector2(size.x,size.y-h-48)),Rect2(78,196,964,source.size.y-288),ink)
		draw_texture_rect_region(ROLL,Rect2(pos+Vector2(0,size.y-48),Vector2(size.x,48)),Rect2(78,source.size.y-92,964,92),ink)
	draw_line(Vector2(42,_rule_y),Vector2(size.x-42,_rule_y+1),Color(_ink,.68),1.45,true)
	if _notes_y>0:
		draw_dashed_line(Vector2(44,_notes_y),Vector2(size.x-44,_notes_y),Color(_ink,.55),1.2,6.)
	if _travel>1.:
		var ratio:=clampf(_travel/TEAR,0.,1.)
		draw_dashed_line(Vector2(4,4),Vector2(size.x*ratio,4),Color(_ink,.68),2.2,4.)

func harbor_pointer()->int:
	return Input.CURSOR_DRAG if _drag!=Vector2.INF else Input.CURSOR_MOVE

func _current()->bool:
	return is_visible_in_tree() and _panel.card==self and _panel.page=="report" and _panel.s.flow.report.get("date",-1)==_date

func _release(immediate:=false)->void:
	_drag=Vector2.INF
	if _snap: _snap.kill()
	if immediate or _panel.quiet_motion or not is_inside_tree():
		position=_origin
	else:
		_snap=create_tween()
		_snap.tween_property(self,"position",_origin,.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_travel=0.
	queue_redraw()
	_action.queue_redraw()

func _notification(what:int)->void:
	if _drag!=Vector2.INF and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_DISABLED]:
		_release(true)

func _gui_input(e:InputEvent)->void:
	if not _current(): return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		if _snap and _snap.is_running(): _release(true)
		_origin=position
		_drag=e.global_position
		accept_event()

func _input(e:InputEvent)->void:
	if _drag==Vector2.INF or not _current(): return
	if e is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		if not e.button_mask&MOUSE_BUTTON_MASK_LEFT:
			_release()
			return
		var movement:Vector2=e.position-_drag
		_travel=clampf(movement.y,0.,TEAR+13.) if absf(movement.x)<size.x*.45 else 0.
		position=_origin+Vector2(clampf(movement.x,-8.,8.),_travel)
		queue_redraw()
		_action.queue_redraw()
	elif e is InputEventMouseButton or e is InputEventKey:
		get_viewport().set_input_as_handled()
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
			var done:bool=_travel>=TEAR and e.position.y-_drag.y>=TEAR and absf(e.position.x-_drag.x)<size.x*.45
			_release(done)
			if done: _panel.command.emit("ack")
		elif (e is InputEventKey and e.keycode==KEY_ESCAPE) or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT):
			_release()
