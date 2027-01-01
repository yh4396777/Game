extends RefCounted
## 只在眼前这次问答里递交回礼和换雨衣。退回、换人或重开柜台时，不沿用上一份用料。
const Local=preload("res://shop/street_trade.gd")
const Props=preload("res://ui/counter_props.gd")
const Goods=preload("res://ui/till_goods.gd")
const Bench=preload("res://ui/bench_draw.gd")

# 与看货共用柜台实物和接触影。问价时看得见手里的料，打住就从柜面撤回。
static func _lay_out(card:Control,parts:Array)->void:
	for row in parts:
		var kind:String=row[0]
		var size:=Goods.size_for(kind)
		var foot:=Vector2(row[1],656.)
		if kind in ["raincoat","oilskin","cord"]:
			# 衣服折好放平，露出兜帽和前襟。侧视时，向柜台纵深的部分缩短。
			var width:float={"raincoat":225.,"oilskin":161.,"cord":123.}[kind]
			var tint:Color={"raincoat":Color(1.54,1.02,.43),"oilskin":Color(.89,.81,.67),"cord":Color(1.09,.99,.79)}[kind]
			Props.shadow(card,foot,width)
			card.draw_set_transform(foot,0.,Vector2(1,.59))
			var box:=Rect2(-width*.5,-width+10.,width,width)
			if kind=="cord": Goods.Studies.draw(card,kind,box,tint)
			else: Bench.on_table(card,kind,box,tint)
			card.draw_set_transform(Vector2.ZERO,0.)
		else:
			Props.shadow(card,foot,size.x)
			Goods.draw(card,kind,Rect2(foot-Vector2(size.x*.5,size.y),size))

static func choices(p,g:Dictionary)->Dictionary:
	var s=p.s
	var a=s.local_trade
	var lines:=[]
	var actions:=[]
	if p.has_meta("neighbour_deal"): p.remove_meta("neighbour_deal")
	var result:={"lines":lines,"actions":actions}
	if not a.here(s,g.neighbour):
		lines.append("我得先回柜台。")
		actions.append("dismiss")
		return result
	var visit:={"buyer":s.trade.visit_key()}
	if p.page=="more" and a.tailor_here(s):
		var bill:Dictionary=a.tailoring(s)
		var parts:=[["raincoat",1056]]
		for material in bill.originals: parts.append([material.kind,427 if material.kind=="oilskin" else 591])
		p.card.draw.connect(_lay_out.bind(p.card,parts))
		var note:="这件。油布、棉绳各一份，工钱 %d G。"%bill.fee
		if bill.need:
			var missing:=[]
			for kind in bill.need: missing.append(s.inv.info(kind).name)
			note="还缺"+"、".join(missing)+"。工钱 %d G。"%bill.fee
		elif s.day.cash<bill.fee: note="工钱 %d G，还差 %d G 呢。"%[bill.fee,bill.fee-s.day.cash]
		else:
			visit.bill=bill
			lines.append("料和工钱给你。雨衣归我。")
			actions.append("neighbour_sew")
		result.spoken=note
		lines.append("这件先不换。")
		actions.append("neighbour_leave")
	else:
		if a.stock(s,g.neighbour):
			lines.append(g.offer_label)
			actions.append("goods")
		if a.can_collect(s):
			if p.page=="dialog":
				p.card.draw.connect(_lay_out.bind(p.card,[[a.BONDS[g.neighbour].gift,956]]))
				result.spoken={"L":"坏机子给你带来了。","R":"给你留的那把伞，还要吗？","T":"这块布我给你捎来了。"}[g.neighbour]
			lines.append({"L":"上回那台坏收音机，给我吧。","R":"上回那把伞，我能搁下了。","T":"那块布我收下了。"}[g.neighbour])
			actions.append("neighbour_gift")
		if p.page=="dialog" and not g.has("coat_received") and not a.can_collect(s):
			lines.append(g.ask_label)
			actions.append("more")
		elif p.page=="more":
			lines.append("我再听听你要什么。")
			actions.append("dialog")
		lines.append("这回先算了。")
		actions.append("dismiss")
	p.set_meta("neighbour_deal",visit)
	return result

static func action(game,op:String)->bool:
	var p=game.panel
	var s=game.s
	if game.focus_lost or game.paused or not p.visible or p.page not in ["dialog","more"] or not p._responses: return true
	if p._flow and (p._flow.reading or p._flow.reviewing): return true
	if op not in p._active_answers.get("actions",[]) or not p.has_meta("neighbour_deal"): return true
	if not preload("res://ui/business_access.gd").offered(p,op): return true
	if not s.trade.queue or not is_same(s.trade.queue[0],p._visitor) or game.world.nearby()!="till": return true
	var visit:Dictionary=p.get_meta("neighbour_deal")
	if visit.buyer!=s.trade.visit_key() or not s.local_trade.here(s,p._visitor.get("neighbour","")): return true
	p.remove_meta("neighbour_deal")
	var error:=""
	var result:=""
	match op:
		"neighbour_gift":
			error=s.local_trade.collect_at_counter(s)
			result="收下了"+s.inv.info(Local.BONDS[p._visitor.neighbour].gift).name+"。"
		"neighbour_sew":
			if p.page!="more" or not visit.has("bill"): return true
			error=s.local_trade.sew_at_counter(s,visit.bill)
			result="雨衣收进背包。"
		"neighbour_leave": pass
		_: return true
	p._preferred.dialog=0
	p._returning=true
	game.show_page("dialog")
	if error!="": game.toast(error)
	elif result!="":
		game.audio.cue("coin" if op=="neighbour_sew" else "tray")
		game.toast(result)
		game.checkpoint()
	return true
