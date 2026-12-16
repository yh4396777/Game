extends RefCounted
const T=preload("res://ui/theme.gd")
const D=preload("res://shop/device.gd")
const B=preload("res://shop/bench.gd")
const Tabs={"rack":"工位","mail":"寄修","stock":"旧货行","parts":"零件盒","claims":"往来"}

static func _rows(s,tab:String) -> Array:
	var b=s.bench
	var rows:=[]
	match tab:
		"rack":
			for d in b.rack.values():
				rows.append([d.id,s.inv.info(D.actual_kind(d)).name,d.id,D.actual_kind(d)])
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
				rows.append([p.id,D.label(p.model,p.slot),"在店","port_tone"])
			for deal in b.sold.values():
				rows.append([deal.part.id,D.label(deal.part.model,deal.part.slot),"已售","port_tone"])
		"claims":
			for n in b.history.size(): rows.append([str(n),b.history[n],"",""])
	return rows

static func render(p) -> void:
	var s=p.s
	var b=s.bench
	var tab:String=p.arg.get_slice(":",0)
	if not Tabs.has(tab): tab="rack"
	var rows:=_rows(s,tab)
	var page:=clampi(int(p.arg.get_slice(":",1)),0,maxi(0,(rows.size()-1)/6))
	var id:String=p.arg.get_slice(":",2)
	if not rows.is_empty() and rows.all(func(a):return a[0]!=id): id=rows[page*6][0]
	p._card("手作台" if s.level==2 else "寄修簿",1110,746)
	p._label("第 %d 日　%02d:00　　　 %d G"%[s.day.day,s.day.hour,s.day.cash],606,30,400,47,23,T.GOLD)
	for n in Tabs.size():
		var k:String=Tabs.keys()[n]
		var btn:Button=p._btn(Tabs[k],"desk/"+k,40+n*165,107,148,false,58,24)
		if k==tab: btn.add_theme_stylebox_override("normal",T.box(Color("d6c8ab20")))
	if s.level==2: p._btn("排料缝制","sew",849,107,210,false,58,24)
	p._line(174)
	p._line(633)
	if rows.size()>6:
		if page>0: p._btn("‹","desk/%s:%d"%[tab,page-1],44,652,67)
		p._label("%d / %d"%[page+1,ceili(rows.size()/6.0)],143,656,135,49)
		if (page+1)*6<rows.size(): p._btn("›","desk/%s:%d"%[tab,page+1],243,652,67)
	elif tab=="rack": p._label("工位   %d / %d"%[b.rack.size(),B.RACK],58,654,297,51,22,T.SOFT)
	elif tab=="parts": p._label("盒中   %d / %d"%[b.box.size(),B.BOX],58,654,297,51,22,T.SOFT)
	for n in 6:
		if page*6+n>=rows.size(): break
		var row:Array=rows[page*6+n]
		var y:=188+n*72
		if tab=="claims":
			p._label(row[1],62,y,980,60,22)
			continue
		var cmd:="desk/%s:%d:%s"%[tab,page,row[0]]
		var btn:Button=p._btn("",cmd,38,y,406,false,64)
		btn.accessibility_name=row[1]+" "+row[2]
		if row[0]==id: btn.add_theme_stylebox_override("normal",T.box(Color("b3b5b01e"),T.RULE,1))
		p._icon(row[3],50,y+5,51)
		p._label(row[1],111,y,236,64,22)
		p._label(row[2],350,y,105,64,19,T.SOFT)
	if rows.is_empty():
		p._label({"rack":"没有待检的旧物","mail":"今天没有新寄件","stock":"这批货已售完","parts":"盒里还没有零件","claims":"尚无往来"}[tab],56,264,400,70,25,T.SOFT)
		if tab=="rack":
			p._paragraph("寄修簿上有街坊的来信。\n旧磅房、雨巷衣柜也有旧物可以带回来。",519,239,492,169,25)
			p._btn("翻开寄修簿","desk/mail",772,645,262,true)
		return
	if tab=="claims": return
	if tab=="rack" and s.inv.items.has(id):
		var item:Dictionary=s.inv.items[id]
		_header(p,s.inv.info(item.kind).name,item.id+"　"+item.origin)
		p._paragraph(s.inv.info(item.kind).description,503,358,508,160)
		p._btn("放进零件盒" if item.kind=="port_tone" else "放上工位","desk_do/receive:"+id,808,651,240,true)
	elif tab=="rack":
		_machine(p,b.rack[id],p.arg.get_slice(":",3))
	elif tab=="stock":
		var row:Array=B.OFFERS[id]
		_header(p,b.offer_name(s,id),"城南旧货行　·　今日余 1 件")
		p._paragraph(row[3],507,359,466,162,24)
		p._btn("买入　%d G"%row[1],"desk_do/buy:"+id,789,648,262,true)
	elif tab=="parts":
		var here:bool=b.box.has(id)
		var part:Dictionary=b.box[id] if here else b.sold[id].part
		var offer:int=b.bid(part)
		var label:=D.label(part.model,part.slot)
		_header(p,label,id+"　"+("零件盒" if here else b.sold[id].buyer))
		p._label("原属　"+B.CLIENTS.get(part.owner,"本店"),505,360,500,60)
		if here and offer>0:
			p._label("旧港乐队" if part.slot=="tone" else "城南回收行",505,431,500,60,24,T.SOFT)
			p._btn("卖出　%d G"%offer,"desk_do/part:"+id,753,651,305,true)
		elif not here:
			p._btn("购回　%d G"%(offer+7),"desk_do/rebuy:"+id,753,651,305,true)
		elif part.owner=="":
			if p.arg.get_slice(":",3)=="release":
				p._label("交给回收行后无法取回",505,455,525,63,23,T.RUST)
				p._btn("确认回收","desk_do/recycle:"+id,753,651,305)
			else: p._btn("废件回收…","desk/parts:%d:%s:release"%[page,id],753,651,305)
	elif tab=="mail":
		var j:Dictionary=b.request(s.day.day) if id=="new" else b.jobs[id]
		_header(p,B.CLIENTS[j.client],("海燕双轨唱片机" if id=="new" else id)+"　·　第 %d 日约定"%j.due)
		p._paragraph("「"+str(j.reason if j.get("status")=="claim" else j.terms)+"」",503,334,520,148,25)
		if j.get("status")=="claim":
			if j.type!="sample" or j.seen.id==id: p._btn("接回返修","desk_do/rework:"+id,478,651,234)
			p._btn("赔付　50 G","desk_do/pay:"+id,791,651,257)
		else:
			var fee:int=0 if j.get("status")=="rework" else j.fee
			p._label("工钱  %d G"%fee+("　　逾期减半" if fee>0 else ""),508,497,524,58,23,T.GOLD)
			if id=="new": p._btn("收件","desk_do/accept",826,651,212,true)
			else: p._btn("核对实物","desk/rack:0:"+id,826,651,212,true)

static func _header(p,title:String,sub:String) -> void:
	p._label(title,503,206,542,64,31)
	p._label(sub,506,278,559,48,21,T.SOFT)

static func _machine(p,d:Dictionary,confirm:String) -> void:
	var s=p.s
	var b=s.bench
	var id:String=d.id
	var tag:String=d.origin if d.owner=="" else B.CLIENTS[d.owner]+" 寄存"
	_header(p,s.inv.info(D.actual_kind(d)).name,id+"　"+tag)
	if confirm=="strip" and d.owner=="":
		var parts:=PackedStringArray()
		for k in b.salvage_list(d): parts.append(s.inv.info(k).name)
		p._paragraph("拆料将永久失去 "+id+" 和机内全部部件。\n回收　"+("无" if parts.is_empty() else "、".join(parts))+("" if d.work else "\n用时 1 小时"),505,348,538,199,23,T.RUST)
		p._btn("返回","desk/rack:0:"+id,495,649,179)
		p._btn("确认拆料","desk_do/strip:"+id,791,649,244)
		return
	var note:=""
	if d.owner!="":
		var job:Dictionary=b.jobs[id]
		note=job.terms+"\n"+("返工免收工钱" if job.status=="rework" else "第 %d 日到期　工钱 %d G"%[job.due,int(job.fee) if s.day.day<=job.due else int(job.fee)/2])
	else:
		if d.model=="fan":
			var j:Dictionary=b.fan_order(s.day.day)
			note=B.CLIENTS[j.client]+"　「"+str(j.terms)+"」"
			if j.type=="sample": note+="\n试过　"+str(b.sample.get("id","尚未试机"))
		elif d.model=="box": note="旧港乐队要一只弹得完整的琴匣。"
		else: note=s.inv.info(d.kind).description
	if d.tray.size(): note+="\n托盘还有 %d 件"%d.tray.size()
	p._paragraph(note,505,335,532,156,22)
	if d.owner!="":
		p._btn("交还","desk_do/deliver:"+id,514,516,193)
	else:
		p._btn("收回库存","desk_do/pack:"+id,480,504,184)
		p._btn("拆料…","desk/rack:0:"+id+":strip",669,504,155)
		if d.model in ["fan","radio"]:
			p._btn("陈列试机" if d.model=="fan" else ("停播" if b.playing==id else "柜台播放"),"desk_do/display:"+id,841,504,183)
		var price:int=b.quote(s,d)
		if price>0:
			var verb:="交货" if d.model=="fan" else "卖出"
			p._btn(verb+"　%d G"%price,"desk_do/sell:"+id,786,563,254)
	var time:="已计工时" if d.work else ("开工 1 小时" if s.day.hour<18 else "只能检视")
	if not d.work and s.day.hour==11 and s.day.shop=="fresh": time="开工将错过营业"
	if s.level==2:
		p._label(time,495,651,273,54,22,T.RUST if "错过" in time else T.SOFT)
		p._btn("移到灯下","hands/"+id,788,651,257,true)
	else: p._label("二楼工坊可拆检",583,651,450,54,23,T.SOFT)

static func commit(game,param:String) -> void:
	var s=game.s
	var b=s.bench
	var op:=param.get_slice(":",0)
	var id:=param.get_slice(":",1)
	var err:=""
	var page:="rack"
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
		game.toast(err)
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
