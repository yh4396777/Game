extends RefCounted
const Relative = preload("res://core/relative_time.gd")
const T = preload("res://ui/theme.gd")
const L = preload("res://ui/ledger.gd")
const Board=preload("res://ui/order_board.gd")
const Lines=preload("res://shop/order_lines.gd")
const BOOKS := {"totals":"收支","margins":"售出","shortages":"缺货","workdays":"建设","archive":"去向"}

static func render(p) -> void:
	var s = p.s
	var a: String = p.arg
	var section := a.get_slice(":",0)
	var key := a.get_slice(":",1) if ":" in a else ""
	if s.flow.modern:
		if section in ["pickup","tags"]:
			Board.items(p,key,section=="pickup")
			return
		if section not in ["offer","tao","buyers","partner","freight","pass","canteen","expand"]:
			Board.board(p,key)
			return
	match section:
		"freight": _freight(p,key)
		"forecast": _forecast(p)
		"buyers": _buyers(p)
		"partner": contract(p,s.market.partner_offer(s,key))
		"tao","offer": contract(p,s.market.offer(s,a=="tao"))
		"expand": _expand(p)
		"stock": _stock(p)
		"canteen": _canteen(p)
		"pass": _handoff(p,key)
		"books": _detail(p,"totals",0,0)
		"gaps": preload("res://ui/stock_check.gd").render(p,maxi(0,int(key)),a.count(":")>=2 and a.get_slice(":",2)=="1")
		"goals","totals","margins","shortages","workdays","archive":
			_detail(p,section,maxi(0,int(key)),maxi(0,int(a.get_slice(":",2))) if a.count(":")>=2 else 0)
		_: _counter(p,key)

static func _grade(score: int) -> String:
	return "  ≥ %d 分" % score if score>1 else ""

static func _counter(p,key:String) -> void:
	var s=p.s
	var d=s.day
	var m=s.market
	var large:bool=p.large_type
	L.open(p,"柜台存根",978,686)
	L.button(p,"寄修","desk/mail",244,23,98,false,52,20)
	L.button(p,"电话","phone",356,23,98,false,52,20)
	if m.partners: L.button(p,"批购 %d"%m.partner_count(s),"market/buyers",471,23,145,false,52,20)
	L.right(p,"%d G"%d.cash,642,25,228,50,24,T.GOLD)
	p.paint(3,Rect2(-26,77,201 if large else 174,132))
	if m.debt or m.rent:
		var due:=int(m.rent+m.debt)
		var bill_text:="欠租 %d"%m.rent if m.rent else "欠退款 %d"%m.debt
		if m.rent and m.debt: bill_text="欠款 %d G"%due
		L.right(p,bill_text,76,95,201,44,20,T.SOFT)
		L.button(p,"补缴 %d G"%mini(d.cash,due) if d.cash else "无余款","deal/pay",82,141,207).disabled=d.cash==0
	else:
		L.right(p,Relative.when(ceili(d.day/5.0)*5,d.day),108,98,166,44,20,T.SOFT)
		L.right(p,"付租 50 G",105,141,169,48,22)
	var freight: String="托运已到港" if not s.inv.list_at("freight").is_empty() else ("托运在途" if not m.inbound.is_empty() else "托运订货")
	var links:={"offer":"码头委托","freight":freight,"stock":"后厨留用","canteen":"食堂来信","forecast":"港区告示","books":"经营明细"}
	if s.flow.modern: links.erase("books")
	if m.offer(s).is_empty(): links.erase("offer")
	if d.day<3: links.erase("freight")
	var y:=218
	for id in links:
		var link:=L.button(p,links[id],"market/"+id,76,y,210,false,60 if large else 52)
		link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		y+=67 if large else 56
	var bill:Dictionary={} if s.flow.modern else m.balance(s)
	if not s.flow.modern and (bill.income or bill.paid):
		L.label(p,"今日收 %d G    付 %d G"%[bill.income,bill.paid],318,101,616,50,21,T.SOFT)
	var orders:Array=m.orders.values()
	if orders.is_empty():
		L.label(p,"今天没留单",318,253,600,60,24,T.SOFT)
	else:
		if key=="": key=p.get_meta("order_row","")
		if not m.orders.has(key): key=orders[0].id
		p.set_meta("order_row",key)
		var pitch:=103 if large else 84
		y=157
		var shortages:={}
		if s.flow.modern:
			for o in orders:
				if not shortages.has(o.kind):
					shortages[o.kind]={}
					for gap in m.order_short(s,o.kind): shortages[o.kind][gap.id]=gap.need
		for o in orders:
			var stock:int=m.locked(s,o).size()
			var row:=L.button(p,"","market/counter:"+o.id,309,y,625,false,pitch-3)
			L.mark(row,key==o.id,true)
			var kind:String=s.inv.info(o.kind).name+_grade(o.min_q)
			var when:="已备 %d / %d　%s交"%[stock,o.qty,Relative.when(o.due,d.day)]
			if s.flow.modern:
				stock=int(o.qty)-int(shortages[o.kind].get(o.id,0))
				when="可配 %d/%d　%s交"%[stock,o.qty,Relative.when(o.due,d.day)]
			row.accessibility_name="%s  %s  %s  尾款 %d G"%[o.name,kind,when,o.total-o.deposit]
			var h:=pitch>>1
			L.icon(p,o.kind,328,y+h-25,50)
			L.label(p,o.name,391,y,225,h,22,T.PAPER if o.id==key else T.SOFT)
			L.label(p,kind,391,y+h,310,h,20,T.SOFT)
			L.right(p,when,625,y,304,h,22,T.RUST if o.due<=d.day and stock<o.qty else T.PAPER)
			L.right(p,"尾款 %d G"%(o.total-o.deposit),703,y+h,226,h,20,T.SOFT)
			y+=pitch
		_order_actions(p,m.orders[key],482 if large else 424)
	var foot:=654 if large else 598
	var note:String=m.need_text(s)
	if not note.begins_with("今晚"): note=""
	p._line(foot-17)
	L.button(p,"返回","back",44,foot,144)
	L.label(p,note,210,foot,518,56,22,T.RUST if note.begins_with("今晚") else T.SOFT)
	L.button(p,"备货","market/gaps",742,foot,192)

static func _order_actions(p,o:Dictionary,y:int) -> void:
	var s=p.s
	var m=s.market
	var stock:int=m.locked(s,o).size()
	var needed:=int(o.qty-stock)
	var note:=""
	var risk:=false
	if o.due<s.day.day:
		L.label(p,"已过交期",320,y,602,50,22,T.RUST)
		return
	if s.flow.modern:
		var terms:="总价 %d G    已收 %d G"%[o.total,o.deposit]
		if stock: terms+="    已标记 %d 份"%stock
		L.label(p,terms,318,y,600,48,21)
		if stock: L.button(p,"撤下一份","deal/free:"+o.id,317,y+65,179)
		if needed>0 and not m.options(s,o.kind,o.min_q).is_empty(): L.button(p,"标记一份","deal/lock:"+o.id,691,y+65,240,true)
		return
	if stock: L.button(p,"撤回一份","deal/free:"+o.id,317,y+65,179)
	if not needed:
		L.button(p,"整单交付","deal/deliver:"+o.id,691,y+65,240,true)
	else:
		var options:Array=m.options(s,o.kind,o.min_q)
		note="合格现货 %d 份"%options.size()
		if not options.is_empty():
			if o.kind in ["water","meal"] and s.inv.count_kind(o.kind)==1:
				risk=true
				note="预留这瓶，今晚将缺水。" if o.kind=="water" else "预留这份，今晚将缺餐。"
			L.button(p,"预留一份","deal/lock:"+o.id,691,y+65,240,true)
		else:
			note="还缺 %d 份"%needed
			risk=true
	if note!="": L.label(p,note,318,y,615,50,22,T.RUST if risk else T.SOFT)

static func _buyers(p) -> void:
	var s=p.s
	var m=s.market
	L.open(p,"街坊批购")
	if m.orders: L.right(p,"在手订单 %d 笔"%m.orders.size(),540,27,432,52,22,T.SOFT)
	var y:=100
	for key in m.partners:
		var buyer:Dictionary=m.partners[key]
		var o:Dictionary=m.partner_offer(s,key)
		var name:String=m.PARTNERS[key].name
		if o.is_empty():
			if s.flow.modern: continue
			L.label(p,name,56,y,299,70,22,T.SOFT)
			var note:=Relative.when(buyer.next,s.day.day)+"再联系" if buyer.next>s.day.day else "已接单"
			if s.bench.trust.get(key,0)<0: note="上次的返件还没谈妥"
			L.label(p,note,381,y+9,589,54,22,T.SOFT)
		else:
			var goods:="%s × %d%s"%[s.inv.info(o.kind).name,o.qty,_grade(o.min_q)]
			if o.has("lines"):
				var names:=PackedStringArray()
				for row in o.lines: names.append("%s × %d"%[s.inv.info(row.kind).name,row.qty])
				goods="、".join(names)
			var row:=L.button(p,"","market/partner:"+key,44,y,992,false,70)
			row.accessibility_name="%s  %s  %d G"%[name,goods,o.total]
			row.accessibility_description="初次往来 "+buyer.source if buyer.count==0 else "已交付 %d 批"%buyer.count
			L.label(p,name,56,y,297,70,T.BODY)
			L.icon(p,o.kind,374,y+11)
			var order:=L.label(p,goods.replace("、","\n"),442,y,379,70,T.LINE_ITEM)
			order.add_theme_constant_override("line_spacing",T.px(24)-ceili(T.FONT.get_height(T.px(T.LINE_ITEM))))
			L.right(p,"%d G"%o.total,846,y,186,70,24)
		y+=77
	L.button(p,"柜台","market/counter",44,654,180)

static func contract(p,o:Dictionary,booking:=false) -> void:
	var s=p.s
	if o.is_empty():
		L.open(p,"委托",704,342,920,390)
		L.label(p,"这份委托已处理。",44,123,601,59)
		L.button(p,"返回","back",44,246,174)
		return
	var m=s.market
	var modern:bool=s.flow.modern
	var plan:Dictionary=Board.Plan.estimate(s,o,p.get_meta("cart",[])) if modern else {"notes":[],"risk":true}
	if modern:
		var shared:=Board.shared_shortage(s,o)
		if shared:
			plan.notes.push_front(shared)
			plan.risk=true
	if not modern:
		var warning:String=m.arrival_warning(s,o)
		if warning!="": plan.notes.append(warning)
	var buyer:bool=o.has("buyer") or o.has("request")
	var request:String=o.get("request","")
	if request=="" and o.has("buyer"): request=m.PARTNERS[o.buyer].line
	var lines:=Lines.rows(o)
	var body_h:=90 if buyer else 0
	var hints:=0
	for note in plan.notes:
		hints+=preload("res://ui/reading.gd").rows(note,1266 if p.large_type else 968,T.px(20),T.FONT).size()
	hints=mini(4,hints)
	var on_delivery:bool=modern and o.deposit==0
	var h:=302+body_h+57*lines.size()+45*hints+(0 if on_delivery else 104)
	var x:=52 if modern else 224
	var edge:=1020
	L.open(p,o.name+("的预订" if booking or o.id=="tao" else "的委托"),1064,h,1392,h+10)
	if not modern:
		p.paint(3,Rect2(0,99,238,316))
		L.icon(p,o.kind,57,113+body_h,117 if p.large_type else 98)
	var y:=99
	if buyer:
		L.paragraph(p,request,x,y,edge-x,body_h,21,T.SOFT)
		y+=body_h
	if modern: Board.requirements(p,o,x,y,edge)
	else:
		for i in lines.size():
			var line:Dictionary=lines[i]
			L.label(p,"%s　%d%s"%[Lines.description(s.inv,line),Lines.target(line),Lines.unit(line)],x,y+57*i,edge-x,54,22)
	y+=57*lines.size()
	L.label(p,Relative.when(o.due,s.day.day)+"到店取货",x,y,404,54,22,T.SOFT)
	var amount:="交货收款" if on_delivery else "订单总价"
	L.right(p,"%s　%d G"%[amount,o.total],edge-390,y,390,54,24,T.GOLD)
	y+=62
	if not on_delivery:
		var advance:="接单收定金" if plan.get("wait_for_stock",false) else "现收定金"
		L.right(p,"%s %d G　交货尾款 %d G"%[advance,o.deposit,o.total-o.deposit],x,y,edge-x,52,21)
		y+=58
	if hints:
		p._line(y+6)
		Board.guidance(p,plan,52,y+24,968,hints)
	var foot:=int(p.card.size.y)-94
	if o.deposit:
		L.right(p,"失约退还定金 %d G"%o.deposit,edge-672,foot-61,672,53,20,T.RUST)
	var safe:=L.button(p,"再想想","back",44,foot,171)
	safe.grab_focus()
	if not modern and m.orders.size()>=3: L.right(p,"三笔委托已满",425,foot,318,56,22,T.RUST)
	elif not modern and s.day.pressure>=4: L.right(p,"压力过高，暂缓接单",401,foot,342,56,22,T.RUST)
	elif plan.get("wait_for_stock",false): L.right(p,"先备烈酒",edge-249,foot,249,60,22,T.RUST)
	else: L.button(p,"收下预订" if booking else "接下委托","booking" if booking else "deal/accept:"+o.id,edge-249,foot,249,true)

static func _stock(p) -> void:
	var m=p.s.market
	var inv=p.s.inv
	L.open(p,"后厨留用",792,520,1132,621)
	p.paint(4,Rect2(0,85,270,350))
	var y:=106
	for kind in ["meal","water"]:
		var stock:int=inv.count_kind(kind)
		var keep:int=m.reserve[kind]
		var shelf:int=inv.list_at("shelf").filter(func(i):return i.kind==kind and i.get("order","")=="").size()
		var free:=mini(shelf,maxi(0,stock-keep))
		L.label(p,"%s × %d"%[inv.info(kind).name,stock],278,y,189,54,24)
		L.button(p,"−","deal/keep:"+kind+":-1",486,y,58).disabled=keep==0
		L.label(p,"留 %d"%keep,551,y,108,56,22).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		L.button(p,"+","deal/keep:"+kind+":1",681,y,68).disabled=keep==14
		var warning:="今晚缺"+("餐" if kind=="meal" else "水") if stock==0 else ("售完将影响今晚餐水" if not keep and stock==free else "")
		L.label(p,"货架可代售 %d 份   %s"%[free,warning],278,y+61,472,51,20,T.RUST if warning!="" else T.SOFT)
		y+=164 if p.large_type else 137
	var foot:=int(p.card.size.y)-94
	L.button(p,"柜台","market/counter",42,foot,151)
	L.button(p,"撤回前台代售许可" if m.authorised else "允许当班前台代售","deal/delegate",371,foot,379,true)

static func _expand(p) -> void:
	var d=p.s.day
	var m=p.s.market
	L.open(p,"临街门面",822,520,1192,590)
	p.paint(6,Rect2(0,95,254,330))
	L.label(p,T.money(d.cash),278,103,498,50)
	var late:bool=d.hour==11 and d.shop=="fresh"
	var blocked:bool=d.hour>=18 or d.shop=="open"
	L.button(p,"添一架　多 6 格　−40 G" if p.s.inv.shelves<6 else "已备齐六架","deal/shelf",258,190,520).disabled=p.s.inv.shelves>=6 or blocked or d.cash<40
	L.button(p,"修缮门面招徕客人　−60 G" if not m.facade else "门面已修好","deal/front",258,266,520).disabled=m.facade or blocked or d.cash<60
	L.label(p,"白天歇业时可施工" if blocked else "耗时 1 小时"+("   将错过营业" if late else ""),278,337,498,53,22,T.RUST if late else T.SOFT)
	L.button(p,"返回","back",44,418,166)

static func _canteen(p) -> void:
	var s=p.s
	var d=s.day
	var m=s.market
	var water:int=s.inv.count_kind("water")
	var line := "小满正擦着那把没收好的伞。"
	if d.day==15: line="港口说要停运，食堂想多备两瓶水。"
	elif d.day in [16,17]: line="食堂收到 %d / 2 瓶水。%s" % [m.given,"够开两口锅了。" if m.given==2 else "还差 %d 瓶。"%(2-m.given)]
	elif d.day>=18: line=["补给船来了。小满把剩下的干粮裹好。","那瓶水够一锅。今天又能两锅一起开了。","两口锅都冒着汽。小满指了指你送来的空瓶。"][m.given]
	L.open(p,"轮渡食堂",836,687,1270,760)
	p.paint(8,Rect2(0,104,260,340))
	L.paragraph(p,line,278,104,518,102,24)
	var y:=221
	if d.day in [16,17] and m.given<2 and water>0:
		L.entry(p,"给食堂一瓶水　%d → %d%s"%[water,water-1,"　最后一瓶" if water==1 else ""],"deal/donate",268,y,528,water>1)
		y+=65
	for kind in ["clue","ledger"]:
		if not m.options(s,kind).is_empty():
			L.button(p,"交给阿岑 · "+s.inv.info(kind).name,"market/pass:"+kind,268,y,528)
			y+=65
	if s.harbor.driver_found and not m.flags.get("sent",false):
		L.button(p,"告诉食堂，老梁还平安","deal/message",268,y,528)
	elif s.harbor.registered and m.flags.get("sent",false) and not m.flags.get("reunion",false):
		if d.hour>=18: L.button(p,"留下来，陪他们吃晚饭","deal/supper",268,y,528)
		else: L.label(p,"小满给老梁留了晚饭。",278,y,518)
	elif m.flags.get("reunion",false):
		L.label(p,"窗边搁着第三双筷子。",278,y,518)
	if s.trade._cen_seen:
		L.paragraph(p,"阿岑翻过纸背。「星期四送的。原本写的是星期五。」",44,500,745,113)
	elif m.flags.get("handoff",false):
		L.paragraph(p,"原件在阿岑那儿。等她来店里再问。",44,500,745,113)
	elif not m.flags.get("handoff",false) and (s.note or s.harbor.ledger_read):
		L.paragraph(p,"阿岑说，她得亲眼看看原件。没有原件，还能去南堤查旧磅房。",44,500,745,113)
	L.button(p,"返回","back",42,int(p.card.size.y)-85,151)

static func _handoff(p,key:String) -> void:
	if not key in ["clue","ledger"] or p.s.market.options(p.s,key).is_empty():
		p.arg="canteen"
		_canteen(p)
		return
	L.open(p,p.s.inv.info(key).name,792,520,1148,558)
	L.icon(p,key,55,112,175)
	L.paragraph(p,"阿岑会收走原件，店里不再留存。",278,159,470,143,24,T.RUST)
	L.button(p,"留着","back",44,416,154).grab_focus()
	L.button(p,"交给阿岑","deal/pass:"+key,500,416,245,true)

static func _forecast(p) -> void:
	var s=p.s
	var m=s.market
	var day:int=s.day.day
	var event:Dictionary=m.campaign(day)
	L.open(p,"港区告示")
	_ship(p)
	if not event.is_empty():
		L.icon(p,event.kind,376,137,80)
		L.label(p,event.name,479,130,546,53,26)
		L.label(p,"%s结束　%s　+25%%"%[Relative.when(event.start+1,day),s.inv.info(event.kind).name],479,194,550,51,22)
		var avail:int=s.inv.count_kind(event.kind)
		var text:="%s  %d / 2"%[event.deliver,event.filled]
		var action:String="market/canteen" if event.kind=="water" else "deal/relieve:"+event.kind
		L.button(p,text,action,682,269,350,true).disabled=avail==0
		L.label(p,"现货 %d"%avail,377,271,274,47,21,T.SOFT)
	L.paragraph(p,s.harbor.shipping_text(day,s),376,368,660,136,22)
	L.label(p,"室外 %d°C     店内 %d°C     保温 +%d°C"%[s.day.outside,s.day.temperature,s.skills.insulation()],376,548,660,49,22,T.RUST if s.day.temperature<10 else T.SOFT)
	L.button(p,"柜台","market/counter",44,654,162)
	L.button(p,"随船订货","market/freight",388,654,216)
	L.button(p,"备货","market/gaps",799,654,231)

static func _ship(p) -> void:
	var landed:bool=not p.s.inv.list_at("freight").is_empty()
	var paid:bool=not p.s.market.inbound.is_empty()
	p.paint(2 if landed else (1 if paid else 0),Rect2(-41,80,408,551))

static func _freight(p,id:String) -> void:
	var s=p.s
	var m=s.market
	var d=s.day
	var waiting:Array=s.inv.list_at("freight")
	var paid:bool=not m.inbound.is_empty()
	if id=="charter" and not paid and waiting.is_empty() and m.flags.get("landed",false):
		preload("res://ui/charter.gd").new().setup(p)
		return
	var bill:Dictionary=m.inbound if paid else m.waybill(s,id)
	var next:int=d.day-d.day%3+3
	var listing:bool=waiting.is_empty() and bill.is_empty()
	var counter:bool=listing or paid or not waiting.is_empty()
	L.open(p,"南堤补给船")
	_ship(p)
	if not paid and waiting.is_empty(): L.right(p,"%d G"%d.cash,720,26,256,52,24,T.GOLD)
	var back:=L.button(p,"返回" if s.flow.modern or not counter else "柜台","back" if s.flow.modern else ("market/counter" if counter else "market/freight"),44,654,162)
	if not listing: back.grab_focus()
	if not waiting.is_empty():
		L.label(p,"已到港　　夜探南堤取货",376,113,657,54,26)
		var counts:Dictionary={}
		for item in waiting: counts[item.kind]=int(counts.get(item.kind,0))+1
		var y:=185
		for kind in counts:
			L.icon(p,kind,376,y,50)
			L.label(p,"%s × %d"%[s.inv.info(kind).name,counts[kind]],455,y,567,52)
			y+=62
		return
	if d.day<3:
		L.label(p,"首船%s抵港，之后可订货"%Relative.when(3,d.day),376,113,660,56)
		return
	if listing:
		L.label(p,"预计%s到港　·　每船一批"%Relative.when(next,d.day),376,113,660,53)
		if m.flags.get("landed",false):
			L.button(p,"返航拼舱","market/freight:charter",788,654,248)
		var y:=180
		for key in m.FREIGHT:
			var offer:Dictionary=m.waybill(s,key)
			var names:=PackedStringArray()
			for kind in m.FREIGHT[key]:
				names.append("%s×%d"%[s.inv.info(kind).name,m.FREIGHT[key][kind]])
			var line:="  ".join(names)
			var row:=L.button(p,"","market/freight:"+key,356,y,680,false,69)
			row.accessibility_name="%s  %d 分  %d G"%[line,offer.q,offer.total]
			if y==180: row.set_meta("entry",true)
			L.icon(p,m.FREIGHT[key].keys()[0],376,y+11)
			L.label(p,line,437,y,375,69,22)
			L.right(p,"%d 分"%offer.q,819,y,84,69,20,T.SOFT)
			L.right(p,"%d G"%offer.total,912,y,121,69,24)
			y+=73
		return
	L.label(p,"预计%s到港　·　%d 分"%[Relative.when(bill.arrival,d.day),bill.q],376,113,434,53)
	var cargo:Dictionary=m.FREIGHT.get(bill.id,bill.get("cargo",{}))
	if bill.id=="charter": L.right(p,"运费 %d G"%m.Charter.FEE,821,114,211,53,20,T.SOFT)
	var y:=173
	var pitch:=mini(75,378/cargo.size())
	for kind in cargo:
		var qty:int=cargo[kind]
		L.icon(p,kind,376,y+(pitch-48)/2)
		L.label(p,"%s × %d"%[s.inv.info(kind).name,qty],435,y,279,pitch)
		L.right(p,"%d G / 件"%bill.prices[kind],721,y,151,pitch,20,T.SOFT)
		L.right(p,"%d G"%(qty*bill.prices[kind]),885,y,150,pitch)
		y+=pitch
	p._line(558)
	if paid:
		L.label(p,"到港后夜探取货",376,573,343,62,22,T.SOFT)
		L.right(p,"已付 %d G"%bill.total,725,573,311,62,26)
	else:
		var remaining:=int(d.cash-bill.total)
		if remaining<0 or d.hour>=18 or d.shop=="open": L.right(p,"合计 %d G"%bill.total,713,573,320,62,30)
		L.label(p,"差 %d G"%-remaining if remaining<0 else "付款后余 %d G"%remaining,376,573 if remaining<0 or d.hour>=18 or d.shop=="open" else 651,329,62,22,T.RUST if remaining<0 else T.SOFT)
		if d.hour>=18 or d.shop=="open": L.right(p,"白天停业时可订货",601,654,435,56,22,T.SOFT)
		elif remaining>=0: L.button(p,"预付 %d G"%bill.total,"deal/freight:%s:%d"%[bill.id,bill.arrival],715,648,321,true,65,28)

static func _detail(p,section:String,page:int,offset:int) -> void:
	var s=p.s
	var m=s.market
	var heading:=""
	var rows:=[]
	L.open(p,"经营明细" if section in BOOKS else "手动备货")
	if section in BOOKS: L.tabs(p,BOOKS,section,"market/")
	L.button(p,"柜台","market/counter",44,654,167)
	match section:
		"goals":
			rows=["water","cloth","wood","screw"]
			rows.append_array(s.industry.RECIPES.keys().filter(func(k):return k!="water"))
			rows.append_array(s.skills.GOODS.filter(func(k):return k!="echo"))
			L.button(p,"查看备货","market/"+str(p.get_meta("stock_return","gaps")),812,654,222)
		"totals":
			offset=mini(offset,m.accounts.size())
			var report: Dictionary = m.balance(s) if offset==0 else m.accounts[offset-1]
			rows=report.receipts
			heading="第 %d 天　%d G + %d − %d → %d G" % [report.day,report.start,report.income,report.paid,report.cash]
		"shortages":
			rows=m.misses
			heading=""
			var highest:=0
			var top: String=""
			for kind in m.short_totals:
				if m.short_totals[kind]>highest:
					top=s.inv.info(kind).name
					highest=int(m.short_totals[kind])
			if highest: heading="缺货最多    %s × %d"%[top,highest]
		"archive":
			heading="各品类最高分成交"
			rows=m.best.keys()
			rows.sort_custom(func(a,b): return int(m.best[a].get("day",0))>int(m.best[b].get("day",0)))
		"margins":
			if offset==0 and m.settled_day<s.day.day:
				for row in s.day.receipts:
					if row.gross>0: rows.append(row)
			for kind in m.sold_lines:
				var line: Dictionary = m.sold_lines[kind]
				rows.append({"kind":kind,"qty":line.qty,"gross":line.sold,"basis":line.cost})
			var grouped := {}
			for row in rows:
				var total: Dictionary=grouped.get(row.kind,{"kind":row.kind,"qty":0,"gross":0,"basis":0})
				for key in ["qty","gross","basis"]: total[key]+=int(row[key])
				grouped[row.kind]=total
			rows=grouped.values()
			rows.sort_custom(func(a,b): return a.gross-a.basis>b.gross-b.basis)
		"workdays":
			var buyers:=0
			var sales:=0
			for bill in m.accounts:
				buyers+=int(bill.get("buyers",0))
				sales+=int(bill.get("sales",0))
			heading="近 %d 日    到访 %d 人    成交 %d 笔" % [m.accounts.size(),buyers,sales] if buyers else ""
			for key in m.idle: rows.append({"label":key,"detail":"%d 天" % m.idle[key]})
			for build in m.builds: rows.append({"label":"第 %d 天" % build.day,"detail":build.name+("  Ⅱ" if build.level==2 else "")})

	if section=="totals":
		if offset<m.accounts.size(): L.button(p,"前一天","market/totals:0:"+str(offset+1),770,174,128,false,52,20)
		if offset>0: L.button(p,"后一天","market/totals:0:"+str(offset-1),908,174,128,false,52,20)
	elif section=="workdays": L.button(p,"流水线","industry/automation",809,654,223)
	elif section=="shortages": L.button(p,"去备货","market/gaps",809,654,223)
	elif section=="margins":
		L.label(p,"品类",51,174,232,52,20,T.SOFT)
		for col in [[280,"已售"],[467,"货款"],[654,"材料成本"],[841,"毛利"]]:
			L.right(p,col[1],col[0],174,187,52,20,T.SOFT)
	if heading!="": L.label(p,heading,48,175,716 if section=="totals" else 985,52,21)
	if rows.is_empty():
		L.label(p,"还没记过账",52,289,860,57,22,T.SOFT)
		return
	var quota:=6 if section in BOOKS else 7
	if section=="archive": quota=3 if p.large_type else 4
	var y:=235 if section in BOOKS else 110
	var step:=(629-y)/quota
	var count:=ceili(rows.size()/float(quota))
	page=mini(page,count-1)
	for row in rows.slice(page*quota,page*quota+quota):
		match section:
			"goals":
				L.icon(p,row,55,y+2,54)
				L.label(p,s.inv.info(row).name,142,y,378,56)
				var known:bool=m._observed(s).any(func(b): return b.has(row+":1"))
				if known: L.right(p,"照客人要的备货",735,y,234,56,20,T.SOFT)
				else:
					var value:int=m.targets.get(row,0)
					var down:=L.button(p,"−","deal/target:"+row+":-1",714,y,68)
					down.disabled=value==0
					down.accessibility_name="减少"+s.inv.info(row).name+"的备货目标"
					L.label(p,str(value),800,y,76,56).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
					var up:=L.button(p,"+","deal/target:"+row+":1",893,y,68)
					up.disabled=value==99
					up.accessibility_name="增加"+s.inv.info(row).name+"的备货目标"
			"totals":
				L.label(p,"%02d:00   %s"%[row.hour,row.category],51,y,196,step,20,T.SOFT)
				var label:String=preload("res://core/stock_text.gd").source(row.name)
				if row.kind!="" and s.inv.info(row.kind).name not in label: label+="  "+str(s.inv.info(row.kind).name)
				L.label(p,label,260,y,390,step,21)
				L.right(p,T.money(row.amount,true),658,y,176,step,22,T.PAPER if row.amount>0 else T.RUST)
				L.right(p,"%d G"%row.balance,846,y,186,step)
			"shortages":
				L.label(p,"第 %d 天  %s"%[row.day,row.name],51,y,295,step,20)
				L.label(p,"%s × %d%s"%[s.inv.info(row.kind).name,row.qty,_grade(row.q)],350,y,345,step,21)
				L.right(p,row.reason+("   %d G"%row.declined if row.declined else ""),710,y,321,step,20)
			"margins":
				L.label(p,s.inv.info(row.kind).name,51,y,222,step,22)
				L.right(p,str(row.qty),280,y,187,step)
				L.right(p,"%d G"%row.gross,467,y,187,step)
				L.right(p,"%d G"%row.basis,654,y,187,step)
				var profit:=int(row.gross-row.basis)
				L.right(p,T.money(profit,true),841,y,187,step,22,T.PAPER if profit>=0 else T.RUST)
			"archive":
				var lot:Dictionary=m.best[row]
				L.label(p,"%s    %d 分"%[s.inv.info(row).name,lot.q],52,y,430,48)
				if lot.has("day"): L.label(p,"第 %d 天"%lot.day,518,y,168,48,20,T.SOFT)
				L.right(p,lot.buyer,701,y,330,48)
				var trace:String=lot.source
				if lot.get("material","")!="": trace+="   ·   "+str(lot.material)
				L.paragraph(p,preload("res://core/stock_text.gd").source(trace),52,y+48,980,step-49,20,T.SOFT)
			"workdays":
				L.label(p,row.label,50,y,474,step)
				L.right(p,row.detail,520,y,511,step,20)
		y+=step
	p._line(632)
	L.pager(p,"market/"+section+":",page,count,":"+str(offset))
