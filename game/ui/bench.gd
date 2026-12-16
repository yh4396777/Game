extends RefCounted
## One workbench, with the selected object and the consequences side by side.
const T = preload("res://ui/theme.gd")
const S = preload("res://shop/skills.gd")
const TABS := {"parts":"零件","shop":"日用","trip":"出行","case":"收藏","strip":"拆解","fit":"安装"}
const LISTS := {"parts": S.PARTS, "shop":["repair","receiver","lamp","flask","chime","echo"],
	"trip":["flashlight","satchel","raincoat","lantern","compass","travel_set"], "case":["musicbox","sailboat","glass_ship"]}

static func _path(tab: String, key := "", best := false, page := 0) -> String:
	return "skills/bench:%s:%s:%s:%d" % [tab,key,"best" if best else "low",page]

static func _target(key: String) -> String:
	for tab in LISTS:
		if key in LISTS[tab]: return _path(tab,key)
	return _path("strip")

static func _names(s,tab: String) -> Array:
	if LISTS.has(tab): return LISTS[tab]
	if tab=="fit": return S.FITTINGS.keys()
	var ids := []
	for item in s.skills.available(s,S.SALVAGE+S.PARTS+S.GOODS):
		ids.append(item.id)
	return ids

static func _paint(card: Control,dark: bool) -> void:
	T.carbon(card,Rect2(Vector2.ZERO,card.size).grow(15),0.98 if dark else 0.93)
	card.draw_line(Vector2(399,192),Vector2(399,609),T.RULE)

static func choice(b: Button, selected: bool, row := false) -> void:
	# The current page and item are persistent states. Reserve the action
	# pointer for the operation that will change inventory or spend time.
	b.add_theme_color_override("font_color",T.PAPER if selected else T.SOFT)
	if selected:
		var mark := T.box(Color("ffffff0c") if row else Color.TRANSPARENT,T.PAPER,0,0)
		if row: mark.border_width_left=3
		else: mark.border_width_bottom=2
		b.add_theme_stylebox_override("normal",mark)

static func render(p) -> void:
	var s = p.s
	var a = s.skills
	var arg: String = p.arg
	var tab := arg.get_slice(":",1)
	if not TABS.has(tab): tab = "parts"
	var selected := arg.get_slice(":",2)
	var best := arg.get_slice(":",3)=="best"
	var entries := _names(s,tab)
	var count := maxi(1,ceili(entries.size()/6.0))
	var page := clampi(int(arg.get_slice(":",4)),0,count-1)
	if selected=="" and not entries.is_empty(): selected = entries[page*6]
	p._card("工作台",1080,742)
	p._btn("手作台","desk/rack",244,28,169,true,54,24)
	p._btn("排料缝制","sew",427,28,180,false,54,23)
	p.card.draw.connect(_paint.bind(p.card,p.deep_ink))
	var rank: int = a.rank("assembly")
	if rank>=0: p._label("组装    %s    %d / 5" % [S.RANKS[rank],a.progress.assembly],694,35,284,40,22,T.SOFT)
	var n := 0
	for group in TABS:
		choice(p._btn(TABS[group],_path(group),43+n*167,111,155,false,48),group==tab)
		n+=1
	p._line(168)
	for row in 6:
		var i := page*6+row
		if i>=entries.size(): break
		var key: String = entries[i]
		var kind: String = s.inv.items[key].kind if tab=="strip" else a.output(key)
		var label: String = s.inv.info(kind).name
		var y := 187+row*73
		if key=="repair": label = "翻新收音机"
		p._icon("scrap_radio" if key=="repair" else kind,55,y,54)
		choice(p._btn(label,_path(tab,key,best,page),117,y,183,false,55,23),key==selected,true)
		if tab=="strip": p._label("%d 分" % s.inv.items[key].q,310,y+5,90,44,19,T.SOFT)
		elif tab=="fit":
			if a.installed.has(key): p._label("已装",310,y+5,90,44,19,T.MINT)
		else:
			var req: int = S.RECIPES[key][0]
			if req>rank: p._label(S.RANKS[req],310,y+5,90,44,19,T.SOFT)
	p._line(629)
	p._btn("手记","skills/assembly",37,655,128,false,51,21)
	if count>1:
		p._btn("‹",_path(tab,"",false,wrapi(page-1,0,count)),179,654,52)
		p._label("%d / %d" % [page+1,count],254,659,100,46,20,T.SOFT)
		p._btn("›",_path(tab,"",false,(page+1)%count),331,654,52)
	if entries.is_empty():
		p._label("没有可拆的物件",466,271,488,53,24,T.SOFT)
		return
	if selected not in entries:
		p._label("已拆解",466,271,488,53,24,T.MINT)
		return
	var can_work: bool = s.day.hour<18 and s.day.shop!="open" and not s.away()
	if selected in ["repair","raincoat"]:
		var radio:=selected=="repair"
		var title:="收音机检修" if radio else "裁剪雨衣"
		_heading(p,"scrap_radio" if radio else "umbrella",title,"工时 1 小时")
		p._paragraph("把旧机放到灯下，试听、查验。\n修理包能补好取下来的故障件。" if radio else "破伞和布料，或油布、布贴和棉绳。\n沿破口排纸样，留足缝边。",457,346,510,168)
		p._btn("手作台" if radio else "排料缝制","desk/rack" if radio else "sew",808,651,213,true)
		return
	var action := {}
	if tab=="strip": action = _strip(p,selected)
	elif tab=="fit": action = _fit(p,selected)
	else: action = _assembly(p,tab,selected,best)
	if action.is_empty(): return
	if rank<0:
		p._btn("学习组装","skills/assembly",813,651,218,true)
		return
	if not can_work:
		p._label("白天歇业时可用",689,655,334,54,21,T.SOFT)
		return
	var when := "%02d:00  →  %02d:00" % [s.day.hour,s.day.hour+1]
	var warning: bool = s.day.hour==11 and s.day.shop=="fresh"
	if warning: when += "   错过营业"
	p._label(when,441,655,349,51,21,T.RUST if warning else T.SOFT)
	p._btn(action.label,"skill/"+action.cmd,813,651,218,true)

static func _heading(p, kind: String, label: String, detail: String) -> void:
	p._icon(kind,444,180,115)
	p._label(label,574,195,435,52,29).add_theme_font_override("font",T.story())
	if detail!="": p._label(detail,574,242,441,45,22,T.SOFT)

static func _assembly(p,tab: String,key: String,best: bool) -> Dictionary:
	var s = p.s
	var a = s.skills
	var kind: String = a.output(key)
	var plan: Dictionary = a.preview(s,key,best)
	var detail := "%d 分" % plan.quality if plan.error=="" else str(plan.error)
	if plan.error=="" and plan.cost>0: detail+="     材料 %d G" % plan.cost
	if detail.begins_with("还缺"): detail=""
	_heading(p,kind,plan.label,detail)
	var needs: Dictionary = a.inputs(key)
	var y := 302
	for part in needs:
		var have: int = a.available(s,[part]).size()
		var qty: int = needs[part]
		p._icon(part,452,y,46)
		p._label(s.inv.info(part).name,516,y,166,46,22)
		p._label("× %d" % qty if have>=qty else "缺 %d" % (qty-have),702,y,113,46,22,T.SOFT if have>=qty else T.RUST)
		if have<qty:
			if part in S.RECIPES:
				p._btn("制作",_target(part),861,y,151,false,46,20)
			elif part in ["lens","spring","cord","screw"]:
				p._btn("拆解",_path("strip"),861,y,151,false,46,20)
		else:
			var chosen := PackedStringArray()
			for id in plan.ids:
				if s.inv.items[id].kind==part: chosen.append("%d" % s.inv.items[id].q)
			if not chosen.is_empty(): p._label(" / ".join(chosen)+" 分",875,y,159,45,22,T.PAPER)
		y+=58
	if not a.knows("assembly"):
		return {"label":"学习组装","cmd":""}
	if a.rank("assembly")<S.RECIPES[key][0]:
		p._btn("练习组装","skills/assembly",777,535,246,true)
	elif plan.error=="":
		if a.preview(s,key,not best).ids!=plan.ids:
			choice(p._btn("低成本",_path(tab,key,false),434,547,180,false,51,22),not best)
			choice(p._btn("高品质",_path(tab,key,true),643,547,180,false,51,22),best)
		var op := "join:%s:%s:%s" % [key,"best" if best else "low",",".join(plan.ids)]
		return {"label":"翻新" if key=="repair" else "组装","cmd":op}
	return {}

static func _strip(p,id: String) -> Dictionary:
	var s = p.s
	var item: Dictionary = s.inv.items[id]
	var product: String = s.inv.info(item.kind).name
	_heading(p,item.kind,product,"%d 分    %s" % [item.q,item.origin])
	p._label("拆解后只收回",449,303,580,42,22,T.RUST)
	var y := 376
	for good in s.skills.returns(s,id):
		p._icon(good.kind,453,y,60)
		p._label(s.inv.info(good.kind).name,536,y+5,225,48,23)
		p._label("%d 分" % good.q,841,y+5,157,48,22,T.PAPER)
		y+=85
	return {"label":"拆解","cmd":"strip:"+id}

static func _fit(p,kind: String) -> Dictionary:
	var s = p.s
	var a = s.skills
	_heading(p,kind,s.inv.info(kind).name,S.FITTINGS[kind])
	if a.installed.has(kind):
		if kind=="chime":
			var forecast: String = s.industry.forecast(s)
			if forecast!="": p._label(forecast,448,384,555,49,23,T.MINT)
		return {}
	var goods: Array = a.available(s,[kind])
	if goods.is_empty():
		p._btn("制作"+s.inv.info(kind).name,_target(kind),464,393,314,true)
		return {}
	var item: Dictionary = goods[0]
	p._label("%s    %d 分    安装后不可取回" % [item.origin,item.q],446,393,569,44,21,T.SOFT)
	return {"label":"安装","cmd":"fit:"+item.id}
