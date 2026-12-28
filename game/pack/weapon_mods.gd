extends RefCounted
## 每件武器只有一个改造位。改装耗用随身散件，不改编号、品质或剩余耐久。
const OPTIONS := {
	"fire_axe":["haft","wrap"],
	"slug_pistol":["sight","brace"]
}
const PARTS := {
	"haft":{"name":"长柄","effect":"挥砍距离增加约两成","need":["wood","screw"]},
	"wrap":{"name":"软包","effect":"挥砍声传播距离减半","need":["oilskin","cloth"]},
	"sight":{"name":"远瞄镜","effect":"射程增加约三成","need":["lens","wire"]},
	"brace":{"name":"稳固托","effect":"远射命中打断冲刺","need":["spring","screw"]}
}

static func valid(item:Dictionary) -> bool:
	if not OPTIONS.has(item.get("kind")): return not item.has("tune")
	return item.get("tune") is String and (item.tune=="" or item.tune in OPTIONS[item.kind])

static func valid_attack(fight:Dictionary) -> bool:
	if not fight.get("tune") is String: return false
	if fight.tune=="": return true
	if fight.landed: return false
	match fight.cycle:
		"chop": return fight.tune in OPTIONS.fire_axe
		"shot": return fight.tune in OPTIONS.slug_pistol
	return false

static func available(s,it:Dictionary) -> bool:
	return s and not s.away() and not s.ending and not s.flow.report and s.flow.stage=="trading" \
		and OPTIONS.has(it.get("kind")) and it.loc=="bag" and it.home=="" \
		and it.get("order","")=="" and not it.get("order_tags",[]) and s.trade.held_for(it.id)==""

static func detail(it:Dictionary) -> String:
	if it.get("tune","")=="": return ""
	var part:Dictionary=PARTS[it.tune]
	return part.name+" · "+part.effect

static func material_name(inv,kind:String) -> String:
	if kind=="oilskin" and inv.list_at("bag").any(preload("res://shop/landed_goods.gd").special_oilskin): return "普通油布"
	return inv.info(kind).name

static func offer(s,it:Dictionary,key:String) -> Dictionary:
	if not available(s,it) or key not in OPTIONS[it.kind] or it.tune==key: return {}
	var part:Dictionary=PARTS[key]
	var ids:=[]
	var names:=PackedStringArray()
	var missing:=PackedStringArray()
	var pieces:Array=s.skills.available(s,part.need)
	for kind in part.need:
		var name:=material_name(s.inv,kind)
		names.append(name)
		for mat in pieces:
			if mat.kind!=kind or mat.loc!="bag" or mat.id==s.inv.held or mat.get("order_tags",[]): continue
			if mat.get("personal",false) or mat.get("marked",false) or mat.get("lock",false): continue
			if s.trade.held_for(mat.id)!="" or mat.id in s.display.placements: continue
			ids.append(mat.id)
			name=""
			break
		if name!="": missing.append(name)
	return {"id":it.id,"old":it.tune,"key":key,"ids":ids,"lack":"、".join(missing),
		"label":part.name+"　"+part.effect+"　"+("＋".join(names) if not missing else "缺"+"、".join(missing))}

static func fit(s,quote:Dictionary) -> String:
	if not s or not quote.has_all(["id","key"]): return "再挑一件要改的武器。"
	var it:Dictionary=s.inv.items.get(quote.id,{})
	var current:=offer(s,it,quote.key)
	if current.is_empty() or current!=quote: return "武器或用料换过了，再核对一遍。"
	if current.lack!="": return "包里还缺"+current.lack+"。"
	for id in current.ids:
		var material:Dictionary=s.inv.items[id]
		it.cost=it.get("cost",0)+material.get("cost",0)
		s.inv.remove(id)
	it.tune=current.key
	s.day.record("改装%s · %s"%[s.inv.info(it.kind).name,PARTS[it.tune].name])
	s.changed()
	return ""
