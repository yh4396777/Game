extends RefCounted
const Relative = preload("res://core/relative_time.gd")
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Lines=preload("res://shop/order_lines.gd")
const Food=preload("res://pack/consumables.gd")
const Stock=preload("res://shop/supplies.gd")
const Plan=preload("res://shop/order_planning.gd")
const Charcoal=preload("res://ui/charcoal.gd")
const Goods=preload("res://shop/landed_goods.gd")

# 与交货核验共用库存口径，排除在途订单和证据不符合要求的水。
static func requirements(p,order:Dictionary,x:int,y:int,right:int) -> void:
	var s=p.s
	for line in Lines.rows(order):
		var have:=Lines.stock(s.inv,line)
		var needed:=Lines.target(line)
		var unit:=Lines.unit(line)
		var name:="%s　%d%s"%[Lines.description(s.inv,line),needed,unit]
		var count:="%s %d%s"%["验质合格" if line.has("ml") or line.kind=="distilled" else "合格",have,unit]
		if not have: count="还差 %d%s"%[needed,unit]
		elif have<needed: count+="　还差 %d%s"%[needed-have,unit]
		else: count="已备齐"
		L.icon(p,line.kind,x,y+2,50)
		L.label(p,name,x+68,y,395,54,22)
		L.right(p,count,x+465,y,right-x-465,54,20,T.PAPER if have<needed else T.MINT)
		y+=57

static func source(p,order:Dictionary,alternative:=false) -> Dictionary:
	if not Stock.local_open(p.s): return {}
	var plan:=Plan.estimate(p.s,order,p.get_meta("cart",[]))
	var index:=int(alternative)
	return plan.links[index] if plan.links.size()>index else {}

static func guidance(p,plan:Dictionary,x:int,y:int,width:int,count:int) -> String:
	var line:=0
	var shown:=PackedStringArray()
	for note in plan.notes:
		if note=="" or note in shown: continue
		var rows:=preload("res://ui/reading.gd").rows(note,L.col(p,width),T.px(20),T.FONT)
		if line+rows.size()>count: break
		var tone:=T.RUST if line==0 and plan.risk else (T.PAPER if line==0 else T.SOFT)
		shown.append(note)
		for body in rows:
			L.label(p,body,x,y+line*45,width,45,20,tone)
			line+=1
	return "　".join(shown)

# 两张订单都能挑同一件实物，计数保持可交数量，另提示同时交付时的缺口。
static func shared_shortage(s,order:Dictionary) -> String:
	for line in Lines.rows(order):
		var target:=Lines.target(line)
		var stock:=Lines.stock(s.inv,line)
		if stock<target: continue
		for other in s.market.orders.values():
			if other.id==order.id: continue
			for row in Lines.rows(other):
				if row.kind!=line.kind or row.has("ml")!=line.has("ml") or row.min_q!=line.min_q: continue
				if row.get("original","")!=line.get("original","") or row.get("fresh",false)!=line.get("fresh",false): continue
				if Lines.stock(s.inv,row)==stock: target+=Lines.target(row)
		if target>stock: return "%s共用库存　各单合计还缺 %d%s"%[s.inv.info(line.kind).name,target-stock,Lines.unit(line)]
	return ""

static func _preview(p,offer:Dictionary) -> void:
	var s=p.s
	if offer.is_empty():
		L.label(p,"还没人来订货",51,121,860,55,23,T.SOFT)
		return
	var partner:bool=offer.has("buyer")
	var action:String="market/partner:"+offer.buyer if partner else "market/offer"
	L.label(p,offer.name+("的批购单" if partner else "的委托"),51,98,595,63,26)
	L.right(p,Relative.when(offer.due,s.day.day)+"到店取货",660,98,380,63,22,T.SOFT)
	requirements(p,offer,51,178,1040)
	var plan:=Plan.estimate(s,offer,p.get_meta("cart",[]))
	var y:=190+Lines.rows(offer).size()*57
	var advice:=guidance(p,plan,51,y,985,2)
	var foot:=int(p.card.size.y)-95-(79 if p.s.market.debt else 0)
	L.right(p,"总价　%d G"%offer.total,401,foot,350,60,24,T.GOLD)
	var view:=L.button(p,"查看委托",action,799,foot,242,true,60)
	view.set_meta("entry",true)
	view.accessibility_description=advice

static func board(p,key:String) -> void:
	var s=p.s
	var m=s.market
	var orders:Array=m.orders.values()
	orders.sort_custom(func(a,b):return a.due<b.due if a.due!=b.due else a.id<b.id)
	var first:bool=s.trade.queue.any(func(g):return g.id=="first")
	var offer:Dictionary={} if first else m.offer(s)
	if not orders and not first and not offer:
		for partner in m.partners:
			offer=m.partner_offer(s,partner)
			if offer: break
	var height:=756
	if not orders:
		height=222 if not offer else 415+Lines.rows(offer).size()*57
	elif orders.size()==1:
		height=575
	if m.debt and height<700: height+=79
	L.open(p,"顾客订单",1096,height,1312,height)
	var foot:=height-95
	if offer and orders: L.button(p,offer.name+"委托","market/offer",342,26,239,false,52,19).set_meta("entry",true)
	if m.partner_count(s)>int(not orders and offer.has("buyer")): L.button(p,"街坊批购","market/buyers",603,26,181,false,52,19)
	if offer or m.debt or orders: L.right(p,T.money(s.day.cash),801,27,198,50,22,T.SOFT)
	if orders.is_empty():
		_preview(p,offer)
	else:
		if key=="": key=p.get_meta("order_row","")
		if not m.orders.has(key): key=orders.front().id
		p.set_meta("order_row",key)
		var page:=floori(orders.find(m.orders[key])/2.)
		var current:Button
		for i in mini(2,orders.size()-page*2):
			var o:Dictionary=orders[i+page*2]
			var row:=L.button(p,"","market/counter:"+o.id,35,99+i*102,1023,false,100)
			L.mark(row,key==o.id,true)
			if key==o.id:
				row.set_meta("entry",true)
				current=row
			var y:=98+i*102
			var status:=Relative.when(o.due,s.day.day)+"取货"
			var summary:=PackedStringArray()
			for line in Lines.rows(o):
				summary.append("%s  %d / %d%s"%[Lines.description(s.inv,line),Lines.stock(s.inv,line),Lines.target(line),Lines.unit(line)])
			var cash:="尾款 %d G"%(o.total-o.deposit) if o.deposit else "交货收款 %d G"%o.total
			var held:int=m.locked(s,o).size()
			if held: cash="标记 %d 件　"%held+cash
			row.accessibility_name=o.name+"　"+status+"　"+"　".join(summary)+"　"+cash
			L.icon(p,o.kind,57,y+15,70)
			L.label(p,"%s　 %s"%[o.name,status],151,y,487,52,22,T.PAPER if key==o.id else T.SOFT)
			L.right(p,cash,643,y,393,52,20,T.GOLD if key==o.id else T.SOFT)
			L.label(p,"　　".join(summary),151,y+49,891,50,20,T.SOFT)
		var selected:Dictionary=m.orders[key]
		var plan:=Plan.estimate(s,selected,p.get_meta("cart",[]))
		var shared:=shared_shortage(s,selected)
		if shared:
			plan.notes.push_front(shared)
			plan.risk=true
		var y:=314 if orders.size()>1 else 209
		if orders.size()>2:
			if page>0: L.button(p,"上一页","market/counter:"+orders[(page-1)*2].id,46,y,129,false,50,19)
			L.label(p,"%d / %d"%[page+1,ceili(orders.size()/2.)],186,y,94,50,19,T.SOFT)
			if (page+1)*2<orders.size(): L.button(p,"下一页","market/counter:"+orders[(page+1)*2].id,276,y,129,false,50,19)
		if selected.deposit:
			var terms:="总价 %d G　已收定金 %d G　失约全退"%[selected.total,selected.deposit]
			L.right(p,terms,420,y,605,50,T.CAPTION,T.SOFT)
		if selected.deposit or orders.size()>2: y+=50
		var action_y:=foot-79 if m.debt else foot
		current.accessibility_description=guidance(p,plan,61,y,974,mini(4,floori((action_y-y-8)/45.)))
		var links:int=mini(2,plan.links.size()) if Stock.local_open(s) else 0
		var tagging:bool=s.inv.owned().any(func(item):return Lines.tag_matches(s.inv,selected,item) or Lines.has_tag(item,key))
		if tagging:
			L.entry(p,"标记实物","market/tags:"+key,813-links*309,action_y,227,links==0,60,20)
		for n in links:
			var link:Dictionary=plan.links[n]
			L.entry(p,link.label,"order_source/"+key+(":alt" if n else ""),750-309*n,action_y,290,n==0,60,20)
	if m.debt>0:
		p._line(foot-17)
		L.button(p,"退款 %d G"%mini(s.day.cash,int(m.debt)),"deal/pay",412,foot,218).disabled=s.day.cash<=0
		L.right(p,"待退定金 %d G"%m.debt,659,foot,378,54,19,T.SOFT)

static func _item_row(p,item:Dictionary,y:int,picked:bool,enabled:bool) -> Button:
	var s=p.s
	var label:=Goods.title(item,s.inv.info(item.kind).name)
	var detail:String=Food.freshness(item)
	if s.inv.liquid(item)!="":
		detail=("%d mL　"%item.ml)+(Food.proof(item) if s.inv.liquid(item)=="water" else detail)
	elif detail=="": detail="成色 %d"%item.q
	var where:String=s.inv.bin_name(item.loc) if s.inv.is_bin(item.loc) else {"bag":"背包","store":"库房","shelf":"主陈列柜"}.get(item.loc,"店内")
	var action:="取消" if picked else ("选择" if enabled else "不符合")
	var row:=L.button(p,"","order_item/"+item.id,38,y,1015,false,63)
	L.mark(row,picked,true)
	row.disabled=not enabled and not picked
	var loc:="%s　%d 行 %d 列"%[where,item.y+1,item.x+1]
	row.accessibility_name="%s　%s　%s　%s"%[label,loc,detail,action]
	L.icon(p,Charcoal.study(item),60,y+8,47)
	L.label(p,label,119,y+6,199,50,T.CAPTION)
	# 名称和格位分列，长柜名不会把下一件的行列号推走。
	L.label(p,where,323,y+6,166,50,T.CAPTION,T.SOFT)
	L.label(p,"%d行 %d列"%[item.y+1,item.x+1],493,y+6,121,50,T.CAPTION,T.SOFT)
	L.label(p,detail,620,y+6,306,50,T.CAPTION)
	L.right(p,"✓" if picked else ("" if enabled else action),932,y+6,99,50,20,T.MINT if picked else T.SOFT)
	return row

static func items(p,id:String,pickup:bool) -> void:
	var s=p.s
	var order:Dictionary=s.market.orders.get(id,{})
	if order.is_empty() or (pickup and (not s.trade.serving or s.trade.current().get("pickup")!=id)):
		board(p,"")
		return
	var rows:=Lines.rows(order)
	var index:=clampi(int(p.arg.get_slice(":",2)),0,rows.size()-1)
	var line:Dictionary=rows[index]
	# 各项只列自己的货，整张单沿用最大项的高度，换项时页签不跳动。
	var groups:=[]
	for row in rows: groups.append([])
	for item in s.inv.owned():
		if not Lines.owned(s.inv,item): continue
		var matched:=false
		for n in rows.size():
			if Lines.matches_kind(s.inv,rows[n],item):
				groups[n].append(item)
				matched=true
		# 货物变过样，仍可在首项撤销旧标。
		if not pickup and not matched and Lines.has_tag(item,id): groups[0].append(item)
	var candidates:Array=groups[index]
	candidates.sort_custom(func(a,b):return a.id<b.id)
	var pages:=maxi(1,ceili(candidates.size()/5.))
	var page:=clampi(int(p.arg.get_slice(":",3)),0,pages-1)
	var draft:Dictionary=p.get_meta("order_items",{}) if pickup else {}
	var result:=Lines.check(s.inv,order,draft)
	var changed:bool=not result.stale.is_empty()
	if changed:
		for uid in result.stale: draft.erase(uid)
		result=Lines.check(s.inv,order,draft)
	if pickup: p._bind_trade_pack()
	var prefix:="market/"+("pickup:" if pickup else "tags:")+id+":"
	var top:=245 if pickup or rows.size()>1 else 177
	var slots:=1
	for group in groups: slots=maxi(slots,group.size())
	var height:=top+mini(slots,5)*67+(86 if slots>5 else 30)
	if pickup: height=756
	L.open(p,("交货　" if pickup else "标记　")+order.name,1096,height,1312,height+4,not pickup)
	var payment:="已收定金 %d G　尾款 %d G"%[order.deposit,order.total-order.deposit] if order.deposit else "交货收款 %d G"%order.total
	L.right(p,payment,526,29,472,47,21)
	for n in rows.size():
		var target:="%d%s"%[Lines.target(rows[n]),Lines.unit(rows[n])]
		var label:=Lines.description(s.inv,rows[n])+"　"+(("%d / "%result.counts[n]) if pickup else "")+target
		if rows.size()==1:
			L.label(p,label,51,102,780,62,23)
		else:
			L.mark(L.button(p,label,prefix+str(n)+":0",42+n*513,102,502,false,62,20),index==n).set_meta("entry",index==n)
	var notice:String=""
	# 标记按整件存放，水也按容器标记。只有交货才按每一项核对精确数量与毫升。
	if not pickup:
		L.right(p,"本单已标 %d 件"%s.market.locked(s,order).size(),782,110 if rows.size()==1 else 174,250,47,20,T.SOFT)
	if pickup: notice=result.error
	if changed: notice="刚才挑的货有变动，得再挑一次。　"+notice
	if pickup and p.show_keys and not changed: notice+="　"+preload("res://ui/keymap.gd").hint(KEY_TAB,"背包",true)
	if notice!="": L.label(p,notice,51,177,994,55,21,T.SOFT)
	if candidates.is_empty(): L.label(p,"手上没有合适的"+s.inv.info(line.kind).name,50,top+6,805,54,21)
	var needs_entry:=rows.size()==1
	for n in mini(5,candidates.size()-page*5):
		var item:Dictionary=candidates[page*5+n]
		var picked:bool=draft.has(item.id) if pickup else Lines.has_tag(item,id)
		var eligible:=not pickup or Lines.amount(s.inv,line,item)>0
		var row:=_item_row(p,item,top+n*67,picked,eligible)
		if needs_entry and not row.disabled:
			row.set_meta("entry",true)
			needs_entry=false
	L.pager(p,prefix+str(index)+":",page,pages,"",370,top+341)
	if pickup:
		L.button(p,"返回","back",41,663,139).set_meta("entry",needs_entry)
		var debt:=maxi(0,order.deposit-s.day.cash)
		var decline:="失约，退 %d G"%order.deposit if order.deposit else "这单交不了"
		if debt: decline="失约　现退 %d G　欠退 %d G"%[order.deposit-debt,debt]
		L.button(p,decline,"order_decline/"+id,249,663,431,false,56,19)
		L.button(p,"确认交货","order_submit/"+id,811,663,240,true).disabled=result.error!=""

static func act(g,op:String,id:String) -> String:
	var p=g.panel
	var s=g.s
	var mode:String=p.arg.get_slice(":",0)
	if p.page!="market" or mode not in ["pickup","tags"]: return "这单对不上了，回订单簿再看看。"
	var key:String=p.arg.get_slice(":",1)
	var o:Dictionary=s.market.orders.get(key,{})
	if o.is_empty(): return "这单对不上了，回订单簿再看看。"
	var draft:Dictionary=p.get_meta("order_items",{})
	if op=="order_item":
		if mode=="tags": return s.market.toggle_tag(s,key,id)
		return Lines.choose(s.inv,o,draft,int(p.arg.get_slice(":",2)),id)
	if key!=id or mode!="pickup": return "这单对不上了，回订单簿再看看。"
	var error:String=s.market.submit(s,key,draft,op=="order_decline")
	if error!="":
		for uid in Lines.check(s.inv,o,draft).stale: draft.erase(uid)
	else:
		p.set_meta("pickup_reply",{"who":o.name,"line":s.trade.Dialogue.response(o,op=="order_submit")})
	return error
