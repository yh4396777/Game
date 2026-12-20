extends RefCounted
## 纸样按伞面局部坐标保存。第一剪前只试摆，落剪才消耗实物并统一计时。
const Workshop = preload("res://shop/workshop.gd")
const CENTER := Vector2(606,437)
const CLOTH := Rect2(-492,-313,984,626)
const OUTLINE := [
	Vector2(-64,-218),Vector2(-200,-174),Vector2(-278,18),Vector2(-202,52),
	Vector2(-134,-63),Vector2(-158,220),Vector2(158,220),Vector2(134,-63),
	Vector2(202,52),Vector2(278,18),Vector2(200,-174),Vector2(64,-218),
	Vector2(35,-179),Vector2(-35,-179),Vector2(-64,-218)
]
const SEAM := [
	Vector2(-211,33),Vector2(-125,-94),Vector2(-144,206),
	Vector2(144,206),Vector2(125,-94),Vector2(211,33)
]
const CLAMPS := [Vector2(-130,-67),Vector2(0,216),Vector2(130,-67)]
const PIECES := [Vector2(-49,-55),Vector2(-49,41),Vector2(0,57),Vector2(49,41),Vector2(49,-55)]
const BADGE := Vector2(-97,-102)
const MODES := [["umbrella","cloth"],["oilskin","patch","cord"]]
const LIMITS := [1,40,60,80]
const COSTS := [10,20,40,80]
const STEP := 12.0

var job := {}
var sample := {}
var orders := []
var cut_line := PackedVector2Array()
var corners := []
var track := PackedVector2Array()
var bends := []
var break_at := 0

func _init() -> void:
	_subdivide(OUTLINE,cut_line,corners)
	_trace(Vector2(74,99))

func _subdivide(nodes: Array, path: PackedVector2Array, turns: Array) -> void:
	path.append(nodes[0])
	for i in range(1,nodes.size()):
		var start: Vector2 = nodes[i-1]
		var count := ceili(start.distance_to(nodes[i])/STEP)
		for j in range(1,count+1):
			path.append(start.lerp(nodes[i],float(j)/count))
		turns.append(path.size()-1)

func _trace(pocket: Vector2) -> void:
	track.clear()
	bends.clear()
	_subdivide(SEAM,track,bends)
	break_at = track.size()-1
	var nodes := []
	for point: Vector2 in PIECES: nodes.append(point+pocket)
	_subdivide(nodes,track,bends)

func dump() -> Dictionary:
	return {"job":job,"sample":sample,"orders":orders}.duplicate(true)

static func _int_range(x, low: int, high: int) -> bool:
	return (x is int or x is float) and is_finite(x) and x==int(x) and x>=low and x<=high

static func _point(pair) -> bool:
	return pair is Array and pair.size()==2 and _int_range(pair[0],-512,512) and _int_range(pair[1],-512,512)

static func _vec(pair: Array) -> Vector2:
	return Vector2(pair[0],pair[1])

static func _xy(pt: Vector2) -> Array:
	return [roundi(pt.x),roundi(pt.y)]

static func _coords(rank: Dictionary) -> bool:
	return _point(rank.get("at")) and _point(rank.get("pocket")) and _int_range(rank.get("turn"),0,23) and fits(_vec(rank.at),int(rank.turn)) and clamp_pocket(_vec(rank.pocket))==_vec(rank.pocket)

static func _valid_inputs(row: Dictionary, used: Dictionary) -> bool:
	if not row.get("inputs") is Array or row.inputs.size()>3 or not _int_range(row.get("day"),1,999999999): return false
	var kinds := []
	for item in row.inputs:
		if not item is Dictionary or not item.get("id") is String or used.has(item.id): return false
		if item.id!="P%05d"%int(item.id.substr(1)) or int(item.id.substr(1))<1: return false
		if not _int_range(item.get("q"),1,100) or not _int_range(item.get("cost"),0,999999999): return false
		kinds.append(item.get("kind"))
		used[item.id]=true
	return kinds in MODES

func restore(data: Dictionary) -> bool:
	if data.is_empty():
		job={}; sample={}; orders=[]
		return true
	if not data.get("job") is Dictionary or not data.get("sample") is Dictionary or not data.get("orders") is Array: return false
	var trial: Dictionary=data.job
	var saved: Dictionary=data.sample
	if not saved.is_empty() and not _coords(saved): return false
	if data.orders.size()>2 or (saved.is_empty() and not data.orders.is_empty()): return false
	var used := {}
	for order in data.orders:
		if not order is Dictionary or not _valid_inputs(order,used): return false
		if order.inputs[0].kind!="oilskin" or not order.get("pattern") is Dictionary or not _coords(order.pattern): return false
		if not order.get("maker") is String or not _int_range(order.get("score"),80,95): return false
	if not trial.is_empty():
		if not _coords(trial) or not _valid_inputs(trial,used) or not _int_range(trial.get("clips"),0,7): return false
		if not trial.get("cut") is Array or trial.cut.size()!=cut_line.size()-1 or not trial.cut.has(true): return false
		for bit in trial.cut:
			if not bit is bool: return false
		if not trial.get("seam") is Array or trial.seam.size()>track.size()-1: return false
		for offset in trial.seam:
			if not _int_range(offset,-9,9): return false
		if not trial.get("locked") is bool or not trial.get("turned") is bool: return false
		if trial.clips>0 and trial.cut.has(false): return false
		if not trial.seam.is_empty() and trial.clips!=7: return false
		if trial.seam.size()==break_at+1 or (trial.seam.size()>break_at and trial.seam[break_at]!=0): return false
		if trial.locked and trial.seam.size()!=track.size()-1: return false
		if trial.turned and not trial.locked: return false
		_trace(_vec(trial.pocket))
	job=trial.duplicate(true)
	sample=saved.duplicate(true)
	orders=data.orders.duplicate(true)
	return true

func valid(s) -> bool:
	var registered := {}
	for item in s.inv.items.values():
		if not item.has("sewn"): continue
		if item.kind!="raincoat" or not item.sewn is Dictionary: return false
		var seam: Dictionary=item.sewn
		if not seam.get("crest") is bool or not seam.get("pocket") is bool: return false
		if not _int_range(seam.get("seams"),20,100) or not _int_range(seam.get("holes"),0,3): return false
		if not _point(seam.get("at")) or clamp_pocket(_vec(seam.at))!=_vec(seam.at): return false
	for row in orders+[job]:
		if row.is_empty(): continue
		if row.day>s.day.day: return false
		for piece in row.inputs:
			if s.inv.items.has(piece.id) or int(piece.id.substr(1))>s.inv._serial: return false
			if s.bench.rack.has(piece.id) or s.bench.outside.has(piece.id): return false
			registered[piece.id]=true
	for field in s.industry.fields+[s.industry.garden]:
		if field.get("water",{}).get("id","") in registered: return false
	return true

func available(s, kind: String) -> Array:
	var result := []
	for item in s.skills.available(s,[kind]):
		if s.trade.held_for(item.id)!="": continue
		result.append({"id":item.id,"kind":kind,"q":item.q,"cost":int(item.get("cost",0))})
	return result

static func transform(at: Vector2, turn: int) -> Transform2D:
	return Transform2D(TAU*turn/24.0,at)

static func fits(at: Vector2, turn: int) -> bool:
	var xf := transform(at,turn)
	for p in OUTLINE:
		if not CLOTH.grow(-8).has_point(xf*p): return false
	return true

static func holes(id: String) -> Array:
	var serial := int(id.substr(1))
	var sign_x := -1 if serial%2 else 1
	return [Vector2(sign_x*(52+(serial%5)*12),82+(serial%4)*15),
		Vector2(-sign_x*(244+(serial%4)*18),-54),Vector2(sign_x*365,198)]

static func clamp_pocket(pos: Vector2) -> Vector2:
	# 贴袋不能横跨门襟。
	var result:=pos.round().clamp(Vector2(-84,-20),Vector2(84,144))
	if absf(result.x)<65: result.x=-65 if pos.x<0 else 65
	return result

static func pocket_shape(pocket: Vector2) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for pt in PIECES: poly.append(pt+pocket)
	return poly

static func inside(pos: Vector2, poly: PackedVector2Array, margin: float) -> bool:
	if not Geometry2D.is_point_in_polygon(pos,poly): return false
	for i in range(poly.size()):
		if Geometry2D.get_closest_point_to_segment(pos,poly[i-1],poly[i]).distance_to(pos)<margin: return false
	return true

## 可裁第二块布贴需要连续、没有破口的整条余布。断开的几小块不会凑成一件。
static func measure(first: Dictionary, at: Vector2, turn: int, pocket: Vector2) -> Dictionary:
	var xf := transform(at,turn)
	var outline := PackedVector2Array(OUTLINE)
	var shape := xf * outline
	var cloth := Rect2(shape[0],Vector2.ZERO)
	for pt in shape: cloth=cloth.expand(pt)
	var margin := minf(minf(cloth.position.x-CLOTH.position.x,CLOTH.end.x-cloth.end.x),minf(cloth.position.y-CLOTH.position.y,CLOTH.end.y-cloth.end.y))
	var torn := holes(first.id) if first.kind=="umbrella" else []
	var left := []
	var patches := []
	for p in torn:
		var local: Vector2=xf.affine_inverse()*p
		if not Geometry2D.is_point_in_polygon(local,outline): continue
		if inside(local,pocket_shape(pocket),14): patches.append(local)
		else: left.append(local)
	var badge := xf.affine_inverse()*BADGE
	var kept: bool=first.kind=="umbrella" and inside(badge,outline,32) and (badge-pocket).length()>85
	var scrap := Rect2()
	if first.kind=="umbrella":
		for edge in [-1,1]:
			for row in [-1,1]:
				var extra:=Rect2(Vector2(342*edge,195*row)-Vector2(135,90),Vector2(270,180))
				if extra.intersects(cloth): continue
				if torn.any(func(h): return extra.grow(15).has_point(h)): continue
				scrap=extra
				break
			if scrap.has_area(): break
	return {"rips":left,"patched":patches,"crest":kept,"badge":badge,"scrap":scrap,"margin":roundi(margin)}

func phase() -> String:
	if job.is_empty(): return "layout"
	if job.cut.has(false): return "cut"
	if job.clips!=7: return "pin"
	if job.seam.size()<track.size()-1: return "sew"
	if not job.locked: return "thread"
	return "ready" if job.turned else "turn"

func _free(s, inputs: Array) -> bool:
	var kinds := []
	for chosen in inputs:
		if chosen not in available(s,chosen.kind): return false
		kinds.append(chosen.kind)
	return kinds in MODES

func cut(s, inputs: Array, at: Vector2, turn: int, edges: Array) -> String:
	if not phase() in ["layout","cut"]: return "已经裁好"
	if edges.is_empty(): return ""
	for i in edges:
		if not _int_range(i,0,cut_line.size()-2): return "剪刀偏出纸样"
	if job.is_empty():
		var error := Workshop._check_time(s.day)
		if error!="": return error
		if not _free(s,inputs): return "请重新选料"
		if not fits(at.round(),turn) or turn<0 or turn>=24: return "纸样超出布边"
		var marks := []
		marks.resize(cut_line.size()-1)
		marks.fill(false)
		job={"day":s.day.day,"inputs":inputs.duplicate(true),"at":_xy(at),"turn":turn,"cut":marks,
			"clips":0,"pocket":[74,99],"seam":[],"locked":false,"turned":false}
		for part in inputs: s.inv.remove(part.id)
		s.day.record("雨衣开裁 · "+_refs(inputs))
		s.day.advance_hour()
	for i in edges: job.cut[i]=true
	return ""

func place_pocket(pos: Vector2) -> void:
	if phase()=="pin" and job.clips==0: job.pocket=_xy(clamp_pocket(pos))

func clip(index: int) -> void:
	if phase()!="pin" or index<0 or index>=CLAMPS.size(): return
	job.clips=int(job.clips)^(1<<index)
	if job.clips==7: _trace(_vec(job.pocket))

func feed(offset: int) -> void:
	if phase()!="sew": return
	if job.seam.size()==break_at: job.seam.append(0)
	job.seam.append(clampi(offset,-9,9))

func unpick() -> void:
	if phase() not in ["sew","thread"]: return
	if job.seam.is_empty():
		job.clips=0
		return
	job.seam.pop_back()
	if job.seam.size()==break_at+1: job.seam.pop_back()

func lock_thread() -> void:
	if phase()=="thread": job.locked=true

func flip() -> void:
	if phase()=="turn": job.turned=true

static func _refs(inputs: Array) -> String:
	var ids := PackedStringArray()
	for item in inputs: ids.append(item.id)
	return "+".join(ids)

static func _cost(inputs: Array) -> int:
	var result := 0
	for item in inputs: result+=int(item.cost)
	return result

func strength() -> int:
	var errors := 0.0
	for offset in job.seam: errors+=absf(offset)
	return clampi(100-roundi(errors*2.5/maxi(1,job.seam.size()))-mini(38,roundi(errors/4.0)),20,100)

static func evaluate(inputs: Array, pattern: Dictionary, score: int) -> Dictionary:
	var result := measure(inputs[0],_vec(pattern.at),int(pattern.turn),_vec(pattern.pocket))
	var q := 0.0
	for item in inputs: q+=item.q
	var grade := roundi(q/inputs.size())+roundi((score-75)*0.32)
	if result.margin<24: grade-=7
	grade-=16*result.rips.size()
	result.q=clampi(grade,1,100)
	result.sewn={"seams":score,"pocket":result.patched.is_empty(),"crest":result.crest,
		"at":pattern.pocket.duplicate(),"holes":result.rips.size()}
	return result

func _store(s, inputs: Array, pattern: Dictionary, score: int, maker: String) -> String:
	var result := evaluate(inputs,pattern,score)
	var refs := _refs(inputs)
	var cost := _cost(inputs)
	var grades := {"raincoat":result.q}
	if result.scrap.has_area(): grades.patch=maxi(1,int(inputs[0].q)-12)
	var added := []
	for kind in grades:
		var id := ""
		var tag := "余布" if kind=="patch" else ("雨衣 · "+("留绣" if result.crest else "手缝") if maker=="" else maker+" · 雨衣")
		for dest in ["shelf","store","bag","kitchen"]:
			id=s.inv.add(kind,dest,grades[kind],tag+" · "+refs)
			if id!="": break
		if id=="":
			for issued in added: s.inv.remove(issued)
			return "腾出整块空位再来收衣"
		added.append(id)
		var item: Dictionary=s.inv.items[id]
		item.material=refs
		item.cost=cost if kind=="raincoat" else 0
		if kind=="raincoat": item.sewn=result.sewn
	s.day.record("雨衣入库 · %d 分%s"%[result.q," · 余布贴 × 1" if grades.has("patch") else ""])
	return ""

func collect(s) -> String:
	if phase()!="ready" or s.away() or s.day.shop=="open" or s.day.pressure>=5: return "先收线翻面"
	var error := _store(s,job.inputs,job,strength(),"")
	if error!="": return error
	sample={"at":job.at,"turn":job.turn,"pocket":job.pocket}
	s.market.flags.sewn=true
	s.skills.practice("assembly")
	job={}
	return ""


## 成熟纸样交给当班细心的员工。只取平料，带旧绣的破伞须亲手检查。
func batch(s, minimum: int, ceiling: int) -> Dictionary:
	var plan := {"maker":"","score":0,"error":"","rows":[]}
	if sample.is_empty(): plan.error="先亲手做一件雨衣"
	elif not orders.is_empty(): plan.error="上一批还在定制台"
	elif s.industry.level(s,"customs")<1: plan.error="需要定制台"
	elif s.industry.plans.has("customs"): plan.error="已有定制台计划"
	elif s.industry.busy(s,"customs")!="": plan.error=s.industry.busy(s,"customs")
	elif s.industry.loan.get("target")=="customs": plan.error="定制台还有借用的批位"
	else: plan.error=Workshop._check_time(s.day)
	if plan.error!="": return plan
	for role in s.industry.duty:
		var employee: Dictionary=s.industry.crew[s.industry.duty[role]]
		if "细心" not in employee.traits: continue
		plan.maker=employee.name
		plan.score=80+int(employee.rank)*5
		if role!="scientist": break
	if plan.maker=="": plan.error="今天需要一位细心的当班员工"
	if plan.error!="": return plan
	var cap: int=mini(s.industry.level(s,"customs"),s.industry.capacity(s,"customs"))
	if cap<=0:
		plan.error="批位已借出"
		return plan
	var stock := []
	for kind in MODES[1]: stock.append(available(s,kind))
	for i in cap:
		var chosen := []
		for row in stock:
			for piece in row:
				if piece.q>=minimum and piece.q<95:
					chosen.append(piece)
					break
		if chosen.size()<3 or _cost(chosen)>ceiling: break
		var result := evaluate(chosen,sample,plan.score)
		if result.q<minimum: break
		for n in chosen.size(): stock[n].erase(chosen[n])
		plan.rows.append({"inputs":chosen,"cost":_cost(chosen),"q":result.q})
	if plan.rows.is_empty(): plan.error="符合条件的整套平料不足"
	return plan

func commission(s, minimum: int, ceiling: int, preview: Dictionary) -> String:
	if minimum not in LIMITS or ceiling not in COSTS: return "核对用料条件"
	var plan := batch(s,minimum,ceiling)
	if plan.error!="": return plan.error
	if plan!=preview: return "排班或库存变了，重新看一眼"
	# 锁定当时的纸样，后续新裁一件不会改动在制批次。
	for row in plan.rows:
		for item in row.inputs: s.inv.remove(item.id)
		orders.append({"inputs":row.inputs,"maker":plan.maker,"score":plan.score,
			"day":s.day.day,"pattern":sample.duplicate(true)})
	s.industry.used.customs=s.day.day
	s.day.record("%s · 定制台夜班 · 雨衣 × %d"%[plan.maker,orders.size()])
	s.day.advance_hour()
	return ""

func dawn(s) -> String:
	while not orders.is_empty() and orders[0].day<s.day.day:
		var row: Dictionary=orders[0]
		var error := _store(s,row.inputs,row.pattern,int(row.score),row.maker)
		if error!="": return error
		orders.pop_front()
	return ""
