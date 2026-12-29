extends RefCounted
## 选择时保留现场原物，复核时桌上只摆本次产物。翻页、试排、取消都不碰库存。
const A=preload("res://ui/bench_draw.gd")
const T=preload("res://ui/theme.gd")
const Sort=preload("res://shop/sorting.gd")
const Access=preload("res://ui/business_access.gd")
const PER_PAGE:=5
const LABELS:={"sell":"交货","pack":"动手做","upkeep":"动手修","strip":"拆下绕组"}

static func _name(s,item:Dictionary) -> String:
	return Sort.Goods.title(item,s.inv.info(item.kind).name)

static func _kind(item:Dictionary) -> String:
	return "hawser" if Sort.Goods.special_cord(item) else item.kind

static func _output(plan:Dictionary) -> String:
	match plan.use:
		"strip": return "winding"
		"pack": return "braid" if plan.braid else plan.product
		"upkeep": return "generator" if plan.kind=="dynamo" else ("power" if plan.power else "warm")
	return "sell"

static func _picture(c:Control,kind:String,r:Rect2,hero:=false) -> void:
	c.draw.connect(func(): A.on_table(c,kind,r,Color.WHITE,hero))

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
	var plan:=Sort.quote(p.s,lot.id,args[3]) if args.size()==4 and args[2]==lot.id else {}
	A.open(p,tabs,not plan.is_empty())
	if plan:
		_review(p,addr,plan)
		return
	var many:=lots.size()>1
	var rect:=Rect2(141,172,560,494) if many else Rect2(115,168,603,560)
	_picture(p.card,_kind(lot),rect,true)
	if many: _strip(p,lots,page,lot)
	else:
		var origin:String=lot.origin
		if Sort.Goods.special_cord(lot): origin="引船桩　·　系缆绞盘"
		A.legend(p,origin,102,755,644,64,21,A.FADED,true,HORIZONTAL_ALIGNMENT_CENTER)
	_title(p,_name(p.s,lot),lot.q)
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
		if use=="pack" and opt.error=="" and opt.extra and opt.parts.size()==1:
			detail="放进背包，今天摆主柜可多收 %d G"%opt.extra
		var y:=269+i*140 if engine else 302+i*164
		var b:Button=p._btn("","desk/"+addr+":"+use,824,y,659,false,136 if engine else 151)
		b.accessibility_name=label+"　"+detail
		b.disabled=opt.error!=""
		A.focus(b,false,true)
		_picture(b,_output(opt),Rect2(22,21,103,101))
		A.legend(p,label,973,y+3,500,63,26,A.FADED if b.disabled else A.CHALK,true)
		A.legend(p,detail,975,y+66,506,65 if engine else 81,21,A.FADED)
		if first and not b.disabled:
			b.grab_focus()
			first=false

static func _title(p,title:String,quality:int) -> void:
	A.legend(p,title,833,193,398 if quality>0 else 652,68,26,A.CHALK,true)
	if quality>0: A.legend(p,"品相 %d 分"%quality,1241,202,234,65,21,A.FADED,false,HORIZONTAL_ALIGNMENT_RIGHT)

static func _review(p,addr:String,plan:Dictionary) -> void:
	p.set_meta("sort_quote",plan.duplicate(true))
	_picture(p.card,_output(plan),Rect2(134,184,590,555),true)
	_title(p,plan.result,plan.get("q",0))
	var outcome:String=plan.detail
	if plan.use=="pack":
		outcome="能抓牢湿锚链。" if plan.braid else "做好后放进背包。"
		if plan.printed: outcome="西潮能从沥水台钻过泄水管。"
		if plan.kind=="dynamo": outcome="带在包里，能给老泵房电车道送电。"
	if plan.use=="strip": outcome="拆成两束线、一只线圈，不能复原。"
	if plan.kind=="dynamo" and plan.use=="upkeep": outcome="焊死后立即充一格，每晨再充一格。"
	if plan.error!="": outcome=plan.error
	if plan.get("extra",0) and plan.error=="":
		A.legend(p,outcome,837,264,650,57,21,A.CHALK,true)
		A.legend(p,"今天上主柜，散客多付 %d G。"%plan.extra,837,321,650,57,21,A.CHALK,true)
	else:
		A.legend(p,outcome,837,274,650,86,23,A.CHALK,true)
	A.legend(p,"用料" if plan.use=="pack" else "用掉",838,381,200,57,20,A.FADED)
	var y:=440
	var row_h:=72 if plan.parts.size()>3 else 88
	for part in plan.parts:
		_picture(p.card,_kind(part),Rect2(838,y+3,row_h-12,row_h-12))
		A.legend(p,_name(p.s,part),944,y,351,row_h,23)
		A.legend(p,"%d 分"%part.q,1300,y,168,row_h,21,A.FADED,false,HORIZONTAL_ALIGNMENT_RIGHT)
		y+=row_h
	var cancel:Button=p._btn("先不动","desk/"+addr,837,755,224,false,77,T.px(24))
	A.focus(cancel,false)
	cancel.grab_focus()
	if plan.error=="":
		var label:String=LABELS[plan.use]
		if plan.kind=="dynamo": label={"sell":"整机卖掉","strip":"拆下绕组","upkeep":"焊在机座上","pack":"装上提带"}[plan.use]
		var agree:Button=p._btn(label,"desk_do/sort:%s:%s"%[plan.id,plan.use],1210,755,263,true,77,T.px(24))
		A.focus(agree,true)

static func commit(g,param:String) -> void:
	var p=g.panel
	if p.page!="desk" or not p.has_meta("sort_quote"): return
	var plan:Dictionary=p.get_meta("sort_quote")
	if param!="sort:%s:%s"%[plan.id,plan.use] or not p.arg.ends_with(":"+plan.id+":"+plan.use): return
	p.remove_meta("sort_quote")
	var err:=Sort.commit(g.s,plan)
	if err=="":
		g.s.changed()
		g._sync()
		g.audio.cue("coin" if plan.use=="sell" else "insert")
	if Access.allows(g.s,"desk","sort"): g.show_page("desk","sort")
	elif Access.allows(g.s,"desk","rack"): g.show_page("desk","rack")
	else: p.clear()
	g.toast(err if err!="" else g.s.bench.history[0].split("　",true,1)[1])
	if err=="": g.checkpoint()
