extends RefCounted
## 归航簿按目的地找样品。货在架上、旧机在工位和缺原料分别通向下一步。
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Coast=preload("res://shop/coastal.gd")
const Local=preload("res://shop/street_trade.gd")
const NOTE:={
	"L":"「海上起雾就得听港务台。帮我调到 93.6，听清了再装船。」",
	"R":"「邮船得顶雨走。挑件品质 75 以上的雨衣，风吹起来也经得住。」",
	"T":"「台上说话轻。把台扇拨到高档试试，别让轴承声盖过台词。」"}

static func suitable(s,k:String)->Array:
	return s.coast.stock(s,k).filter(func(it):return Coast.signature(k,it))

static func stall(s,kinds:Array)->String:
	for kind in kinds:
		if s.neighbours.STOCK.has(kind) and s.neighbours.stock_day.get(kind)!=s.day.day: return kind
	return ""

static func machine(s,k:String)->String:
	var model:="radio" if k=="L" else "fan"
	for d in s.bench.rack.values():
		if d.owner=="" and d.model==model and d.id not in s.bench.jobs: return "rack:0:"+d.id
	for item in s.inv.owned():
		if item.kind in (["receiver","scrap_radio"] if k=="L" else ["desk_fan"]) and Coast.free_stock(s,item) and not Coast.Advice.warning(s,item):
			return "rack:0:"+item.id
	var key:="radio" if k=="L" else "fan_a"
	return "stock:0:"+key if s.bench.in_stock(s,key) else ""

static func _action(p,caption:String,op:String,y:=527)->void:
	var b:=L.button(p,caption,"voyage/"+op,554,y,524,true,64,21)
	b.set_meta("entry",true)

static func missing(p,need:Array)->Array:
	var left:=need.duplicate()
	for item in p.s.flow.deliveries: left.erase(item.kind)
	for kind in p.get_meta("cart",[]): left.erase(kind)
	return left

static func _coat(p,goal:String)->void:
	var s=p.s
	if not s.local_trade.progress.has("R"):
		L.paragraph(p,"雨巷邮局认得一位裁缝。先给邮局送件样品，请他们牵个线。",554,339,535,146,20)
		_action(p,"去雨巷邮局送样","sample:R:0")
		return
	var order:Dictionary=s.local_trade.tailoring(s)
	var note:="裁缝能做品质 %d 的雨衣。普通油布、棉绳各一份，工钱 %d G。"%[Local.COAT_GRADE,order.fee]
	if order.need:
		var names:=PackedStringArray()
		for kind in order.need: names.append("普通油布" if kind=="oilskin" else s.inv.info(kind).name)
		note+="\n还缺"+"、".join(names)+"，留过记号的料不动。"
		if s.flow.rank<2:
			_action(p,"回街坊生意","local")
			note+="扩成小型杂货铺后能订到料。"
		elif missing(p,order.need):
			_action(p,"把缺的料加入采购清单","fabric:R")
		elif s.flow.deliveries.any(func(row):return row.kind in order.need):
			_action(p,"查看已订购的料","supplied:R")
		else: _action(p,"查看采购清单","list:R")
	elif not s.local_trade.tailor_here(s):
		note+="\n料齐了，在一楼理货台交给裁缝。"
		_action(p,"走到理货台","walk:R")
	else:
		note+="\n用完这两份料，雨衣直接收进背包。"
		_action(p,"核对用料和工钱","tailor:R:"+goal)
	L.paragraph(p,note,554,323,539,189,19)

static func detail(p,k:String,goal:String)->void:
	var s=p.s
	var c=s.coast
	var home:=goal=="sample"
	var ready:=suitable(s,k)
	var port:String=Coast.PORTS[k].name
	var done:bool=c.seals.has(k)
	if done and k=="T" and not home:
		ready=ready.filter(func(item):return Coast.Device.state(item.device).swing)
	L.icon(p,Coast.SAMPLES[k],548,118,75)
	L.label(p,(Local.BONDS[k].name if home else port)+"   ·   "+s.inv.info(Coast.SAMPLES[k]).name,647,124,466,59,23,T.GOLD)
	var line:String=NOTE[k] if not home else "「"+port+"要找供货的，先让我们看看手艺。带来"+Coast.SPECIAL[k]+"就行。」"
	if done and k=="T" and not home: line="「上回那台够安静。再给观众席装几台，得会摆头。装好摆头轮，开高档再试。」"
	L.paragraph(p,line,554,212,533,110,19,T.SOFT)
	if ready:
		var piece:Dictionary=ready[0]
		var description:String="有 %d 件合适。%s品质 %d。"%[ready.size(),s.inv.info(piece.kind).name,piece.q]
		if home and k=="R" and (s.local_trade.stage(k)<2 or s.local_trade.dates.get(k)==s.day.day):
			description+="邮局今天不收雨衣。"
			if s.flow.rank>=3: _action(p,"去沿海货运","sea")
			else: _action(p,"看看街坊还缺什么","local")
		elif home:
			description+="样品交给街坊后，装船得另备一件。"
			_action(p,"选样品送给"+Local.BONDS[k].name,"sample:"+k+":0")
		elif c.voyage or c.receipt or c.pennants and not c.mode:
			description+="先办完这一航，再装新货。"
			_action(p,"回到沿海货运","sea")
		else:
			var draft:Array=p.get_meta("voyage_draft",[])
			if draft.size()>=c.capacity(s.flow.rank) and not draft.any(func(slot):return slot.port==k):
				description+="船已装满，先卸下一件。"
				_action(p,"查看已装的货","sea")
			else: _action(p,"给"+port+"选货","prepare:"+k)
		L.paragraph(p,description,554,348,535,155,20)
	elif k=="R":
		_coat(p,goal)
	else:
		var link:=machine(s,k)
		var note:=""
		if not s.bench.available(s):
			note="手作台已收工。下次歇业时，去二楼试机。"
		elif link.begins_with("rack"):
			note="已有旧机。上二楼，在手作台把它移到灯下试机，合上后收回库存。"
			_action(p,"查看手作台上的旧机","machine:"+k)
		elif link!="":
			var fee:int=s.bench.offer_price(s,link.get_slice(":",2))
			note="旧货行有"+("旧收音机，修好后再调频。" if k=="L" else "客房台扇，先试试高档。")+"二楼手作台可试机，试好后收回库存。"
			_action(p,"看旧货行的报价   "+T.money(fee),"machine:"+k)
		else: note="这批旧机已卖完。旧街摊也收旧机，买回来在二楼手作台试。"
		L.paragraph(p,note,554,334,533,166,19)
	if not home and p.get_meta("coast_note","")=="":
		var hint:=""
		if not done: hint="运到"+port+"，货款多 %d G，还能领%s。"%[Coast.CRAFT_PAY,s.inv.info(c.KITS[k]).name]
		else: hint="这里已盖过印。按续单的要求装船，多收 %d G。"%Coast.FOLLOW_PAY
		L.paragraph(p,hint,46,620 if p.large_type else 549,460,135,19,T.GOLD)
	L.button(p,"返回","back",552,666,158)
	if not home and not c.voyage and not c.receipt and (not c.pennants or c.mode!=""):
		L.button(p,"看看别的货","voyage/alternatives:"+k,791,663,287,false,60,19)

static func tailor(p)->void:
	var s=p.s
	var bill:Dictionary=p.get_meta("sewing_quote",{})
	if bill.is_empty(): return
	L.label(p,"雨巷邮局介绍的裁缝",550,130,540,59,24,T.GOLD)
	L.paragraph(p,"「两样料交给我，给你做一件跑船穿的雨衣。」",550,205,547,100,20)
	var i:=0
	for id in bill.ids:
		var item:Dictionary=s.inv.items.get(id,{})
		if not item: continue
		var x:=553+i*252
		L.icon(p,item.kind,x,337,62)
		var material:String="普通油布" if item.kind=="oilskin" else s.inv.info(item.kind).name
		L.label(p,material+" × 1",x+73,342,182,52,20)
		i+=1
	L.label(p,"雨衣   ·   品质 %d   ·   收进背包"%Local.COAT_GRADE,552,454,533,55,21,T.GOLD)
	L.label(p,"材料成本 "+T.money(bill.materials)+"    工钱 "+T.money(bill.fee),552,528,538,54,19,T.SOFT)
	L.button(p,"先不做","back",549,657,185).grab_focus()
	L.button(p,"交料代缝   "+T.money(-bill.fee),"voyage/sewn",752,650,339,true,69,21)
