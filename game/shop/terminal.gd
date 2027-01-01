extends RefCounted
## One unit per listing per game day. Never trust an old button's displayed price.
static var _directory := {}

static func contacts() -> Dictionary:
	if _directory.is_empty():
		_directory=preload("res://core/content.gd").table("contacts")
	return _directory

const PORT_NUMBER:="6823017"

# 每领出一件，实物入柜或入包后才从配送箱销掉对应单行。查价、付钱和送达都不能产生这个差额。
static func took_delivery(s)->bool:
	return s.flow.supply_serial>s.flow.deliveries.size()

static func known(s,code:String) -> bool:
	if not s.flow.modern: return contacts().has(code)
	var flags:Dictionary=s.flow.flags
	if code=="5730914": return flags.has("mobile")
	if code==s.pickup.NUMBER: return s.pickup.news_on>0
	if code==PORT_NUMBER:
		return flags.has("port") or s.trade.clues.has("number") or flags.has("reply") and flags.get("asked_port",false)
	# 阿莫斯介绍的旧街摊一直用 01。港口分机来自供货人或收过的金燕子送货单。
	if code=="01": return true
	if s.flow.rank<2 or not (flags.get("port",false) or took_delivery(s)): return false
	if code=="05": return s.day.day>=3
	return code in ["02","03","04"]

static func quote(s,number: String,kind: String) -> Dictionary:
	if s.flow.modern: return {}
	var contact: Dictionary=contacts().get(number,{})
	var offer: Array=contact.get("stock",{}).get(kind,[])
	if offer.is_empty() or s.inv.info(kind).is_empty(): return {}
	var price := int(offer[0])
	var key := "call-"+number+"-"+kind
	var reason := ""
	if s.away() or s.day.shop=="open" or s.day.hour>=18 or s.day.pressure>=5: reason="白天歇业时送货"
	elif s.market.flags.get(key,0)==s.day.day: reason="今日售罄"
	elif s.day.cash<price: reason="还差 %d G"%(price-s.day.cash)
	else: reason=s.inv.room_for(kind,"bag")
	return {"price":price,"q":int(offer[1]),"source":contact.name,"key":key,"reason":reason}

static func purchase(s,number: String,kind: String,date: int) -> String:
	var offer:=quote(s,number,kind)
	if date!=s.day.day or offer.is_empty(): return "上回的价钱不作数了，得再问问。"
	if offer.reason!="": return offer.reason
	var id: String=s.inv.add(kind,"bag",offer.q,offer.source)
	if id=="": return "背包放不下"
	if not s.day.post(-offer.price,"采购",offer.source,kind,1):
		s.inv.remove(id)
		return "余额不足"
	s.inv.items[id].cost=offer.price
	s.market.flags[offer.key]=date
	s.day.record("购入%s · %s −%d G"%[s.inv.info(kind).name,offer.source,offer.price])
	return ""
