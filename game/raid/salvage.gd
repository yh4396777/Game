extends RefCounted
## 一台旧物只有一件能取下的料。库存保管原件、原格、日戳及撤回，镜头只记这次手势。
const HOLD:=1.5
const PARTS:={
	"canvas":{"name":"篷布辊","verb":"裁下布边","src":Rect2(15,29,345,301),"use":"可裁成布贴，修补手套和雨衣。"},
	"camera":{"name":"老式相机","verb":"旋下镜片","src":Rect2(420,11,233,337),"use":"玻璃片能做手电筒的灯罩。"},
	"winch":{"name":"系缆绞盘","verb":"解下余绳","src":Rect2(735,25,345,304),"use":"配布贴能缝系缆手套，抓紧湿滑的锚链。"},
	"saw":{"name":"修船锯架","verb":"抽出木板","src":Rect2(1087,43,361,287),"use":"木板能用来扩建铺子。"},
	"vise":{"name":"锻工台钳","verb":"松开钳口","src":Rect2(0,383,358,320),"use":"能撬开钉板门，少惊动些人。"},
	"sewing":{"name":"脚踏缝纫机","verb":"剪下余料","src":Rect2(385,355,314,349),"use":"能裁成布贴，也能拿来做修理包。"},
	"punch":{"name":"老式打票机","verb":"卸下发条","src":Rect2(770,360,254,344),"use":"发条可以带回铺里卖。"},
	"fan":{"name":"旧风机","verb":"取出滤片","src":Rect2(1080,361,356,342),"use":"配上布料，能做备用滤芯。"},
	"cart":{"name":"行李车","verb":"取出洗衣皂","src":Rect2(14,715,337,363),"use":"洗衣皂可以摆上货架。"},
	"float":{"name":"退役救生圈","verb":"解下旧绳","src":Rect2(394,715,280,362),"use":"配上布贴，能缝一双线手套。"},
	"spool":{"name":"废缆线盘","verb":"抽出铜线","src":Rect2(716,734,363,332),"use":"和布料、螺丝一起做修理包。"},
	"cells":{"name":"值班电池架","verb":"拔下电池","src":Rect2(1094,727,344,346),"use":"手电筒和收音机都能用。"}
}

static func bounds(style:String,foot:Vector2) -> Rect2:
	var size:Vector2=PARTS[style].src.size
	size*=89./maxf(size.x,size.y)
	return Rect2(foot-Vector2(size.x*.5,size.y),size)

static func available(s,loc:String) -> Dictionary:
	var h=s.harbor
	if not h.roaming or h.area!="street" or h.trail.road or not s.run.active(s) or s.run.carrying(): return {}
	var row:Dictionary=h.trail.current()
	if loc=="" or row.bin!=loc or h.TrailRun.Receptacles.kind(loc)!="salvage": return {}
	if not h._close(s,row.box,h.TrailRun.Layout.sections[row.id].box): return {}
	var stock:Array=s.inv.list_at(loc)
	return stock.front() if stock else {}

static func loose(s,loc:String) -> Dictionary:
	var id=s.inv.field.loose.get(loc)
	if id==null: return {}
	var item:Dictionary=s.inv.items.get(id,{})
	return item if item.get("loc")==loc else {}

static func title(s,item:Dictionary) -> String:
	return preload("res://shop/landed_goods.gd").title(item,s.inv.info(item.kind).name)

static func use_for(s,item:Dictionary,style:String) -> String:
	var kept:=preload("res://shop/landed_goods.gd").kept_quality(item,s.inv.bag_tier)
	var need:=preload("res://shop/find_order.gd").for_piece(s,item,kept)
	if need:
		if not need.fits: return "%s至少要 %d 分。"%[need.name,need.q]
		return "%s的订单还差 %d 件。"%[need.name,need.need]
	var wanted:=preload("res://shop/street_prices.gd").wanted(s,item.kind)
	if wanted!="": return wanted
	for key in s.local_trade.BONDS:
		if not preload("res://shop/street_contacts.gd").knows_address(s,key): continue
		var partner:Dictionary=s.local_trade.BONDS[key]
		if s.local_trade.dates.get(key,0)!=s.day.day and s.local_trade.eligible(key,item):
			return partner.name+"正在收这种货。"
	if style in ["canvas","sewing"]:
		return "明天主柜散客加价\n布料 +%d G　裁成布贴 +%d G"%[s.flow.counter_book.RAW_PAY,s.flow.counter_book.MADE_PAY]
	if style=="punch" and s.facilities.units.values().any(func(u):return u.plan=="reclaim" and u.level>=0 and not u.return_spring):
		return "这根发条能装到分拣台上，每批多做一份修理包。"
	return PARTS[style].use

static func take(s,loc:String,uid:String,quiet:bool) -> String:
	var item:=available(s,loc)
	if uid=="" or item.get("id")!=uid: return "架上已经没有这件东西了。"
	var lift:bool=s.inv.field.loose.get(loc)==uid
	var error:String=s.inv.move(uid,"bag")
	if error!="": return error
	if not quiet and not lift: s.run.noise(s.feet.x,s.level)
	return ""
