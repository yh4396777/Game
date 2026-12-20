extends RefCounted
## The window references the physical stock. Selling, dismantling or consuming
## a prop leaves a gap. No copies of the inventory or rendered frames are saved.
const KINDS:=["umbrella","desk_fan","lamp","bottle","crate","watch","bird_neon","tin","cup","receiver","bulb","cell","scrap_radio"]
const LIMIT:=14
const FEE:=180
var placements:Dictionary={}
var light:=50.
var accepted:=false
var delivered:=0

func dump()->Dictionary:
	return {"placements":placements.duplicate(true),"light":light,"accepted":accepted,"delivered":delivered}

static func _num(val,lo:float,hi:float)->bool:
	return (val is int or val is float) and val>=lo and val<=hi

func restore(data:Dictionary)->bool:
	if data.is_empty():
		placements.clear()
		light=50.
		accepted=false
		delivered=0
		return true
	if not data.get("placements") is Dictionary or data.placements.size()>LIMIT: return false
	if not data.get("accepted") is bool or not _num(data.get("light"),0,100): return false
	if not _num(data.get("delivered"),0,2147483647) or data.delivered!=int(data.delivered): return false
	if data.delivered>0 and not data.accepted: return false
	var next:={}
	for id in data.placements:
		var row=data.placements[id]
		if not id is String or id.is_empty() or not row is Dictionary or row.get("kind") not in KINDS: return false
		for key in ["x","y","z"]:
			if not _num(row.get(key),0,100): return false
		if not _num(row.get("rot"),0,359) or int(row.rot)!=row.rot: return false
		next[id]={"kind":row.kind,"x":float(row.x),"y":float(row.y),"z":float(row.z),"rot":int(row.rot)}
	placements=next
	light=data.light
	accepted=data.accepted
	delivered=int(data.delivered)
	return true

static func available(s,id:String)->bool:
	var item:Dictionary=s.inv.items.get(id,{})
	return not item.is_empty() and s.inv.is_owned_location(item.loc) and item.kind in KINDS and item.get("home","")==""

func prune(s)->void:
	for id in placements.keys():
		if not available(s,id) or placements[id].kind!=s.inv.items[id].kind:
			placements.erase(id)

func place(s,id:String,x:float,y:float,z:float,rot:int)->String:
	if s.away() or s.day.shop=="open": return "待打烊后再布置。"
	if not available(s,id): return "货物已不在店里。"
	prune(s)
	if not placements.has(id) and placements.size()>=LIMIT: return "橱窗已满，请先撤下一件。"
	if not is_finite(x) or not is_finite(y) or not is_finite(z): return "位置无效。"
	placements[id]={"kind":s.inv.items[id].kind,"x":clampf(x,0,100),"y":clampf(y,0,100),"z":clampf(z,0,100),"rot":posmod(rot,360)}
	return ""


const Lens=preload("res://shop/window_optics.gd")
const GOAL:=90
func scores()->Vector2i:
	return Vector2i(Lens.resemblance(placements,light,1),Lens.resemblance(placements,light,-1))

func pending()->Array:
	var missing:=Lens.STUDY.keys()
	for row in placements.values(): missing.erase(row.kind)
	return missing

func deliver(s)->String:
	if s.away() or s.day.shop=="open": return "请打烊后再验收。"
	if delivered>0: return "已交付，尾款已结清。"
	if not accepted: return "还没接下双影橱窗的委托。"
	prune(s)
	if not pending().is_empty(): return "还差"+s.inv.info(pending()[0]).name+"。"
	var value:=scores()
	if mini(value.x,value.y)<GOAL: return "鲸与船的轮廓都要达到 %d%%。"%GOAL
	if not s.day.post(FEE,"尾款","高架电车 · 双影橱窗"): return "账款未入，请重试。"
	delivered=s.day.day
	s.day.record("橱窗验收 · 从街边看见鲸，从高架看见船。")
	return ""
