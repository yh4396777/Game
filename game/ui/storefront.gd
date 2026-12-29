extends RefCounted
const T=preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const Growth=preload("res://shop/growth.gd")
const WalkIns=preload("res://shop/walk_ins.gd")
const Stock=preload("res://shop/supplies.gd")
const PAGES:=["suppliers","cart","management","mobile","bulletin","mail","supply","delivery","supply_log","sleep","gate","shutter","report","retreat","shades","shop_rank","counter_stock","retail","tutorial_build","handover"]
const FEED:=["旧城的公交又改了线。站牌背后贴着手写的发车时刻。","港务处收购木板。运货的车开不进老街，司机们得自己扛。","夜班船提前靠岸。收音机里照例报错了船名。","楼里的水管总算接通了。楼下还有人在排队借桶。"]

static func _card(p,title:String,w:int,h:int) -> void:
	p._card(title,w,h,false)
	p._line(98 if p.large_type else 83)

static func view(p,id:String,arg:String) -> void:
	var s=p.s
	var d=s.day
	var f=s.flow
	match id:
		"delivery": preload("res://ui/delivery.gd").new().setup(p,arg)
		"counter_stock":
			preload("res://ui/sale_grid.gd").new().setup(p,true)
		"tutorial_build":
			var desk:=arg=="till"
			p._choice("装好收银台" if desk else "架起薄柜","短木板 × 1    "+("废旧电子零件" if desk else "金属零件")+" × 1","安装","lesson/"+arg)
		"gate":
			var pickups:int=s.market.orders.values().filter(func(o):return o.due<=d.day).size()
			var units:int=WalkIns.stock(s).size()
			var visits:="柜里和包里有 %d 件可卖"%units if units else "还没有能卖的货，先去旧街补几件吧。"
			if units==0 and not Stock.local_open(s): visits="柜上和包里都没货。"
			if pickups: visits="可售 %d 件    今天约好取货 %d 单"%[units,pickups]
			var output:String=s.facilities.auto_receipt(s)
			if not pickups and output!="": visits=output
			elif not pickups and units>0:
				var sign:=preload("res://shop/street_prices.gd").gate_note(s)
				if sign!="": visits=sign
			var title:="第 %d 日   %s"%[d.day,s.weather_name()]
			if not Stock.local_open(s) or f.rank>=2 and units>=3:
				p._choice(title,visits,"开始营业","open")
				return
			var w:=774 if p.large_type else 604
			var y:=184 if p.large_type else 147
			var h:=72 if p.large_type else 56
			var lines:=Reading.rows(visits,w-88,T.px(22))
			var line_h:=T.px(33)
			var top:=y-66
			y+=maxi(0,lines.size()-1)*line_h
			p._card(title,w,y+h+30,false)
			for line in lines:
				p._label(line,44,top,w-88,line_h,T.px(22))
				top+=line_h
			var start:=w-34-(241 if p.large_type else 188)
			p._btn("返回","back",29,y,134,false,h,T.px(21))
			var refill:Button=p._btn("旧街补货","page/local_stock",175,y,start-184,false,h,T.px(21))
			var open:Button=p._btn("开始营业","open",start,y,w-start-34,true,h,T.px(22))
			if units<2: refill.grab_focus()
			else: open.grab_focus()
		"shutter":
			p._choice("提前打烊","今天不能再开门。已约好取货和专程来访的客人仍要接待。","确认打烊","shut")
		"sleep": _sleep(p)
		"handover":
			var offer:Dictionary=s.run.encounter.handover(s)
			if not offer or offer.item.id!=arg:
				p._choice("没找到那件东西","回到原处再看看。","","back")
			elif s.harbor.area=="apartment":
				p._choice(offer.name,"两张票根上的红印对上了。\n冰箱里的口粮留一份给住户，交了就收不回。","留下口粮","handover/"+arg,"先不动")
			else:
				var goods:String=s.inv.info(offer.item.kind).name
				p._choice("轮渡食堂 · 小满","「配餐台上这箱%s，搭把手？」\n搬箱时不能闪避，交给食堂就收不回了。"%goods,"交出一箱","handover/"+arg,"先不搬")
			# 复核放在脚下，保留两张票根和递箱人的脸。
			p.card.position.y=850.-p.card.size.y
		"retreat":
			if arg=="door": p._choice("现在回店？","回店就结束今晚的夜探。","回店","finish_at_door","继续夜探")
			elif arg=="crates":
				preload("res://ui/return_crates.gd").present(p)
			elif arg=="station":
				p._choice(s.harbor.title()+"站","上车就结束今晚的夜探。下次可从晾衣巷乘车回到这里。","乘车回店","board_home","继续夜探")
			else: p._choice("撤回店铺","归还未用的搜获物，买下的物品保留，不退款。今晚不能再出门。","确认撤回","return_now")
		"shades": p._choice("那副墨镜",s.records.counter.shades_offer(s),"买回  −3,000 G","redeem")
		"report": _report(p,f.report)

static func _report(p,r:Dictionary) -> void:
	var sales:int=r.rows["商品销售"]
	var paid:int=r.rows["订单收入"]
	var total:=sales+paid
	var change:int=r.cash-p.s.market.day_start
	var news:=preload("res://shop/street_prices.gd").closing_note(p.s,r.date)
	var width:=718 if p.large_type else 525
	var row:=T.px(39)
	var counts:=PackedStringArray()
	if r.arrived>0: counts.append("接待 %d 人"%r.arrived)
	if r.count>0: counts.append("成交 %d 笔"%r.count)
	if r.get("units",0)>0: counts.append("售出 %d 件"%r.units)
	if r.get("completed",0)>0: counts.append("交单 %d 笔"%r.completed)
	var lines:=[]
	if sales and paid: lines.append(["商品销售",sales])
	if paid: lines.append(["订单收入",paid])
	if not paid or sales: lines.append(["营业收入",total])
	if change!=r.net: lines.append(["今日现金变化",change])
	lines.append(["现有现金",r.cash])
	# 同张账单的金额保留相同基线和字号，大数只扩展纸宽。
	for pair in lines:
		var px:=T.px(24)
		var amount:=T.money(pair[1],pair[0]=="今日现金变化")
		width=maxi(width,108+ceili(T.FONT.get_string_size(pair[0]+amount,0,-1,px).x))
	var summary:=Reading.rows("　".join(counts),width-88,T.px(19))
	var tonight:String=p.s.flow.counter_book.summary(p.s)
	var notes:=Reading.rows(tonight,width-88,T.px(18))
	var extra:String=p.s.flow.counter_book.extra(r.date)
	if extra!="": notes.append_array(Reading.rows(extra,width-88,T.px(18)))
	if news!="": notes.append_array(Reading.rows(news,width-88,T.px(18)))
	var head:=102 if p.large_type else 84
	var button_h:=72 if p.large_type else 56
	var count:=summary.size()+lines.size()+notes.size()
	row=mini(row,floori(float(836-head-button_h-70)/count))
	var foot:=head+row*count+43
	p._card("第 %d 日  ·  打烊"%r.date,width,foot+button_h+27,false)
	var y:=head
	for line in summary:
		p._label(line,44,y,width-88,row,T.px(19),T.SOFT).add_theme_font_override("font",T.story())
		y+=row
	p._line(y+10)
	y+=22
	for pair in lines:
		var main:bool=pair[0]=="营业收入" or pair[0]=="订单收入" and not sales
		var px:=T.px(24 if main else 20)
		p._label(pair[0],44,y,width-88,row,px,T.PAPER if main else T.SOFT)
		var amount:=T.money(pair[1],pair[0]=="今日现金变化")
		var available:=width-108-ceili(T.FONT.get_string_size(pair[0],0,-1,px).x)
		var value:Label=p._label(amount,width-44-available,y,available,row,px,T.GOLD if main else T.PAPER)
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		y+=row
	for note in notes:
		p._label(note,44,y+12,width-88,row,T.px(18),T.PAPER).add_theme_font_override("font",T.story())
		y+=row
	var action:Button=p._btn("收好账单","ack",width-259,foot,222,true,button_h,T.px(22))
	action.accessibility_name="收好账单，确认打烊报告"
	action.set_meta("entry",true)

static func _provisions(s,risks:Array)->String:
	# 只指向能动的实物或今晚确实能到的现货，不把未检测的水算作饮水。
	var water:bool=s.body.water<s.body.WATER and (not risks or "长期缺水" in risks)
	var food:bool=s.body.food<s.body.FOOD and (not risks or "长期饥饿" in risks)
	var unknown:=""
	var meal:=""
	for it in s.inv.owned():
		if it.home!="" or it.get("order_tags",[]) or it.get("order","")!="" or s.trade.held_for(it.id)!="": continue
		var place:String=s.inv.bin_name(it.loc) if s.inv.is_bin(it.loc) else {"bag":"随身包","shelf":"薄柜","store":"仓库"}[it.loc]
		if water and it.get("liquid","")=="water":
			if s.inv.proof_floor(it)>=60: return place+"里有已验的饮用水。"
			if it.proof==0: unknown=place+"里的水还没验。"
		if food and Stock.Goods.FOOD.has(it.kind) and s.inv.fresh_factor(it)>0:
			meal=place+"里有"+s.inv.info(it.kind).name+"。"
	if meal!="": return meal
	if Stock.local_open(s):
		var available:=[]
		var cash:int=s.day.cash
		for kind in ["water","meal","bread"]:
			if not (water if kind=="water" else food): continue
			if Stock.local_left(s,kind)>0 and cash>=Stock.LOCAL[kind].cost and Stock.stock_bin(s,kind)!="":
				available.append("已验的水" if kind=="water" else s.inv.info(kind).name)
				cash-=Stock.LOCAL[kind].cost
				if kind!="water": break
		if available: return "手机「旧街补货」有"+"和".join(available)+"。"
	return unknown

static func _sleep(p)->void:
	var s=p.s
	var d=s.day
	var due:int=s.market.orders.values().filter(func(o):return o.due==d.day+1).size()
	var plan:Dictionary=s.facilities.tonight(s)
	var risks:Array=s.body.forecast().causes
	var state:String=s.body.status(true)
	var lines:=[]
	if plan.get("expiring",0): lines.append("托盘上有 %d 批食品今晚会坏，趁早取出冷藏。"%plan.expiring)
	if plan.get("spoiled",0): lines.append("托盘上有 %d 批食品已变质，清空后才能再开工。"%plan.spoiled)
	var active:=PackedStringArray()
	if plan.running: active.append("在做 %d 台"%plan.running)
	if plan.paused: active.append("暂停 %d 台"%plan.paused)
	if plan.ready: active.append("明早约可取 %d 批"%plan.ready)
	if active: lines.append("　".join(active))
	if due: lines.append("明日到期 %d 单"%due)
	if not risks and s.market.debt>0 and d.cash>0:
		lines.append("今晚补退定金 %d G。"%mini(s.market.debt,d.cash))
	if s.flow.stage=="ready": lines.append("明早开张，开业金 100 G。")
	elif d.raid=="fresh" and not risks: lines.append("睡下就错过今晚的夜探。")
	if s.facilities.chillers().size()>s.power.energy: lines.append("储能不足，部分冷柜今晚按常温保存。")
	if risks:
		lines=["、".join(risks)+"，现在睡下会永久结束本局。"]
	if s.flow.stage=="trading" and (s.body.food<s.body.FOOD or s.body.water<s.body.WATER):
		lines.append("今天"+s.body.daily_need()+"。")
		var source:=_provisions(s,risks)
		if source!="": lines.append(source)
	elif state!="" and not risks:
		lines.append(("今天已补足，明早仍会" if s.flow.stage=="trading" else "醒来时会")+state.replace("  ","、")+"。")
	var px:=T.px(21)
	var width:=662 if p.large_type else 512
	var max_width:=914 if p.large_type else 686
	for note in lines:
		width=mini(max_width,maxi(width,ceili(T.story().get_string_size(note,0,-1,px).x)+94))
	var rows:=Reading.rows("\n".join(lines),width-94,px)
	var step:=T.px(35)
	var top:=115 if p.large_type else 98
	var y:=top+step*rows.size()+(20 if rows else 0)
	var button_h:=72 if p.large_type else 56
	_card(p,"休息到明早",width,y+button_h+26)
	if rows:
		var message:Label=p._label("\n".join(rows),44,top,width-88,step*rows.size(),px,T.RUST if risks else T.PAPER)
		Reading.typeset(message,px,step)
	var action_w:=252 if p.large_type else 194
	var cancel:Button=p._btn("先不睡","back",35,y,action_w,false,button_h,px)
	p._btn("仍然睡下" if risks else "睡下","settle/"+("final" if risks else "safe"),width-35-action_w,y,action_w,not risks,button_h,T.px(22))
	if risks: cancel.grab_focus()
