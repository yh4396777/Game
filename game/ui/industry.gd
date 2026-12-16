extends RefCounted
## Work slips reuse the same focus, close and input handling as the counter.
const T = preload("res://ui/theme.gd")
const I = preload("res://shop/industry.gd")
const L = preload("res://ui/ledger.gd")
const TABS := {"queue":"排产","automation":"流水线","sites":"扩建","fields":"农田","staff":"排班","hire":"招聘"}
const NAMES := {"kitchen":"后厨","bag":"背包","store":"地下仓库","shelf":"货架"}
const HINTS := {"耐心":"满餐再减 1 压力","精耕":"首块收获多 1 份","统筹":"两台可扩批",
	"善整理":"再多 1 格","会招呼":"首笔散客多 2 G","节俭":"日薪已减 1","细心":"预知一笔需求"}

static func render(p) -> void:
	var s = p.s
	var tab: String = p.arg.get_slice(":",0)
	var key: String = p.arg.get_slice(":",1) if ":" in p.arg else ""
	var page := maxi(0,int(p.arg.get_slice(":",2))) if p.arg.count(":")>=2 else 0
	var section: String = {"item":"queue","review":"queue","plot":"fields","confirm":"staff","site":"sites","lab":"sites","garden":"fields","accounts":"staff"}.get(tab,tab)
	if tab=="confirm":
		if s.industry.crew.has(key):
			_dismiss(p,key)
			return
		tab="staff"
		key=""
		p.arg=tab
	if tab=="line": section="queue"
	if p.arg.ends_with("::automation") or p.arg.ends_with(":from_auto"): section="automation"
	if tab=="repair": section="automation"
	if tab=="rota": section="staff"
	var title: String = {"fields":"后院农田","plot":"后院农田","automation":"流水线","rota":"常设排班"}.get(tab,"后院工坊")
	if tab=="line": title = I.STATIONS.get(key,"后院工坊")
	L.open(p,title)
	if tab in ["queue","staff","hire","sites","automation","fields","rota","accounts"]:
		L.right(p,"第 %d 天     %02d:00" % [s.day.day,s.day.hour],485,28,253,48,20,T.SOFT)
	if section in ["staff","hire"]: L.right(p,"%d G" % s.day.cash,752,27,222,50,24,T.GOLD)
	L.tabs(p,TABS,section,"industry/")
	match tab:
		"repair": _repair(p)
		"item": _recipe(p,key,page)
		"line": _line_detail(p,key)
		"automation": _automation(p)
		"rota","staff","hire": _crew(p,tab,key,page)
		"review": _review(p)
		"sites": _sites(p)
		"site": _site(p,key)
		"fields": _fields(p)
		"plot": _plot(p,int(key),page)
		"garden","lab": _story(p,tab)
		"accounts": _accounts(p)
		_: _queue(p)

static func _btn(p, title: String, action: String, x: int, y: int, w: int, accent := false) -> void:
	L.button(p,title,action,x,y,w,accent,54,22)

static func _summary(p, body: String, y := 181, tone := T.SOFT) -> void:
	var multi:=T.FONT.get_string_size(body,0,-1,T.px(22)).x>L.col(p,984)
	if multi: L.paragraph(p,body,50,y,984,101,22,tone)
	else: L.label(p,body,50,y,984,49,22,tone)

static func _ready_count(s) -> int:
	var count := 0
	for job in s.industry.jobs.values():
		if job[0].due <= s.day.day: count += job.size()
	for field in s.industry.fields:
		count += field.get("ready",[]).size()
	return count

static func _queue(p) -> void:
	var s = p.s
	var a = s.industry
	var y := 182
	for bench in I.STATIONS:
		var lv:int=a.level(s,bench)
		var status:String=a.busy(s,bench)
		var plan:Dictionary=a.plans.get(bench,{})
		var recipes:Array=I.RECIPES.keys().filter(func(kind):return I.RECIPES[kind].bench==bench)
		var product:String=plan.get("kind",recipes.front())
		if a.jobs.has(bench): product=a.jobs[bench][0].kind
		L.icon(p,product,46,y+5,48)
		L.button(p,I.STATIONS[bench]+(" Ⅱ" if lv==2 else ""),"industry/line:"+bench,107,y,150)
		if status=="":
			status="%d / %d 件"%[plan.get("ids",[]).size(),a.capacity(s,bench)] if a.capacity(s,bench) else "批位已借出"
			var step:=358/recipes.size()
			for i in recipes.size():
				var kind:String=recipes[i]
				var choice:=L.button(p,s.inv.info(kind).name,"industry/item:"+kind,519+i*step,y,mini(174,step-8),false,54,21)
				L.mark(choice,plan.get("kind")==kind,true)
		elif a.jobs.has(bench): L.label(p,s.inv.info(product).name,530,y,326,54)
		L.label(p,status,284,y,219,54,21,T.SOFT if plan.is_empty() else T.PAPER)
		if not lv: _btn(p,"建造","industry/site:"+bench+"::queue",893,y,136)
		elif not plan.is_empty(): _btn(p,"撤下","work/clear:"+bench,893,y,136)
		y+=74
	p._line(635)
	_btn(p,"返回","build",45,659,130)
	_btn(p,"夜班翻新","industry/repair:::queue",192,659,167)
	var ready := _ready_count(s)
	if ready: _btn(p,"领取 %d 件" % ready,"work/collect",377,659,191,a.plans.is_empty())
	if not a.plans.is_empty(): _btn(p,"核对 %d 台  ·  1 小时" % a.plans.size(),"industry/review",651,659,381,true)
	elif a.receipts.get("day")==s.day.day: _btn(p,"开工回执","industry/review",792,659,241)

static func _pager(p, base: String, current: int, count: int, y := 653) -> void:
	L.pager(p,base,current,count,"",309,y)

static func _recipe(p, kind: String, page: int) -> void:
	if kind not in I.RECIPES: return
	var s = p.s
	var a = s.industry
	var recipe: Dictionary = I.RECIPES[kind]
	var bench: String = recipe.bench
	var plan: Dictionary = a.plans.get(bench,{})
	var selected: Array = plan.get("ids",[]) if plan.get("kind") == kind else []
	var origin:String=p.arg.get_slice(":",3)
	var stop: String = a.busy(s,bench)
	var due := "即时完工" if not recipe.nights else "第 %d 天完工" % (s.day.day+recipe.nights)
	if stop != "": due = stop
	L.icon(p,kind,48,180,64)
	L.label(p,"%s  →  %s" % [s.inv.info(recipe.source).name,s.inv.info(kind).name],124,186,495,54,25)
	L.label(p,"%s   ·   %d / %d 件" % [due,selected.size(),a.capacity(s,bench)],681,187,346,47,21,T.SOFT)
	_btn(p,"返回","back",47,653,127)
	if stop!="":
		if a.level(s,bench)==0: _btn(p,"建造","industry/site:"+bench,803,653,222,true)
		return
	var items: Array = a.stock(s.inv,[recipe.source],true)
	var pages := maxi(1,ceili(items.size()/5.0))
	page = mini(page,pages-1)
	if items.is_empty():
		p.paint(6,Rect2(-10,276,331,303))
		var source := "公寓水箱" if recipe.source=="raw" else ("后院农田" if recipe.source in I.GROWTH else "码头、商贩")
		L.label(p,"缺%s     ·     %s"%[s.inv.info(recipe.source).name,source],379,375,643,60,22,T.PAPER)
	else:
		if items.size()>1 and a.capacity(s,bench)>0:
			_btn(p,"最高品质","work/auto:"+kind+":best",42,253,165)
			if items[0].q>=40: _btn(p,"低成本 ≥40","work/auto:"+kind+":40",221,253,188)
			if items[0].q>=80: _btn(p,"低成本 ≥80","work/auto:"+kind+":80",422,253,188)
		if a.duty.get("scientist")=="legend_scientist" and not a.loan.get("used",false):
			_btn(p,"借批位" if a.loan.is_empty() else "还批位","work/loan:"+bench,621,253,142)
		if not plan.is_empty() and plan.kind!=kind:
			_btn(p,"撤下"+str(s.inv.info(plan.kind).name),"work/clear:"+bench,789,253,237)
		if items.size()>1 or a.duty.get("scientist")=="legend_scientist" or (not plan.is_empty() and plan.kind!=kind): p._line(310)
	for j in 5:
		var index := page*5+j
		if index >= items.size(): break
		var item: Dictionary = items[index]
		var y := 319+62*j
		if items.size()==1 and a.duty.get("scientist")!="legend_scientist" and (plan.is_empty() or plan.kind==kind): y=263
		var label: String = "撤下" if item.id in selected else "选用"
		L.icon(p,recipe.source,51,y,47)
		L.label(p,"%d 分" % item.q,116,y,96,47,23)
		L.label(p,NAMES[item.loc],217,y,129,47,20,T.SOFT)
		var req := 0
		for o in s.market.orders.values():
			if o.kind==kind and a.level(s,bench)>0: req=maxi(req,int(o.min_q))
		var tag: String = "差 %d 分" % (req-item.q) if item.q<req else ""
		L.label(p,tag,357,y,124,47,19,T.RUST if item.q<req else T.SOFT)
		if item.get("cost",0): L.right(p,"成本 %d G" % item.cost,480,y,167,47,20,T.SOFT)
		L.right(p,"参考 %d G" % s.trade.suggested(s.inv,{"kind":kind,"q":item.q}),665,y,166,47,20,T.SOFT)
		if item.id in selected or ((plan.is_empty() or plan.kind==kind) and selected.size()<a.capacity(s,bench)):
			L.mark(L.button(p,label,"work/pick:"+kind+":"+item.id,869,y,156,false,48),item.id in selected,true)
	p._line(633)
	L.pager(p,"industry/item:"+kind+":",page,pages,":"+origin,309)
	if not a.plans.is_empty(): _btn(p,"核对开工单","industry/review",803,653,222,true)

static func _review(p) -> void:
	var s = p.s
	var a = s.industry
	if a.plans.is_empty() and a.receipts.get("day")==s.day.day:
		if a.receipts.rows.size()<=2: p.paint(6,Rect2(-22,385,265,226))
		_summary(p,"%02d:00    ·    %d 台开工" % [a.receipts.hour,a.receipts.rows.size()],184,T.MINT)
		var row := 0
		for line in a.receipts.rows:
			var bench: String = I.RECIPES[line.kind].bench
			var state: String = a.busy(s,bench) if a.jobs.has(bench) else "已入库"
			L.label(p,"%s    × %d" % [s.inv.info(line.kind).name,line.qty],55,234+64*row,380,46,22)
			L.label(p,state,635,234+64*row,332,46,21,T.PAPER)
			row+=1
		_btn(p,"返回排产","industry/queue",44,653,196)
		return
	var err: String = a.validate(s)
	var text := "开工  %02d:00 → %02d:00" % [s.day.hour,s.day.hour+1]
	if not a.loan.is_empty() and not a.loan.used:
		text += "   %s借给%s一批位" % [I.STATIONS[a.loan.donor],I.STATIONS[a.loan.target]]
	if s.day.hour == 11 and s.day.shop == "fresh" and err=="": L.label(p,"将错过营业",439,651,285,58,22,T.RUST)
	_summary(p,text if err == "" else err,184,T.RUST if err != "" or s.day.hour==11 else T.PAPER)
	var y:=254
	if a.plans.size()<=2: p.paint(6,Rect2(-22,385,265,226))
	for bench in a.plans:
		var plan: Dictionary = a.plans[bench]
		var recipe: Dictionary = I.RECIPES[plan.kind]
		var parts := PackedStringArray()
		var total:=0
		for id in plan.ids:
			var item: Dictionary = s.inv.items.get(id,{})
			if item.is_empty(): parts.append("原料缺失")
			elif item.get("cost",0):
				parts.append(str(item.q))
				total+=int(item.cost)
			else: parts.append(str(item.q))
		L.icon(p,plan.kind,49,y-4,52)
		L.label(p,"%s × %d" % [s.inv.info(plan.kind).name,plan.ids.size()],111,y,204,50,21)
		L.label(p,"/".join(parts)+" 分",316,y,213,50,20,T.SOFT)
		L.right(p,"成本 %d G"%total,531,y,169,50,20,T.SOFT)
		L.label(p,"第 %d 天完工" % (s.day.day+recipe.nights) if recipe.nights else "即时完工",724,y,176,50,20,T.SOFT)
		_btn(p,"撤下","work/clear:"+bench,915,y,100)
		y += 62
	p._line(632)
	_btn(p,"返回排产","industry/queue",44,653,196)
	if err == "": _btn(p,"扣料并开工","work/submit",766,653,260,true)

static func _sites(p) -> void:
	var s = p.s
	var a = s.industry
	_summary(p,"升至二级     每批 +1 件")
	_btn(p,"停摆的实验楼","industry/lab",786,177,242,s.inv.count_kind("lab_record")>0)
	var index := 0
	for key in I.COSTS:
		var x := 50 + index%2*496
		var y := 247 + (index>>1)*108
		var title: String = I.STATIONS.get(key,"扩仓" if key=="store" else "地块")
		var state: String
		if key == "store": state = "%d 页" % s.inv.store_pages if s.inv.built else "未建仓"
		elif key == "field": state = "%d 块" % a.fields.size()
		else: state = ["","一级","二级"][a.level(s,key)]
		L.label(p,title,x,y,163,51,24)
		L.label(p,state,x+162,y,114,51,20,T.MINT)
		if a.level(s,key)<2:
			var verb := "扩建" if key in ["field","store"] else ("升级" if a.level(s,key) else "建造")
			_btn(p,verb,"industry/site:"+key,x+274,y,150)
		index += 1

static func _site(p,key: String) -> void:
	if key not in I.COSTS: return
	var s = p.s
	var a = s.industry
	var lv: int = a.level(s,key)
	var title: String = I.STATIONS.get(key,"新增 96 格仓页" if key=="store" else "新增一块地")
	if key in I.STATIONS: title += " · 升至二级" if lv > 0 else " · 新建"
	L.label(p,title,50,196,727,58,27)
	var missing := false
	var n := 0
	for part in I.COSTS[key]:
		var x := 52 + n*318
		var have: int = s.inv.count_kind(part)
		var need: int = I.COSTS[key][part]
		L.icon(p,part,x,302,72)
		if have<need: missing=true
		var stock := "× %d" % need if have>=need else "缺 %d" % (need-have)
		L.label(p,"%s    %s" % [s.inv.info(part).name,stock],x+86,315,210,42,23,T.PAPER if have>=need else T.RUST)
		n += 1
	var when := "%02d:00  →  %02d:00" % [s.day.hour,s.day.hour+1]
	if s.day.hour == 11 and s.day.shop == "fresh": when += "      将错过营业"
	var blocked := ""
	if lv>=2: blocked = "已升至二级"
	elif s.day.shop=="open": blocked = "歇业后施工"
	elif s.day.hour>=18: blocked = "明早可施工"
	elif key=="field" and a.fields.size()-int(a.extra_plot>=0)>=6: blocked = "已有六块地"
	elif a.jobs.has(key) or a.plans.has(key): blocked="请先结清这一台的批次"
	_summary(p,blocked if blocked!="" else when,491,T.RUST if blocked!="" or s.day.hour==11 else T.PAPER)
	_btn(p,"返回","back",42,637,174)
	if blocked!="": return
	if missing:
		if s.day.day>=3: _btn(p,"托运订货","market/freight",745,637,263,true)
		return
	if key == "store" and not s.inv.built:
		_btn(p,"首仓选址","project/store",745,637,263,true)
	elif key == "waterworks" and not s.day.waterworks:
		_btn(p,"供水台选址","project/waterworks",745,637,263,true)
	elif lv < 2 and s.day.hour < 18:
		_btn(p,"施工","work/build:"+key,745,637,263,true)

static func _fields(p) -> void:
	var s = p.s
	var a = s.industry
	L.icon(p,"raw",50,183,47)
	if a.fields.size()<=3: p.paint(7,Rect2(-26,451,207,167))
	L.label(p,"原水 × %d" % s.inv.count_kind("raw"),112,184,162,44,21)
	L.icon(p,"water",283,183,47)
	L.label(p,"饮用水 × %d" % s.inv.count_kind("water"),342,184,186,44,21)
	_btn(p,"盐水温室","industry/garden",800,177,216,s.inv.count_kind("old_map")>0 or (a.garden.found and a.garden.rounds<2))
	for i in a.fields.size():
		var field: Dictionary = a.fields[i]
		var y: int = 244+i*mini(76,392/a.fields.size())
		L.label(p,"%d 号地" % (i+1) if i != a.extra_plot else "临时地",51,y,136,43,21)
		var state := ""
		var water := ""
		if not field.is_empty():
			state = "%s    %d / %d 晚" % [s.inv.info(field.kind).name,field.scores.size()-1,I.GROWTH[field.kind]]
			if not field.ready.is_empty(): water = "待领  %d 份" % field.ready.size()
			elif field.water.is_empty(): water = "缺水 · 停长"
			else: water = "%s  %d 分" % [s.inv.info(field.water.kind).name,field.water.q]
			L.icon(p,field.kind,150,y-3,49)
		L.label(p,state,217,y,255,43,21,T.PAPER)
		L.label(p,water,486,y,324,43,20,T.SOFT if not field.get("water",{}).is_empty() else T.RUST)
		var verb := "播种" if field.is_empty() else ("分水" if field.water.is_empty() else "换水")
		if not field.get("ready",[]).is_empty(): verb = "收获"
		_btn(p,verb,"industry/plot:"+str(i),829,y,197)
	var meds: Array = a.stock(s.inv,["medicine"])
	var active: bool = not a.medicine.is_empty() and a._free(s.inv,a.medicine)
	var ready := _ready_count(s)
	if not meds.is_empty() or ready: p._line(637)
	if not meds.is_empty():
		L.icon(p,"medicine",52,657,54)
		L.label(p,"满餐后压力 −1",128,659,387,44,20,T.SOFT)
		if active: _btn(p,"取消自用","work/care:cancel",481,659,210)
		else: _btn(p,"自用医疗包","work/care:"+meds[0].id,481,659,210)
	if ready: _btn(p,"领取 %d 件" % ready,"work/collect",800,659,215,true)

static func _plot(p,index: int,page: int) -> void:
	var s = p.s
	var a = s.industry
	var old := index==I.GREENHOUSE
	if not old and (index < 0 or index >= a.fields.size()): return
	var field: Dictionary = a.garden if old else a.fields[index]
	var planting := field.is_empty()
	var kinds := ["grain_seed","leaf_seed","grape_seed"] if planting else ["raw","water"]
	var choices: Array = a.stock(s.inv,kinds,true)
	var pages := maxi(1,ceili(choices.size()/5.0))
	page = mini(page,pages-1)
	var label := "%d 号地 · 选种" % (index+1)
	var line := "谷物 1 晚      雾叶 2 晚      葡萄 3 晚"
	if old:
		label = "盐水温室 · 已浇 %d / 2 晚" % a.garden.rounds
		line = ""
	elif not planting:
		label = "%d 号地 · %s   已浇 %d / %d 晚" % [index+1,s.inv.info(field.kind).name,field.scores.size()-1,I.GROWTH[field.kind]]
		line = "当前均分 %d" % I.grade(field.scores)
	L.label(p,label,49,185,717,56,26)
	if not planting: L.right(p,"饮用水余 %d 份"%s.inv.count_kind("water"),762,185,268,56,21,T.SOFT)
	if line!="": _summary(p,line,245)
	_btn(p,"返回","back",42,653,179)
	if not planting and not old and not field.ready.is_empty():
		_summary(p,"待收 %d 份" % field.ready.size(),360)
		_btn(p,"领取成品","work/collect",793,653,215,true)
		return
	if not planting and not field.water.is_empty():
		var note := "已分%s %d 分" % [s.inv.info(field.water.kind).name,field.water.q]
		if not old: note += "    ·    今夜浇水后 %d 分" % I.grade(field.scores+[field.water.q])
		_summary(p,note,350,T.MINT)
		_btn(p,"取回这份水","work/water:%d:return" % index,758,653,252,true)
		return
	if choices.is_empty():
		_summary(p,"缺种源   ·   商贩、补给船" if planting else "缺水 · 停长",350,T.PAPER)
	for n in 5:
		var j := page*5+n
		if j >= choices.size(): break
		var item: Dictionary = choices[j]
		var y := 314+n*63
		L.icon(p,item.kind,51,y-3,51)
		L.label(p,"%s    %d 分" % [s.inv.info(item.kind).name,item.q],126,y,252,46,23)
		var note := NAMES[item.loc] as String
		var action := "plant" if planting else "water"
		var caption := "播种" if planting else "分水"
		var warn := false
		if not planting:
			note = "温室用水" if old else "浇后 %d 分" % I.grade(field.scores+[item.q])
			if item.kind == "water" and s.inv.count_kind("water") <= maxi(1,s.market.reserve.water):
				warn = true
				action = "give"
				note += "   ·   今晚将缺水" if s.inv.count_kind("water")==1 else "   ·   占用生活预留"
				caption = "确认动用"
		L.label(p,note,372,y,428,46,20,T.RUST if warn else T.SOFT)
		_btn(p,caption,"work/%s:%d:%s" % [action,index,item.id],816,y,197)
	_pager(p,"industry/plot:%d:" % index,page,pages)

static func _story(p,tab:String) -> void:
	var s=p.s
	var a=s.industry
	var garden:=tab=="garden"
	var title:="周禾　·　盐水温室" if garden else "许澄　·　停摆的实验楼"
	p.paint(7 if garden else 6,Rect2(-16,229,349,353))
	L.label(p,title,376,186,655,64,26).add_theme_font_override("font",T.story())
	var line:="「这盆醒了。旁边的再等一晚。」" if garden else "「停电那一分钟，正好没人签名。」"
	L.label(p,line,369,265,658,56,24).add_theme_font_override("font",T.story())
	if garden:
		if a.garden.rounds==2:
			L.paragraph(p,"两个盆里都有了新芽。周禾把第一根木签放到柜台，木签上写着昨天的日期。",376,373,646,181,22,T.SOFT)
		elif a.garden.found:
			L.label(p,"已浇 %d / 2 晚"%a.garden.rounds,376,373,645,64)
			_btn(p,"查看温室用水","industry/plot:7",754,654,266,true)
			return
		else:
			L.paragraph(p,"轮渡餐厅的配餐台下面压着一张旧地契。",376,373,646,176,22,T.SOFT)
			if s.inv.count_kind("old_map")>0:
				_btn(p,"交出地契，去温室","work/story:garden",697,654,327,true)
			return
	elif a.lab!="":
		L.paragraph(p,"远处的实验楼终于亮起一扇窗。复电单署名    "+a.lab,376,373,646,177,22,T.SOFT)
	else:
		L.label(p,"南堤旧磅房的停电记录",376,354,646,54,22,T.SOFT)
		L.label(p,"螺丝 × 1　金属板 × 1　联署复电 1 小时",376,413,646,54,22,T.SOFT)
		var missing:=PackedStringArray()
		if not s.inv.count_kind("screw"): missing.append("螺丝")
		if not s.inv.count_kind("metal"): missing.append("金属板")
		if not s.inv.count_kind("lab_record"): missing.append("停电记录")
		if s.day.hour>=18: L.label(p,"明早再来复电。",376,516,646,52,22,T.RUST)
		elif missing: L.label(p,"缺"+"、".join(missing),376,516,646,52,22,T.RUST)
		else:
			if s.day.hour==11 and s.day.shop=="fresh": L.label(p,"复电后将错过今天的营业时间。",376,516,646,52,22,T.RUST)
			_btn(p,"查值班记录并复电","work/story:records",340,654,331)
			_btn(p,"请见证人并复电","work/story:witness",696,654,329,true)
		return
	_btn(p,"去招聘栏","industry/hire",749,654,250,true)

static func _accounts(p) -> void:
	var s = p.s
	var a = s.industry
	var d = s.day
	var book: Dictionary = a.accounts
	L.label(p,"沈棠   ·   无人认领的账本",50,189,941,58,27,T.PAPER).add_theme_font_override("font",T.story())
	_btn(p,"回到排班","industry/staff",42,651,198)
	if d.day<5:
		_summary(p,"夹在封皮里的便条只写了一行字。第五天，我会来拿。",287)
		return
	if book.resolution != "":
		if int(book.due)>d.day:
			_summary(p,"两人分头找回执去了，约好明早再来。",273)
			return
		_summary(p,"杯子只卖过一次。沈棠在信封上写下「代领」，把两张回执装在了一起。",262)
		if not a.crew.has("legend_clerk") and not a.bookings.has(str(d.day)):
			_btn(p,"去招聘栏","industry/hire",795,651,223,true)
		p._line(340)
		var offer: Dictionary = a.bookings.get(str(d.day),{})
		if offer.is_empty():
			var tomorrow: bool = a.bookings.has(str(d.day+1))
			_summary(p,"已留下今日首位缺货散客的请求。明早再决定是否接单。" if tomorrow else "沈棠当班时会记下首位缺货散客的请求。次日由你决定是否接下。",405,T.MINT)
			return
		var minimum: String="   ≥ %d 分" % offer.min_q if offer.min_q>1 else ""
		_summary(p,"%s的预订    %s × %d%s" % [offer.name,s.inv.info(offer.kind).name,offer.qty,minimum],363,T.PAPER)
		var deal: Dictionary = s.market.offer_booking(s,offer)
		if deal.is_empty():
			_summary(p,"暂时不能签约。今天不接，明天就作废。",438,T.RUST)
		else:
			_summary(p,"第 %d 日夜结前交    现收定金 %d G    交货收 %d G" % [deal.due,deal.deposit,deal.total-deal.deposit],411,T.GOLD)
			_summary(p,"违约退定金，声望 −6" if deal.deposit else "违约声望 −6",462,T.RUST)
		_btn(p,"婉拒","work/book:decline",351,513,210)
		if not deal.is_empty(): _btn(p,"接为正式订单","work/book:accept",713,513,319,true)
		return
	_summary(p,"「一对杯子，两个姓。先把最后一行念完。」",258,T.MINT)
	var lines := ["07:35    于桂珍   ·   两只搪瓷杯，收 14 G。","11:20    方以宁   ·   两只搪瓷杯，取货栏签了一个方字。","16:10    于桂珍   ·   压在页脚的纸条写着「托以宁领，勿再收钱」。"]
	for i in 3:
		var read: bool = bool(int(book.checked)&(1<<i))
		var y := 325+i*71
		L.label(p,lines[i] if read else lines[i].get_slice("·",0)+"    ·    折起的一角",51,y,806,55,20,T.PAPER if read else T.SOFT)
		if not read: _btn(p,"翻开核对","work/check:"+str(i),853,y,175,false)
	if int(book.checked)==7:
		if d.hour==11 and d.shop=="fresh": _summary(p,"当面核对将错过营业",561,T.RUST)
		if d.hour<18: _btn(p,"当面核对  ·  1 小时","work/resolve:meeting",278,652,340)
		_btn(p,"明早带回执","work/resolve:copies",742,652,273,true)


static func _line_detail(p,bench: String) -> void:
	if not I.STATIONS.has(bench): return
	var s = p.s
	var a = s.industry
	var level: int = a.level(s,bench)
	var status: String = a.busy(s,bench)
	var rule: Dictionary = a.automation.get(bench,{})
	var auto:bool=p.arg.ends_with("::automation")
	var source:="::from_auto" if auto else "::from_queue"
	var current: Array = a.jobs.get(bench,[])
	var y := 239
	if not current.is_empty():
		status = "%s × %d     %s" % [s.inv.info(current[0].kind).name,current.size(),status]
	elif status=="": status = "本批可排 %d 件" % a.capacity(s,bench)
	elif level==0: status=""
	_summary(p,status,182,T.MINT if a.running(s,bench) else T.SOFT)
	if level<2:
		_btn(p,"升级" if level else "建造","industry/site:"+bench+source,848,177,177,not level)
	for kind in I.RECIPES:
		var recipe: Dictionary = I.RECIPES[kind]
		if recipe.bench!=bench: continue
		L.icon(p,recipe.source,55,y,61)
		L.label(p,"%s  × %d" % [s.inv.info(recipe.source).name,s.inv.count_kind(recipe.source)],125,y+7,184,45,21)
		L.label(p,"→",308,y+7,57,45,24,T.SOFT)
		L.icon(p,kind,366,y,61)
		L.label(p,s.inv.info(kind).name,443,y+7,201,45,23,T.PAPER)
		L.label(p,"%d 夜" % recipe.nights if recipe.nights else "即时",629,y+7,117,45,21,T.PAPER)
		if a.busy(s,bench)=="" and s.inv.count_kind(recipe.source)>0:
			_btn(p,"选料","industry/item:"+kind+source,746,y+6,121)
		if s.day.day>=8 and level and rule.get("kind")!=kind:
			_btn(p,"排明早","work/schedule:"+kind+":1:need",874,y+6,152)
		y+=81
	p._line(493)
	if not rule.is_empty():
		L.label(p,"每日 07:00    "+str(s.inv.info(rule.kind).name),52,512,355,53,22,T.PAPER)
		var next: int = {1:40,40:80,80:1}[int(rule.min_q)]
		var mode: String = "all" if rule.mode=="need" else "need"
		_btn(p,"不限分数" if rule.min_q==1 else "≥ %d 分" % rule.min_q,"work/schedule:%s:%d:%s" % [rule.kind,next,rule.mode],409,515,157)
		_btn(p,"补缺" if rule.mode=="need" else "满产","work/schedule:%s:%d:%s" % [rule.kind,rule.min_q,mode],613,515,155)
		_btn(p,"停机","work/stop:"+bench,867,515,145)
	elif s.day.day<8:
		_summary(p,"第 8 天开放流水线",518)
	elif level:
		_summary(p,"07:00 补缺",518)
	p._line(627)
	_btn(p,"返回流水线" if auto else "返回排产","back",40,651,221)
	if not a.plans.is_empty(): _btn(p,"核对开工单","industry/review",770,651,249,true)
	elif not current.is_empty() and int(current[0].due)<=s.day.day:
		_btn(p,"领取成品","work/collect",767,651,244,true)
	elif not rule.is_empty() and not auto: _btn(p,"查看流水线","industry/automation",767,651,244,true)

static func _automation(p) -> void:
	var s = p.s
	var a = s.industry
	_btn(p,"夜班翻新","industry/repair",849,177,166)
	if s.day.day<8:
		p.paint(6,Rect2(-13,227,340,339))
		L.label(p,"第 8 天开放",386,322,554,56,23,T.SOFT)
		return
	_summary(p,"每天 07:00    ·    合并开工 1 小时",181)
	var y := 238
	for bench in I.STATIONS:
		var rule: Dictionary = a.automation.get(bench,{})
		L.label(p,I.STATIONS[bench],53,y,169,45,22)
		if rule.is_empty():
			L.label(p,"未排产" if a.level(s,bench) else "待建",241,y,182,45,20,T.SOFT)
		else:
			L.icon(p,rule.kind,198,y-4,54)
			var name: String=s.inv.info(rule.kind).name
			if rule.min_q>1: name+=" ≥%d" % rule.min_q
			L.label(p,name,252,y,220,49,20)
			L.label(p,"补缺" if rule.mode=="need" else "满产",474,y,105,45,20,T.PAPER)
			var why: String = a.busy(s,bench)
			if why=="": why=a.stopped.get(bench,"明早开工")
			L.label(p,why,568,y,272,49,20,T.MINT if a.running(s,bench) else T.SOFT)
		_btn(p,"设置","industry/line:"+bench+"::automation",852,y,167)
		y+=65
	p._line(634)
	_btn(p,"常设排班","industry/rota",43,653,190)
	_btn(p,"补货缺口","market/gaps",285,653,190)
	if not a.automation.is_empty() and s.day.hour<18:
		if s.day.hour==11 and s.day.shop=="fresh": L.label(p,"将错过营业",525,654,167,47,22,T.RUST)
		_btn(p,"立即开工   1 小时","work/cycle",712,653,304,true)

static func _repair(p) -> void:
	var s=p.s
	var a=s.industry
	var rule: Dictionary=a.repair
	var plan: Dictionary=a.repair_plan(s)
	L.icon(p,"scrap_radio",48,191,73)
	L.icon(p,"kit",136,191,73)
	L.label(p,"→",222,203,42,48,25,T.SOFT)
	L.icon(p,"receiver",274,191,73)
	L.label(p,"藏品台夜班　22:00",392,198,629,56,24)
	p._line(284)
	_btn(p,"返回","back",45,653,188)
	if not s.market.flags.get("radio_craft",false):
		_summary(p,plan.reason,333,T.PAPER)
		return
	_btn(p,"材料合计 ≤ %d G" % rule.cost,"work/repair:cost",46,305,272)
	_btn(p,"用料 ≥ %d 分" % rule.quality,"work/repair:quality",347,305,221)
	_btn(p,"%d 分起保留旧机" % rule.keep,"work/repair:keep",634,305,343)
	if plan.reason!="":
		_summary(p,plan.reason,406,T.RUST)
	else:
		var y:=388
		for row in plan.rows:
			_summary(p,"%s　　%s + %s　　　%d 分　　　用料 %d G" % [row.maker,row.id,row.kit,row.q,row.cost],y,T.PAPER)
			y+=49
	_summary(p,"已登记、已预留及珍品不拆。",507)
	if rule.note!="": _summary(p,rule.note,565,T.MINT)
	p._line(632)
	_btn(p,"排班","industry/staff",282,653,163)
	if not a.level(s,"crafts"): _btn(p,"建造藏品台","industry/site:crafts::repair",481,653,207)
	_btn(p,"停止夜班" if rule.enabled else "每晚按此翻新","work/repair:enabled",728,653,289,not rule.enabled)

const STAFF = preload("res://art/shifts.png")
const INK = preload("res://ui/portrait.gdshader")

static func _portrait(p,worker:Dictionary) -> void:
	var idx:int=I.NAMES.find(worker.name)
	if idx<0: idx=15+I.ROLES.keys().find(worker.role)
	var extent:=STAFF.get_size()/Vector2(5,4)
	var tile:=Rect2(Vector2(idx%5,idx/5)*extent,extent).grow(-3.)
	var head:=Sprite2D.new()
	p.card.add_child(head)
	head.texture=STAFF
	head.region_enabled=true
	head.region_filter_clip_enabled=true
	head.region_rect=tile
	head.position=Vector2(L.col(p,490),328)
	head.scale=Vector2.ONE*(224. if p.large_type else 208.)/tile.size.x
	var effect:=ShaderMaterial.new()
	effect.shader=INK
	effect.set_shader_parameter("crop",Vector4(tile.position.x,tile.position.y,tile.size.x,tile.size.y))
	head.material=effect

static func _dismiss(p,id:String) -> void:
	var a=p.s.industry
	var worker:Dictionary=a.crew[id]
	L.open(p,"解除合约",704,342,920,409)
	L.button(p,"返回","industry/staff:"+id,40,246,175).grab_focus()
	var consequence:="同时取消常设排班。" if a.shifts.get(worker.role)==id else "将从雇员名册中移除。"
	L.paragraph(p,"结束与%s的合约，%s"%[worker.name,consequence],42,106,619,115,23,T.RUST)
	L.button(p,"确认解约","work/dismiss:"+id,441,246,223)

static func _crew(p,tab:String,key:String,page:int) -> void:
	var s=p.s
	var a=s.industry
	var hire:=tab=="hire"
	var rota:=tab=="rota"
	var people:Array=a.candidates(s) if hire else a.crew.values()
	var path:="industry/"+tab+":"
	var count:=maxi(1,ceili(people.size()/5.0))
	page=mini(page,count-1)
	if hire and s.day.day>=5:
		_summary(p,"次晨到岗    第 %d 天换新"%(s.day.day+3-(s.day.day-5)%3),180)
	elif rota:
		var wage:=0
		for id in a.shifts.values(): wage+=int(a.crew[id].pay)
		_summary(p,"次晨起每日付薪    %d G"%wage,178,T.RUST if wage>s.day.cash else T.SOFT)
	elif not hire:
		L.label(p,"雇员 %d / %d"%[people.size(),a.staff_limit(s)],48,178,243,56,22,T.SOFT)
		var waiting:bool=a.bookings.has(str(s.day.day))
		L.button(p,"沈棠的预订" if waiting else "无人认领的账本","industry/accounts",709,175,316,false,55,21)
		if not people.is_empty(): L.button(p,"常设排班","industry/rota",282,175,178)
		if s.market.authorised or people.any(func(i):return i.role=="clerk"):
			L.button(p,"撤回代售" if s.market.authorised else "授权代售","work/delegate",487,175,178)
	if people.is_empty():
		p.paint(5,Rect2(0,251,355,377))
		if s.day.day<5: L.label(p,"第 5 天开放招聘",420,353,532,58,24)
		else: L.button(p,"查看人选","industry/hire",645,388,267,true)
		return
	var selected:String=key
	var entries:=people.slice(page*5,page*5+5)
	if not entries.any(func(w):return w.id==selected): selected=entries.front().id
	var groups:={}
	var selectors:={}
	for i in entries.size():
		var w:Dictionary=entries[i]
		var id:String=w.id
		var y:=242+i*76
		var row:=L.button(p,"",path+id+":"+str(page),44,y,304,false,70)
		var status:String=I.ROLES[w.role][0]
		if not hire and id in a.duty.values(): status="当班"
		if hire and a.crew.has(id): status="已签约"
		row.accessibility_name=w.name+"  "+status
		L.label(p,w.name,66,y,117,70,22)
		L.right(p,status,194,y,145,70,20,T.SOFT)
		selectors[id]=row
		var first:int=p.card.get_child_count()
		_person(p,w,tab)
		groups[id]=p.card.get_children().slice(first)
	var choose:=func(id:String):
		for who in groups:
			for node in groups[who]: node.visible=who==id
			selectors[who].set_pressed_no_signal(who==id)
		p.arg="%s:%s:%d"%[tab,id,page]
	for id in selectors:
		var row:Button=selectors[id]
		row.toggle_mode=true
		row.add_theme_stylebox_override("pressed",T.box(Color.TRANSPARENT))
		row.draw.connect(func():
			if row.button_pressed: row.draw_line(Vector2(2,13),Vector2(2,row.size.y-13),T.PAPER,3.))
		row.focus_entered.connect(choose.bind(id))
	choose.call(selected)
	if rota:
		L.button(p,"返回排班","industry/staff",44,654,191)
		L.button(p,"流水线","industry/automation",267,654,168)
	elif hire: L.pager(p,"industry/hire::",page,count,"",41)
	else:
		var report:String=a.forecast(s)
		if report.is_empty(): report=a.last_result
		if report!="": L.paragraph(p,report,45,638,644,92,20,T.SOFT)

static func _person(p,w:Dictionary,tab:String) -> void:
	var s=p.s
	var a=s.industry
	var id:String=w.id
	var role:Array=I.ROLES[w.role]
	var effects:=PackedStringArray([role[1]])
	for perk in w.traits: effects.append(HINTS[perk])
	_portrait(p,w)
	L.label(p,w.name,623,235,302,55,26).add_theme_font_override("font",T.story())
	L.label(p,"%s　%s"%[I.RANKS[int(w.rank)],role[0]],623,296,401,48,22,T.SOFT)
	L.label(p,"日薪 %d G"%w.pay,623,347,382,53,24,T.GOLD)
	L.paragraph(p,"，".join(effects)+"。",401,436,627,123,20)
	var block:=""
	if tab=="hire":
		if a.crew.has(id): return
		elif a.crew.size()>=a.staff_limit(s): block="雇员已满"
		else: L.button(p,"签约","work/hire:"+id,781,654,250,true)
	elif tab=="rota":
		var scheduled:bool=a.shifts.get(w.role)==id
		if scheduled and a.stopped.has(w.role): block="今日停班"
		elif not scheduled and a.shifts.has(w.role): block="将替换"+a.crew[a.shifts[w.role]].name
		L.button(p,"取消常设" if scheduled else "每日上岗","work/repeat:"+id,781,654,250,true)
	elif id in a.duty.values():
		if w.role=="clerk": block="代售 %d 笔"%a.sales
	else:
		L.button(p,"解约…","industry/confirm:"+id,393,567,140,false,52,20)
		if w.start>s.day.day: block="明早到岗"
		elif a.on_duty(w.role) or a.duty.size()>=a.staff_limit(s): block="岗位已满"
		elif s.day.hour>=12 or s.day.shop!="fresh": block="明早排班"
		elif w.pay>s.day.cash: block="差 %d G"%(w.pay-s.day.cash)
		else:
			L.right(p,"支付后余 %d G"%(s.day.cash-w.pay),562,561,462,56,22,T.SOFT)
			L.button(p,"付薪排班","work/shift:"+id,781,654,250,true)
	if block!="": L.right(p,block,562,561,462,56,22,T.SOFT)
