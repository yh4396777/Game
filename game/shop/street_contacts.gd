extends RefCounted
## 同一个街坊在现场认人、在柜台收样。见面不会代替交易，也不会刷熟客进度。
const Cast=preload("res://core/cast.gd")
const SPOTS:={"R":815,"L":1040,"T":1040}
const FIRST:={
	"R":"我是雨巷邮局的。外堤新开了条邮路，路上没处歇脚。我们收点吃的和补袋子的料，给你留个地址？",
	"L":"听，里面还有杂音。旧港广播室正收修机子的零碎。你店里要是有，送个样来，我照价收。",
	"T":"昨夜又有人扛着湿被子来敲门。我得给旅店多添两张床。你铺子里若有合用的，我想买点。"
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
		if trade.dates.get(key,0)==s.day.day: return "今天那份我看过了。明天再谈吧，先把自家的货留够。"
		if s.harbor.trail.doors.get("laundry")=="smash": opening="巷东头那扇门碎了。隔着几排屋都听得见，你回来时留神些。"
		elif key=="R" and s.harbor.tide(s.day.day)=="east": opening="水都顶到井盖了。别从排水渠过去，轻装走高处。"
		elif key=="L" and s.harbor.trail.seen.has("pump"): opening="泵房那根管子上有新擦痕。往上爬的人多了，管箍可经不起重压。"
		else: opening="你来得正好，今天还缺几样东西。"
	if stage==3: return opening+"\n这回得要带你手艺的"+request[0]+"。"
	return opening+"\n"+"、".join(request)+"，有一样就好。"

static func accept(s,key:String) -> bool:
	if not near(s,key): return false
	if not knows_address(s,key):
		s.flow.flags["street_"+key]=true
		s.day.record("留下了"+s.local_trade.BONDS[key].name+"的送样地址。")
	return true
