extends RefCounted
## 左边选成品，右边核对这一次会裁掉哪块料。只在确认时转移实物。
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Craft=preload("res://shop/handcraft.gd")
const Charcoal=preload("res://ui/charcoal.gd")
const Icons=preload("res://ui/icons.gd")
const Goods=preload("res://shop/landed_goods.gd")
const Access=preload("res://ui/business_access.gd")
const Catalog=preload("res://shop/facility_catalog.gd")
const Advice=preload("res://shop/transfer_advice.gd")
const MACHINES:={
	"kit":{"line":"kits","part":"screw","caption":"分拣台另加一份螺丝，隔夜每批 %d 包"},
	"packaging":{"line":"wraps","part":"wood","caption":"木工台另加一块木板，隔夜每批 %d 份"},
}

static func view(kind:String,fine:=false,book:=false)->String:
	return ("make:1:" if book else "make:0:")+kind+(":fine" if fine else "")

# 默认摊开正在做的这一页和能顺手接上的活。样册只改变查阅范围，不能代替配方的发现条件。
static func branch(s,kind:String)->Array:
	var keys:=[kind]
	if kind in ["gloves","patch","packaging"]:
		if kind=="gloves": keys.push_front("patch")
		elif kind=="patch" and (s.inv.count_kind("cord") or s.inv.count_kind("patch") or s.inv.count_kind("gloves")):
			keys.append("gloves")
		if kind=="patch" and s.inv.count_kind("cord"): keys.append("packaging")
		if kind=="packaging": keys.push_front("patch")
	elif kind=="kit" and (s.inv.count_kind("cell") or s.inv.count_kind("lens") or s.inv.count_kind("tin")):
		keys.append("flashlight")
	elif kind=="flashlight" and s.inv.count_kind("screw"):
		keys.push_front("kit")
	return keys.filter(func(key): return Craft.shown(s,key))

static func close_book(g)->bool:
	var arg:String=g.panel.arg
	if not arg.begins_with("make:1:"): return false
	g.show_page("desk",view(arg.get_slice(":",2),arg.ends_with(":fine")))
	return true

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

# 货和包内共用同一幅画、同一层接触影。纸面只用来写字，缺料仍保留轮廓。
static func _sample(p,kind:String,cx:int,cy:int,side:int,missing:=false)->void:
	var n:=Node2D.new()
	p.card.add_child(n)
	n.position=Vector2(L.col(p,cx),cy)
	n.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.draw.connect(func():
		var area:=Rect2(Vector2.ONE*(-side*.5),Vector2.ONE*side)
		Icons.stock(n,kind,area,Color(1,1,1,.52 if missing else 1.)))

static func _product(p,kind:String,book:=false)->void:
	var y:=180
	if not book: _sample(p,kind,234,277,232)
	L.label(p,p.s.inv.info(kind).name,483,y,238,54,26).add_theme_font_override("font",T.story())
	L.label(p,Craft.USE[kind],483,y+54,576,48,22,T.SOFT)
	var a:=Vector2(L.col(p,483),y+121)
	var b:=Vector2(L.col(p,1050),y+121)
	p.card.draw.connect(Charcoal.line.bind(p.card,a,b,Color(T.SHEET,.46)))

static func _action(p,title:String,cmd:String)->Button:
	var b:=L.button(p,title,cmd,777,650,273,true,60)
	b.add_theme_font_override("font",T.story())
	b.add_theme_color_override("font_focus_color",T.GOLD)
	return b

static func invite(p)->void:
	var kind:=_first(p.s)
	_product(p,kind)
	_materials(p,Craft.quote(p.s,kind),311,true)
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

static func _cord(s,plan:Dictionary)->String:
	if "cord" not in plan.missing or not Access.desk(s,"sort"): return ""
	for item in Goods.stock(s):
		if Goods.special_cord(item): return item.id
	return ""

static func _materials(p,plan:Dictionary,y:int,preview:=false)->void:
	var s=p.s
	var cord:=_cord(s,plan)
	for part in Craft.RECIPES[plan.kind]:
		if part=="cord" and cord!="":
			_sample(p,Charcoal.study(s.inv.items[cord]),513,y+30,53)
			L.label(p,"系缆绳",557,y,148,60,22,T.PAPER)
			L.button(p,"引船桩 · 查看分料","desk/sort:0:"+cord,749,y,302,false,59,19)
			y+=60
			continue
		var missing:bool=part in plan.missing
		_sample(p,part,513,y+30,53,missing)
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
	var height:=61 if p.s.skills.knows("pick") else 70
	var b:=L.button(p,"","desk/"+view(key,fine),38,y,395,false,height)
	var pending:=_cord(p.s,plan)!=""
	var absent:int=plan.missing.size()-int(pending)
	b.accessibility_name=name+("　系缆绳待分料" if pending else "")
	if absent: b.accessibility_name+="　缺 %d 样"%absent
	elif not pending: b.accessibility_name+="　料齐"
	b.set_meta("selected",selected)
	b.set_meta("custom_focus",true)
	if selected: b.set_meta("entry",true)
	var x:=L.col(p,79)
	b.draw.connect(func():
		if selected:
			Charcoal.line(b,Vector2(2,8),Vector2(0,61),T.PAPER,3.)
			Charcoal.line(b,Vector2(6,20),Vector2(4,55),Color(T.SHEET,.7))
		Icons.stock(b,key,Rect2(L.col(p,40)-26,(height-52)*.5,52,52))
		if b.has_focus():
			Charcoal.line(b,Vector2(x,b.size.y-4),Vector2(x+44,b.size.y-4),T.PAPER,2.))
	L.label(p,name,117,y,185,height,22,T.FOCUS if selected else T.PAPER)
	var count:="待分料" if pending else "%d / %d"%[plan.ids.size(),Craft.RECIPES[key].size()]
	L.right(p,count,303,y,110,height,19,T.SOFT if plan.missing else T.PAPER)

# 只比较手边这份料能投进的空机。每批用料按实际配方核对，不把并行数算进一批。
static func machine_note(s,plan:Dictionary)->String:
	if plan.kind not in MACHINES or plan.error!="" or plan.missing: return ""
	var row:Dictionary=MACHINES[plan.kind]
	if plan.ids.any(func(id):return s.inv.items[id].loc!="bag"): return ""
	var f=s.facilities
	var yields:={}
	for id in f.units:
		var unit:Dictionary=f.units[id]
		if unit.level<0 or unit.batch or f.production.links.has(id): continue
		if not Catalog.can_produce(unit.plan,row.line,unit.tier): continue
		var spec:=Catalog.machine_recipe(unit,row.line)
		if spec.days!=1: continue
		for piece in s.inv.list_at("bag"):
			if piece.kind!=row.part or piece.id in plan.ids or not Craft._free(s,piece): continue
			var input:Array=plan.ids+[piece.id]
			if f.check(s,spec.need,input,false)!="" or not Advice.gaps(s,input).is_empty(): continue
			yields[spec.out[plan.kind]]=true
			break
	if not yields: return ""
	var counts:=yields.keys()
	if counts.size()>1:
		return row.caption%counts.min()+"，带簧 %d 包"%counts.max()
	return row.caption%counts[0]

static func render(p)->void:
	var s=p.s
	var kind:String=p.arg.get_slice(":",2)
	if not Craft.shown(s,kind): kind=_first(s)
	var fine:bool=p.arg.get_slice(":",3)=="fine"
	var plan:=Craft.quote(s,kind,fine)
	var nearby:=branch(s,kind)
	var sample:=Craft.RECIPES.keys().filter(func(key): return Craft.shown(s,key))
	var book:bool=p.arg.get_slice(":",1)=="1"
	var visible:Array=sample if book else nearby
	var spacing:=63 if s.skills.knows("pick") else 73
	# 翻开样册才用整列查找。合上后把当前成品留在窗下，右侧的用料和操作不挪位。
	var first:=184 if book else 409
	for i in visible.size():
		var key:String=visible[i]
		_recipe(p,plan if key==kind else Craft.quote(s,key),fine,first+i*spacing,key==kind)
	if nearby.size()<sample.size() or book:
		L.button(p,"收起样册" if book else "翻看样册","desk/"+view(kind,fine,not book),868,180,182,false,54)
	_product(p,kind,book)
	_materials(p,plan,311)
	var alternative:=machine_note(s,plan)
	if alternative!="": L.label(p,alternative,483,316+60*plan.ids.size(),567,55,19,T.SOFT)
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
			_action(p,"看旧货行的布","desk/stock:0:cloth")
	else:
		p._line(633)
		var intent:="desk_do/make:%s:%s:%s"%[kind,"fine" if fine else "low",plan.ticket]
		var result:="成品品质 %d"%plan.quality
		if plan.cost>0: result+="　材料成本 %d G"%plan.cost
		var extra:int=s.flow.counter_book.craft_pay(s,plan.ids)
		if extra: result+="　主柜散客 +%d G"%extra
		L.label(p,result,49,651,710,57,22,T.PAPER)
		_action(p,"制作并装入背包",intent)

static func offered(p,param:String)->bool:
	if p.page!="desk" or p.arg.get_slice(":",0)!="make": return false
	return p._choices.any(func(b): return not b.disabled and b.get_meta("intent","")=="desk_do/"+param)
