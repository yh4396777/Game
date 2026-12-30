extends RefCounted
## 背包按本档容量装货。水管看总重，排水渠看单件外形，三者分开判断。
const Equipment=preload("res://pack/field_gear.gd")
const BULKY:=["metal","wood","turntable","desk_fan","dynamo","field_dynamo"]
const PIPE_LOAD:=12000
const MEAL_BONUS:=2000
const GLOVE_BONUS:=3000
const FULL_PENALTY:=.24

static func burden(s) -> float:
	if not s.harbor.roaming or not s.away(): return 0.
	return smoothstep(.5,1.,s.inv.weight()/float(s.inv.limit()))

static func pace(s) -> float:
	return s.body.pace()*(1.-FULL_PENALTY*burden(s))

static func overload(s) -> bool:
	return s.inv.weight()>s.inv.limit()

static func bare_limit(s) -> int:
	if s.flow.modern and s.flow.stage=="trading" and s.body.food>=s.body.FOOD:
		return PIPE_LOAD+MEAL_BONUS
	return PIPE_LOAD

static func pipe_limit(s) -> int:
	return bare_limit(s)+(GLOVE_BONUS if Equipment.ready(s.inv,"手套","gloves") else 0)

static func blocked_drain(s,extra:Dictionary={}) -> String:
	for item in s.inv.items.values():
		if item.loc=="bag" and item.kind in BULKY:
			return _blocked(s,item)
	return _blocked(s,extra) if extra.get("kind") in BULKY else ""

static func _blocked(s,item:Dictionary) -> String:
	return "%s塞不进排水渠。放回原处，或改走门。"%s.inv.info(item.kind).name

static func preview(s,item:Dictionary) -> String:
	if not s or not s.harbor.roaming or not s.away() or item.is_empty(): return ""
	var in_bag:bool=item.loc=="bag"
	var before:int=s.inv.weight()
	var after:int=before if in_bag else before+s.inv.grams_of(item)
	if not in_bag and after>s.inv.limit(): return "背包还差 %d 克余量。"%(after-s.inv.limit())
	var pipe:=pipe_limit(s)
	var large:bool=item.kind in BULKY
	var heavy:bool=after>pipe and (large or before<=pipe)
	if large and heavy: return "%s过不了排水渠，水管也超重。"%s.inv.info(item.kind).name
	if large: return "%s塞不进排水渠。"%s.inv.info(item.kind).name
	if heavy: return "拿上它，背包就超过水管限重 %d kg。"%int(pipe/1000.)
	return ""

static func preview_all(s,stock:Array) -> String:
	if not s or not s.harbor.roaming or not s.away(): return ""
	var weight:int=s.inv.weight()
	for item in stock:
		if item.kind in BULKY: return preview(s,item)
		weight+=s.inv.grams_of(item)
	var pipe:=pipe_limit(s)
	if weight>pipe and s.inv.weight()<=pipe:
		return "全拿上会超过水管限重 %d kg。"%int(pipe/1000.)
	return ""

## 普通箱柜要先按各自的开法打开。已拆的设备没有箱柜，站在原物旁打开背包。
static func can_return(s,item:Dictionary,opened:String) -> bool:
	if not s or not s.harbor.roaming or not s.run.active(s) or s.run.carrying(): return false
	if item.get("loc")!="bag" or item.home=="": return false
	var origin:Array=s.inv.field.sources.get(item.id,[])
	if origin.size()!=4 or origin[0]!=item.home: return false
	var room:String=s.inv.field.room(item.home)
	var machine:bool=s.harbor.TrailRun.Receptacles.kind(item.home)=="salvage"
	if item.kind not in BULKY and not machine: return false
	if opened!=item.home and (opened!="bag" or not machine): return false
	var at:Array=load("res://world/locations.gd").get_map(s).get(room,[])
	return not at.is_empty() and s.harbor._close(s,at[0],at[1])

static func put_back(s,id:String,opened:String) -> String:
	var item:Dictionary=s.inv.items.get(id,{})
	if not can_return(s,item,opened): return "回到拿货的地方再放。"
	var origin:Array=s.inv.field.sources[id]
	return s.inv.move(id,origin[0],origin[1],origin[2],origin[3])
