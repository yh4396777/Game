extends RefCounted
## 台面始终保留原件。交旧货行、加工、修铺子各有一处落点，复核时也能换辅料。
const A=preload("res://ui/bench_draw.gd")
const T=preload("res://ui/theme.gd")
const Sort=preload("res://shop/sorting.gd")
const Access=preload("res://ui/business_access.gd")
const Mat=preload("res://ui/bench_pick.gd")
const PER_PAGE:=5
const PACK:={"gloves":"缝合","raincoat":"缝合","boots":"缝合","patch":"裁下","spare_filter":"封口","flashlight":"焊接","kit":"装配","plank":"钉牢","fitting":"夹紧"}

static func _name(s,item:Dictionary) -> String:
	return Sort.Goods.title(item,s.inv.info(item.kind).name)

static func _kind(item:Dictionary) -> String:
	return Mat.C.study(item)

static func _output(plan:Dictionary) -> String:
	match plan.use:
		"strip": return "winding"
		"pack":
			if plan.printed: return Mat.C.Indigo.COAT
			return "braid" if plan.braid else plan.product
		"upkeep": return "generator" if plan.kind=="dynamo" else ("power" if plan.power else "warm")
	return "sell"

static func _picture(c:Control,kind:String,r:Rect2,hero:=false) -> void:
	c.draw.connect(func(): Mat.art(c,kind,r,Color.WHITE,hero))

static func _strip(p,lots:Array,page:int,lot:Dictionary) -> void:
	var count:=mini(PER_PAGE,lots.size()-page*PER_PAGE)
	var x:=430-count*53
	if page>0:
		var prev:Button=p._btn("‹","desk/sort:%d"%(page-1),82,732,65,false,82,T.px(32))
		prev.accessibility_name="上一批"
	if lots.size()>(page+1)*PER_PAGE:
		var next:Button=p._btn("›","desk/sort:%d"%(page+1),714,732,65,false,82,T.px(32))
		next.accessibility_name="下一批"
	for i in count:
		var item:Dictionary=lots[page*PER_PAGE+i]
		var b:Button=p._btn("","desk/sort:%d:%s"%[page,item.id],x+i*106,721,97,false,104)
		b.accessibility_name=_name(p.s,item)+"　品相 %d 分"%item.q
		A.focus(b,item.id==lot.id)
		_picture(b,_kind(item),Rect2(12,4,76,85))

static func render(p,tabs:Dictionary) -> void:
	var lots:=Sort.Goods.stock(p.s)
	if not lots: return
	if p.has_meta("sort_quote"): p.remove_meta("sort_quote")
	var args:PackedStringArray=p.arg.split(":")
	var page:=clampi(int(args[1]) if args.size()>1 else 0,0,(lots.size()-1)/PER_PAGE)
	var lot:Dictionary=lots[page*PER_PAGE]
	if args.size()>2:
		for i in lots.size():
			if lots[i].id==args[2]:
				page=i/PER_PAGE
				lot=lots[i]
				break
	var addr:="sort:%d:%s"%[page,lot.id]
	var chosen:String=p.get_meta("bench_next",{}).get("focus","")
	var picks:=Mat.consume(p)
	var plan:=Sort.quote(p.s,lot.id,args[3],picks) if args.size()==4 and args[2]==lot.id else {}
	A.open(p,tabs,false)
	var mat:=Mat.new()
	mat.install(p,Rect2(747,199,749,621),picks)
	var many:=lots.size()>1 and not plan
	var rect:=Rect2(124,222,550,451) if many else Rect2(104,218,598,467)
	var source:Button
	if plan:
		source=p._btn("","desk/"+addr,rect.position.x,rect.position.y,rect.size.x,false,rect.size.y)
		source.accessibility_name="放回"+_name(p.s,lot)
		source.grab_focus()
	else:
		source=T.button(p.card,"",rect,func():pass)
		source.focus_mode=Control.FOCUS_NONE
		source.accessibility_name=_name(p.s,lot)
	mat.source(source,_kind(lot))
	if many: _strip(p,lots,page,lot)
	else:
		var origin:String=lot.origin
		if Sort.Goods.special_cord(lot): origin="引船桩　·　系缆绞盘"
		A.legend(p,origin,87,729,622,89,21,A.FADED,true,HORIZONTAL_ALIGNMENT_CENTER)
	if plan:
		_review(p,mat,plan,chosen)
		return
	mat.note(_name(p.s,lot),Rect2(792,221,431,62),26,Mat.INK,HORIZONTAL_ALIGNMENT_LEFT,true)
	mat.note("品相 %d 分"%lot.q,Rect2(1221,221,226,62),20,Mat.GHOST,HORIZONTAL_ALIGNMENT_RIGHT)
	mat.rule(Vector2(783,288),Vector2(1453,288))
	var first:=true
	var uses:=Sort.options(lot.kind)
	var engine:bool=lot.kind=="dynamo"
	for i in uses.size():
		var use:String=uses[i]
		var opt:=Sort.quote(p.s,lot.id,use)
		if not opt: continue
		var label:String=opt.result
		if use=="pack": label=("缝制" if opt.product in ["gloves","raincoat","patch"] else "制作")+label
		if engine and use=="pack": label="改成便携机"
		var detail:String=opt.error if opt.error!="" else opt.detail
		var h:=124 if engine else 164
		var y:=298+i*h
		var b:Button=p._btn("","desk/"+addr+":"+use,772,y,696,false,h-4)
		b.accessibility_name=label+"　"+detail
		b.disabled=opt.error!=""
		mat.destination(b,_output(opt))
		mat.note(label,Rect2(926,y+1,526,58 if engine else 65),23,Mat.GHOST if b.disabled else Mat.INK,HORIZONTAL_ALIGNMENT_LEFT,true)
		mat.note(detail,Rect2(926,y+(53 if engine else 62),528,61 if engine else 90),18,Mat.RUST if b.disabled else Mat.GHOST)
		if first and not b.disabled:
			b.grab_focus()
			first=false

static func _review(p,mat:Mat,plan:Dictionary,chosen:String)->void:
	p.set_meta("sort_quote",plan.duplicate(true))
	var piece:Dictionary=plan.parts[0]
	var outcome:String=plan.detail
	var sale:bool=plan.use=="sell"
	if sale: outcome="交出"+_name(p.s,piece)+"，不能取回。"
	if plan.use=="pack":
		outcome="抓牢湿锚链，做好后入包。" if plan.braid else "做好后放进背包。"
		if plan.printed: outcome="西潮能从沥水台钻过泄水管。"
		if plan.kind=="dynamo": outcome="带在包里，能给老泵房电车道送电。"
	if plan.use=="strip": outcome="剪断后，整机就装不回去了。"
	if plan.kind=="dynamo" and plan.use=="upkeep": outcome="焊死后立即充一格，每晨再充一格。"
	if plan.error!="": outcome=plan.error
	A.legend(p,_name(p.s,piece)+"　·　品相 %d 分"%piece.q,77,666,643,68,20,A.CHALK,true,HORIZONTAL_ALIGNMENT_CENTER)
	mat.note("两束铜线和一只线圈" if plan.use=="strip" else plan.result,Rect2(781,226,665,60),25,Mat.INK,HORIZONTAL_ALIGNMENT_LEFT,true)
	mat.note(outcome,Rect2(782,279,662,81),20,Mat.RUST if plan.error!="" or plan.use=="strip" else Mat.GHOST)
	mat.rule(Vector2(782,371),Vector2(1458,371))
	var count:int=plan.parts.size()-1
	for i in count:
		var part:Dictionary=plan.parts[i+1]
		var b:=mat.material(part,Rect2(780,383+(3-count)*53+i*106,461,99),true)
		if part.kind==chosen and b.focus_mode!=Control.FOCUS_NONE: b.grab_focus()
	if count==0 and not sale:
		var sample:=Rect2(817,401,322,270)
		mat.marks.draw.connect(func():
			Mat.art(mat.marks,_output(plan),Rect2(sample.position+Vector2(5,7),sample.size),Color("07131255"))
			Mat.art(mat.marks,_output(plan),sample))
	if plan.error=="":
		var label:String=PACK.get(plan.get("product",""),"固定")
		var tool:={"sell":"sell","upkeep":"fix","strip":"pliers","pack":Mat.job(plan.get("product",""))}
		if plan.use=="upkeep":
			if plan.kind=="cord":
				tool.upkeep="sew"
				label="扎紧"
			elif plan.power:
				tool.upkeep="iron"
				label="接线"
		if plan.kind=="dynamo":
			label={"sell":"整机卖掉","strip":"剪断绕组","upkeep":"焊在机座上","pack":"焊接线头"}[plan.use]
			if plan.use=="upkeep": tool.upkeep="iron"
		if sale: label="交货收 %d G"%plan.coins
		var op:="desk_do/sort:%s:%s"%[plan.id,plan.use]
		var area:=Rect2(933,402,377,354) if sale else Rect2(1251,409,219,260)
		var agree:=mat.tool(op,tool[plan.use],label,area)
		agree.accessibility_description=outcome.trim_suffix("。")+"。"
	if sale or plan.use=="strip": return
	var cost:="用掉"+_name(p.s,piece)
	if count: cost+="和辅料"
	if plan.use=="pack" and plan.get("cost",0)>0: cost+="　材料成本 %d G"%plan.cost
	mat.rule(Vector2(782,705),Vector2(1458,705))
	mat.note(cost,Rect2(808,710,637,87),18,Mat.INK)

static func commit(g,param:String) -> void:
	var p=g.panel
	if p.page!="desk" or not p.has_meta("sort_quote"): return
	var plan:Dictionary=p.get_meta("sort_quote")
	if param!="sort:%s:%s"%[plan.id,plan.use] or not p.arg.ends_with(":"+plan.id+":"+plan.use): return
	p.remove_meta("sort_quote")
	var err:=Sort.commit(g.s,plan)
	if err!="" and Access.allows(g.s,"desk","sort") and g.s.inv.items.has(plan.id):
		if plan==Sort.quote(g.s,plan.id,plan.use,plan.get("picks",{})):
			var table:Mat=p.card.get_node("BenchPicks")
			table.reopen(p.arg)
		else: g.show_page("desk",p.arg.rsplit(":",true,1)[0])
		g.toast(err)
		return
	if err=="":
		g.s.changed()
		g._sync()
		g.audio.cue("coin" if plan.use=="sell" else "insert")
	if Access.allows(g.s,"desk","sort"): g.show_page("desk","sort")
	elif Access.allows(g.s,"desk","rack"): g.show_page("desk","rack")
	else: p.clear()
	if err!="": g.toast(err)
	elif plan.use=="pack": g.toast("%s做好了，品质 %d，已装进背包。"%[plan.result,plan.q])
	else: g.toast(g.s.bench.history[0].split("　",true,1)[1])
	if err=="": g.checkpoint()
