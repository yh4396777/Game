extends Control
const T=preload("res://ui/theme.gd")
const Stock=preload("res://core/stock_text.gd")
const Beat=preload("res://raid/record_beats.gd")
const Journal=preload("res://story/journal.gd")
const MarketRows=preload("res://ui/market_rows.gd")
const Icons=preload("res://ui/icons.gd")
const ItemView=preload("res://ui/item_view.gd")
const VIEW:=Rect2(38,126,986,576)
var host
var s
var r
var page:="deck"
var view:SubViewportContainer
var model
var controls:Control
var sound:AudioStreamPlayer
var key:="boat"
var gear:=""
var draft:=[]
var old:=[]
var notes:=""
var stage:=0
var replay:=0
var inputs:=[]
var step:=0
var delay:=0.
var free_play:=false
var initial_room:=false
var drag:=false
var allowed:=[]
var focus_btn:Button
var original_focus:Control
var hidden_overlays:=[]
var first_row:=0
var selected:={}
var _shown_record:={}
var _bar_trade:=""
var _food_quote:={}
var _quotes:=[]
const PAGE_SIZE:=5

func setup(main) -> void:
	host=main
	size=Vector2(1600,900)
	z_index=6
	mouse_filter=MOUSE_FILTER_STOP
	theme=T.controls()
	hide()
	sound=AudioStreamPlayer.new()
	sound.bus=&"HarborMotion"
	add_child(sound)
	sound.finished.connect(func():
		if model: model.playing=false)
	controls=Control.new()
	controls.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(controls)

func open() -> void:
	if visible: return
	_shown_record={}
	_food_quote={}
	_bar_trade=""
	selected={}
	s=host.s
	r=s.records
	original_focus=get_viewport().gui_get_focus_owner()
	if host.has_method("_sync"):
		for element in [host.hud,host.notice]:
			if element.visible:
				hidden_overlays.append(element)
				element.hide()
	r.arrive(s)
	old=r.pair(s)
	draft=old.duplicate()
	key="boat"
	for track:String in Beat.TITLE:
		if r.owns(s,track):
			key=track
			break
	if draft.is_empty():
		for track:String in ["boat","night","seat"]:
			if r.owns(s,track) and draft.size()<2: draft.append(track)
	gear=""
	_cycle()
	notes=""
	drag=false
	page="port" if s.away() else ("deck" if r.machine(s) and r.owns(s,key) else "shop")
	if r.counter.near(s):
		page="broker"
		first_row=0
		r.counter.visited=true
	show()
	move_to_front()
	_refresh()

func close() -> void:
	if not visible: return
	sound.stop()
	allowed.clear()
	selected={}
	_bar_trade=""
	_shown_record={}
	_food_quote={}
	_quotes.clear()
	hide()
	_dispose()
	for element in hidden_overlays:
		if element!=host.notice: element.show()
	hidden_overlays.clear()
	if host.has_method("_sync"):
		host._sync(true)
		host.checkpoint()
	if is_instance_valid(original_focus) and original_focus.is_visible_in_tree(): original_focus.grab_focus()
	host.queue_redraw()

func _dispose() -> void:
	if view:
		view.hide()
		view.queue_free()
		view=null
		model=null

func _cycle() -> void:
	var ids:=[]
	for it in s.inv.owned():
		if it.kind in ["flashlight","star_tide","star_night","star_legacy"] and it.get("order","")=="": ids.append(it.id)
	gear="" if ids.is_empty() else ids[(ids.find(gear)+1)%ids.size()]
	if model: _gear()

func _gear() -> void:
	model.equipment(s.inv.items.get(gear,{}).get("kind","").begins_with("star"),r.flags.has("trim") and r.selected=="jade")

func _viewer() -> void:
	if view: return
	view=SubViewportContainer.new()
	view.position=VIEW.position
	view.size=VIEW.size
	view.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(view)
	move_child(view,0)
	var vp:=SubViewport.new()
	vp.size=Vector2i(VIEW.size)
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.msaa_3d=Viewport.MSAA_2X
	view.add_child(vp)
	model=preload("res://world/phonograph.gd").new()
	vp.add_child(model)
	model.mount()
	model.reset(key)
	_gear()
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-52,-34,0)
	sun.light_color=Color("ffdfbd")
	sun.light_energy=1.2
	sun.shadow_enabled=true
	vp.add_child(sun)
	var bounce:=OmniLight3D.new()
	bounce.position=Vector3(-3,3,-2)
	bounce.omni_range=9.
	bounce.light_color=Color("a9dbeb")
	bounce.light_energy=.88
	vp.add_child(bounce)

func _input(ev:InputEvent) -> void:
	if not visible: return
	if ev is InputEventKey and ev.pressed:
		if ev.keycode==KEY_ESCAPE:
			if ev.echo: return
			if _food_quote: _act("keep_meals")
			elif _shown_record: _act("keep_record")
			elif _bar_trade!="": _act("cancel_bar")
			else: close()
		elif page=="broker" and ev.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			_act("previous" if ev.keycode==KEY_PAGEUP else "more")
		elif model and ev.keycode in [KEY_Q,KEY_E,KEY_W,KEY_S]:
			model.angle({KEY_Q:-.12,KEY_E:.12}.get(ev.keycode,0.),{KEY_W:.085,KEY_S:-.085}.get(ev.keycode,0.))
		else: return
	elif model and ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_RIGHT: drag=ev.pressed
		elif ev.button_index==MOUSE_BUTTON_LEFT and ev.pressed and VIEW.has_point(ev.position):
			var hit:String=model.pick(ev.position-VIEW.position)
			if hit in allowed: _act(hit)
		else: return
	elif model and drag and ev is InputEventMouseMotion: model.angle(ev.relative.x*.009,ev.relative.y*.009)
	else: return
	get_viewport().set_input_as_handled()

func _draw() -> void:
	if page=="broker":
		# 让出左侧的摊灯和旧货商。报价留在右侧，实物在灯上方。
		draw_rect(Rect2(0,0,1600,900),Color("090c122e"))
		T.shade(self,Rect2(518,-175,1460,1280),Vector2(.55,.48),.98)
		T.shade(self,Rect2(-230,-160,1290,591),Vector2(.51,.48),.82)
		T.shade(self,Rect2(-166,481,1167,540),Vector2(.47,.55),.98)
		if T.deep: T.carbon(self,Rect2(810,45,740,810),.94)
		draw_line(Vector2(863,163),Vector2(1514,163),T.RULE)
		return
	draw_rect(Rect2(0,0,1600,900),Color("080c125e"))
	T.shade(self,Rect2(0,0,1600,900),Vector2(.77,.5),.86)
	T.carbon(self,Rect2(30,28,1540,842),.72 if page!="port" else .23)
	if page=="port":
		T.shade(self,Rect2(15,390,921,360),Vector2(.36,.48))
		T.carbon(self,Rect2(50,745,1490,112),.78)
	draw_line(Vector2(66,108),Vector2(1534,108),T.RULE)
	draw_line(Vector2(66,762),Vector2(1534,762),T.RULE)
	if page=="trial":
		var occupied:Dictionary=s.inv.occupied("bag","",true)
		var place:Vector3i=s.inv._find_slot("disc_seat","bag","",0)
		for x in s.inv.dimensions("bag").x:
			for y in s.inv.dimensions("bag").y:
				draw_rect(Rect2(1147+x*25,466+y*25,22,22),Color("584937") if occupied.has(Vector2i(x,y)) else Color("20282d"))
		var sheet:=Rect2(1147+place.x*25,466+place.y*25,47,47) if place.x>=0 else Rect2(1374,466,47,47)
		draw_rect(sheet,T.GOLD if place.x>=0 else T.RUST)
		draw_circle(sheet.get_center(),12,Color("4a4236"))

func _label(value:String,x:float,y:float,w:=456.,h:=45.,sz:=22,tint:=T.PAPER) -> void:
	var px:=T.px(sz)
	var l:=T.label(controls,"",Rect2(x,y,w,h),px,tint)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.text=value

func _btn(value:String,action:String,x:float,y:float,w:=420.,main:=false) -> Button:
	var b:=T.button(controls,value,Rect2(x,y,w,52),_act.bind(action),main,T.px(T.LINE_ITEM))
	# 风险改变默认操作与标线，不把同一笔交易换一套字形。
	b.add_theme_font_override("font",T.FONT)
	b.set_meta("intent",action)
	if not main or action in ["deal","unselect","engineer"]: b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	allowed.append(action)
	if not focus_btn or main: focus_btn=b
	return b

func _refresh() -> void:
	for c in controls.get_children():
		controls.remove_child(c)
		c.queue_free()
	focus_btn=null
	allowed.clear()
	if page!="deck":
		if view:
			sound.stop()
			_dispose()
	if page=="broker":
		_broker()
		_btn("返回  Esc" if T.hints else "返回","close",1364,88,160)
		if focus_btn: focus_btn.grab_focus()
		queue_redraw()
		return
	_label(("唱片匣" if r.serial=="" else "第七个座位") if page=="port" else "海燕   /   双轨唱片机",76,39,550,64,T.TITLE,T.GOLD)
	if page!="port" and _bar_trade=="" and not _food_quote:
		if r.machine(s) and _has_disc(): _btn("唱机","deck",655,49,175)
		_btn("旧物与来信","shop",849,49,175)
		if _can_pair(): _btn("试演","trial",1043,49,175)
	var back:="keep_record" if _shown_record else ("cancel_bar" if _bar_trade!="" else "close")
	if _food_quote: back="keep_meals"
	_btn("返回  Esc" if T.hints else "返回",back,1364,49,160)
	if _food_quote:
		_label("轮渡食堂来取餐",115,199,980,69,28,T.GOLD)
		_label("要交的两份餐食里有留过记号的。\n"+_food_quote.warning,115,282,1085,174,23,T.RUST)
		_btn("先留着","keep_meals",115,515,329,true)
		_btn("交两份餐食"+("" if _food_quote.rack else "   +110 G"),"deliver_meals",516,515,540)
	else:
		match page:
			"port": _port()
			"shop": _shop()
			"deck": _deck()
			"trial": _trial()
	_label(Stock.source(notes),82,774,1436,78,22,T.GOLD)
	if focus_btn: focus_btn.grab_focus()
	queue_redraw()

func _has_disc() -> bool:
	return Beat.TITLE.keys().any(func(track):return r.owns(s,track))

func _can_pair() -> bool:
	return r.machine(s) and Beat.TITLE.keys().filter(func(track):return r.owns(s,track)).size()>=2

func _broker() -> void:
	var counter=r.counter
	_quotes=counter.quotes(s)
	var counts:=MarketRows.group(s,_quotes)
	var rows:=counts.keys()
	var pages:=maxi(1,ceili(float(rows.size())/PAGE_SIZE))
	first_row=clampi(first_row,0,(pages-1)*PAGE_SIZE)
	T.label(controls,"夜市旧货商",Rect2(865,77,280,65),T.px(29),T.GOLD).add_theme_font_override("font",T.display())
	T.label(controls,T.money(s.day.cash),Rect2(1126,83,187,53),T.px(21),T.PAPER,2)
	var quantity:=1
	for n in range(first_row,mini(first_row+PAGE_SIZE,rows.size())):
		var i:int=rows[n]
		var row:Dictionary=_quotes[i]
		var chosen:bool=selected.get("id","")==row.id
		if chosen: quantity=counts[i]
		var action:="quote:"+str(i)
		var button:=T.button(controls,"",Rect2(846,182+(n-first_row)*105,689,96),_act.bind(action))
		button.set_meta("intent",action)
		allowed.append(action)
		if n==first_row: focus_btn=button
		button.set_meta("custom_focus",true)
		button.draw.connect(_stock_icon.bind(button,row.kind,chosen))
		var description:String=counter.description(s,row)
		var count:int=counter.coffee_left(s) if row.id.begins_with("coffee-") else counts[i]
		if count>1: description+="  ×%d"%count
		var verb:="卖出" if row.amount>0 else ("回购" if counter.lots.has(row.id) else "买入")
		var tag:String=counter.Advice.tag(s,row) if row.get("warning","")!="" else ""
		if tag!="": description+="  · "+tag
		var price:=T.money(row.amount,true)
		button.accessibility_name=verb+"，"+description+"，单价 "+price
		var info:=Stock.source(row.origin)
		if not row.has("plan"): info+="　品相 %d"%row.q
		button.tooltip_text=info
		button.accessibility_description=info
		var sz:=T.px(22)
		var price_w:=maxi(128,ceili(T.FONT.get_string_size(price,0,-1,T.px(19)).x))
		var w:=476-price_w
		var nameplate:=T.label(button,"",Rect2(111,0,w,96),sz,T.RUST if tag else (T.FOCUS if chosen else T.PAPER))
		nameplate.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		nameplate.text=description
		T.label(button,price,Rect2(599-price_w,0,price_w,96),T.px(19),T.GOLD if row.amount>0 else T.PAPER,2)
		T.label(button,verb,Rect2(603,0,72,96),T.px(16),T.SOFT,2)
	if pages>1:
		if first_row>0: _btn("上一页","previous",873,743,164)
		if first_row+PAGE_SIZE<rows.size(): _btn("下一页","more",1373,743,157)
		T.label(controls,"%d / %d"%[first_row/PAGE_SIZE+1,pages],Rect2(1100,743,175,46),T.px(18),T.SOFT,1)
	if selected.is_empty():
		var line:String=Stock.source(notes) if notes else "「"+counter.hint(s)+"」"
		_label(line,131,103,604,211,22,T.GOLD if notes else T.PAPER)
		if s.flow.flags.has("glasses_lost") and not s.market.flags.get("glasses_witness",false):
			_btn("请拾得人作证","testify",191,701,440,true)
		return
	_offer(counter,quantity)

func _stock_icon(button:Button,kind:String,chosen:bool) -> void:
	var hot:=button.has_focus() or button.is_hovered()
	if chosen or hot:
		T.carbon(button,Rect2(0,0,689,96),.79 if chosen else .51)
		if hot: T.pointer(button,Vector2(11,48),T.FOCUS,5)
		if chosen: button.draw_line(Vector2(25,16),Vector2(25,80),T.GOLD,3.)
	Icons.draw_item(button,kind,Rect2(36,19,59,58))

func _offer(counter,quantity:int) -> void:
	var selling:bool=selected.amount>0
	var buying_back:bool=counter.lots.has(selected.id)
	var verb:="卖出" if selling else ("回购" if buying_back else "买入")
	if quantity>1 or selected.id.begins_with("coffee-"): verb+="一件"
	if not selected.has("plan") and ItemView.supports(selected):
		var preview:=ItemView.new()
		controls.add_child(preview)
		preview.setup(selected,Rect2(184,4,468,322),s.tuning)
	else:
		var picture:=Control.new()
		picture.mouse_filter=MOUSE_FILTER_IGNORE
		controls.add_child(picture)
		picture.draw.connect(Icons.draw_item.bind(picture,selected.kind,Rect2(304,55,228,216)))
	if not selected.has("plan"):
		var quality:String=counter.Goods.proof(selected) if selected.get("liquid","")=="water" else "品相 %d"%selected.q
		T.label(controls,"%s　·　%d 克"%[quality,s.inv.grams_of(selected)],Rect2(73,295,690,53),T.px(19),T.PAPER,1)
	var terms:="把图纸带回工坊。" if selected.has("plan") else "装进背包，撤回时也能带走。"
	if selling:
		terms="%d 天内可用 %d G 买回，过期转卖。"%[counter.SPAN,counter.buyback(s,selected)]
	elif buying_back:
		terms="回条%s，取回后结清。"%counter.expiry(int(counter.lots[selected.id].day),s.day.day)
	var warning:String=selected.get("warning","")
	var balance:int=s.day.cash+selected.amount
	if balance<0: warning="还差 "+T.money(-balance)
	var y:=570 if warning else 640
	T.label(controls,terms,Rect2(51,y,734,54),T.px(20),T.PAPER,1)
	if warning:
		var risk:=T.label(controls,"",Rect2(63,626,710,117),T.px(18),T.RUST,1)
		risk.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		risk.text=warning
	_btn("先留着" if selling else "算了","unselect",171,755,182,warning!="")
	_btn(verb+"    "+T.money(selected.amount,true),"deal",387,755,331,warning=="")
	var confirm:Button=controls.get_child(-1)
	confirm.disabled=balance<0
	confirm.accessibility_description=counter.description(s,selected)+"。"+terms+warning

func _port() -> void:
	if _shown_record:
		_label("报幕人把纸套翻过来。「这儿有我的笔迹。原件留给我，我就把那天的事写下来。」",103,474,737,189,T.READING)
		_btn("先收回唱片","keep_record",984,338,460,true)
		_btn("交出《空座》原件，换证词","claim:gift",984,408,460)
		return
	var line:=Stock.source(r.intro(s))
	if r.can_claim(s) and r.flags.has("hearing"): line="报幕人摊开餐票。「这声音是我的。往后谁能放这段录音？」"
	_label(line,103,474,737,189,T.READING)
	if r.near(s,"ferry"):
		_btn("再看一眼签名" if r.flags.has("date") else "把值班簿翻到背面","wipe",1030,490,420,true)
		return
	if not r.near(s,"depot"):
		notes="在旧磅房餐桌或轮渡值班簿前查看。"
		return
	if not r.flags.has("heard"):
		if r.serial=="":
			_btn("掀开空餐票，擦去盐灰","wipe",984,260,460,true)
			if not r.flags.has("seal"): return
		elif r.custody=="lost": _btn("核对留下的七张票","wipe",984,260,460,true)
		elif r.custody=="desk" and s.inv.items.get(r.serial,{}).get("loc")=="manifest":
			_label("带回店后可以试听。撤回会退还原处。",984,178,498,132,21,T.SOFT)
		var y:=328
		var kinds:={}
		for it in s.inv.list_at("manifest"):
			if it.kind in ["disc_seat","cloth","cup"] and not kinds.has(it.kind):
				kinds[it.kind]=true
				var data:Dictionary=s.inv.info(it.kind)
				_btn("带走%s　%d 克"%[data.name,data.grams],"take:"+it.id,984,y,480,it.kind=="disc_seat")
				y+=53
	elif r.can_claim(s):
		if r.flags.has("hearing"):
			_btn("签名，授权公开重播","claim:contest",984,307,495,true)
			_btn("封存录音，不公开","claim:seal",984,369)
			if r.heard.has("seatB"): _btn("约一场不公开的试听","claim:invite",984,431)
			return
		if r.flags.has("date") or s.harbor.manifest_read or s.harbor.ledger_read:
			_btn("拿出旧回条","claim:receipt",984,212,420,true)
		else: _label("可以去鱼行后街，翻翻轮渡二楼的值班簿。",984,166,495,105,21,T.SOFT)
		if s.market.flags.get("sent",false): _btn("请小满来作证","claim:witness",984,273)
		if r.custody=="shop" and r.owns(s,"seat"):
			if s.inv.items[r.serial].loc=="bag": _btn("给他看《空座》原件","show_record",984,334)
			else: _label("这趟没带《空座》原件。",984,334,460,46,20,T.SOFT)
		if r.flags.has("lost") and s.harbor.driver_found: _btn("核对老梁的口供","claim:voices",984,394)
		if r.heard.has("seatB"): _btn("约一场不公开的试听","claim:invite",984,469)
		_btn("到楼道和报幕人对证","announce",984,537)
	elif r.route!="" and r.trip>r.settled_on:
		var rack:bool=s.market.flags.get("canteen",false)
		var bar:bool=r.flags.has("license")
		if r.booked==r.trip:
			if bar: _btn("下次约酒吧重播","reserve:bar",993,420)
			if rack: _btn("下次约食堂取餐","reserve:rack",993,482)
		else:
			if r.booked_for!="bar":
				if not rack: _label(Journal.CANTEEN,984,338,508,116,21,T.SOFT)
				elif r._meals(s,true).size()<2: _label("食堂想来取餐。下次带两份品质至少 60 的餐食，装进背包。",984,338,508,116,21,T.SOFT)
				else: _btn("食堂取餐   ·   交两份品质 ≥ 60 的餐食","venue:rack",993,420,515,true)
			if bar and r.booked_for!="rack": _btn("酒吧档期   ·   重播旧节目","venue:bar",993,482,455,true)
			if r.booked_for!="": _btn("取消这次约定","reserve:",993,544)

func _shop() -> void:
	if _bar_trade!="":
		var sell:=_bar_trade=="sell"
		_label("酒吧老板   /   《空座》首版",115,199,980,69,28,T.GOLD)
		var terms:="卖出后原件归酒吧。以后可以借听，也可以花 260 G 买回。" if sell else "赎回《空座》原版。"
		if sell and "seat" in old: terms+="\n唱片离架后会恢复基础拍点。"
		_label(terms,115,282,1054,151,24)
		_btn("算了","cancel_bar",115,515,329)
		_btn("卖给酒吧   +240 G" if sell else "买回原版   −260 G","bar_commit",595,515,555,true)
		return
	_label("港口旧货商",91,151,340,58,T.ITEM,T.GOLD)
	T.label(controls,T.money(s.day.cash),Rect2(431,151,210,58),T.px(T.ITEM),T.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var y:=252
	for kind in r.PRICE:
		var b:=_btn("买下"+s.inv.info(kind).name,"buy:"+kind,91,y,550)
		var price:=T.money(r.PRICE[kind])
		b.accessibility_name=b.text+"　"+price
		T.label(b,price,Rect2(390,0,160,52),T.px(T.LINE_ITEM),T.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
		y+=65
	_label("晾衣巷公寓的衣柜、鱼行后街的轮渡办公室，都有人落过旧唱片。",91,517,666,154,21,T.SOFT)
	if r.serial=="":
		_label("试听唱片",804,151,690,53,T.ITEM,T.GOLD)
		var start:="有了海燕和一张唱片就能试听。听听哪面顺耳，再挑一张搭着放。"
		if _has_disc() and r.machine(s): start="海燕和唱片都在，掀盖就能听。"
		elif _has_disc(): start="这张唱片能在海燕上放。旧货商手里有一台。"
		elif r.machine(s): start="海燕已经有了。挑张唱片，或者在夜里找找旧藏。"
		if r.flags.has("date"): start+="\n\n轮渡值班簿上盖着旧磅房的章。去粮仓外沿的南堤仓库二楼看看。"
		_label(start,804,246,620,325,22)
		return
	_label("《空座》　　"+{"desk":"尚未带回","shop":"自留","loan":"借听","bar":"酒吧收藏","announcer":"交给报幕人","lost":"原件遗失"}[r.custody],804,151,690,53,T.ITEM,T.GOLD)
	y=238
	if r.custody in ["loan","shop"]:
		if int(r.used.get("engineer",-1))!=s.day.day:
			var person:="请退休工程师听背面" if s.trade.memories.has("engineer") else "托旧货商找工程师听背面"
			_btn(person+"   ·   每日一次","engineer",804,y,612,not r.flags.has("heard"))
		else: _label("工程师今天已经听过了。",804,y,602,49,20,T.SOFT)
		y+=61
		if r.custody=="loan": _btn("归还原件","trade:return",804,y)
		else: _btn("把首版卖给酒吧   +240 G","trade:sell",804,y)
		y+=61
		if r.route!="" and r.custody=="shop" and r.machine(s):
			_btn("在店里放给熟客听","private",804,y)
			y+=61
	elif r.custody=="bar":
		for row in [["约一次试听","appointment"],["借回店里","trade:borrow"],["回购原件   −260 G","trade:redeem"]]:
			_btn(row[0],row[1],804,y)
			y+=61
	else:
		var clue:String={"lost":"旧磅房里还留着餐票，去核对背面的笔迹。","desk":"还没带回唱片。去粮仓外沿，进南堤仓库二楼的旧磅房。","announcer":"报幕人留下了原件，手写的证词归我。"}[r.custody]
		_label(clue,804,y,635,116,22,T.SOFT)
		y+=126
	if r.flags.has("request") and not r.flags.has("filled"):
		if r.contract<0: _btn("下个船日   ·   订两份餐食 ≥ 60   共 110 G","contract",804,y,630)
		elif s.day.day<r.contract: _label("餐食两份 ≥ 60，%s起交货。"%r.Relative.when(r.contract,s.day.day),804,y,700,54,T.LINE_ITEM,T.SOFT)
		else: _btn("交两份品质 ≥ 60 的餐食   +110 G","contract",804,y,557)
		y+=61
	if r.flags.has("invited") and not r.flags.has("joined"):
		_btn("留三把椅子，一起听完","invite",804,y,550)
		y+=61
	if r.flags.has("asked"): _label("藏家托人来问，片套上那颗红印还在吗？",804,y,623,75,21,T.SOFT)

func _deck() -> void:
	if not r.machine(s) or not r.owns(s,key):
		_label("先备好一台海燕和唱片。",110,339,780,60,31)
		_btn("去找旧货商","shop",110,443,349,true)
		return
	_viewer()
	for i in 3:
		var track:String=Beat.TITLE.keys()[i]
		if r.owns(s,track): _btn("《"+Beat.TITLE[track]+"》","track:"+track,75+i*199,697,195)
	if T.hints: _label("右键环绕   ·   Q E W S",691,697,330,52,T.CAPTION,T.SOFT)
	var pairing:=_can_pair()
	if pairing and gear!="":
		_btn("随身物   ·   "+s.inv.info(s.inv.items[gear].kind).name,"gear",1058,136,342)
	if r.flags.has("trim"): _btn("换饰面","trim",1410,136,119)
	_label("《%s》   %s 面"%[Beat.TITLE[key],"B" if model.flipped else "A"],1052,196,471,50,T.ITEM,T.GOLD)
	_label(Beat.B[key] if model.flipped else Beat.A[key],1052,251,480,80,T.LINE_ITEM,T.SOFT)
	if not model.opened: _btn("掀起机盖","lid",1062,351,442,true)
	elif not model.lifted:
		_btn("从纸套取出唱片","cover",1062,349,447,true)
		_btn("合上机盖","lid",1062,410)
	elif model.dirt.visible: _btn("擦去标签上的灰","disc",1062,349,447,true)
	elif not model.stacked:
		_btn("翻面","disc",1062,348,169)
		_btn("叠上透明节拍片","grid",1238,348,286,true)
		_btn("放回纸套","cover",1062,409)
	elif model.aligned!=0: _btn("对齐彩纹","grid",1062,349,457,true)
	elif not model.locked: _btn("放上压片","weight",1062,349,447,true)
	else:
		_btn("试听","play",1062,338,164,true)
		_btn("取下压片和透明片","weight",1238,338,283)
		if pairing: _btn("装入副位" if model.flipped else "装入主位","assign",1062,398,300)
	if not pairing:
		_label("再找到一张不同的唱片，就能搭配主副位。",1062,494,456,108,21,T.SOFT)
		return
	_label(_names(draft),1062,495,474,61,T.LINE_ITEM,T.GOLD)
	_btn("交换主副位","reverse",1062,565,204)
	if r.presets: _btn("上次的排列","recall",1288,565,224)
	if gear=="": _label("装配还得带支手电或星辰饰物。",1062,637,457,47,19,T.SOFT)
	elif Beat.valid(draft) and draft!=old: _btn("确认装配","accept",1062,637,199)
	if draft!=old: _btn("撤销草案","cancel",1288,692,215)
	if old: _btn("恢复基础拍点","basic",1062,692,209)

func _names(pair:Array) -> String:
	if pair.is_empty(): return "基础拍点"
	return "主 %s　/　副 %s"%[Beat.TITLE.get(pair[0],"待选"),Beat.TITLE.get(pair[1],"待选") if pair.size()>1 else "待选"]

func _restart() -> void:
	step=0
	delay=0.
	inputs=[] if free_play else Beat.SCRIPTS[replay].duplicate()
	initial_room=r.room(s)

func _trial() -> void:
	_btn("普通交锋","trial:0",87,147,186)
	_btn("搬运交接","trial:1",295,147,190)
	_btn("自己试一遍" if not free_play else "重放一遍","manual",519,147,204)
	_btn("从头开始","restart",759,147,186)
	for i in 2:
		var x:=75+519*i
		var pair:Array=old if i==0 else draft
		_label(("原先  " if i==0 else "试装  ")+_names(pair),x,228,514,56,T.LINE_ITEM,T.GOLD)
		var test:=Beat.new()
		test.begin(pair,initial_room,4 if replay==0 else 6)
		for j in mini(step,inputs.size()):
			if test.marks==0: break
			_label("%02d  "%(j+1)+test.line(inputs[j]),x,302+j*46,510,46,T.CAPTION)
		_label("余 %d 痕    %d 伤    交货 %d 次"%[test.marks,test.wounds,test.boxes],x,594,510,57,T.LINE_ITEM,T.MINT)
	if Beat.valid(draft):
		_label("A    "+Beat.A[draft[0]],1138,224,391,86,T.LINE_ITEM)
		_label("B    "+Beat.B[draft[1]],1138,311,391,86,T.LINE_ITEM)
	_label("背包能放下片套" if initial_room else "片套放不下",1138,402,370,55,20,T.GOLD)
	if free_play:
		for i in 5:
			var act:String=Beat.LABEL.keys()[i]
			_btn(Beat.LABEL[act],"event:"+act,91+176*i,688,164)
	_btn("交换主副位","reverse",1138,686,300)

func _process(dt:float) -> void:
	if not visible or page!="trial" or free_play or step>=inputs.size(): return
	delay-=dt
	if delay<=0.:
		delay=.73
		step+=1
		_refresh()

func _meal_terms(rack:bool)->Dictionary:
	var ids:Array=r._meals(s,rack)
	if ids.size()!=2: return {}
	var risks:=PackedStringArray()
	for id in ids:
		var text:=preload("res://shop/transfer_advice.gd").warning(s,s.inv.items[id])
		if text!="" and text not in risks: risks.append(text)
	return {} if risks.is_empty() else {"rack":rack,"ids":ids,"warning":"".join(risks)}

func _act(cmd:String) -> void:
	if cmd not in allowed: return
	var action:=cmd.get_slice(":",0)
	var arg:=cmd.get_slice(":",1)
	notes=""
	match action:
		"testify": notes=r.counter.testify(s)
		"quote":
			if int(arg)<_quotes.size(): selected=_quotes[int(arg)].duplicate(true)
		"more","previous":
			selected={}
			first_row+=PAGE_SIZE if action=="more" else -PAGE_SIZE
		"unselect": selected={}
		"deal":
			if not selected.is_empty(): notes=r.counter.deal(s,selected.id,int(selected.amount),int(selected.get("revision",0)),selected)
			selected={}
		"invite": notes=r.invite(s)
		"announce":
			notes=r.announce(s)
			if not r.flags.has("hearing"):
				close()
				if host.has_method("toast"): host.toast(notes)
				return
		"close":
			close()
			return
		"deck","shop": page=action
		"trial":
			page="trial"
			replay=int(arg)
			free_play=false
			_restart()
		"manual":
			free_play=not free_play
			_restart()
		"restart": _restart()
		"event":
			if inputs.size()<6:
				inputs.append(arg)
				step+=1
		"wipe": notes=r.wipe(s)
		"take": notes=r.take(s,arg)
		"show_record":
			var record:Dictionary=s.inv.items.get(r.serial,{})
			if r.can_claim(s) and r.custody=="shop" and record.get("loc")=="bag" and r.owns(s,"seat"):
				_shown_record=record.duplicate(true)
		"keep_record": _shown_record={}
		"claim":
			if arg=="gift" and (not _shown_record or _shown_record!=s.inv.items.get(r.serial,{})):
				notes="原件不在这儿了，先找回来。"
			else: notes=r.claim(s,arg)
			_shown_record={}
		"venue":
			if arg=="rack": _food_quote=_meal_terms(true)
			if not _food_quote: notes=r.service(s,arg)
		"keep_meals": _food_quote={}
		"deliver_meals":
			if not _food_quote or _food_quote!=_meal_terms(_food_quote.rack):
				notes="这两份餐食换过了，重新看看。"
			else: notes=r.service(s,"rack") if _food_quote.rack else r.contract_step(s)
			_food_quote={}
		"reserve":
			r.booked_for=arg
			notes="原来的约定已改期。" if arg=="" else "约好下一趟由"+("酒吧" if arg=="bar" else "食堂")+"先来。"
		"buy":
			notes=r.buy(s,arg)
			if gear=="": _cycle()
			if arg.begins_with("disc_") and r.owns(s,arg.substr(5)):
				key=arg.substr(5)
				if key not in draft and draft.size()<2: draft.append(key)
		"contract":
			if r.contract>=0 and s.day.day>=r.contract: _food_quote=_meal_terms(false)
			if not _food_quote: notes=r.contract_step(s)
		"cancel_bar": _bar_trade=""
		"trade","bar_commit":
			if action=="trade" and arg in ["sell","redeem"]:
				_bar_trade=arg
			else:
				notes=r.transfer(s,_bar_trade if action=="bar_commit" else arg)
				_bar_trade=""
				old=r.pair(s)
				draft=old.duplicate()
				if r.owns(s,"seat"): key="seat"
				elif not r.owns(s,key):
					for track in Beat.TITLE:
						if r.owns(s,track):
							key=track
							break
		"appointment","engineer":
			notes=r.listen(s,"seat","B","bar" if action=="appointment" else "engineer")
			if r.flags.has("heard"): _audio("seat",true)
		"private":
			if r.owns(s,"seat") and r.machine(s):
				r.flags.private=true
				r.flags.trim=true
				_audio("seat",true)
				notes="熟客的手在找零盘上停了一会儿。「这段，我听过。」"
			else: notes="得有自己的海燕和唱片。"
		"gear": _cycle()
		"trim":
			r.selected="jade" if r.selected=="" else ""
			_gear()
		"track":
			key=arg
			sound.stop()
			model.reset(key)
		"lid": model.opened=not model.opened
		"cover": model.lifted=not model.lifted
		"disc":
			if model.dirt.visible: model.dirt.hide()
			else: model.flipped=not model.flipped
		"grid":
			if not model.stacked: model.stacked=true
			else: model.aligned-=1
		"weight":
			if model.locked:
				sound.stop()
				model.playing=false
				model.stacked=false
				model.aligned=2
			model.locked=not model.locked
		"play":
			notes=r.listen(s,key,"B" if model.flipped else "A")
			model.playing=true
			_audio(key,model.flipped)
		"assign":
			while draft.size()<2: draft.append("")
			var slot:=int(model.flipped)
			if draft[1-slot]==key: draft[1-slot]=draft[slot]
			draft[slot]=key
		"reverse":
			draft.reverse()
			if page=="trial": _restart()
		"recall":
			if not r.presets.is_empty():
				var candidate:Array=r.presets[(r.presets.find(draft)+1)%r.presets.size()]
				if r.owns(s,candidate[0]) and r.owns(s,candidate[1]): draft=candidate.duplicate()
				else: notes="这套排列缺唱片，草案保留。"
			else: notes="还没记下过曲序。"
		"cancel": draft=old.duplicate()
		"basic":
			r.current.clear()
			old=[]
			draft=[]
		"accept":
			notes=r.confirm(s,draft,gear)
			old=r.pair(s)
	_refresh()

func _audio(track:String,back:bool) -> void:
	var root_hz:float={"night":196.,"boat":146.83,"seat":174.61}[track]
	var seq:Array={"night":[0,3,7,10,7,3,5,0],"boat":[0,7,12,9,7,4,2,0],"seat":[0,5,7,12,10,5,-1,0]}[track]
	if back: seq.reverse()
	var tempo:float={"night":.26,"boat":.38,"seat":.48}[track]*(1.17 if back else 1.)
	var data:=PackedByteArray()
	const RATE:=16000
	var unit:=int(RATE*tempo)
	data.resize(unit*seq.size()*2)
	for i in seq.size():
		var hz:=TAU*root_hz*pow(2.,float(seq[i])/12.)
		for j in unit:
			var t:=float(j)/RATE
			var wave:=sin(hz*t)+.29*sin(hz*t*(3. if back else 2.))+.19*sin(hz*t*.5)
			var env:=minf(1.,t*88.)*exp(-t*7.)*minf(1.,(tempo-t)*50.)
			data.encode_s16((i*unit+j)*2,int(wave*env*6200.) if seq[i]>=0 else 0)
	var stream:=AudioStreamWAV.new()
	stream.mix_rate=RATE
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.data=data
	sound.stream=stream
	sound.play()
