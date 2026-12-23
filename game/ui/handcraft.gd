extends RefCounted
## 左边选成品，右边核对这一次会裁掉哪块料。只在确认时转移实物。
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Craft=preload("res://shop/handcraft.gd")

static func view(kind:String,fine:=false)->String:
	return "make:0:"+kind+(":fine" if fine else "")

static func _first(s)->String:
	var pick:="patch"
	var learned:=Craft.discovered(s)
	if learned!="" and not s.bench.handmade: return learned
	var score:=-1.
	for kind in Craft.RECIPES:
		if not Craft.shown(s,kind): continue
		var n:int=Craft.RECIPES[kind].size()
		var plan:=Craft.quote(s,kind)
		if kind=="spare_filter" and not plan.missing: return kind
		var progress:=1.-float(plan.missing.size())/n
		if progress>score:
			pick=kind
			score=progress
	return pick

static func _product(p,kind:String,y:int)->void:
	L.icon(p,kind,484,y,104)
	L.label(p,p.s.inv.info(kind).name,609,y,450,54,26).add_theme_font_override("font",T.story())
	L.label(p,Craft.USE[kind],609,y+54,450,48,22,T.SOFT)
	var rule:=ColorRect.new()
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rule.position=Vector2(L.col(p,483),y+121)
	rule.size=Vector2(L.col(p,567),1)
	rule.color=T.RULE
	p.card.add_child(rule)

static func _action(p,title:String,cmd:String)->Button:
	var b:=L.button(p,title,cmd,777,650,273,true,60)
	b.add_theme_font_override("font",T.story())
	b.add_theme_color_override("font_focus_color",T.GOLD)
	return b

static func invite(p)->void:
	var kind:=_first(p.s)
	var y:int=213+(4-Craft.RECIPES[kind].size())*15
	_product(p,kind,y)
	_materials(p,Craft.quote(p.s,kind),y+136,true)
	_action(p,"查看用料","desk/"+view(kind)).set_meta("entry",true)

static func _where(inv,loc:String)->String:
	if inv.is_bin(loc): return inv.bin_name(loc)
	return {"bag":"背包","store":"仓库","shelf":"主陈列柜"}.get(loc,"库存")

static func _missing(s,part:String)->String:
	for row in s.flow.deliveries:
		if row.kind==part: return "一楼配送箱" if row.eta<=s.day.day else "已订，等货到"
	# 只回想已经摸过的箱子。不预报下一趟一定有货。
	for source in {
		"filter":[["tank","公寓水箱"]],
		"cloth":[["closet","旧衣柜"],["manifest","旧磅房"]],
		"cord":[["closet","公寓衣柜"],["galley","轮渡配餐台"],["shipment","南堤补给箱"]],
		"screw":[["tools","公寓工具箱"],["unload","南堤卸货区"]],
		"wire":[["tools","公寓工具箱"],["circuit","拆机台"]],
		"tin":[["locker","公寓铁柜"],["unload","南堤卸货区"]],
		"cell":[["cold","轮渡冷藏室"],["shipment","南堤补给箱"]],
		"lens":[["shore","潮滩货箱"],["circuit","拆机台"]]
	}.get(part,[]):
		if s.harbor.searched.has(source[0]): return "去%s找找"%source[1]
	return "缺 1 件"

static func _materials(p,plan:Dictionary,y:int,preview:=false)->void:
	var s=p.s
	for part in Craft.RECIPES[plan.kind]:
		var missing:bool=part in plan.missing
		L.icon(p,part,488,y+6,48)
		L.label(p,s.inv.info(part).name,557,y,148,60,22,T.PAPER)
		if part in plan.held:
			L.right(p,"已留用",729,y,316,60,19,T.RUST)
		elif preview:
			L.right(p,"0 / 1" if missing else "1 / 1",729,y,316,60,22,T.RUST if missing else T.SOFT)
		elif missing:
			L.right(p,_missing(s,part),729,y,316,60,19,T.RUST)
		else:
			for id in plan.ids:
				var item:Dictionary=s.inv.items[id]
				if item.kind!=part: continue
				L.right(p,"%s　品质 %d"%[_where(s.inv,item.loc),item.q],710,y,335,60,19,T.SOFT)
				break
		y+=60

static func _recipe(p,plan:Dictionary,fine:bool,y:int,selected:bool)->void:
	var key:String=plan.kind
	var name:String=p.s.inv.info(key).name
	var b:=L.button(p,"","desk/"+view(key,fine),38,y,395,false,70)
	b.accessibility_name=name+("　缺 %d 样"%plan.missing.size() if plan.missing else "　料齐")
	b.set_meta("selected",selected)
	b.set_meta("custom_focus",true)
	if selected: b.set_meta("entry",true)
	var x:=L.col(p,79)
	b.draw.connect(func():
		if selected: b.draw_rect(Rect2(Vector2.ZERO,b.size),Color(T.GOLD,.06))
		if b.has_focus():
			b.draw_line(Vector2(x,b.size.y-4),Vector2(x+44,b.size.y-4),T.GOLD,2.))
	L.icon(p,key,52,y+10,50)
	L.label(p,name,117,y,185,70,22,T.GOLD if selected else T.PAPER)
	L.right(p,"%d / %d"%[plan.ids.size(),Craft.RECIPES[key].size()],303,y,110,70,19,T.SOFT if plan.missing else T.GOLD)

static func render(p)->void:
	var s=p.s
	var kind:String=p.arg.get_slice(":",2)
	if not Craft.shown(s,kind): kind=_first(s)
	var fine:bool=p.arg.get_slice(":",3)=="fine"
	var plan:=Craft.quote(s,kind,fine)
	var index:=0
	for key in Craft.RECIPES:
		if not Craft.shown(s,key): continue
		_recipe(p,plan if key==kind else Craft.quote(s,key),fine,184+index*73,key==kind)
		index+=1
	_product(p,kind,180)
	_materials(p,plan,311)
	if kind=="kit" and s.facilities.known.has("reclaim"): L.label(p,"分拣台多用一份螺丝，隔夜做两包",483,496,567,55,19,T.SOFT)
	if kind=="packaging" and s.facilities.known.has("mill"): L.label(p,"木工台多用一块木板，隔夜做三份",483,436,567,55,19,T.SOFT)
	if Craft.quote(s,kind,not fine).ids!=plan.ids:
		L.mark(L.button(p,"留好料","desk/"+view(kind),483,560,163,false,51,19),not fine)
		L.mark(L.button(p,"用好料","desk/"+view(kind,true),662,560,163,false,51,19),fine)
	if plan.error!="":
		p._line(633)
		L.right(p,plan.error,441,654,605,53,22,T.RUST)
	elif plan.missing:
		if "patch" in plan.missing and "patch" not in plan.held:
			p._line(633)
			_action(p,"查看布贴用料","desk/"+view("patch",fine))
		elif "cloth" in plan.missing and "cloth" not in plan.held and s.bench.bought.get("cloth",0)!=s.day.day and not s.flow.deliveries.any(func(row):return row.kind=="cloth"):
			p._line(633)
			_action(p,"去旧货行看布","desk/stock:0:cloth")
	else:
		p._line(633)
		var intent:="desk_do/make:%s:%s:%s"%[kind,"fine" if fine else "low",plan.ticket]
		var result:="成品品质 %d"%plan.quality
		if plan.cost>0: result+="　材料成本 %d G"%plan.cost
		L.label(p,result,49,651,710,57,22,T.PAPER)
		_action(p,"制作并装入背包",intent)

static func offered(p,param:String)->bool:
	if p.page!="desk" or p.arg.get_slice(":",0)!="make": return false
	return p._choices.any(func(b): return not b.disabled and b.get_meta("intent","")=="desk_do/"+param)
