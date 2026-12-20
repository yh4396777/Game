extends RefCounted
## A reservation is a note on an item. Delivery uses an independent, transient
## list of item IDs and the line each was assigned to by the player.

static func rows(order:Dictionary) -> Array:
	return order.get("lines",[order])

static func target(line:Dictionary) -> int:
	return int(line.get("ml",line.qty))

static func unit(line:Dictionary) -> String:
	return " mL" if line.has("ml") else " 件"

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
	if index<0 or index>=lines.size(): return "订单行已变更。"
	if selection.has(id):
		if selection[id].line!=index: return "同一件货不能重复交付。"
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
		error="所选货物已变，请重新选择。"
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
	if int(line.min_q)>1: label+=" ≥ %d"%line.min_q
	return label
