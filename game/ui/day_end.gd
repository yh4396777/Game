extends RefCounted
const T=preload("res://ui/theme.gd")
const L=preload("res://ui/ledger.gd")
const Statement=preload("res://shop/statement.gd")

static func render(p) -> void:
	var s=p.s
	var d=s.day
	var bill:=Statement.forecast(s)
	var meal:int=s.inv.count_kind("meal")+bill.released.get("meal",0)
	var can:bool=meal==0 and s.inv.count_kind("beef")>0
	var ate:bool=meal>0 or can and p.arg=="beef"
	var drank:bool=s.inv.count_kind("water")+bill.released.get("water",0)>0
	var change:int=-1 if ate and drank else int(not ate)+int(not drank)
	var after:=clampi(maxi(0,d.pressure+change-s.industry.recovery(s.inv,ate and drank,false))+int(d.temperature<10),0,5)
	if after==5 and s.industry.rescue(d.day,false): after=4
	L.open(p,"第 %d 天夜结"%d.day,978,720,1312,760)
	p.paint(8,Rect2(-16,97,322,330))
	L.right(p,"到访 %d 人　成交 %d 笔"%[bill.arrived,bill.count],366,25,503,53,20,T.SOFT)
	var y:=96
	for category in bill.rows:
		var amount:=int(bill.rows[category])
		L.label(p,category,338,y,270,43,21,T.SOFT)
		L.right(p,"%+d G"%amount if amount else "0 G",654,y,276,43,22,T.PAPER if amount else T.SOFT)
		y+=44
	var totals:=maxi(y+4,227)
	L.label(p,"现金变化",338,totals,238,61,22)
	L.right(p,"%+d G"%bill.change,605,totals,325,61,30,T.GOLD)
	L.label(p,"结余",338,totals+62,272,47,22,T.SOFT)
	L.right(p,"%d G"%bill.cash,605,totals+62,325,47,24)
	var note:=PackedStringArray()
	if bill.due: note.append("含付租及退款 %d G"%bill.due)
	if bill.unpaid: note.append("仍欠 %d G"%bill.unpaid)
	if bill.late: note.append("%d 单违约，声望 %d → %d"%[bill.late,d.rep,bill.rep])
	if note: L.label(p,"　".join(note),42,477,893,50,20,T.RUST)
	var y2:=544 if not p.large_type else 558
	if can: L.button(p,"留着罐头" if ate else "用罐头顶一餐","supper_can",42,403,257,false,54,22)
	for n in 2:
		var have:=ate if n==0 else drank
		var kind:="water" if n else ("beef" if can else "meal")
		L.icon(p,kind,45+208*n,y2,52)
		var food:=("牛肉 −1" if can else "口粮 −1") if ate else "缺餐"
		L.label(p,food if n==0 else ("饮用水 −1" if drank else "缺水"),101+208*n,y2,156,54,24,T.PAPER if have else T.RUST)
	var pressure:="压力 %d → %d"%[d.pressure,after]+("　店主撤离" if after==5 else "")
	if d.temperature<10: L.label(p,"%d°C 低温"%d.temperature,461,y2,142,54,20,T.RUST)
	L.right(p,pressure,605,y2,325,54,26,T.RUST if after>d.pressure else T.PAPER)
	var foot:=int(p.card.size.y)-89
	p._line(foot-18)
	var back:=L.button(p,"卸货","back",42,foot,121)
	L.button(p,"交货箱","market/counter",181,foot,152)
	L.button(p,"浇灌","industry/fields",363,foot,117)
	L.button(p,"确认夜结" if after==5 else "进入下一天","settle",663,foot,267,true)
	if after==5 or bill.late: back.grab_focus()
