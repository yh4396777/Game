extends RefCounted
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Lines=preload("res://shop/order_lines.gd")
const Food=preload("res://pack/consumables.gd")
const Stock=preload("res://shop/supplies.gd")

# 与交货核验共用库存口径，排除在途订单和证据不符合要求的水。
static func requirements(p,order:Dictionary,x:int,y:int,right:int) -> void:
	var s=p.s
	for line in Lines.rows(order):
		var have:=Lines.stock(s.inv,line)
		var needed:=Lines.target(line)
		var unit:=Lines.unit(line)
		var name:="%s　%d%s"%[Lines.description(s.inv,line),needed,unit]
		var count:="%s %d%s"%["已证合格" if line.has("ml") or line.kind=="distilled" else "合格",have,unit]
		if have<needed: count+="　还差 %d%s"%[needed-have,unit]
		L.label(p,name,x,y,331,54,22)
		L.right(p,count,x+335,y,right-x-335,54,20,T.SOFT)
		y+=57

static func risk(s,order:Dictionary) -> String:
	var fresh:=false
	var slots:int=Stock.LIMIT-s.flow.deliveries.size()
	var caution:=""
	for line in Lines.rows(order):
		if line.get("fresh",false) and Food.NIGHTS.has(line.kind) and Food.NIGHTS[line.kind][0]<=4: fresh=true
		var missing:=Lines.target(line)-Lines.stock(s.inv,line)
		if missing<=0 or not Stock.STOCK.has(line.kind): continue
		if line.kind in Stock.PORT:
			var eta:=Stock.arrival(s,[line.kind])
			if eta>order.due: return "港口新单第 %d 日到，赶不上取货。"%eta
		if s.flow.rank<2 or line.has("ml") or not Stock.allowed(s,line.kind): continue
		var quota:=Stock.remaining(s,line.kind)
		if quota==0: caution="%s今日订购限额已用完。"%s.inv.info(line.kind).name
		elif quota<missing: caution="%s今天还能订 %d 件。"%[s.inv.info(line.kind).name,quota]
		slots-=missing
	if fresh: return "常温过夜就不算新鲜，尽量在第 %d 日到货。"%order.due
	if slots<0: return "配送箱余位不足，补订前先腾出 %d 个位置。"%(-slots)
	return caution

static func _preview(p,offer:Dictionary,first:bool) -> void:
	var s=p.s
	if offer.is_empty() and not first:
		for partner in s.market.partners:
			offer=s.market.partner_offer(s,partner)
			if offer: break
	if offer.is_empty():
		L.label(p,"目前没有进行中的订单。",64,278,860,55,23,T.SOFT)
		return
	var partner:bool=offer.has("buyer")
	var action:String="market/partner:"+offer.buyer if partner else "market/offer"
	L.icon(p,offer.kind,72,235,124 if p.large_type else 107)
	L.label(p,offer.name+("的批购单" if partner else "的委托"),226,154,479,63,27)
	L.right(p,"第 %d 日到店取货"%offer.due,719,154,311,63,22,T.SOFT)
	requirements(p,offer,226,247,1030)
	L.label(p,risk(s,offer),226,374,804,53,20,T.RUST)
	L.label(p,"订单总价　%d G"%offer.total,226,466,446,62,23)
	L.button(p,"查看委托",action,802,466,228,true,62).set_meta("entry",true)

static func board(p,key:String) -> void:
	var s=p.s
	var m=s.market
	var orders:Array=m.orders.values()
	orders.sort_custom(func(a,b):return a.due<b.due if a.due!=b.due else a.id<b.id)
	L.open(p,"顾客订单",1096,756)
	var first:bool=s.trade.queue.any(func(g):return g.id=="first")
	var offer:Dictionary={} if first else m.offer(s)
	if offer and orders: L.button(p,offer.name+"委托","market/offer",342,26,239,false,52,19).set_meta("entry",true)
	if m.partners: L.button(p,"街坊批购","market/buyers",603,26,181,false,52,19)
	L.right(p,"%d G"%s.day.cash,801,27,198,50,22)
	if orders.is_empty():
		_preview(p,offer,first)
	else:
		if key=="": key=p.get_meta("order_row","")
		if not m.orders.has(key): key=orders.front().id
		p.set_meta("order_row",key)
		var page:=floori(orders.find(m.orders[key])/3.)
		for i in mini(3,orders.size()-page*3):
			var o:Dictionary=orders[i+page*3]
			var row:=L.button(p,"","market/counter:"+o.id,35,104+i*111,1023,false,105)
			L.mark(row,key==o.id,true)
			if key==o.id: row.set_meta("entry",true)
			var y:=103+i*111
			var status:="今日取货" if s.day.day==o.due else "进行中"
			var summary:=PackedStringArray()
			for line in Lines.rows(o):
				summary.append("%s  %d / %d%s"%[Lines.description(s.inv,line),Lines.stock(s.inv,line),Lines.target(line),Lines.unit(line)])
			row.accessibility_name=o.name+"　"+status+"　"+"　".join(summary)
			L.label(p,"%s　 第 %d 日　 %s"%[o.name,o.due,status],61,y,591,52,22)
			var cash:="尾款 %d G"%(o.total-o.deposit) if o.deposit else "交货收款 %d G"%o.total
			var held:int=m.locked(s,o).size()
			L.right(p,("标记 %d 件　"%held if held else "")+cash,629,y,396,52,20,T.SOFT)
			L.label(p,"　　".join(summary),61,y+49,970,50,20,T.SOFT)
		if page>0: L.button(p,"上一页","market/counter:"+orders[(page-1)*3].id,46,452,139)
		if orders.size()>3: L.label(p,"%d / %d"%[page+1,ceili(orders.size()/3.)],207,455,125)
		if (page+1)*3<orders.size(): L.button(p,"下一页","market/counter:"+orders[(page+1)*3].id,339,452,139)
		var selected:Dictionary=m.orders[key]
		if selected.deposit:
			L.label(p,"%s　 总价 %d G　 已收定金 %d G"%[selected.name,selected.total,selected.deposit],46,540,682,55,21)
		elif key=="clinic":
			L.label(p,"蒸馏水须整瓶并验质，密封容器须空置。",46,540,751,55,21,T.SOFT)
		if s.inv.owned().any(func(item):return Lines.tag_matches(s.inv,selected,item) or Lines.has_tag(item,key)):
			L.button(p,"标记实物","market/tags:"+key,822,538,225,true)
	p._line(627)
	L.button(p,"返回","back",46,655,146).set_meta("entry",true)
	if m.debt>0:
		L.button(p,"退款 %d G"%mini(s.day.cash,int(m.debt)),"deal/pay",412,655,218).disabled=s.day.cash<=0
		L.right(p,"待退定金 %d G"%m.debt,659,656,378,54,19,T.SOFT)

static func _item_row(p,item:Dictionary,index:int,picked:bool,enabled:bool) -> void:
	var s=p.s
	var y:=245+index*67
	var label:String=s.inv.info(item.kind).name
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
	L.label(p,label,59,y+6,201,50,19)
	L.label(p,loc,265,y+6,311,50,16 if where.length()>5 else 18,T.SOFT)
	L.label(p,detail,583,y+6,302,50,19)
	L.right(p,action,886,y+6,145,50,19,T.PAPER if picked else T.SOFT)

static func items(p,id:String,pickup:bool) -> void:
	var s=p.s
	var order:Dictionary=s.market.orders.get(id,{})
	if order.is_empty() or (pickup and (not s.trade.serving or s.trade.current().get("pickup")!=id)):
		board(p,"")
		return
	var rows:=Lines.rows(order)
	var index:=clampi(int(p.arg.get_slice(":",2)),0,rows.size()-1)
	var line:Dictionary=rows[index]
	var candidates:Array=s.inv.owned().filter(func(item):return Lines.owned(s.inv,item) and (Lines.matches_kind(s.inv,line,item) or (not pickup and Lines.has_tag(item,id))))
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
	L.open(p,("交货　" if pickup else "标记　")+order.name,1096,756)
	L.right(p,"定金 %d G　尾款 %d G"%[order.deposit,order.total-order.deposit],526,29,472,47,21)
	for n in rows.size():
		var count:int=result.counts[n] if pickup else Lines.stock(s.inv,rows[n])
		var label:="%s　%d / %d%s"%[Lines.description(s.inv,rows[n]),count,Lines.target(rows[n]),Lines.unit(rows[n])]
		L.mark(L.button(p,label,prefix+str(n)+":0",42+n*513,102,502,false,62,20),index==n).set_meta("entry",index==n)
	var notice:String=""
	if pickup: notice=result.error
	if changed: notice="已撤下发生变化的货物。"+notice
	if pickup and p.show_keys and not changed: notice+="　"+preload("res://ui/keymap.gd").hint(KEY_TAB,"背包",true)
	L.label(p,notice,51,177,994,55,21,T.SOFT)
	if candidates.is_empty(): L.label(p,"店内和背包里都没有这类货。",50,335,805,54,21)
	for n in mini(5,candidates.size()-page*5):
		var item:Dictionary=candidates[page*5+n]
		var picked:bool=draft.has(item.id) if pickup else Lines.has_tag(item,id)
		var eligible:=not pickup or Lines.amount(s.inv,line,item)>0
		_item_row(p,item,n,picked,eligible)
	L.pager(p,prefix+str(index)+":",page,pages,"",370,586)
	L.button(p,"返回","back",41,663,139)
	if pickup:
		var debt:=maxi(0,order.deposit-s.day.cash)
		var decline:="失约，退 %d G"%order.deposit if order.deposit else "确认失约"
		if debt: decline+="　欠退 %d G"%debt
		L.button(p,decline,"order_decline/"+id,249,663,431,false,56,19)
		L.button(p,"确认交货","order_submit/"+id,811,663,240,true).disabled=result.error!=""

static func act(g,op:String,id:String) -> String:
	var p=g.panel
	var s=g.s
	var mode:String=p.arg.get_slice(":",0)
	if p.page!="market" or mode not in ["pickup","tags"]: return "订单页面已关闭。"
	var key:String=p.arg.get_slice(":",1)
	var o:Dictionary=s.market.orders.get(key,{})
	if o.is_empty(): return "订单已处理。"
	var draft:Dictionary=p.get_meta("order_items",{})
	if op=="order_item":
		if mode=="tags": return s.market.toggle_tag(s,key,id)
		return Lines.choose(s.inv,o,draft,int(p.arg.get_slice(":",2)),id)
	if key!=id or mode!="pickup": return "请重新选择订单。"
	var error:String=s.market.submit(s,key,draft,op=="order_decline")
	if error!="":
		for uid in Lines.check(s.inv,o,draft).stale: draft.erase(uid)
	else:
		p.set_meta("pickup_reply","%s　「%s」"%[o.name,s.trade.Dialogue.response(o,op=="order_submit")])
	return error
