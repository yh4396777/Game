extends RefCounted
const Relative=preload("res://core/relative_time.gd")
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const D=preload("res://shop/device.gd")
const Stock=preload("res://core/stock_text.gd")
const B=preload("res://shop/bench.gd")
const Craft=preload("res://shop/handcraft.gd")
const Access=preload("res://ui/business_access.gd")
const Growth=preload("res://shop/growth.gd")
const SmallGoods=preload("res://ui/handcraft.gd")
const Table=preload("res://ui/bench_draw.gd")
const Icons=preload("res://ui/icons.gd")
const RadioDeal=preload("res://ui/radio_deal.gd")
const Antique=preload("res://shop/till_antique.gd")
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
			for id in b.antique.goods:
				var piece:Dictionary=b.antique.goods[id]
				rows.append([id,s.inv.info(piece.kind).name,"待修",piece.kind])
			for item in s.inv.owned():
				if Growth.repair_item(s,item):
					rows.append([item.id,s.inv.info(item.kind).name,"库存",item.kind])
		"stock":
			for k in B.OFFERS:
				if not b.in_stock(s,k) or not Access.bench_offer(s,k): continue
				var row:Array=B.OFFERS[k]
				var kind:String="" if row[0] in D.SLOTS else row[0]
				rows.append([k,b.offer_name(s,k),"%d G"%b.offer_price(s,k),kind])
		"mail":
			if b.pending(s):
				rows.append(["new",B.CLIENTS[b.request(s.day.day).client],"来件","turntable"])
			for id in b.jobs:
				var j:Dictionary=b.jobs[id]
				if j.status in ["rework","open","claim"]:
					rows.append([id,B.CLIENTS[j.client],{"rework":"返工","open":"在店","claim":"留话"}[j.status],"turntable" if j.type=="clean" else "desk_fan"])
		"parts":
			for p in b.box.values():
				rows.append([p.id,_part_name(p),"寄存" if p.owner!="" else "在店",""])
			for deal in b.sold.values():
				rows.append([deal.part.id,_part_name(deal.part),"已售",""])
		"claims":
			for n in b.history.size(): rows.append([str(n),Stock.source(b.history[n]),"",""])
	return rows

static func _fitting(b,tab:String,id:String)->int:
	if tab=="parts":
		var piece:Dictionary=b.box[id] if b.box.has(id) else b.sold[id].part
		return Table.fitting(piece.model,piece.slot,piece.variant)
	if tab=="stock" and B.OFFERS[id][0] in D.SLOTS:
		var row:Array=B.OFFERS[id]
		return Table.fitting(row[0],id,row[2])
	return -1

static func _action(p,title:String,action:String,x:int,y:int,w:int,main:bool,h:=56)->Button:
	return L.entry(p,title,action,x,y,w,main,h,T.ACTION)

static func _object(p,kind:String,x:int,y:int,side:int,cell:=-1)->void:
	if cell>=0:
		Table.sample(p,cell,x,y,side)
		return
	if not p.s.flow.modern:
		L.icon(p,kind,x,y,side)
		return
	var surface:Control=p.card
	var area:=Rect2(L.col(p,x),y,side,side)
	surface.draw.connect(func(): Icons.stock(surface,kind,area))

static func _practice(p) -> void:
	var s=p.s
	var learned:bool=s.skills.knows("pick")
	var surface:Control=p.card
	surface.draw.connect(func():Table.on_table(surface,"lockpick",Rect2(66,171,474,398),Color.WHITE,true))
	L.label(p,"开锁针组" if not learned else "撬锁　·　"+s.skills.RANKS[s.skills.rank("pick")],490,213,549,69,T.ITEM).add_theme_font_override("font",T.story())
	p._line(633)
	if not learned:
		L.paragraph(p,"锁眼跟夜里见的一样。\n开了锁，就能取下这副针。",490,313,543,150)
		var reason:String=s.inv.room_for("lockpick","bag")
		if reason!="":
			L.label(p,"先在背包里腾出一格。",490,505,554,60,22,T.RUST)
			return
		_action(p,"试开练习锁","desk_do/practice",766,650,284,true,60).set_meta("entry",true)
		return
	var carried:bool=not s.carried("lockpick").is_empty()
	var line:="针组在背包里。" if carried else "针组还在店里。"
	if not s.inv.count_kind("lockpick"): line="针组不在了。用发条和铜线能再做一副。"
	L.paragraph(p,line,490,313,552,151)
	if not s.inv.count_kind("lockpick"):
		_action(p,"查看针组用料","desk/"+SmallGoods.view("lockpick"),766,650,284,true,60).set_meta("entry",true)
	else:
		_action(p,"再试一次","desk_do/practice",766,650,284,false,60).set_meta("entry",true)

static func render(p) -> void:
	var s=p.s
	var b=s.bench
	var tab:String=p.arg.get_slice(":",0)
	var tabs:=Tabs.duplicate()
	if s.flow.modern:
		tabs.erase("mail")
		tabs.erase("claims")
		if not Access.desk(s,"parts"): tabs.erase("parts")
		if not Access.desk(s,"stock"): tabs.erase("stock")
		if Access.desk(s,"make"): tabs.make="小件"
		if Access.desk(s,"sort"): tabs["sort"]="分料"
		if Access.desk(s,"practice"): tabs.practice="练习锁"
	if not tabs.has(tab): tab="rack"
	# 没有待修原件时，来自小件、分料和旧货行的“工位”都会回到同一张空桌。
	# 一概收起这个重复页签。只有夜料可处理时直接把第一件拿到灯下。
	var empty:bool=not _rows(s,"rack") if s.flow.modern else false
	if empty and (tabs.has("make") or tabs.has("sort")):
		tabs.erase("rack")
		if tab=="rack": tab="make" if tabs.has("make") else "sort"
	# 手作台只有刚见过的锁眼可练时，进门先看针组。仍由玩家亲手试转。
	if tab=="rack" and tabs.has("practice") and not s.skills.knows("pick") and empty:
		tab="practice"
	if tab=="sort":
		preload("res://ui/sort_goods.gd").render(p,tabs)
		return
	if tab=="stock" and s.flow.modern and p.arg==RadioDeal.TEST and b.in_stock(s,"radio") and Access.bench_offer(s,"radio"):
		RadioDeal.show(p)
		return
	var rows:=_rows(s,tab)
	var page:=clampi(int(p.arg.get_slice(":",1)),0,maxi(0,(rows.size()-1)/6)) if ":" in p.arg else 0
	var id:String=p.arg.get_slice(":",2) if p.arg.count(":")>=2 else ""
	if not rows.is_empty() and rows.all(func(a):return a[0]!=id): id=rows[page*6][0]
	for i in rows.size():
		if rows[i][0]==id: page=i/6
	if s.flow.modern: Table.open(p,tabs,false,tab)
	else:
		L.open(p,"手作台" if s.level==2 else "寄修簿",1110,746)
		if tab in ["stock","parts"]: L.right(p,"%d G"%s.day.cash,714,27,281,52,24,T.GOLD)
		elif tab in ["rack","mail"]: L.right(p,"第 %d 日　%02d:00"%[s.day.day,s.day.hour],616,30,379,51,20,T.SOFT)
		L.tabs(p,tabs,tab,"desk/")
	if tab=="make":
		SmallGoods.render(p)
		return
	if tab=="practice":
		_practice(p)
		return
	if not s.flow.modern and s.level==2: L.button(p,"排料缝制","sew",886,97,176,false,58,20)
	p._line(633)
	# 一件在灯下就能认清。另有可比的原件，才把左手边让给名册。
	var single:bool=s.flow.modern and rows.size()-6*page==1
	if single:
		var cell:=_fitting(b,tab,id)
		var edge:=235 if cell>=0 else 304
		p.card.set_meta("desk_single",id)
		_object(p,rows[page*6][3],242-roundi(edge*.5/float(p.card.get_meta("column_scale"))),388-edge/2,edge,cell)
	if rows.size()>6:
		if page>0: L.button(p,"‹","desk/%s:%d"%[tab,page-1],50,650,80).accessibility_name="上一页"
		L.label(p,"%d / %d"%[page+1,ceili(rows.size()/6.0)],165,650,152,56,T.LINE_ITEM,T.SOFT).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if (page+1)*6<rows.size(): L.button(p,"›","desk/%s:%d"%[tab,page+1],352,650,80).accessibility_name="下一页"
	elif tab=="rack":
		var occupied:="%d / %d"%[b.rack.size(),B.RACK]
		if b.antique.goods: occupied+="　旧件 %d / %d"%[b.antique.goods.size(),Antique.SPACE]
		L.label(p,"机器 "+occupied,52,654,398,51,22,T.SOFT)
	elif tab=="parts": L.label(p,"盒中   %d / %d"%[b.box.size(),B.BOX],58,654,297,51,22,T.SOFT)
	for n in 6:
		if single or page*6+n>=rows.size(): break
		var row:Array=rows[page*6+n]
		var y:=188+n*72
		if tab=="claims":
			L.label(p,row[1],62,y,980,60,21)
			continue
		var cmd:="desk/%s:%d:%s"%[tab,page,row[0]]
		var btn:Button=L.button(p,"",cmd,38,y,406,false,64)
		if s.flow.modern: Table.focus(btn,row[0]==id)
		else: L.mark(btn,row[0]==id,true)
		var cell:=_fitting(b,tab,row[0])
		_object(p,row[3],48,y+3,58,cell)
		var name:String=row[1]
		if tab=="stock" and row[0] in ["fan_a","fan_b"]: name="客房台扇" if row[0]=="fan_a" else "洗衣房台扇"
		btn.accessibility_name=name+" "+row[2]
		L.label(p,name,112,y,225,64,T.BODY)
		L.right(p,row[2],340,y,101,64,T.LINE_ITEM,T.SOFT)
	if rows.is_empty():
		p.paint(6,Rect2(24,335,391,283))
		L.label(p,{"rack":"没有待检的旧物","mail":"今天没有新寄件","stock":"这批货已售完","parts":"盒里还没有零件","claims":"尚无往来"}[tab],56,264,400,70,25,T.SOFT)
		if not s.flow.modern and tab=="rack" and b.pending(s): _action(p,"查看来件","desk/mail",772,645,262,true)
		elif s.flow.modern:
			if tab!="rack" and _rows(s,"rack"):
				_action(p,"回工位","desk/rack",796,651,244,true)
			elif tab!="stock":
				for row in _rows(s,"stock"):
					if row[3] not in D.MODELS: continue
					L.icon(p,row[3],524,266,161)
					L.label(p,row[1],706,286,354,61,T.ITEM).add_theme_font_override("font",T.story())
					L.label(p,row[2],706,355,354,53,23,T.GOLD)
					_action(p,"去旧货行","desk/stock:0:"+row[0],796,651,244,true)
					break
		return
	if tab=="claims": return
	if tab=="rack" and b.antique.goods.has(id):
		_antique(p,id,p.arg.get_slice(":",3))
	elif tab=="rack" and s.inv.items.has(id):
		var item:Dictionary=s.inv.items[id]
		_header(p,s.inv.info(item.kind).name,"品质 %d　%s"%[item.q,Stock.source(item.origin)],item.kind)
		var note:String=s.inv.info(item.kind).description
		if item.has("device"): note=_machine_note(item.device)
		elif item.kind in D.MODELS: note=_face(D.MODELS[item.kind])
		if id==s.neighbours.theatre.uid and not s.neighbours.theatre.heard: note="老纪说，唱针走一阵就有杂声。"
		L.paragraph(p,note,493,313,568,286)
		_action(p,"放进零件盒" if item.kind=="port_tone" else "放上工位","desk_do/receive:"+id,808,651,240,true)
	elif tab=="rack":
		_machine(p,b.rack[id],p.arg.get_slice(":",3))
	elif tab=="stock":
		if s.flow.modern and id=="radio" and b.rack.size()<B.RACK:
			RadioDeal.on_shelf(p)
			return
		var row:Array=B.OFFERS[id]
		var target:="放上工位" if row[0] in D.MODELS else ("放入零件盒" if row[0] in D.SLOTS else "带回店里")
		_header(p,b.offer_name(s,id),"仅此一件　·　"+target,row[0],_fitting(b,tab,id))
		var description:String=row[3]
		var fee:int=b.offer_price(s,id)
		if s.flow.modern:
			description={
				"radio":"「旧磅房撤下来的，收不到台。」",
				"fan_a":"南楼客房撤下的。马达上刻着个「静」字。少了摆头轮。",
				"fan_b":"从南楼洗衣房收的。摆头轮还在。",
				"player":"原主换过音色板，随机器留了两张样片。",
				"tone":"海燕唱片机和旧港八音盒都装得上。板上印着「春城电声」。",
				"swing":"南风台扇的摆头轮。",
				"board":"船厂留下的接收板，雾港 R 88 用。",
				"speaker":"雾港 R 88 用，背面印着「春城电声」。",
				"plug":"雾港 R 88 用。四根铜针，红黑两色的线。"
			}.get(id,description)
		if s.flow.modern and id=="cloth" and not s.facilities.known.has("mill"): description="一小匹斜纹布。能裁布贴，也能配棉绳扎包装。"
		L.paragraph(p,description,493,313,566,275,22)
		if row[0] in D.MODELS and b.rack.size()>=B.RACK:
			_action(p,"工位满了，去收一台","desk/rack",692,648,359,true)
		elif row[0] in D.SLOTS and b.box.size()>=B.BOX:
			_action(p,"零件盒满了，去腾位置","desk/parts",692,648,359,true)
		else:
			if fee>s.day.cash: L.right(p,"差 %d G"%(fee-s.day.cash),759,648,300,56,22,T.RUST)
			else: _action(p,"买入　%d G"%fee,"desk_do/buy:"+id,789,648,262,true)
	elif tab=="parts":
		var here:bool=b.box.has(id)
		var part:Dictionary=b.box[id] if here else b.sold[id].part
		var offer:int=b.bid(part)
		var type:String="海燕唱片机、旧港八音盒通用" if part.slot=="tone" else {"fan":"南风台扇","radio":"手摇收音机","record":"海燕唱片机","box":"旧港八音盒"}[part.model]
		var state:="未检测" if not part.tested else ("断续" if part.broken else "平稳")
		_header(p,_part_name(part),type+"\n"+state+("" if here else "　·　已售给"+b.sold[id].buyer),"",_fitting(b,tab,id))
		if part.owner!="": L.label(p,"原属　"+B.CLIENTS[part.owner],493,360,500,60)
		if here and offer>0:
			var buyer:="旧港乐队" if part.slot=="tone" else "城南回收行"
			L.paragraph(p,"%s收，买回来得付 %d G。"%[buyer,offer+7],493,367,565,138,T.BODY,T.SOFT)
			_action(p,"卖出　%d G"%offer,"desk_do/part:"+id,753,651,305,true)
		elif not here:
			var price:=int(b.sold[id].price)+7
			if b.box.size()>=B.BOX: L.right(p,"零件盒满了",753,651,305,56,T.BODY,T.RUST)
			elif s.day.cash<price: L.right(p,"购回还差 %d G"%(price-s.day.cash),753,651,305,56,T.BODY,T.RUST)
			else: _action(p,"购回　%d G"%price,"desk_do/rebuy:"+id,753,651,305,true)
		elif part.owner=="":
			if p.arg.get_slice(":",3)=="release":
				L.paragraph(p,"这件换不到钱，交给回收行就拿不回来了。",505,455,525,108,T.BODY,T.RUST).add_theme_font_override("font",T.FONT)
				L.button(p,"留着","desk/parts:%d:%s"%[page,id],455,651,192).grab_focus()
				L.button(p,"确认回收","desk_do/recycle:"+id,753,651,305)
			else: L.button(p,"废件回收…","desk/parts:%d:%s:release"%[page,id],753,651,305)
	elif tab=="mail":
		var j:Dictionary=b.request(s.day.day) if id=="new" else b.jobs[id]
		var due:=Relative.when(j.due,s.day.day)
		var date_text:="想在 %s取件"%due if id=="new" else "约好 %s交还"%due
		if j.get("status","") in ["claim","rework"]: date_text="客人送回返修" if j.status=="rework" else "客人留了话"
		_header(p,B.CLIENTS[j.client],s.inv.info("turntable" if j.type=="clean" else "desk_fan").name+"　·　"+date_text)
		L.paragraph(p,"「"+Stock.source(j.reason if j.get("status")=="claim" else j.terms)+"」",493,313,566,213,22)
		if j.get("status")=="claim":
			if j.type!="sample" or j.seen.id==id: L.button(p,"接回返修","desk_do/rework:"+id,478,651,234)
			L.button(p,"赔付　50 G","desk_do/pay:"+id,791,651,257)
		else:
			var fee:int=0 if j.get("status")=="rework" else j.fee
			L.label(p,"工钱  %d G"%fee+("　　逾期减半" if fee>0 else ""),494,554,564,58,22,T.GOLD)
			if id=="new": _action(p,"收件","desk_do/accept",826,651,212,true)
			else: _action(p,"核对实物","desk/rack:0:"+id,826,651,212,true)

static func _header(p,title:String,sub:String,kind:="",cell:=-1) -> void:
	var beside:bool=not p.card.has_meta("desk_single") and (cell>=0 or not kind.is_empty())
	var x:=639 if beside and p.s.flow.modern else (622 if beside else 493)
	if beside: _object(p,kind,493,157,151 if p.s.flow.modern else 131,cell)
	L.label(p,title,x,159,1062-x,58,T.ITEM).add_theme_font_override("font",T.story())
	var origin:=L.paragraph(p,sub,x,222,1067-x,99 if "\n" in sub else 78,T.LINE_ITEM,T.SOFT)
	origin.add_theme_font_override("font",T.FONT)
	origin.add_theme_constant_override("line_spacing",1)

static func _antique(p,id:String,step:String)->void:
	var s=p.s
	var piece:Dictionary=s.bench.antique.goods[id]
	var kind:String=piece.kind
	var back:="desk/rack:0:"+id
	_header(p,s.inv.info(kind).name,"收来花了 %d G"%piece.cost,kind)
	var clue:String={
		"pocket_watch":"表冠转得动，走不走得准得再听听。",
		"plate_camera":"暗盒的扣子紧，别让里头见光。",
		"lamp_oil":"灯罩还在。捻子烧得只剩个头了。"
	}[kind]
	var material:String=s.inv.info(Antique.MATERIAL[kind]).name
	var use:="能摆上主柜，也能带出门照明。" if kind=="lamp_oil" else "修好摆上主柜，兴许有人来收。"
	if step not in ["repair","salvage"]:
		L.paragraph(p,clue+"\n翻新要一份"+material+"。"+use,493,319,557,254)
		L.button(p,"拆件",back+":salvage",490,651,230)
		_action(p,"翻新",back+":repair",787,651,257,true)
		return
	var split:=step=="salvage"
	var quote:=Antique.work(s,id,split)
	var note:=""
	if not quote: note=s.bench._closed_reason(s)
	elif split:
		var parts:String=s.inv.info(Antique.SPLIT[kind]).name
		note="能留下"+parts+"。拆完装不回去了。"
		if kind=="plate_camera": note+="暗盒里要是有底片，也会见光。"
	elif not quote.part: note="还缺"+material+"。备在背包里再来。"
	else:
		note="用背包里的%s（品质 %d）翻新。"%[material,quote.part.q]
		if kind=="plate_camera": note+="暗盒留到暗处再开。"
	var possible:bool=not quote.is_empty() and (split or not quote.part.is_empty())
	if possible and s.day.misses_opening(): note+="\n动工会错过开门。"
	L.paragraph(p,note,493,319,557,254)
	L.button(p,"先放着",back,490,651,230).grab_focus()
	if possible:
		p.card.set_meta("antique_work",quote)
		_action(p,"拆开" if split else "动手","desk_do/antique:"+id,787,651,257,true)

static func _strip_note(s,d:Dictionary) -> String:
	var usable:Array=s.bench.salvage_list(d)
	if usable.is_empty(): return "拆完就装不回去了。这台连一件能用的散料都没有。"
	var parts:=PackedStringArray()
	for k in usable: parts.append(s.inv.info(k).name)
	var use:=""
	if "wire" in usable and "coil" in usable: use="铜线和线圈能在电子装配台做成电子零件。"
	elif "coil" in usable: use="线圈能用来装冷藏柜。"
	elif "wire" in usable: use="铜线能用来装供能机。"
	elif "screw" in usable: use="螺丝能用来装储物柜。"
	return "连机带零件一起拆，拆完就装不回去了。\n能收回　"+"、".join(parts)+"\n"+use

static func _face(model:String)->String:
	return {"radio":"R 88　FM 88–108 MHz","fan":"低档　/　高档",
		"record":"《白帆》　《旧港纪念》","box":"序曲　/　全曲"}[model]

# 试机只记实际听到的那一档。部件名及读数必须来自这次装配后碰过的触点。
static func _machine_note(d:Dictionary) -> String:
	var lines:=PackedStringArray()
	if not D.saleable(d):
		# 检修中只描述拆到哪一步。真正开机受阻时，手作台会指出还没合好的地方。
		if d.model=="fan" and not d.parts.has("grill"): lines.append("扇叶还露着。")
		elif not d.parts.has("cover"): lines.append("背盖已取下。")
		elif not d.parts.has("screw"): lines.append("背盖缺一颗螺钉。")
		elif d.turn>=.01: lines.append("背盖螺钉松了。")
	else:
		for mode in 2:
			var result:String=d.tests.get(str(mode),"")
			if result=="": continue
			var label:String=D.MODES[d.model][mode]
			if d.model=="radio" and mode==1: label="%.1f MHz"%(d.freq*.1)
			lines.append(result if result.begins_with(label) else label+"　"+result)
	var reading:=""
	for slot in d.probed:
		if not d.parts.has(slot) or not d.parts[slot].tested: continue
		reading=D.label(d.model,slot)+"　"+str(d.probed[slot])
		if d.probed[slot]=="断续": break
	if reading!="": lines.insert(0,"测试笔　"+reading)
	return _face(d.model) if lines.is_empty() else "\n".join(lines)

static func _machine(p,d:Dictionary,confirm:String) -> void:
	var s=p.s
	var b=s.bench
	var id:String=d.id
	var tag:String=Stock.source(d.origin) if d.owner=="" else B.CLIENTS[d.owner]+" 寄存"
	var product:String=s.inv.info(D.actual_kind(d)).name
	var theatre:bool=id==s.neighbours.theatre.uid
	var show_quality:bool=not s.flow.modern or p.card.has_meta("desk_single") or not _tag(b,d).begins_with("品质")
	_header(p,product,"品质 %d　%s"%[d.q,tag] if show_quality else tag,D.actual_kind(d))
	if confirm=="strip" and d.owner=="" and not theatre:
		var blocked:String=b.strip_block(s,id)
		var terms:=blocked if blocked!="" else _strip_note(s,d)
		if blocked=="" and work_time(s,d)!="": terms+="\n"+work_time(s,d)
		L.paragraph(p,terms,493,315,573,265,22,T.RUST)
		L.button(p,"返回","desk/rack:0:"+id,495,649,179).grab_focus()
		if blocked=="": L.button(p,"确认拆料","desk_do/strip:"+id,791,649,244)
		elif d.tray and s.level==2: _action(p,"整理托盘","hands/"+id,791,649,244,true)
		return
	var note:=""
	if d.owner!="":
		var job:Dictionary=b.jobs[id]
		note=Stock.source(job.terms)+"\n"+("返工免收工钱" if job.status=="rework" else "%s到期　工钱 %d G"%[Relative.when(job.due,s.day.day),int(job.fee) if s.day.day<=job.due else int(job.fee)/2])
	else:
		if theatre:
			var t=s.neighbours.theatre
			if t.aligned: note="换幕销归位了。"+("给老纪背回去听听。" if d.tests else "再听一面。")
			elif t.studied: note="节目单上，老杜写着「第四圈，落幕。」"
			elif t.heard: note="第四圈，咔哒。背盖里面夹着纸。"
			else: note="银桥戏院左侧台那一台。老纪说，转起来有点响。"
			if t.background: note+="\n唱片还转着。"
		elif s.flow.modern:
			note=_machine_note(d)
		elif d.model=="fan":
			var j:Dictionary=b.fan_order(s.day.day)
			note=B.CLIENTS[j.client]+"　「"+str(j.terms)+"」"
			if j.type=="sample":
				if b.sample.is_empty(): note+="\n尚未试机"
				elif b.sample.id==id: note+="\n掌柜试过这台。"
				else: note+="\n掌柜试过的是另一台。"
		elif d.model=="box": note="旧港乐队要一只弹得完整的琴匣。"
		else: note=s.inv.info(d.kind).description
	if d.tray.size() and "托盘" not in note: note+="\n托盘还有 %d 件"%d.tray.size()
	L.paragraph(p,note,493,326,572,179,T.BODY)
	if d.owner!="":
		L.button(p,"交还","desk_do/deliver:"+id,514,516,193)
	else:
		var ready:bool=D.saleable(d) and D.state(d).runs
		if not s.flow.modern or ready or d.model=="radio" and D.saleable(d):
			var carry:bool=theatre and s.inv.room_for("turntable","bag")==""
			L.button(p,"装进背包" if carry else "收起整机","desk_do/pack:"+id,480,504,184)
			if theatre: p.card.set_meta("carry_theatre",carry)
		if not theatre and (not s.flow.modern or b.strip_block(s,id)==""):
			L.button(p,"拆料…","desk/rack:0:"+id+":strip",669,504,155)
		var show_display:bool=D.tuned(d) or d.model=="fan" and ready and d.tests.has("1")
		if d.model in ["fan","radio"] and (not s.flow.modern or show_display):
			L.button(p,"陈列试机" if d.model=="fan" else ("停播" if b.playing==id else "柜台播放"),"desk_do/display:"+id,841,504,183)
		var price:int=b.quote(s,d)
		if not s.flow.modern and price>0:
			var verb:="交货" if d.model=="fan" else "卖出"
			L.button(p,verb+"　%d G"%price,"desk_do/sell:"+id,786,563,254)
	var time:=work_time(s,d)
	if s.level==2:
		L.label(p,time,495,651,273,54,21,T.RUST if "错过" in time else T.SOFT)
		_action(p,"移到灯下","hands/"+id,788,651,257,true)
	else: L.label(p,"二楼工坊可拆检",583,651,450,54,23,T.SOFT)

static func work_time(s,d:Dictionary)->String:
	if s.flow.modern: return ""
	if not s.bench.available(s): return "只能检视"
	if d.work: return "接着做不另花时间"
	if not s.flow.modern and s.day.hour>=18: return "明早可开工"
	if s.day.misses_opening(): return "开工将错过营业"
	if s.day.hour_after_work()==s.day.hour: return preload("res://ui/bench.gd").work_time(s.day)
	return "动工至 %02d:00"%s.day.hour_after_work()

static func _receipt(s,received:Array) -> String:
	var groups:={}
	for uid in received:
		var item:Dictionary=s.inv.items[uid]
		var place:String=s.inv.bin_name(item.loc) if s.inv.is_bin(item.loc) else {"shelf":"主陈列柜" if s.flow.modern else "货架","store":"仓库","bag":"背包"}[item.loc]
		if not groups.has(place): groups[place]=[]
		groups[place].append(s.inv.info(item.kind).name)
	var lines:=PackedStringArray()
	for place in groups: lines.append("、".join(groups[place])+"放进了"+place)
	return "，".join(lines)+"。"

static func commit(game,param:String) -> void:
	var s=game.s
	var b=s.bench
	var op:=param.get_slice(":",0)
	var id:=param.get_slice(":",1)
	var err:=""
	var page:="rack"
	var received:=[]
	var cash:int=s.day.cash
	if game.paused or game.focus_lost: return
	var theatre:bool=id!="" and id==s.neighbours.theatre.uid
	if theatre and (not s.neighbours.theatre.at_bench(s) or game.world.stair or game.world.nearby()!="handbench"): return
	if op=="radio_test":
		RadioDeal.commit(game,param)
		return
	if op=="buy" and id=="radio" and s.flow.modern: return
	if s.flow.modern and op in ["accept","rework","sell"]: return
	if op=="sort":
		preload("res://ui/sort_goods.gd").commit(game,param)
		return
	match op:
		"antique":
			var p=game.panel
			if not Access.offered(p,"desk_do/"+param) or p.arg.get_slice(":",2)!=id: return
			var offer:Dictionary=p.card.get_meta("antique_work",{})
			if offer.get("id","")!=id: return
			err=Antique.restore_piece(s,offer,received)
		"practice":
			if game.panel.arg=="practice" and s.skills.can_rehearse(s) and Access.offered(game.panel,"desk_do/practice"):
				game.show_page("lock","practice")
			return
		"accept": err=b.accept(s)
		"make":
			if not SmallGoods.offered(game.panel,param): return
			var fine:=param.get_slice(":",2)=="fine"
			err=SmallGoods.finish(game.panel,param,received)
			page=SmallGoods.view(id,fine)
		"buy": err=b.buy(s,id,received)
		"receive": err=b.receive(s,id)
		"sell": err=b.sell(s,id)
		"pack":
			var carry:bool=theatre and game.panel.card.get_meta("carry_theatre",false)
			if carry and s.inv.room_for("turntable","bag")!="":
				game.toast("背包装不下了，海燕还在工位上。")
				game.show_page("desk","rack:0:"+id)
				return
			err=b.pack(s,id)
			if carry and not err and s.inv.items[id].loc!="bag": s.inv.move(id,"bag")
		"strip":
			if game.panel.arg!="rack:0:"+id+":strip": return
			err=b.strip(s,id,received)
		"display":
			err=b.display(s,id)
			page="rack:0:"+id
		"deliver": err=b.deliver(s,id)
		"pay","rework": err=b.resolve(s,id,op)
		"part","rebuy":
			err=b.part_deal(s,id,op=="rebuy")
			# 卖出和购回会改变盒中顺序。留在同一个原件上，回执也要换成这笔钱。
			page="parts:0:"+id if s.flow.modern else "parts"
		"recycle":
			if game.panel.arg.get_slice(":",2)!=id or game.panel.arg.get_slice(":",3)!="release": return
			err=b.recycle(s,id)
			page="parts"
		_: return
	if err!="":
		if op=="make":
			var table=game.panel.card.get_node("BenchPicks")
			table.reopen(page)
		game.toast(Stock.source(err))
		return
	if op in ["accept","receive","buy"] and not b.rack.is_empty(): page="rack:0:"+str(b.rack.keys().back())
	if op=="buy" and B.OFFERS[id][0] not in D.MODELS:
		page="stock"
		if B.OFFERS[id][0] in D.SLOTS: game.toast(b.offer_name(s,id)+"放进了零件盒。")
	if op=="receive" and b.box.has(id): page="parts:0:"+id
	if op=="pack": received.append(id)
	if op=="make" and received:
		var made:Dictionary=s.inv.items[received[0]]
		game.toast("%s做好了，品质 %d，已装进背包。"%[s.inv.info(made.kind).name,made.q])
	elif received: game.toast(_receipt(s,received))
	elif s.flow.modern and op=="part": game.toast("%s卖了 %d G。"%[_part_name(b.sold[id].part),s.day.cash-cash])
	elif s.flow.modern and op=="rebuy": game.toast("花了 %d G，%s放回了盒里。"%[cash-s.day.cash,_part_name(b.box[id])])
	elif s.flow.modern and op=="recycle": game.toast("废件交给回收行了。")
	elif op=="strip": game.toast("机器拆完了，没留下能用的散料。")
	s.changed()
	game._sync()
	game.audio.cue("coin" if op in ["buy","part","sell","deliver","rebuy","pay"] else "insert")
	if s.flow.modern and not Access.desk(s,page): page="rack"
	game.show_page("desk",page)
	game.checkpoint()
