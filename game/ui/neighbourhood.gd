extends RefCounted
## A common counter book; the instruments themselves own their pointer gestures.
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const Lens=preload("res://shop/window_optics.gd")
const WORK:=["foley","vitrine","parcel"]
const TABS:={"foley":"末班船","vitrine":"鲸与船","theatre":"第四圈","street":"街坊的新点子","parcel":"离港的包裹","case":"玻璃上的倒影","stock":"旧街摊"}
const Case=preload("res://shop/casebook.gd")
const Stock=preload("res://core/stock_text.gd")
const Desk=preload("res://shop/neighbourhood.gd")

static func render(p)->void:
	var s=p.s
	var n=s.neighbours
	if p.page=="listening":
		_listening(p)
		return
	var tab:String=p.arg.get_slice(":",0)
	if tab not in TABS: tab="foley"
	L.open(p,"街坊委托",1080,742,1320,780)
	L.right(p,"第 %d 日     %d G"%[s.day.day,s.day.cash],607,22,339,52,23,T.GOLD)
	p._line(93)
	var i:=0
	for key in TABS:
		var b:=L.button(p,"  "+TABS[key],"keep/"+key,37,121+i*82,257,false,64)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		L.mark(b,key==tab,true)
		i+=1
	var arg:String=p.arg.get_slice(":",1) if ":" in p.arg else ""
	match tab:
		"theatre": _theatre(p)
		"street": _street(p)
		"stock": _stock(p,int(arg))
		"case": _case(p,arg)
		_:
			var title:String=TABS[tab]
			var body:=""
			var cue:=""
			var button:=""
			var accepted:bool=n.is_taken(s,tab)
			match tab:
				"foley":
					title="小满   /   末班船"
					body="「老板，能不能帮我录一趟末班船？」\n「那条船八年前就拆了。」\n「我知道。我要它回来的时候。」"
					cue="录满四秒，至少四种声源。酬金 160 G。"
					if s.foley.delivered:
						body="「爹说，那班船开过防波堤的时候，总要慢一慢。」\n小满在带盒背面写下了你的名字。"
						cue="夜探轮渡餐厅，找靠窗的老梁。" if n.father_ready(s) else "第 %d 日，去轮渡餐厅。"%(s.foley.delivered+3)
					button="打开拟音台"
				"vitrine":
					title="电车售票员   /   鲸与船"
					body="「儿子从街上看见一头鲸。我在车上，看见一条船。」"
					cue="两幅剪影都要吻合。酬金 180 G。" if not s.display.delivered else "设计费已收。售出陈设会改变投影。"
					button="布置橱窗"
				"parcel":
					title="离港的包裹   /   "+s.parcel.status(s)
					body="「吃的放在上面，船票压在下面。那张合影……等他走远了再看。」"
					if s.parcel.count: body="旧码头的人把你的地址写在了包装纸上。\n来信里，又夹着一份新托付。"
					cue="寄出两夜后收信。"
					button="打开打包台"
			var row:Array=Desk.JOBS[tab]
			L.label(p,title,346,119,694,54,25,T.GOLD)
			L.paragraph(p,body,346,213,670,216,23)
			if not accepted:
				cue="第 %d 日起可接单。"%row[0]
				if s.day.day>=row[0]: L.button(p,"回信接下","agree/"+tab,354,616,271,true)
			if accepted or tab!="parcel":
				L.button(p,button,"studio/"+tab,705,616,303,true)
			L.paragraph(p,cue,346,454,657,105,21,T.SOFT)

static func _stock(p,page:int)->void:
	var s=p.s
	page=clampi(page,0,2)
	var rows:Array=Desk.STOCK.keys()
	for j in mini(5,rows.size()-page*5):
		var k:String=rows[page*5+j]
		var y:=120+93*j
		L.icon(p,k,341,y+4,58)
		L.label(p,s.inv.info(k).name,418,y+7,361,54,21)
		var sold:bool=s.neighbours.stock_day.get(k)==s.day.day
		L.button(p,"今日售罄" if sold else "买入  %d G"%Desk.STOCK[k],"stall/"+k,803,y,204,false,62,21).disabled=sold
	L.label(p,"每日每样一件   %d / 3"%(page+1),339,605,355,58,20,T.SOFT)
	if page>0: L.button(p,"上一页","keep/stock:"+str(page-1),706,607,139)
	if page<2: L.button(p,"下一页","keep/stock:"+str(page+1),859,607,150)

static func _street(p)->void:
	var n=p.s.neighbours
	var current:Array=n.projects(p.s)
	var i:=0
	for k in Desk.PROJECTS:
		var desc:Array=Desk.PROJECTS[k]
		var y:=105+122*i
		var state:="试摆" if k in current else "未摆放"
		if k=="rain" and k in current: state="等雨" if p.s.weather_name() not in ["雨天","暴雨"] else "接雨中"
		if n.spread.has(k): state+="  ·  流行 %d 天"%n.spread[k]
		L.label(p,desc[0],342,y,308,48,23,T.GOLD if k in current or n.spread.has(k) else T.PAPER)
		L.right(p,state,628,y,392,48,20,T.SOFT)
		L.paragraph(p,desc[2] if n.spread.has(k) else desc[1],342,y+48,676,78,19)
		i+=1
	if n.catch_day:
		L.button(p,"取一份雨水","take_rain",337,625,278,true)
	else:
		L.label(p,"开门展示，次日传开。",336,623,402,60,19,T.SOFT)
	L.button(p,"去摆放","studio/vitrine",773,626,236,true)

static func _theatre(p)->void:
	var s=p.s
	var t=s.neighbours.theatre
	var id:String=t.uid
	L.label(p,"银桥戏院   /   海燕双轨唱机",342,115,659,59,25,T.GOLD)
	if id=="":
		L.icon(p,"turntable",386,205,192)
		L.paragraph(p,"旧货行里来了一台双轨唱机。\n\n舞厅只收没有杂音的。可纸袋里还有一张名片……",607,192,411,345,21)
		L.button(p,"收下唱机   −33 G","theatre/buy",587,601,395,true)
		return
	if t.buyer!="":
		L.paragraph(p,t.buyer+"领走了唱机。\n"+("换幕声留在拟音带里。" if s.foley.archive_click else "柜台上留下一圈浅浅的灰。"),344,219,667,250)
		return
	if not s.bench.rack.has(id):
		L.paragraph(p,"装箱的唱机要放回手作台才能试音。",345,233,674,156)
		L.button(p,"放回工位","theatre/receive",672,617,331,true)
		return
	var d:Dictionary=s.bench.rack[id]
	var note:="在二楼试音。听到第四圈再决定要不要修。"
	if t.heard: note="每转四圈响一下。先录下来，还是打开背盖，看一眼节目单？"
	if t.studied: note="杜师傅的笔记　「第四圈，落幕。听不见它，我就不知道什么时候把灯打开。」"
	if t.aligned: note="机械声已经消失。合好机身，再给舞厅试一次。"
	if s.foley.archive_click: note+="\n换幕声已存到拟音台。"
	L.paragraph(p,note,343,190,667,199,22)
	var ok:bool=t.playable(s)
	if ok:
		L.button(p,"停止店内播放" if t.background else "留店播放","theatre/music",346,416,294)
		if t.heard and not s.foley.archive_click and not t.aligned: L.button(p,"录下换幕声","theatre/record",674,416,327)
	if t.heard and not d.parts.has("cover"):
		L.button(p,"查看节目单","theatre/study",340,493,290)
		if not t.aligned: L.button(p,"校正换幕销…","keep/confirm",674,493,321)
	if p.arg=="theatre:confirm":
		L.label(p,"将永久消除换幕声",344,579,365,66,22,T.RUST)
		L.button(p,"确认校正","theatre/align",732,577,258,true)
		return
	if ok and t.studied and not t.aligned: L.button(p,"卖给杜师傅  +168 G","theatre/collector",342,514,408,true)
	if ok and t.aligned and not d.tests.is_empty(): L.button(p,"售予舞厅  +96 G","theatre/dance",342,514,408,true)
	L.label(p,"二楼手作台" if s.level!=2 else "拆开背盖可查来历" if not t.studied and not t.aligned else "",341,622,391,64,19,T.SOFT)
	L.button(p,"检视唱机","theatre/inspect",752,625,252,true)

static func _listening(p)->void:
	p._card("轮渡餐厅   /   靠窗的桌子",895 if not p.large_type else 1090,494)
	p._line(86)
	var width:=int(p.card.size.x)-102
	p._paragraph("老梁用两只手捂着耳机。\n「听，这儿。这个弯儿拐过去，就能看见家里的灯了。」",50,120,width,230,T.px(24))
	p._btn("再听一遍","replay",53,381,290,true)
	p._btn("让他再听会儿","back",width-255,381,300)
	p.s.foley.play(p.card)

static func _case(p,arg:String)->void:
	var s=p.s
	var c=s.neighbours.casebook
	if c.plate.is_empty():
		L.label(p,"未洗出的相片",343,121,668,65,25,T.GOLD)
		L.paragraph(p,"「店开门的时候，我能在街角拍张照吗？」\n\n有人总来拍旧物。试试把红鸟挂在手表上方，留着它们开一次门。",343,220,661,296)
		L.button(p,"布置橱窗","studio/vitrine",708,623,303,true)
		return
	var photo:Dictionary=c.plate
	var canvas:=Node2D.new()
	p.card.add_child(canvas)
	canvas.position=Vector2(L.col(p,345),122)
	canvas.draw.connect(_photo.bind(canvas,photo))
	L.paragraph(p,"第 %d 日\n%s\n%s"%[int(photo.date),s.inv.info(photo.kind).name,photo.witness],790,138,238,170,21,T.GOLD)
	if c.finished:
		L.paragraph(p,"「你还留着这张照片。谢谢。」",350,405,638,152)
		return
	if not c.active:
		L.paragraph(p,"拍立得的角已经翘了。等照片的主人回来。",342,423,651,125)
		if c.ready(s): L.button(p,"接下寻物","agree/case",708,600,295,true)
		return
	for i in 3:
		var title:String=["听证词","翻到背面","查去向"][i]
		L.mark(L.button(p,title,"clue/"+str(i),343+i*221,354,198),bool(c.evidence&(1<<i)))
	L.paragraph(p,Stock.source(c.clues(s)[int(arg)] if arg!="" else c.dialogue(s)[3]),348,431,655,113,20)
	if c.evidence!=7: return
	# Prefer similar stock, then use objects from the original window. Two
	# indistinguishable traces would force the player to guess, so omit ties.
	var options:Array=[photo.uid]
	var marks:=[Case.mark(photo.uid)]
	for item in s.inv.owned():
		if options.size()>=3: break
		if item.kind!=photo.kind or Case.mark(item.id) in marks: continue
		options.append(item.id)
		marks.append(Case.mark(item.id))
	for id in photo.scene:
		if options.size()>=3: break
		if Case.mark(id) in marks: continue
		options.append(id)
		marks.append(Case.mark(id))
	options.sort()
	var price:=int(c.sale.get("cost",0))
	var fee:="核实原件  +120 G"
	if not c.sale.is_empty(): fee+="    赎回 −%d G"%price
	elif not s.inv.items.has(photo.uid) and not s.bench.rack.has(photo.uid): fee="仅有线索  +35 G"
	L.label(p,fee,346,546,669,51,20,T.GOLD)
	for i in options.size():
		var ref:String=options[i]
		var prop:Dictionary=photo.scene.get(ref,s.inv.items.get(ref,{}))
		var mark:=Case.mark(ref)
		var kind:String=s.inv.info(prop.kind).name
		L.label(p,kind,355+i*225,608,211,38,18,T.SOFT)
		var choice:=L.button(p,mark,"solve/"+ref,343+i*225,649,216,false,58,20)
		choice.accessibility_name=kind+"　"+mark

static func _photo(c:Node2D,photo:Dictionary)->void:
	c.rotation=-.025
	c.draw_rect(Rect2(-6,-5,413,217),Color("bfb59f"))
	c.draw_rect(Rect2(1,1,399,192),Color("483d32"))
	var rows:Array=photo.scene.values()
	rows.sort_custom(func(a,b):return a.z>b.z)
	for prop in rows:
		var center:=Vector2(48+prop.x*3.02,41+prop.y*1.12)
		var side:float=88.-prop.z*.28
		var shade:=1.-absf(prop.x-photo.light)*.004
		Icons.draw_item(c,prop.kind,Rect2(center-Vector2.ONE*side*.5,Vector2.ONE*side),Color(shade,shade*.9,shade*.75),false,roundi(prop.rot/90.))
		if prop.kind=="watch" and photo.bird: Icons.bird(c,center,-side*.004)
	for i in 32:
		c.draw_line(Vector2(3,5+i*5.8),Vector2(398,5+i*5.8),Color("271f1412"))

static func back(g)->bool:
	var p=g.panel
	if p.page in WORK:
		g.s.changed()
		g.show_page("neighbours",p.page)
	elif p.page=="listening":
		p.clear()
	elif p.page=="neighbours":
		if p.arg=="theatre:confirm": g.show_page("neighbours","theatre")
		else: g.show_page(p.get_meta("neighbour_origin","counter_stock"))
	else: return false
	g.checkpoint()
	return true

static func act(g,op:String,param:String)->bool:
	var p=g.panel
	var s=g.s
	var n=s.neighbours
	if op=="keepsave" and p.page in WORK:
		s.changed()
		g.checkpoint()
		return true
	if op=="replay" and p.page=="listening":
		s.foley.play(p.card)
		return true
	if op=="keep_accept":
		var guest:Dictionary=s.trade.current()
		if p.page!="more" or not s.trade.serving or not guest.has("keepsake"): return true
		n.accept(s,guest.keepsake)
		s.trade.dismiss(s.day)
		g._next_guest()
		p.clear()
		g._sync()
		if not s.flow.report.is_empty(): g.show_page("report")
		g.toast("收市后在柜台或手机查看街坊委托。")
		g.checkpoint()
		return true
	if op=="neighbours":
		if p.page not in ["counter_stock","management","mobile"] or s.day.shop=="open" or s.away() or s.flow.stage!="trading": return true
		p.set_meta("neighbour_origin",p.page)
		g.show_page("neighbours")
		return true
	if p.page!="neighbours" or s.day.shop=="open" or s.away() or s.flow.stage!="trading": return false
	var to:String=p.arg
	var reply:=""
	var t=n.theatre
	match op:
		"keep":
			to="theatre:confirm" if param=="confirm" else param
		"studio":
			if param in WORK and (param!="parcel" or s.parcel.accepted): g.show_page(param)
			return true
		"agree":
			if param=="case":
				if not n.casebook.ready(s): return true
			elif not Desk.JOBS.has(param) or s.day.day<Desk.JOBS[param][0]: return true
			n.accept(s,param)
			to=param
		"stall":
			if not to.begins_with("stock"): return true
			reply=n.buy(s,param)
		"take_rain":
			if n.catch_day==0: return true
			if s.inv.add("raw","bag",54,"檐下 · 第 %d 日"%n.catch_day)!="":
				n.catch_day=0
				reply="收起一份原水。"
			else: reply="背包放不下，水还留在檐下。"
		"clue":
			if not n.casebook.active or param not in ["0","1","2"]: return true
			n.casebook.evidence |= 1<<int(param)
			to="case:"+param
		"solve":
			reply=n.casebook.resolve(s,param)
		"theatre":
			if not to.begins_with("theatre"): return true
			to="theatre"
			match param:
				"buy": reply=t.acquire(s)
				"receive": reply=s.bench.receive(s,t.uid)
				"music":
					if t.playable(s): t.background=not t.background
				"record": reply=t.record(s)
				"study": reply=t.study(s)
				"align":
					if p.arg!="theatre:confirm": return true
					reply=t.align_cue(s)
				"collector","dance": reply=t.sell(s,param=="collector")
				"inspect":
					if s.level!=2: reply="先到二楼手作台。"
					elif s.bench.rack.has(t.uid):
						p.set_meta("theatre_return",true)
						g.show_page("hands",t.uid)
						return true
				_: return true
		_: return false
	s.changed()
	g.show_page("neighbours",to)
	if reply!="": g.toast(reply)
	if op!="keep": g.checkpoint()
	return true
