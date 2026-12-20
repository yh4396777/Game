extends RefCounted
const T=preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const PAGES:=["suppliers","cart","management","mobile","bulletin","mail","supply","delivery","supply_log","sleep","gate","shutter","report","retreat","shades","shop_rank","counter_stock","retail","tutorial_build"]
const FEED:=["旧城的公交又改了线。站牌背后贴着手写的发车时刻。","港务处收购木板。运货的车开不进老街，司机们得自己扛。","夜班船提前靠岸。收音机里照例报错了船名。","楼里的水管总算接通了。楼下还有人在排队借桶。"]

static func _card(p,title:String,w:int,h:int) -> void:
	p._card(title,w,h,false)
	p._line(98 if p.large_type else 83)

static func view(p,id:String,arg:String) -> void:
	var s=p.s
	var d=s.day
	var f=s.flow
	match id:
		"delivery": preload("res://ui/delivery.gd").new().setup(p,arg)
		"counter_stock":
			preload("res://ui/sale_grid.gd").new().setup(p,true)
		"tutorial_build":
			var desk:=arg=="till"
			p._choice("装好收银台" if desk else "架起薄柜","短木板 × 1    "+("废旧电子零件" if desk else "金属零件")+" × 1","安装","lesson/"+arg)
		"gate":
			var pickups:int=s.market.orders.values().filter(func(o):return o.due<=d.day).size()
			var units:int=s.inv.owned().filter(func(it):return s.inv.sellable(it)).size()
			var visits:="来客 %d 人    可售 %d 件"%[s.trade.total,units]
			if pickups: visits+="    取货 %d 单"%pickups
			p._choice("第 %d 日   %s"%[d.day,s.weather_name()],visits,"开始营业","open")
		"shutter":
			p._choice("提前打烊","已接待 %d/%d 人，剩余 %d 人。今天不能再开店。\n重要来客和到期取货仍需接待。"%[s.trade.served,s.trade.total,s.trade.total-s.trade.served],"确认打烊","shut")
		"sleep": _sleep(p)
		"retreat": p._choice("撤回店铺","归还未用的搜获物，买下的物品保留，不退款。今晚不能再出门。","确认撤回","return_now")
		"shades": p._choice("那副墨镜","铜缝的位置都没变。摊主把牌子推了过来。","买回  −3,000 G","redeem")
		"report": _report(p,f.report)

static func _report(p,r:Dictionary) -> void:
	var width:=680 if p.large_type else 522
	var row:=62 if p.large_type else 46
	var top:=113 if p.large_type else 96
	var foot:=top+6*row+54
	var button_h:=72 if p.large_type else 56
	_card(p,"第 %d 日  ·  打烊"%r.date,width,foot+button_h+25)
	var half:=floori((width-80)*.5)
	var counts:=["接待 %d 人"%r.arrived,"成交 %d 笔"%r.count,"售出 %d 件"%r.get("units",0),"完成订单 %d 笔"%r.get("completed",0)]
	for index in counts.size():
		p._label(counts[index],44+(index%2)*half,top+floori(index*.5)*row,half,row,T.px(22))
	var y:=top+row*2+14
	var rows:Dictionary=r.rows
	var total:int=rows["商品销售"]+rows["订单收入"]
	for pair in [["商品销售",rows["商品销售"]],["订单收入",rows["订单收入"]],["营业收入",total],["持有金币",r.cash]]:
		var combined:bool=pair[0]=="营业收入"
		if combined:
			p._line(y+10)
			y+=22
		var size:=T.px(25 if combined else 22)
		p._label(pair[0],44,y,half,row,size,T.PAPER if combined else T.SOFT)
		var amount:=T.money(pair[1])
		var available:=width-90-ceili(T.FONT.get_string_size(pair[0],0,-1,size).x)-20
		while size>18 and T.FONT.get_string_size(amount,0,-1,size).x>available: size-=1
		var label:Label=p._label(amount,width-44-available,y,available,row,size)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		y+=row
	var action:Button=p._btn("确认报告","ack",40,foot,width-80,true,button_h,T.px(22))
	action.set_meta("entry",true)

static func _sleep(p)->void:
	var s=p.s
	var d=s.day
	var due:int=s.market.orders.values().filter(func(o):return o.due==d.day+1).size()
	var plan:Dictionary=s.facilities.tonight(s)
	var risks:Array=s.body.forecast().causes
	var state:String=s.body.status(true)
	var lines:=[]
	if plan.running or plan.paused:
		var paused:="　暂停 %d 台"%plan.paused if plan.paused else ""
		lines.append("生产中 %d 台%s　明早完成 %d 批"%[plan.running,paused,plan.ready])
	if due: lines.append("明日到期 %d 单"%due)
	if not risks and s.market.debt>0 and d.cash>0:
		lines.append("今晚补退定金 %d G。"%mini(s.market.debt,d.cash))
	if s.flow.stage=="ready": lines.append("明早开张，开业金 100 G。")
	elif d.raid=="fresh": lines.append("今日外出机会尚未使用。")
	if s.facilities.chillers().size()>s.power.energy: lines.append("储能不足，部分冷柜今晚按常温保存。")
	if state!="": lines.append(state)
	if risks:
		lines.append("老雷「这一觉睡下去，明天可能就不用开门了。」")
		lines.append("继续睡下去会永久结束本局。")
	var px:=T.px(21)
	var width:=662 if p.large_type else 512
	var max_width:=914 if p.large_type else 686
	for note in lines:
		width=mini(max_width,maxi(width,ceili(T.story().get_string_size(note,0,-1,px).x)+94))
	var rows:=Reading.rows("\n".join(lines),width-94,px)
	var step:=T.px(35)
	var top:=115 if p.large_type else 98
	var y:=top+step*rows.size()+(20 if rows else 0)
	var button_h:=72 if p.large_type else 56
	_card(p,"第 %d 天  ·  准备睡觉"%d.day,width,y+button_h+26)
	if rows:
		var message:Label=p._label("\n".join(rows),44,top,width-88,step*rows.size(),px,T.RUST if risks else T.PAPER)
		Reading.typeset(message,px,step)
	var action_w:=252 if p.large_type else 194
	var cancel:Button=p._btn("继续活动","back",35,y,action_w,false,button_h,px)
	p._btn("仍然睡下" if risks else "确认睡眠","settle/"+("final" if risks else "safe"),width-35-action_w,y,action_w,not risks,button_h,T.px(22))
	if risks: cancel.grab_focus()
