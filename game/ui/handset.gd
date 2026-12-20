extends Control
## 手机外壳与实物图标沿用店里的金属、木箱和电话。屏幕按当日状态排版。
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const Stock=preload("res://shop/supplies.gd")
const Phone=preload("res://shop/terminal.gd")
const PORT_NUMBER:="5730914"
const Housing=preload("res://art/mobile.png")
const Coast=preload("res://art/far.png")
const Terminal=preload("res://art/terminal.png")
const SOURCES={
	"港口联合批发公司":Stock.PORT,
	"第七码头物资供应站":["industrial_part","insulation","metal","wood","screw","pipe","seal","wax","cord","spring","card","document"],
	"旧城区电子市场":Stock.INDUSTRIAL,
	"温室合作社":["grain_seed","leaf_seed","grape_seed","filter","raw","vegetable"],
	"旧街制衣":["cloth","gloves","boots","raincoat","oilskin","umbrella","satchel","patch"],
	"港口供货人":Stock.SPECIAL}
const APPS=[
	["邮件","page/mail"],["电话","phone"],["日志","page/bulletin"],
	["商品订购","page/suppliers"],["已订购","page/supply_log"],["设施商城","shop/shop"],
	["扩建","shop/expand"],["店铺","page/shop_rank"],["设备商城","shop/shop"],
	["已解锁蓝图","shop/unlocked"],["手作台","desk/rack"]]
const SEA=T.MINT
const SUN=T.GOLD
const DARK=Color("0e1418")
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
const Motion=preload("res://ui/workspace_motion.gd")
const DEFAULT_AT=Vector2(822,10)
const MAX_AT=Vector2(964,18)
var _original:=DEFAULT_AT
var _slide:Tween

func setup(host) -> void:
	p=host
	s=p.s
	f=s.flow
	font_px=T.px(20)
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_STOP
	bezel=Control.new()
	add_child(bezel)
	var saved:=Motion.saved(s.inv.window_layout,"phone/body",DEFAULT_AT)
	bezel.position=saved[0].clamp(Vector2.ZERO,MAX_AT)
	bezel.size=Vector2(636,882)
	bezel.draw.connect(_body)
	screen=Control.new()
	bezel.add_child(screen)
	screen.position=DISPLAY.position
	screen.size=DISPLAY.size
	screen.clip_contents=true
	screen.draw.connect(_glass)
	var header:String={"suppliers":"商品订购","cart":"购物清单","management":"经营管理","mobile":"FOGNET","mail":"短信","phone":"电话","supply_log":"已订购","bulletin":"港区日志","shop_rank":"店铺","supply":"订购"}.get(p.page,"")
	_text(header,21,5,171,37,T.px(18),SEA)
	_text("第 %d 日"%s.day.day,196,5,268,37,T.px(18),SEA,2)
	match p.page:
		"mobile": _home()
		"management":
			var actions:=[["旧物与陈设","build"],["街坊委托与橱窗","neighbours"]]
			if s.facilities.known: actions.push_front(["已解锁蓝图","shop/unlocked"])
			if f.rank>=2: actions.append(["手作台","desk/rack"])
			for i in actions.size():
				_button(actions[i][0],actions[i][1],Rect2(20,81+i*92,447,72))
		"phone": _dial()
		"mail": _messages()
		"bulletin": _journal()
		"supply","supply_log": _shop()
		"cart": _cart()
		"suppliers": _suppliers()
		"shop_rank": _rank()
	for n in 3:
		var cmd:String=["back","page/mobile","phone_close"][n]
		var b:=T.button(bezel,["返回","主页","收起"][n],Rect2(171+n*95,745,79,52),p.command.emit.bind(cmd),false,T.px(18))
		b.accessibility_name=b.text
		b.add_theme_color_override("font_color",Color("cabba3"))
		_wire(b,cmd)
	if p._choices and not p._choices.any(func(b):return b.get_meta("entry",false)):
		for choice in p._choices:
			if not choice.disabled:
				choice.set_meta("entry",true)
				break
	if not p.quiet_motion and not p.get_meta("handset_shown",false):
		var end:=bezel.position.y
		bezel.position.y+=60
		bezel.modulate.a=.2
		_slide=create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide.tween_property(bezel,"position:y",end,.21)
		_slide.tween_property(bezel,"modulate:a",1.,.16)
	p.set_meta("handset_shown",true)

func _draw() -> void:
	draw_rect(Rect2(0,0,1600,900),Color(T.DEEP,.72 if T.deep else .37))

func _body() -> void:
	T.shade(bezel,Rect2(-178,-140,990,1210),Vector2(.5,.55),.88)
	bezel.draw_texture_rect(Housing,Rect2(Vector2.ZERO,bezel.size),false,Color("d5d7d7"))

func _glass() -> void:
	# 港景按原比例裁切，门类改变时仅让出正文的暗部。
	var home:bool=p.page=="mobile"
	var base:=T.DEEP if T.deep else DARK
	screen.draw_rect(Rect2(Vector2.ZERO,screen.size),base)
	screen.draw_texture_rect_region(Coast,Rect2(0,0,487,264),Rect2(0,0,1476,800),Color("abbac0"))
	var mist:=Color(base,.37 if home else .83)
	if T.deep: mist=mist.lerp(base,.54)
	screen.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(487,0),Vector2(487,264),Vector2(0,264)]),
		PackedColorArray([mist,mist,base,base]))
	screen.draw_rect(Rect2(0,0,487,44),Color(base,.67))
	for y in range(0,607,4): screen.draw_line(Vector2(0,y),Vector2(487,y),Color("a3c1b806"),1.)
	screen.draw_line(Vector2(20,44),Vector2(467,44),T.RULE)
	if home:
		screen.draw_line(Vector2(21,161),Vector2(466,161),T.RULE)
	elif p.page=="phone" and number and f.rank>=2:
		screen.draw_line(Vector2(274,139),Vector2(274,482),T.RULE)
	elif p.page in ["suppliers","supply","supply_log","cart"]:
		screen.draw_line(Vector2(20,115),Vector2(467,115),T.RULE)
	elif p.page=="mail" and p.arg!="notices" and not f.flags.has("reply") and s.day.day>=2:
		screen.draw_line(Vector2(20,269),Vector2(467,269),T.RULE)

func _text(body:String,x:int,y:int,w:int,h:int,px:int,tint:=T.PAPER,align:=0) -> Label:
	# 先约定宽度再放入文字，避免长句把 Label 撑出玻璃。
	var label:=T.label(screen,"",Rect2(x,y,w,h),px,tint,align)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.text=body
	return label

func _wire(b:Button,cmd:String) -> void:
	b.set_meta("intent",cmd)
	if b.get_parent()==bezel:
		b.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
		b.add_theme_stylebox_override("pressed",StyleBoxEmpty.new())
	b.add_theme_color_override("font_pressed_color",T.SOFT)
	b.focus_entered.connect(p._focus_tick)
	b.mouse_entered.connect(p._hover.bind(b))
	p._choices.append(b)

func _button(title:String,cmd:String,rect:Rect2,accent:=false,px:=0) -> Button:
	var fn:Callable=_press.bind(cmd.substr(4)) if cmd.begins_with("pad:") else p.command.emit.bind(cmd)
	var b:=T.button(screen,title,rect,fn,accent,font_px if px==0 else px)
	_wire(b,cmd)
	if accent: b.add_theme_color_override("font_color",T.FOCUS)
	return b

func _home() -> void:
	var here:String=s.harbor.title() if s.away() else (s.trade.LEVELS[f.rank] if f.rank else "旧宅")
	_text(here,22,61,280,73,28).add_theme_font_override("font",T.display())
	_text("%d G"%s.day.cash,291,61,173,73,28,SUN,2)
	_text("%s   %d°C"%[s.weather_name(),s.day.outside],23,117,282,40,T.px(17),SEA)
	if not s.away() and f.stage=="trading":
		var state:String={"fresh":"营业前","open":"营业中","closed":"已打烊"}.get(s.day.shop,"")
		_text(state,316,117,147,40,T.px(17),SEA,2)
	if f.stage!="trading":
		if f.stage=="setup" and not f.flags.has("prints"):
			_button("已订购   ·   开店蓝图","page/supply_log",Rect2(22,205,443,86),true)
		else:
			var step:=_button(f.objective(s),"follow_task",Rect2(19,194,449,112),true)
			step.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		_button("日志","page/bulletin",Rect2(22,332,443,68))
		return
	var ids:=[0,2] if s.away() else [7,1,0,2]
	if not s.away():
		ids.insert(1,5)
		if f.rank>=2: ids.insert(2,3)
	for n in ids.size():
		var id:int=ids[n]
		var row:=floori(n/3.)
		var left:=floori((487-mini(3,ids.size()-row*3)*155)/2.)
		var b:=_button("",APPS[id][1],Rect2(left+n%3*155,184+row*140,147,121))
		b.accessibility_name=APPS[id][0]
		b.set_meta("custom_focus",true)
		b.draw.connect(_icon.bind(b,id))
		if id==0 and not f.flags.has("reply"): b.set_meta("entry",true)
		buttons.append(b)
	if s.away():
		_button("街区图","atlas",Rect2(18,313,451,68),true)
		if s.records.near(s,s.harbor.area): _button("唱片匣","records",Rect2(18,393,451,68))
		_button("本趟撤回…","page/retreat",Rect2(18,497,451,72))
	elif s.facilities.units.values().any(func(u):return u.has("eta") and u.eta<=s.day.day):
		_button("摆放已到货的家具","shop/pending",Rect2(21,488,445,76),true)
	elif f.deliveries.any(func(row):return row.eta<=s.day.day):
		_button("后院  ·  已到货","page/supply_log",Rect2(21,488,445,76),true)
	elif s.coast.available(s) and s.coast.receipt:
		_button("领取回程货","coast",Rect2(21,488,445,76),true)
	elif s.facilities.units or s.power.energy:
		_text("储能 %d     店内 %d°C"%[s.power.energy,s.day.temperature],22,488,444,76,T.px(18),SEA,1)

func _icon(b:Button,id:int) -> void:
	var hot:=b.has_focus() or b.is_hovered()
	var tint:=Color.WHITE if hot else Color("d2d5d2")
	if b.button_pressed: tint=Color("b2b4b3")
	if hot:
		b.draw_rect(Rect2(3,0,141,119),Color(T.MINT,.1))
		b.draw_line(Vector2(33,118),Vector2(114,118),T.GOLD if b.has_focus() else T.MINT,2)
	var center:=Vector2(73,39)
	T.shade(b,Rect2(21,37,104,48),Vector2(.5,.45),.92)
	match id:
		0: _envelope(b,center,tint)
		1: _receiver(b,center,tint)
		2:
			# 通讯条的旧纸和铁夹，边缘露出一枚书签。
			b.draw_set_transform(center,-.12)
			b.draw_texture_rect_region(Terminal,Rect2(-30,-32,60,69),Rect2(1055,47,600,728),tint)
			for x in [-23,5]:
				for j in 5:
					b.draw_line(Vector2(x,-9+6*j),Vector2(x+(13 if j==4 else 18),-9+6*j),Color(T.PEN,.71),1.2)
			b.draw_rect(Rect2(15,-21,6,20),T.RED*tint)
			b.draw_set_transform(Vector2.ZERO)
		3:
			Icons.draw_item(b,"water",Rect2(70,4,34,59),tint)
			Icons.draw_item(b,"beef",Rect2(38,26,51,43),tint)
		4:
			b.draw_texture_rect_region(Icons.ATLAS,Rect2(42,11,63,59),Rect2(772,919,123,129),tint)
			b.draw_line(Vector2(62,14),Vector2(62,61),T.GOLD*tint,3)
			b.draw_rect(Rect2(69,26,27,15),T.SHEET*tint)
			b.draw_line(Vector2(74,32),Vector2(91,32),T.PEN,2)
		5: Icons.draw_item(b,"waterworks",Rect2(36,3,74,74),tint)
		7: Icons.draw_item(b,"sign",Rect2(38,5,79,69),tint)
	var title:String=APPS[id][0]
	var px:=T.px(20)
	if b.has_focus():
		var left:=center.x-T.FONT.get_string_size(title,0,-1,px).x*.5
		T.pointer(b,Vector2(left-10,96),T.FOCUS,3.8)
	T.text(b,title,0,96+px*.35,px,T.FOCUS if hot else T.PAPER,147,HORIZONTAL_ALIGNMENT_CENTER)

func _receiver(b:Button,center:Vector2,tint:Color) -> void:
	# 从墙上电话的原画裁出听筒。保留两端弧线，去掉底板和挂钩。
	var uv:=PackedVector2Array([
		Vector2(398,136),Vector2(462,123),Vector2(517,156),Vector2(542,215),
		Vector2(519,282),Vector2(474,307),Vector2(474,536),Vector2(525,573),
		Vector2(541,636),Vector2(519,690),Vector2(462,725),Vector2(413,722),
		Vector2(371,682),Vector2(355,635),Vector2(369,575),Vector2(398,545),
		Vector2(398,305),Vector2(371,284),Vector2(359,224),Vector2(370,166)])
	var shape:=PackedVector2Array()
	for i in uv.size():
		shape.append((uv[i]-Vector2(449,424))*.126)
		uv[i]/=Terminal.get_size()
	b.draw_set_transform(center,.79)
	b.draw_colored_polygon(shape,tint*1.55,uv,Terminal)
	shape.append(shape[0])
	b.draw_polyline(shape,Color(T.SHEET,.65)*tint,1.3,true)
	b.draw_set_transform(Vector2.ZERO)

func _envelope(b:Button,center:Vector2,tint:Color) -> void:
	b.draw_set_transform(center,-.13)
	b.draw_texture_rect_region(Terminal,Rect2(-33,-23,66,46),Rect2(1374,230,233,430),tint)
	var fold:=PackedVector2Array([Vector2(-33,-23),Vector2(0,4),Vector2(33,-23)])
	b.draw_line(Vector2(-33,22),Vector2(-8,-2),Color("64503c")*tint,1.5,true)
	b.draw_line(Vector2(33,22),Vector2(8,-2),Color("64503c")*tint,1.5,true)
	b.draw_colored_polygon(fold,Color("dbc7a7")*tint)
	b.draw_polyline(fold,Color("533a2a")*tint,2,true)
	if s.day.day>=2 and not f.flags.has("reply"):
		b.draw_circle(Vector2(0,4),7,T.RED*tint,true,-1,true)
		b.draw_arc(Vector2(0,4),5,PI,TAU,12,Color("e09f73")*tint,1.5,true)
	b.draw_set_transform(Vector2.ZERO)

static func has_port_message(flags:Dictionary) -> bool:
	# 旧档的阿莫斯已在第一次回复时提供号码，保留原短信。
	return flags.has("reply") and flags.get("asked_port",true)

func _messages() -> void:
	_button("系统通知" if p.arg!="notices" else "阿莫斯","page/mail:notices" if p.arg!="notices" else "page/mail",Rect2(299,60,170,52))
	if p.arg=="notices":
		_text("系统通知",21,62,265,52,28)
		var notes:=[]
		if f.flags.has("prints"): notes.append("收银台、薄柜蓝图各领一份。")
		if f.flags.has("port"): notes.append("已保存港口供货人   573-0914")
		var ready:int=f.deliveries.filter(func(row):return row.eta<=s.day.day).size()
		if ready: notes.append("后院到货 · %d 件"%ready)
		if ready<f.deliveries.size(): notes.append("另有 %d 件配送中。"%(f.deliveries.size()-ready))
		if s.market.debt>0: notes.append("待退款   %d G"%s.market.debt)
		if s.day.day in [16,17]: notes.append("港口封航，新订单改到第 18 日。")
		_text("暂无通知。" if notes.is_empty() else ("\n" if T.large else "\n\n").join(notes),21,122,445,370,T.px(18),SEA)
		if not s.away() and (f.rank>=2 or s.facilities.known): _button("已订购","page/supply_log",Rect2(17,509,454,70))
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
		if has_port_message(f.flags):
			if f.flags.has("asked_port"): _text("你有货源？",22,321,439,48,font_px,SUN,2)
			_text("港口供货人 573-0914。\n报我的名字。",22,378,437,110,font_px)
			if not s.away(): _button("拨打  573-0914","register_port/"+PORT_NUMBER,Rect2(17,503,454,70),true)
		else:
			var replies:=["当年谈完生意，还有几个回头客？","那你可得学会找零。","还是那副臭脾气。"]
			_text(replies[int(f.flags.reply)],22,344,437,126,font_px)
			_button("你有货源？","ask_port",Rect2(17,503,454,70),true).set_meta("entry",true)

func _can_collect_rain() -> bool:
	for unit in s.facilities.units.values():
		if unit.plan!="rain" or unit.level<0 or unit.has("eta"): continue
		# 储槽能装两天的普通降雨。收纳、在途和满槽都接不了新水。
		var capacity:int=s.facilities.Catalog.recipe("catch",unit.tier).out.rainwater*1000
		if unit.batch.get("ml",0)<capacity: return true
	return false

func _notice_ahead() -> String:
	if not s.flow.modern: return ""
	if s.day.day in [13,14]: return "港口 16 日停运，备 3 袋咖啡。\n第 15 日起可接单，第 17 日取。"
	if s.day.day in [15,16,17]: return "诊所第 18 日起留单，第 20 日取 8 瓶蒸馏水和 6 只空密封容器。"
	return ""

func _journal() -> void:
	var season:String=["春","夏","秋","冬"][floori((s.day.day-1)/14.)%4]
	var tomorrow:String=preload("res://world/climate.gd").forecast(s.day.day+1,posmod(s.draw_seed,65521))
	_text("%s季　%s %d°C　明日 %s"%[season,s.weather_name(),s.day.outside,tomorrow],20,60,440,48,26)
	var entries:Array=s.day.log.duplicate()
	entries.reverse()
	var news:String=preload("res://ui/storefront.gd").FEED[(s.day.day-1)%4]
	if s.day.day==15: news="第 16 日起港口停运。\n咖啡 3 袋，第 17 日取。"
	elif s.weather_name()=="酸雨": news="酸雨。露天种植和水处理暂停，集雨槽封闭。"
	elif s.weather_name()=="高温": news="饮料摊前排起了长队，净水也紧俏。"
	elif s.day.demand!="": news="街坊在找%s，店里的货架还放得下吗？"%s.inv.info(s.day.demand).name
	elif s.weather_name()=="晴天" and s.facilities.units.values().any(func(u):return u.level>0 and u.batch.get("left",0)>0 and u.batch.line in s.facilities.SUN_CROPS):
		news="日照充足，地上的作物长势好。"
	elif s.weather_name()=="浓雾": news="灯塔每隔一分钟响一次。堤上能见度很低。"
	elif s.weather_name() in ["雨天","暴雨"]:
		news="暴雨停渡。" if s.weather_name()=="暴雨" else "雨带经过旧城。"
		if _can_collect_rain(): news+="集雨槽可以接雨了。"
	var events:Dictionary=s.market.events(s.day.day)
	var active:Array=events.values().filter(func(e):return e.end>0 or e.start==s.day.day)
	if events.has("strike"):
		news="港口停工，新单第 %d 日到。"%Stock.arrival(s,["coffee"])
		if events.has("water"):
			news+="\n"+("食堂还差 %d 瓶水。"%(2-s.market.given) if s.market.given<2 else "食堂的水已收齐。")
	elif active:
		news=active.back().text
		if active.size()>1 and not p.large_type:
			var combined:String=active[0].text+"\n"+news
			if T.FONT.get_multiline_string_size(combined,0,443,font_px).y<=108: news=combined
	_text(news,21,117,443,108,font_px,SEA)
	# 新闻已经占了一行，下方留给另一件事。完整的记录仍可在手记查看。
	var prefix:="第%d日 · "%s.day.day
	for i in range(entries.size()-1,-1,-1):
		var note:String=entries[i]
		if events.has("strike"):
			var story:=note.substr(note.find(" · ")+3)
			if story==events.strike.text or (events.has("water") and (story==events.water.text or story.begins_with("断桥延误"))):
				entries.remove_at(i)
				continue
		if not note.begins_with(prefix): continue
		var body:=note.trim_prefix(prefix)
		if body in news or (body.begins_with(s.weather_name()+" · ") and (not active or "集雨量翻倍" in body or "品质提升" in body)):
			entries.remove_at(i)
	var upcoming:=_notice_ahead()
	if upcoming!="": entries.push_front(upcoming)
	var index:=clampi(int(p.arg),0,maxi(0,entries.size()-1))
	if not entries.is_empty():
		_text(preload("res://core/stock_text.gd").source(entries[index]),22,241,445,132,font_px)
		if index<entries.size()-1: _button("前一条","page/bulletin:"+str(index+1),Rect2(18,375,216,52))
		if index>0: _button("后一条","page/bulletin:"+str(index-1),Rect2(251,375,216,52))
	if f.flags.has("lost"):
		var clue:="黑市有人见过。"
		if s.market.flags.get("glasses_witness",false): clue="原件已失去 · 拾得人已作证"
		elif f.flags.has("glasses_lost"): clue="原件已失去 · 拾得人可作证"
		elif f.flags.has("bought_glasses"): clue="已找回"
		elif f.flags.has("seen_glasses"): clue="黑市开价 3,000 G。"
		_text("墨镜   "+clue,22,443,443,53,font_px,SEA)
	_button("翻阅手记","journal",Rect2(18,510,450,64))

func _rank() -> void:
	_text("Lv.%d    %s"%[f.rank,s.trade.LEVELS[f.rank]],21,80,446,56,28)
	_text("%d G     每日 %d–%d 位顾客"%[s.day.cash,f.rank+2,f.rank+3],21,131,442,44,font_px,SUN)
	if f.rank<7:
		var next:String=["","供应商与横向扩建","屋顶与地下室","三楼","楼层扩建与更多熟客","后院扩建","每日九至十位顾客"][f.rank]
		_text("下一级   "+next,22,172,441,42,T.px(18),SEA)
	if f.rank>=2 and s.day.shop!="open": _button("建筑扩建","shop/expand",Rect2(17,303,218,58))
	if s.coast.available(s) or f.rank>=2: _button("经营管理","page/management",Rect2(252 if f.rank>=2 and s.day.shop!="open" else 17,303,218 if f.rank>=2 and s.day.shop!="open" else 454,58))
	if f.rank<7: _button("升为%s   −%d G"%[s.trade.LEVELS[f.rank+1],f.COST[f.rank+1]],"upgrade_shop/"+str(f.rank),Rect2(17,222,454,69))
	var offer:Dictionary=s.inv.bag_offer()
	_text("随身包   ·   上限 %d kg"%(s.inv.limit()/1000),21,361,440,63,font_px,SEA)
	if not offer.is_empty(): _button("%s   %d kg   −%d G"%[offer.name,offer.kg,offer.price],"upgrade_pack/"+str(s.inv.bag_tier),Rect2(17,454,454,69))

	if s.coast.available(s): _button(("取回程货" if s.coast.receipt else "沿海货运") if f.rank>=3 else "街坊生意","coast",Rect2(17,531,454,59),f.rank>=3)

func _suppliers() -> void:
	if f.stage!="trading":
		_shop()
		return
	if f.rank<2:
		_shop()
		return
	var basket:Array=p.get_meta("cart",[])
	_button("清单 %d"%basket.size(),"page/cart",Rect2(17,61,215,55))
	_button("已订购","page/supply_log",Rect2(249,61,220,55))
	for i in SOURCES.size():
		var vendor:String=SOURCES.keys()[i]
		if not Stock.allowed(s,SOURCES[vendor].front()): continue
		var y:=128+i*64
		var b:=_button(vendor,"supplier/"+str(i),Rect2(24,y,441,57))
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.accessibility_name="%s    %d 种"%[vendor,SOURCES[vendor].size()]
		_text("%d 种"%SOURCES[vendor].size(),347,y,99,57,font_px,SEA,2)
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
	if cart: rows=rows.filter(func(kind):return Stock.allowed(s,kind))
	var count:=5 if cart else 4
	var incoming:bool=s.facilities.units.values().any(func(u):return u.has("eta"))
	if not cart:
		if s.facilities.known: _button("已解锁蓝图","shop/unlocked",Rect2(17,449,219,59))
		if incoming: _button("待摆放成品","shop/pending",Rect2(249,449,218,59))
		elif s.facilities.units.values().any(func(u):return u.level>=0): _button("已安装设备","shop/owned",Rect2(249,449,218,59))
	var page_count:=maxi(1,ceili(rows.size()/float(count)))
	var index:=clampi(int(p.arg),0,page_count-1)
	_text("%d G"%s.day.cash,17,52,141,57,font_px,SUN)
	if f.rank>=2: _button("已订购" if cart else "去订购","page/supply_log" if cart else "page/suppliers",Rect2(166,56,144,50))
	var basket:Array=p.get_meta("cart",[])
	if cart or s.facilities.units.values().any(func(u):return u.level<0 and not u.has("eta")):
		_button("清单 %d"%basket.size() if cart else "已收纳设施","page/cart" if cart else "shop/stored",Rect2(324,56,146,50),false,T.px(18))
	if rows.is_empty(): _text("家具与装饰请看待摆放成品。" if incoming else "还没有在途货物。",21,190,426,58,font_px)
	for n in mini(count,rows.size()-index*count):
		var row=rows[index*count+n]
		var kind:String=row if cart else row.kind
		var y:=120+n*81
		var icon:=Control.new()
		screen.add_child(icon)
		icon.position=Vector2(16,y+8)
		icon.draw.connect(func(): Icons.draw_item(icon,kind,Rect2(0,0,50,50)))
		var name_px:=mini(font_px,floori(210./maxi(1,s.inv.info(kind).name.length())))
		_text(s.inv.info(kind).name,78,y,217,40 if cart else 68,name_px)
		if cart: _text("今日余 %d"%maxi(0,Stock.remaining(s,kind)-basket.count(kind)),78,y+38,217,29,T.px(15),SEA)
		if cart:
			var b:=_button("＋  %d G"%Stock.STOCK[kind],"add_cart/"+kind,Rect2(300,y+4,168,60))
			b.tooltip_text="今日可订 %d 件"%Stock.remaining(s,kind)
			b.disabled=p.get_meta("cart",[]).count(kind)>=Stock.remaining(s,kind)
			b.accessibility_name="加入清单 "+s.inv.info(kind).name+" %d G"%Stock.STOCK[kind]
			b.tooltip_text+="　"+s.facilities.tracked_hint(s,kind)
		else:
			var eta:="第 %d 日达"%row.eta
			if row.kind in Stock.PORT and s.market.events(s.day.day).has("strike"): eta="改期至第%d日"%row.eta
			_text("已到配送箱" if row.eta<=s.day.day else eta,282,y,179,66,font_px,SEA,2)
	if index>0: _button("上一页","page/"+p.page+":"+str(index-1),Rect2(17,536,127,53))
	if index<page_count-1: _button("下一页","page/"+p.page+":"+str(index+1),Rect2(342,536,127,53))
	if cart or page_count>1:
		var stamp:="第%d日达  "%Stock.arrival(s,rows) if cart and vendor>=0 else ""
		_text(stamp+"%d / %d"%[index+1,page_count],146,530,194,62,T.px(18),SEA,1)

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
	_text("%d G"%s.day.cash,195,57,269,55,font_px,SUN,2)
	if basket.is_empty():
		_text("暂无商品",21,173,423,56,font_px,SEA)
		return
	for n in mini(4,names.size()-index*4):
		var kind:String=names[index*4+n]
		var y:=121+n*69
		var title:String=s.inv.info(kind).name
		var qty:int=groups[kind]
		var pixels:=mini(font_px,floori(184./maxi(1,title.length())))
		_text(title,17,y,190,59,pixels)
		_text("%d G"%(qty*Stock.STOCK[kind]),202,y,92,59,mini(font_px,22),SUN,2)
		var minus:=_button("−" if qty>1 else "×","remove_cart/"+kind,Rect2(305,y,57,58),false,29)
		minus.accessibility_name=("减少一件" if qty>1 else "移除")+title
		minus.tooltip_text=minus.accessibility_name
		_text(str(qty),362,y,49,58,mini(font_px,24),T.PAPER,1)
		var plus:=_button("＋","add_cart/"+kind,Rect2(410,y,60,58),false,24)
		plus.accessibility_name="再加一件"+title
		plus.disabled=basket.size()+f.deliveries.size()>=Stock.LIMIT or qty>=Stock.remaining(s,kind)
	if index>0: _button("上一页","page/cart:"+str(index-1),Rect2(17,404,167,45))
	if index<last: _button("下一页","page/cart:"+str(index+1),Rect2(299,404,167,45))
	var eta:=Stock.arrival(s,basket)
	var delayed:bool=basket.any(func(k):return k in Stock.PORT) and eta>Stock.arrival(s,basket.filter(func(k):return k not in Stock.PORT))
	var due:="改期至第%d日"%eta if delayed else "第%d日达"%eta
	_text("货款 %d G  运费 %d G  %s"%[total,Stock.FREIGHT,due],19,453,452,49,T.px(17),SEA)
	total+=Stock.FREIGHT
	var missing:=maxi(0,total-s.day.cash)
	var title:="还差 %d G    合计 %d G"%[missing,total] if missing else "确认订购    %d 件    −%d G"%[basket.size(),total]
	var pay:=_button(title,"checkout/"+str(f.supply_serial),Rect2(18,512,451,73),not missing)
	pay.disabled=missing>0
	if missing: pay.add_theme_color_override("font_disabled_color",T.RUST)

func _dial() -> void:
	digits=p.arg
	if digits==PORT_NUMBER and f.flags.has("port"):
		_text("港口供货人",21,68,448,55,27)
		_text("573-0914   ·   已存入通讯录",21,130,438,60,font_px,SEA)
		_text("老雷？码头这边的货都挂在订购栏，缺什么就去挑。" if f.rank>=2 else "老雷？等铺子升到 Lv.2，我就能给你发货了。",21,204,438,166,font_px)
		if f.rank>=4: _button("查看供货","supplier/5",Rect2(18,404,450,70))
		elif f.rank>=2: _button("查看供应商","page/suppliers",Rect2(18,404,450,70))
		else: _button("店铺升级","page/shop_rank",Rect2(18,404,450,70))
		_button("挂断","phone",Rect2(18,515,450,65),true)
		return
	if Phone.contacts().has(digits):
		var who:Dictionary=Phone.contacts()[digits]
		_text(SOURCES.keys()[int(digits)-1] if digits in ["01","02","03","04"] else who.name,21,68,448,55,27)
		_text(who.line,21,130,438,93,font_px,SEA)
		if f.rank>=2 and digits in ["01","02","03","04"]:
			_button("查看供货","supplier/"+str(int(digits)-1),Rect2(18,299,450,78),true)
		elif digits=="05" and f.rank>=2:
			_button("查看船期和托运柜","market/freight",Rect2(18,265,450,67))
		elif f.rank==1:
			_button("店铺升级","page/shop_rank",Rect2(18,299,450,78))
		_button("挂断","phone",Rect2(18,515,450,65),true)
		return
	number=_text("输入号码",19,56,449,62,29,SEA,1)
	if f.flags.has("port"):
		_button("港口供货人  573-0914","pad:"+PORT_NUMBER,Rect2(17,60,248,50),false,T.px(17))
		number.position.x=266
		number.size.x=206
		number.add_theme_font_size_override("font_size",font_px)
	for i in (5 if f.rank>=2 else 0):
		var code:="0"+str(i+1)
		var b:=_button(SOURCES.keys()[i] if i<4 else str(Phone.contacts()[code].name),"pad:"+code,Rect2(20,127+i*70,247,62),false,T.px(17))
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.accessibility_name=b.text
	for i in 12:
		var key:String="123456789*0#"[i]
		var wide:bool=f.rank<2
		var b:=_button(key,"pad:"+key,Rect2((20 if wide else 276)+(152 if wide else 66)*(i%3),127+floori(i/3.)*94,142 if wide else 59,86),false,T.px(28))
		b.add_theme_stylebox_override("normal",T.keycap(Color("25333771"),Color("9ba5983a")))
	_button("拨打","pad:#",Rect2(17,519,215,65),true)
	_button("挂断","back",Rect2(249,519,218,65))

func _press(value:String) -> void:
	p.sound.cue("dial")
	if value=="#":
		if Phone.contacts().has(digits) and digits!="06": p.command.emit("phone/"+digits)
		elif digits==PORT_NUMBER: p.command.emit("register_port/"+digits)
		else: number.text="查无此号"; digits=""
		return
	if value=="*": digits=digits.left(-1)
	elif value.length()>1: digits=value
	else: digits=("" if digits.length()>=7 else digits)+value
	number.text=digits+"  _"

func _cancel_move() -> void:
	moving=false
	bezel.position=_original

func _notification(what:int) -> void:
	if moving and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: _cancel_move()

func _input(ev:InputEvent) -> void:
	if not is_visible_in_tree(): return
	if moving and ev is InputEventKey and ev.pressed:
		if ev.keycode==KEY_ESCAPE: _cancel_move()
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		get_viewport().set_input_as_handled()
		if moving:
			_cancel_move()
			return
		p.command.emit("back")
		return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		if ev.pressed and Rect2(80,27,453,70).has_point(ev.position-bezel.position):
			if _slide and _slide.is_running():
				_slide.kill()
				bezel.modulate.a=1.
			if ev.double_click:
				bezel.position=DEFAULT_AT
				Motion.store(s.inv.window_layout,"phone/body",bezel)
			else:
				moving=true
				_original=bezel.position.clamp(Vector2.ZERO,MAX_AT)
				grab=ev.position-bezel.position
			get_viewport().set_input_as_handled()
		elif not ev.pressed and moving:
			moving=false
			bezel.position=(ev.position-grab).clamp(Vector2.ZERO,MAX_AT)
			Motion.store(s.inv.window_layout,"phone/body",bezel)
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseMotion and moving:
		bezel.position=(ev.position-grab).clamp(Vector2.ZERO,MAX_AT)
		get_viewport().set_input_as_handled()
		return
	if not ev is InputEventKey or not ev.pressed or ev.echo: return
	var viewport:=get_viewport()
	var k:int=ev.keycode
	if p.page=="mobile" and k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and not buttons.is_empty():
		# 从末行继续向下能到撤回、唱片匣和机身按键。离开图标区后沿用面板导航。
		var index:int=p._choices.find(viewport.gui_get_focus_owner())
		if index>=buttons.size() or p._choices[index] not in buttons: return
		if index<0: buttons.front().grab_focus()
		elif k==KEY_DOWN: p._choices[mini(index+3,buttons.size())].grab_focus()
		elif k==KEY_UP: p._choices[index-3 if index>=3 else -1].grab_focus()
		else: buttons[posmod(index+(-1 if k==KEY_LEFT else 1),buttons.size())].grab_focus()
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
