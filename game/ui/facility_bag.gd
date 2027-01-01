extends Control
## The detached pouch is only a view of the real bag. IDs are reserved in panel.arg.
const T = preload("res://ui/theme.gd")
const Text = preload("res://ui/item_text.gd")
const Grid=preload("res://ui/stock_grid.gd")
const Icons=preload("res://ui/icons.gd")
const Charcoal=preload("res://ui/charcoal.gd")
const Facilities = preload("res://shop/facilities.gd")
const PIN:=Rect2(424,26,49,51)
var pinned:=false
var line:=""
var _lifted:Button
var _pager:Array[Button]=[]
var _index:Label

func _caption(inv,item:Dictionary)->String:
	if Facilities.Landed.special_oilskin(item): return Facilities.Landed.PRINT_CLOTH
	if item.get("refilled",false) and item.get("liquid")=="water": return "分装水"
	return Facilities.Catalog.material_name(inv,item.kind)

func _measure(item:Dictionary)->String:
	return "%d mL"%item.ml if item.get("liquid")=="water" else "品质 %d"%item.q

static func status_for(s,item:Dictionary)->String:
	if item.get("order","")!="" or item.get("order_tags",[]): return "订单"
	if s.trade.held_for(item.id)!="": return "预留"
	if item.id in s.inv.equipped.values(): return "在用"
	if item.get("personal",false): return "自留"
	if item.get("marked",false): return "标记"
	return ""

static func warning(s,ids:Array,liquid:=false)->String:
	var flags:={}
	for uid in ids:
		var item:Dictionary=s.inv.items[uid]
		var mark:=status_for(s,item)
		if mark!="": flags[mark]=flags.get(mark,0)+1
	if not flags: return ""
	var verb:="这批会用到" if liquid else "会用掉"
	if flags.size()==1:
		var label:String=flags.keys()[0]
		var detail:={"订单":"给客人留的货","预留":"预留货","在用":"在用的装备","自留":"自留货","标记":"带记号的货"}
		return "%s %d 件%s。"%[verb,flags[label],detail[label]]
	var names:=PackedStringArray()
	for mark in flags: names.append(("装备" if mark=="在用" else mark+"货")+"%d件"%flags[mark])
	return verb+"、".join(names)+"。"

func setup(p,need:Dictionary,selected:Array,page:int,recipe:="") -> void:
	line=recipe
	p.add_child(self)
	size=Vector2(498,634)
	position=Vector2(68,130)
	T.label(self,"随身包",Rect2(45,27,159,54),T.px(23)).add_theme_font_override("font",T.display())
	T.label(self,"%.2f/%d kg"%[p.s.inv.weight()/1000.,p.s.inv.limit()/1000.],Rect2(185,27,230,54),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
	var all:=[]
	var restriction:=""
	for item in p.s.inv.list_at("bag"):
		if (need.has(Facilities.ingredient(item.kind,need)) or Facilities.Fluid.accepts(line,item)) and item.home=="": all.append(item)
	var pages:=maxi(1,ceili(all.size()/6.))
	page=clampi(page,0,pages-1)
	var visible_items:=all.slice(page*6,page*6+6)
	var shared_name:=""
	var shared_info:=""
	if line=="" and not visible_items.is_empty() and visible_items.all(func(it):return Facilities.material_error(it)==""):
		shared_name=_caption(p.s.inv,visible_items[0])
		shared_info=_measure(visible_items[0])
		for it in visible_items:
			if _caption(p.s.inv,it)!=shared_name: shared_name=""
			if _measure(it)!=shared_info: shared_info=""
	for i in visible_items.size():
		var item:Dictionary=visible_items[i]
		var y:=92+i*72
		var caption:=_caption(p.s.inv,item)
		var blocked:="" if Facilities.Fluid.accepts(line,item) else Facilities.material_error(item)
		var status:=""
		if blocked!="":
			restriction=blocked
			status="不适用"
		else: status=status_for(p.s,item)
		var chosen:=selected.has(item.id)
		var b:Button=p._btn("","facility/slot:"+item.id,0,0,211 if line=="" else 304,false,137 if line=="" else 62,T.px(20))
		b.reparent(self,false)
		b.accessibility_name=caption+"　"+status+("　已选" if chosen else "")
		b.set_meta("item_name",caption)
		b.set_meta("material_chosen",chosen)
		var origin:=Text.source(item.origin)
		var info:=_measure(item)
		var notes:=Text.order_notes(p.s,item)
		if origin!="": notes.append(origin)
		b.tooltip_text="\n".join(notes)
		b.accessibility_description="　".join([info,blocked]+notes)
		if line=="":
			b.position=Vector2(36+i%2*216,88+floori(i/2.)*141)
			_pocket(b,Charcoal.study(item),caption if shared_name=="" else "",info if shared_info=="" else "",status,chosen)
		else:
			b.position=Vector2(27,y)
			_bind_prop(b,Charcoal.study(item),Rect2(18,0,61,62),chosen)
			T.label(self,caption,Rect2(113,y,130 if chosen and status!="" else 206,62),T.px(20),T.SOFT if blocked!="" else T.PAPER)
		if line!="" and item.get("liquid")=="water" and chosen and Facilities.Fluid.accepts(line,item):
			if status!="": T.label(self,status,Rect2(245,y,68,62),T.px(18),T.RUST,HORIZONTAL_ALIGNMENT_RIGHT)
			var field:=SpinBox.new()
			field.min_value=1
			field.max_value=item.ml
			field.value=p.get_meta("water_dose",{}).get(item.id,item.ml)
			field.step=1
			field.suffix="mL"
			field.accessibility_name=caption+"用量"
			field.position=Vector2(336,y+4)
			field.size=Vector2(143,52)
			var edit:=field.get_line_edit()
			edit.add_theme_font_override("font",T.FONT)
			edit.add_theme_font_size_override("font_size",T.px(20))
			edit.add_theme_color_override("font_color",T.PAPER)
			for state in ["normal","focus"]:
				var box:=T.box(Color(T.INK,.57))
				box.border_width_bottom=2
				box.border_color=T.FOCUS if state=="focus" else T.SOFT
				edit.add_theme_stylebox_override(state,box)
			field.tooltip_text="调整本瓶用量，按回车确认"
			field.value_changed.connect(func(value): p.command.emit("facility/dose:%s:%d"%[item.id,int(value)]))
			add_child(field)
		elif line!="":
			T.label(self,info,Rect2(328,y,134,62 if status=="" else 30),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
			if status!="": T.label(self,status,Rect2(328,y+33,134,30),T.px(18),T.RUST,HORIZONTAL_ALIGNMENT_RIGHT)
		if blocked!="":
			b.disabled=not selected.has(item.id)
			b.tooltip_text=blocked+"\n"+b.tooltip_text
		elif not chosen:
			b.mouse_default_cursor_shape=Control.CURSOR_MOVE
			b.set_drag_forwarding(_drag.bind(b,item),Callable(),Callable())
	if not all: T.label(self,"包里没有适用的材料",Rect2(39,117,425,64),T.px(21),T.SOFT)
	if restriction!="":
		T.label(self,restriction,Rect2(34,514,430,41),T.px(18),T.SOFT)
	else:
		if shared_name!="": T.label(self,shared_name,Rect2(42,514,247,45),T.px(20))
		if shared_info!="": T.label(self,shared_info,Rect2(293,514,162,45),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
	if pages>1:
		for step in [-1,1]:
			var b:Button=p._btn("‹" if step<0 else "›","facility/pouch:"+str(page+step),0,0,72,false,52,29)
			b.reparent(self,false)
			b.position=Vector2(91 if step<0 else 335,562)
			b.disabled=page+step<0 or page+step>=pages
			_pager.append(b)
		_index=T.label(self,"%d / %d"%[page+1,pages],Rect2(183,564,132,50),T.px(20),T.PAPER,HORIZONTAL_ALIGNMENT_CENTER)

func make_room()->void:
	if not _pager: return
	_pager[0].position.x=28
	_pager[1].position.x=200
	_index.position.x=94
	_index.size.x=112

func _pocket(b:Button,kind:String,caption:String,info:String,status:String,chosen:bool)->void:
	var x:=b.position.x
	var y:=b.position.y
	var title:=caption if caption!="" else info
	var split:=caption!="" and info!=""
	var art:=Rect2(24,5,161,88 if title!="" else 122)
	if title!="":
		T.label(self,title,Rect2(x+2,y+93,207,43),T.px(18 if caption=="" else 20),T.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	if status!="" or split:
		art=Rect2(16,7,69 if split else 104,88)
		if split: T.label(self,info,Rect2(x+75,y+(4 if status!="" else 28),132,42),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
		if status!="": T.label(self,status,Rect2(x+101,y+(48 if split else 38),102,42),T.px(18),T.RUST,HORIZONTAL_ALIGNMENT_RIGHT)
	_bind_prop(b,kind,art,chosen)

func _bind_prop(b:Button,kind:String,art:Rect2,chosen:bool)->void:
	b.set_meta("art",art)
	b.draw.connect(_prop.bind(b,kind,art,chosen))

func _prop(b:Button,kind:String,r:Rect2,chosen:bool)->void:
	var raised:=not b.disabled and (b.has_focus() or b.is_hovered())
	var tint:=Color.WHITE if not b.disabled else Color(.58,.58,.58)
	if _lifted==b:
		tint=Color(.04,.05,.06,.44)
		raised=false
	elif raised and not T.reduced: r.position.y-=3.
	elif chosen: tint=Color(.9,.91,.91,.9)
	var flip:=kind in ["grain","grape","leaf"] and b.position.x>200.
	Icons.stock(b,kind,r,tint,flip,0,2. if raised else 0.)
	if chosen:
		var o:=Vector2(4,14) if line=="" else Vector2(1,32)
		Charcoal.line(b,o,o+Vector2(6,6),T.MINT,2.8)
		Charcoal.line(b,o+Vector2(6,6),o+Vector2(19,-9),T.MINT,2.8)

func _drag(at:Vector2,b:Button,item:Dictionary):
	if b.disabled or Facilities.material_error(item)!="" and not Facilities.Fluid.accepts(line,item): return null
	_lifted=b
	b.queue_redraw()
	var prop:=Control.new()
	var model:=Charcoal.study(item)
	var art:Rect2=b.get_meta("art")
	var flip:=model in ["grain","grape","leaf"] and b.position.x>200.
	var grip:=at if art.has_point(at) else art.get_center()
	var factor:=b.get_global_transform().get_scale()
	var r:=Rect2((art.position-grip)*factor,art.size*factor)
	prop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	prop.draw.connect(func(): Icons.stock(prop,model,r,Color.WHITE,flip,0,3.))
	b.set_drag_preview(prop)
	return {"uid":item.id,"kind":item.kind}

func _notification(what:int)->void:
	if not is_instance_valid(_lifted): return
	if what==NOTIFICATION_DRAG_END:
		_lifted.queue_redraw()
		_lifted=null
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_inside_tree():
		get_viewport().gui_cancel_drag()

func _input(event:InputEvent)->void:
	if not is_instance_valid(_lifted) or not is_visible_in_tree(): return
	if (event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed) or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed):
		get_viewport().set_input_as_handled()
		get_viewport().gui_cancel_drag()

func _draw() -> void:
	T.shade(self,Rect2(Vector2.ZERO,size).grow(58),Vector2(.48,.53),.7)
	Grid.bag(self,Rect2(0,22,498,612),Rect2(31,83,436,474),T.deep)
	draw_line(Vector2(28,83),Vector2(470,83),T.RULE)
	if line=="":
		for row in range(1,4):
			Charcoal.line(self,Vector2(35,85+row*141),Vector2(463,85+row*141),T.RULE,1.)
		Charcoal.line(self,Vector2(249,84),Vector2(249,508),T.RULE,1.)

	var at:=PIN.get_center()
	var tone:=T.FOCUS if pinned else T.SOFT
	draw_set_transform(at,0. if pinned else .52)
	draw_line(Vector2(0,0),Vector2(0,13),tone,2.,true)
	if pinned: draw_rect(Rect2(-6,-10,12,11),tone)
	else: draw_rect(Rect2(-6,-10,12,11),tone,false,2.)
	draw_line(Vector2(-10,2),Vector2(10,2),tone,2.,true)
	draw_set_transform(Vector2.ZERO)
	for side in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var point:Vector2=size*.5+side*(size*.5-Vector2(5,5))
		draw_line(point-Vector2(10*side.x,0),point-Vector2(0,10*side.y),T.SOFT,1.5,true)
