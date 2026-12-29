extends Control
## The detached pouch is only a view of the real bag. IDs are reserved in panel.arg.
const T = preload("res://ui/theme.gd")
const Text = preload("res://ui/item_text.gd")
const Facilities = preload("res://shop/facilities.gd")
const PIN:=Rect2(434,15,49,52)
var pinned:=false
var line:=""

func setup(p,need:Dictionary,selected:Array,page:int,recipe:="") -> void:
	line=recipe
	p.add_child(self)
	size=Vector2(498,634)
	position=Vector2(68,130)
	T.label(self,"随身包",Rect2(36,19,182,54),T.px(26))
	T.label(self,"%.1f / %d kg"%[p.s.inv.weight()/1000.,p.s.inv.limit()/1000.],Rect2(185,19,238,54),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
	var all:=[]
	var restriction:=""
	for item in p.s.inv.list_at("bag"):
		if (need.has(Facilities.ingredient(item.kind,need)) or Facilities.Fluid.accepts(line,item)) and item.home=="": all.append(item)
	var pages:=maxi(1,ceili(all.size()/6.))
	page=clampi(page,0,pages-1)
	for i in mini(6,all.size()-page*6):
		var item:Dictionary=all[page*6+i]
		var y:=92+i*72
		var caption:String="分装水" if item.get("refilled",false) and item.get("liquid")=="water" else Facilities.Catalog.material_name(p.s.inv,item.kind)
		if Facilities.Landed.special_oilskin(item): caption=Facilities.Landed.PRINT_CLOTH
		var blocked:="" if Facilities.Fluid.accepts(line,item) else Facilities.material_error(item)
		var status:=""
		if blocked!="":
			restriction=blocked
			status="不适用"
		elif item.get("order","")!="" or item.get("order_tags",[]): status="订单"
		elif Facilities.reserved(p.s,item): status="预留"
		elif item.get("personal",false): status="自留"
		elif item.get("marked",false): status="标记"
		var chosen:=selected.has(item.id)
		# 品名不随标记或勾选左右跳动。长品名与标记分列，选中前后共用同一字号。
		var b:Button=p._btn("","facility/slot:"+item.id,0,0,304,false,62,T.px(20))
		b.reparent(self,false)
		b.position=Vector2(25,y)
		b.accessibility_name=caption+"　"+status+("　已选" if chosen else "")
		b.set_meta("item_name",caption)
		if chosen: T.label(self,"✓",Rect2(34,y,29,62),T.px(18),T.MINT)
		T.label(self,caption,Rect2(67,y,249,62),T.px(20),T.DISABLED if blocked!="" else T.PAPER)
		var origin:=Text.source(item.origin)
		var info:="%d mL"%item.ml if item.get("liquid")=="water" else "品质 %d"%item.q
		var notes:=Text.order_notes(p.s,item)
		if origin!="": notes.append(origin)
		b.tooltip_text="\n".join(notes)
		b.accessibility_description="　".join([info,blocked]+notes)
		if item.get("liquid")=="water" and chosen and Facilities.Fluid.accepts(line,item):
			if status!="": T.label(self,status,Rect2(237,y,91,62),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
			var field:=SpinBox.new()
			field.min_value=1
			field.max_value=item.ml
			field.value=p.get_meta("water_dose",{}).get(item.id,item.ml)
			field.step=1
			field.suffix="mL"
			field.accessibility_name=caption+"用量"
			field.position=Vector2(336,y+4)
			field.size=Vector2(143,52)
			field.tooltip_text="调整本瓶用量，按回车确认"
			field.value_changed.connect(func(value): p.command.emit("facility/dose:%s:%d"%[item.id,int(value)]))
			add_child(field)
		else:
			T.label(self,info,Rect2(328,y,134,62 if status=="" else 30),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
			if status!="": T.label(self,status,Rect2(328,y+33,134,30),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
		if blocked!="":
			b.disabled=not selected.has(item.id)
			b.tooltip_text=blocked+"\n"+b.tooltip_text
		else:
			b.set_drag_forwarding(_drag.bind(b,item),Callable(),Callable())
	if not all: T.label(self,"包里没有适用的材料",Rect2(39,117,425,64),T.px(21),T.SOFT)
	if restriction!="":
		T.label(self,restriction,Rect2(34,514,430,41),T.px(18),T.SOFT)
	if pages>1:
		for step in [-1,1]:
			var b:Button=p._btn("‹" if step<0 else "›","facility/pouch:"+str(page+step),0,0,72,false,52,29)
			b.reparent(self,false)
			b.position=Vector2(91 if step<0 else 335,562)
			b.disabled=page+step<0 or page+step>=pages
		T.label(self,"%d / %d"%[page+1,pages],Rect2(200,564,131,50),T.px(20))

func _drag(_at:Vector2,b:Button,item:Dictionary):
	if b.disabled or Facilities.material_error(item)!="" and not Facilities.Fluid.accepts(line,item): return null
	var text:=Label.new()
	text.text=b.get_meta("item_name")
	text.add_theme_color_override("font_color",T.GOLD)
	b.set_drag_preview(text)
	return {"uid":item.id,"kind":item.kind}

func _draw() -> void:
	T.shade(self,Rect2(Vector2.ZERO,size).grow(58),Vector2(.48,.53),.7)
	T.carbon(self,Rect2(Vector2.ZERO,size),.93)
	draw_line(Vector2(28,78),Vector2(470,78),T.RULE)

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
