extends RefCounted
## Clear mount points have stable IDs. The approach is on the working side.
const Workshop = preload("res://shop/workshop.gd")
const Decor = preload("res://shop/decor.gd")
const SITES := {
	"pier":[1414,1,"后院"], "west":[323,0,"地下室西侧"], "middle":[510,0,"地下室中央"],
	"east":[704,0,"地下室东侧"], "stairs":[891,0,"梯口附近"],
	"left_hook":[180,1,"临街门外"], "right_hook":[1350,1,"后院门外"], "awning":[180,2,"楼上外墙"]
}
const CHOICES := {
	"store":["west","middle","east","stairs"],
	"waterworks":["pier","west","middle","east","stairs"],
	"sign":["left_hook","right_hook","awning"]
}
const DEFAULT := {"store":"middle","waterworks":"pier","sign":"left_hook"}

static func built(s, kind: String) -> bool:
	match kind:
		"store": return s.inv.built
		"waterworks": return s.day.waterworks
		"sign": return s.day.sign
	return false

static func site(s, kind: String) -> String:
	return s.installs.get(kind,{}).get("site",DEFAULT[kind])

static func facing(s, kind: String) -> int:
	return int(s.installs.get(kind,{}).get("facing",-1 if kind=="sign" else 1))

static func point(name: String) -> Vector2:
	var p: Array = SITES[name]
	return Vector2(p[0],765-150*p[1])

static func approach(name: String, dir: int) -> int:
	return int(SITES[name][0])+71*dir

static func blocked(s, kind: String, name: String, dir: int) -> String:
	if not CHOICES.has(kind) or name not in CHOICES[kind] or abs(dir)!=1: return "无法放在这里"
	if s.away() or s.day.shop=="open" or s.day.hour>=18 or s.day.hour<7 or s.day.pressure>=5:
		return "请在白天、营业以外调整"
	if kind=="sign": return ""
	var x := approach(name,dir)
	var level: int = SITES[name][1]
	if level==0 and s.flow.modern and not s.flow.legacy and not s.facilities.expansions.has("base"): return "请先扩建地下室"
	var half:=70 if kind=="store" else 54
	var p:=point(name)
	var conflict:String=s.facilities.overlap(Rect2(p.x-half,p.y-117,2*half,117))
	if conflict!="": return conflict
	for unit in s.facilities.units.values():
		if unit.level==level and absi(s.facilities.approach(unit)-x)<44: return "操作位置重叠，请转向"
	if level==0 and Decor.machine_overlap(s,name,kind): return "请先移开这里的装饰"
	if level==0 and (x<245 or x>=933): return "操作面挡住楼梯，请转向"
	for other: String in ["waterworks","store"]:
		if other==kind or not built(s,other): continue
		var other_site := site(s,other)
		if other_site==name: return "这里已有"+Workshop.NAMES[other]
		if SITES[other_site][1]!=level: continue
		if absi(x-approach(other_site,facing(s,other)))<=94: return "操作位置重叠，请转向"
	return ""

static func apply(s, kind: String, name: String, dir: int) -> String:
	var err := blocked(s,kind,name,dir)
	if err!="": return err
	if not built(s,kind):
		err = Workshop.build(s.day,s.inv,kind)
		if err!="": return err
	else:
		s.day.record("移位 · "+Workshop.NAMES[kind]+" · "+str(SITES[name][2]))
	s.installs[kind]={"site":name,"facing":dir}
	return ""

static func restore(s, data: Variant) -> void:
	s.installs.clear()
	if not data is Dictionary: return
	for k: String in CHOICES:
		var record = data.get(k)
		if not built(s,k) or not record is Dictionary: continue
		if typeof(record.get("facing")) not in [TYPE_FLOAT,TYPE_INT]: continue
		if record.get("site") in CHOICES[k] and absf(float(record.facing))==1.0:
			s.installs[k]={"site":record.site,"facing":int(record.facing)}
	Decor.restore(s,data.get("decor",{}))
