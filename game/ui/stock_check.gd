extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## One read-only stock check. Shipments never increase the on-hand fill.
const L=preload("res://ui/ledger.gd")
const T=preload("res://ui/theme.gd")

static func render(p,page:int,show_ready:bool)->void:
	var rows:Array=p.s.market.stock_plan(p.s,true)
	var short:=rows.filter(func(row):return row.need>0)
	var full:=rows.filter(func(row):return row.need==0)
	short.sort_custom(func(a,b):
		if a.uncovered!=b.uncovered: return a.uncovered>b.uncovered
		if a.q!=b.q: return a.q>b.q
		return a.kind<b.kind)
	var split:=not short.is_empty() and not full.is_empty()
	show_ready=not full.is_empty() and (short.is_empty() or show_ready)
	var shown:=full if show_ready else short
	var quota:=5
	var pitch:=117 if p.large_type else 101
	var count:=ceili(shown.size()/float(quota))
	page=clampi(page,0,maxi(0,count-1))
	var visible:=mini(quota,shown.size()-page*quota)
	var foot:=121+maxi(1,visible)*pitch
	L.open(p,"" if split else ("已备齐" if show_ready else "待补货"),980,foot+103,1284,foot+103)
	if split:
		for n in 2:
			var title:="已备齐  %d"%full.size() if n else "待补货  %d"%short.size()
			var tab:=L.button(p,title,"market/gaps:0:"+str(n),42+n*198,17,185,false,68,25 if n==int(show_ready) else 20)
			L.mark(tab,n==int(show_ready))
			if n==int(show_ready): tab.add_theme_font_override("font",T.story())
	p._line(94)
	p.set_meta("stock_return","gaps:%d:%d"%[page,int(show_ready)] if page or (show_ready and split) else "gaps")
	if not shown:
		L.label(p,"还没有要备的货。",49,127,643,67,23,T.SOFT)
	for i in visible:
		var row:Dictionary=shown[page*quota+i]
		var middle:=108+pitch*i+(pitch>>1)
		var side:=87 if p.large_type else 73
		L.icon(p,row.kind,47,middle-(side>>1),side)
		var name:String=p.s.inv.info(row.kind).name
		var item:=L.label(p,name,148,middle-(46 if row.q>1 else 28),274,56,24 if name.length()<=8 else 20)
		if row.q>1: L.label(p,"品质 ≥ %d"%row.q,149,middle+8,251,43,18,T.SOFT)
		var pending:int=row.need-row.uncovered
		var details:=arrivals(row.arrivals,p.s.day.day)
		var y:=middle if details.is_empty() else middle-17
		var meter:=Node2D.new()
		p.card.add_child(meter)
		meter.position=Vector2(L.col(p,427),y)
		var width:=360 if show_ready else 201
		meter.draw.connect(_draw_meter.bind(meter,L.col(p,width),row.usable,row.target))
		L.right(p,"%d / %d"%[row.usable,row.target],437+width,y-27,133,54,20,T.SOFT)
		var status:="已齐"
		if row.uncovered:
			status="缺 %d"%row.uncovered
			L.right(p,status,778,middle-34,152,68,29,T.RUST)
		elif pending:
			status="待领取" if row.arrivals.keys().max()<=p.s.day.day else "待入库"
			L.right(p,status,778,middle-34,152,68,23,T.GOLD)
		if details!="": L.label(p,details,425,middle+3,382,46,17,T.SOFT)
		item.accessibility_name="%s，最低品质 %d，可用 %d，目标 %d，%s。%s"%[name,row.q,row.usable,row.target,status,details]
	p._line(foot)
	L.button(p,"柜台","market/counter",39,foot+20,134)
	L.pager(p,"market/gaps:",page,count,":"+str(int(show_ready)),307,foot+20)
	L.button(p,"调整目标","market/goals",746,foot+18,190,true,60).set_meta("entry",true)

static func arrivals(schedule:Dictionary,today:int)->String:
	if schedule.is_empty(): return ""
	var date:int=schedule.keys().min()
	var text:="待领 %d 件"%schedule[date] if date<=today else "预计%s到 %d 件"%[Relative.when(date,today),schedule[date]]
	var later:=0
	for day in schedule:
		if day>date: later+=int(schedule[day])
	if later: text+="    在途 %d 件"%later
	return text

static func _draw_meter(canvas:Node2D,width:int,stock:int,goal:int)->void:
	var ratio:=clampf(float(stock)/maxi(1,goal),0.,1.)
	var color:=T.MINT if stock>=goal else T.GOLD
	var stroke:=10 if T.large else 8
	canvas.draw_rect(Rect2(0,-stroke*.5,width,stroke),Color(T.PAPER,.20))
	if ratio>0.: canvas.draw_rect(Rect2(0,-stroke*.5,width*ratio,stroke),color)
	if goal<=14:
		for n in range(1,goal):
			var x:=roundf(n*float(width)/goal)
			canvas.draw_line(Vector2(x,-stroke*.5),Vector2(x,stroke*.5),T.INK,3.)
