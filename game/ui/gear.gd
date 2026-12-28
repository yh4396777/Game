extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## 旧港纪念匣。变化都在同一物件上预览，确认时重新检查库存。
const T = preload("res://ui/theme.gd")
const Gear = preload("res://raid/gear.gd")
const GRID = preload("res://pack/grid.gd")
const Studies=preload("res://ui/workbench_studies.gd")
const Charcoal=preload("res://ui/charcoal.gd")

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
	sketch.position=Vector2(w*.25+15,h*.38)
	sketch.scale=Vector2.ONE*(1.56 if p.large_type else 1.32)
	sketch.rotation=-.034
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
				Charcoal.line(b,mid-Vector2(28,0),mid+Vector2(28,0),T.PAPER,2.))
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
	var part:String=Gear.PART[choice]
	if item.has("inlay"):
		_part(p,item.inlay.kind,split,h-(159 if part!="" else 99),false)
	if part!="":
		_part(p,part,split,h-99,true)
		p._label("付后余 %d G"%plan.balance,w-258,h-166,234,54,T.px(20),T.SOFT)
	var action := "拆下饰件" if choice=="base" else "装配　%d G" % plan.cost
	p._btn(action,"gear_commit/"+choice,w-280,h-108,236,true,66,T.px(24))

static func _part(p,kind:String,x:int,y:int,installing:bool)->void:
	var sheet:=Rect2(x,y,49,49)
	var card:Control=p.card
	card.draw.connect(func():
		Charcoal.slot(card,sheet,installing)
		Charcoal.item(card,kind,sheet.grow(-5)))
	var verb:="装入" if installing else "取回"
	p._label(verb+p.s.inv.info(kind).name+" ×1",x+62,y-7,card.size.x-x-350,62,T.px(22),T.PAPER)

static func _case(c:Node2D,choice:String,missing:bool) -> void:
	var body:=Rect2(-164,-113,328,226)
	var kind:String=Gear.TYPES[choice]
	T.carbon(c,body.grow(12),.74)
	Charcoal.paper(c,body,Color("9ca5a6"))
	Charcoal.grain(c,body,Charcoal.rarity(kind),Color(Charcoal.INK,.18))
	# 留住原画的封蜡、航灯和罗盘。缺件时仅留下淡印。
	var area:=body.grow(-12)
	Studies.draw(c,kind,Rect2(area.position+Vector2(-3,5),area.size),Color(.10,.08,.05,.50))
	Studies.draw(c,kind,area,Color(.91,.96,1.))
	Charcoal.line(c,Vector2(-158,103),Vector2(157,103),Color(Charcoal.INK,.62))
	if missing: c.modulate.a=.40
