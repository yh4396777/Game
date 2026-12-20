extends RefCounted
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const D=preload("res://shop/device.gd")
const Stock=preload("res://core/stock_text.gd")
const B=preload("res://shop/bench.gd")
const Tabs={"rack":"工位","mail":"寄修","stock":"旧货行","parts":"零件盒","claims":"往来"}

static func _tag(b,d:Dictionary)->String:
	if d.id==b.playing: return "播放中"
	if d.id==b.sample.get("id",""): return "试过"
	if d.owner!="": return "寄存"
	if d.tray.size(): return "已拆"
	return "品质 %d"%d.q

static func _part_name(part:Dictionary)->String:
	var label:=D.label(part.model,part.slot)
	if part.variant=="quiet": return "静音"+label
	if part.variant=="standard": return "通用"+label
	return label

static func _rows(s,tab:String) -> Array:
	var b=s.bench
	var rows:=[]
	match tab:
		"rack":
			for d in b.rack.values():
				rows.append([d.id,s.inv.info(D.actual_kind(d)).name,_tag(b,d),D.actual_kind(d)])
			for item in s.inv.owned():
				if (item.kind in D.MODELS or item.kind=="port_tone") and item.get("order","")=="" and item.home=="" and s.trade.held_for(item.id)=="":
					rows.append([item.id,s.inv.info(item.kind).name,"库存",item.kind])
		"stock":
			for k in B.OFFERS:
				if b.bought.get(k,0)==s.day.day: continue
				var row:Array=B.OFFERS[k]
				var kind:String="port_tone" if row[0] in D.SLOTS else row[0]
				rows.append([k,b.offer_name(s,k),"%d G"%row[1],kind])
		"mail":
			if b.pending(s):
				rows.append(["new",B.CLIENTS[b.request(s.day.day).client],"来件","turntable"])
			for id in b.jobs:
				var j:Dictionary=b.jobs[id]
				if j.status in ["rework","open","claim"]:
					rows.append([id,B.CLIENTS[j.client],{"rework":"返工","open":"在店","claim":"留话"}[j.status],"turntable" if j.type=="clean" else "desk_fan"])
		"parts":
			for p in b.box.values():
				rows.append([p.id,_part_name(p),"寄存" if p.owner!="" else "在店","port_tone"])
			for deal in b.sold.values():
				rows.append([deal.part.id,_part_name(deal.part),"已售","port_tone"])
		"claims":
			for n in b.history.size(): rows.append([str(n),Stock.source(b.history[n]),"",""])
	return rows

static func render(p) -> void:
	var s=p.s
	var b=s.bench
	var tab:String=p.arg.get_slice(":",0)
	var tabs:=Tabs.duplicate()
	if s.flow.modern:
		tabs.erase("mail")
		tabs.erase("claims")
	if not tabs.has(tab): tab="rack"
	var rows:=_rows(s,tab)
	var page:=clampi(int(p.arg.get_slice(":",1)),0,maxi(0,(rows.size()-1)/6)) if ":" in p.arg else 0
	var id:String=p.arg.get_slice(":",2) if p.arg.count(":")>=2 else ""
	if not rows.is_empty() and rows.all(func(a):return a[0]!=id): id=rows[page*6][0]
	for i in rows.size():
		if rows[i][0]==id: page=i/6
	L.open(p,"手作台" if s.flow.modern or s.level==2 else "寄修簿",1110,746)
	if tab in ["stock","parts"]: L.right(p,"%d G"%s.day.cash,714,27,281,52,24,T.GOLD)
	elif s.flow.modern: L.right(p,"第 %d 日"%s.day.day,616,30,379,51,20,T.SOFT)
	elif tab in ["rack","mail"]: L.right(p,"第 %d 日　%02d:00"%[s.day.day,s.day.hour],616,30,379,51,20,T.SOFT)
	L.tabs(p,tabs,tab,"desk/")
	if not s.flow.modern and s.level==2: L.button(p,"排料缝制","sew",886,97,176,false,58,20)
	p._line(633)
	if rows.size()>6:
		if page>0: L.button(p,"‹","desk/%s:%d"%[tab,page-1],44,652,67)
		L.label(p,"%d / %d"%[page+1,ceili(rows.size()/6.0)],143,656,135,49)
		if (page+1)*6<rows.size(): L.button(p,"›","desk/%s:%d"%[tab,page+1],243,652,67)
	elif tab=="rack": L.label(p,"工位   %d / %d"%[b.rack.size(),B.RACK],58,654,297,51,22,T.SOFT)
	elif tab=="parts": L.label(p,"盒中   %d / %d"%[b.box.size(),B.BOX],58,654,297,51,22,T.SOFT)
	for n in 6:
		if page*6+n>=rows.size(): break
		var row:Array=rows[page*6+n]
		var y:=188+n*72
		if tab=="claims":
			L.label(p,row[1],62,y,980,60,21)
			continue
		var cmd:="desk/%s:%d:%s"%[tab,page,row[0]]
		var btn:Button=L.button(p,"",cmd,38,y,406,false,64)
		L.mark(btn,row[0]==id,true)
		L.icon(p,row[3],50,y+5,51)
		var name:String=row[1]
		if tab=="stock" and row[0] in ["fan_a","fan_b"]: name="客房台扇" if row[0]=="fan_a" else "洗衣房台扇"
		btn.accessibility_name=name+" "+row[2]
		L.label(p,name,112,y,225,64,21)
		L.right(p,row[2],340,y,101,64,19,T.SOFT)
	if rows.is_empty():
		p.paint(6,Rect2(24,335,391,283))
		L.label(p,{"rack":"没有待检的旧物","mail":"今天没有新寄件","stock":"这批货已售完","parts":"盒里还没有零件","claims":"尚无往来"}[tab],56,264,400,70,25,T.SOFT)
		if not s.flow.modern and tab=="rack" and b.pending(s): L.button(p,"查看来件","desk/mail",772,645,262,true)
		return
	if tab=="claims": return
	if tab=="rack" and s.inv.items.has(id):
		var item:Dictionary=s.inv.items[id]
		_header(p,s.inv.info(item.kind).name,"品质 %d　%s"%[item.q,Stock.source(item.origin)])
		L.paragraph(p,s.inv.info(item.kind).description,493,313,568,286)
		L.button(p,"放进零件盒" if item.kind=="port_tone" else "放上工位","desk_do/receive:"+id,808,651,240,true)
	elif tab=="rack":
		_machine(p,b.rack[id],p.arg.get_slice(":",3))
	elif tab=="stock":
		var row:Array=B.OFFERS[id]
		_header(p,b.offer_name(s,id),"今日限 1 件")
		L.paragraph(p,row[3],493,313,566,275,22)
		if row[1]>s.day.cash: L.right(p,"差 %d G"%(row[1]-s.day.cash),735,648,324,56,22,T.RUST)
		else: L.button(p,"买入　%d G"%row[1],"desk_do/buy:"+id,789,648,262,true)
	elif tab=="parts":
		var here:bool=b.box.has(id)
		var part:Dictionary=b.box[id] if here else b.sold[id].part
		var offer:int=b.bid(part)
		var type:String={"fan":"台扇","radio":"收音机","record":"唱机","box":"琴匣"}[part.model]
		var state:="未检测" if not part.tested else ("断续" if part.broken else "平稳")
		_header(p,_part_name(part),type+"　·　"+state+("" if here else "　·　"+b.sold[id].buyer))
		L.label(p,"原属　"+B.CLIENTS.get(part.owner,"本店"),505,360,500,60)
		if here and offer>0:
			L.label(p,"旧港乐队" if part.slot=="tone" else "城南回收行",505,431,500,60,24,T.SOFT)
			L.button(p,"卖出　%d G"%offer,"desk_do/part:"+id,753,651,305,true)
		elif not here:
			L.button(p,"购回　%d G"%(offer+7),"desk_do/rebuy:"+id,753,651,305,true)
		elif part.owner=="":
			if p.arg.get_slice(":",3)=="release":
				L.label(p,"交给回收行后无法取回",505,455,525,63,23,T.RUST)
				L.button(p,"留着","desk/parts:%d:%s"%[page,id],455,651,192).grab_focus()
				L.button(p,"确认回收","desk_do/recycle:"+id,753,651,305)
			else: L.button(p,"废件回收…","desk/parts:%d:%s:release"%[page,id],753,651,305)
	elif tab=="mail":
		var j:Dictionary=b.request(s.day.day) if id=="new" else b.jobs[id]
		_header(p,B.CLIENTS[j.client],s.inv.info("turntable" if j.type=="clean" else "desk_fan").name+"　·　第 %d 日约定"%j.due)
		L.paragraph(p,"「"+Stock.source(j.reason if j.get("status")=="claim" else j.terms)+"」",493,313,566,213,22)
		if j.get("status")=="claim":
			if j.type!="sample" or j.seen.id==id: L.button(p,"接回返修","desk_do/rework:"+id,478,651,234)
			L.button(p,"赔付　50 G","desk_do/pay:"+id,791,651,257)
		else:
			var fee:int=0 if j.get("status")=="rework" else j.fee
			L.label(p,"工钱  %d G"%fee+("　　逾期减半" if fee>0 else ""),494,554,564,58,22,T.GOLD)
			if id=="new": L.button(p,"收件","desk_do/accept",826,651,212,true)
			else: L.button(p,"核对实物","desk/rack:0:"+id,826,651,212,true)

static func _header(p,title:String,sub:String) -> void:
	L.label(p,title,493,180,569,57,26).add_theme_font_override("font",T.story())
	L.label(p,sub,493,243,574,48,20,T.SOFT)

static func _machine(p,d:Dictionary,confirm:String) -> void:
	var s=p.s
	var b=s.bench
	var id:String=d.id
	var tag:String=Stock.source(d.origin) if d.owner=="" else B.CLIENTS[d.owner]+" 寄存"
	var product:String=s.inv.info(D.actual_kind(d)).name
	var theatre:bool=id==s.neighbours.theatre.uid
	_header(p,product,"品质 %d　%s"%[d.q,tag])
	if confirm=="strip" and d.owner=="" and not theatre:
		var parts:=PackedStringArray()
		for k in b.salvage_list(d): parts.append(s.inv.info(k).name)
		L.paragraph(p,"将永久拆解"+product+"和机内全部部件。\n回收　"+("无" if parts.is_empty() else "、".join(parts))+"\n"+work_time(s,d),493,315,573,265,22,T.RUST)
		L.button(p,"返回","desk/rack:0:"+id,495,649,179).grab_focus()
		L.button(p,"确认拆料","desk_do/strip:"+id,791,649,244)
		return
	var note:=""
	if d.owner!="":
		var job:Dictionary=b.jobs[id]
		note=Stock.source(job.terms)+"\n"+("返工免收工钱" if job.status=="rework" else "第 %d 日到期　工钱 %d G"%[job.due,int(job.fee) if s.day.day<=job.due else int(job.fee)/2])
	else:
		if d.model=="fan":
			var j:Dictionary=b.fan_order(s.day.day)
			note=B.CLIENTS[j.client]+"　「"+str(j.terms)+"」"
			if j.type=="sample":
				if b.sample.is_empty(): note+="\n尚未试机"
				elif b.sample.id==id: note+="\n掌柜试过这台。"
				else: note+="\n掌柜试过的是另一台。"
		elif theatre: note="银桥戏院只留下这一台，能拆修，不能拆料。\n直接卖出后，街坊委托「第四圈」将结束。"
		elif d.model=="box": note="旧港乐队要一只弹得完整的琴匣。"
		else: note=s.inv.info(d.kind).description
	if d.tray.size(): note+="\n托盘还有 %d 件"%d.tray.size()
	L.paragraph(p,note,493,301,572,208,20)
	if d.owner!="":
		L.button(p,"交还","desk_do/deliver:"+id,514,516,193)
	else:
		L.button(p,"收回库存","desk_do/pack:"+id,480,504,184)
		if not theatre: L.button(p,"拆料…","desk/rack:0:"+id+":strip",669,504,155)
		if d.model in ["fan","radio"]:
			L.button(p,"陈列试机" if d.model=="fan" else ("停播" if b.playing==id else "柜台播放"),"desk_do/display:"+id,841,504,183)
		var price:int=b.quote(s,d)
		if not s.flow.modern and price>0:
			var verb:="交货" if d.model=="fan" else "卖出"
			L.button(p,verb+"　%d G"%price,"desk_do/sell:"+id,786,563,254)
	var time:=work_time(s,d)
	if s.level==2:
		L.label(p,time,495,651,273,54,21,T.RUST if "错过" in time else T.SOFT)
		L.button(p,"移到灯下","hands/"+id,788,651,257,true)
	else: L.label(p,"二楼工坊可拆检",583,651,450,54,23,T.SOFT)

static func work_time(s,d:Dictionary)->String:
	if s.flow.modern: return ""
	if not s.bench.available(s): return "只能检视"
	if d.work: return "已计工时"
	if not s.flow.modern and s.day.hour>=18: return "明早可开工"
	if s.day.misses_opening(): return "开工将错过营业"
	if s.day.hour_after_work()==s.day.hour: return preload("res://ui/bench.gd").work_time(s.day)
	return "动工至 %02d:00"%s.day.hour_after_work()

static func commit(game,param:String) -> void:
	var s=game.s
	var b=s.bench
	var op:=param.get_slice(":",0)
	var id:=param.get_slice(":",1)
	var err:=""
	var page:="rack"
	if s.flow.modern and op in ["accept","rework","sell"]: return
	match op:
		"accept": err=b.accept(s)
		"buy": err=b.buy(s,id)
		"receive": err=b.receive(s,id)
		"sell": err=b.sell(s,id)
		"pack": err=b.pack(s,id)
		"strip":
			if game.panel.arg!="rack:0:"+id+":strip": return
			err=b.strip(s,id)
		"display":
			err=b.display(s,id)
			page="rack:0:"+id
		"deliver": err=b.deliver(s,id)
		"pay","rework": err=b.resolve(s,id,op)
		"part","rebuy":
			err=b.part_deal(s,id,op=="rebuy")
			page="parts"
		"recycle":
			if game.panel.arg.get_slice(":",2)!=id or game.panel.arg.get_slice(":",3)!="release": return
			err=b.recycle(s,id)
			page="parts"
		_: return
	if err!="":
		game.toast(Stock.source(err))
		return
	if op in ["accept","receive","buy"] and not b.rack.is_empty(): page="rack:0:"+str(b.rack.keys().back())
	if op=="buy" and B.OFFERS[id][0] not in D.MODELS:
		page="stock"
		game.toast(b.offer_name(s,id)+("已放入零件盒" if B.OFFERS[id][0] in D.SLOTS else "已入库"))
	s.changed()
	game._sync()
	game.audio.cue("coin" if op in ["buy","part","sell","deliver","rebuy","pay"] else "insert")
	game.show_page("desk",page)
	game.checkpoint()
