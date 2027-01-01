extends RefCounted
const Equipment=preload("res://pack/field_gear.gd")
const Goods=preload("res://pack/consumables.gd")
const FindGrade=preload("res://raid/find_grade.gd")
const Advice=preload("res://shop/transfer_advice.gd")
const Relative=preload("res://core/relative_time.gd")
## 旧货商只看拿到现场的物件。交割后离开人物库存，赎回时沿用原编号。
const STOCK:=["disc_night","disc_boat","flashlight","lamp","clock","scrap_radio"]
const RECORD_PRICE:={"turntable":56,"disc_night":85,"disc_boat":95,"flashlight":18}
const TAKES:=["disc_night","disc_boat","flashlight","lamp","clock","scrap_radio","cup","cloth","umbrella","tin","desk_fan","port_tone","cell","wine","glass_ship","spring","coil","flask","coffee"]
const ROUTE:="废线商街的检票亭旁，下站台西阶。过了换轨岔口，往右到夜市站台，进废线夜市。"
const SPAN:=3
var lots:={}
var sold_on:=-1
var coffee_bought:=0
var sold_today:={}
var visited:=false
const COFFEE_LIMIT:=3
const COFFEE_PRICE:=100

func dump() -> Dictionary:
	return {"lots":lots.duplicate(true),"sold_on":sold_on,"coffee_bought":coffee_bought,"sold_today":sold_today.duplicate(),"visited":visited}

func _valid_sale(id:Variant,s)->bool:
	if not id is String or not id.begins_with("stock-"): return false
	var stamp:String=id.get_slice("-",1)
	if not stamp.is_valid_int() or stamp.to_int()<=0 or str(stamp.to_int())!=stamp: return false
	if s and s.day.day!=stamp.to_int(): return false
	var tail:String=id.trim_prefix("stock-"+stamp+"-")
	if tail.begins_with("record-"): return RECORD_PRICE.has(tail.trim_prefix("record-"))
	# 只有当天实际摆出的格位才可以售罄。手电即使轮到装备架，也只认原来的寄售号。
	if tail.length()!=1 or not tail.is_valid_int() or tail.to_int()>=9: return false
	if not s: return true
	if not s.flow.modern: return false
	var goods:=_daily_goods(s,RandomNumberGenerator.new())
	return tail.to_int()<goods.size() and goods[tail.to_int()] not in RECORD_PRICE

func restore(data:Dictionary,s=null) -> bool:
	if not data.get("visited") is bool: return false
	var stamp=data.get("sold_on")
	var bought=data.get("coffee_bought")
	if not data.get("sold_today") is Dictionary: return false
	for key in data.sold_today:
		if not _valid_sale(key,s) or not data.sold_today[key] is bool or not data.sold_today[key]: return false
	if not (bought is int or bought is float) or bought!=int(bought) or bought<0 or bought>COFFEE_LIMIT: return false
	if not data.get("lots") is Dictionary or not (stamp is float or stamp is int) or stamp!=int(stamp): return false
	if stamp< -1 or (s and stamp>cycle(s)): return false
	if not data.visited and (stamp>=0 or bought>0 or data.sold_today or data.lots): return false
	for id in data.lots:
		var lot=data.lots[id]
		if not lot is Dictionary or not lot.get("unit") is Dictionary: return false
		var unit:Dictionary=lot.unit
		if not id is String or unit.get("id")!=id or not _takes(unit) or not Equipment.valid(unit): return false
		if unit.get("home")!="" or unit.get("loc")!="bag" or not unit.get("origin") is String: return false
		for x in [lot.get("day"),unit.get("q")]:
			if not (x is int or x is float) or x!=int(x) or x<1: return false
		if unit.q>100 or unit.get("order","")!="": return false
		if s and (not s.inv.issued(id) or s.inv.items.has(id) or s.day.day<lot.day): return false
		if s and (s.inv.info(unit.kind).is_empty() or not Goods.validate(unit,s.inv.items,s.inv._serial,{})): return false
	sold_today=data.sold_today.duplicate()
	sold_on=int(stamp)
	coffee_bought=int(bought)
	lots=data.lots.duplicate(true)
	visited=data.visited
	return true

func near(s) -> bool:
	return s.away() and s.harbor.area=="subway" and s.harbor._close(s,760,0) and s.harbor.trail.People.can_talk(s)

func shades_clue(s) -> String:
	var f:Dictionary=s.flow.flags
	if s.market.flags.get("glasses_witness",false): return "拾得人已作证"
	if f.has("glasses_lost"): return "夜市 B1 找拾得人"
	if f.has("bought_glasses"): return "已找回"
	if f.has("seen_glasses"): return "夜市 1F · 3,000 G"
	if visited or s.trade.rain_reply>=0: return "夜市站台 · 失物摊"
	return "在黑市打听"

func shades_offer(s) -> String:
	var line:="左边镜腿那道铜缝，是我亲手补的。"
	if s.day.cash<3000:
		return line+"\n还差 %d G。楼下的旧货商收旧物。"%(3000-s.day.cash)
	var reason:String=s.inv.room_for("shades","bag")
	if reason!="": return line+"\n"+reason+"，得先腾个位置。"
	return line+"\n买回就能戴上。就算中途撤回，墨镜也归我。"

func shades_receipt(s) -> String:
	return "墨镜戴回来了。世界总算暗回了原来的样子。　−3,000 G" if s.wearing_glasses() else "墨镜已收进背包。　−3,000 G"

func scene(c:CanvasItem,shades:bool,s) -> void:
	const Hall=preload("res://world/hall_props.gd")
	const Icons=preload("res://ui/icons.gd")
	const Tag=preload("res://art/pickup/slips.png")
	# 木箱上留着原件和回条。买回墨镜后失物摊还在，货架上不再能取到第二副。
	c.draw_texture_rect_region(Hall.ATLAS,Rect2(627,574,52,42),Hall.CRATE,Color("d2bab0"))
	if shades: Icons.draw_item(c,"shades",Rect2(630,553,46,26))
	c.draw_texture_rect_region(Hall.ATLAS,Rect2(734,724,52,42),Hall.CRATE,Color("c2b3a0"))
	# 摊面随那一件铜印旧货离架。收来的原件只留纸签，不能当成在售的第二件。
	if sold_on!=cycle(s): Icons.draw_item(c,offer(s),Rect2(739,688,37,37),Color("efdfc8"),false,0,true)
	if lots:
		c.draw_texture_rect(Tag,Rect2(768,724,14,21),false,Color("0808089f"))
		c.draw_texture_rect(Tag,Rect2(766,722,14,21),false,Color("cfb78d"))

func cycle(s) -> int:
	return floori((s.day.day-1)/float(SPAN))

func offer(s) -> String:
	return STOCK[cycle(s)%STOCK.size()]

func hint(s) -> String:
	if s.market.flags.get("glasses_witness",false): return "我告诉他们了。老雷，还是老地方见。"
	if s.flow.flags.has("glasses_lost"): return "那副墨镜是我从井里捡的。你要找旧识，我作证。"
	if lots: return "回条还在。想拿哪件，先对对价钱。"
	if s.inv.field.state("shades")=="market" and s.flow.flags.has("lost"):
		return "镜腿上焊过铜的那副？我搁一楼失物摊了。差钱的话，包里的旧货我也收。"
	if coffee_left(s)>0: return "烘焙铺托我卖几袋咖啡。赶着交货的话，就先拿去。"
	for item in s.inv.list_at("bag"):
		if FindGrade.is_red(item.kind): return "这件%s，我也收。拿来问个价？"%s.inv.info(item.kind).name
	return "想出手什么？我收杯子、旧唱片，也收水。先挑一件问个价。"

func testify(s) -> String:
	if not near(s) or s.inv.field.state("shades")!="lost" or not s.flow.flags.has("glasses_lost"): return ""
	if s.market.flags.get("glasses_witness",false): return ""
	s.market.flags.glasses_witness=true
	s.day.record("拾得人认出了镜腿上的铜缝，答应替我联系旧识。")
	return hint(s)

func _takes(unit:Dictionary) -> bool:
	if not unit.get("kind") is String or unit.get("device",{}) or unit.has("find_grade") or unit.has("find_source"): return false
	return unit.kind in TAKES or unit.get("liquid")=="water" or FindGrade.is_red(unit.kind)

func _record_row(s,kind:String)->Dictionary:
	return {"id":"stock-%d-record-%s"%[s.day.day,kind],"kind":kind,"q":72,"origin":"废线夜市 · 旧货商","amount":-RECORD_PRICE[kind]}

func _daily_goods(s,rng:RandomNumberGenerator)->Array:
	rng.seed=hash("废线/%d/%d"%[s.draw_seed,s.day.day])
	var offers:=[
		"test_cell","pellet","pellet","pellet",["tester_basic","tester"][rng.randi_range(0,1)]
	]
	if rng.randf()<.35: offers.append("tester_pro")
	if rng.randf()<.3: offers.append("slug_pistol")
	# 轮换货架放在原有批次之后，保持成交编号和蓝图抽签稳定。
	for shift in [0,4]:
		var gear:String=Equipment.STOCK[(s.day.day-1+shift)%Equipment.STOCK.size()]
		if gear not in offers: offers.append(gear)
	return offers

func _daily_rows(s) -> Array:
	var rng:=RandomNumberGenerator.new()
	var offers:=_daily_goods(s,rng)
	var rows:=[]
	for index in offers.size():
		var id:="stock-%d-%d"%[s.day.day,index]
		var kind:String=offers[index]
		# 手电轮到装备架时只移动原灯，保留邻柜的格号和当天的图样抽签。
		if kind in RECORD_PRICE:
			var stock:=_record_row(s,kind)
			if not sold_today.has(stock.id): rows.append(stock)
			continue
		if sold_today.has(id): continue
		rows.append({"id":id,"kind":kind,"q":70,"origin":Equipment.EFFECT.get(kind,"废线夜市 · 今日现货"),
			"amount":-int(s.inv.info(kind).price)})
	if rng.randf()<.35:
		var plan:String=["purifier","test_station","chiller"][rng.randi_range(0,2)]
		var spec:Array=s.facilities.PLANS[plan]
		if s.shop_level()>=spec[1] and not s.facilities.known.has(plan):
			rows.append({"id":"print-%d-%s"%[s.day.day,plan],"kind":plan,"plan":plan,
				"name":spec[0]+"蓝图","amount":-spec[2],"origin":"废线夜市 · 稀有图样"})
	return rows

func coffee_left(s) -> int:
	if not s.market.orders.has("coffee") and not s.market.flags.get("coffee_sold",false): return 0
	return COFFEE_LIMIT-coffee_bought

func buyback(s,unit:Dictionary) -> int:
	return _pay(s,unit)+maxi(3,ceili(.2*s.inv.info(unit.kind).price))

func description(s,unit:Dictionary) -> String:
	if unit.has("plan"): return unit.name
	if unit.get("liquid","")=="water": return "水 %d mL"%unit.ml
	if unit.id=="buy": return "铜印 · "+s.inv.info(unit.kind).name
	return s.inv.info(unit.kind).name

func reserved(unit:Dictionary) -> bool:
	return unit.get("order","")!="" or not unit.get("order_tags",[]).is_empty()

static func expiry(day:int,today:int)->String:
	return "今晚截止" if day+SPAN==today else Relative.when(day+SPAN,today)+"截止"

func receipts(s) -> String:
	var lines:=PackedStringArray()
	for lot in lots.values():
		var deadline:=int(lot.day)+SPAN
		if deadline<s.day.day: continue
		var when:=expiry(int(lot.day),s.day.day)
		lines.append("%s　品相 %d　%d G　%s"%[description(s,lot.unit),lot.unit.q,buyback(s,lot.unit),when])
	if lines.is_empty(): return ""
	return "回购原件　·　过期就转卖\n"+"\n".join(lines)

func quotes(s) -> Array:
	var rows:=[]
	if not near(s): return rows
	if coffee_left(s)>0:
		rows.append({"id":"coffee-"+str(coffee_bought+1),"kind":"coffee","q":72,"amount":-COFFEE_PRICE,
			"origin":"赶船的烘焙铺只托卖三袋，还剩 %d 袋"%coffee_left(s)})
	if sold_on!=cycle(s):
		var key:=offer(s)
		rows.append({"id":"buy","kind":key,"q":74,"amount":-ceili(1.12*s.inv.info(key).price),"origin":"背面压了旧货商的铜印"})
	for id:String in lots:
		var lot:Dictionary=lots[id]
		if s.day.day>int(lot.day)+SPAN: continue
		var row:Dictionary=lot.unit.duplicate()
		row.amount=-buyback(s,row)
		rows.append(row)
	for unit in s.inv.list_at("bag"):
		if not _takes(unit): continue
		unit.amount=_pay(s,unit)
		unit.warning=Advice.warning(s,unit)
		if unit.amount>0: rows.append(unit)
	if s.flow.modern: rows.append_array(_daily_rows(s))
	# 和铜印轮换件分开，按每件实物现货结算。先摆原先的批次，旧回条仍可直接拿来对。
	for kind:String in RECORD_PRICE:
		var stock:=_record_row(s,kind)
		if sold_today.has(stock.id) or rows.any(func(r):return r.id==stock.id): continue
		rows.append(stock)
	return rows

func _pay(s,it:Dictionary) -> int:
	if it.get("liquid","")=="water": return floori(Goods.base_value(it,0.)*.8)
	return maxi(1,floori(s.inv.info(it.kind).price*(.32+.004*it.q)))

func deal(s,id:String,amount:int,revision:=-1,shown:Dictionary={}) -> String:
	var match_row:={}
	for row in quotes(s):
		if row.id==id and row.amount==amount and (revision<0 or row.get("revision",0)==revision):
			match_row=row
			break
	if match_row.is_empty() or (not shown.is_empty() and shown!=match_row): return "货或价钱跟刚才对不上了，这笔没成交。"
	var key:String=match_row.kind
	if match_row.has("plan"):
		if not s.day.post(amount,"build",match_row.name): return "现金不够。"
		s.facilities.known[key]=true
		visited=true
		s.day.record("废线夜市 · 购入%s　%d G"%[match_row.name,amount])
		s.changed()
		return "%s　%d G。图纸收好了。"%[match_row.name,amount]
	var label:=description(s,match_row)
	var reclaiming:=lots.has(id)
	if amount<0:
		if s.day.cash+amount<0: return "现金不够，差 %d G。"%(-s.day.cash-amount)
		if id=="buy" or id.begins_with("coffee-") or id.begins_with("stock-"):
			var reason:String=s.inv.room_for(key,"bag")
			if reason!="": return reason
			var emergency:=id.begins_with("coffee-")
			var source:="废线夜市 · 烘焙铺补货" if emergency else "废线夜市 · 铜印"
			if "-record-" in id: source=match_row.origin
			var new_id:String=s.inv.add(key,"bag",int(match_row.q),source)
			if new_id=="": return "背包里放不下。"
			s.inv.items[new_id].cost=-amount
			if emergency: coffee_bought+=1
			elif id.begins_with("stock-"): sold_today[id]=true
			else: sold_on=cycle(s)
		else:
			var item:Dictionary=lots[id].unit.duplicate(true)
			if s.inv.weight()+s.inv.grams_of(item)>s.inv.limit(): return "背包太重了。"
			var pos:Vector3i=s.inv._find_slot(key,"bag","",0)
			if pos.x<0: return "背包装不下，回条还在。"
			if not s.inv.issued(id) or s.inv.items.has(id): return "这张回条有问题。"
			item.erase("mirror")
			s.inv._set_pose(item,pos.x,pos.y,pos.z)
			item.q=int(item.q)
			item.cost=-amount
			s.inv.items[id]=item
			# 原编号赎回的物件已有购入成本，不再属于前一晚可加价的原料。
			s.flow.counter_book.sources.erase(id)
			lots.erase(id)
		s.day.post(amount,"采购","废线夜市 · "+label,key,1)
	else:
		var unit:Dictionary=s.inv.items[id].duplicate(true)
		unit.home=""
		for tag in ["order","order_tags","marked","personal","lock"]: unit.erase(tag)
		s.inv.remove(id)
		lots[id]={"day":s.day.day,"unit":unit}
		s.day.post(amount,"零售","废线夜市 · "+label,key,1,0,amount)
	visited=true
	s.changed()
	var action:="卖出" if amount>0 else ("回购" if reclaiming else "买入")
	s.day.record("旧货商 · %s%s　%+d G"%[action,label,amount])
	if id.begins_with("coffee-"): return "咖啡装好了，摊上还剩 %d 袋。"%coffee_left(s)
	if amount>0:
		return "卖出%s　+%d G。\n买回要 %d G，%s。\n回条夹在港区日志里。"%[label,amount,buyback(s,match_row),expiry(s.day.day,s.day.day)]
	if reclaiming: return "原来的%s拿回来了　%d G。回条结清。"%[label,amount]
	return "%s已装进背包　%d G。撤回时也能保留。"%[label,amount]

func daily(s) -> void:
	for key in sold_today.keys():
		if key.get_slice("-",1).to_int()<s.day.day: sold_today.erase(key)
	var expired:=PackedStringArray()
	for id in lots.keys():
		if s.day.day>int(lots[id].day)+SPAN:
			expired.append(description(s,lots[id].unit))
			lots.erase(id)
	if expired: s.day.record("废线夜市 · 回条到期，旧货商已转卖"+"、".join(expired)+"。")
