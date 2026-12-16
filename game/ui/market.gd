extends RefCounted
const T = preload("res://ui/theme.gd")

static func render(p) -> void:
	var s = p.s
	var m = s.market
	var d = s.day
	var a: String = p.arg
	var section := a.get_slice(":",0)
	if section=="freight":
		_freight(p,a.get_slice(":",1))
		return
	if section=="buyers":
		_buyers(p)
		return
	if section=="partner":
		_contract(p,m.partner_offer(s,a.get_slice(":",1)))
		return
	if section in ["gaps","totals","margins","shortages","forecast","goals","workdays","archive"]:
		_detail(p,section,maxi(0,int(a.get_slice(":",1))),maxi(0,int(a.get_slice(":",2))))
		return
	match a:
		"expand":
			p._card("临街门面",700,460)
			p._label("%d G　　　%02d:00　　曝光 %d，明晨 %d" % [d.cash,d.hour,d.exposure,m.exposure(s)],48,118,614)
			p._btn("添一架　40 G　·　6 格　曝光 +1" if s.inv.shelves<6 else "已备齐六架","deal/shelf",42,182,611).disabled = s.inv.shelves>=6
			p._btn("修缮门面　60 G　·　曝光 +2" if not m.facade else "门面已修好","deal/front",42,251,611).disabled = m.facade
			var late: bool=d.hour==11 and d.shop=="fresh"
			p._label("耗时 1 小时"+("   将错过营业" if late else ""),48,337,608,48,22,T.RUST if late else T.SOFT)
		"stock":
			p._card("后厨留用",700,510)
			for n in 2:
				var kind: String = ["meal","water"][n]
				var y := 129+n*84
				p._icon(kind,48,y)
				p._label("%s　%d 份" % [s.inv.info(kind).name,s.inv.count_kind(kind)],132,y+9,224)
				p._btn("−","deal/keep:"+kind+":-1",367,y,69)
				p._label("留 %d" % m.reserve[kind],466,y+5,98)
				p._btn("+","deal/keep:"+kind+":1",569,y,68)
			p._line(308)
			var free: Dictionary={"meal":0,"water":0}
			for item in s.inv.list_at("shelf"):
				if free.has(item.kind) and item.get("order","")=="": free[item.kind]+=1
			for kind in free:
				free[kind]=mini(free[kind],maxi(0,s.inv.count_kind(kind)-m.reserve[kind]))
			p._label("货架可代售    %d 餐   %d 水" % [free.meal,free.water],50,325,603,58,22,T.SOFT)
			p._btn("撤回前台代售许可" if m.authorised else "允许当班前台代售","deal/delegate",41,400,401,true)
		"canteen":
			p._card("轮渡食堂",744,592)
			var water: int = s.inv.count_kind("water")
			var line := "小满正擦着那把没收好的伞。"
			if d.day==15: line="桥断了。明后天，食堂还差两瓶水。"
			elif d.day in [16,17]: line="食堂收到 %d / 2 瓶水。%s" % [m.given,"明早开两口锅。" if m.given==2 else "船要到第十八天才进港。"]
			elif d.day>=18: line=["补给船来了。小满把剩下的干粮裹好。","那瓶水够一锅。今天又能两锅一起开了。","两口锅都冒着汽。小满指了指你送来的空瓶。"][m.given]
			p._label(line,48,122,661,56,21,T.PAPER)
			var y := 193
			if d.day in [16,17] and m.given<2 and water>0:
				p._btn("给食堂一瓶水　%d → %d%s" % [water,water-1,"　今晚缺水" if water==1 else ""],"deal/donate",40,y,660,true)
				y+=68
			for kind in ["clue","ledger"]:
				if s.inv.count_kind(kind)>0:
					p._btn("把%s原件交给阿岑" % s.inv.info(kind).name,"deal/pass:"+kind,40,y,660)
					y+=68
			if s.harbor.driver_found and not m.flags.get("sent",false):
				p._btn("告诉食堂，老梁还平安","deal/message",40,y,660,true)
				y+=68
			if s.harbor.registered and m.flags.get("sent",false) and not m.flags.get("reunion",false):
				if d.hour>=18: p._btn("留下来，陪他们吃晚饭","deal/supper",40,y,660,true)
				else: p._label("傍晚，老梁会来吃饭。",48,y,625)
			elif m.flags.get("reunion",false):
				p._label("窗边搁着第三双筷子。",48,y,626)
			if m.flags.get("confirmed",false):
				p._paragraph("阿岑翻过纸背。「星期四送的。原本写的是星期五。」",50,463,630,100)
			elif not m.flags.get("handoff",false) and (s.note or s.harbor.ledger_read):
				p._paragraph("阿岑说，她得亲眼看看原件。没有原件，还能去南堤查旧磅房。",50,463,634,100)
		"tao","offer":
			_contract(p,m.offer(s,a=="tao"))
		"books":
			p._card("账本",664,448)
			var titles := ["收支存根","已售批次","错失的生意","工位与建设","货品去向"]
			var pages := ["totals","margins","shortages","workdays","archive"]
			for i in pages.size():
				p._btn(titles[i],"market/"+pages[i],44+(i%2)*312,121+(i>>1)*75,248)
			p._line(341)
			p._btn("柜台","market/counter",46,363,183)
		_:
			_counter(p)

static func _grade(score: int) -> String:
	return "   ≥ %d 分" % score if score>1 else ""

static func _buyers(p) -> void:
	var s=p.s
	var m=s.market
	p._card("街坊批购",950,743)
	p._label("在手订单　%d / 3" % m.orders.size(),638,27,234,52,22,T.SOFT)
	var y:=120
	for key in m.partners:
		var buyer: Dictionary=m.partners[key]
		var o: Dictionary=m.partner_offer(s,key)
		p._label(m.PARTNERS[key].name,51,y,211,42,24)
		p._label("初次往来 · "+buyer.source if buyer.count==0 else "已交付 %d 批" % buyer.count,52,y+37,284,32,18,T.SOFT)
		if o.is_empty():
			var note := "第 %d 日再联系" % buyer.next if buyer.next>s.day.day else "已接单"
			if s.bench.trust.get(key,0)<0: note="上次的返件还没谈妥"
			p._label(note,324,y+9,330,47,22,T.SOFT)
		else:
			p._icon(o.kind,315,y+4,56)
			p._label("%s × %d%s" % [s.inv.info(o.kind).name,o.qty,_grade(o.min_q)],391,y+6,337,49)
			p._btn("%d G  ›" % o.total,"market/partner:"+key,716,y+7,186,false,54)
		y+=74
	p._line(647)
	p._btn("柜台","market/counter",44,662,180)

static func _contract(p,o: Dictionary) -> void:
	if o.is_empty():
		p._choice("委托已登记","货齐后到柜台一次交付。","知道了","back")
		return
	var s = p.s
	var m = s.market
	var y:=122
	var late: String=m.arrival_warning(s,o)
	p._card(o.name+"的委托",786,506+int(o.has("buyer"))*74+int(late!="")*48)
	if o.has("buyer"):
		p._paragraph(m.PARTNERS[o.buyer].line,54,y,679,72,22,T.SOFT)
		y+=74
	p._icon(o.kind,49,y,84)
	p._label("%s × %d%s" % [s.inv.info(o.kind).name,o.qty,_grade(o.min_q)],157,y+8,353,56,25)
	p._label("第 %d 日夜结前" % o.due,544,y+12,213,43,22,T.SOFT)
	p._line(y+92)
	p._label("总价   %d G" % o.total,49,y+109,225,49,23)
	if o.deposit: p._label("收定金   %d G" % o.deposit,275,y+109,211,49,23,T.GOLD)
	p._label("交货收   %d G" % (o.total-o.deposit),502,y+109,235,49,23,T.GOLD)
	p._label("违约退还定金，声望 −6" if o.deposit else "违约声望 −6",49,y+184,651,48,22,T.RUST)
	if late!="":
		p._label(late,49,y+231,697,47,21,T.RUST)
		y+=48
	p._btn("再想想","market/buyers" if o.has("buyer") else "back",44,y+283,171)
	if m.orders.size()>=3: p._label("三笔委托已满",468,y+283,244,56,23,T.SOFT)
	elif s.day.pressure>=4: p._label("压力过高",484,y+283,234,56,23,T.RUST)
	else: p._btn("接下委托","deal/accept:"+o.id,483,y+283,249,true)

static func _counter(p) -> void:
	var s = p.s
	var m = s.market
	var d = s.day
	var pages := maxi(1,ceili(m.orders.size()/3.0))
	var page := clampi(int(p.arg.get_slice(":",1)),0,pages-1)
	var orders: Array = m.orders.values().slice(page*3,page*3+3)
	p._card("柜台存根",978,399+112*orders.size())
	p._btn("寄修","desk/mail",190,25,130)
	p._btn("电话","phone",332,25,154)
	if m.partners.is_empty(): p._label("声望 %d" % d.rep,556,33,169,44,22,T.SOFT)
	else: p._btn("批购　%d" % m.partner_count(s),"market/buyers",492,25,187)
	p._label("%d G" % d.cash,726,33,154,44,23,T.GOLD)
	var bill: Dictionary = m.balance(s)
	p._label("今日收 %d G    付 %d G" % [bill.income,bill.paid],47,115,384,45,22)
	if pages>1: p._btn("换页","market/counter:"+str((page+1)%pages),418,106,108)
	if m.debt or m.rent:
		var pay := PackedStringArray()
		if m.rent: pay.append("补租 %d" % m.rent)
		if m.debt: pay.append("退款 %d" % m.debt)
		p._btn("    ".join(pay)+" G","deal/pay",535,110,399,true)
	else:
		p._label("第 %d 日付租 50 G" % (ceili(d.day/5.0)*5),671,115,268,44,22,T.SOFT)
	var y := 175
	for o in orders:
		p._line(y)
		var stock: int = m.locked(s,o).size()
		var enough: bool = stock==o.qty
		var can_lock: bool=not m.options(s,o.kind,o.min_q).is_empty()
		p._icon(o.kind,49,y+16,76)
		p._label("%s    %s%s" % [o.name,s.inv.info(o.kind).name,_grade(o.min_q)],143,y+9,463,43,22)
		p._label("%d / %d     第 %d 日交" % [stock,o.qty,o.due],612,y+9,296,43,22,T.RUST if o.due<=d.day and not enough else T.PAPER)
		p._label("尾款  %d G" % (o.total-o.deposit),144,y+56,188,43,21,T.GOLD)
		if stock: p._btn("撤回一份","deal/free:"+o.id,390,y+54,180,false,46,21)
		if enough: p._btn("整单交付","deal/deliver:"+o.id,711,y+54,208,true,46,22)
		elif can_lock:
			if o.kind in ["water","meal"] and s.inv.count_kind(o.kind)==1:
				p._label("今晚缺水" if o.kind=="water" else "今晚缺餐",583,y+54,131,46,22,T.RUST)
			p._btn("预留一份","deal/lock:"+o.id,711,y+54,208,false,46,22)
		else:
			var supply: Dictionary = m.supply(s,o.kind,o.min_q)
			var info := "最早第 %d 日" % supply.ready if supply.ready else "缺 %d 份" % (o.qty-stock)
			p._label(info,738,y+55,215,44,21,T.RUST if not supply.ready or supply.ready>o.due else T.SOFT)
		y+=112
	p._line(y)
	var note: String=m.need_text(s)
	if orders.is_empty() or note.begins_with("今晚"): p._label(note,48,y+12,692,45,22,T.RUST if note.begins_with("今晚") else T.SOFT)
	else: p._label("餐水还够 %d 天" % d.days_left(s.inv),48,y+12,554,45,22,T.SOFT)
	p._btn("补货缺口","market/gaps",711,y+8,208,false,51)
	if not m.offer(s).is_empty(): p._btn("码头委托","market/offer",41,y+74,191,orders.is_empty() and d.pressure<4)
	if d.day>=3:
		var freight: String="托运已到港" if not s.inv.list_at("freight").is_empty() else ("托运在途" if not m.inbound.is_empty() else "托运订货")
		p._btn(freight,"market/freight",371,y+74,215)
	p._btn("后厨留用","market/stock",710,y+74,209)
	p._btn("食堂来信","market/canteen",41,y+142,191,d.day in [15,16,17])
	p._btn("港区告示","market/forecast",371,y+142,215)
	p._btn("账本","market/books",710,y+142,209)


static func _detail(p,section: String,page: int,offset: int) -> void:
	var s = p.s
	var m = s.market
	var names := {"gaps":"备货缺口","totals":"收支存根","margins":"已售批次","shortages":"错失的生意","forecast":"港区告示","goals":"手动备货","workdays":"工位与建设","archive":"货品去向"}
	p._card(names[section],1056,734)
	p._btn("柜台","market/counter",36,650,161,false,51)
	var rows := []
	var quota := 6
	var y := 177
	var heading := ""
	match section:
		"gaps":
			quota=5
			rows=m.stock_plan(s)
			rows.sort_custom(func(a,b): return a.need>b.need)
			heading="近 %d 次营业" % m.history.size() if not m.history.is_empty() else "还没有客人询价"
			p._btn("手动目标","market/goals",758,649,238)
		"goals":
			heading = "无历史需求时使用"
			rows=["water","cloth","wood","screw"]
			rows.append_array(s.industry.RECIPES.keys().filter(func(k):return k!="water"))
			rows.append_array(s.skills.GOODS.filter(func(k):return k!="echo"))
			p._btn("查看缺口","market/gaps",758,649,238)
		"totals":
			offset=mini(offset,m.accounts.size())
			var report: Dictionary = m.balance(s) if offset==0 else m.accounts[offset-1]
			rows=report.receipts
			heading="第 %d 天     %d G   ＋ %d   − %d    →    %d G" % [report.day,report.start,report.income,report.paid,report.cash]
			if offset<m.accounts.size(): p._btn("前一天","market/totals:0:"+str(offset+1),698,105,142,false,52,20)
			if offset>0: p._btn("后一天","market/totals:0:"+str(offset-1),853,105,144,false,52,20)
			p._btn("已售批次","market/margins",755,649,239)
		"shortages":
			rows=m.misses
			heading="原需求    ·    最近 %d 笔" % rows.size()
			var highest:=0
			var top: String=""
			for kind in m.short_totals:
				if m.short_totals[kind]>highest:
					top=s.inv.info(kind).name
					highest=int(m.short_totals[kind])
			if highest: heading+="      累计缺货最多    %s × %d" % [top,highest]
			p._btn("去备货","market/gaps",759,649,228)
		"archive":
			quota=5
			heading="各品类最高分成交"
			rows=m.best.keys()
			rows.sort_custom(func(a,b): return int(m.best[a].get("day",0))>int(m.best[b].get("day",0)))
			p._btn("已售批次","market/margins",757,649,228)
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
			for column in [[54,"品类"],[337,"已售"],[475,"货款"],[659,"材料成本"],[862,"毛利"]]:
				p._label(column[1],column[0],108,181,49,22,T.SOFT)
			p._btn("货品去向","market/archive",718,24,218,false,51)
			p._btn("收支存根","market/totals",757,649,228)
		"workdays":
			var buyers:=0
			var sales:=0
			for bill in m.accounts:
				buyers+=int(bill.get("buyers",0))
				sales+=int(bill.get("sales",0))
			heading="近 %d 日    到访 %d 人    成交 %d 笔" % [m.accounts.size(),buyers,sales] if buyers else "建设记录"
			for key in m.idle: rows.append({"label":key,"detail":"%d 天" % m.idle[key]})
			for build in m.builds: rows.append({"label":"第 %d 天" % build.day,"detail":build.name+("  Ⅱ" if build.level==2 else "")})
			p._btn("流水线","industry/automation",757,649,228)
		"forecast":
			_forecast(p)
			return
	if heading!="": p._label(heading,51,108,953,49,22,T.PAPER)
	p._line(161)
	if rows.is_empty():
		if section!="gaps": p._label("暂无记录",50,275,878,44,22,T.SOFT)
		return
	var count := ceili(rows.size()/float(quota))
	page=mini(page,count-1)
	for row in rows.slice(page*quota,page*quota+quota):
		match section:
			"gaps":
				var supply: Dictionary = m.supply(s,row.kind,row.q)
				p._icon(row.kind,51,y+4,61)
				var label: String=s.inv.info(row.kind).name
				if row.q>1: label+="   ≥ %d 分" % row.q
				p._label(label,135,y,317,37,22)
				p._label("可用 %d     目标 %d" % [row.usable,row.target],489,y,297,37,21,T.SOFT)
				p._label("缺 %d" % row.need if row.need else "齐备",884,y,122,37,22,T.RUST if row.need else T.MINT)
				var supply_text: String = supply.source
				if supply.ready: supply_text+="      最早第 %d 日" % supply.ready
				if supply.incoming: supply_text+="   ·   在制 %d" % supply.incoming
				if row.need: p._label(supply_text,136,y+42,860,36,21,T.SOFT)
			"goals":
				p._icon(row,55,y,57)
				p._label(s.inv.info(row).name,143,y+7,238,44,22)
				var known: bool = m.history.any(func(b): return b.has(row+":1"))
				if known: p._label("按实际需求",641,y+7,284,44,20,T.SOFT)
				else:
					p._btn("−","deal/target:"+row+":-1",596,y+2,71)
					p._label(str(m.targets.get(row,0)),747,y+7,97,44,22,T.PAPER)
					p._btn("+","deal/target:"+row+":1",875,y+2,72)
			"totals":
				p._label("%02d:00   %s" % [row.hour,row.category],51,y+5,215,46,22,T.SOFT)
				var label: String = row.name
				if row.kind!="": label+="   "+str(s.inv.info(row.kind).name)
				p._label(label,287,y+5,409,46,22)
				p._label("%+d G" % row.amount,712,y+5,134,46,22,T.MINT if row.amount>0 else T.RUST)
				p._label("%d G" % row.balance,875,y+5,132,46,22)
			"shortages":
				p._label("第 %d 天    %s" % [row.day,row.name],51,y,295,51,21)
				p._label("%s × %d%s" % [s.inv.info(row.kind).name,row.qty,_grade(row.q)],350,y,345,51,21)
				var result: String = row.reason
				if row.declined: result+="   %d G" % row.declined
				p._label(result,736,y,278,51,20,T.PAPER)
			"margins":
				p._icon(row.kind,51,y,56)
				p._label(s.inv.info(row.kind).name,132,y+6,194,44,22)
				p._label(str(row.qty),337,y+6,112,44,22)
				p._label("%d G" % row.gross,475,y+6,163,44,22)
				p._label("%d G" % row.basis,659,y+6,157,44,22)
				var profit := int(row.gross-row.basis)
				p._label("%+d G" % profit,862,y+6,163,44,22,T.MINT if profit>=0 else T.RUST)
			"archive":
				var lot: Dictionary=m.best[row]
				p._icon(row,52,y+5,59)
				p._label("%s    %d 分" % [s.inv.info(row).name,lot.q],134,y,375,39,22)
				if lot.has("day"): p._label("第 %d 天" % lot.day,561,y,185,39,20,T.SOFT)
				p._label(lot.buyer,779,y,213,39,22,T.PAPER)
				var trace: String=lot.source
				if lot.get("material","")!="": trace+="   ·   "+str(lot.material)
				p._label(trace,135,y+42,854,35,19,T.SOFT).text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			"workdays":
				p._label(row.label,50,y,480,51,21)
				p._label(row.detail,736,y,255,51,20,T.PAPER)
		y+=88 if quota==5 else 73
	p._line(632)
	if count>1:
		var path := "market/"+section+":"
		if page>0: p._btn("上一页",path+str(page-1)+":"+str(offset),283,649,162,false,52,20)
		p._label("%d / %d" % [page+1,count],480,652,129,47,20,T.SOFT)
		if page<count-1: p._btn("下一页",path+str(page+1)+":"+str(offset),555,649,162,false,52,20)

static func _forecast(p) -> void:
	var s = p.s
	var m = s.market
	var day: int=s.day.day
	var event: Dictionary = m.campaign(day)
	var when := day
	while event.is_empty() and when<day+21:
		when+=1
		event=m.campaign(when)
	if not event.is_empty():
		p._icon(event.kind,54,145,106)
		p._label(event.name,196,144,543,59,28,T.PAPER)
		p._label("第 %d–%d 天     %s    +25%%" % [event.start,event.start+1,s.inv.info(event.kind).name],196,209,675,51,22)
		if when==day:
			var avail: int=s.inv.count_kind(event.kind)
			var text := "%s  %d / 2" % [event.deliver,event.filled]
			var action: String = "market/canteen" if event.kind=="water" else "deal/relieve:"+event.kind
			p._btn(text,action,630,278,355,true).disabled=avail==0
			p._label("现货 %d" % avail,198,281,369,47,21,T.SOFT)
	p._line(376)
	p._paragraph(s.harbor.shipping_text(day),53,414,839,115,23)
	p._label("室外 %d°C     店内 %d°C     保温 +%d°C" % [s.day.outside,s.day.temperature,s.skills.insulation()],52,546,789,49,22,T.RUST if s.day.temperature<10 else T.PAPER)
	p._btn("随船订货","market/freight",342,650,216)
	p._btn("备货","market/gaps",737,650,246,true)

static func _freight(p,id: String) -> void:
	var s=p.s
	var m=s.market
	var d=s.day
	var waiting: Array=s.inv.list_at("freight")
	var paid: bool=not m.inbound.is_empty()
	if id=="charter" and not paid and waiting.is_empty() and m.flags.get("landed",false):
		preload("res://ui/charter.gd").new().setup(p)
		return
	var bill: Dictionary=m.inbound if paid else m.waybill(s,id)
	var next: int=d.day-d.day%3+3
	p._card("南堤补给船　·　托运柜",1028,738)
	p._label("%d G" % d.cash,753,30,152,49,24,T.GOLD)
	var listing: bool=waiting.is_empty() and bill.is_empty()
	p._btn("柜台" if listing or paid or not waiting.is_empty() else "返回","market/counter" if listing or paid or not waiting.is_empty() else "market/freight",43,651,159)
	if not waiting.is_empty():
		p._label("已到港　　夜探取货",52,117,762,45,23,T.MINT)
		var counts: Dictionary={}
		for item in waiting: counts[item.kind]=int(counts.get(item.kind,0))+1
		var y:=183
		for kind in counts:
			p._icon(kind,62,y,54)
			p._label("%s × %d" % [s.inv.info(kind).name,counts[kind]],165,y+5,587)
			y+=63
		return
	if listing:
		var label: String="第 %d 日到港    ·    每船一批" % next if d.day>=3 else "第 3 日首船抵港后开放订货"
		p._label(label,56,113,877,45,21,T.PAPER)
		if m.flags.get("landed",false):
			p._btn("返航拼舱　›","market/freight:charter",744,649,231,true)
		var y:=176
		for key in m.FREIGHT:
			var offer: Dictionary=m.waybill(s,key)
			var names: PackedStringArray=[]
			for kind in m.FREIGHT[key]:
				names.append("%s × %d" % [s.inv.info(kind).name,m.FREIGHT[key][kind]])
			p._icon(m.FREIGHT[key].keys()[0],56,y,59)
			p._label("　".join(names),134,y+6,537,47,21)
			p._label("%d 分" % offer.q,702,y+6,114,47,21,T.SOFT)
			p._btn("%d G  ›" % offer.total,"market/freight:"+key,822,y+1,154,false,55,22).disabled=d.day<3
			y+=73
		return
	p._label("第 %d 日到港   ·   %d 分" % [bill.arrival,bill.q],54,115,734,45,23,T.PAPER)
	var y:=174
	var cargo: Dictionary=m.FREIGHT.get(bill.id,bill.get("cargo",{}))
	if bill.id=="charter": p._label("运费 %d G" % m.Charter.FEE,796,115,157,45,22,T.SOFT)
	for kind in cargo:
		var qty: int=cargo[kind]
		p._icon(kind,60,y,56)
		p._label("%s × %d" % [s.inv.info(kind).name,qty],159,y+4,397)
		p._label("%d G / 件" % bill.prices[kind],566,y+4,205,47,20,T.SOFT)
		p._label("%d G" % (qty*bill.prices[kind]),847,y+4,140,47,22)
		y+=65
	p._line(507)
	if paid:
		p._label("已付 %d G　　到港后夜探取货" % bill.total,60,536,908,57,24,T.MINT)
	else:
		var remaining := int(d.cash-bill.total)
		p._label("差 %d G" % -remaining if remaining<0 else "付款后余 %d G" % remaining,58,535,519,54,24,T.RUST if remaining<0 else T.PAPER)
		if d.day<3:
			p._label("第 3 日开放订货",652,649,339,52,22,T.SOFT)
		elif d.hour>=18 or d.shop=="open":
			p._label("白天停业时可订货",652,649,339,52,21,T.SOFT)
		elif d.cash>=bill.total:
			p._btn("预付 %d G" % bill.total,"deal/freight:%s:%d" % [bill.id,bill.arrival],679,650,289,true)
