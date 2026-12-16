extends RefCounted
## One unit per listing per game day. Never trust an old button's displayed price.
static var _directory := {}

static func contacts() -> Dictionary:
	if _directory.is_empty():
		_directory=JSON.parse_string(FileAccess.get_file_as_string("res://data/contacts.json"))
	return _directory

static func quote(s,number: String,kind: String) -> Dictionary:
	var contact: Dictionary=contacts().get(number,{})
	var offer: Array=contact.get("stock",{}).get(kind,[])
	if offer.is_empty() or s.inv.info(kind).is_empty(): return {}
	var price := int(offer[0])
	var key := "call-"+number+"-"+kind
	var reason := ""
	if s.flow.modern and s.shop_level()<2: reason="Lv.2 开通供应商"
	elif s.away() or s.day.shop=="open" or s.day.hour>=18 or s.day.pressure>=5: reason="白天歇业时送货"
	elif s.market.flags.get(key,0)==s.day.day: reason="今日售罄"
	elif s.day.cash<price: reason="还差 %d G"%(price-s.day.cash)
	else: reason=s.inv.room_for(kind,"bag")
	return {"price":price,"q":int(offer[1]),"source":contact.name,"key":key,"reason":reason}

static func purchase(s,number: String,kind: String,date: int) -> String:
	var offer:=quote(s,number,kind)
	if date!=s.day.day or offer.is_empty(): return "请重新询价"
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
