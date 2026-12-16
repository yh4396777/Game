extends Control
## The detached pouch is only a view of the real bag. IDs are reserved in panel.arg.
const T = preload("res://ui/theme.gd")
const Text = preload("res://ui/item_text.gd")
const Facilities = preload("res://shop/facilities.gd")
var offset:=Vector2.ZERO
var moving:=false

func setup(p,need:Dictionary,selected:Array,page:int) -> void:
	p.add_child(self)
	size=Vector2(498,634)
	position=p.get_meta("pouch_pos",Vector2(68,130))
	T.label(self,"随身包",Rect2(36,19,316,54),T.px(26))
	T.label(self,"≡",Rect2(443,18,34,51),26,T.SOFT)
	var all:=[]
	var restriction:=""
	for item in p.s.inv.list_at("bag"):
		if need.has(item.kind) and item.home=="": all.append(item)
	var pages:=maxi(1,ceili(all.size()/6.))
	page=clampi(page,0,pages-1)
	for i in mini(6,all.size()-page*6):
		var item:Dictionary=all[page*6+i]
		var y:=92+i*72
		var caption:String=p.s.inv.info(item.kind).name
		var blocked:=Facilities.material_error(item)
		if blocked!="":
			restriction=blocked
			caption+=" · 固定"
		elif item.get("order","")!="": caption+=" · 订单"
		elif item.get("personal",false): caption+=" · 自留"
		elif item.get("marked",false): caption+=" · 标记"
		if selected.has(item.id): caption="✓ "+caption
		var b:Button=p._btn(caption,"facility/slot:"+item.id,0,0,304,selected.has(item.id),60,T.px(19))
		b.reparent(self,false)
		b.position=Vector2(25,y)
		var origin:=Text.source(item.origin)
		b.tooltip_text=("第 %d 行 · 第 %d 列"%[item.y+1,item.x+1])+("\n"+origin if origin!="" else "")
		T.label(self,"品质 %d"%item.q,Rect2(328,y,134,60),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
		if blocked!="":
			b.disabled=not selected.has(item.id)
			b.tooltip_text=blocked+"\n"+b.tooltip_text
		else:
			b.set_drag_forwarding(_drag.bind(b,item),Callable(),Callable())
	if not all: T.label(self,"包里没有适用的材料",Rect2(39,117,425,64),T.px(21),T.SOFT)
	if restriction!="":
		T.label(self,restriction,Rect2(34,514,430,41),T.px(17),T.SOFT)
	if pages>1:
		for step in [-1,1]:
			var b:Button=p._btn("‹" if step<0 else "›","facility/pouch:"+str(page+step),0,0,72,false,52,29)
			b.reparent(self,false)
			b.position=Vector2(91 if step<0 else 335,562)
			b.disabled=page+step<0 or page+step>=pages
		T.label(self,"%d / %d"%[page+1,pages],Rect2(200,564,131,50),T.px(19))

func _drag(_at:Vector2,b:Button,item:Dictionary):
	if b.disabled or Facilities.material_error(item)!="": return null
	var text:=Label.new()
	text.text=b.text
	text.add_theme_color_override("font_color",T.GOLD)
	b.set_drag_preview(text)
	return {"uid":item.id,"kind":item.kind}

func _draw() -> void:
	T.shade(self,Rect2(Vector2.ZERO,size).grow(58),Vector2(.48,.53),.7)
	T.carbon(self,Rect2(Vector2.ZERO,size),.93)
	draw_line(Vector2(28,78),Vector2(470,78),T.RULE)

func _gui_input(ev:InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		moving=ev.pressed and ev.position.y<78
		offset=ev.position
	elif moving and ev is InputEventMouseMotion:
		position=(position+ev.position-offset).clamp(Vector2(34,28),Vector2(1068,235))
		get_parent().set_meta("pouch_pos",position)
