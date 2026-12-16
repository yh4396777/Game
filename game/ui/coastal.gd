extends RefCounted
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Chart=preload("res://ui/coastal_chart.gd")
const Coast=preload("res://shop/coastal.gd")
const Local=preload("res://shop/street_trade.gd")
const TABS:={"local":"街坊生意","sea":"沿海货运","flags":"归航簿"}

static func render(p)->void:
	var s=p.s
	var c=s.coast
	var page:String=p.arg.get_slice(":",0)
	var key:String=p.arg.get_slice(":",1) if ":" in p.arg else ""
	var home:bool=page in ["local","sample","send"]
	var tab:="local" if home else ("flags" if page in ["flags","charter"] else "sea")
	var draft:Array=p.get_meta("voyage_draft",[])
	var delay:int=p.get_meta("voyage_delay",0)
	var rows:Array=c.quote(s,draft,delay)
	var code:String=c.route(rows)
	if c.voyage: code=c.route(c.voyage.rows)
	elif c.receipt: code=c.receipt.route
	var choosing:bool=page=="sea" and not c.receipt and not c.voyage and s.flow.rank>=3 and (c.pennants.is_empty() or c.mode!="")
	var height:=712 if choosing else 764
	L.open(p,"",1152,height,1410,794)
	var i:=0
	for k in TABS:
		var on:bool=k==tab
		var b:=L.button(p,TABS[k],"voyage/"+k,28+i*174,22,164,false,62,26 if on else 21)
		b.add_theme_color_override("font_color",T.FOCUS if on else T.SOFT)
		if on:
			b.add_theme_font_override("font",T.story())
			b.draw.connect(func():b.draw_line(Vector2(28,b.size.y+11),Vector2(b.size.x-28,b.size.y+11),T.GOLD,2.5))
		i+=1
	L.right(p,T.money(s.day.cash),773,27,255,54,21,T.SOFT)
	p._line(96)
	Chart.new().attach(p,"" if home else code,key,home)
	var bottom:=624 if p.large_type else 546
	if tab=="flags":
		if c.trips:
			L.label(p,"累计",46,bottom,120,51,19,T.SOFT)
			L.right(p,T.money(c.earned),188,bottom,302,51,23,T.GOLD)
			if c.trips>1:
				L.label(p,"单航最高",46,bottom+54,156,51,19,T.SOFT)
				L.right(p,T.money(c.best),187,bottom+54,303,51,22,T.PAPER)
		else: L.paragraph(p,c.next_goal(s),45,bottom,463,119,19,T.SOFT)
	elif home:
		var left:int=s.local_trade.remaining(s)
		var text:="送样   %d → %d"%[left,maxi(left-1,0)] if page=="send" else "送样   %d / %d"%[left,1+int(s.facilities.expansions.has("ground"))]
		L.label(p,text,46,bottom,427,52,20,T.SOFT)
	elif choosing and s.facilities.expansions.has("roof"):
		for offset in 2:
			var caption:="明日潮" if offset else "今日潮"
			var pick:=L.button(p,caption,"voyage/tide:"+str(offset),72+203*offset,bottom-18,192,false,43,18)
			L.mark(pick,delay==offset)
	elif page=="sea" and c.voyage:
		L.label(p,"第 %d 日"%s.day.day,45,bottom,434,54,20,T.SOFT)
	match page:
		"local": _local(p)
		"sample","load": _stock(p,key,home,rows.size(),delay)
		"send": _confirm_local(p,key)
		"flags": _history(p)
		"charter": _charter(p,key)
		"cargo": _confirm(p,rows,delay)
		_:
			if c.receipt: _return_goods(p)
			elif c.voyage: _sailing(p)
			elif s.flow.rank<3:
				L.label(p,"Lv.3   重开沿海货运",554,141,526,56,25,T.GOLD)
				L.label(p,"当前    Lv.%d"%s.flow.rank,553,212,422,52,21,T.SOFT)
				L.button(p,"去看街坊生意","voyage/local",554,610,351,true)
			elif c.pennants and c.mode=="": _charter(p,"")
			else: _plan(p,rows,delay)

static func names(s,kinds:Array)->String:
	var labels:=PackedStringArray()
	for kind in kinds: labels.append(s.inv.info(kind).name)
	return "、".join(labels)

static func rule(p,x:int,y:int,w:int)->void:
	var line:=ColorRect.new()
	line.color=T.RULE
	line.position=Vector2(L.col(p,x),y)
	line.size=Vector2(L.col(p,w),1.6)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.card.add_child(line)

static func primary(p,caption:String,cmd:String,x:int,y:int,w:int,entry:=true)->Button:
	var b:=L.button(p,caption,cmd,x,y,w,true,74,26)
	b.set_meta("entry",entry)
	b.add_theme_font_override("font",T.story())
	b.add_theme_color_override("font_color",T.GOLD)
	return b

static func _local(p)->void:
	var s=p.s
	var a=s.local_trade
	var i:=0
	for k in Local.BONDS:
		var row:Dictionary=Local.BONDS[k]
		var y:=131+i*144
		var level:int=a.progress.get(k,0)
		var gift:bool=level>0 and not a.claimed.has(k)
		var served:bool=a.dates.get(k)==s.day.day
		var need:String=names(s,row.needs[a.stage(k)]) if level<3 else Coast.SPECIAL[k]
		if level==4: need="已作保    "+Coast.PORTS[k].name
		L.label(p,row.name,566,y,301,54,24)
		if gift: L.button(p,"领"+s.inv.info(row.gift).name,"voyage/gift:"+k,895,y,213,true,57,19)
		elif served: L.right(p,"今日已交",910,y,185,56,20,T.SOFT)
		else: L.button(p,"选货","voyage/sample:"+k,949,y,154,false,56,20)
		L.paragraph(p,need,567,y+60,541,76,19,T.SOFT)
		i+=1
		if i<3: rule(p,566,y+128,536)
	var missed:Dictionary=a.missed(s)
	if missed:
		rule(p,566,546,536)
		L.label(p,"补送    "+s.inv.info(missed.kind).name,566,572,363,54,21,T.GOLD)
		L.button(p,"选货","voyage/sample:M",949,572,154,true)
		L.label(p,"%s    第 %d 日前"%[missed.name,missed.day+2],566,633,535,53,18,T.SOFT)
	else:
		var count:int=s.market.partner_count(s)
		if count and p.get_meta("coast_origin","")=="counter_stock": L.button(p,"批购单    %d"%count,"voyage/orders",557,591,245,true)

static func _stock(p,k:String,home:bool,index:int,delay:int)->void:
	var s=p.s
	var a=s.local_trade
	var c=s.coast
	var rows:Array=a.stock(s,k) if home else c.stock(s,k)
	var page:int=clampi(int(p.arg.get_slice(":",2)),0,maxi(0,ceili(rows.size()/4.)-1))
	var desc:=""
	var who:=""
	if k=="M":
		var r:Dictionary=a.missed(s)
		if not r: return
		who=r.name+"  ·  上次缺货"
		desc=s.inv.info(r.kind).name+" × 1"+("    品质 ≥ %d"%r.q if r.q>1 else "")
	elif home:
		var b:Dictionary=Local.BONDS[k]
		who=b.name
		desc=names(s,b.needs[a.stage(k)]) if a.stage(k)<3 else Coast.SPECIAL[k]
		if a.dates.get(k)==s.day.day: desc="今日已交货"
	else:
		who=c.PORTS[k].name
		desc=names(s,c.PORTS[k].needs)
		if c.referral(s,k)!="": desc+="。介绍人 · "+c.referral(s,k)
	L.label(p,who,550,119,552,58,25,T.GOLD)
	if rows and home and a.remaining(s)<=0:
		L.label(p,"今日送样已用完",550,595,510,54,19,T.RUST)
	if rows.is_empty():
		L.paragraph(p,desc,550,185,550,114,19)
		if a.dates.get(k,0)!=s.day.day:
			L.label(p,"暂无可交货品",550,335,531,56,21,T.SOFT)
			var parts:Array=a.shopping(s,k,p.get_meta("cart",[])) if home else []
			if parts:
				for j in parts.size(): L.icon(p,parts[j],550+83*j,435,67)
				L.button(p,"加入采购清单","voyage/shop:"+k,804,439,288,true,61,21)
			elif home and k!="M" and s.flow.rank==1 and a.BONDS[k].needs[a.stage(k)].any(func(kind):return s.neighbours.STOCK.has(kind)):
				L.button(p,"去旧街摊","voyage/stall:"+k,547,443,253,true)
	for i in mini(4,rows.size()-page*4):
		var item:Dictionary=rows[page*4+i]
		var price:int=a.quote(s,k,item) if home else c.price(s,c.leg(s,k,item,index,delay),s.flow.rank)
		var y:=194+i*99 if home and a.remaining(s)<=0 else 207+i*105
		L.icon(p,item.kind,545,y,55)
		L.label(p,s.inv.info(item.kind).name+("   印" if k!="M" and c.signature(k,item) else ""),613,y-6,276,42,20,T.GOLD if k!="M" and c.signature(k,item) else T.PAPER)
		var place:String={"shelf":"薄柜","bag":"背包","kitchen":"副柜","store":"仓库"}.get(item.loc,"")
		var tag:="品质 %d   %s"%[item.q,place]
		if item.has("sewn"): tag="品质 %d   针脚 %d"%[item.q,item.sewn.seams]
		L.label(p,tag,613,y+36,296,42,18,T.SOFT)
		rule(p,550,y+92,550)
		var cmd:String=("send:" if home else "pick:")+k+":"+item.id
		var pick:=L.button(p,T.money(price,true),"voyage/"+cmd,916,y,184,false,62,20)
		pick.disabled=home and a.remaining(s)<=0
		pick.accessibility_name="选择"+s.inv.info(item.kind).name+"，"+tag+"，"+T.money(price)
		if i==0 and not pick.disabled: pick.set_meta("entry",true)
	L.button(p,"返回","back",549,667,139)
	if page: L.button(p,"上一页","voyage/"+("sample" if home else "load")+":"+k+":"+str(page-1),727,667,169)
	if (page+1)*4<rows.size(): L.button(p,"下一页","voyage/"+("sample" if home else "load")+":"+k+":"+str(page+1),916,667,176)

static func _confirm_local(p,k:String)->void:
	var s=p.s
	var pick:Dictionary=p.get_meta("local_pick",{})
	var item:Dictionary=s.inv.items.get(pick.get("id",""),{})
	if not item: return
	L.label(p,"交给"+pick.buyer,551,126,520,59,25,T.GOLD)
	L.icon(p,item.kind,550,226,94)
	L.label(p,s.inv.info(item.kind).name,672,221,396,58,24)
	L.label(p,"品质 %d"%item.q,671,282,403,52,20,T.SOFT)
	var warning:=""
	if item.kind=="beef" and s.inv.count_kind("beef")==1 and s.trade.queue.any(func(b):return b.id=="first"):
		warning+="\n第一位街坊要买这罐牛肉。"
	elif item.kind=="beef" and s.inv.count_kind("meal")==0: warning+="\n今晚还没有口粮。"
	if item.has("device"): warning+="\n随整机交出机内零件。"
	if warning!="": L.paragraph(p,warning.strip_edges(),551,384,544,151,21,T.RUST)
	L.button(p,"返回","back",550,639,167).grab_focus()
	primary(p,"交货    "+T.money(pick.price,true),"voyage/deal:"+k,727,630,374,false)


static func _plan(p,rows:Array,delay:int)->void:
	var s=p.s
	var c=s.coast
	var rank:int=s.flow.rank
	var limit:int=c.capacity(rank)
	var code:String=c.route(rows)
	var ports:=code
	for k in c.tide(s,s.day.day+delay):
		if k not in ports: ports+=k
	var step:=127 if p.large_type else 110
	var y:=128
	for k in ports:
		if code.length()==limit and k not in code: continue
		var pos:=code.find(k)
		var name:String=c.PORTS[k].name
		var row:Dictionary=rows[pos] if pos>=0 else {}
		var kind:String=row.kind if row else c.preferred(s,k,s.day.day)
		var product:String=s.inv.info(kind).name
		var icon_size:=88 if p.large_type else 73
		L.icon(p,kind,571,y+5,icon_size)
		L.label(p,product if row else name,663,y-4,244,50,23 if product.length()<6 else 19)
		L.label(p,name if row else "急收 "+product,663,y+44,309,45,18,T.SOFT)
		if row:
			var single:int=c.price(s,row,rank)
			L.right(p,T.money(single,true),873,y+12,156,57,20,T.PAPER)
			var b:=L.button(p,"×","voyage/drop:"+k,1043,y+10,64,false,61,25)
			p._choices.append(b)
			b.accessibility_name="卸下"+name+"的"+product
			b.tooltip_text=b.accessibility_name
			b.add_theme_color_override("font_color",T.SOFT)
		else:
			var choose:=L.button(p,"装货","voyage/load:"+k+":0",957,y+14,149,false,56,21)
			choose.accessibility_name=name+"装货"
			if y==128: choose.set_meta("entry",true)
		rule(p,570,y+step-13,530)
		y+=step
	if not rows: return
	var last:=670 if p.large_type else 591
	var extra:int=c.bonus(rows,rank)
	if extra:
		L.label(p,"联运奖",572,last-119,226,52,19,T.SOFT)
		L.right(p,T.money(extra,true),830,last-119,259,52,20,T.GOLD)
	L.label(p,"运费",572,last-64,204,48,19,T.SOFT)
	L.right(p,T.money(-rows.size()*c.FARE),845,last-64,244,48,20,T.PAPER)
	L.label(p,"净收",46,last+4,94,64,21,T.SOFT)
	L.right(p,T.money(c.net(s,rows,rank)),143,last,363,71,34,T.GOLD)
	rule(p,46,last-6,1053)
	primary(p,"核对运单","voyage/cargo",799,last,300)

static func _manifest(p,rows:Array,date:int,fast:bool,paid:int)->void:
	var c=p.s.coast
	for i in rows.size():
		var r:Dictionary=rows[i]
		var y:=192+i*110
		var day:=date+1+maxi(0,i-int(fast))
		L.icon(p,r.kind,569,y+6,67)
		L.label(p,p.s.inv.info(r.kind).name,658,y-4,273,51,23)
		L.label(p,c.PORTS[r.port].name+("   工艺印" if r.special else ""),658,y+44,326,46,18,T.SOFT)
		L.right(p,"已签收" if i<paid else "第 %d 日到"%day,899,y+10,203,56,20,T.GOLD if i<paid else T.PAPER)
		rule(p,568,y+98,534)

static func _confirm(p,rows:Array,delay:int)->void:
	var s=p.s
	var c=s.coast
	L.label(p,"装船后不可撤回",568,119,538,54,23,T.GOLD)
	_manifest(p,rows,s.day.day+delay,s.facilities.expansions.has("yard"),0)
	var cost:int=c.FARE*rows.size()
	if rows.any(func(r):return s.inv.items.get(r.uid,{}).has("device")):
		L.label(p,"随整机交出机内零件",568,523,535,50,19,T.RUST)
	L.label(p,"到港收款",568,576,218,60,21,T.SOFT)
	L.right(p,T.money(c.net(s,rows,s.flow.rank)+cost,true),781,570,321,68,28,T.GOLD)
	rule(p,46,647,1054)
	# Enter on the review action must not dispatch an irreversible order.
	L.button(p,"改配","back",552,661,168).grab_focus()
	primary(p,"发船    "+T.money(-cost),"voyage/sign",747,653,354,false)

static func _sailing(p)->void:
	var c=p.s.coast
	var v:Dictionary=c.voyage
	L.label(p,"第 %d 航    ·    在途"%(c.trips+1),568,119,533,52,23,T.GOLD)
	_manifest(p,v.rows,v.day+v.delay,v.fast,v.paid)
	L.label(p,"第 %d 日返港"%c.eta(v,v.rows.size()-1),568,542,537,56,21,T.SOFT)
	L.label(p,"净收",568,621,140,62,21,T.SOFT)
	L.right(p,T.money(c.net(p.s,v.rows,v.rank)),738,619,364,66,28,T.GOLD)

static func _return_goods(p)->void:
	var c=p.s.coast
	var bill:Dictionary=c.receipt
	L.label(p,"第 %d 航    +%d G"%[c.trips,bill.value]+("   新旗" if bill.won else ""),551,117,550,62,24,T.GOLD)
	var letter:String=c.PORTS[bill.route[-1]].note
	if bill.won and c.pennants.size()==1: letter="小满说：「这趟听起来，跟你录的有点不一样。」老雷点了根烟。「这回，船真回来了。」"
	if bill.won and c.pennants.size()==6: letter="最后一面旗也挂上了。老梁把船模放在柜台，说从今天起，每一条路上都有人记得你的店。"
	L.paragraph(p,letter,551,200,551,163,21)
	L.label(p,"取一份回程货",551,369,444,51,21,T.GOLD)
	var i:=0
	for k in bill.route:
		var y:=437+i*94
		L.label(p,c.PORTS[k].name,548,y,151,56,20)
		L.button(p,p.s.inv.info(c.PORTS[k]["return"]).name,"voyage/claim:"+k,694,y,218,true,62,18)
		if c.seals.has(k): L.button(p,p.s.inv.info(c.KITS[k]).name,"voyage/kit:"+k,924,y,174,false,62,18)
		i+=1

static func _history(p)->void:
	var c=p.s.coast
	var tabs:={"flags":"航旗 %d/6"%c.pennants.size(),"flags:work":"工艺印 %d/3"%c.seals.size(),"flags:house":"扩建"}
	var n:=0
	for key in tabs:
		var b:=L.button(p,tabs[key],"voyage/"+key,544+n*193,114,186,false,56,20)
		L.mark(b,p.arg==key)
		n+=1
	if p.arg=="flags:work":
		var i:=0
		for key in c.PORTS:
			var y:=211+i*103
			L.icon(p,{"L":"receiver","R":"raincoat","T":"desk_fan"}[key],566,y,67)
			L.label(p,c.PORTS[key].name,652,y-12,312,48,21)
			L.label(p,c.SPECIAL[key],653,y+36,430,47,17,T.SOFT)
			if c.seals.has(key): L.right(p,"✓",969,y,120,52,22,T.GOLD)
			i+=1
		rule(p,565,531,526)
		L.label(p,"工艺样品",566,557,310,56,20,T.SOFT)
		L.right(p,"每件 +280 G",840,557,250,56,22,T.GOLD)
		L.label(p,"三印齐全后带样",566,624,310,56,20,T.SOFT)
		L.right(p,"每航 +350 G",840,624,250,56,22,T.GOLD)
	elif p.arg=="flags:house":
		var i:=0
		for row in [["ground","一楼","每日送样 +1"],["roof","屋顶","可选明日潮"],["base","地下室","回程货品质 +12"],["yard","后院","前两港同日收货"]]:
			var y:=225+i*95
			var done:bool=p.s.facilities.expansions.has(row[0])
			L.label(p,("✓   " if done else "")+row[1],567,y,196,60,21,T.GOLD if done else T.PAPER)
			L.right(p,row[2],775,y,321,60,20,T.SOFT)
			rule(p,567,y+74,522)
			i+=1
	else:
		for i in 6:
			var code:String=c.TIDES[i]
			var won:bool=code in c.pennants
			L.label(p,("✓    " if won else "·     ")+c.label(code),565,192+i*57,544,53,20,T.GOLD if won else T.SOFT)
		rule(p,565,548,526)
		var bonus:="集齐六旗，三港联运 +260 G"
		if c.mode=="fair": bonus="巡展船    全船品质 ≥80，每港 +135 G"
		if c.mode=="mail": bonus="邮船    两港及以上联运 +180 G"
		L.paragraph(p,"Lv.7 顺潮跑完三港，每件品质 ≥60 或带工艺印。\n"+bonus,566,573,533,159,18,T.SOFT)

static func _charter(p,k:String)->void:
	L.label(p,"「往后，让她载什么？」",551,125,549,68,25,T.GOLD)
	L.paragraph(p,"老梁从兜里掏出一枚邮戳，又放下一截没用完的电影票。\n\n邮路送信。每趟跑两港以上，固定多收 180 G。\n\n巡展运展品。整船品质都达到 80 分，每港多收 135 G。",551,217,540,320,20)
	if k in Coast.ENDINGS:
		L.label(p,"签订后无法更改船籍。",552,552,544,63,21,T.RUST)
		L.button(p,"再想想","back",552,654,188).grab_focus()
		L.button(p,"签订"+Coast.ENDINGS[k],"voyage/choose:"+k,766,654,334,true)
	else:
		L.button(p,"开邮路","voyage/charter:mail",553,650,251)
		L.button(p,"办巡展","voyage/charter:fair",834,650,267)


static func back(g)->bool:
	var p=g.panel
	var key:String=p.arg.get_slice(":",0)
	match key:
		"sample": g.show_page("coast","local")
		"send": g.show_page("coast","sample:"+p.arg.get_slice(":",1)+":0")
		"load","cargo","charter": g.show_page("coast","sea")
		_:
			p.set_meta("voyage_draft",[])
			g.show_page(p.get_meta("coast_origin","counter_stock"))
	return true

static func act(g,param:String)->bool:
	var p=g.panel
	var s=g.s
	var c=s.coast
	var a=s.local_trade
	if not c.available(s):
		g.toast("请在店里歇业时办理。")
		return true
	if param=="":
		if p.page not in ["shop_rank","counter_stock","suppliers"]: return true
		p.set_meta("coast_origin",p.page)
		p.set_meta("voyage_draft",[])
		p.set_meta("voyage_delay",0)
		g.show_page("coast","local" if s.flow.rank<3 else "sea")
		return true
	if p.page!="coast": return true
	var draft:Array=p.get_meta("voyage_draft",[])
	var delay:int=p.get_meta("voyage_delay",0)
	var menu:String=p.arg.get_slice(":",0)
	var tokens:=param.split(":")
	var op:=tokens[0]
	var k:=tokens[1] if tokens.size()>1 else ""
	var uid:=tokens[2] if tokens.size()>2 else ""
	var target:="sea"
	var message:=""
	var error:=""
	var write:=false
	match op:
		"local","sea","flags": target=param
		"orders":
			if menu=="local" and p.get_meta("coast_origin","")=="counter_stock": g.show_page("market","buyers")
			return true
		"charter":
			if k not in Coast.ENDINGS or menu!="sea" or not c.pennants or c.mode!="": return true
			target=param
		"sample","load":
			if k not in Coast.PORTS and not (k=="M" and op=="sample" and a.missed(s)): return true
			if op=="load" and (c.voyage or c.receipt or draft.size()>=c.capacity(s.flow.rank) or (c.pennants and not c.mode)): return true
			target=op+":"+k+":"+str(maxi(0,int(uid)))
		"shop","stall":
			if menu!="sample" or k not in Local.BONDS or k!=p.arg.get_slice(":",1): return true
			if op=="stall":
				var needs:Array=a.BONDS[k].needs[a.stage(k)]
				for kind in needs:
					var n:int=s.neighbours.STOCK.keys().find(kind)
					if n>=0:
						p.set_meta("neighbour_origin",p.get_meta("coast_origin","counter_stock"))
						g.show_page("neighbours","stock:"+str(floori(n/5.0)))
						return true
				return true
			var basket:Array=p.get_meta("cart",[])
			var add:Array=a.shopping(s,k,basket)
			if add.is_empty(): return true
			if basket.size()+s.flow.deliveries.size()+add.size()>Local.Supply.LIMIT:
				g.toast("配送箱余位不足。")
				return true
			p.set_meta("cart",basket+add)
			g.show_page("cart")
			return true
		"gift":
			if menu!="local": return true
			error=a.gift(s,k)
			if error=="": message="收到"+s.inv.info(a.BONDS[k].gift).name+"，已入库。"
			target="local"
			write=true
		"send":
			if not p.arg.begins_with("sample:"+k+":") or not a.stock(s,k).any(func(i):return i.id==uid): return true
			var b:String=a.missed(s).name if k=="M" else a.BONDS[k].name
			p.set_meta("local_pick",{"buyer":b,"id":uid,"day":s.day.day,"price":a.quote(s,k,s.inv.items[uid])})
			target=param
		"deal":
			var pick:Dictionary=p.get_meta("local_pick",{})
			if pick.is_empty() or p.arg!="send:"+k+":"+str(pick.id): return true
			error=a.handover(s,k,pick.id,pick.day,pick.price)
			target="local"
			message="%s收到了货。  +%d G"%[pick.buyer,pick.price]
			write=true
		"pick":
			if not p.arg.begins_with("load:"+k+":"): return true
			var next:=draft+[{"port":k,"uid":uid}]
			if c.quote(s,next,delay).size()!=next.size(): error="请重新选择现货。"
			else: p.set_meta("voyage_draft",next)
		"drop":
			if menu!="sea": return true
			p.set_meta("voyage_draft",draft.filter(func(r):return r.port!=k))
		"tide":
			if menu=="sea" and s.facilities.expansions.has("roof") and k in ["0","1"]: p.set_meta("voyage_delay",int(k))
		"cargo":
			if menu!="sea" or c.voyage or c.receipt or (c.pennants and not c.mode): return true
			var rows:Array=c.quote(s,draft,delay)
			if rows.is_empty():
				p.set_meta("voyage_draft",[])
				error="货品已变，请重新装货。"
			else:
				p.set_meta("manifest",{"date":s.day.day,"rows":rows})
				target="cargo"
		"sign":
			var bill:Dictionary=p.get_meta("manifest",{})
			if menu!="cargo" or bill.is_empty(): return true
			error=c.sail(s,draft,bill.rows,bill.date,delay)
			if error=="": p.set_meta("voyage_draft",[])
			write=true
		"claim","kit":
			if menu!="sea" or not c.receipt: return true
			error=c.collect(s,k,c.trips,op=="kit")
			message="回程货已入库。"
			write=true
		"choose":
			if p.arg!="charter:"+k: return true
			error=c.charter(s,k)
			write=true
		_: return true
	if write and error=="":
		g._sync()
		g.checkpoint()
	g.show_page("coast",target)
	if error!="" or message!="": g.toast(error if error!="" else message)
	return true
