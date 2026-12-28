extends RefCounted
## 只在原背包菜单里展开，沿用其键鼠焦点、取消和中断规则。
const Gear=preload("res://pack/field_gear.gd")
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const WIDTH:=690.

static func active(menu:Array) -> bool:
	return not menu.is_empty() and menu[0][0].begins_with("fit/")

static func open(p,it:Dictionary) -> void:
	p._menu.clear()
	if not Gear.Mods.available(p._session,it): return
	for key in Gear.Mods.OPTIONS[it.kind]:
		var quote:=Gear.Mods.offer(p._session,it,key)
		if not quote.is_empty(): p._menu.append(["fit/"+key,quote.label,quote])
	p._menu.append(["return","返回"])
	p._menu_origin=Vector2((1600.-WIDTH)*.5,496.)
	p._pointer=p._menu_origin+Vector2(50.,24.)

static func draw(p) -> void:
	var item:Dictionary=p._inv.items.get(p._target,{})
	if item.is_empty(): return
	var pos:Vector2=p._menu_origin
	var size:=Vector2(WIDTH+48.,252.+p._menu.size()*48.)
	p.draw_rect(Rect2(0,0,1600,900),Color(.02,.04,.04,.63))
	T.carbon(p,Rect2(pos-Vector2(24.,228.),size),1.)
	var active_row:=clampi(floori((p._pointer.y-pos.y)/48.),0,p._menu.size()-2)
	var q:Dictionary=p._menu[active_row][2]
	var part:Dictionary=Gear.Mods.PARTS[q.key]
	Icons.draw_item(p,item.kind,Rect2(pos+Vector2(6,-206),Vector2(158,158)))
	var x:=pos.x+191.
	var y:=pos.y-165.
	p._text(x,y,p._inv.info(item.kind).name,26,T.PAPER,290)
	p._text(x+288,y,"耐久 %d/%d"%[Gear.left(item),Gear.LIMIT[item.kind]],18,T.SOFT,202,HORIZONTAL_ALIGNMENT_RIGHT)
	var current:String="原装" if item.tune=="" else Gear.Mods.PARTS[item.tune].name
	p._text(x,y+44.,current+"   →   "+part.name,21,T.FOCUS,460)
	p._text(x,y+100.,"消耗包内",18,T.SOFT,115)
	for index in part.need.size():
		var kind:String=part.need[index]
		var name:=Gear.Mods.material_name(p._inv,kind)
		var anchor:=Vector2(x+113+index*181,y+93.)
		Icons.draw_item(p,kind,Rect2(anchor-Vector2(0,26),Vector2(52,52)))
		p._text(anchor.x+58,anchor.y+8,name,18,T.RUST if name in q.lack else T.PAPER,118)
	p.draw_line(pos-Vector2(0,16),pos+Vector2(WIDTH,-16),Color(T.SOFT,.3))
	for i in p._menu.size():
		var row:=Rect2(pos+Vector2(0,i*48),Vector2(WIDTH,48))
		var hot:=row.has_point(p._pointer)
		if hot:
			p.draw_rect(row,Color(T.FOCUS,.06))
			T.pointer(p,row.position+Vector2(10,24),T.FOCUS,3.8)
		var tone:Color=T.FOCUS if hot else T.PAPER
		var baseline:=row.position.y+24+T.px(19)*.35
		if i==p._menu.size()-1:
			p._text(pos.x+24,baseline,"返回",19,tone,140)
			if item.tune!="": p._text(pos.x+282,baseline,"换下的旧件不返还",17,T.SOFT,395,HORIZONTAL_ALIGNMENT_RIGHT)
			continue
		var quote:Dictionary=p._menu[i][2]
		var spec:Dictionary=Gear.Mods.PARTS[quote.key]
		p._text(pos.x+24,baseline,spec.name,19,tone,124)
		p._text(pos.x+154,baseline,spec.effect,19,tone,290)
		var action:String="装上" if quote.lack=="" else "缺"+quote.lack
		p._text(pos.x+447,baseline,action,18,tone if quote.lack=="" else T.RUST,230,HORIZONTAL_ALIGNMENT_RIGHT)
