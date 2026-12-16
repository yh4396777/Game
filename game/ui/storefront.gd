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
	p._label("%d / %d"%[index+1,n],int(p.card.size.x/2)-24,y+8,125,43,20,T.SOFT)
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
			p._label("空" if rows.is_empty() else "共 %d 件"%rows.size(),44,111,628,46,T.px(20),T.SOFT)
			for n in mini(6,rows.size()-index*6):
				var row:Dictionary=rows[index*6+n]
				var y:=177+n*73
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
			_card(p,"柜台",434)
			_button(p,"薄柜","browse/shelf",134)
			_button(p,"今日委托","market/counter",212)
			_button(p,"手机","page/mobile",290)
		"tutorial_build":
			var desk:=arg=="till"
			p._choice("装好收银台" if desk else "架起薄柜","短木板 × 1    "+("废旧电子零件" if desk else "金属零件")+" × 1","安装","lesson/"+arg)
		"gate":
			var pickups:int=s.market.orders.values().filter(func(o):return o.due<=d.day).size()
			var units:int=s.inv.owned().filter(func(it):return it.loc in ["bag","shelf","kitchen"] and it.kind not in preload("res://ui/sale_grid.gd").EXCLUDED).size()
			p._choice("翻开营业牌","%s    来客 %d 人    到期 %d 单    可售 %d 件\n最后一人离开后打烊。"%[s.weather_name(),s.trade.total,pickups,units],"开始营业","open")
		"shutter":
			p._choice("提前打烊","结束普通接待。必要剧情与到期取货仍须处理，已经完成的交易保留。","确认打烊","shut")
		"sleep":
			var skip:bool=d.raid=="fresh"
			var intro:bool=f.stage=="ready"
			_card(p,"第一夜" if intro else "关灯休息",502)
			var food:= "口粮" if s.inv.count_kind("meal")>0 else ("合成牛肉" if arg=="beef" else "缺餐")
			var drink:="饮用水" if s.inv.count_kind("water") else "缺水"
			var body:="首夜不扣餐水。明早开张，保留 100 G 开业金。" if intro else ("今晚还没出门，睡下将放弃本次夜探。\n" if skip else "")+"%s   /   %s     室温 %d°C     压力 %d / 5\n睡醒后结算生产和配送。"%[food,drink,d.temperature,d.pressure]
			p._paragraph(body,44,123,int(p.card.size.x)-90,163,T.px(22))
			if not intro and s.inv.count_kind("meal")==0 and s.inv.count_kind("beef")>0:
				_button(p,"留着罐头" if arg=="beef" else "用一罐合成牛肉抵一餐","page/sleep" if arg=="beef" else "page/sleep:beef",302)
			_button(p,"确认上床","settle",388,true)
		"retreat": p._choice("撤回店铺","本趟新取的物资退回原处，已付款项不会退还。今天不能再次出门。","确认撤回","return_now")
		"shades": p._choice("那副墨镜","铜缝的位置都没变。摊主把牌子推过来，开价 3,000 G。","买回  −3,000 G","redeem")
		"report":
			var r:Dictionary=f.report
			p._card("第 %d 日  ·  打烊"%r.date,784,774,false)
			p._line(94)
			p._label("到店  %d 人       完成交易  %d 笔"%[r.arrived,r.count],50,114,660,53,T.px(25))
			var y:=192
			for label in r.rows:
				p._label(label,50,y,320,53,T.px(23),T.SOFT)
				p._right("%+d G    "%r.rows[label],y,T.px(24))
				y+=54
			p._line(477)
			p._label("当日现金变化",50,498,452,54,T.px(26))
			p._right("%+d G    "%r.net,504,T.px(26),T.GOLD)
			p._label("持有金币",50,559,360,45,T.px(23),T.SOFT)
			p._right("%d G    "%r.cash,559,T.px(23))
			_button(p,"确认报告","ack",659,true)
