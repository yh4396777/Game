extends RefCounted
## A reservation is a note on an item. Delivery uses an independent, transient
## list of item IDs and the line each was assigned to by the player.

static func rows(order:Dictionary) -> Array:
	return order.get("lines",[order])

static func target(line:Dictionary) -> int:
	return int(line.get("ml",line.qty))

static func unit(line:Dictionary) -> String:
	if line.has("ml"): return " mL"
	match line.kind:
		"water","distilled","wine","beer","juice","milk","soda","spirits": return " 瓶"
		"coffee": return " 袋"
		"sealed_container","cup","flask": return " 只"
		"meal","soup","dinner": return " 份"
		"apple": return " 个"
	return " 件"

static func valid(inv,order:Dictionary) -> bool:
	if order.has("lines") and (not order.lines is Array or order.lines.is_empty()): return false
	for line in rows(order):
		if not line is Dictionary or not line.get("kind") is String or inv.info(line.kind).is_empty(): return false
		for k in ["qty","min_q","ml"]:
			if k=="ml" and not line.has(k): continue
			var n=line.get(k)
			if not (n is int or n is float) or int(n)!=n or n<=0: return false
			line[k]=int(n)
		if line.min_q>100 or (line.has("ml") and line.kind!="water"): return false
		if not line.get("allow_untested",false) is bool: return false
		if line.get("allow_untested",false) and (line.kind!="water" or line.min_q!=1 or line.has("ml")): return false
		if not line.get("fresh",false) is bool or not line.get("original","") is String: return false
	return true

static func matches_kind(inv,line:Dictionary,item:Dictionary) -> bool:
	if line.get("original","")!="" and line.original!=item.id: return false
	if line.has("ml"): return inv.liquid(item)=="water"
	return item.kind==line.kind

static func owned(inv,item:Dictionary) -> bool:
	if item.is_empty() or not inv.is_owned_location(item.loc) or item.get("home","")!="": return false
	if item.has("device") or item.has("part") or item.id in inv.equipped.values(): return false
	return true

static func amount(inv,line:Dictionary,item:Dictionary) -> int:
	if not owned(inv,item) or not matches_kind(inv,line,item): return 0
	if inv.fresh_factor(item)<=0 or (line.get("fresh",false) and inv.fresh_factor(item)<1): return 0
	var liquid:String=inv.liquid(item)
	if liquid=="water":
		if not line.get("allow_untested",false) and inv.proof_floor(item)<line.min_q: return 0
		if line.has("ml"): return int(item.ml)
	elif item.q<line.min_q: return 0
	# Piece contracts require an intact full package. A partly used bottle
	# can only be submitted to a contract explicitly written in mL.
	if liquid!="" and (item.ml!=item.capacity or item.get("refilled",false)): return 0
	return 1

static func stock(inv,line:Dictionary,omit:=[]) -> int:
	var n:=0
	for item in inv.owned():
		if item.id not in omit: n+=amount(inv,line,item)
	return n

# 同一件货不能同时填两张单。先保原件和高规格，再按交期安排。
# 不写标签或移货。相同优先级沿用调用方的柜子顺序，出货前后可以逐行对照。
static func allocation(inv,orders:Dictionary,stock_items:Array,omit:={},auto:=false)->Array:
	var lines:=[]
	for id in orders:
		var order:Dictionary=orders[id]
		for row in rows(order):
			lines.append({"order":id,"due":order.get("due",0),"line":row,"left":target(row),"ids":[],"index":lines.size()})
	lines.sort_custom(func(a,b):
		var x:Dictionary=a.line
		var y:Dictionary=b.line
		if x.get("original","")!=y.get("original",""): return x.get("original","")>y.get("original","")
		if x.min_q!=y.min_q: return x.min_q>y.min_q
		if x.get("fresh",false)!=y.get("fresh",false): return x.get("fresh",false)
		if a.due!=b.due: return a.due<b.due
		if a.order!=b.order: return a.order<b.order
		return a.index<b.index)
	var used:=omit.duplicate()
	for entry in lines:
		for tagged in [true,false]:
			if entry.left==0: break
			for it in stock_items:
				if used.has(it.id) or has_tag(it,entry.order)!=tagged: continue
				if auto and not tagged and (it.get("order_tags",[]) or it.get("order","")!=""): continue
				var qty:=amount(inv,entry.line,it)
				if qty<=0: continue
				entry.ids.append(it.id)
				used[it.id]=true
				entry.left=maxi(0,entry.left-qty)
				if entry.left==0: break
	lines.sort_custom(func(a,b):return a.index<b.index)
	return lines

static func tag_matches(inv,order:Dictionary,item:Dictionary) -> bool:
	if not owned(inv,item): return false
	for line in rows(order):
		if matches_kind(inv,line,item): return true
	return false

static func has_tag(item:Dictionary,id:String) -> bool:
	return id in item.get("order_tags",[]) or item.get("order","")==id

static func clear_tag(item:Dictionary,id:String) -> void:
	if item.get("order","")==id: item.erase("order")
	if item.has("order_tags"):
		item.order_tags.erase(id)
		if item.order_tags.is_empty(): item.erase("order_tags")

static func stamp(item:Dictionary) -> Array:
	return [item.kind,item.loc,item.q,item.get("revision",0),item.get("ml",0),item.get("proof",0)]

static func choose(inv,order:Dictionary,selection:Dictionary,index:int,id:String) -> String:
	var lines:=rows(order)
	if index<0 or index>=lines.size(): return "单子上找不到这一项了。"
	if selection.has(id):
		if selection[id].line!=index: return "这件已经算在别处了。"
		selection.erase(id)
		return ""
	var item:Dictionary=inv.items.get(id,{})
	if amount(inv,lines[index],item)<=0: return "这件货不符合约定。"
	selection[id]={"line":index,"version":stamp(item)}
	return ""

static func check(inv,order:Dictionary,selection:Dictionary) -> Dictionary:
	var lines:=rows(order)
	var counts:=[]
	counts.resize(lines.size())
	counts.fill(0)
	var verified:=[]
	var stale:=[]
	for id in selection:
		var choice=selection[id]
		var item:Dictionary=inv.items.get(id,{})
		if not choice is Dictionary or not choice.get("line") is int or choice.line<0 or choice.line>=lines.size():
			stale.append(id)
			continue
		var n:=amount(inv,lines[choice.line],item)
		if n<=0 or stamp(item)!=choice.get("version",[]):
			stale.append(id)
			continue
		counts[choice.line]+=n
		verified.append(item)
	var error:=""
	if not stale.is_empty():
		error="挑出的货跟刚才对不上了，得再挑一次。"
	else:
		for i in lines.size():
			var line:Dictionary=lines[i]
			var delta:=target(line)-int(counts[i])
			if delta==0: continue
			error=inv.info(line.kind).name+("还差 " if delta>0 else "超出 ")+str(absi(delta))+unit(line)
			if delta<0: error+="，请先分装。" if line.has("ml") else "，请减少件数。"
			break
	return {"counts":counts,"items":verified,"error":error,"stale":stale}

static func description(inv,line:Dictionary) -> String:
	var label:String=inv.info(line.kind).name if not line.has("ml") else "水"
	if line.kind=="distilled": label="整瓶蒸馏水"
	if line.kind=="sealed_container": label="空密封容器"
	if line.get("allow_untested",false): label="机器用水（免检）"
	if line.get("fresh",false): label+="（新鲜）"
	if int(line.min_q)>1:
		if line.has("ml") and line.min_q>=60: label="饮用水"
		var metric:="水质" if line.kind in ["water","distilled"] else "品质"
		label+=" %s≥%d"%[metric,line.min_q]
	return label
