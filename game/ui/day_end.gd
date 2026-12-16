extends RefCounted
const T=preload("res://ui/theme.gd")
const Statement=preload("res://shop/statement.gd")

static func render(p) -> void:
	var s=p.s
	var d=s.day
	var bill:=Statement.forecast(s)
	var px:=29 if p.large_type else 23
	var can: bool=s.inv.count_kind("meal")==0 and s.inv.count_kind("beef")>0
	var ate: bool=s.inv.count_kind("meal")>0 or can and p.arg=="beef"
	var drank: bool=s.inv.count_kind("water")>0
	var change: int=-1 if ate and drank else int(not ate)+int(not drank)
	var after:=clampi(maxi(0,d.pressure+change-s.industry.recovery(s.inv,ate and drank,false))+int(d.temperature<10),0,5)
	if after==5 and s.industry.rescue(d.day,false): after=4
	p._card("第 %d 天结束"%d.day,807,801)
	p._label("当日顾客　%d 人"%bill.arrived,48,106,314,53,px)
	p._label("完成交易　%d 笔"%bill.count,435,106,315,53,px)
	var y:=181
	for category in bill.rows:
		var amount:=int(bill.rows[category])
		p._label(category,49,y,321,46,px,T.SOFT)
		T.label(p.card,"%+d G"%amount if amount else "0 G",Rect2(410,y,345,46),px,T.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
		y+=47
	p._line(y+8)
	p._label("现金变化　%+d G"%bill.change,47,y+22,363,55,px)
	T.label(p.card,"结余　%d G"%bill.cash,Rect2(413,y+22,342,55),px+3,T.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var note: Array[String]=[]
	if bill.due: note.append("含付租及退款 %d G"%bill.due)
	if bill.unpaid: note.append("仍欠 %d G"%bill.unpaid)
	if bill.late: note.append("%d 单违约，声望 −%d"%[bill.late,mini(d.rep,bill.late*6)])
	if note: p._label("　".join(note),48,y+68,712,43,21,T.RUST)
	if can: p._btn("留着罐头" if ate else "用罐头顶一餐","supper_can",37,559,269,false,49,22)
	var food := ("牛肉 −1" if can else "口粮 −1") if ate else "缺餐"
	var drink := "饮用水 −1" if drank else "缺水"
	var pressure: String="压力 %d → %d"%[d.pressure,after]
	if after==5: pressure+="　店主撤离"
	if d.temperature<10: pressure+="　%d°C"%d.temperature
	p._label("　".join([food,drink,pressure]),48,609,710,58,px-2,T.RUST if after>d.pressure else T.PAPER)
	p._line(684)
	p._btn("卸货","back",35,710,129,false,56,px)
	p._btn("交货箱","market/counter",168,710,156,false,56,px)
	p._btn("浇灌","industry/fields",328,710,120,false,56,px)
	p._btn("进入下一天" if after<5 else "确认夜结","settle",501,710,261,true,56,px)
