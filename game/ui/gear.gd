extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## 旧港纪念匣。变化都在同一物件上预览，确认时重新检查库存。
const T = preload("res://ui/theme.gd")
const Gear = preload("res://raid/gear.gd")
const GRID = preload("res://pack/grid.gd")
const Icons = preload("res://ui/icons.gd")

static func render(p) -> void:
	var s = p.s
	var g = s.gear
	var item: Dictionary = g.current(s)
	var current: String = g.mode(item)
	var choice: String = p.arg if p.arg in Gear.MODES else ("night" if current=="legacy" else "legacy")
	var plan: Dictionary = g.preview(s,choice)
	var px := T.px(22)
	var w:=1312 if p.large_type else 1080
	var h:=760 if p.large_type else 702
	var split:=w/2+24
	p._card("星潮",w,h)
	var sketch := Node2D.new()
	p.card.add_child(sketch)
	var magnification:=1.55 if p.large_type else 1.32
	sketch.position=Vector2(w*.25+15,h*.38)-Vector2(244,231)*magnification
	sketch.scale=Vector2.ONE*magnification
	sketch.draw.connect(_case.bind(sketch,choice if current!="" else "base",current==""))
	if current=="":
		p._label(plan.error,split,278,w-split-54,64,T.px(24),T.PAPER)
		return
	p._label("品质 %d　收藏 %d / 3" % [item.q,g.history.size()],182,30,split-190,45,T.px(20),T.SOFT)
	var tab_width:=(split-57)/3
	for i in 3:
		var edition: String = Gear.MODES[i]
		var label: String=(str(i+1)+"  " if p.show_keys else "")+Gear.TITLES[edition]
		var b: Button=p._btn(label,"gear/"+edition,35+i*tab_width,h-262,tab_width,false,65,T.px(20))
		b.add_theme_color_override("font_color",T.FOCUS if choice==edition else T.SOFT)
		if choice==edition:
			b.draw.connect(func():
				var mid:=Vector2(b.size.x*.5,b.size.y-3)
				b.draw_line(mid-Vector2(28,0),mid+Vector2(28,0),T.PAPER,2,true))
		p.shortcuts[KEY_1+i] = "gear/"+edition
	var first:=split+112
	var second:=w-217
	p._label(Gear.TITLES[current],first,105,150,51,px,T.PAPER if current==choice else T.SOFT)
	if current!=choice:
		p._label("→",(first+second)/2+50,105,42,51,px,T.SOFT)
		p._label(Gear.TITLES[choice],second,105,160,51,px,T.PAPER)
	var left: Array = g.ratings(current)
	var right: Array = g.ratings(choice)
	left.append("有" if current=="night" else "无")
	right.append("有" if choice=="night" else "无")
	var step:=56 if p.large_type else 48
	for i in 5:
		var y := 175+i*step
		var name: String = ["辨调","静音","耐久","共鸣","预警"][i]
		p._label(name,split,y,99,step,px,T.SOFT)
		p._label(str(left[i]),first,y,95,step,px,T.PAPER if current==choice else T.SOFT)
		if current==choice: continue
		var loss: bool = (right[i]<left[i]) if i<4 else current=="night" and choice!="night"
		var value:=str(right[i])
		if loss and i<4: value+="  −%d" % (left[i]-right[i])
		p._label(value,second,y,170,step,px,T.RUST if loss else T.PAPER)
	var cells := GRID.cells(s.inv.info(Gear.TYPES[choice]).shape).size()
	p._label("占 %d 格    包内余 %d 格" % [cells,plan.free],split,196+5*step,w-split-44,56,px,T.PAPER)
	if s.market.orders.has(Gear.OFFER):
		var due: int=s.market.orders[Gear.OFFER].due
		p._label("%s交件"%Relative.when(due,s.day.day),61,h-130,410,52,px,T.SOFT)
		if not plan.trade: p._label("藏家只收旧港纪念",split,h-211,435,50,px,T.RUST)
	elif not s.market.flags.has(Gear.OFFER) and choice=="legacy":
		p._label("接下后 2 天内交件",75,h-170,396,50,px,T.SOFT)
		p._btn("接收藏委托　%d G" % Gear.REWARD,"gear_commit/order",44,h-108,344,false,64,px)
	if plan.error!="":
		p._label(plan.error,split,h-109,w-split-44,65,px,T.SOFT if current==choice else T.RUST)
		return
	var part: String = Gear.PART[choice]
	if part!="":
		p._icon(part,split,h-99,47)
		p._label(s.inv.info(part).name+" ×1",split+62,h-107,182,62,px,T.PAPER)
		p._label("余 %d G"%plan.balance,w-235,h-174,185,54,T.px(20),T.SOFT)
	var action := "拆下饰件" if choice=="base" else "装配　%d G" % plan.cost
	p._btn(action,"gear_commit/"+choice,w-280,h-108,236,true,66,T.px(24))

static func _case(c: Node2D, choice: String, missing: bool) -> void:
	var ink := Color("121719")
	var trim := Color("ae9366") if choice!="night" else Color("80aeb1")
	var band := Color("944132") if choice=="legacy" else Color("426267")
	var center := Vector2(244,231)
	c.draw_set_transform(center,-0.064)
	for i in range(6,0,-1):
		c.draw_rect(Rect2(-142,-85+i*3,284,170),Color("03070958"))
	c.draw_rect(Rect2(-142,-85,284,170),Color("342d26"))
	for border in [0,4,13,19]:
		c.draw_rect(Rect2(-142,-85,284,170).grow(-border),trim if border in [4,19] else ink,false,2.0)
	c.draw_rect(Rect2(-120,-62,240,124),Color("242727"))
	for y in 18:
		var pt := Vector2(-120,-61+y*7)
		c.draw_line(pt,pt+Vector2(239,0),Color("a08c7138"),1.0,true)
	for x in [-130,130]:
		for y in [-74,74]: c.draw_circle(Vector2(x,y),3.1,trim)
	if choice!="base":
		c.draw_rect(Rect2(-139,-25,278,50),band)
		for h in [-19,19]: c.draw_line(Vector2(-139,h),Vector2(139,h),trim,1.3,true)
	c.draw_circle(Vector2.ZERO,69,ink)
	c.draw_circle(Vector2.ZERO,67,trim,false,3,true)
	c.draw_circle(Vector2.ZERO,60,trim,false,1.1,true)
	for i in 36:
		var p := Vector2.UP.rotated(i*TAU/36)
		c.draw_line(p*50,p*(57 if i%3==0 else 53),trim,1.2,true)
	for i in 8:
		var p := Vector2.UP.rotated(i*TAU/8)
		c.draw_colored_polygon(PackedVector2Array([p*45,p.rotated(0.71)*10,Vector2.ZERO]),trim)
		c.draw_colored_polygon(PackedVector2Array([p*45,p.rotated(-0.71)*10,Vector2.ZERO]),trim.darkened(0.48))
	c.draw_circle(Vector2.ZERO,8,band)
	c.draw_circle(Vector2.ZERO,3,trim)
	c.draw_set_transform(Vector2.ZERO,0)
	if missing: c.modulate.a=0.4
