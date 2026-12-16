extends RefCounted
## Permanent plans and recipes. Each receipt describes one real batch in a machine.
## Plans: title, shop tier, price, materials for one instance, available lines.
const PLANS := {
	"rain":["雨水收集器",1,120,{"metal":1,"pipe":1},["catch"]],
	"strain":["雨水过滤器",1,180,{"pipe":1,"filter":1,"seal":1},["strain"]],
	"purifier":["工业净水设备",3,800,{"metal":4,"pipe":3,"electronic":2,"seal":1},["distill","clean"]],
	"grow":["自动植物培养设备",2,450,{"wood":2,"pipe":1,"electronic":1},["grain","grape","leaf"]],
	"stove":["蒸煮锅",1,240,{"metal":2,"seal":1},["meal"]],
	"vat":["发酵罐",2,480,{"metal":2,"pipe":1,"seal":1},["beer","wine"]],
	"mill":["木工台",2,320,{"wood":2,"screw":2},["boat","chime"]],
	"press":["金属压床",2,460,{"metal":3,"screw":2},["plate","tin"]],
	"still":["提取精制台",3,650,{"metal":2,"pipe":2,"filter":1},["refine","extract"]],
	"bench":["电子装配台",3,690,{"metal":2,"wire":1,"electronic":1},["lamp","lantern","parts"]],
	"power":["供能机",2,340,{"metal":1,"wire":2,"coil":1},["power"]],
	"reclaim":["拆解分拣台",1,210,{"wood":2,"screw":1},["radio","umbrella"]],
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
	"meal":[{"grain":1,"water":1},{"meal":2},1],
	"beer":[{"grain":2,"water":1},{"beer":2},3],
	"wine":[{"grape":2,"water":1},{"wine":2},5],
	"boat":[{"wood":2,"cloth":1},{"sailboat":1},2],
	"chime":[{"wood":1,"cord":1,"lens":1},{"chime":1},2],
	"plate":[{"tin":2,"energy":1},{"metal":1},2],
	"tin":[{"metal":1},{"tin":2},1],
	"refine":[{"chem":1,"distilled":1},{"medicine":1},2],
	"extract":[{"leaf":2,"distilled":1},{"chem":1},2],
	"lamp":[{"electronic":1,"wire":1,"bulb":1},{"lamp":1},2],
	"lantern":[{"tin":1,"bulb":1,"cell":1},{"lantern":1},2],
	"parts":[{"wire":1,"coil":1},{"electronic":1},2],
	"power":[{"cell":1},{"energy":1},1],
	"radio":[{"scrap_radio":1},{"wire":1,"coil":1},1],
	"umbrella":[{"umbrella":1},{"cloth":1,"spring":1},1],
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
const INITIAL := [[1,1122,1206],[2,817,943]]
const FLOORS := ["地下室","一楼","二楼","三楼","屋顶"]
const ROOF_PLANS := ["rain","strain","purifier"]
const GUTTER_X := 570
const PAD_X := 1240
const LADDER := Rect2(1268,319,31,144)

static func upgrade_cost(plan:String, tier:int) -> Dictionary:
	if tier==1:
		if plan in ["purifier","strain","rain"]: return {"metal":2,"electronic":2,"filter":1}
		return {"metal":2,"electronic":1,"screw":2}
	if tier==2: return {"metal":3,"electronic":2,"seal":2,"energy":1}
	return {}

static func recipe(line:String, tier:int) -> Dictionary:
	var data:Array=LINES[line]
	var req:Dictionary=data[0].duplicate()
	var out:Dictionary=data[1].duplicate()
	# Larger water drums hold four inputs. Dry lines upgrade the grade instead of duplicating stock.
	if tier>=2 and line in ["catch","strain","clean","distill"]:
		for kind in req:
			if kind!="energy": req[kind]*=2
		for kind in out: out[kind]*=2
	return {"need":req,"out":out,"days":data[2],"quality":55+15*(tier-1),"weather":data.size()>3}

static func list_text(inv, need:Dictionary) -> String:
	var parts:=PackedStringArray()
	for kind in need: parts.append("%s ×%d"%[inv.info(kind).get("name",kind),need[kind]])
	return "　".join(parts)

static func spans(expansions:Dictionary) -> Array:
	var result:=INITIAL.duplicate(true)
	for key in expansions:
		var zone:Array=EXTRA[key].slice(4)
		var merged:=false
		for old in result:
			if old[0]==zone[0] and (old[2]==zone[1] or old[1]==zone[2]):
				old[1]=mini(old[1],zone[1])
				old[2]=maxi(old[2],zone[2])
				merged=true
				break
		if not merged: result.append(zone)
	return result
