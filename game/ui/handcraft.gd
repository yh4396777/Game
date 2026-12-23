extends RefCounted
## 左边选成品，右边核对这一次会裁掉哪块料。只在确认时转移实物。
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Craft=preload("res://shop/handcraft.gd")

static func view(kind:String,fine:=false)->String:
	return "make:0:"+kind+(":fine" if fine else "")

static func _first(s)->String:
	var pick:="patch"
	var score:=-1.
	for kind in Craft.RECIPES:
		var n:int=Craft.RECIPES[kind].size()
		var plan:=Craft.quote(s,kind)
		var progress:=1.-float(plan.missing.size())/n
		if progress>score:
			pick=kind
			score=progress
	return pick

static func invite(p)->void:
	var s=p.s
	var kind:=_first(s)
	var plan:=Craft.quote(s,kind)
	var name:String=s.inv.info(kind).name
	L.icon(p,kind,496,245,123)
	L.label(p,name,642,249,401,53,26).add_theme_font_override("font",T.story())
	var note:="材料齐了，可以做一件。"
	if plan.missing: note="还缺"+"、".join(plan.missing.map(func(k):return s.inv.info(k).name))+"。"
	L.paragraph(p,note,642,309,400,91,21,T.SOFT)
	L.paragraph(p,Craft.USE[kind],496,408,530,130,22)
	L.button(p,"做小件" if not plan.missing else "看小件用料","desk/"+view(kind),775,652,273,true).set_meta("entry",true)

static func _where(inv,loc:String)->String:
	if inv.is_bin(loc): return inv.bin_name(loc)
	return {"bag":"背包","store":"仓库","shelf":"主陈列柜"}.get(loc,"库存")

static func _missing(s,part:String)->String:
	for row in s.flow.deliveries:
		if row.kind==part: return "一楼配送箱" if row.eta<=s.day.day else "已订，等货到"
	# 只回想已经摸过的箱子。不预报下一趟一定有货。
	for source in {
		"cloth":[["closet","旧衣柜"],["manifest","旧磅房"]],
		"cord":[["galley","轮渡配餐台"],["shipment","南堤补给箱"]],
		"screw":[["tools","公寓工具箱"],["unload","南堤卸货区"]],
		"wire":[["tools","公寓工具箱"],["circuit","拆机台"]],
		"tin":[["locker","公寓铁柜"],["unload","南堤卸货区"]],
		"cell":[["cold","轮渡冷藏室"],["shipment","南堤补给箱"]],
		"lens":[["shore","潮滩货箱"],["circuit","拆机台"]]
	}.get(part,[]):
		if s.harbor.searched.has(source[0]): return "去%s找找"%source[1]
	return "缺 1 件"

static func render(p)->void:
	var s=p.s
	var kind:String=p.arg.get_slice(":",2)
	if not Craft.RECIPES.has(kind): kind=_first(s)
	var fine:bool=p.arg.get_slice(":",3)=="fine"
	var plan:=Craft.quote(s,kind,fine)
	var index:=0
	for key in Craft.RECIPES:
		var missing:int=Craft.quote(s,key).missing.size()
		var y:=186+index*82
		var row:=L.button(p,"","desk/"+view(key,fine),38,y,395,false,70)
		var state:="料齐" if not missing else "缺 %d 样"%missing
		row.accessibility_name=s.inv.info(key).name+"　"+state
		if key==kind: row.set_meta("entry",true)
		L.mark(row,key==kind,true)
		L.icon(p,key,52,y+10,50)
		L.label(p,s.inv.info(key).name,117,y,195,70,22)
		L.right(p,state,304,y,110,70,19,T.MINT if not missing else T.SOFT)
		index+=1
	L.icon(p,kind,484,173,96)
	L.label(p,s.inv.info(kind).name,600,176,464,54,27).add_theme_font_override("font",T.story())
	var note:String=Craft.USE[kind]
	if s.bench.handmade and kind=="kit": note="拆解分拣台多用一份螺丝，一晚能做两包。"
	if s.bench.handmade and kind=="packaging": note="木工台再添一块木板，一晚能做三份包装。"
	L.paragraph(p,note,600,230,457,88,19,T.SOFT)
	var y:=319
	for part in Craft.RECIPES[kind]:
		L.icon(p,part,482,y+5,42)
		L.label(p,s.inv.info(part).name,538,y,156,52,21)
		if part in plan.missing:
			if part in plan.held:
				L.right(p,"已留用",755,y,283,52,20,T.RUST)
			elif part=="patch":
				L.button(p,"先裁布贴","desk/"+view(part,fine),846,y,195,false,51,20)
			elif part=="cloth" and s.bench.bought.get("cloth",0)!=s.day.day and not s.flow.deliveries.any(func(row):return row.kind=="cloth"):
				L.button(p,"去旧货行看布","desk/stock:0:cloth",822,y,220,false,51,20)
			else:
				L.right(p,_missing(s,part),718,y,320,52,20,T.RUST)
		else:
			for id in plan.ids:
				var item:Dictionary=s.inv.items[id]
				if item.kind!=part: continue
				L.right(p,"%s　品质 %d"%[_where(s.inv,item.loc),item.q],686,y,352,52,20,T.SOFT)
		y+=56
	if Craft.quote(s,kind,not fine).ids!=plan.ids:
		L.mark(L.button(p,"留好料","desk/"+view(kind),483,560,163,false,51,20),not fine)
		L.mark(L.button(p,"用好料","desk/"+view(kind,true),662,560,163,false,51,20),fine)
	p._line(633)
	if plan.error!="":
		L.right(p,plan.error,441,654,605,53,21,T.RUST)
	elif plan.missing:
		if plan.held: L.right(p,"留给自己或客人的料不动。",456,654,584,53,20,T.SOFT)
		else: L.right(p,"凑齐这些料就能做一件。",442,654,598,53,20,T.SOFT)
	else:
		var intent:="desk_do/make:%s:%s:%s"%[kind,"fine" if fine else "low",plan.ticket]
		var result:="成品品质 %d"%plan.quality
		if plan.cost>0: result+="　材料成本 %d G"%plan.cost
		L.label(p,result,43,651,440,57,21,T.MINT)
		L.right(p,"用掉这些料",444,651,287,57,20,T.SOFT)
		L.button(p,"做一件放进背包",intent,752,651,292,true)

static func offered(p,param:String)->bool:
	if p.page!="desk" or p.arg.get_slice(":",0)!="make": return false
	return p._choices.any(func(b): return not b.disabled and b.get_meta("intent","")=="desk_do/"+param)
