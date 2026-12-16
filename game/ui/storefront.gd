extends RefCounted
const T=preload("res://ui/theme.gd")
const Stock=preload("res://shop/supplies.gd")
const PAGES:=["suppliers","cart","management","mobile","bulletin","mail","supply","delivery","supply_log","sleep","gate","shutter","report","retreat","shades","shop_rank","counter_stock","retail","tutorial_build"]
const FEED:=["旧城的公交又改了线。站牌背后贴着手写的发车时刻。","港务处收购木板。运货的车开不进老街，司机们得自己扛。","夜班船提前靠岸。收音机里照例报错了船名。","楼里的水管总算接通了。楼下还有人在排队借桶。"]

static func _card(p,title:String,h:=644) -> void:
	p._card(title,710 if not p.large_type else 846,h)
	p._line(88)

static func _button(p,title:String,op:String,y:int,accent:=false) -> void:
	p._btn(title,op,40,y,int(p.card.size.x)-80,accent,59,T.px(22))

static func _pages(p,index:int,n:int,action:String,y:int) -> void:
	if index>0: p._btn("上一页",action+str(index-1),42,y,160)
	if n>1: p._label("%d / %d"%[index+1,n],int(p.card.size.x/2)-24,y+8,125,43,20,T.SOFT)
	if index<n-1: p._btn("下一页",action+str(index+1),int(p.card.size.x)-201,y,160)

static func view(p,id:String,arg:String) -> void:
	var s=p.s
	var d=s.day
	var f=s.flow
	match id:
		"delivery":
			_card(p,"配送箱",731)
			var rows:Array=f.deliveries
			var pages:=maxi(1,ceili(rows.size()/6.))
			var index:=clampi(int(arg),0,pages-1)
			if rows.is_empty(): p._label("空",44,111,628,46,T.px(20),T.SOFT)
			for n in mini(6,rows.size()-index*6):
				var row:Dictionary=rows[index*6+n]
				var y:=131+n*80
				p._icon(row.kind,44,y+6,46)
				p._label(s.inv.info(row.kind).name,107,y+7,304,49,T.px(21))
				if row.eta<=d.day:
					p._btn("领取","receive/"+str(int(row.uid)),int(p.card.size.x)-291,y,105)
					if s.inv.can_restock(s,"bag") and s.inv.stockable(row):
						var stock:Button=p._btn("补货","receive_stock/"+str(int(row.uid)),int(p.card.size.x)-155,y,115)
						stock.tooltip_text="送往"+s.inv.bin_name()
				else: p._label("第 %d 日送达"%row.eta,int(p.card.size.x)-249,y,218,50,T.px(21),T.SOFT)
			_pages(p,index,pages,"page/delivery:",641)
		"counter_stock":
			_card(p,"柜台",578)
			_button(p,"薄柜","browse/shelf",134)
			_button(p,"今日委托","market/counter",212)
			_button(p,"手机","page/mobile",290)
			_button(p,"橱窗与委托","neighbours",368)
			_button(p,"取回程货" if s.coast.receipt else ("街坊生意" if f.rank<3 else "商路"),"coast",446,true)
		"tutorial_build":
			var desk:=arg=="till"
			p._choice("装好收银台" if desk else "架起薄柜","短木板 × 1    "+("废旧电子零件" if desk else "金属零件")+" × 1","安装","lesson/"+arg)
		"gate":
			var pickups:int=s.market.orders.values().filter(func(o):return o.due<=d.day).size()
			var units:int=s.inv.owned().filter(func(it):return it.loc in ["bag","shelf","kitchen"] and it.kind not in preload("res://ui/sale_grid.gd").EXCLUDED).size()
			var visits:="来客 %d 人    可售 %d 件"%[s.trade.total,units]
			if pickups: visits+="    取货 %d 单"%pickups
			p._choice("第 %d 日   %s"%[d.day,s.weather_name()],visits,"开始营业","open")
		"shutter":
			p._choice("提前打烊","送走普通顾客。重要来客和到期取货仍需接待。","确认打烊","shut")
		"sleep": _sleep(p,arg=="beef")
		"retreat": p._choice("撤回店铺","归还未用的搜获物，买下的物品保留，不退款。今晚不能再出门。","确认撤回","return_now")
		"shades": p._choice("那副墨镜","铜缝的位置都没变。摊主把牌子推了过来。","买回  −3,000 G","redeem")
		"report":
			var r:Dictionary=f.report
			p._card("第 %d 日  ·  打烊"%r.date,784,774,false)
			p._line(94)
			p._label("到店  %d 人       完成交易  %d 笔"%[r.arrived,r.count],50,114,660,53,T.px(25))
			var y:=192
			for label in f.REPORT_KEYS:
				p._label(label,50,y,320,53,T.px(23),T.SOFT)
				p._right(T.money(r.rows[label],true)+"    ",y,T.px(24),T.PAPER if r.rows[label] else T.SOFT)
				y+=54
			p._line(477)
			p._label("当日现金变化",50,498,452,54,T.px(26))
			p._right(T.money(r.net,true)+"    ",504,T.px(26),T.GOLD if r.net else T.PAPER)
			p._label("持有金币",50,559,360,45,T.px(23),T.SOFT)
			p._right(T.money(r.cash)+"    ",559,T.px(23))
			var note:=""
			for k in s.local_trade.dates:
				if s.local_trade.dates[k]==d.day:
					note=s.local_trade.BONDS[k].name+("有样料待领" if not s.local_trade.claimed.has(k) else "记下了你的手艺")
					break
			if d.day==2: note=s.local_trade.supply_hint(s)
			if note=="" and s.local_trade.missed(s): note="可补送"+s.inv.info(s.local_trade.missed(s).kind).name
			if note=="" and s.coast.receipt: note="回程货已到柜台"
			if note!="": p._label(note,50,606,671,46,T.px(17),T.GOLD)
			_button(p,"确认报告","ack",659,true)

static func _sleep(p,use_can:bool)->void:
	var s=p.s
	var d=s.day
	if s.flow.stage=="ready":
		_card(p,"第一夜",361)
		p._paragraph("明早开张，留好 100 G。首夜免餐水。",44,112,int(p.card.size.x)-88,92,T.px(22))
		_button(p,"继续活动","back",209)
		_button(p,"确认上床","settle",274,true)
		return
	var meal:bool=s.inv.count_kind("meal")>0
	var can:bool=not meal and s.inv.count_kind("beef")>0
	var water:bool=s.inv.count_kind("water")>0
	var after:int=d.night_pressure(s.inv,s.industry,meal or (can and use_can),water)
	var bill:int=s.local_trade.supper(s,use_can)
	var next:=PackedStringArray()
	var due:int=s.market.orders.values().filter(func(o):return o.due==d.day+1).size()
	var ready:int=s.facilities.units.values().filter(func(u):return u.batch and u.batch.left==1 and (u.batch.line!="catch" or s.weather_name() in ["雨天","暴雨"])).size()
	if ready: next.append("明早完成 %d 批"%ready)
	if due: next.append("明日到期 %d 单"%due)
	var skip:bool=d.raid=="fresh"
	var options:=int(can)+int(bill>0)
	var top:=248+int(skip)*56+int(not next.is_empty())*54
	_card(p,"关灯休息",top+options*70+115)
	var width:=int(p.card.size.x)-88
	var food:="口粮" if meal else ("合成牛肉" if use_can else "缺餐")
	var drink:="饮用水" if water else "缺水"
	p._label("%s    %s"%[food,drink],44,106,width-207,56,T.px(22))
	p._right("%d°C   "%d.temperature,108,T.px(21),T.RUST if d.temperature<10 else T.SOFT)
	var impact:="压力   %d → %d"%[d.pressure,after] if after!=d.pressure else "压力   %d / 5"%after
	if after==5: impact+="     直接入睡将结束本局"
	p._label(impact,44,164,width,56,T.px(22),T.RUST if after>d.pressure else T.PAPER)
	var y:=221
	if skip:
		p._label("入睡将放弃今晚夜探",44,y,width,54,T.px(20),T.RUST)
		y+=56
	if next: p._label("    ".join(next),44,y,width,54,T.px(19),T.SOFT)
	y=top
	if can:
		_button(p,"留着罐头" if use_can else "用一罐牛肉抵一餐","page/sleep" if use_can else "page/sleep:beef",y)
		y+=70
	if bill:
		var missing:=maxi(0,bill-d.cash)
		var title:="补齐餐水入睡    −%d G"%bill
		if missing: title+="    差 %d G"%missing
		else: title+="    压力 → %d"%d.night_pressure(s.inv,s.industry,true,true)
		var pay:Button=p._btn(title,"settle/"+str(bill),40,y,width,true,59,T.px(21))
		pay.disabled=missing>0
		y+=70
	p._line(y+3)
	var keep:Button=p._btn("继续活动","back",41,y+19,212,false,62,T.px(22))
	var caption:="直接入睡" if after==5 else ("照常入睡" if bill else "确认上床")
	p._btn(caption,"settle",int(p.card.size.x)-317,y+19,272,not bill,62,T.px(23))
	if after==5: keep.grab_focus()
