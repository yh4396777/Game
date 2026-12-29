extends RefCounted
## 老雷只记眼下这趟货，以及路上遇到的人。翻手记不触发介绍、结算或出发。
const Coast=preload("res://shop/coastal.gd")
const Local=preload("res://shop/street_trade.gd")
const People=preload("res://raid/wing_people.gd")
const Cases=preload("res://raid/wing_cases.gd")
const Relative=preload("res://core/relative_time.gd")
const WATER:=["water","water_small","water_large"]

static func update(s,book) -> void:
	# 柜台上卖掉的那罐牛肉也会被邮局看中。头一晚先留住首客的结果。
	if s.trade.memories.get("first",{}).get("date",0)==s.day.day and s.day.raid=="fresh": return
	var route:=_route(s)
	if route!="":
		for note in book.records:
			if note.title=="临街的小店":
				note.body=route
				if s.coast.pennants.size()<Coast.TIDES.size():
					note.body+="\n\n我跟阿莫斯替上城押了半辈子货，西巷一瓶水也分不着。妈这间铺子得有条自己的货路。"
				break
	var watch:=_watch(s)
	if watch!="": book._add("守夜的人",watch,"","","","主线")

static func _route(s) -> String:
	var c=s.coast
	if c.voyage:
		var v:Dictionary=c.voyage
		var next:Dictionary=v.rows[v.paid]
		var last:Dictionary=v.rows[v.paid-1] if v.paid else {}
		var start:="从西巷装的货，已经交给船行了。"
		if last: start=Coast.PORTS[last.port].name+"签了收条，那一笔钱到手了。"
		return start+"还等%s签收%s。这笔钱，眼下还不能算进明天的货本。"%[Coast.PORTS[next.port].name,s.inv.info(next.kind).name]
	if c.receipt:
		var line:String=Coast.PORTS[c.receipt.route[-1]].name+"也签了收条。" if c.receipt.route.length()>1 else "船回港了，货款也收齐了。"
		if c.receipt.won: line="新航旗挂上了，船也回了港。"
		return line+"回程只捎一份。等店里空下来，得拿手机挑一样巷里用得着的。"
	if c.pennants:
		if c.mode=="": return "头一面航旗绣的是咱铺子的名。船行等我拿主意，往后替人捎信，还是载着展品走？这回签了字，船籍就定了。"
		var course:="替沿岸的人捎信" if c.mode=="mail" else "载着展品跑巡展"
		if c.pennants.size()==Coast.TIDES.size():
			var last:="船模上六面旗都挂满了。咱家的船%s，六种潮水都走过了。\n\n妈，我把西巷写上货单了。\n发货人那栏有咱家，收货人那栏也有。"%course
			if s.water_book.read_result:
				last+="\n\n石师傅搬走以后，送货的还在往库房跑。他现在睡的地方，填哪条街？" if s.water_book.filing=="full" else "\n\n周婶的缝纫机还押着。我撕了张空货单，试着给她算一算，得缝多少条背带才赎得回来。"
			return last
		return "老船往后%s。船模上还空着旗杆。换个没跑成过的潮序，给三家各备件过硬的货，才好再添面旗。"%course
	if c.trips:
		var count:int=c.stamps.size()
		if s.flow.rank==7: return "船从西巷出去，又带着货回来。要让三家在一面航旗上签字，三件货都得拿得出手，靠岸的次序也得顺着潮水。"
		return "从前押完一车货，两手空空回来。这趟有了回程货。收货簿上已经有%d处港口盖过章，下一船装什么，先看看那边缺的东西。" % count
	var water:=_water(s)
	if water!="": return water
	var key:=_partner(s)
	if key!="": return _sample(s,key)
	if s.flow.flags.has("port"):
		if s.flow.rank<2: return "港口那头认得我的电话了，小铺子眼下还得去旧街补货。先让下夜班的到我这儿能买着水。"
		return "港口那头肯接单了。打烊后几家的货能凑一箱。净水得给西巷留个位置。"
	if s.harbor.trail.seen.size()>1:
		return "雾里能背多少，得看这条坏腿。街坊缺什么，我就捡什么。夜里出门，要是铺子外头还有人，正好问一句。"
	return ""

static func _water(s) -> String:
	# 运单、实物和成交各自有据。送到楼下的货还不算进了柜，更不等于卖出去。
	if not s.flow.supply_serial: return ""
	for kind in WATER:
		var sold:Dictionary=s.market.best.get(kind,{})
		if sold.get("day",0)==s.day.day and sold.source.begins_with("港口配送 · "):
			return "今天%s从咱铺子买走了港口送来的水。得从这笔钱里分点出来，好接着进。往后下夜班的人，能少绕两条街。"%sold.buyer
	var eta:=0
	for row in s.flow.deliveries:
		if row.kind in WATER and (eta==0 or row.eta<eta): eta=row.eta
	if eta:
		if eta>s.day.day: return "给西巷订的水，钱先付了。单子上估摸%s到。眼下吃饭还得靠店里剩的货。"%Relative.when(eta,s.day.day)
		return "港口那批水送到一楼配送箱了。给上城押车的时候，哪想过有一天轮到我在自家门口卸货。"
	for item in s.inv.owned():
		if item.kind not in WATER or not item.origin.begins_with("港口配送 · "): continue
		if not s.inv.sellable(item) or not Coast.free_stock(s,item) or item.get("lock",false) or Coast.Advice.warning(s,item)!="": continue
		if item.proof==0: return "港口的水到手了。以前有人在厂门口验货。如今人家管我叫一声老板，水能不能喝，得我自己测过才敢卖。"
		if s.inv.proof_floor(item)<60: continue
		return "港口的水测过了，能喝。下夜班的来买，咱也有货敢应一声了。自己今晚喝的那份，还得先留出来。"
	return ""

static func _partner(s) -> String:
	# 同日先记走得最远的一户，再按固定顺序。认识收货人不等于已经成交。
	var best:=""
	var a=s.local_trade
	for k in Local.BONDS:
		if not a.progress.has(k) and not s.flow.flags.get("street_"+k,false): continue
		var date:int=a.dates.get(k,0)
		if best=="" or date>a.dates.get(best,0) or (date==a.dates.get(best,0) and a.progress.get(k,0)>a.progress.get(best,0)): best=k
	return best

static func _sample(s,k:String) -> String:
	var a=s.local_trade
	var row:Dictionary=Local.BONDS[k]
	var step:int=a.progress.get(k,0)
	if step==4:
		var note:String=row.name+"肯拿自己的名声替我向外港作保。"
		if s.flow.rank<3: return note+"等小铺子扩成社区杂货铺，才够得上船行一批货。"
		return note+"自家的货也能上船了。打烊后看看沿海货运，挑一件能挣回运费的。"
	if step==3:
		var sample:String={"L":"一台能听清港务台的收音机","R":"一件做工扎实的雨衣","T":"一台开到高档也安静的台扇"}[k]
		return "%s想看看我的手艺，点名要%s。做好了，往外港送货才有人肯替我作保。"%[row.name,sample]
	if step==1 and not a.claimed.has(k):
		return "%s看过咱店的货，给我留了%s。打烊后在手机上翻翻街坊生意，能把这份样料领回来。"%[row.name,s.inv.info(row.gift).name]
	var start:String=row.name+("留下了送样地址。" if step!=1 else "看过咱铺子的货。")
	if a.dates.get(k)==s.day.day: return start+"今天的样他们收过了。下回得留意"+s.inv.info(row.needs[step][0]).name+"。"
	for item in a.stock(s,k):
		if item.get("lock",false) or Coast.Advice.warning(s,item)!="": continue
		var place:String=item.origin.get_slice(" · ",0)
		var t=s.harbor.trail
		var source:="手头的"
		if t.seen.keys().any(func(id): return t.SEGMENTS[id].name==place): source="从"+place+"带回的"
		var when:="下回" if a.remaining(s)<=0 or not s.coast.available(s) else "这会儿"
		return start+source+s.inv.info(item.kind).name+"，他们正收。自己用的留够，"+when+"就能托跑腿送个样，当场结钱。"
	return start+"他们正收"+s.inv.info(row.needs[step][0]).name+"。货架上有了余货，歇业时就能托跑腿送个样，挣点进货钱。"

static func _watch(s) -> String:
	var h=s.harbor
	var t=h.trail
	var here:String=t.at if h.roaming and h.area=="street" else ""
	if here!="" and t.road: return _road(s)
	if here=="laundry" and not t.doors.has("laundry"):
		return "这道钉板门从里头闩着。我要是值夜，听见有人撞门，也得抄家伙。轻装能攀水管绕过去，犯不着跟人结仇。"
	if here=="pump" and s.run.patrols.any(func(p): return not p.gone):
		if t.doors.get("laundry")=="smash": return "我撞坏了晾衣巷的门。老泵房就靠那道门挡人，值夜的听见动静当然要拦。我只想带点料回家，能绕就绕。"
		return "老泵房的水管子都拿内胎缠了三层。值夜的在看泵。门没撞坏，人家也就由我过去。"
	if here in ["drydock","silo"] or (h.roaming and h.area=="depot"):
		var dock:="码头交班得对得上人和货。"
		if h.registered: dock+="我在册，外头的岗认得我。"
		elif People._worker(s): dock+="那位港口工人认得我，外头的岗能放行。"
		elif here=="silo": dock+="粮仓外头的人守的是粮，我过路，他们没拦。"
		else: dock+="他们不认得我，换我当班也得拦。找个做过买卖的本地工人，兴许能给我认个脸。"
		if h.area=="depot" and s.level==2 and s.run.patrols.any(func(p): return p.floor==2 and not p.gone):
			dock+="二楼还有人守着，得另想办法。"
		return dock
	var mill:bool=(int(t.cases.get("mill",0))&1)!=0
	var salon:=Cases.solved(t.cases.get("salon",0))
	if h.roaming:
		var wing:String=t.current().get("wing","") if here!="" else ""
		mill=mill and (wing=="mill" or h.area=="factory")
		salon=salon and (wing=="salon" or h.area=="club")
	if salon and (not People._contract(s) or not mill):
		var list:="名单旁边有张收债人的回条。他在侧廊堵拿名单的人，送货的能过。"
		if not People._contract(s): return list+"我手里没这家的单子。绕开他，总比拿这条坏腿跟人拼强。"
		if int(t.sources.get("salon",0))&Cases.SPOKEN: return list+"侍者让我走员工门。管家的玻璃船还没交，我有单子作证。"
		return list+"管家那张玻璃船的单子还在办。我也算送货的，能跟值夜的说上话。"
	if mill:
		var badge:="工单上写着，带工牌的一个也别放出去。拆机队急着拦人，怕是跟那块烧过的工牌有关。"
		if People._served(s,"engineer"):
			if int(t.sources.get("mill",0))&Cases.SPOKEN: return badge+"退休工程师在我铺子买过东西。他说，拆机队那边由他去讲。"
			return badge+"退休工程师跟我做过买卖，认得我这张脸。碰上他，兴许能请他替我说句话。"
		if s.trade.memories.has("engineer"): return badge+"来过店里的退休工程师兴许认得他们。下回他上门，得看看他缺什么。"
		return badge+"硬闯不值。得有个跟我做过买卖的老厂工肯替我说句话。"
	return ""

static func _road(s) -> String:
	# 有岗才谈守什么，夹层的方向取自眼前这段街的真实剖面。
	var h=s.harbor
	var t=h.trail
	var r:Dictionary=t.road
	if not s.run.patrols.any(func(p):return not p.gone): return ""
	if s.run.patrols.any(func(p):return not p.gone and p.peaceful):
		return h.title()+"还有人值夜。他看他的门，我走我的路。熬一宿都指着那点工钱，谁也犯不着动手。"
	var post:String=[
		"这条街的货按件交班。夜里有人背着大包穿过去，换我值班也得拦下来问问。",
		"装卸班得把料场看住。没人给我认脸，我背着包往里走，像是来顺铁件的。",
		"机修班得看着零件，少一件就有车开不出去。要是有个熟工认得我就好了。",
		"这里夜里也有人送货。看门的要认单子，我说自己开店可没用。",
		"堤上靠信号交班。还没接到报平安的消息，值夜的哪敢放生人过去。"
	][r.line]
	var site:String=h.TrailRun.Yards.find_site(r.line,r.index)
	if t.breaches.has(site): post="我弄断了这儿的卡扣，值夜的赶来守着。这下就算认得我也得拦。"
	var deck:Dictionary=h.TrailRun.Decks.profile(r,r.index)
	if deck:
		var side:="上头" if deck.offset>0 else "底下"
		if s.level==h.TrailRun.Decks.street(s): post+="街面上有人守，"+side+"那层能绕。"
		else: post+="从"+side+"这层走，正好跟他错开。"
	return "在%s碰见了巡街的。"%h.title()+post
