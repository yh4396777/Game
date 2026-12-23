extends RefCounted
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Chart=preload("res://ui/coastal_chart.gd")
const Coast=preload("res://shop/coastal.gd")
const Local=preload("res://shop/street_trade.gd")
const Advice=preload("res://shop/transfer_advice.gd")
const Source=preload("res://ui/coastal_sources.gd")
const TABS:={"local":"街坊生意","sea":"沿海货运","flags":"归航簿"}

class Meet extends Node:
	func _process(_delta:float)->void:
		var g=get_parent()
		if g.world.goal=="till" and not g.panel.visible and g.panel.has_meta("coast_till"): return
		if g.panel.has_meta("coast_till"): g.panel.remove_meta("coast_till")
		queue_free()

static func visible_tab(s,key:String)->bool:
	if key=="local": return true
	if s.flow.rank<3: return false
	if key=="flags": return s.flow.rank>=7 or s.coast.trips>0 or not s.coast.seals.is_empty() or s.local_trade.progress.values().any(func(n):return n>=3)
	return key=="sea"

static func resume(g)->bool:
	var p=g.panel
	var link:Dictionary=p.get_meta("coast_link",{})
	if not link: return false
	if not g.s.coast.available(g.s) or link.day!=g.s.day.day or not p.page in link.pages:
		if p.page not in ["hands","sew"]: p.remove_meta("coast_link")
		return false
	p.remove_meta("coast_link")
	g.show_page("coast",link.page)
	return true

static func _visit(g,page:String,arg:String)->void:
	g.panel.set_meta("coast_link",{"day":g.s.day.day,"page":g.panel.arg,"pages":["cart","supply_log"] if page=="cart" else [page]})
	g.show_page(page,arg)

static func at_till(g)->bool:
	var p=g.panel
	var link:Dictionary=p.get_meta("coast_till",{})
	if not link: return false
	p.remove_meta("coast_till")
	if g.s.day.day!=link.day or not g.s.coast.available(g.s) or not g.s.local_trade.tailor_here(g.s) or g.world._arriving!="till": return false
	g.show_page("coast",link.page)
	return true

static func render(p)->void:
	var s=p.s
	var c=s.coast
	var page:String=p.arg.get_slice(":",0)
	var key:String=p.arg.get_slice(":",1) if ":" in p.arg else ""
	var goal:String=p.arg.get_slice(":",2) if p.arg.count(":")>=2 else ""
	var home:bool=page in ["local","sample","send"] or page in ["source","tailor"] and goal=="sample"
	var tab:="local" if home else ("flags" if page in ["flags","charter"] or page in ["source","tailor"] and goal=="flags" else "sea")
	var draft:Array=p.get_meta("voyage_draft",[])
	var delay:int=p.get_meta("voyage_delay",0)
	var rows:Array=c.quote(s,draft,delay)
	var code:String=c.route(rows)
	if c.voyage: code=c.route(c.voyage.rows.slice(0,c.voyage.paid+1))
	elif c.receipt: code=c.receipt.route
	if page=="cargo":
		_confirm(p,rows,delay)
		return
	var choosing:bool=page=="sea" and not c.receipt and not c.voyage and s.flow.rank>=3 and (c.pennants.is_empty() or c.mode!="")
	var at_sea:bool=page=="sea" and not c.voyage.is_empty()
	var height:=645 if at_sea else (752 if choosing else 764)
	L.open(p,"",1152,height,1410,730 if at_sea else 794)
	var i:=0
	for k in TABS:
		if not visible_tab(s,k): continue
		var on:bool=k==tab
		var b:=L.button(p,TABS[k],"voyage/"+k,28+i*174,22,164,false,62,26 if on else 21)
		b.add_theme_color_override("font_color",T.FOCUS if on else T.SOFT)
		if on:
			b.add_theme_font_override("font",T.story())
			b.draw.connect(func():b.draw_line(Vector2(28,b.size.y+11),Vector2(b.size.x-28,b.size.y+11),T.GOLD,2.5))
		i+=1
	L.right(p,T.money(s.day.cash),773,27,255,54,21,T.SOFT)
	p._line(96)
	Chart.new().attach(p,"" if home or page=="source" else code,key,home)
	var bottom:=624 if p.large_type else 546
	var note:String=p.get_meta("coast_note","")
	if note!="":
		L.paragraph(p,note,45,bottom-4,469,148,19,T.RUST if p.get_meta("coast_problem",false) else T.MINT)
	elif page=="source" or page=="tailor":
		if home: L.paragraph(p,"街坊收下样品会向外港作保。外港的工艺印要另外装船。",46,bottom,457,132,18,T.SOFT)
	elif tab=="flags" and page!="flags":
		L.paragraph(p,c.next_goal(s),45,bottom,463,119,19,T.SOFT)
	elif home:
		var left:int=s.local_trade.remaining(s)
		var text:="送样   %d → %d"%[left,maxi(left-1,0)] if page=="send" else "送样   %d / %d"%[left,1+int(s.facilities.expansions.has("ground"))]
		L.label(p,text,46,bottom,427,52,20,T.SOFT)
		if page=="local" and s.local_trade.progress.is_empty():
			L.paragraph(p,"送样当场结钱，头一回还送样料。",46,bottom+49,462,106,18,T.PAPER)
		elif page=="sample":
			var step:int=s.local_trade.progress.get(key,0)
			var hint:String=["头回送样，收款后还能领"+s.inv.info(Local.BONDS[key].gift).name+"。","再交一件，街坊会介绍新生意。","这回交货后，就能送工坊样品了。","送成这件样品，街坊会向"+Coast.PORTS[key].name+"作保。","已给"+Coast.PORTS[key].name+"作保，仍按工坊样品收货。"][step]
			L.paragraph(p,hint,46,bottom+49,462,92,18,T.PAPER)
	elif choosing:
		var hint:String="已装 %d / %d 件"%[rows.size(),c.capacity(s.flow.rank)]
		if not rows:
			hint="这趟能跑 %d 港，每港带一件货。"%c.capacity(s.flow.rank)
		L.paragraph(p,hint,46,bottom-9,463,113,18,T.SOFT)
	if choosing and s.facilities.expansions.has("roof") and note=="":
		for offset in 2:
			var pick:=L.button(p,"等明日潮" if offset else "赶今日潮","voyage/tide:"+str(offset),53+221*offset,bottom+88,214,false,51,18)
			L.mark(pick,delay==offset)
	match page:
		"local": _local(p)
		"sample","load": _stock(p,key,home,rows.size(),delay)
		"send": _confirm_local(p,key)
		"flags": _history(p)
		"source": Source.detail(p,key,goal)
		"tailor": Source.tailor(p)
		"account": _breakdown(p,rows)
		"charter": _charter(p,key)
		_:
			if c.receipt: _return_goods(p)
			elif c.voyage: _sailing(p)
			elif s.flow.rank<3:
				L.label(p,"船行还不接散货",554,141,526,56,25,T.GOLD)
				L.label(p,"扩成%s，就能整批托运。"%s.trade.LEVELS[3],553,212,422,52,21,T.SOFT)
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
		var y:=119+i*170
		var level:int=a.progress.get(k,0)
		var gift:bool=level>0 and not a.claimed.has(k)
		var served:bool=a.dates.get(k)==s.day.day
		var need:String=names(s,row.needs[a.stage(k)]) if level<3 else Coast.SPECIAL[k]
		var ready:bool=not a.stock(s,k).is_empty()
		var hint:String=["","再送一件，能认识收货人","","","已向"+Coast.PORTS[k].name+"作保"][level]
		if served: hint="今天已收样"
		L.label(p,row.name,554,y,304,52,24,T.PAPER)
		L.label(p,("下回收　" if served else "")+need,556,y+54,542,49,19,T.SOFT)
		if hint!="": L.label(p,hint,556,y+102,531,47,17,T.SOFT)
		if gift: L.button(p,"领"+s.inv.info(row.gift).name,"voyage/gift:"+k,852,y,255,true,57,18).set_meta("entry",true)
		elif not served:
			var caption:="选货" if ready else "找货"
			var cmd:String="source:"+k+":sample" if not ready and level>=3 else "sample:"+k
			L.button(p,caption,"voyage/"+cmd,940,y,163,true,57,21).set_meta("entry",true)
		i+=1
		if i<3: rule(p,552,y+155,551)
	if a.progress.has("R"):
		L.button(p,"请裁缝做雨衣","voyage/source:R:sample",552,656,288,true,60,19)
	if a.remaining(s)<=0: L.right(p,"今日跑腿已出发",851,657,257,58,17,T.SOFT)

static func _stock(p,k:String,home:bool,index:int,delay:int)->void:
	var s=p.s
	var a=s.local_trade
	var c=s.coast
	var rows:Array=a.stock(s,k) if home else c.stock(s,k)
	if not home and p.get_meta("find_sample","")==k:
		rows=rows.filter(func(piece):return Coast.signature(k,piece))+rows.filter(func(piece):return not Coast.signature(k,piece))
	if not home and p.get_meta("replacement","")==k: index=mini(index,p.get_meta("replace_at",index))
	var page:int=clampi(int(p.arg.get_slice(":",2)),0,maxi(0,ceili(rows.size()/4.)-1))
	var desc:=""
	var who:=""
	if home:
		var b:Dictionary=Local.BONDS[k]
		who=b.name
		desc=names(s,b.needs[a.stage(k)]) if a.stage(k)<3 else Coast.SPECIAL[k]
		if a.dates.get(k)==s.day.day: desc="今日已交货"
	else:
		who=c.PORTS[k].name
		desc=names(s,c.PORTS[k].needs)
		var hint:String="急收"+s.inv.info(c.preferred(s,k,s.day.day)).name+"，也收其他货。"
		if k=="T" and c.seals.has(k): hint="剧场续订的台扇要能摆头，高档试过仍安静。"
		if c.referral(s,k)!="": hint+="\n"+c.referral(s,k)+"作保，报价已加成。"
		if p.get_meta("coast_note","")=="": L.paragraph(p,hint,46,615 if p.large_type else 546,461,132,18,T.SOFT)
		if rows: L.button(p,"工艺样品","voyage/source:"+k+":load",884,122,208,false,53,18)
	L.label(p,who,550,119,552,58,25,T.GOLD)
	if rows and home and a.remaining(s)<=0:
		L.label(p,"今日送样已用完",550,595,510,54,19,T.RUST)
	if rows.is_empty():
		L.paragraph(p,desc,550,185,550,114,19)
		if not home or a.dates.get(k,0)!=s.day.day:
			L.label(p,"店里没找到这港要的货",550,310,531,56,21,T.SOFT)
			var kinds:Array=a.BONDS[k].needs[a.stage(k)] if home else c.PORTS[k].needs
			var pick:=Source.stall(s,kinds)
			var parts:Array=a.shopping(s,k,p.get_meta("cart",[])) if home else []
			if home and a.stage(k)==3:
				L.button(p,"查看样品来路","voyage/source:"+k+":sample",551,422,374,true).set_meta("entry",true)
			else:
				if pick!="":
					L.icon(p,pick,548,390,56)
					L.label(p,s.inv.info(pick).name+"   "+T.money(s.neighbours.STOCK[pick]),625,388,257,55,19)
					L.button(p,"去旧街摊","voyage/stall:"+k,879,386,216,true).set_meta("entry",true)
				if parts:
					for j in parts.size(): L.icon(p,parts[j],550+72*j,493,58)
					L.button(p,"加入采购清单","voyage/shop:"+k,797,489,298,pick=="",61,20).set_meta("entry",true)
				elif home and s.flow.rank>=2:
					if s.flow.deliveries.any(func(row):return row.kind in kinds):
						L.button(p,"查看已订购","voyage/supplied:"+k,550,490,305).set_meta("entry",true)
					elif p.get_meta("cart",[]).any(func(kind):return kind in kinds):
						L.button(p,"查看采购清单","voyage/list:"+k,550,490,305).set_meta("entry",true)
				elif pick=="" and home:
					L.paragraph(p,["去鱼行后街看看有没有搪瓷杯。","风筝架下有时能找到布料。","货梯间偶尔能捡到空瓶。"][Coast.PORTS.keys().find(k)] if a.stage(k)==0 else "街坊这里还收样，等找到货再送也行。",552,410,530,110,19,T.SOFT)
			if not home: L.button(p,"找工艺样品","voyage/source:"+k+":load",551,490,293,pick=="").set_meta("entry",true)
	for i in mini(4,rows.size()-page*4):
		var item:Dictionary=rows[page*4+i]
		var leg:Dictionary={} if home else c.leg(s,k,item,index,delay)
		var price:int=a.quote(s,k,item) if home else c.price(s,leg,s.flow.rank)
		var y:=194+i*99 if home and a.remaining(s)<=0 else 207+i*105
		L.icon(p,item.kind,545,y,55)
		var marked:bool=leg.get("special",false)
		L.label(p,s.inv.info(item.kind).name+("   工艺印" if marked else ""),613,y-6,294,42,20,T.GOLD if marked else T.PAPER)
		var place:String={"shelf":"主柜","bag":"背包","kitchen":s.inv.bin_name(),"store":"仓库"}.get(item.loc,"")
		var tag:="品质 %d   %s"%[item.q,place]
		if item.has("sewn"): tag="品质 %d   针脚 %d"%[item.q,item.sewn.seams]
		var warning:String=Advice.warning(s,item) if home else leg.get("warning","")
		if warning!="": tag+="   "+Advice.tag(s,item)
		L.label(p,tag,613,y+36,285,42,17,T.RUST if warning else T.SOFT)
		rule(p,550,y+92,550)
		var cmd:String=("send:" if home else "pick:")+k+":"+item.id
		var verb:="送样" if home else ("换上" if p.get_meta("replacement","")==k else "装船")
		var pick:=L.button(p,verb+"  "+T.money(price,true),"voyage/"+cmd,884,y,223,true,62,18)
		pick.disabled=home and a.remaining(s)<=0
		pick.accessibility_name="选择"+s.inv.info(item.kind).name+"，"+tag+"，"+T.money(price)
		if warning!="":
			pick.accessibility_name+="。"+warning
			pick.tooltip_text=warning
		if i==0 and not pick.disabled: pick.set_meta("entry",true)
	L.button(p,"返回","back",549,667,139).set_meta("entry",true)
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
	if pick.warning!="": L.paragraph(p,pick.warning,551,356,544,148,20,T.RUST)
	elif k in Local.BONDS and not s.local_trade.progress.has(k):
		L.paragraph(p,"跑腿带走这件货，当场结钱。对方还会留下一件%s，回到街坊生意领取。"%s.inv.info(Local.BONDS[k].gift).name,551,384,544,151,21,T.SOFT)
	if item.has("cost"):
		L.label(p,_cost_line({"cost":int(item.cost),"purchased":s.inv.acquired_price(item)>=0},pick.price),551,525,541,63,19,T.SOFT)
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
	var y:=116
	for k in ports:
		if code.length()==limit and k not in code: continue
		var pos:=code.find(k)
		var port:String=c.PORTS[k].name
		var row:Dictionary=rows[pos] if pos>=0 else {}
		var kind:String=row.kind if row else c.preferred(s,k,s.day.day)
		var product:String=s.inv.info(kind).name
		var available:bool=not c.stock(s,k).is_empty()
		L.icon(p,kind,550,y+10,75)
		L.label(p,product if row else port,643,y-1,269,53,22 if product.length()<6 else 19)
		var line:String=port if row else "急收 "+product
		if row and row.current: line+="   顺潮"
		if row and row.special: line+="   工艺印"
		L.label(p,line,643,y+50,311,46,18,T.SOFT)
		if row:
			L.right(p,T.money(c.price(s,row,rank),true),884,y+5,212,49,20,T.PAPER)
			var b:=L.button(p,"卸下","voyage/drop:"+k,954,y+53,147,false,47,17)
			b.accessibility_name="卸下"+port+"的"+product
			b.tooltip_text=b.accessibility_name
		else:
			var choose:=L.button(p,"选货" if available else "找货","voyage/load:"+k+":0",946,y+20,157,true,61,21)
			choose.accessibility_name=port+"，"+choose.text
			if k==p.get_meta("coast_repick","") or y==116 and p.get_meta("coast_repick","")=="": choose.set_meta("entry",true)
		rule(p,551,y+110,550)
		y+=121
	if not rows:
		var tip:="沿箭头顺潮走，货款更高。"
		if c.pennants.size()<6 and rank==7: tip="顺潮跑完三港，每件品质 60 以上或带工艺印，能赢航旗。"
		L.paragraph(p,tip,554,525,540,115,19,T.SOFT)
		return
	var extra:int=c.bonus(rows,rank)
	if extra:
		L.label(p,"联运奖",553,487,239,47,18,T.SOFT)
		L.right(p,T.money(extra,true),822,487,279,47,19,T.SOFT)
	L.label(p,"运费",553,536,242,47,18,T.SOFT)
	L.right(p,T.money(-rows.size()*c.FARE),834,536,268,47,19,T.PAPER)
	L.label(p,"扣运费后",553,586,225,53,21,T.PAPER)
	L.right(p,T.money(c.net(s,rows,rank)),771,582,331,61,26,T.GOLD)
	primary(p,"核对运单","voyage/cargo",745,651,351,p.get_meta("coast_repick","")=="")

static func _cost_line(cost:Dictionary,value:int)->String:
	if not cost.has("cost"): return "货品成本未记全，回款只扣运费。"
	return ("进价 " if cost.purchased else "货品成本 ")+T.money(cost.cost)+"    差额 "+T.money(value-cost.cost,true)



static func _breakdown(p,rows:Array)->void:
	var c=p.s.coast
	var rank:int=p.s.flow.rank
	var value:int=c.net(p.s,rows,rank)
	_account(p,rows.size(),value,c.costs(rows))
	L.label(p,"各港货款",553,118,525,54,23,T.GOLD)
	for i in rows.size():
		var row:Dictionary=rows[i]
		var y:=190+i*112
		L.label(p,c.PORTS[row.port].name+"  ·  "+p.s.inv.info(row.kind).name,554,y,395,47,19)
		L.right(p,T.money(c.price(p.s,row,rank)),932,y,163,47,19,T.GOLD)
		var parts:=PackedStringArray()
		if row.source: parts.append(row.source+" "+T.money(c.referral_pay(p.s,row,rank),true))
		if row.special: parts.append("工艺 "+T.money(row.craft,true))
		if row.current: parts.append("顺潮")
		if row.urgent: parts.append("急收")
		L.label(p,"   ".join(parts),554,y+44,535,48,17,T.SOFT)
		rule(p,551,y+101,545)
	var bonus:int=c.bonus(rows,rank)
	if bonus: L.label(p,"联运奖   "+T.money(bonus,true),553,531,523,47,19,T.GOLD)
	L.label(p,"各港签收后付款",554,590,525,48,19,T.SOFT)
	L.button(p,"返回运单","back",552,661,267,true).set_meta("entry",true)

const SLIP=preload("res://art/freight_slip.png")
const PRINT:=Color("242324")
const OXIDE:=Color("712f26")

static func _printed(p,text:String,x:int,y:int,w:int,h:int,px:int,ink:=PRINT,align:=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var label:Label=p._label(text,x,y,w,h,T.px(px),ink)
	label.add_theme_font_override("font",T.face(text,w,T.px(px)))
	label.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	label.horizontal_alignment=align
	return label

static func _ticket(p,area:Rect2)->void:
	var paper:=Control.new()
	p.card.add_child(paper)
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	paper.position=area.position
	paper.size=area.size
	paper.draw.connect(func():
		T.shade(paper,Rect2(Vector2.ZERO,paper.size).grow(88),Vector2(.52,.56),.97)
		paper.draw_texture_rect(SLIP,Rect2(Vector2(1,6),paper.size),false,Color(0,0,0,.67))
		paper.draw_texture_rect(SLIP,Rect2(Vector2.ZERO,paper.size),false,Color("c3c0b8") if not T.deep else Color.WHITE))

static func _confirm(p,rows:Array,delay:int)->void:
	var s=p.s
	var c=s.coast
	var fee:int=c.FARE*rows.size()
	var trip:={"day":s.day.day,"delay":delay,"fast":s.facilities.expansions.has("yard")}
	var days:int=c.eta(trip,rows.size()-1)-s.day.day
	var when:="预计明天送到" if days==1 else "预计 %d 天送完"%days
	var big:bool=p.large_type
	var pw:=643 if big else 484
	var sheet_x:=787 if big else 671
	var x:=sheet_x+36
	var w:=pw-72
	var step:=T.px(28)
	var warnings:=Advice.shipping(s,rows)
	var risk_rows:=PackedStringArray()
	for warning in warnings:
		var line:=""
		for part in warning.split("，"):
			var joined:=part if line.is_empty() else line+"，"+part
			if not line.is_empty() and T.story().get_string_size(joined,0,-1,T.px(18)).x>w:
				risk_rows.append(line)
				line=part
			else: line=joined
		if line!="": risk_rows.append(line)
	var ph:=maxi(562 if big else 417,(410 if big else 294)+step*risk_rows.size())
	var width:=pw+sheet_x
	var h:=maxi(548,ph+106)
	p._area(roundi((1600-width)*.5),roundi((900-h)*.5),width,h)
	p.card.set_meta("own_surface",true)
	Chart.new().manifest(p,rows)
	_ticket(p,Rect2(sheet_x,-7,pw,ph+14))
	var head:=roundi(ph*.12)
	_printed(p,"沿海托运单",x+roundi(w*.24),head,w-roundi(w*.24),T.px(48),28,PRINT,HORIZONTAL_ALIGNMENT_RIGHT)
	var y:=head+T.px(64)
	_printed(p,("明日起航，" if delay else "")+when,x,y,w,T.px(36),21)
	_printed(p,"各港签收后付款",x,y+T.px(37),w,T.px(34),19)
	y+=T.px(83)
	var value:=T.money(c.net(s,rows,s.flow.rank))
	_printed(p,"扣运费后",x,y,w,T.px(45),20)
	var amount:=_printed(p,value,x+T.px(95),y,w-T.px(95),T.px(45),29,PRINT,HORIZONTAL_ALIGNMENT_RIGHT)
	amount.accessibility_name="扣运费后预计收回"+value
	var loss:=ph-T.px(57)
	for i in risk_rows.size():
		_printed(p,risk_rows[i],x,loss-step*(risk_rows.size()-i)-10,w,step,18,OXIDE)
	_printed(p,"发船后不能撤回",x,loss,w,T.px(34),18,PRINT,HORIZONTAL_ALIGNMENT_RIGHT)
	var by:=ph+19
	var bar:=Node2D.new()
	p.card.add_child(bar)
	bar.draw.connect(func():T.carbon(bar,Rect2(sheet_x-7,by-9,pw+18,87),.96))
	var more:Button=p._btn("明细","voyage/account",sheet_x+8,by,roundi(pw*.22),false,67,T.px(19))
	more.accessibility_name="查看货款、运费和成本明细"
	more.add_theme_color_override("font_color",T.SOFT)
	var cancel:Button=p._btn("重选","back",sheet_x+roundi(pw*.24),by,roundi(pw*.22),false,67,T.px(20))
	cancel.accessibility_name="返回选货"
	cancel.grab_focus()
	var pay:Button=p._btn("付 "+T.money(fee)+" 发船","voyage/sign",sheet_x+roundi(pw*.47),by,roundi(pw*.53)-7,true,67,T.px(23))
	pay.accessibility_description="发船后不能撤回。"+"。".join(warnings)
	# Cash is in the player's pocket, outside the written terms of the carrier.
	var top:=maxi(34-roundi(p.card.position.y),-54)
	var balance:=T.money(s.day.cash)
	var span:=ceili(T.FONT.get_string_size(balance,0,-1,T.px(20)).x)
	p.card.draw.connect(func():T.shade(p.card,Rect2(-35,top-18,span+70,T.px(36)+36),Vector2(.5,.5),.91))
	var cash:Label=p._label(balance,0,top,span+4,T.px(36),T.px(20),T.PAPER)
	cash.accessibility_name="手头有"+balance

static func _sailing(p)->void:
	var s=p.s
	var c=s.coast
	var v:Dictionary=c.voyage
	var row:Dictionary=v.rows[v.paid]
	var leg:String=c.PORTS[row.port].name
	var origin:String="老雷的店" if not v.paid else c.PORTS[v.rows[v.paid-1].port].name
	var eta:int=c.eta(v,v.paid)
	var due:String=preload("res://core/relative_time.gd").when(eta,s.day.day)
	L.label(p,"在途    ·    "+origin+" → "+leg,552,126,548,63,23,T.GOLD)
	L.icon(p,row.kind,550,225,84)
	L.label(p,s.inv.info(row.kind).name,662,219,419,51,21)
	L.label(p,"船家预计"+due+"到",662,272,428,56,19,T.SOFT)
	rule(p,550,359,552)
	var received:=0
	for i in v.paid:
		var done:Dictionary=v.rows[i]
		var amount:int=done.received
		received+=amount
		L.label(p,c.PORTS[done.port].name+"已签收",552,374+i*75,325,56,20,T.SOFT)
		L.right(p,T.money(amount,true),875,374+i*75,227,56,20,T.MINT)
	if not v.paid:
		L.label(p,"签收后收款",553,394,532,56,19,T.SOFT)
	elif v.paid>1:
		rule(p,550,540,552)
		L.label(p,"已收货款",551,551,280,63,22,T.PAPER)
		L.right(p,T.money(received),850,551,250,63,27,T.GOLD)
	var bottom:=613 if p.large_type else 540
	L.label(p,"还剩 %d 件货"%(v.rows.size()-v.paid),44,bottom,218,56,20,T.PAPER)
	L.right(p,"已付运费   "+T.money(v.rows.size()*Coast.FARE),242,bottom,259,56,18,T.SOFT)

static func _account(p,ports:int,value:int,cost:Dictionary)->void:
	if p.get_meta("coast_note","")!="": return
	var y:=613 if p.large_type else 543
	var fare:int=ports*Coast.FARE
	L.label(p,"全程回款 "+T.money(value+fare)+"    运费 "+T.money(-fare),45,y,470,49,18,T.SOFT)
	L.label(p,"扣运费后   "+T.money(value),45,y+52,470,52,22,T.GOLD)
	L.label(p,_cost_line(cost,value),45,y+107,470,50,18,T.SOFT)

static func _return_goods(p)->void:
	var c=p.s.coast
	var bill:Dictionary=c.receipt
	L.label(p,"第 %d 航已返港"%c.trips+("   新旗" if bill.won else ""),551,117,550,62,24,T.GOLD)
	_account(p,bill.route.length(),bill.value,bill)
	var stamped:bool=bill.get("marks","")!=""
	L.paragraph(p,c.letter(p.s),551,188,551,131 if stamped else 173,18 if stamped else 21)
	if stamped:
		L.label(p,"新工艺印    "+c.label(bill.marks),551,321,550,49,18,T.MINT)
	L.label(p,"回程货只挑一份",551,377,505,51,21,T.GOLD)
	var i:=0
	for k in bill.route:
		var y:=437+i*94
		L.label(p,c.PORTS[k].name,548,y,151,56,20)
		L.button(p,p.s.inv.info(c.PORTS[k]["return"]).name,"voyage/claim:"+k,694,y,218,true,62,18).set_meta("entry",i==0)
		if c.seals.has(k): L.button(p,p.s.inv.info(c.KITS[k]).name,"voyage/kit:"+k,924,y,174,true,62,18)
		i+=1

static func _history(p)->void:
	var c=p.s.coast
	var tabs:={}
	if p.s.flow.rank>=7: tabs["flags"]="航旗 %d/6"%c.pennants.size()
	tabs["flags:work"]="工艺印 %d/3"%c.seals.size()
	if p.s.facilities.expansions: tabs["flags:house"]="扩建"
	var n:=0
	for key in tabs:
		var b:=L.button(p,tabs[key],"voyage/"+key,544+n*193,114,186,false,56,20)
		L.mark(b,p.arg==key)
		n+=1
	if p.arg=="flags:work":
		var i:=0
		for key in c.PORTS:
			var y:=196+i*147
			var ready:=Source.suitable(p.s,key).size()
			var sealed:bool=c.seals.has(key)
			L.icon(p,c.SAMPLES[key],546,y+6,67)
			L.label(p,c.PORTS[key].name,630,y,226,48,22,T.GOLD if sealed else T.PAPER)
			if sealed: L.label(p,"已盖印",795,y,106,48,17,T.MINT)
			L.label(p,c.SPECIAL[key],631,y+63,477,44,18,T.SOFT)
			var button:=L.button(p,"去配货" if ready else "看来源","voyage/source:"+key+":flags",902,y,198,false,59,19)
			button.accessibility_name=c.PORTS[key].name+"，"+button.text
			if i==0: button.set_meta("entry",true)
			if i<2: rule(p,546,y+140,551)
			i+=1
		L.paragraph(p,"每港首件样品多收 %d G，合格续单多收 %d G。"%[c.CRAFT_PAY,c.FOLLOW_PAY],46,616 if p.large_type else 543,464,137,19,T.PAPER)
		if c.seals.size()>=2: L.label(p,"集齐三印，送样每趟再加 %d G。"%c.SEAL_PAY,551,672,549,56,18,T.SOFT)
	elif p.arg=="flags:house":
		var i:=0
		for row in [["ground","一楼","每日送样 +1"],["roof","屋顶","可选明日潮"],["base","地下室","回程货品质 +12"],["yard","后院","前两港同日收货"]]:
			if not p.s.facilities.expansions.has(row[0]): continue
			var y:=225+i*95
			var done:bool=p.s.facilities.expansions.has(row[0])
			L.label(p,("✓   " if done else "")+row[1],567,y,196,60,21,T.GOLD if done else T.PAPER)
			L.right(p,row[2],775,y,321,60,20,T.SOFT)
			rule(p,567,y+74,522)
			i+=1
		L.button(p,"回沿海货运","voyage/sea",552,660,331,true).set_meta("entry",true)
	else:
		for i in 6:
			var code:String=c.TIDES[i]
			var won:bool=code in c.pennants
			L.label(p,("✓    " if won else "·     ")+c.label(code),565,192+i*57,544,53,20,T.GOLD if won else T.SOFT)
		rule(p,565,548,526)
		var tide:String=c.tide(p.s,p.s.day.day+p.get_meta("voyage_delay",0))
		var prompt:String="六旗已齐。再跑三港，每趟多收 260 G。" if c.pennants.size()==6 else "顺潮跑完三港，每件品质达到 60 或带工艺印。"
		L.paragraph(p,prompt,565,572,540,98,18,T.SOFT)
		L.label(p,"顺潮航线",46,612 if p.large_type else 542,464,49,18,T.SOFT)
		L.label(p,c.label(tide),46,664 if p.large_type else 594,469,59,20,T.GOLD)
		var caption:="查看在途" if c.voyage else ("取回程货" if c.receipt else ("定船籍" if c.pennants and not c.mode else "去选货"))
		L.button(p,caption,"voyage/sea",553,675,307,true).set_meta("entry",true)

static func _charter(p,k:String)->void:
	L.label(p,"「往后，让她载什么？」",551,125,549,68,25,T.GOLD)
	var intro:="老梁从兜里掏出一枚邮戳，又放下一截没用完的电影票。" if Coast.liang_back(p.s) else "回程的信封里装着两样东西，一枚邮戳，一张电影票。"
	L.paragraph(p,intro+"\n\n邮路送信。每趟跑两港以上，固定多收 180 G。\n\n巡展运展品。整船品质都达到 80 分，每港多收 135 G。",551,217,540,320,20)
	if k in Coast.ENDINGS:
		L.label(p,"签订后无法更改船籍。",552,552,544,63,21,T.RUST)
		L.button(p,"再想想","back",552,654,188).grab_focus()
		L.button(p,"签订"+Coast.ENDINGS[k],"voyage/choose:"+k,766,654,334,true)
	else:
		L.button(p,"开邮路","voyage/charter:mail",553,650,251).set_meta("entry",true)
		L.button(p,"办巡展","voyage/charter:fair",834,650,267)


static func back(g)->bool:
	var p=g.panel
	var key:String=p.arg.get_slice(":",0)
	p.set_meta("coast_note","")
	p.set_meta("coast_repick","")
	match key:
		"account": g.show_page("coast","cargo")
		"tailor": g.show_page("coast","source:R:"+p.arg.get_slice(":",2))
		"source": g.show_page("coast",p.get_meta("source_origin","flags:work"))
		"sample": g.show_page("coast","local")
		"send": g.show_page("coast","sample:"+p.arg.get_slice(":",1)+":0")
		"load","cargo","charter": g.show_page("coast","sea")
		_:
			p.set_meta("voyage_draft",[])
			g.show_page(p.get_meta("coast_origin","counter_stock"))
	return true

static func _repair(g,draft:Array,shown:Array,delay:int)->bool:
	var p=g.panel
	var review:Dictionary=g.s.coast.review(g.s,draft,shown,delay)
	if review.first=="": return false
	p.set_meta("voyage_draft",review.draft)
	p.set_meta("replacement",review.first)
	p.set_meta("replace_at",draft.find_custom(func(slot):return slot.port==review.first))
	p.set_meta("coast_repick",review.first)
	p.set_meta("coast_problem",true)
	var note:String=review.goods+"有变，先卸下了。"
	if review.draft: note+="其余 %d 件还在船上。"%review.draft.size()
	p.set_meta("coast_note",note)
	g.show_page("coast","load:"+review.first+":0")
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
		p.set_meta("coast_note","")
		p.set_meta("coast_repick","")
		p.set_meta("coast_origin",p.page)
		p.set_meta("replacement","")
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
	p.set_meta("coast_note","")
	p.set_meta("coast_repick","")
	if g.notice: g.notice.hide()
	match op:
		"source":
			if k not in Coast.PORTS or uid not in ["flags","load","sample"]: return true
			if uid=="flags" and not visible_tab(s,"flags") or uid=="load" and s.flow.rank<3: return true
			if uid=="sample" and a.stage(k)<3 and not (k=="R" and a.progress.has("R")): return true
			p.set_meta("source_origin",p.arg)
			target=param
		"prepare","alternatives":
			if menu!="source" or k!=p.arg.get_slice(":",1) or not visible_tab(s,"sea") or c.receipt or c.voyage: return true
			var others:=draft.filter(func(slot):return slot.port!=k)
			if others.size()>=c.capacity(s.flow.rank): error="船已装满。先卸下一件，再给"+c.PORTS[k].name+"选货。"
			else:
				p.set_meta("voyage_draft",others)
				p.set_meta("find_sample",k if op=="prepare" else "")
				target="load:"+k+":0"
		"machine":
			if menu!="source" or k not in ["T","L"] or k!=p.arg.get_slice(":",1) or not s.bench.available(s) or not preload("res://shop/growth.gd").allows(s,"workshop"): return true
			var link:=Source.machine(s,k)
			if link!="":
				_visit(g,"desk",link)
				return true
			target=p.arg
			error="这批旧机已售完。"
		"walk":
			if menu!="source" or k!="R" or p.arg.get_slice(":",1)!="R" or not a.progress.has("R"): return true
			var path:String=p.arg
			p.clear()
			p.set_meta("coast_till",{"day":s.day.day,"page":path})
			g.world.request("till")
			g.add_child(Meet.new())
			return true
		"tailor":
			if p.arg!="source:R:"+uid or not a.tailor_here(s): return true
			var order:Dictionary=a.tailoring(s)
			if order.need: return true
			p.set_meta("sewing_quote",order)
			target=param
		"sewn":
			if menu!="tailor" or not p.has_meta("sewing_quote"): return true
			error=a.tailor(s,p.get_meta("sewing_quote"))
			p.remove_meta("sewing_quote")
			target="source:R:"+p.arg.get_slice(":",2)
			message="雨衣收进背包了，工钱付了 %d G。"%Local.STITCH_FEE
			write=true
		"supplied","list":
			if menu not in ["source","sample"] or s.flow.rank<2 or k!=p.arg.get_slice(":",1): return true
			_visit(g,"cart" if op=="list" else "supply_log","")
			return true
		"local","sea","flags":
			if not visible_tab(s,op): return true
			target="flags:work" if param=="flags" and s.flow.rank<7 else param
		"orders":
			if menu=="local" and p.get_meta("coast_origin","")=="counter_stock": g.show_page("market","buyers")
			return true
		"charter":
			if k not in Coast.ENDINGS or menu!="sea" or not c.pennants or c.mode!="": return true
			target=param
		"sample","load":
			if k not in Coast.PORTS: return true
			if op=="load" and (c.voyage or c.receipt or draft.size()>=c.capacity(s.flow.rank) or (c.pennants and not c.mode)): return true
			if menu!="load": p.set_meta("find_sample","")
			target=op+":"+k+":"+str(maxi(0,int(uid)))
		"stall":
			if menu not in ["sample","load"] or k not in Local.BONDS or k!=p.arg.get_slice(":",1): return true
			var needs:Array=a.BONDS[k].needs[a.stage(k)] if menu=="sample" else c.PORTS[k].needs
			var n:int=s.neighbours.STOCK.keys().find(Source.stall(s,needs))
			if n<0: return true
			_visit(g,"neighbours","stock:"+str(floori(n/5.0)))
			return true
		"shop","fabric":
			if k not in Local.BONDS or k!=p.arg.get_slice(":",1): return true
			if op=="fabric" and (menu!="source" or k!="R" or not a.progress.has(k)): return true
			if op=="shop" and menu!="sample": return true
			var basket:Array=p.get_meta("cart",[])
			var add:Array=a.shopping(s,k,basket) if op=="shop" else Source.missing(p,a.tailoring(s).need)
			if add.is_empty(): return true
			error=Local.Supply.cart_error(s,basket+add)
			if not error:
				p.set_meta("cart",basket+add)
				_visit(g,"cart","")
				return true
			target=p.arg
		"gift":
			if menu!="local": return true
			error=a.gift(s,k)
			if error=="": message="收到"+s.inv.info(a.BONDS[k].gift).name+"，已入库。"
			target="local"
			write=true
		"send":
			if not p.arg.begins_with("sample:"+k+":") or not a.stock(s,k).any(func(i):return i.id==uid): return true
			var b:String=a.BONDS[k].name
			p.set_meta("local_pick",{"buyer":b,"id":uid,"day":s.day.day,"price":a.quote(s,k,s.inv.items[uid]),"warning":Advice.warning(s,s.inv.items[uid])})
			target=param
		"deal":
			var pick:Dictionary=p.get_meta("local_pick",{})
			if pick.is_empty() or p.arg!="send:"+k+":"+str(pick.id): return true
			if pick.warning!=Advice.warning(s,s.inv.items.get(pick.id,{})): error="这件货的留条改过了。先看一眼再交。"
			else: error=a.handover(s,k,pick.id,pick.day,pick.price)
			target="local"
			message="%s收到了货。  +%d G"%[pick.buyer,pick.price]
			write=true
		"pick":
			if not p.arg.begins_with("load:"+k+":"): return true
			if _repair(g,draft,[],delay): return true
			var next:=draft.duplicate()
			var ix:=mini(next.size(),p.get_meta("replace_at",next.size())) if p.get_meta("replacement","")==k else next.size()
			next.insert(ix,{"port":k,"uid":uid})
			p.set_meta("replacement","")
			if c.quote(s,next,delay).size()!=next.size(): error="这件装不上船，换一件吧。"
			else: p.set_meta("voyage_draft",next)
		"drop":
			if menu!="sea": return true
			p.set_meta("voyage_draft",draft.filter(func(r):return r.port!=k))
		"tide":
			if menu=="sea" and s.facilities.expansions.has("roof") and k in ["0","1"]: p.set_meta("voyage_delay",int(k))
		"cargo":
			if menu!="sea" or c.voyage or c.receipt or (c.pennants and not c.mode): return true
			if _repair(g,draft,[],delay): return true
			var rows:Array=c.quote(s,draft,delay)
			if rows.is_empty():
				p.set_meta("voyage_draft",[])
				error="这批货装不了船，得另挑一批。"
			else:
				p.set_meta("manifest",{"date":s.day.day,"rows":rows,"rank":s.flow.rank,"delay":delay,"risks":Advice.shipping(s,rows)})
				target="cargo"
		"sign","account":
			var bill:Dictionary=p.get_meta("manifest",{})
			if menu!="cargo" or bill.is_empty(): return true
			if _repair(g,draft,bill.rows,delay): return true
			if bill.rank!=s.flow.rank or bill.date!=s.day.day or bill.delay!=delay: error="潮水或船价变了，货都留着。再核对一次运单。"
			elif bill.risks!=Advice.shipping(s,bill.rows): error="留条改过了，船还没开。再看一眼运单。"
			elif op=="account": target="account"
			else:
				error=c.sail(s,draft,bill.rows,bill.date,delay)
				if error=="": p.set_meta("voyage_draft",[])
				elif error=="运费不足。": error="运费还差 %d G。先卸件货，或去街坊那儿卖点货。"%(draft.size()*c.FARE-s.day.cash)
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
	p.set_meta("coast_note",error if error!="" else message)
	p.set_meta("coast_problem",error!="")
	g.show_page("coast",target)
	return true
