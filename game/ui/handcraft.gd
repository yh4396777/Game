extends RefCounted
## 左侧翻样，右侧留着当次原件。拎起材料或工具都能开工，未落下时原件仍在原处。
const Mat=preload("res://ui/bench_pick.gd")
const Art=preload("res://ui/bench_draw.gd")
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
	var table:Mat=g.panel.card.get_node("BenchPicks")
	table.reopen(view(arg.get_slice(":",2),arg.ends_with(":fine")))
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

const ACTION:={"patch":"裁布贴","gloves":"缝手套","kit":"组装修理包","spare_filter":"封滤芯",
	"flashlight":"焊手电","packaging":"扎包材","lockpick":"弯制锁针"}

static func _sample(b:Button,kind:String,r:Rect2,selected:bool)->void:
	var hot:=b.is_hovered() or b.has_focus()
	var placed:=r
	if hot and not T.reduced: placed.position.y-=4
	Icons.stock(b,kind,placed,Color.WHITE if hot or selected else Color("c3c5c1"))
	if selected or hot:
		var y:=b.size.y-4
		Charcoal.line(b,Vector2(12,y),Vector2(b.size.x-14,y-1),T.PAPER if selected else T.SOFT,1.7)

static func _samples(p,mat:Mat,kind:String,fine:bool,book:bool)->void:
	var nearby:=branch(p.s,kind)
	var sample:=Craft.RECIPES.keys().filter(func(key): return Craft.shown(p.s,key))
	var visible:Array=sample if book else nearby
	if not book:
		var display:CanvasItem
		var area:=Rect2(90,159,325,265)
		if visible.size()==1:
			# 眼前就这一件样品时，大件本身就是键盘落点，不再并排放第二份。
			var focus:=mat.leaf(view(kind,fine),area,"样品，"+p.s.inv.info(kind).name)
			focus.set_meta("custom_focus",true)
			focus.draw.connect(func():
				if focus.has_focus() or focus.is_hovered(): Charcoal.line(focus,Vector2(94,275),Vector2(232,274),T.SOFT,1.6))
			focus.set_meta("entry",true)
			focus.grab_focus()
			display=focus
			area.position=Vector2.ZERO
			visible=[]
		else:
			display=Node2D.new()
			p.card.add_child(display)
		display.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		display.draw.connect(func():Icons.stock(display,kind,area))
		Art.legend(p,p.s.inv.info(kind).name,8,429,493,56,25,T.PAPER,true,HORIZONTAL_ALIGNMENT_CENTER)
		Art.legend(p,Craft.USE[kind],6,482,497,95,20,T.SOFT,false,HORIZONTAL_ALIGNMENT_CENTER)
	for i in visible.size():
		var key:String=visible[i]
		var selected:bool=key==kind
		var left:=roundi(251.-visible.size()*75.)
		var label:String=p.s.inv.info(key).name
		var box:=Rect2(17,162+i*73,470,69) if book else Rect2(left+i*150,579,143,99)
		var b:Button=mat.leaf(view(key,fine),box,label) if selected else p._btn("","desk/"+view(key,fine),box.position.x,box.position.y,box.size.x,false,box.size.y)
		b.accessibility_name=label
		b.set_meta("custom_focus",true)
		b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var rect:=Rect2(12,2,64,61) if book else Rect2(20,0,99,90)
		b.draw.connect(_sample.bind(b,key,rect,selected))
		if selected:
			b.set_meta("entry",true)
			b.set_meta("selected",true)
			b.grab_focus()
		if book:
			Art.legend(p,label,114,162+i*73,284,69,21,T.PAPER)
			var plan:=Craft.quote(p.s,key,fine)
			if plan.missing:
				Art.legend(p,"缺 "+str(plan.missing.size()),380,162+i*73,91,69,19,T.RUST,false,HORIZONTAL_ALIGNMENT_RIGHT)
				b.accessibility_description="缺 %d 样"%plan.missing.size()
		else:
			var note:=Art.legend(p,label,182,684,317,53,19,T.SOFT,false,HORIZONTAL_ALIGNMENT_CENTER)
			note.visible=false
			if not selected:
				b.mouse_entered.connect(note.show)
				b.mouse_exited.connect(note.hide)
				b.focus_entered.connect(note.show)
				b.focus_exited.connect(note.hide)
	if nearby.size()<sample.size() or book:
		var title:="收起样册" if book else "翻看样册"
		mat.leaf(view(kind,fine,not book),Rect2(12,687,165,53),title,title)

static func _missing_piece(p,mat:Mat,plan:Dictionary,part:String,r:Rect2)->void:
	var s=p.s
	var cmd:=""
	var label:String=s.inv.info(part).name
	var detail:=_missing(s,part)
	var image_kind:=part
	var cord:=_cord(s,plan) if part=="cord" else ""
	var another:=mat.picks.has(part) and not Craft.options(s,part).is_empty()
	if another:
		detail="另挑一件"
		cmd="desk/"+p.arg
	elif cord!="":
		label="系缆绳"
		detail="去分料"
		image_kind=Charcoal.study(s.inv.items[cord])
		cmd="desk/sort:0:"+cord
	elif part in plan.held: detail="已留用"
	elif part=="patch":
		cmd="desk/"+view("patch")
		detail="裁布贴"
	elif part=="cloth" and s.bench.bought.get("cloth",0)!=s.day.day and not s.flow.deliveries.any(func(row):return row.kind=="cloth") and Access.desk(s,"stock:0:cloth"):
		cmd="desk/stock:0:cloth"
		detail="旧货行"
	var side:=minf(r.size.y-98.,r.size.x-38.)
	var icon:=Rect2(Vector2(r.get_center().x-side*.5,r.position.y+10.),Vector2.ONE*side)
	if cmd!="":
		var b:Button
		if another:
			var next:=mat.picks.duplicate()
			next.erase(part)
			b=mat.leaf(p.arg,r,"缺"+label+"，"+detail,"",next)
		else: b=p._btn("",cmd,r.position.x,r.position.y,r.size.x,false,r.size.y)
		b.accessibility_name="缺"+label+"，"+detail
		b.set_meta("custom_focus",true)
		b.draw.connect(func():
			if b.is_hovered() or b.has_focus(): Charcoal.line(b,Vector2(8,b.size.y-5),b.size-Vector2(7,4),Mat.BLUE,2.))
		detail+="  ›"
	mat.marks.draw.connect(func():
		Icons.stock(mat.marks,image_kind,icon,Color(1,1,1,1. if cord!="" else .42)))
	mat.note(label,Rect2(r.position.x,r.end.y-87,r.size.x,43),21,Mat.GHOST,HORIZONTAL_ALIGNMENT_CENTER)
	mat.note(detail,Rect2(r.position.x-4,r.end.y-48,r.size.x+8,51),18,Mat.BLUE if cmd!="" else Mat.RUST,HORIZONTAL_ALIGNMENT_CENTER)

static func render(p)->void:
	var s=p.s
	var kind:String=p.arg.get_slice(":",2)
	if not Craft.shown(s,kind): kind=_first(s)
	var fine:bool=p.arg.get_slice(":",3)=="fine"
	var book:bool=p.arg.get_slice(":",1)=="1"
	var choosing:String=p.get_meta("bench_next",{}).get("focus","")
	var picks:=Mat.consume(p)
	var plan:=Craft.quote(s,kind,fine,picks)
	var mat:=Mat.new()
	mat.install(p,Rect2(528,162,838,576),picks)
	_samples(p,mat,kind,fine,book)
	var parts:Array=Craft.RECIPES[kind]
	var result:String=s.inv.info(kind).name if book else ""
	if plan.missing:
		result+="　" if result!="" else ""
		result+="缺 %d 样料"%plan.missing.size()
	else:
		result+="　" if result!="" else ""
		result+="做好后装进背包"
		if plan.cost>0: result+="　材料成本 %d G"%plan.cost
	mat.note(result,Rect2(569,187,752,56),21,Mat.INK,HORIZONTAL_ALIGNMENT_LEFT,true)
	mat.rule(Vector2(560,249),Vector2(1332,249))
	var cols:=mini(2,parts.size())
	var tall:=parts.size()<3
	for i in parts.size():
		var part:String=parts[i]
		var row:=i/2
		var width:=543./cols
		var box:=Rect2(548+(i%2)*width,265+row*199,width-14,363 if tall else 196)
		if part in plan.missing:
			_missing_piece(p,mat,plan,part,box)
			continue
		for id in plan.ids:
			var it:Dictionary=s.inv.items[id]
			if it.kind!=part: continue
			var b:=mat.material(it,box)
			if choosing==part and b.focus_mode!=Control.FOCUS_NONE: b.grab_focus()
			break
	if plan.error!="":
		mat.note(plan.error,Rect2(1098,322,226,229),20,Mat.RUST,HORIZONTAL_ALIGNMENT_CENTER)
	elif not plan.missing:
		var intent:="desk_do/make:%s:%s:%s"%[kind,"fine" if fine else "low",plan.ticket]
		var tool:=mat.tool(intent,Mat.job(kind),ACTION[kind],Rect2(1105,318,220,278))
		tool.accessibility_description="消耗所选原件，做好的"+s.inv.info(kind).name+"放进背包。"
		mat.note("用掉这块布" if kind=="patch" else "用掉所选原件",Rect2(1098,598,233,51),18,Mat.GHOST,HORIZONTAL_ALIGNMENT_CENTER)
		p.card.set_meta("make_ticket",plan.ticket)
		p.card.set_meta("make_snapshot",plan.ids.map(func(id):return s.inv.items[id].duplicate(true)))
	else:
		mat.marks.draw.connect(func():
			Mat.art(mat.marks,Mat.job(kind),Rect2(1115,348,194,194),Color(1,1,1,.24)))
	mat.trace(machine_note(s,plan),Rect2(553,661,786,53))

static func offered(p,param:String)->bool:
	if p.page!="desk" or not p.card or p.card.get_meta("make_ticket","")!=param.get_slice(":",3): return false
	return p._choices.any(func(b): return not b.disabled and b.get_meta("intent","")=="desk_do/"+param)

static func finish(p,param:String,received:Array)->String:
	var picks:Dictionary=p.card.get_meta("bench_picks",{})
	p.card.remove_meta("make_ticket")
	for original in p.card.get_meta("make_snapshot",[]):
		if p.s.inv.items.get(original.id,{})!=original: return "选好的料换过了，再挑一次吧。"
	return Craft.make(p.s,param.get_slice(":",1),param.get_slice(":",2)=="fine",param.get_slice(":",3),received,picks)
