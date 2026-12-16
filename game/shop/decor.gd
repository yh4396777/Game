extends RefCounted
## One copy per design. The installed record owns it even when it is in storage.
## Size is in section pixels. Shelves and feet are part of the footprint.
const ITEMS := {
	"arcade":["复古游戏机",9,52,96,false],
	"vinyl":["黑胶唱片机",7,51,44,false],
	"poster":["旧时代摇滚海报",3,41,54,true],
	"neon":["霓虹广告牌",6,77,36,true],
	"clock":["机械摆钟",6,31,63,true],
	"sofa":["破旧沙发",5,99,49,false],
	"humidor":["雪茄收藏盒",4,39,39,false],
	"crt":["复古电视机",7,48,60,false],
	"monitor":["悬挂式显示屏",6,61,49,true],
	"bike":["旧摩托车模型",5,62,52,false],
	"pet":["机械宠物摆件",8,35,33,false],
}
const LEVELS := ["地下室","一楼","二楼","三楼"]
# Solid walls, work surfaces, doors and stairs stay clear. Horizontal travel
# inside each span is continuous. The walking lane is in front of the props.
const FLOOR_SPACE := [
	[Vector2(232,446),Vector2(602,936),Vector2(1122,1296)],
	[Vector2(345,466),Vector2(1122,1296)],
	[Vector2(231,343),Vector2(817,943),Vector2(1122,1296)],
	[Vector2(576,655),Vector2(1122,1296)]
]
const WALL_SPACE := [
	[Vector2(232,446),Vector2(602,936),Vector2(1122,1296)],
	[Vector2(345,513),Vector2(1122,1296)],
	[Vector2(231,343),Vector2(817,943),Vector2(1122,1296)],
	[Vector2(319,530),Vector2(576,825),Vector2(1122,1296)]
]

static func spans(id: String, level: int) -> Array:
	return WALL_SPACE[level] if ITEMS[id][4] else FLOOR_SPACE[level]

static func box(id: String, x: int, level: int) -> Rect2:
	var item: Array = ITEMS[id]
	var base := 765.0-150*level
	var top: float = base-132 if item[4] else base-3-item[3]
	return Rect2(x-item[2]*0.5,top,item[2],item[3])

static func fit(s, id: String, x: int, level: int) -> String:
	if not ITEMS.has(id) or level<0 or level>3: return "没有这个位置"
	var rect := box(id,x,level)
	if s.flow.modern and not s.flow.legacy:
		if level==2 and x<346: return "请给卧铺留出空间"
		if (level==0 and not s.facilities.expansions.has("base")) or (level==3 and not s.facilities.expansions.has("third")): return "请先扩建该楼层"
	var conflict:String=s.facilities.overlap(rect)
	if conflict!="": return conflict
	var clear := false
	for span: Vector2 in spans(id,level):
		if rect.position.x>=span.x and rect.end.x<=span.y:
			clear=true
			break
	if not clear: return "这里需要留空"
	for other: String in s.installs.get("decor",{}):
		var record: Dictionary = s.installs.decor[other]
		if other!=id and record.level==level and rect.grow(3).intersects(box(other,record.x,level)):
			return "挡住了"+ITEMS[other][0]
	if level==0:
		for k: String in ["store","waterworks"]:
			if (k=="store" and not s.inv.built) or (k=="waterworks" and not s.day.waterworks): continue
			var site: String = s.installs.get(k,{}).get("site","middle" if k=="store" else "pier")
			if site!="pier" and machine_overlap(s,site,k,rect): return "挡住了设备"
	return ""

static func machine_overlap(s, site: String, k: String, preview := Rect2()) -> bool:
	var x: int = {"west":323,"middle":510,"east":704,"stairs":891}.get(site,0)
	var half := 70 if k=="store" else 54
	var area := Rect2(x-half,648,2*half,117)
	if preview.has_area(): return area.intersects(preview)
	for id: String in s.installs.get("decor",{}):
		var record: Dictionary = s.installs.decor[id]
		if record.level==0 and area.intersects(box(id,record.x,0)): return true
	return false

static func available(s) -> String:
	if s.away() or s.day.shop=="open" or s.day.hour>=18 or s.day.hour<7 or s.day.pressure>=5:
		return "请在白天、营业以外调整"
	return ""

static func place(s,id: String,x: int,level: int,dir: int) -> String:
	var err := available(s)
	if err!="": return err
	if abs(dir)!=1: return "转向无效"
	err=fit(s,id,x,level)
	if err!="": return err
	var owned: Dictionary = s.installs.get("decor",{})
	var item: Array = ITEMS[id]
	var first := not owned.has(id)
	if first and not s.day.post(-item[1],"扩建",item[0]):
		return "还差 %d G" % (item[1]-s.day.cash)
	owned[id]={"x":x,"level":level,"dir":dir}
	s.installs.decor=owned
	s.day.record(("买下" if first else "摆放")+item[0]+" · "+LEVELS[level])
	return ""

static func stow(s,id: String) -> String:
	var err := available(s)
	if err!="": return err
	if not ITEMS.has(id) or s.installs.get("decor",{}).get(id,{}).get("level",-1)<0: return "未摆放"
	s.installs.decor[id].level=-1
	s.day.record("收起"+ITEMS[id][0])
	return ""

static func restore(s,data: Variant) -> void:
	if not data is Dictionary: return
	for id: String in ITEMS:
		var record = data.get(id)
		if not record is Dictionary: continue
		var valid := true
		for key in ["x","level","dir"]:
			if typeof(record.get(key)) not in [TYPE_INT,TYPE_FLOAT] or int(record[key])!=record[key]:
				valid=false
				break
		if not valid or absf(record.dir)!=1 or record.level< -1 or record.level>3: continue
		var level := int(record.level)
		var x := int(record.x)
		# A changed building layout may invalidate an old position. Keep ownership.
		if level!=-1 and fit(s,id,x,level)!="": level=-1
		if not s.installs.has("decor"): s.installs.decor={}
		s.installs.decor[id]={"x":x,"level":level,"dir":int(record.dir)}
