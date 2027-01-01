extends RefCounted
## 同一个街坊在街头认人、在柜台看货。见面不会代替交易，也不会刷熟客进度。
const Cast=preload("res://core/cast.gd")
const SPOTS:={"R":815,"L":1040,"T":1040}
const FIRST:={
	"R":"我送外堤的信。你那儿顺路吗？想捎点货。",
	"L":"退了休，广播室还找我修机器。店在哪儿？",
	"T":"夜船一到，旅店就住满了。你铺子远吗？"
}

static func active(s) -> bool:
	var h=s.harbor
	return s.flow.stage=="trading" and s.away() and h.roaming and h.area=="street" and h.trail.at==h.trail.HOME and h.trail.road.is_empty()

static func visitors(s) -> Array:
	return ["R","T" if s.harbor.tide(s.day.day)=="east" else "L"] if active(s) else []

static func places(s) -> Dictionary:
	var result:={}
	for key in visitors(s):
		var who:String=s.local_trade.BONDS[key].partner
		result["street_contact_"+key]=[SPOTS[key],1,Cast.name_for(who)]
	return result

static func near(s,key:String) -> bool:
	return key in visitors(s) and s.harbor._close(s,SPOTS[key]) and s.harbor.trail.People.can_talk(s)

# 合作伙伴也可能在收货或修理后亲自留下过地址。
static func knows_address(s,key:String) -> bool:
	return s.flow.flags.get("street_"+key,false) or s.market.partners.has(s.local_trade.BONDS[key].partner)

static func line(s,key:String) -> String:
	var trade=s.local_trade
	var stage:int=trade.stage(key)
	var request:PackedStringArray=[]
	for kind in trade.BONDS[key].needs[stage]: request.append(s.inv.info(kind).name)
	var opening:String=FIRST[key]
	if knows_address(s,key):
		if trade.dates.get(key,0)==s.day.day: return "今天买的还没拆呢。下回到你店里再挑。"
		if s.harbor.trail.doors.get("laundry")=="smash": opening="巷东头那扇门碎了。隔着几排屋都听得见，你回来时留神些。"
		elif key=="R" and s.harbor.tide(s.day.day)=="east": opening="水都顶到井盖了。别从排水渠过去，轻装走高处。"
		elif key=="L" and s.harbor.trail.seen.has("pump"): opening="泵房那根管子上有新擦痕。往上爬的人多了，管箍可经不起重压。"
		else: opening="下回经过西巷，我进店看看。"
	if stage==3: return opening+"\n"+{"L":"收音机得听得清港务台。","R":"要件不漏雨的，品质得有七十五。","T":"台扇拧到高档也得安静。"}[key]
	return opening+"\n"+"、".join(request)+"，有一样就好。"

static func accept(s,key:String) -> bool:
	if not near(s,key): return false
	if not knows_address(s,key):
		s.flow.flags["street_"+key]=true
		s.day.record("我把西巷九号的门牌告诉了"+Cast.name_for(s.local_trade.BONDS[key].partner)+"。")
	return true
