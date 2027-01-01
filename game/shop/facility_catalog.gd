extends RefCounted
## Permanent plans and recipes. Each receipt describes one real batch in a machine.
## Plans: title, shop tier, price, materials for one instance, available lines.
const PLANS := {
	"rain":["雨水收集器",1,120,{"metal":1,"pipe":1},["catch"]],
	"strain":["雨水过滤器",1,180,{"pipe":1,"filter":1,"seal":1},["strain"]],
	"purifier":["工业净水设备",3,800,{"metal":4,"pipe":3,"electronic":2,"seal":1},["distill","clean"]],
	"grow":["自动植物培养设备",2,450,{"wood":2,"pipe":1,"electronic":1},["grain","grape","leaf"]],
	"stove":["蒸烤炉",1,240,{"metal":2,"seal":1},["meal","soup","bread","fish_soup"]],
	"vat":["发酵罐",2,480,{"metal":2,"pipe":1,"seal":1},["beer","wine"]],
	"mill":["木工台",2,320,{"wood":2,"screw":2},["boat","chime","wraps"]],
	"press":["金属压床",2,460,{"metal":3,"screw":2},["plate","tin"]],
	"still":["提取精制台",3,650,{"metal":2,"pipe":2,"filter":1},["refine","extract"]],
	"bench":["电子装配台",3,690,{"metal":2,"wire":1,"electronic":1},["lamp","lantern","parts"]],
	"power":["供能机",2,340,{"metal":1,"wire":2,"coil":1},["power"]],
	"reclaim":["拆解分拣台",1,210,{"wood":2,"screw":1},["radio","umbrella","recycle","kits"]],
	"test_station":["固定水质检测台",2,480,{"metal":2,"wire":2,"electronic":2},[]],
	"chiller":["冷藏柜",2,360,{"metal":2,"pipe":1,"coil":1},[]],
	"cabinet":["普通储物柜",1,160,{"metal":2,"screw":2},[]],
	"locker":["大型金属储物柜",2,460,{"metal":3,"screw":2},[]],
	"cold_case":["冷藏展示柜",2,360,{"metal":2,"pipe":1,"coil":1},[]],
	"distiller":["蒸馏设备",2,450,{"metal":2,"pipe":2,"seal":1},["distill"]],
	"packer":["食品包装台",2,280,{"wood":1,"screw":2,"electronic":1},["pack","dinner","juice"]],
	"equipment":["装备工位",3,720,{"industrial_part":1,"screw":2,"electronic":1},["airgun","pellets"]],
	"salvage":["金属回收台",2,280,{"metal":1,"screw":2},["cans","beef_can","glass"]],
	"tailor":["装备缝制台",2,420,{"wood":1,"screw":1,"spring":1},["coat","bag"]]
}
## Input, output, number of sleeps, optional environmental gate.
const LINES := {
	"catch":[{},{"rainwater":2},1,"rain"],
	"strain":[{"rainwater":2},{"raw":2},1],
	"distill":[{"raw":2,"energy":1},{"distilled":2},1],
	"clean":[{"raw":2},{"water":2},1],
	"grain":[{"water":1,"grain_seed":1},{"grain":3},3],
	"grape":[{"water":1,"grape_seed":1},{"grape":3},5],
	"leaf":[{"water":1,"leaf_seed":1},{"leaf":3},4],
	"herbs":[{"water":1,"leaf_seed":1},{"vegetable":3},3],
	"soup":[{"meat":1,"water":1},{"soup":2},1],
	"fish_soup":[{"fish":1,"water":1},{"soup":2},1],
	"wraps":[{"wood":1,"cloth":1,"cord":1},{"packaging":3},1],
	"kits":[{"screw":2,"wire":1,"cloth":1},{"kit":2},1],
	"bread":[{"grain":2},{"bread":2},1],
	"meal":[{"grain":1,"water":1},{"meal":2},1],
	"beer":[{"grain":2,"water":1},{"beer":2},3],
	"wine":[{"grape":2,"water":1},{"wine":2},5],
	"boat":[{"wood":2,"cloth":1},{"sailboat":1},2],
	"echo":[{"tin":1,"coil":1,"spring":1},{"echo":1},1],
	"travel_set":[{"satchel":1,"flask":1,"compass":1},{"travel_set":1},1],
	"flask":[{"tin":1,"cup":1,"patch":1},{"flask":1},1],
	"tobacco":[{"leaf":1,"packaging":1},{"tobacco":1},1],
	"craft":[{"relic":1,"metal":1},{"craft":1},1],
	"glass_ship":[{"wood":1,"lens":1,"bottle":1,"cloth":1},{"glass_ship":1},2],
	"musicbox":[{"wood":1,"spring":1,"screw":1},{"musicbox":1},1],
	"compass":[{"coil":1,"metal":1,"lens":1},{"compass":1},1],
	"receiver":[{"scrap_radio":1,"coil":1,"kit":1},{"receiver":1},2],
	"chime":[{"wood":1,"cord":1,"lens":1},{"chime":1},2],
	"plate":[{"tin":2,"energy":1},{"metal":1},2],
	"tin":[{"metal":1},{"tin":2},1],
	"refine":[{"chem":1,"distilled":1},{"medicine":1},2],
	"extract":[{"leaf":2,"distilled":1},{"chem":1},2],
	"lamp":[{"electronic":1,"wire":1,"bulb":1},{"lamp":1},2],
	"lantern":[{"tin":1,"bulb":1,"cell":1},{"lantern":1},2],
	"parts":[{"wire":1,"coil":1},{"electronic":1},2],
	"power":[{"cell":1},{"energy":1},1],
	"recycle":[{"empty_bottle":3},{"seal":1},1],
	"radio":[{"scrap_radio":1},{"wire":1,"coil":1},1],
	"umbrella":[{"umbrella":1},{"cloth":1,"spring":1},1],
	"pack":[{"packaging":1,"synthetic":1},{"paste":4},0],
	"dinner":[{"meal":1,"vegetable":1,"packaging":1},{"dinner":1},1],
	"juice":[{"water":1,"grape":1,"empty_bottle":1},{"juice":1},1],
	"airgun":[{"industrial_part":2,"electronic":1,"energy":1},{"slug_pistol":1},5],
	"pellets":[{"industrial_part":1,"packaging":1},{"pellet":4},2],
	"cans":[{"empty_can":2},{"tin":1},1],
	"beef_can":[{"empty_beef":2},{"tin":1},1],
	"glass":[{"bottle":2},{"lens":1},1],
	"coat":[{"oilskin":1,"cord":1},{"raincoat":1},2],
	"bag":[{"cloth":2,"cord":1},{"satchel":1},2]
}
## Reuse the accessible floor and existing routes in an established shop.
## Each purchase opens a further stretch of usable workbench or service wall.
const EXTRA := {
	"ground":["一楼横向扩建",2,800,"",1,1206,1296],
	"up":["二楼横向扩建",2,1000,"",2,1122,1195],
	"roof":["屋顶使用权",3,1500,"",2,1195,1266],
	"base":["地下室",3,3000,"",0,602,936],
	"third":["三楼",4,5000,"",3,1122,1206],
	"base_plus":["地下室扩建",5,8000,"base",0,232,446],
	"third_plus":["三楼扩建",5,10000,"third",3,1206,1296],
	"yard":["后院扩建",6,15000,"",1,1389,1465]
}
const INITIAL := [[1,683,762],[1,823,892],[1,1122,1206],[2,465,607],[2,686,943]]
const ROOMS := {"sale":"售货区","a":"房间 A","b":"房间 B","yard":"后院","c":"房间 C","d":"房间 D","third":"三楼","base":"地下室","roof":"屋顶"}
const WATER_LINES := ["distill","clean","strain"]
# 标准件、餐食和耗材可以共用一个工期。整机、单件定制、集雨和原瓶处理各走专门工序。
const PARALLEL_LINES := ["meal","soup","fish_soup","bread","beer","wine","kits","wraps","pack","dinner",
	"juice","parts","plate","tin","refine","extract","recycle","cans","beef_can","glass"]
const BOOST_COST:=2
const FIXED := {"till":"收银台","shelf":"主陈列柜"}
# 成品是一次性实物，绝不能用蓝图通道无料重建。
const PRODUCTS := {
	"cabinet":["普通储物箱",120,"floor",38],
	"sofa":["黑色皮沙发",260,"floor",98],
	"table":["木桌椅",145,"floor",69],
	"rug":["编织地毯",72,"rug",92],
	"sconce":["黄铜壁灯",65,"wall",26],
	"pendant":["搪瓷吊灯",96,"ceiling",41],
	"poster":["港湾挂画",48,"wall",46],
	"plant":["盆栽",38,"floor",23],
	"wallpaper":["木纹墙纸",65,"paper",105],
	"boards":["深色地板",75,"boards",105],
	"cot":["折叠床",145,"floor",108],
	"neon":["码头霓虹灯",96,"wall",58],
	"statue":["帆船雕塑",65,"floor",38],
}
const STORAGE:=["cabinet","locker","chiller","cold_case"]
const COLD:=["chiller","cold_case"]
const MAX_TIER := 3
const COUNTER_SITES := [472,604,722]
const FLOORS := ["地下室","一楼","二楼","三楼","屋顶"]
const ROOF_PLANS := ["rain","strain","purifier","distiller"]
const GUTTER_X := 570
const PAD_X := 1240
const LADDER := Rect2(1268,319,31,144)

static func room(level:int,x:int) -> String:
	match level:
		1:
			if x<820: return "sale"
			if x<1000: return "a"
			return "b" if x<1310 else "yard"
		2: return "c" if x<670 else "d"
		3: return "third"
		0: return "base"
		4: return "roof"
	return ""

static func room_name(level:int,x:int) -> String:
	return ROOMS.get(room(level,x),"已收纳")

static func decor(plan:String) -> bool:
	return PRODUCTS.has(plan) and plan!="cabinet"

static func layer(plan:String) -> String:
	return PRODUCTS[plan][2] if PRODUCTS.has(plan) else "floor"

static func title(plan:String) -> String:
	return PLANS[plan][0] if PLANS.has(plan) else PRODUCTS[plan][0]

static func width(plan:String,tier:int=1,product:=false) -> int:
	if decor(plan) or product and plan=="cabinet": return PRODUCTS[plan][3]
	if plan in ["purifier","grow","press","vat","distiller","locker"]: return 64 if tier<3 else 82
	if plan in ["stove","test_station","power","reclaim","packer","salvage"]: return 46
	return 54

# The first-floor workbenches and room C accept benchtop machines.
# A miniature appliance retains a walkable approach on the same floor.
static func benchtop(plan:String) -> bool:
	return PLANS.has(plan) and plan not in ["purifier","grow","press","vat","distiller","locker","rain"]

static func placed_width(plan:String,tier:int,product:bool,level:int,x:int) -> int:
	if benchtop(plan) and (level==1 and x>=820 and x<1310 or level==2 and x<670):
		return 10 if product else 20
	if level==2 and x>=670 and benchtop(plan): return mini(46,width(plan,tier,product))
	return width(plan,tier,product)

static func drawer_index(x:int) -> int:
	for i in COUNTER_SITES.size():
		if absi(COUNTER_SITES[i]-x)<=8: return i
	return -1

static func drawer_face(x:int) -> Rect2:
	# Compress the work positions into the three inset panels on the till.
	var index:=drawer_index(x)
	var centre:=504+index*80 if index>=0 else x
	return Rect2(centre-26,569,52,36)

static func upgrade_cost(plan:String, tier:int) -> Dictionary:
	if decor(plan): return {}
	if tier==1:
		if plan in ["purifier","strain","rain","distiller"]: return {"metal":2,"electronic":2,"filter":1}
		return {"metal":2,"electronic":1,"screw":2}
	if tier==2: return {"metal":3,"electronic":2,"seal":2,"energy":1}
	return {}

static func lines_for(plan:String,tier:int) -> Array:
	var lines:Array=PLANS[plan][4].duplicate()
	if plan=="grow" and tier>=2: lines.append("herbs")
	# Unlock once the workshop can meet the quality required by its buyers.
	if plan=="equipment" and tier>=2: lines.append("compass")
	if plan=="bench" and tier>=3: lines.append("receiver")
	if plan=="reclaim" and tier>=2: lines.append("echo")
	if plan=="equipment" and tier>=3: lines.append("travel_set")
	if plan=="still" and tier>=2: lines.append("tobacco")
	if plan=="press":
		if tier>=2: lines.append("flask")
		if tier>=3: lines.append("craft")
	if plan=="mill":
		if tier>=2: lines.append("musicbox")
		if tier>=3: lines.append("glass_ship")
	return lines

static func can_produce(plan:String,line:String,tier:int) -> bool:
	return PLANS.has(plan) and line in lines_for(plan,tier)

const KITCHEN_SIZE:=Vector2i(6,4)

static func cabinet_size(plan:String,tier:int)->Vector2i:
	if plan=="locker": return Vector2i(7+tier,6)
	if plan in COLD: return Vector2i(3+tier,4)
	return Vector2i(5+tier,4)

static func lot_capacity(unit:Dictionary,line:String) -> int:
	return unit.tier if line in PARALLEL_LINES else 1

# 先算这台机器一批的实收，再按同做的批数配料。工期和品质不叠加。
static func machine_recipe(unit:Dictionary,line:String,lots:=1) -> Dictionary:
	if lots<1 or lots>lot_capacity(unit,line): return {}
	var spec:=recipe(line,unit.tier)
	if line=="kits" and unit.plan=="reclaim" and unit.return_spring: spec.out.kit+=1
	if lots>1:
		for kind in spec.need: spec.need[kind]*=lots
		for kind in spec.out: spec.out[kind]*=lots
	return spec

static func recipe(line:String, tier:int) -> Dictionary:
	var data:Array=LINES[line]
	var req:Dictionary=data[0].duplicate()
	var out:Dictionary=data[1].duplicate()
	# Larger water drums hold four inputs. Dry lines upgrade the grade instead of duplicating stock.
	if tier>=2 and line in ["catch","strain","clean","distill"]:
		for kind in req:
			if kind!="energy": req[kind]*=2
		for kind in out: out[kind]*=2
	var duration:int=data[2]
	if tier>=2 and line in ["grain","grape","leaf","herbs"]: out[out.keys()[0]]+=tier-1
	if tier>=2 and line in ["lamp","lantern","parts"]: duration=1
	if tier>=2 and line=="power": out.energy=tier
	return {"need":req,"out":out,"days":duration,"quality":55+15*(tier-1),"weather":data.size()>3}

static func material_name(inv,kind:String) -> String:
	# 配方和投料处要区分处理工序，不能全沿用背包里未检测水的通用瓶名。
	return {"rainwater":"雨水","raw":"原水","distilled":"蒸馏水"}.get(kind,inv.info(kind).get("name",kind))

static func list_text(inv, need:Dictionary) -> String:
	var parts:=PackedStringArray()
	for kind in need: parts.append("%s ×%d"%[material_name(inv,kind),need[kind]])
	return "　".join(parts)

static func spans(expansions:Dictionary,plan:="") -> Array:
	var result:=INITIAL.duplicate(true)
	# Two more positions at the counter. Leave the clock, sign and doorway clear.
	if benchtop(plan):
		result=[[1,823,943],[1,1118,1230],[2,465,607],[2,686,943]]
	if plan in STORAGE:
		result=[[1,436,508],[1,567,641],[1,683,762]]+result.filter(func(zone):return zone[0]!=1 or zone[1]>=820)
	if decor(plan):
		result=[[1,823,949],[1,1122,1206],[2,465,607],[2,686,943]]
		if layer(plan) in ["rug","wall","ceiling","paper","boards"]:
			result.append([1,444,807])
	if expansions.has("third"): result.append([3,252,938])
	for key in expansions:
		var zone:Array=EXTRA[key].slice(4)
		if key=="ground" and benchtop(plan): zone[1]=1230
		var merged:=false
		for old in result:
			if old[0]==zone[0] and (old[2]==zone[1] or old[1]==zone[2]):
				old[1]=mini(old[1],zone[1])
				old[2]=maxi(old[2],zone[2])
				merged=true
				break
		if not merged: result.append(zone)
	return result
