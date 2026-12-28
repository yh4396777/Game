extends RefCounted
const Mods=preload("res://pack/weapon_mods.gd")
## 品质决定交易，耐久随物件编号继承。只有确实获益的动作才磨损。
const LIMIT:={"fire_axe":24,"slug_pistol":36,"boots":40,"cap":12,"raincoat":32,"gloves":16}
const EFFECT:={
	"fire_axe":"短柄斧能打得更远，也能砍断低处的搭扣。起手慢，落斧有响声。",
	"slug_pistol":"远处耗一发气枪弹，贴身用握把。可击断外露卡扣。",
	"boots":"侧闪少耗 2 点体力。",
	"cap":"受撞时少损失 5 点体力，伤势不减。",
	"raincoat":"雨夜在街上侧闪再省 1 点体力。",
	"gloves":"攀水管多背 3 kg。超过徒手限重才磨损（平时 12 kg，吃饱 14 kg）。",
	"compass":"长街上指针偏向最近的返程站台。",
	"flashlight":"照清暗处。巡逻也更容易发现灯光。"
}
const STOCK:=["fire_axe","boots","gloves","slug_pistol","cap","raincoat","compass","flashlight"]

static func valid(item:Dictionary) -> bool:
	if not Mods.valid(item): return false
	if not item.has("uses_left"): return true
	var n=item.uses_left
	return LIMIT.has(item.get("kind")) and typeof(n) in [TYPE_INT,TYPE_FLOAT] and n>=0 and n<=LIMIT[item.kind] and n==int(n)

static func left(item:Dictionary) -> int:
	return int(item.get("uses_left",LIMIT.get(item.get("kind"),1)))

static func worn(inv,slot:String) -> Dictionary:
	var it:Dictionary=inv.items.get(inv.equipped.get(slot,""),{})
	return it if it.get("loc")=="worn" else {}

static func ready(inv,slot:String,kind:String) -> bool:
	var it:=worn(inv,slot)
	return it.get("kind")==kind and left(it)>0

static func spend(inv,slot:String,kind:String) -> bool:
	if not ready(inv,slot,kind) or not LIMIT.has(kind): return false
	var it:=worn(inv,slot)
	it.uses_left=left(it)-1
	return true

static func detail(it:Dictionary) -> String:
	if not EFFECT.has(it.kind): return ""
	var effect:String=EFFECT[it.kind]
	if it.get("braided",false): effect="能抓牢湿锚链，每次磨损 1 点。攀水管时可多背 3 kg。"
	if it.get("printed",false): effect="西潮可过沥水台泄水管，优先用雨靴。雨夜侧闪再省 1 点体力。"
	if not LIMIT.has(it.kind): return effect
	var mod:=Mods.detail(it)
	var state:="耐久 %d/%d　%s"%[left(it),LIMIT[it.kind],effect if left(it)>0 else "已损坏，回店后在背包里修理。"]
	return state if mod=="" else state+"　"+mod

static func fee(s,it:Dictionary) -> int:
	if not s or s.away() or not LIMIT.has(it.get("kind")) or it.get("loc")!="bag" or it.home!="": return 0
	if it.get("order","")!="" or not it.get("order_tags",[]).is_empty(): return 0
	var fraction:=1.-left(it)/float(LIMIT[it.kind])
	return ceili(s.inv.info(it.kind).price*.28*fraction)

static func repair(s,id:String,quote:int) -> String:
	if not s: return "回店后再修。"
	var item:Dictionary=s.inv.items.get(id,{})
	if quote<=0 or quote!=fee(s,item) or s.ending or s.flow.report: return "这次没修成，再看看修理费。"
	if not s.day.post(-quote,"修理","修理"+s.inv.info(item.kind).name): return "现金不足。"
	item.erase("uses_left")
	s.changed()
	return ""
