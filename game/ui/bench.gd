extends RefCounted
## One workbench, with the selected object and the consequences side by side.
const T = preload("res://ui/theme.gd")
const L = preload("res://ui/ledger.gd")
const S = preload("res://shop/skills.gd")
const StockText = preload("res://core/stock_text.gd")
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
	for item in s.skills.available(s,S.SALVAGE+S.PARTS+S.GOODS,false,true):
		ids.append(item.id)
	return ids

static func choice(b:Button,selected:bool,row:=false) -> void:
	L.mark(b,selected,row)

static func work_time(day) -> String:
	var end:int=day.hour_after_work()
	if end==day.hour: return "不影响开门" if day.shop=="fresh" else "不影响外出"
	return "%02d:00  →  %02d:00"%[day.hour,end]

static func render(p) -> void:
	var s = p.s
	var a = s.skills
	var arg: String = p.arg
	var tab := arg.get_slice(":",1)
	if not TABS.has(tab): tab = "parts"
	var selected := arg.get_slice(":",2) if arg.count(":")>=2 else ""
	var best := arg.get_slice(":",3)=="best"
	var entries := _names(s,tab)
	var count := maxi(1,ceili(entries.size()/6.0))
	var page := clampi(int(arg.get_slice(":",4)),0,count-1)
	if selected=="" and not entries.is_empty(): selected = entries[page*6]
	L.open(p,"工作台")

	var rank: int = a.rank("assembly")
	if rank>=0: L.label(p,"组装    %s    %d / 5" % [S.RANKS[rank],a.progress.assembly],598,26,365,56,20,T.SOFT)
	var n := 0
	for group in TABS:
		choice(L.button(p,TABS[group],_path(group),43+n*167,100,155,false,58,20),group==tab)
		n+=1
	p._line(168)
	for row in 6:
		var i := page*6+row
		if i>=entries.size(): break
		var key: String = entries[i]
		var kind: String = s.inv.items[key].kind if tab=="strip" else a.output(key)
		var label: String = s.inv.info(kind).name
		if tab=="strip": label=S.Landed.title(s.inv.items[key],label)
		var y := 187+row*73
		if key=="repair": label = "翻新收音机"
		var row_button:=L.button(p,"",_path(tab,key,best,page),43,y,348,false,61,22)
		choice(row_button,key==selected,true)
		row_button.accessibility_name=label
		if tab=="strip": row_button.accessibility_name+="　%d 分"%s.inv.items[key].q
		elif tab=="fit" and a.installed.has(key): row_button.accessibility_name+="　已装"
		L.icon(p,"scrap_radio" if key=="repair" else kind,55,y+3,54)
		L.label(p,label,117,y,183,61,22)
		if tab=="strip": L.label(p,"%d 分" % s.inv.items[key].q,306,y+5,86,48,19,T.SOFT)
		elif tab=="fit":
			if a.installed.has(key): L.label(p,"已装",306,y+5,86,48,19,T.MINT)
		else:
			var req: int = S.RECIPES[key][0]
			if rank>=0 and req>rank and key==selected: L.label(p,S.RANKS[req],306,y+5,86,48,19,T.SOFT)
	p._line(629)
	if rank>=0: L.button(p,"手记","skills/assembly",37,655,128,false,51,21)
	if count>1:
		L.button(p,"‹",_path(tab,"",false,wrapi(page-1,0,count)),179,654,52)
		L.label(p,"%d / %d" % [page+1,count],254,659,100,46,20,T.SOFT)
		L.button(p,"›",_path(tab,"",false,(page+1)%count),331,654,52)
	if entries.is_empty():
		L.label(p,"没有可拆的物件",466,271,488,53,24,T.SOFT)
		return
	if selected not in entries:
		L.label(p,"已拆解",466,271,488,53,24,T.MINT)
		return
	var can_work: bool = s.day.hour<18 and s.day.shop!="open" and not s.away()
	if selected in ["repair","raincoat"]:
		var radio:=selected=="repair"
		var title:="收音机检修" if radio else "裁剪雨衣"
		_heading(p,"scrap_radio" if radio else "umbrella",title,"工时 1 小时")
		if radio:
			L.icon(p,"repair",460,339,65)
			L.label(p,"修理包",554,341,312,60,22)
		else:
			L.paragraph(p,"破伞 ＋ 布料\n或油布 ＋ 布贴 ＋ 棉绳",452,344,568,168,22)
		L.button(p,"手作台" if radio else "排料缝制","desk/rack" if radio else "sew",808,651,213,true)
		return
	var action := {}
	if tab=="strip": action = _strip(p,selected)
	elif tab=="fit": action = _fit(p,selected)
	else: action = _assembly(p,tab,selected,best)
	if action.is_empty(): return
	if rank<0:
		L.button(p,"学习组装","skills/assembly",813,651,218,true)
		return
	if not can_work:
		L.label(p,"白天歇业时可用",689,655,334,54,21,T.SOFT)
		return
	var when:=work_time(s.day)
	var warning:bool=s.day.misses_opening()
	if warning: when += "   错过营业"
	L.label(p,when,409,655,380,56,21,T.RUST if warning else T.SOFT)
	L.button(p,action.label,"skill/"+action.cmd,813,651,218,true)

static func _heading(p, kind: String, label: String, detail: String) -> void:
	L.icon(p,kind,444,180,115)
	L.label(p,label,574,180,462,62,26).add_theme_font_override("font",T.story())
	if detail!="": L.label(p,detail,574,243,465,53,20,T.SOFT)

static func _assembly(p,tab: String,key: String,best: bool) -> Dictionary:
	var s = p.s
	var a = s.skills
	var kind: String = a.output(key)
	var plan: Dictionary = a.preview(s,key,best)
	var detail := "预计 %d 分" % plan.quality if plan.error=="" else str(plan.error)
	if plan.error=="" and plan.cost>0: detail+="     材料 %d G" % plan.cost
	if detail.begins_with("还缺") or not a.knows("assembly"): detail=""
	_heading(p,kind,plan.label,detail)
	var needs: Dictionary = a.inputs(key)
	var y := 302
	for part in needs:
		var have: int = a.available(s,[part]).size()
		var qty: int = needs[part]
		L.icon(p,part,452,y,46)
		L.label(p,s.inv.info(part).name,508,y,183,52,21)
		L.label(p,"× %d" % qty if have>=qty else "缺 %d" % (qty-have),702,y,113,52,22,T.SOFT if have>=qty else T.RUST)
		if have<qty:
			if part in S.RECIPES:
				L.button(p,"制作",_target(part),861,y,151,false,52,20)
			elif part in ["lens","spring","cord","screw"]:
				L.button(p,"拆解",_path("strip"),861,y,151,false,52,20)
		else:
			var chosen := PackedStringArray()
			for id in plan.ids:
				if s.inv.items[id].kind==part: chosen.append("%d" % s.inv.items[id].q)
			if not chosen.is_empty(): L.label(p," / ".join(chosen)+" 分",830,y,206,52,21,T.PAPER)
		y+=58
	if not a.knows("assembly"):
		return {"label":"学习组装","cmd":""}
	if a.rank("assembly")<S.RECIPES[key][0]:
		L.button(p,"练习组装","skills/assembly",777,535,246,true)
	elif plan.error=="":
		if a.preview(s,key,not best).ids!=plan.ids:
			choice(L.button(p,"低成本",_path(tab,key,false),434,547,180,false,51,22),not best)
			choice(L.button(p,"高品质",_path(tab,key,true),643,547,180,false,51,22),best)
		var op := "join:%s:%s:%s" % [key,"best" if best else "low",",".join(plan.ids)]
		return {"label":"翻新" if key=="repair" else "组装","cmd":op}
	return {}

static func _strip(p,id: String) -> Dictionary:
	var s = p.s
	var item: Dictionary = s.inv.items[id]
	var product:=S.Landed.title(item,s.inv.info(item.kind).name)
	_heading(p,item.kind,product,_details(item))
	L.label(p,"拆了就装不回去，只能拿回",449,303,580,42,22,T.RUST)
	var y := 376
	for good in s.skills.returns(s,id):
		L.icon(p,good.kind,453,y,60)
		L.label(p,s.inv.info(good.kind).name,536,y+5,225,48,23)
		L.label(p,"%d 分" % good.q,841,y+5,157,48,22,T.PAPER)
		y+=85
	return {"label":"拆解","cmd":"strip:"+id}

static func _details(item:Dictionary)->String:
	var source:=StockText.source(item.origin)
	var detail:="%d 分"%item.q
	if item.get("cost",0): detail+="　%d G"%item.cost
	if not source.is_empty(): detail+="　"+source
	return detail

static func _fit(p,kind: String) -> Dictionary:
	var s = p.s
	var a = s.skills
	_heading(p,kind,s.inv.info(kind).name,"开店前听听客人缺什么货" if kind=="chime" else S.FITTINGS[kind])
	if a.installed.has(kind):
		if kind=="chime":
			var forecast: String = s.industry.forecast(s)
			if forecast!="": L.paragraph(p,forecast,448,370,581,211,22,T.MINT)
		return {}
	var goods: Array = a.available(s,[kind])
	if goods.is_empty():
		L.button(p,"制作"+s.inv.info(kind).name,_target(kind),464,393,314,true)
		return {}
	var item: Dictionary = goods[0]
	L.label(p,_details(item),446,359,569,55,21,T.PAPER)
	L.label(p,"安装后不可取回",446,423,569,55,22,T.RUST)
	return {"label":"安装","cmd":"fit:"+item.id}
