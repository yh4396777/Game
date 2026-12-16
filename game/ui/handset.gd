extends Control
## 实体外壳只有一张底片。屏幕、图标、未读标记、拨号和侧键均来自当前存档。
const T=preload("res://ui/theme.gd")
const Stock=preload("res://shop/supplies.gd")
const Phone=preload("res://shop/terminal.gd")
const Housing=preload("res://art/mobile.png")
const Coast=preload("res://art/far.png")
const SOURCES={
	"旧城食品":["meal","water","beef","cup","coffee","cigar","beer"],
	"港口五金":["metal","wood","screw","pipe","seal","wax","cord","spring"],
	"城南回收":["flashlight","electronic","energy","cap","lens","wire","coil","cell","bulb","scrap_radio"],
	"温室合作社":["grain_seed","leaf_seed","grape_seed","filter","raw"],
	"旧街制衣":["cloth","gloves","boots","raincoat","oilskin","umbrella"]}
const APPS=[
	["邮件","page/mail"],["电话","phone"],["日志","page/bulletin"],
	["商品订购","page/suppliers"],["已订购","page/supply_log"],["设施商城","shop/shop"],
	["扩建","shop/expand"],["店铺升级","page/shop_rank"],["员工","industry/staff"],
	["技能","skills"],["生产","industry/queue"],["制衣寄修","desk/rack"]]
const SEA=Color("a8c5bc")
const SUN=Color("efb469")
const DARK=Color("0d1b20")
const DIM=Color("768f91")
const DISPLAY=Rect2(63,103,487,607)
const PAGES=["suppliers","cart","management","mobile","bulletin","mail","supply","supply_log","shop_rank","phone"]
var p
var s
var f
var screen:Control
var digits:=""
var number:Label
var font_px:int
var bezel:Control
var buttons:=[]
var moving:=false
var grab:=Vector2.ZERO

func setup(host) -> void:
	p=host
	s=p.s
	f=s.flow
	font_px=24 if p.large_type else 21
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_STOP
	bezel=Control.new()
	add_child(bezel)
	bezel.position=p.get_meta("handset_at",Vector2(822,10))
	bezel.size=Vector2(636,882)
	bezel.draw.connect(_body)
	screen=Control.new()
	bezel.add_child(screen)
	screen.position=DISPLAY.position
	screen.size=DISPLAY.size
	screen.clip_contents=true
	screen.draw.connect(_glass)
	var header:String={"suppliers":"商品订购","cart":"购物清单","management":"经营管理","mobile":"FOGNET","mail":"短信","phone":"电话","supply_log":"已订购","bulletin":"港区日志","shop_rank":"店铺","supply":"订购"}.get(p.page,"")
	_text(header,18,6,186,37,20,SEA)
	_text("第 %d 日"%s.day.day if p.page=="mobile" else "第 %d 日    %02d:00"%[s.day.day,s.day.hour],188,6,193,37,20,SEA,2)
	match p.page:
		"mobile": _home()
		"management":
			for i in 4:
				var app:Array=APPS[8+i]
				_button(app[0],app[1],Rect2(20,78+i*102,447,82))
			_button("旧物与陈设","build",Rect2(20,500,447,77))
		"phone": _dial()
		"mail": _messages()
		"bulletin": _journal()
		"supply","supply_log": _shop()
		"cart": _cart()
		"suppliers": _suppliers()
		"shop_rank": _rank()
	for n in 3:
		var cmd:String=["back","page/mobile","phone_close"][n]
		var b:=T.button(bezel,["返回","主页","收起"][n],Rect2(171+n*95,752,79,38),p.command.emit.bind(cmd),false,18)
		b.accessibility_name=b.text
		b.add_theme_color_override("font_color",Color("cabba3"))
		_wire(b,cmd)
	if not p.quiet_motion and not p.get_meta("handset_shown",false):
		var end:=bezel.position.y
		bezel.position.y+=60
		bezel.modulate.a=.2
		var tween:=create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(bezel,"position:y",end,.21)
		tween.tween_property(bezel,"modulate:a",1.,.16)
	p.set_meta("handset_shown",true)

func _draw() -> void:
	draw_rect(Rect2(0,0,1600,900),Color("04080cc4") if T.deep else Color("04080c7c"))
	T.shade(self,Rect2(586,-120,1080,1210),Vector2(.5,.55),.92)

func _body() -> void:
	bezel.draw_texture_rect(Housing,Rect2(Vector2.ZERO,bezel.size),false,Color("d5d7d7"))

func _glass() -> void:
	screen.draw_rect(Rect2(Vector2.ZERO,screen.size),DARK)
	if p.page=="mobile":
		screen.draw_texture_rect(Coast,Rect2(0,44,487,134),false,Color("9dafaf"))
		for y in 134:
			screen.draw_line(Vector2(0,44+y),Vector2(487,44+y),Color(DARK,.23+.75*pow(y/134.,2)),1.)
		screen.draw_rect(Rect2(0,44,487,132),Color("00171e3a"))
	for y in range(0,607,4): screen.draw_line(Vector2(0,y),Vector2(487,y),Color("a3c1b809"))
	for x in 4: screen.draw_rect(Rect2(401+5*x,31-4*(x+1),3,4*(x+1)),SEA)
	screen.draw_rect(Rect2(435,17,28,14),SEA,false,1.5)
	screen.draw_rect(Rect2(438,20,19,8),SEA)
	screen.draw_rect(Rect2(464,21,2,6),SEA)
	screen.draw_line(Vector2(12,44),Vector2(475,44),Color(SEA,.29),1.)

func _text(body:String,x:int,y:int,w:int,h:int,px:int,tint:=T.PAPER,align:=0) -> Label:
	var label:=T.label(screen,body,Rect2(x,y,w,h),px,tint,align)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return label

func _wire(b:Button,cmd:String) -> void:
	b.set_meta("intent",cmd)
	b.add_theme_stylebox_override("focus",T.box(Color("ffc5790f"),SUN,1,5))
	b.set_meta("custom_focus",true)
	b.focus_entered.connect(p._focus_tick)
	b.mouse_entered.connect(p._hover.bind(b))
	p._choices.append(b)

func _button(title:String,cmd:String,rect:Rect2,accent:=false,px:=0) -> Button:
	var fn:Callable=_press.bind(cmd.substr(4)) if cmd.begins_with("pad:") else p.command.emit.bind(cmd)
	var b:=T.button(screen,title,rect,fn,false,font_px if px==0 else px)
	_wire(b,cmd)
	if accent:
		b.add_theme_color_override("font_color",SUN)
		b.add_theme_stylebox_override("normal",T.box(Color("f3ae5709"),Color(SUN,.4),1,4))
	else: b.add_theme_stylebox_override("normal",T.box(Color("a8c5bc09"),Color(SEA,.14),1,4))
	return b

func _home() -> void:
	_text("%02d:00"%s.day.hour,23,48,241,76,51)
	_text("%s    %d°C"%[s.weather_name(),s.day.outside],249,64,215,45,23,T.PAPER,2)
	var sub:String="Lv.%d  %s"%[s.shop_level(),s.trade.LEVELS[s.shop_level()]]
	if s.away(): sub=s.harbor.title()
	_text(sub,24,115,298,42,font_px,SEA)
	_text("%d G"%s.day.cash,312,115,149,42,font_px,SUN,2)
	var ids:=[7,5,3,1,0,2]
	if f.stage!="trading": ids=[0,2,4]
	elif s.away(): ids=[0,2]
	for n in ids.size():
		var id:int=ids[n]
		var title:String=APPS[id][0]
		var cmd:String=APPS[id][1]
		var b:=_button("",cmd,Rect2(15+n%3*154,169+floori(n/3.)*107,147,99))
		b.accessibility_name=title
		b.draw.connect(_icon.bind(b,id))
		buttons.append(b)
	if ids.size()==6:
		_text("FOGNET    /    雾港商业网",20,398,434,48,18,SEA)
		var summary:String=f.objective(s)
		if s.day.shop=="open": summary="已接待 %d / %d 人"%[s.trade.served,s.trade.total]
		elif f.deliveries.any(func(row):return row.eta<=s.day.day): summary="今日配送已到，请到一楼取货。"
		elif s.day.day>=2 and not f.flags.has("reply"): summary="阿莫斯发来一条短信"
		_text(summary,19,455,447,61,font_px)
		_text("压力 %d / 5     店内 %d°C"%[s.day.pressure,s.day.temperature],19,526,444,51,font_px,SEA)
	if f.stage!="trading":
		_text(f.objective(s),35,316,414,134,font_px,SEA)
		if f.stage=="setup" and not f.flags.has("prints"):
			_button("收银台与薄柜蓝图  ·  待领取","page/supply_log",Rect2(22,466,441,68),true)
	elif s.away():
		if s.records.near(s,s.harbor.area): _button("唱片匣","records",Rect2(18,305,451,72))
		_button("本趟撤回…","page/retreat",Rect2(18,497,451,72))

func _icon(b:Button,id:int) -> void:
	var ink:=SUN if b.has_focus() or b.is_hovered() else SEA
	b.draw_set_transform(Vector2(73,32))
	var r:=Rect2(-20,-15,40,30)
	match id:
		0:
			b.draw_rect(r,ink,false,2)
			b.draw_polyline(PackedVector2Array([Vector2(-20,-15),Vector2(0,1),Vector2(20,-15)]),ink,2,true)
		1:
			for j in 9: b.draw_circle(Vector2((j%3-1)*14,(floori(j/3.)-1)*14),3.4,ink)
		2:
			b.draw_rect(Rect2(-14,-18,30,36),ink,false,2)
			for y in [-11,0,11]: b.draw_line(Vector2(-19,y),Vector2(-10,y),ink,2)
			for y in [-9,-2,5]: b.draw_line(Vector2(-4,y),Vector2(10,y),ink,2)
		3,4:
			b.draw_rect(Rect2(-18,-9,36,26),ink,false,2)
			if id==3: b.draw_arc(Vector2(0,-9),9,PI,TAU,24,ink,2,true)
			else:
				b.draw_line(Vector2(-18,-10),Vector2(-10,-18),ink,2,true)
				b.draw_line(Vector2(18,-10),Vector2(10,-18),ink,2,true)
				b.draw_line(Vector2(-10,-18),Vector2(10,-18),ink,2)
				b.draw_line(Vector2(0,-18),Vector2(0,0),ink,2)
		5:
			b.draw_rect(r,ink,false,2)
			b.draw_rect(Rect2(-13,-8,11,15),ink,false,2)
			b.draw_line(Vector2(6,-16),Vector2(6,2),ink,2)
		6:
			for j in 4:
				b.draw_set_transform(Vector2(73,32),j*PI/2)
				b.draw_polyline(PackedVector2Array([Vector2(-5,-17),Vector2(-17,-17),Vector2(-17,-5)]),ink,2)
				b.draw_line(Vector2(-17,-17),Vector2(-4,-4),ink,2,true)
		7:
			b.draw_rect(Rect2(-16,-4,32,20),ink,false,2)
			b.draw_rect(Rect2(-20,-15,40,10),ink,false,2)
			for x in [-11,0,11]: b.draw_line(Vector2(x,-15),Vector2(x,-4),ink,2)
			b.draw_rect(Rect2(-5,3,10,13),ink,false,2)
		8:
			for x in [-10,10]:
				b.draw_circle(Vector2(x,-9),7,ink,false,2,true)
				b.draw_arc(Vector2(x,13),10,PI,TAU,20,ink,2,true)
		9:
			for j in 3:
				var pt:=Vector2((j-1)*15,14 if j!=1 else -14)
				b.draw_line(Vector2(0,3),pt,ink,2,true)
				b.draw_circle(pt,5,ink)
		10:
			b.draw_circle(Vector2.ZERO,13,ink,false,2,true)
			b.draw_circle(Vector2.ZERO,5,ink)
			for j in 8:
				var u:=Vector2.UP.rotated(j*PI/4.)
				b.draw_line(u*13,u*19,ink,4,true)
		11:
			b.draw_arc(Vector2(-9,0),7,0,PI,16,ink,2,true)
			b.draw_polyline(PackedVector2Array([Vector2(-15,0),Vector2(-15,15),Vector2(15,15),Vector2(15,-13),Vector2(-15,-13),Vector2(-15,0)]),ink,2,true)
			for x in [-6,1,8]: b.draw_line(Vector2(x,-5),Vector2(x+4,-5),ink,2)
	b.draw_set_transform(Vector2.ZERO)
	T.text(b,APPS[id][0],0,81,font_px,ink if b.has_focus() else T.PAPER,147,1)
	if (id==0 and s.day.day>=2 and not f.flags.has("reply")) or (id==4 and (not f.deliveries.is_empty() or f.stage=="setup" and not f.flags.has("prints"))):
		b.draw_circle(Vector2(108,17),5,SUN)

func _messages() -> void:
	_button("系统通知" if p.arg!="notices" else "阿莫斯","page/mail:notices" if p.arg!="notices" else "page/mail",Rect2(299,60,170,52))
	if p.arg=="notices":
		_text("系统通知",21,62,265,52,28)
		var notes:=[]
		if f.flags.has("prints"): notes.append("开业蓝图已领取。收银台和薄柜各一份。")
		if f.flags.has("port"): notes.append("已保存港口供货人   5730914")
		var ready:int=f.deliveries.filter(func(row):return row.eta<=s.day.day).size()
		if ready: notes.append("%d 件已送到一楼配送箱。"%ready)
		if ready<f.deliveries.size(): notes.append("另有 %d 件配送中。"%(f.deliveries.size()-ready))
		if s.market.flags.has("coffee_result"):
			notes.append("早班咖啡已签收，尾款 260 G 已结清。" if s.market.flags.coffee_result=="kept" else "未交咖啡，定金按原单退还。")
		if s.day.day in [16,17]: notes.append("港口封航，新订单改到第 18 日。")
		_text("暂无通知。" if notes.is_empty() else "\n\n".join(notes),21,122,445,370,font_px,SEA)
		if not s.away(): _button("已订购","page/supply_log",Rect2(17,509,454,70))
		return
	_text("阿莫斯",21,62,265,52,28)
	if s.day.day<2:
		_text("还没收到短信。",22,137,435,59,font_px,SEA)
		return
	_text("听说你开店了？你确定自己知道怎么跟顾客说话？",22,122,440,116,font_px)
	if not f.flags.has("reply"):
		for i in 3: _button(f.AMOS[i],"sms/"+str(i),Rect2(17,299+i*91,454,77))
	else:
		_text(f.AMOS[int(f.flags.reply)],22,245,439,85,font_px,SUN,2)
		_text("还是那副臭脾气。港口供货人 5730914，报我的名字。",22,344,437,126,font_px)
		if not s.away(): _button("拨打  5730914","register_port",Rect2(17,503,454,70),true)

func _journal() -> void:
	var season:String=["春","夏","秋","冬"][floori((s.day.day-1)/14.)%4]
	_text("%s季   ·   %s    %d°C"%[season,s.weather_name(),s.day.outside],20,60,440,48,26)
	var entries:Array=s.day.log.duplicate()
	entries.reverse()
	var news:String=preload("res://ui/storefront.gd").FEED[(s.day.day-1)%4]
	if s.day.day in [16,17]: news="断桥封航，港口新单第 18 日送达。食堂还差 %d 瓶水。"%maxi(0,2-s.market.given)
	elif s.day.day==15: news="暴雨将至，食堂在收饮用水。"
	elif s.day.demand!="": news="街坊在找%s，店里的货架还放得下吗？"%s.inv.info(s.day.demand).name
	elif s.weather_name()=="酸雨": news="屋顶排水口泛起黄沫。今天暂不收集雨水。"
	elif s.weather_name()=="浓雾": news="灯塔每隔一分钟响一次。堤上能见度很低。"
	elif s.weather_name() in ["雨天","暴雨"]: news="雨带经过旧城。屋顶的水槽可以接雨了。"
	_text(news,21,117,443,108,font_px,SEA)
	var index:=clampi(int(p.arg),0,maxi(0,entries.size()-1))
	if not entries.is_empty():
		_text(entries[index],22,241,445,132,font_px)
		if index<entries.size()-1: _button("前一条","page/bulletin:"+str(index+1),Rect2(18,375,216,52))
		if index>0: _button("后一条","page/bulletin:"+str(index-1),Rect2(251,375,216,52))
	if f.flags.has("lost"): _text("墨镜   "+("已找回" if s.wearing_glasses() else "黑市开价 3,000 G。"),22,443,443,53,font_px,SEA)
	_button("翻阅手记","journal",Rect2(18,510,450,64))

func _rank() -> void:
	_text("Lv.%d    %s"%[f.rank,s.trade.LEVELS[f.rank]],21,80,446,56,28)
	_text("%d G     每日 %d–%d 位顾客"%[s.day.cash,f.rank+2,f.rank+3],21,131,442,44,font_px,SUN)
	if f.rank<7:
		var next:String=["","供应商与横向扩建","屋顶与地下室","三楼","楼层扩建与更多熟客","后院扩建","每日九至十位顾客"][f.rank]
		_text("下一级   "+next,22,172,441,42,20,SEA)
	_button("建筑扩建","shop/expand",Rect2(17,303,218,58))
	_button("经营管理","page/management",Rect2(252,303,218,58))
	if f.rank<7: _button("升为%s   −%d G"%[s.trade.LEVELS[f.rank+1],f.COST[f.rank+1]],"upgrade_shop/"+str(f.rank),Rect2(17,222,454,69))
	var offer:Dictionary=s.inv.bag_offer()
	_text("随身包   ·   上限 %d kg"%(s.inv.limit()/1000),21,361,440,63,font_px,SEA)
	if not offer.is_empty(): _button("%s   %d kg   −%d G"%[offer.name,offer.kg,offer.price],"upgrade_pack/"+str(s.inv.bag_tier),Rect2(17,454,454,69))

func _suppliers() -> void:
	var basket:Array=p.get_meta("cart",[])
	_button("清单 %d"%basket.size(),"page/cart",Rect2(17,61,215,55))
	_button("已订购","page/supply_log",Rect2(249,61,220,55))
	if f.rank<2:
		_text("Lv.2  开通供应商",20,174,444,58,25,SUN)
		_text("开业蓝图和到货记录在「已订购」里。",20,249,433,130,font_px)
		_button("前往店铺升级","page/shop_rank",Rect2(17,459,450,71))
		return
	for i in SOURCES.size():
		var vendor:String=SOURCES.keys()[i]
		_button(vendor+"    ·    %d 种"%SOURCES[vendor].size(),"supplier/"+str(i),Rect2(17,132+i*76,452,66))
	_button("全部商品","supplier/all",Rect2(17,520,452,67),true)

func _shop() -> void:
	if f.stage!="trading":
		_text("开业准备  /  永久蓝图",23,81,435,66,27)
		_text("收银台     短木板、旧电子零件\n薄柜         短木板、金属零件",23,173,446,150,font_px,SEA)
		if f.stage=="setup" and not f.flags.has("prints"): _button("领取两张蓝图   ·   0 G","lesson/prints",Rect2(18,421,450,77),true)
		else: _text("已领取" if f.flags.has("prints") else "回店后可以领取。",23,416,426,84,font_px)
		return
	var cart:bool=p.page=="supply"
	var rows:Array=Stock.STOCK.keys() if cart else f.deliveries
	var vendor:int=p.get_meta("supplier_index",-1)
	if cart and vendor>=0: rows=SOURCES.values()[vendor]
	var count:=5 if cart else 4
	if not cart:
		_button("已解锁蓝图","shop/unlocked",Rect2(17,449,219,59))
		_button("已安装设备","shop/owned",Rect2(249,449,218,59))
	var page_count:=maxi(1,ceili(rows.size()/float(count)))
	var index:=clampi(int(p.arg),0,page_count-1)
	_text("%d G"%s.day.cash,17,52,141,57,22,SUN)
	_button("已订购" if cart else "去订购","page/supply_log" if cart else "page/supply",Rect2(166,56,144,50))
	var basket:Array=p.get_meta("cart",[])
	_button("清单 %d"%basket.size() if cart else "收纳设施","page/cart" if cart else "shop/stored",Rect2(324,56,146,50))
	if rows.is_empty(): _text("还没有在途货物。",21,190,426,58,font_px)
	for n in mini(count,rows.size()-index*count):
		var row=rows[index*count+n]
		var kind:String=row if cart else row.kind
		var y:=120+n*81
		var icon:=Control.new()
		screen.add_child(icon)
		icon.position=Vector2(16,y+8)
		icon.draw.connect(func(): preload("res://ui/icons.gd").draw_item(icon,kind,Rect2(0,0,50,50)))
		_text(s.inv.info(kind).name,78,y,217,68,font_px)
		if cart:
			var b:=_button("＋  %d G"%Stock.STOCK[kind],"add_cart/"+kind,Rect2(300,y+4,168,60))
			b.accessibility_name="加入清单 "+s.inv.info(kind).name+" %d G"%Stock.STOCK[kind]
			b.tooltip_text=s.facilities.tracked_hint(s,kind)
		else: _text("已到配送箱" if row.eta<=s.day.day else "第 %d 日达"%row.eta,282,y,179,66,font_px,SEA,2)
	if index>0: _button("上一页","page/"+p.page+":"+str(index-1),Rect2(17,536,127,53))
	if index<page_count-1: _button("下一页","page/"+p.page+":"+str(index+1),Rect2(342,536,127,53))
	_text("第%d日达  %d/%d"%[Stock.arrival(s),index+1,page_count] if cart else "%d / %d"%[index+1,page_count],146,530,194,62,20,SEA,1)

func _cart() -> void:
	var basket:Array=p.get_meta("cart",[])
	var groups:={}
	var total:=0
	for kind in basket:
		total+=int(Stock.STOCK[kind])
		groups[kind]=int(groups.get(kind,0))+1
	var names:=groups.keys()
	var last:=maxi(0,ceili(names.size()/4.)-1)
	var index:=clampi(int(p.arg),0,last)
	_button("继续选购","page/supply:"+str(p.get_meta("catalog_page",0)),Rect2(16,55,168,56))
	_text("余额 %d G"%s.day.cash,195,57,269,55,font_px,SUN,2)
	if basket.is_empty():
		_text("清单是空的。",21,173,423,56,font_px,SEA)
		return
	for n in mini(4,names.size()-index*4):
		var kind:String=names[index*4+n]
		var y:=121+n*69
		_text("%s × %d"%[s.inv.info(kind).name,groups[kind]],17,y,242,59,font_px)
		_text("%d G"%(groups[kind]*Stock.STOCK[kind]),257,y,109,59,font_px,SEA,2)
		_button("减一","remove_cart/"+kind,Rect2(379,y,94,58),false,20)
	if index>0: _button("上一页","page/cart:"+str(index-1),Rect2(17,404,167,45))
	if index<last: _button("下一页","page/cart:"+str(index+1),Rect2(299,404,167,45))
	var eta:=Stock.arrival(s)
	_text(("封航改期   " if eta>s.day.day+1 else "")+"第 %d 日送达一楼配送箱"%eta,19,453,452,49,font_px,SEA)
	_button("确认订购    %d 件    −%d G"%[basket.size(),total],"checkout/"+str(f.supply_serial),Rect2(18,512,451,73),true)

func _dial() -> void:
	digits=p.arg
	if Phone.contacts().has(digits):
		var who:Dictionary=Phone.contacts()[digits]
		_text(who.name,21,68,448,55,27)
		_text(who.line,21,130,438,93,font_px,SEA)
		var j:=0
		for kind in who.stock:
			var o:Dictionary=Phone.quote(s,digits,kind)
			var b:=_button("%s    %d G"%[s.inv.info(kind).name,o.price],"order_call/%s:%s:%d"%[digits,kind,s.day.day],Rect2(18,249+j*85,450,67))
			b.tooltip_text=o.reason
			if o.reason!="":
				b.disabled=true
				b.text=s.inv.info(kind).name+"    "+o.reason
			j+=1
		if digits=="05":
			_button("查看船期和托运柜","market/freight",Rect2(18,265,450,67))
			if not s.market.partners.is_empty(): _button("街坊批购","market/buyers",Rect2(18,350,450,67))
		_button("挂断","phone",Rect2(18,515,450,65),true)
		return
	number=_text("输入号码",19,56,449,62,29,SEA,1)
	if f.flags.has("port"):
		_button("港口供货人    5730914","pad:5730914",Rect2(17,60,248,50),false,19)
		number.position.x=266
		number.size.x=206
		number.add_theme_font_size_override("font_size",22)
	for i in 6:
		var code:="0"+str(i+1)
		var b:=_button(code+"  "+str(Phone.contacts()[code].name),"pad:"+code,Rect2(17,127+i*62,243,56),false,19)
		b.accessibility_name=b.text
	for i in 12:
		var key:String="123456789*0#"[i]
		_button(key,"pad:"+key,Rect2(276+66*(i%3),127+floori(i/3.)*94,59,86),false,28)
	_button("拨打","pad:#",Rect2(17,519,215,65),true)
	_button("挂断","back",Rect2(249,519,218,65))

func _press(value:String) -> void:
	p.sound.cue("dial")
	if value=="#":
		if Phone.contacts().has(digits): p.command.emit("phone/"+digits)
		elif digits=="5730914" and f.flags.has("reply"): p.command.emit("register_port")
		else: number.text="查无此号"; digits=""
		return
	if value=="*": digits=digits.left(-1)
	elif value.length()>1: digits=value
	else: digits=("" if digits.length()>=7 else digits)+value
	number.text=digits+"  _"

func _input(ev:InputEvent) -> void:
	if not is_visible_in_tree(): return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		get_viewport().set_input_as_handled()
		p.command.emit("back")
		return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		if ev.pressed and Rect2(80,27,453,70).has_point(ev.position-bezel.position):
			moving=true
			grab=ev.position-bezel.position
			get_viewport().set_input_as_handled()
		elif not ev.pressed and moving:
			moving=false
			p.set_meta("handset_at",bezel.position)
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseMotion and moving:
		bezel.position=(ev.position-grab).clamp(Vector2(0,0),Vector2(964,18))
		get_viewport().set_input_as_handled()
		return
	if not ev is InputEventKey or not ev.pressed or ev.echo: return
	var viewport:=get_viewport()
	var k:int=ev.keycode
	if p.page=="mobile" and k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and not buttons.is_empty():
		var index:=buttons.find(get_viewport().gui_get_focus_owner())
		var offset:int={KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-3,KEY_DOWN:3}[k]
		buttons[0 if index<0 else posmod(index+offset,buttons.size())].grab_focus()
	elif p.page=="phone" and number:
		if ev.unicode==35: _press("#")
		elif ev.unicode==42: _press("*")
		elif k>=KEY_0 and k<=KEY_9: _press(str(k-KEY_0))
		elif k>=KEY_KP_0 and k<=KEY_KP_9: _press(str(k-KEY_KP_0))
		elif k in [KEY_BACKSPACE,KEY_ASTERISK,KEY_KP_MULTIPLY]: _press("*")
		elif k in [KEY_NUMBERSIGN,KEY_KP_ENTER,KEY_ENTER] and not digits.is_empty(): _press("#")
		else: return
	else: return
	viewport.set_input_as_handled()
