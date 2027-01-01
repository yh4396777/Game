extends RefCounted
## A common counter book; the instruments themselves own their pointer gestures.
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")
const Trace=preload("res://ui/trace_desk.gd")
const WORK:=["foley","vitrine","parcel"]
const TABS:={"foley":"末班船","vitrine":"鲸与船","theatre":"第四圈","street":"街坊的新点子","parcel":"离港的包裹","case":"玻璃上的倒影"}
const Desk=preload("res://shop/neighbourhood.gd")

static func render(p)->void:
	var s=p.s
	var n=s.neighbours
	if p.page=="listening":
		_listening(p)
		return
	if p.arg in ["old_barrow","eaves_jug"]:
		if n.at_cart(s) if p.arg=="old_barrow" else n.at_jug(s): preload("res://ui/old_stall.gd").new().setup(p)
		else: p.clear()
		return
	var tabs:Array=n.visible_jobs(s)
	var tab:String=p.arg.get_slice(":",0)
	if tabs.is_empty():
		p.clear()
		return
	if tab not in tabs:
		tab=tabs.front()
		p.arg=tab
	if tab=="case":
		p.arg="case"
		Trace.new().setup(p)
		return
	L.open(p,"街坊委托",1080,742,1320,780)
	p._line(93)
	var i:=0
	for key in tabs:
		var heading:String="银桥戏院" if key=="theatre" and not n.theatre.heard else TABS[key]
		var b:=L.button(p,"  "+heading,"keep/"+key,37,121+i*82,257,false,64)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		L.mark(b,key==tab,true)
		i+=1
	match tab:
		"theatre": _theatre(p)
		"street": _street(p)
		_:
			var row:Dictionary=Desk.JOBS[tab]
			var title:String=n.sender(tab)
			var body:String=row.more
			var cue:=""
			var button:=""
			var accepted:bool=n.is_taken(s,tab)
			match tab:
				"foley":
					body="小满想把渡船靠岸的声音录给父亲。\n她借来了录音机。卷闸门听着像跳板，别的声音也能用店里的东西试。"
					cue="录满四秒，至少四种声源。\n酬金 %d G，缺的道具每样租 %d G。"%[s.foley.FEE,s.foley.RENT]
					if s.foley.delivered:
						body="小满收下了带子。\n「靠岸那一下，我差点跑出去接船。」"
						cue=n.family_news(s)
					button="打开拟音台"
				"vitrine":
					body="售票员留下两张画。想让橱窗里的旧货投出两道影子，从街边看像鲸，从电车上看像船。"
					cue="两幅各达 %d%%，酬金 %d G。\n陈列的货仍可出售，卖掉后影子会变。"%[s.display.GOAL,s.display.FEE] if not s.display.delivered else "设计费已收。售出陈设会改变投影。"
					button="布置橱窗"
				"parcel":
					var parcel=s.parcel
					var job:Dictionary=parcel.current()
					title=job.from+"　·　"+job.title
					body=job.brief
					cue="预计两天送到，签收后收款 %d G。"%job.price
					button="打开打包台"
					if parcel.due:
						body=parcel.status(s)+"。"
						cue="签收后收款 %d G。"%job.price
						button=""
					elif parcel.unread:
						body="包裹已签收。"+job.from+"捎来了回信。"
						cue="已收 %d G。"%job.price
						button="读回信"
					elif parcel.offered:
						body=parcel.introduction()
						cue=parcel.materials(s)
						button="看托寄要求"
			L.label(p,title,346,119,694,54,25,T.GOLD)
			var top:=182 if p.large_type else 213
			var terms:=480 if p.large_type else 454
			L.paragraph(p,body,346,top,670,terms-top-12,23)
			if n.can_accept(s,tab):
				L.button(p,"回信接下","agree/"+tab,354 if n.can_use(s,tab) else 705,616,303,true)
			if button!="" and n.can_use(s,tab):
				L.entry(p,button,"studio/"+tab,705,616,303,accepted)
			L.paragraph(p,cue,346,terms,657,117,21,T.SOFT)

static func _street(p)->void:
	var n=p.s.neighbours
	var current:Array=n.projects(p.s)
	var i:=0
	for k in Desk.PROJECTS:
		if k not in current and k not in n.flags and k not in n.spread: continue
		var desc:Array=Desk.PROJECTS[k]
		var y:=105+122*i
		var state:="窗里摆着" if k in current else "撤下了"
		if k=="rain" and k in current: state="等雨" if p.s.weather_name() not in ["雨天","暴雨"] else "接雨中"
		var message:String=desc[2] if n.spread.has(k) else ("有人照着画了一张。" if n.flags.has(k) else desc[1])
		L.label(p,desc[0],342,y,308,48,T.ITEM,T.GOLD)
		L.right(p,state,655,y,365,48,T.LINE_ITEM,T.SOFT)
		L.paragraph(p,message,342,y+48,676,78,T.BODY)
		i+=1
	if n.catch_day: L.label(p,"门边的壶里有水了。",342,113+i*122,602,60,T.BODY,T.SOFT)
	L.focus_close(p,"收起")

static func _theatre(p)->void:
	var s=p.s
	var t=s.neighbours.theatre
	var line:="小满捎了张名片。老纪收了银桥戏院的海燕，推车就停在门外。"
	if t.buyer:
		line=t.buyer+"领走了海燕。"
	elif t.uid:
		if t.aligned: line="换幕销归位了。老纪让我试好再背到他摊上，说有熟人收唱机。"
		elif t.studied: line="节目单落款是老杜。\n「第四圈，落幕。别磨掉那声响。」"
		elif t.heard: line="唱片每转四圈，就咔哒一声。"
		else: line="银桥戏院左侧台的海燕。得搬上二楼，听听哪儿在响。"
	if s.foley.archive_click: line+="\n换幕声录在拟音带上。"
	L.icon(p,"turntable",383,195,211)
	L.label(p,"银桥戏院",632,184,390,62,T.ITEM,T.GOLD)
	L.paragraph(p,line,632,269,372,333,T.BODY)
	L.focus_close(p,"收起")

static func _listening(p)->void:
	var s=p.s
	match p.arg:
		"message":
			var line:="我是食堂的小满。您从南堤来？我爹老梁在那边开车，您见过他吗？"
			if s.trade.clues.has("met:foley"): line="雷老板，我爹好几天没回了。南堤见着他没？"
			p._conversation("小满",line,[["back","等我想想。"],["family/message","见着了。他平安。"]])
		"supper":
			p._conversation("小满","那天您捎完信，我就多摆了双筷子。爹登记好了。您也坐下吃口热的吧。",
				[["back","我手头还有点事。"],["family/supper","好，陪你们吃一顿。"]])
		"message:reply":
			p._conversation("小满","我就知道。他总得把人送齐了才肯走。",[["back","这下放心了吧。"]])
		"supper:reply":
			p._conversation("老梁","往后那份饭，我自己来领。",[["back","趁热吃。"]])
		"":
			p._conversation("老梁","听，拐过这个弯儿，就能看见家里的灯了。",[["replay","再听一遍。"],["back","您慢慢听。"]])
			s.foley.play(p.card)

static func back(g)->bool:
	var p=g.panel
	if p.page in WORK:
		g.s.changed()
		g.show_page("neighbours",p.page)
	elif p.page=="listening":
		# 先把口信听完，再让小满离开窗边，重算餐桌的下一次交互。
		var answered:bool=p.arg.ends_with(":reply")
		p.clear()
		if answered: g._sync()
	elif p.page=="neighbours":
		if p.arg=="case" and p.has_meta("trace_from"):
			var prior:String=p.get_meta("trace_from")
			p.remove_meta("trace_from")
			if prior.get_slice(":",0) in g.s.neighbours.visible_jobs(g.s) and prior!="case": g.show_page("neighbours",prior)
			else: g.show_page("counter_stock")
		elif p.arg in ["old_barrow","eaves_jug"]:
			p.clear()
			g._sync()
		else: g.show_page("counter_stock")
	else: return false
	g.checkpoint()
	return true

static func sound_trial(g,visit:bool)->void:
	var s=g.s
	if not visit and (g.grip.committing!="shutter_pull" or g.world.nearby()!="shutter_pull" or s.day.shop=="open"): return
	if not s.neighbours.try_sound(s): return
	g.world.closeup.test_shutter(not visit)
	var sound=preload("res://world/foley_audio.gd").new()
	g.add_child(sound)
	sound.disposable=true
	sound.start([s.foley.hit(s,4,0,78)])
	if visit: g.show_page("more")
	else:
		s.changed()
		g._sync()
		if g.panel.captions: g.toast("卷闸砸在门框上，哐当一响。")
	g.checkpoint()

static func act(g,op:String,param:String)->bool:
	var p=g.panel
	var s=g.s
	var n=s.neighbours
	if op=="keepsave" and p.page in WORK:
		s.changed()
		g.checkpoint()
		return true
	if op in ["family","replay"] and (g.paused or g.focus_lost or not p.visible or p.page!="listening"): return true
	if op=="family":
		if param!=p.arg or param not in ["message","supper"] or param!=n.table(s): return true
		if not s.harbor.trail.People.can_talk(s): return true
		if not s.away() or s.harbor.area!="ferry" or not s.harbor._close(s,794): return true
		var result:String=s.market.family_visit(s,param)
		if result!="": g.toast(result); return true
		if param=="message": s.trade.clues.family_message=s.day.day
		# 捎信与同桌各结算一次。听完回话，仍须亲自再找老梁听带子。
		s.changed()
		g.show_page("listening",param+":reply")
		g.checkpoint()
		return true
	if op=="replay" and p.page=="listening" and p.arg=="" and n.father_ready(s):
		s.foley.play(p.card)
		return true
	if op=="try_shutter":
		var visit:bool=p.page=="more" and p._responses and s.trade.serving
		if visit: sound_trial(g,true)
		return true
	if op=="keep_accept" or op=="dismiss" and s.trade.current().has("keepsake"):
		var guest:Dictionary=s.trade.current()
		if p.page not in ["dialog","more"] or not p._responses or not s.trade.serving or not guest.has("keepsake"): return true
		if op=="keep_accept" and (p.page!="more" or not n.accept(s,guest.keepsake)): return true
		s.trade.dismiss(s.day)
		var memo:String="%s发来一条短信，提到了《%s》。"%[n.sender(guest.keepsake),n.subject(guest.keepsake)]
		s.day.record(memo)
		g._next_guest()
		p.clear()
		g._sync()
		if not s.flow.report.is_empty(): g.show_page("report")
		else: g.toast(memo)
		g.checkpoint()
		return true
	if op=="neighbours":
		if s.day.shop=="open" or s.away() or s.flow.stage!="trading": return true
		if p.page!="counter_stock" or param!="" or not p.counter_tools or not p.counter_tools.idle: return true
		if not n.has_invitation(s) or s.level!=1 or s.feet.x>820: return true
		g.show_page("neighbours",param)
		return true
	if p.page!="neighbours" or s.day.shop=="open" or s.away() or s.flow.stage!="trading": return false
	var to:String=p.arg
	var tab:=to.get_slice(":",0)
	var tabs:Array=n.visible_jobs(s)
	if tab not in tabs: return false
	match op:
		"keep":
			to=param
			if to not in tabs: return true
			if to=="case" and tab!="case": p.set_meta("trace_from",p.arg)
		"studio":
			if param in WORK and tab==param and n.can_use(s,param): g.show_page(param)
			return true
		"agree":
			if tab!=param or not n.accept(s,param): return true
			to=param
		"trace":
			if tab=="case" and p.card and p.card.has_meta("trace_desk"):
				p.card.get_meta("trace_desk").transact(g,param)
			return true
		_: return false
	s.changed()
	g.show_page("neighbours",to)
	if op!="keep": g.checkpoint()
	return true
