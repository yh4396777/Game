extends Control
const T=preload("res://ui/theme.gd")
const Stock=preload("res://core/stock_text.gd")
const Beat=preload("res://raid/record_beats.gd")
const Tickets=preload("res://ui/record_tickets.gd")
const Guests=preload("res://ui/record_guests.gd")
const Quay=preload("res://ui/record_quay.gd")
const MarketRows=preload("res://ui/market_rows.gd")
const Icons=preload("res://ui/icons.gd")
const ItemView=preload("res://ui/item_view.gd")
const Mix=preload("res://ui/record_mix.gd")
const Hands=preload("res://ui/record_hands.gd")
const VIEW:=Rect2(42,122,1164,645)
var host
var s
var r
var page:="deck"
var surface
var _look:=preload("res://ui/dialogue_look.gd").new()
var view:SubViewportContainer
var model
var controls:Control
var sound:AudioStreamPlayer
var needle:=preload("res://ui/record_playback.gd").new()
var key:="boat"
var gear:=""
var draft:=[]
var old:=[]
var notes:=""
var allowed:=[]
var focus_btn:Button
var original_focus:Control
var hidden_overlays:=[]
var first_row:=0
var selected:={}
var _shown_record:={}
var guest:=""
var has_just_given:=""
var port_focus:=""
var port_party:=[]
var port_terms:={}
var port_meals:=[]
var guest_quote:={}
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
	get_window().focus_exited.connect(interrupt)
	get_window().mouse_exited.connect(interrupt)
	sound=AudioStreamPlayer.new()
	sound.bus=&"HarborMotion"
	add_child(sound)
	sound.finished.connect(needle.finished.bind(self))
	visibility_changed.connect(func():
		if not visible: needle.stop(self))
	controls=Control.new()
	controls.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(controls)

func open() -> void:
	if visible: return
	port_party.clear()
	_reset_quay()
	has_just_given=""
	guest=""
	guest_quote={}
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
	gear=r.editor if r.editor in _gear_ids() else ""
	if gear=="": _cycle()
	notes=""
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
	interrupt()
	surface=null
	needle.stop(self)
	allowed.clear()
	selected={}
	_bar_trade=""
	guest=""
	guest_quote={}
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

func _gear_ids()->Array:
	var ids:=[]
	for it in s.inv.owned():
		if it.kind in ["flashlight","star_tide","star_night","star_legacy"] and it.get("order","")=="": ids.append(it.id)
	return ids

func _cycle() -> void:
	var ids:=_gear_ids()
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

func _process(_dt:float)->void:
	if needle.pending: needle.sync(self)

func interrupt()->void:
	_look.finish(self)
	if is_instance_valid(surface): surface.interrupt()

func _table()->bool:
	return page=="port" and not _shown_record and (r.near(s,"ferry") or (r.near(s,"depot") and (not r.has_evidence() or r.trip<=r.evidence_on)))

func _input(ev:InputEvent) -> void:
	if not visible or (host.has_method("_sync") and (host.focus_lost or host.paused)): return
	if _look.active() or ((page=="shop" and guest!="" or page=="port" and not _table()) and _bar_trade=="" and not _food_quote and not _shown_record):
		var ink:=controls.get_children().filter(func(node):return node.get_meta("speech_ink",false))
		if (_look.active() or not ink.any(func(node):return node.get_meta("speech_locked",false))) and _look.handle(self,ev,ink,true):
			get_viewport().set_input_as_handled()
			return
	if surface and surface.handle(ev):
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index==JOY_BUTTON_B:
		var cancel:=InputEventKey.new()
		cancel.keycode=KEY_ESCAPE
		cancel.pressed=true
		_input(cancel)
		return
	if ev is InputEventKey and ev.pressed:
		if ev.keycode==KEY_ESCAPE:
			if ev.echo: return
			if _food_quote: _act("keep_meals")
			elif _shown_record: _act("keep_record")
			elif port_focus and not needle.pending: _act("quay_back")
			elif _bar_trade!="": _act("cancel_bar")
			elif page=="shop" and guest!="": _act("guest_back")
			else: close()
		elif page=="broker" and ev.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			_act("previous" if ev.keycode==KEY_PAGEUP else "more")
		else: return
	else: return
	get_viewport().set_input_as_handled()

func _draw() -> void:
	if page=="port":
		draw_texture_rect(Tickets.WOOD,Rect2(Vector2.ZERO,size),false,Color("dddedc"))
		return
	if page in ["mix","deck"]:
		draw_texture_rect(Tickets.WOOD,Rect2(Vector2.ZERO,size),false,Color("deded8"))
		T.shade(self,Rect2(-191,-220,1952,458),Vector2(.5,.42),.92)
		draw_line(Vector2(66,108),Vector2(1534,108),T.RULE)
		var here:=1043. if page=="mix" else 655.
		draw_line(Vector2(here,102),Vector2(here+T.px(40),102),T.GOLD,1.5)
		return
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
	T.carbon(self,Rect2(30,28,1540,842),.72)
	draw_line(Vector2(66,108),Vector2(1534,108),T.RULE)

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
	interrupt()
	surface=null
	for c in controls.get_children():
		controls.remove_child(c)
		c.queue_free()
	focus_btn=null
	allowed.clear()
	if page!="shop":
		guest=""
		guest_quote={}
		_bar_trade=""
	if needle.pending and (needle.pending.page!=page or needle.pending.guest!=guest): needle.stop(self)
	if page!="deck" and view: _dispose()
	if page=="broker":
		_broker()
		_btn("返回  Esc" if T.hints else "返回","close",1364,88,160)
		if focus_btn: focus_btn.grab_focus()
		queue_redraw()
		return
	if _table():
		var x:=_btn("×","close",1463,31,72)
		x.alignment=HORIZONTAL_ALIGNMENT_CENTER
		x.accessibility_name="收起"
		Tickets.new().mount(self)
		if focus_btn: focus_btn.grab_focus()
		queue_redraw()
		return
	if page=="port":
		var cancel:="keep_record" if _shown_record else ("quay_back" if port_focus and not needle.pending else "close")
		var x:=_btn("×",cancel,1471,24,68)
		x.alignment=HORIZONTAL_ALIGNMENT_CENTER
		x.accessibility_name="收起" if cancel=="close" else "先不答应"
		Quay.new().mount(self)
		needle.mount(self)
		x.move_to_front()
		if focus_btn: focus_btn.grab_focus()
		queue_redraw()
		return
	_label("唱机工坊",76,39,550,64,T.TITLE,T.GOLD)
	if _bar_trade=="" and not _food_quote and guest=="":
		if r.machine(s) and _has_disc():
			_btn("唱片","deck",655,49,175)
			_btn("来客","shop",849,49,175)
		if _can_pair(): _btn("配片","mix",1043,49,175)
	var back:="cancel_bar" if _bar_trade!="" else "close"
	if _food_quote: back="keep_meals"
	elif page=="shop" and guest!="" and _bar_trade=="": back="guest_back"
	_btn("返回  Esc" if T.hints else "返回",back,1364,49,160)
	match page:
		"shop": _shop()
		"deck": _deck()
		"mix": Mix.new().mount(self)
	needle.mount(self)
	if notes!="" and (page!="shop" or guest==""): _label(Stock.source(notes),82,774,1436,78,22,T.GOLD)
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
		for state in ["hover","pressed"]: button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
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
		T.label(button,verb,Rect2(603,0,72,96),T.px(T.CAPTION),T.SOFT,2)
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

func _stock_hot(button:Button) -> bool:
	# 报价已摊在左边时，路过其他货物仍可读签，不移动选择记号。
	return button.has_focus() or (selected.is_empty() and button.is_hovered())

func _stock_icon(button:Button,kind:String,chosen:bool) -> void:
	var hot:=_stock_hot(button)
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

func _reset_quay()->void:
	port_focus=""
	port_terms={}
	port_meals=[]
	_shown_record={}

func _shop() -> void:
	Guests.show(self)

func _deck() -> void:
	if not r.machine(s) or not r.owns(s,key):
		page="shop"
		_dispose()
		_shop()
		return
	_viewer()
	Hands.new().mount(self)

func _meal_terms(rack:bool)->Dictionary:
	var ids:Array=r._meals(s,true)
	if ids.size()!=2: return {}
	var risks:=PackedStringArray()
	for id in ids:
		var text:=preload("res://shop/transfer_advice.gd").warning(s,s.inv.items[id])
		if text!="" and text not in risks: risks.append(text)
	return {} if risks.is_empty() else {"rack":rack,"ids":ids,"warning":"".join(risks)}

func _act(cmd:String) -> void:
	if _look.active() or cmd not in allowed or not visible: return
	if needle.pending and cmd not in ["close","guest_back","play","deck","shop","mix"] and not cmd.begins_with("track:"): return
	if _table() and cmd!="close" and (not surface or not surface.current(cmd)): return
	if page=="port" and not _table() and cmd not in ["close","keep_record","quay_back"]:
		if not surface is Quay or not surface.current(cmd):
			_reset_quay()
			if not r.near(s,"depot"): close()
			else:
				notes="先等一等，咱们再对一遍。"
				_refresh()
			return
	if cmd not in ["close","shop"] and page in ["deck","mix"]:
		if not r.at_desk(s) or not r.machine(s) or not r.owns(s,key):
			close()
			return
	if Guests.act(self,cmd): return
	var action:=cmd.get_slice(":",0)
	var arg:=cmd.get_slice(":",1)
	notes=""
	has_just_given=""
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
		"announce":
			notes=r.announce(s)
			if not r.flags.has("hearing"):
				close()
				if host.has_method("toast"): host.toast(notes)
				return
			notes=""
		"close":
			close()
			return
		"deck","shop": page=action
		"mix": page="mix"
		"wipe": notes=r.wipe(s)
		"take": notes=r.take(s,arg)
		"quay_back","keep_record": _reset_quay()
		"show_receipt": port_focus="receipt"
		"ask_witness": port_focus="witness"
		"touch_player": port_focus="bar"
		"bring_meals":
			port_focus="meals"
			port_meals=Quay._meals(s)
			port_terms=_meal_terms(true)
		"show_record":
			var record:Dictionary=s.inv.items.get(r.serial,{})
			if r.can_claim(s) and r.custody=="shop" and record.get("loc")=="bag" and r.owns(s,"seat"):
				_shown_record=record.duplicate(true)
		"claim":
			if arg=="gift" and (not _shown_record or _shown_record!=s.inv.items.get(r.serial,{})):
				notes="原件不在这儿了，先找回来。"
			else:
				notes=r.claim(s,arg)
				if arg=="gift" and r.route=="gift": has_just_given="record"
			_reset_quay()
		"venue":
			if arg=="bar": needle.start(self,"shore")
			else:
				notes=r.service(s,arg)
				if r.booked==r.trip and r.hosted=="rack": has_just_given="meals"
			_reset_quay()
		"keep_meals": _food_quote={}
		"deliver_meals":
			if not _food_quote or _food_quote!=_meal_terms(_food_quote.rack):
				notes="这两份餐食换过了，重新看看。"
			else: notes=r.contract_step(s)
			_food_quote={}
		"reserve":
			r.booked_for=arg
			notes="原来的约定已改期。" if arg=="" else "约好下一趟由"+("酒吧" if arg=="bar" else "食堂")+"先来。"
		"gear": _cycle()
		"trim":
			r.selected="jade" if r.selected=="" else ""
			if model: _gear()
		"track":
			key=arg
			needle.stop(self)
			model.reset(key)
		"lid": model.opened=not model.opened
		"cover": model.lifted=not model.lifted
		"disc":
			if model.dirt.visible: model.dirt.hide()
			else: model.flipped=not model.flipped
		"grid":
			if not model.stacked: model.stacked=true
			else: model.aligned-=1
		"align": model.aligned=0
		"unstack":
			model.stacked=false
			model.aligned=2
		"weight":
			if model.locked:
				needle.stop(self)
				model.stacked=false
				model.aligned=2
			model.locked=not model.locked
		"play":
			if model.playing: needle.stop(self)
			else: needle.start(self,"deck")
		"assign":
			while draft.size()<2: draft.append("")
			var slot:=int(model.flipped)
			if draft[1-slot]==key: draft[1-slot]=draft[slot]
			draft[slot]=key
			notes="《%s》　%s"%[Beat.TITLE[key],"B 位" if slot else "A 位"]
		"reverse":
			draft.reverse()
		"cancel":
			draft=old.duplicate()
			if r.editor in _gear_ids(): gear=r.editor
		"basic":
			r.current.clear()
			old=[]
			r.editor=""
		"accept":
			notes=r.confirm(s,draft,gear)
			old=r.pair(s)
			if old==draft and r.editor==gear: notes=""
	_refresh()

func _audio(track:String,back:bool) -> void:
	if track=="seat" and back:
		sound.bus=&"HarborDialogue"
		sound.stream=preload("res://art/seat_b.wav")
		sound.play()
		return
	sound.bus=&"HarborMotion"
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
