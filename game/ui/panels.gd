extends Control
## Each view is a projection of the session. Only the game controller mutates it.
signal command(id: String)
signal preview(kind: String)
const PAPER_SHEET = preload("res://art/lunch.png")
const T = preload("res://ui/theme.gd")
const KeyMap=preload("res://ui/keymap.gd")
const Icons = preload("res://ui/icons.gd")
const Workshop = preload("res://shop/workshop.gd")
const SOURCE := {"kitchen":"后厨","bag":"背包","shelf":"货架","store":"仓库"}

var s
var sound
var store
var page := ""
var arg := ""
var card: Control
var shortcuts := {}
var pack
var pins
var sale_ids:=[]
var row_page := 0
var _speech: Label
var _cursor: Control
var _byline: Label
var _slip := Rect2()
var _return_goods := ""
var expanded := false
var direct_sale:=false
var _responses := false
var large_type := false:
	set(value):
		large_type = value
		T.large = value
		theme=T.controls()
var show_keys := true:
	set(value):
		show_keys = value
		T.hints = value
var auto_zoom := true
const OPTIONS := {
	"large":["large_type","文字大小",false,"150%","100%"],
	"ink":["deep_ink","文字底色",false,"深墨","淡墨"],
	"instant":["instant","对白",false,"即时全文","逐字"],
	"speaker":["speaker","说话人姓名",true],
	"show_keys":["show_keys","按键提示",true],
	"captions":["captions","环境声字幕",false],
	"auto_zoom":["auto_zoom","镜头推近",true],
	"quiet_motion":["quiet_motion","减少界面动效",false]
}
var instant := false
var speaker := true
var quiet_motion := false:
	set(value):
		quiet_motion = value
		T.reduced = value
var captions := false
var deep_ink := false:
	set(value):
		deep_ink = value
		T.deep = value
var _size := 28
var _phrases: Array[String] = []
var _reveal: Tween
var _fade: Tween
var _choices: Array[Button] = []
const InkPage = preload("res://ui/ink_page.gd")
var _wash: InkPage
const WorkspaceMotion=preload("res://ui/workspace_motion.gd")
var _motion:WorkspaceMotion
var _outgoing: InkPage
var _focus_memory := {}
var _opened := {}
var _subject := -1
var _window := Rect2()
var _last_hit := Vector2.INF
var entry_point:=Vector2(800,540)
var _building := false

func paint(index: int, area: Rect2) -> void:
	_subject=index
	_window=area

func _category(id: String, value: String) -> String:
	if id in ["dialog","more","talk","goods","bid","reserve","purchase"]: return "guest"
	if id in ["market","industry","desk","skills"]: return id+"/"+value.get_slice(":",0)
	return id

func _focus_scope() -> String:
	# A bill and its list share one wash but have different keyboard positions.
	if page=="market" and arg.begins_with("freight:"): return "market/waybill"
	return _category(page,arg)

func _remember() -> void:
	var current:=get_viewport().gui_get_focus_owner()
	if current and is_ancestor_of(current) and current.has_meta("intent"):
		_focus_memory[_focus_scope()]=current.get_meta("intent")

func _restore_focus(key: String) -> void:
	if get_viewport().gui_get_focus_owner() or key=="guest": return
	var remembered: String=_focus_memory.get(key,"")
	for b in _choices:
		if remembered!="" and b.get_meta("intent","")==remembered and b.is_visible_in_tree() and not b.disabled:
			b.grab_focus()
			return

func _present(from: String, origin: Vector2) -> void:
	var key:=_category(page,arg)
	var first:=not _opened.has(key)
	_opened[key]=true
	var fresh:=from!=key
	var wet:=page in ["build","market","desk","industry","settle","skills","booking","journal","review","supper"]
	var duration:=.37 if first and wet else .17
	if not fresh: duration=0.
	elif page in ["market","industry","skills"] and from.begins_with(page+"/") and not first: duration=.095
	var area:=Rect2()
	if page in ["talk","more"] and _slip.size.y>=750:
		area=_slip
	elif card and page not in ["night","routes","dialog","more","talk","bid","reserve","purchase","first_note"]:
		area=card.get_rect()
	if area.has_area():
		_wash=InkPage.new()
		add_child(_wash)
		move_child(_wash,0)
		_wash.lay(area,origin,_subject,_window,duration)
		if _subject==4:
			_wash.material.set_shader_parameter("water",s.inv.count_kind("water")>0)
			_wash.material.set_shader_parameter("meal",s.inv.count_kind("meal")>0)
		if _subject==0 and s.market.flags.get("landed",false):
			_wash.material.set_shader_parameter("collected",true)
	if duration>0. and not quiet_motion and card:
		card.modulate.a=.44
		_fade=create_tween()
		_fade.tween_property(card,"modulate:a",1.,minf(.105,duration)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if sound and fresh and page not in ["phone","radio","trunk","hands","sew","echo","inspect","lock"]:
		sound.page_turn(_subject if first and wet and not quiet_motion else -1)
	if page=="pause" and from=="": _focus_memory.erase("pause")
	_restore_focus(_focus_scope())
	if not get_viewport().gui_get_focus_owner():
		for b in _choices:
			if b.get_meta("entry",false) and not b.disabled:
				b.grab_focus()
				return
		if page in ["access","pause","settings","slots","load_menu","time","open"]:
			for b in _choices:
				if not b.disabled and (page!="open" or b.get_meta("intent","")=="open"):
					b.grab_focus()
					break


func setup(session, audio) -> void:
	T.prepare()
	T.large=large_type
	T.deep=deep_ink
	T.hints=show_keys
	T.reduced=quiet_motion
	theme=T.controls()
	s = session
	sound = audio
	size = Vector2(1600,900)
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	if not pins and get_parent() is CanvasLayer and "opening" in get_parent().get_parent():
		pins=preload("res://ui/pinned_pack.gd").new()
		get_parent().add_child(pins)
		pins.bind(self)

func clear(switching:=false) -> void:
	if pins: pins.detach()
	_motion=null
	if not switching: set_meta("handset_shown",false)
	_remember()
	_release_reading()
	if is_instance_valid(_outgoing):
		_outgoing.hide()
		_outgoing.queue_free()
		_outgoing=null
	if not switching and is_instance_valid(_wash) and not quiet_motion and visible:
		_outgoing=_wash
		_outgoing.reparent(get_parent(),false)
		get_parent().move_child(_outgoing,get_index())
		_outgoing.retire()
	if not switching and visible and sound: sound.page_turn(-1,true)
	_wash=null
	_subject=-1
	_window=Rect2()
	if page=="radio": sound.radio(-1)
	if _reveal: _reveal.kill()
	if _fade: _fade.kill()
	modulate.a = 1.0
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_speech = null
	_byline = null
	_slip = Rect2()
	_cursor = null
	_responses = false
	_phrases.clear()
	_choices.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	shortcuts.clear()
	pack = null
	card = null
	page = ""
	hide()
	if pins and not switching: pins.refresh(true)

func _draw() -> void:
	match page:
		"pack","night","routes","echo","inspect","radio","lock","trunk","skills","phone","hands","sew","foley","parcel","vitrine":
			return
		"first_note":
			T.shade(self,Rect2(0,0,1230,900),Vector2(.21,.5),.78)
			var source:=Rect2(792,8,705,997)
			draw_texture_rect_region(PAPER_SHEET,Rect2(155,101,623,714),source,Color("090803a4"))
			draw_texture_rect_region(PAPER_SHEET,Rect2(148,93,623,714),source,Color("c9c4ba"))
			for n in 7:
				var y:=281+57*n
				draw_line(Vector2(235,y),Vector2(685,y),Color("3c423d43"),1.1,true)
			draw_line(Vector2(236,226),Vector2(686,226),Color("33372eb3"),1.3,true)
			draw_line(Vector2(236,229),Vector2(686,229),Color("33372e87"),1,true)
		"dialog","more","talk","bid","reserve","purchase":
			if _slip.has_area():
				if _speech and not _responses:
					var pool:=_slip.grow_individual(_slip.size.x*.42,54,_slip.size.x*.42,54)
					T.shade(self,pool,Vector2(.5,.5),.92 if deep_ink else .77)
					if deep_ink: T.carbon(self,_slip,.8)
				else:
					T.shade(self,_slip.grow(96),Vector2(.48,.56),.6)
					if not _wash: T.carbon(self,_slip,.988 if deep_ink else .73)
		_:
			if is_instance_valid(card):
				T.shade(self,card.get_rect().grow(124),Vector2(.48,.56),.48)

func _label(body: String, x: int, y: int, w: int, h := 44, sz := 0, color := T.PAPER) -> Label:
	return T.label(card,body,Rect2(x,y,w,h),sz,color)

func _paragraph(body: String, x: int, y: int, w: int, h: int, sz := 0, color := T.PAPER) -> Label:
	if sz==0: sz=T.px(T.BODY)
	var p := _label("",x,y,w,h,sz,color)
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_theme_font_override("font",T.face(body,w,sz))
	p.text=body
	p.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	p.add_theme_constant_override("line_spacing",6)
	return p

func _line(y: int) -> void:
	var rule := ColorRect.new()
	card.add_child(rule)
	rule.position = Vector2(40,y)
	rule.size = Vector2(card.size.x-80,1)
	rule.color = T.RULE
	rule.mouse_filter=MOUSE_FILTER_IGNORE

func _btn(title: String, id: String, x: int, y: int, w: int, accent := false, h := 56, sz := 0) -> Button:
	var b := T.button(card,title,Rect2(x,y,w,h),command.emit.bind(id),accent,sz)
	b.set_meta("intent",id)
	b.focus_entered.connect(_focus_tick)
	b.mouse_entered.connect(_hover.bind(b))
	if title!="×": _choices.append(b)
	return b

func _hover(b: Button) -> void:
	if not _building and not b.disabled and b.is_visible_in_tree(): b.grab_focus()

func _focus_tick() -> void:
	if not _building and sound: sound.focus_tick()

func _notification(what:int) -> void:
	if _motion and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_motion.cancel(self)

func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT: _last_hit=ev.position
	if ev is InputEventKey and ev.pressed: _last_hit=Vector2.INF
	if not visible: return
	if pins and ev is InputEventMouse and pins.owns(ev.position) and not (_motion and _motion.captured): return
	if _motion and _motion.handle(self,ev):
		get_viewport().set_input_as_handled()
		return
	if _reading_input(ev):
		get_viewport().set_input_as_handled()
		return
	# A skip key must not fall through to Godot's default focused button.
	if ev is InputEventKey and ev.keycode==KEY_SPACE and page in ["dialog","more"] and s.flow.modern and _visitor.has("pickup"):
		get_viewport().set_input_as_handled()
		return
	if page in ["hands","sew"]:
		get_viewport().set_input_as_handled()
		get_child(0).handle(ev)
		return
	if _speech and not _responses:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			advance_line()
			get_viewport().set_input_as_handled()
		elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_DOWN]:
			advance_line()
			get_viewport().set_input_as_handled()
		return
	if _choices.is_empty() or not ev is InputEventKey or not ev.pressed or ev.echo: return
	var owner_control := get_viewport().gui_get_focus_owner()
	if owner_control and not owner_control is Button: return
	var idx := _choices.find(owner_control)
	match ev.keycode:
		KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT:
			var direction := -1 if ev.keycode in [KEY_UP,KEY_LEFT] else 1
			var start := 0 if direction==1 else _choices.size()-1
			for offset in _choices.size():
				var i:=wrapi((start if idx<0 else idx+direction)+direction*offset,0,_choices.size())
				var target:=_choices[i]
				if not target.disabled and target.is_visible_in_tree() and target.focus_mode!=FOCUS_NONE:
					target.grab_focus()
					break
		KEY_ENTER,KEY_KP_ENTER:
			if idx>=0 or owner_control: return # Let the focused button accept the key.
			if _speech: advance_line()
			else:
				for target in _choices:
					if not target.disabled and target.is_visible_in_tree():
						target.grab_focus()
						break
		_: return
	get_viewport().set_input_as_handled()

func _icon(kind: String, x: int, y: int, side := 58) -> void:
	var n := Node2D.new()
	card.add_child(n)
	n.position = Vector2(x,y)
	n.draw.connect(func(): Icons.draw_item(n,kind,Rect2(0,0,side,side)))

func _area(x: float, y: float, w: float, h: float) -> void:
	card = Control.new()
	add_child(card)
	card.position = Vector2(x,y)
	card.size = Vector2(w,h)
	card.mouse_filter = MOUSE_FILTER_IGNORE

func _card(title: String, w: int, h: int, with_close := true) -> void:
	_area(1544-w,450-h*.5,w,h)
	card.draw.connect(T.rim.bind(card,Rect2(0,0,w,h)))
	_label(title,44,20,w-140,60,T.px(T.TITLE)).add_theme_font_override("font",T.display())
	if with_close:
		var close:=_btn("×","back",w-90,24,50,false,52,T.px(26))
		close.accessibility_name="返回"

func _right(body: String, y: int, sz := 24, tone := T.PAPER) -> Label:
	return T.label(card,body,Rect2(0,y,card.size.x-12,44),sz,tone,HORIZONTAL_ALIGNMENT_RIGHT)

func _choice(title: String, body: String, confirm: String, id: String) -> void:
	var px:=T.px(T.BODY)
	var face:=T.story()
	var line:=T.px(34)
	var width:=T.display().get_string_size(title,0,-1,T.px(T.TITLE)).x+140
	for beat in body.split("\n",false): width=maxf(width,face.get_string_size(beat,0,-1,px).x+96)
	var limit:=724 if page=="shutter" else 936
	var w:=clampi(ceili(width),666 if large_type else 510,limit if large_type else 694)
	var rows:=Reading.rows(body,w-96,px,face)
	var y:=103 if large_type else 87
	var button_h:=72 if large_type else 56
	var gap:=26 if large_type else 21
	var available:=806-y-gap-button_h-27
	var scroll:=rows.size()*line>available
	if scroll: rows=Reading.rows(body,w-132,px,face)
	var height:=line*rows.size()
	var button_y:=y+mini(height,available)+gap
	var h:=button_y+button_h+27
	_card(title,w,h,false)
	var tone:=T.RUST if id=="new" or id.begins_with("confirm/") else T.PAPER
	var text:Label
	if scroll:
		_receipt_scroll=ScrollContainer.new()
		card.add_child(_receipt_scroll)
		_receipt_scroll.position=Vector2(44,y)
		_receipt_scroll.size=Vector2(w-88,available)
		_receipt_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		text=T.label(_receipt_scroll,"\n".join(rows),Rect2(0,0,w-132,height),px,tone)
		text.custom_minimum_size=Vector2(w-132,height)
	else: text=_label("\n".join(rows),44,y,w-88,height,px,tone)
	Reading.typeset(text,px,line)
	var cancel:=_btn("返回","back",31,button_y,144,false,button_h,px)
	if id!="back":
		var button_w:=clampi(ceili(T.FONT.get_string_size(confirm,0,-1,T.px(T.ACTION)).x)+96,190,w-224)
		var accept:=_btn(confirm,id,w-32-button_w,button_y,button_w,true,button_h,T.px(T.ACTION))
		if id.begins_with("lesson/"):
			accept.grab_focus()
			return
	cancel.grab_focus()

func view(id: String, value := "") -> void:
	var from:=_category(page,arg)
	var owner_control:=get_viewport().gui_get_focus_owner()
	var origin:=_last_hit
	if not origin.is_finite():
		origin=owner_control.get_global_rect().get_center() if owner_control else entry_point
	_building=true
	_render(id,value)
	_present(from,origin)
	if id=="facilities" and s.flow.modern and card:
		_motion=WorkspaceMotion.new()
		_motion.attach(self)
		if pins: pins.machine(self)
	_last_hit=Vector2.INF
	_building=false

func _render(id: String, value: String) -> void:
	_return_goods = arg if page in ["bid","purchase"] and id=="goods" else ""
	if page!=id or arg!=value: expanded=false
	clear(true)
	page = id
	arg = value
	show()
	queue_redraw()
	var d = s.day
	var inv = s.inv
	var t = s.trade
	if s.flow.modern and id in preload("res://ui/handset.gd").PAGES:
		var handset:=preload("res://ui/handset.gd").new()
		add_child(handset)
		handset.setup(self)
		return
	set_meta("handset_shown",false)
	if id in ["foley","parcel","vitrine"]:
		var script_path:String={"foley":"res://ui/foley.gd","parcel":"res://ui/parcel.gd","vitrine":"res://ui/window_display.gd"}[id]
		var workspace=load(script_path).new()
		add_child(workspace)
		workspace.setup(self)
		return
	if id=="coast":
		preload("res://ui/coastal.gd").render(self)
		return
	if id in ["neighbours","listening"]:
		preload("res://ui/neighbourhood.gd").render(self)
		return
	if id=="retail":
		_bind_trade_pack()
		preload("res://ui/sale_grid.gd").new().setup(self)
		return
	if id in preload("res://ui/storefront.gd").PAGES:
		preload("res://ui/storefront.gd").view(self,id,arg)
		return
	match id:
		"facilities": preload("res://ui/facilities.gd").view(self,value)
		"desk":
			preload("res://ui/work_orders.gd").render(self)
		"hands","sew":
			var surface=preload("res://ui/hands.gd").new() if id=="hands" else preload("res://ui/stitch.gd").new()
			add_child(surface)
			surface.setup(self if id=="hands" else s)
			surface.leave.connect(command.emit.bind("bench_exit"))
		"pack":
			pack = preload("res://ui/pack_panel.gd").new()
			add_child(pack)
			pack.setup(inv,arg,"随身包" if arg == "bag" else ("卸货" if arg in ["shelf","kitchen","store"] else "搜寻"),T.FONT)
			pack.connect_actions(s,command.emit)
			pack.closed.connect(command.emit.bind("back"))
			pack.changed.connect(command.emit.bind("inventory"))
			pack.inspect_requested.connect(func(instance: String): command.emit("inspect/"+instance))
		"phone":
			var phone:=preload("res://ui/telephone.gd").new()
			add_child(phone)
			phone.setup(self)
		"hold":
			_reserve_guest()
		"open":
			var w:=624 if large_type else 494
			var h:=203 if large_type else 172
			_area(1544-w,840-h,w,h)
			_label("今日 %d 位"%t.total,32,18,w-64,58,T.px(26)).add_theme_font_override("font",T.story())
			T.label(card,"%02d:00 收市"%(d.hour+1),Rect2(170,18,w-202,58),T.px(20),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
			var step:=int((w-193)/3.)
			_btn("存根","market/counter",13,h-84,step,false,60,T.px(22))
			_btn("电话","phone",13+step,h-84,step,false,60,T.px(22))
			_btn("寄修","desk/mail",13+step*2,h-84,step,false,60,T.px(22))
			_btn("开门","open",w-164,h-84,152,true,60,T.px(24))
		"dialog","more":
			_dialog()
		"goods": _goods()
		"save_error","pause","access","settings","slots","load_menu","sound","license","help","keymap":
			preload("res://ui/system_pages.gd").render(self)
		"bid","reserve","purchase": _receipt()
		"time":
			var options := []
			for hour in [12,18,22]:
				if hour > d.hour: options.append(hour)
			var w:=862 if large_type else 704
			_card("第 %d 日　%02d:00　%d°C" % [d.day,d.hour,d.temperature],w,158+options.size()*78)
			for n in options.size():
				var target: int = options[n]
				var desc: String = {12:"午后",18:"入夜",22:"收工"}[target]
				var y:=106+78*n
				var row:=_btn("","wait/%d"%target,42,y,w-84,false,62)
				row.accessibility_name="%02d:00 %s"%[target,desc]
				_label("%02d:00"%target,64,y,262,62,T.px(24))
				T.label(card,desc,Rect2(w-262,y,202,62),T.px(22),T.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
		"skip":
			_choice("等到 %02d:00" % int(arg),"将错过" + ("今天营业" if d.shop=="fresh" else "") + ("和" if d.shop=="fresh" and arg=="22" else "") + ("今晚外出" if arg=="22" else "") + "。","确认等待","confirm/"+arg)
		"night","routes": preload("res://ui/routes.gd").render(self)
		"gear": preload("res://ui/gear.gd").render(self)
		"market": preload("res://ui/market.gd").render(self)
		"booking":
			var deal: Dictionary = s.market.offer_booking(s,t.current())
			if s.flow.modern: preload("res://ui/market.gd").contract(self,deal,true)
			elif deal.is_empty(): _choice("预订","今天已留过单。","返回","back")
			else:
				var timing:String=s.market.arrival_warning(s,deal)
				var w:=1032 if large_type else 792
				var x:=318 if large_type else 278
				var px:=T.px(22)
				_card(deal.name+"的预订",w,556 if large_type else 520,false)
				_icon(deal.kind,55,139,181)
				_label("%s × %d"%[inv.info(deal.kind).name,deal.qty],x,104,w-x-40,64,T.px(26))
				_label("至少 %d 分　　第 %d 日到期"%[deal.min_q,deal.due],x,173,w-x-40,58,px,T.SOFT)
				_label("定金 %d G　 尾款 %d G"%[deal.deposit,deal.total-deal.deposit],x,240,w-x-40,58,T.px(24),T.GOLD)
				_paragraph(timing,x,316,w-x-44,138,px,T.RUST)
				_btn("返回","back",36,int(card.size.y)-102,154,false,64,px).grab_focus()
				_btn("收下预订","booking",w-312,int(card.size.y)-102,268,true,64,T.px(24))
		"talk": _talk()

		"review":
			var w:=1100 if large_type else 902
			_card("第三十夜",w,610)
			paint(8,Rect2(0,113,290,355))
			_paragraph(s.market.review,310,127,w-350,350,T.px(23))
			_btn("收支","market/margins",43,508,194,false,60,T.px(22))
			_btn("开门迎客","back",w-286,508,238,true,60,T.px(24))
		"supper":
			var w:=1024 if large_type else 792
			_card("靠窗的位子",w,520)
			paint(8,Rect2(0,100,260,323))
			_paragraph("小满把饭盒递过去。老梁没接，先往窗边添了一把椅子。\n「都坐。今天一起吃。」",278,133,w-323,246,T.px(24))
			_btn("坐下","back",w-274,409,232,true,62,T.px(24))
		"industry": preload("res://ui/industry.gd").render(self)
		"skills": preload("res://ui/skills.gd").render(self)
		"echo":
			var reel:=preload("res://ui/echo.gd").new()
			add_child(reel)
			reel.setup(self)
		"inspect","radio","lock","trunk":
			var detail := preload("res://ui/evidence.gd").new()
			add_child(detail)
			detail.setup(self)
		"settle": preload("res://ui/day_end.gd").render(self)
		"build": _plans()
		"make": _make()
		"project":
			var costs:=PackedStringArray()
			for kind in Workshop.COSTS[arg]:
				costs.append("%s × %d"%[inv.info(kind).name,Workshop.COSTS[arg][kind]])
			var cost:="     ".join(costs)
			var when := "\n%02d:00   →   %02d:00" % [d.hour,d.hour+1]
			if d.hour==11 and d.shop=="fresh": when="\n完工时已过开门时间，今天开不了店。"
			_choice(Workshop.NAMES[arg],cost+when,"选址","place/"+arg)
		"journal": _journal()
		"first_note":
			_area(239,164,466,580)
			var note_px:=T.px(24)
			_note("封航前夜",0,0,T.px(30))
			_note("后厨",0,66,note_px)
			_note("水　%d 瓶" % inv.count_kind("water"),123,66,note_px)
			_note("饭　%d 份" % inv.count_kind("meal"),298,66,note_px)
			_note("陶叔来过。",0,180,note_px)
			_note("他问，明早还开门吗？",0,237,note_px)
			_note("我在门上贴了四个字。",0,351,note_px)
			_note("照 常 营 业",110,408,note_px+4,Color("803f29"))
			var shut:=_btn("合上","back",270,506,169,false,57,T.px(24))
			for tint in ["font_color","font_pressed_color","font_hover_color","font_focus_color"]:
				shut.add_theme_color_override(tint,Color("30291f") if tint=="font_color" else Color("7d3224"))
			shortcuts[KEY_E]="back"
			shortcuts[KEY_ENTER]="back"
		"slot_write","slot_read":
			var write := id=="slot_write"
			_choice("写入存档" if write else "读取存档",store.slot_info(int(arg))+"\n"+("替换这个位置的记录？" if write else "将离开当前进度。"),"确认写入" if write else "确认读取",("write/" if write else "load/")+arg)
		"reset":
			_choice("新的故事" if arg=="title" else "重新开始","新局会替换当前进度，无法回到本局。","从第一天开始","new")
			_choices.front().grab_focus()
		"end":
			var w:=870 if large_type else 740
			_card("营业终止",w,536,false)
			var result:Dictionary=s.ending
			if not result.is_empty():
				_label("维克·雷恩　死于第 %d 天"%result.day,46,112,w-92,55,T.px(26))
				_label("、".join(result.causes),46,174,w-92,56,T.px(25),T.RUST)
				_label("店铺 Lv.%d　　余额 %d G"%[result.rank,result.cash],46,240,w-92,58,T.px(23))
				_label("他曾经以为退休是件很轻松的事。",46,323,w-92,56,T.px(22),T.SOFT)
			_btn("返回主菜单","title",46,431,258,false,61,T.px(22)).grab_focus()
			_btn("重新开始","new",w-304,431,258,true,61,T.px(24))

func _note(body: String,x: int,y: int,px: int,tint:=Color("2f2922")) -> void:
	var l:=_label(body,x,y,466-x,48,px,tint)
	l.add_theme_font_override("font",T.story())
	l.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)

const Reading = preload("res://ui/reading.gd")
var _flow: Reading
var _visitor: Dictionary
var _active_answers := {}
var _remembered := {}
var _preferred := {}
var _origin := "dialog"
var _returning := false
var _paused_view := {}
var _history := []
var _spoken := ""
var _said := ""
var _told := ""
var _resume_quote := false
var _receipt_scroll: ScrollContainer

func _release_reading() -> void:
	_receipt_scroll=null
	if _flow and page in ["dialog","more","talk"]:
		_remembered[page]=_flow.bookmark()
	_flow=null
	_active_answers={}

# The trade queue owns each visit. A save restore replaces its dictionaries,
# even for the same customer on the same day. Never infer a previous reply.
func _visit() -> void:
	if s.trade.queue.is_empty(): return
	var guest: Dictionary=s.trade.queue.front()
	if is_same(guest,_visitor): return
	_visitor=guest
	sale_ids.clear()
	set_meta("sale_versions",{})
	set_meta("order_items",{})
	_remembered.clear()
	_preferred.clear()
	_paused_view={}
	_origin="dialog"
	_returning=false
	_history.clear()
	_said={"open":"照常开。","night":"今晚得出去一趟。"}.get(guest.get("answer",""),"")
	_told=""

func _reading_input(ev: InputEvent) -> bool:
	if _receipt_scroll and ev is InputEventKey and ev.pressed and ev.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		_receipt_scroll.scroll_vertical+=roundi(_receipt_scroll.size.y*.75)*(-1 if ev.keycode==KEY_PAGEUP else 1)
		return true
	if not _flow: return false
	if _flow.handle(ev): return true
	if ev is InputEventKey and ev.pressed and not ev.echo and shortcuts.has(ev.keycode):
		command.emit(shortcuts[ev.keycode])
		return true
	return false

# Called before the controller handles even a numeric shortcut. History has
# no callbacks of its own. The only executable replies are the current ones.
func conversation_allows(id: String) -> bool:
	if id=="pause" and (page in ["dialog","more","talk","goods","bid","reserve","purchase","booking"] or (page=="market" and arg=="tao")):
		if _flow: _preferred[page]=_flow.focus
		_paused_view={"page":page,"arg":arg,"direct":direct_sale,"expanded":expanded,"answered":_responses,"row":row_page}
		return true
	if id=="back": return true
	if _flow and (_flow.reviewing or _flow.reading): return false
	if id=="deal/accept:tao":
		if page!="market" or arg!="tao" or s.market.offer(s,true).is_empty(): return false
		_returning=true
	if page=="booking" and id=="booking": return true
	if page in ["bid","reserve"] and id=="goods": return true
	var op:=id.get_slice("/",0)
	if op not in ["rain_answer","repeat_line","no_stock","worker_order","keep_accept","reply","more","talk","offer_water","booking","reject","dismiss","collect_order","intake","conclude","close_early","goods"] and id!="market/tao":
		if id=="dialog" and page=="more": _returning=true
		return true
	if page not in ["dialog","more","talk"] or not s.trade.serving: return false
	if s.trade.queue.is_empty() or not is_same(s.trade.queue.front(),_visitor): return false
	if id=="dismiss": return shortcuts.has(KEY_SPACE)
	if id=="close_early": return shortcuts.has(KEY_C)
	var actions: Array=_active_answers.actions
	var which:=actions.find(id)
	# The direct water shortcut can legally fall through to the stock list.
	if id=="goods" and which==-1: which=actions.find("offer_water")
	if which<0: return false
	_preferred[page]=which
	if id in ["booking","goods","market/tao","offer_water"]: _origin=page
	if id=="more" and page=="dialog" and _visitor.id=="tao" and _history.is_empty():
		_history.append({"voice":"guest","body":_visitor.line})
		var asked: String=_active_answers.lines[which]
		if asked=="问问盒盖的字。":
			_history.append({"voice":"thought","body":"靠窗那一份。别让它凉了。"})
			asked="盒盖上那几个字，是谁写的？"
		elif asked=="问问近况。": asked="这两天还好吗？"
		_history.append({"voice":"reply","body":asked})
	if op=="reply":
		if page!="talk" or _said!="": return false
		if s.flow.modern and not s.trade.reply_to_tao(id.get_slice("/",1)): return false
		_said=_active_answers.lines[which]
		_returning=true
	return true

# Save a place in this visit, never a pending purchase or a callback.
func speech_position()->Dictionary:
	if not s.flow.modern or not s.trade.serving or s.trade.queue.is_empty() or not is_same(s.trade.queue[0],_visitor): return {}
	var open:=page in ["dialog","more","talk"]
	var back:String=page if open else _paused_view.get("page",_origin)
	if back not in ["dialog","more","talk"]: back=_origin
	var place:={"visit":s.trade.arrived,"day":s.day.day,"guest":_visitor.id,"page":back,
		"answers":_responses if open else _paused_view.get("answered",true)}
	if _speech and not _responses and open:
		place.phrase=_speech.text
		place.visible=_speech.visible_characters
	if _flow and open: place.mark=_flow.bookmark()
	elif _remembered.has(back): place.mark=_remembered[back]
	if _history: place.history=_history.duplicate(true)
	return place

func reopen_speech(place:Dictionary,show_page:Callable)->void:
	_visit()
	if place.get("day")!=s.day.day or place.get("visit")!=s.trade.arrived or place.get("guest")!=_visitor.id:
		show_page.call("dialog")
		return
	var target:String=str(place.get("page","dialog"))
	if target not in ["dialog","more"] and not (target=="talk" and _visitor.id=="tao"): target="dialog"
	var history=place.get("history")
	if history is Array and history.size()<=16 and history.all(func(line): return line is Dictionary and line.get("body") is String and line.get("voice") in ["guest","thought","reply"]):
		_history=history.duplicate(true)
	var mark=place.get("mark")
	if mark is Dictionary and typeof(mark.get("index")) in [TYPE_INT,TYPE_FLOAT] and typeof(mark.get("fraction")) in [TYPE_INT,TYPE_FLOAT] and mark.get("past") is bool and mark.index>=0:
		_remembered[target]={"index":int(mark.index),"fraction":clampf(mark.fraction,-1.,1.),"past":mark.past,"focus":0}
		if typeof(mark.get("focus")) in [TYPE_INT,TYPE_FLOAT]: _preferred[target]=clampi(int(mark.focus),0,20)
	_returning=place.get("answers")==true
	show_page.call(target)
	if _speech and not _responses and place.get("phrase") is String:
		var index:=_phrases.find(place.phrase)
		if _speech.text!=place.phrase and index>=0:
			for n in index: _phrases.pop_front()
			_speech.visible_characters=-1
			advance_line()
		if _speech.text==place.phrase and place.get("visible",-1)!=0:
			# A partly revealed sentence is safe to show in full on return.
			if _reveal: _reveal.kill()
			_speech.visible_characters=-1
			_cursor.show()

func resume_conversation(show_page: Callable) -> void:
	if _paused_view.is_empty() or s.trade.queue.is_empty() or not is_same(s.trade.queue.front(),_visitor):
		show_page.call("dialog")
		return
	var back:=_paused_view
	_paused_view={}
	_returning=back.answered
	direct_sale=back.direct
	row_page=back.row
	_resume_quote=back.expanded
	show_page.call(back.page,back.arg)
	_resume_quote=false

func return_to_speaker(show_page: Callable) -> bool:
	if _flow and _flow.reviewing:
		_flow.resume()
		return true
	var destination: String
	match page:
		"more": destination="dialog"
		"talk": destination="more"
		"bid":
			if not direct_sale: return false
			destination=_origin
		"goods","booking": destination=_origin
		"market":
			if arg!="tao": return false
			destination=_origin
		_: return false
	_returning=true
	show_page.call(destination)
	return true

func focus_breakdown() -> void:
	for b in _choices:
		if b.text in ["核对","收起"]:
			b.grab_focus()
			return

func _water_available() -> bool:
	if s.flow.modern: return s.inv.owned().any(func(i):return s.inv.sellable(i) and s.inv.proof_floor(i)>=60)
	return s.inv.owned().any(func(i): return i.kind=="water" and i.get("order","")=="" and s.trade.held_for(i.id)=="")

func _dialog() -> void:
	_visit()
	if s.flow.modern:
		s.trade.greet(s)
		if page=="more": s.trade.hear(s.day,s.lid_read())
	var g: Dictionary=s.trade.current()
	_area(0,0,1600,900)
	var restore:=_returning
	_returning=false
	var choices:=_responses_data(g)
	_active_answers=choices
	_spoken=preload("res://core/stock_text.gd").source(g.more if page=="more" else g.line)
	if page=="more" and g.id=="tao":
		# The question belongs to the next turn. Don't require a second reading.
		_told="星期四是老梁的字。他说回来吃饭的。" if s.lid_read() and (not s.flow.modern or g.get("lid_story",false)) else g.more.get_slice("\n",0)
		var past:=_history.duplicate()
		var current:=_told
		if _said!="":
			past.append({"voice":"guest","body":_told})
			past.append({"voice":"guest","body":_tomorrow()})
			current=_said
		_answers(current,choices.lines,choices.actions,past)
		return
	if not s.flow.modern and page=="more" and not g.has("keepsake") and s.bench.visiting(s):
		_spoken+="\n我还带了台唱机。"+s.bench.request(s.day.day).terms
	if not g.get("important",false):
		# Ordinary visitors retain their existing direct action shortcuts.
		if not g.has("pickup") and not g.has("bench_return"):
			_bind_actions(choices.actions)
		if not (s.flow.modern and (g.has("pickup") or g.id=="first")): shortcuts[KEY_SPACE]="dismiss"
	_bind_trade_pack()
	if restore:
		_responses_view()
		return
	_size=42 if large_type else 28
	var width:=1052 if large_type else 866
	if speaker:
		_byline=_label(g.name,0,0,width,T.px(34),T.px(20),T.SOFT)
		_byline.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_speech=_label("",0,0,width,120,_size)
	_speech.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	Reading.typeset(_speech,_size,60 if large_type else 40)
	_speech.accessibility_name=g.name
	_cursor=Control.new()
	card.add_child(_cursor)
	_cursor.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_cursor.draw.connect(_draw_prompt)
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	_paginate(_spoken)
	advance_line()

# Place each already paginated beat below the actors. Measure the full
# phrase before the first glyph appears so the text stays still as it reveals.
func _place_phrase() -> void:
	var line:=60 if large_type else 40
	var width:=0.
	var final_width:=0.
	for row in _speech.text.split("\n"):
		final_width=T.story().get_string_size(row,0,-1,_size).x
		width=maxf(width,final_width)
	var height:=line*(1+_speech.text.count("\n"))
	var byline_height:=T.px(30) if _byline else 0
	var bottom:=maxi(817,690+height+byline_height)
	_speech.size.y=height
	_speech.position=Vector2(800-_speech.size.x*.5,bottom-height)
	_cursor.position=Vector2(800+final_width*.5+21,bottom-line*.43)
	if _byline:
		width=maxf(width,T.FONT.get_string_size(_byline.text,0,-1,T.px(20)).x)
		height+=byline_height
		_byline.size.y=byline_height
		_byline.position=Vector2(800-_byline.size.x*.5,bottom-height)
	width=ceili(width)+116
	_slip=Rect2(800-width*.5,bottom-height-11,width,height+22)
	queue_redraw()

func _draw_prompt() -> void:
	if _cursor: T.pointer(_cursor,Vector2.ZERO,Color(T.SOFT,.86),5.0)

func _tomorrow() -> String:
	return _visitor.more.get_slice("\n",1)

func _tao_order_available() -> bool:
	return (s.flow.modern or s.market.orders.size()<3 and s.day.pressure<4) and not s.market.offer(s,true).is_empty()

func _talk() -> void:
	_visit()
	_returning=false
	_area(0,0,1600,900)
	var g: Dictionary=s.trade.current()
	var lines:=["照常开。","今晚得出去一趟。"]
	var actions:=["reply/open","reply/night"]
	if _tao_order_available():
		lines.append("替你留一瓶。")
		actions.append("market/tao")
	var past:=_history.duplicate()
	if _told!="": past.append({"voice":"guest","body":_told})
	_answers(_tomorrow(),lines,actions,past)

func _responses_data(g: Dictionary) -> Dictionary:
	var lines:=["看看货单。" if g.seller else "看看现货。","问问近况。","今天算了。","慢走。"]
	var actions:=["goods","more","reject","dismiss"]
	if g.id=="tao":
		if _water_available():
			lines[0]="这瓶给你。"
			actions[0]="offer_water"
		else: lines[0]="看看别的。"
		lines[1]="另一份谁来领？" if "两份" in g.line else "问问近况。"
		lines[2]="今天不卖了。"
		if s.flow.modern:
			lines[2]="再说一遍。"
			actions[2]="repeat_line"
			lines[3]="略过顾客。"
		if page=="more":
			if _said=="":
				lines[1]="说说明天的安排。"
				actions[1]="talk"
			elif _tao_order_available():
				lines[1]="替你留一瓶。"
				actions[1]="market/tao"
			else:
				lines[1]="回到买卖。"
				actions[1]="dialog"
		elif not _history.is_empty(): lines[1]="再听听刚才的话。"
		elif s.lid_read() and not s.trade.clues.has("lid"): lines[1]="问问盒盖的字。"
	elif page=="more":
		lines[1]="回到买卖。"
		actions[1]="dialog"
	if not g.seller and not g.story and not s.market.offer_booking(s,g).is_empty():
		lines[2]="替你订货。"
		actions[2]="booking"
	if s.flow.modern and not g.story and not g.seller and not g.has("bench_return") and g.id!="tao":
		lines=["看看现货。","再说一遍。","问问近况。","略过顾客。"]
		actions=["goods","repeat_line","more","dismiss"]
		if not g.get("street_pick",false) and not g.id.begins_with("coast_"):
			lines[0]=g.get("offer_label",lines[0])
			lines[2]=g.get("ask_label",lines[2])
		if page=="more":
			if not s.market.offer_booking(s,g).is_empty():
				lines[2]="替你订货。"
				actions[2]="booking"
			else:
				lines.remove_at(2)
				actions.remove_at(2)
	if g.has("keepsake"):
		lines=[g.ask,"先不接。"] if page=="dialog" else ["我接了。","这回先不接。"]
		actions=["more","dismiss"] if page=="dialog" else ["keep_accept","dismiss"]
		if page=="dialog":
			lines.append("再说一遍。")
			actions.append("repeat_line")
	elif g.id=="first":
		lines=["有钱吗？","再说一遍。","今天没货。"]
		actions=["goods","repeat_line","no_stock"]
	elif g.id=="dockworker":
		lines=["听他说下去" if page=="dialog" else "再听一遍","看看你需要什么","略过顾客"]
		actions=["more","goods","dismiss"]
		if page=="dialog" and s.flow.modern:
			lines.append("再说一遍。")
			actions.append("repeat_line")
		var proposal:Dictionary=s.market.worker_offer(s) if page=="more" else {}
		if proposal:
			var when:="明天" if proposal.due==s.day.day+1 else "第 %d 天"%proposal.due
			lines.insert(2,when+"给你留份口粮。")
			actions.insert(2,"worker_order")
	elif g.id=="rain":
		if s.trade.rain_reply<0:
			lines=["再说一遍。"]+s.trade.RAIN_REPLIES
			actions=["repeat_line","rain_answer/0","rain_answer/1","rain_answer/2"]
		else:
			lines=["记下了。"] if page=="more" else ["接着说。"]
			actions=["conclude"] if page=="more" else ["more"]
	elif g.has("pickup"):
		var o: Dictionary=s.market.orders.get(g.pickup,{})
		var ready: bool=not o.is_empty() and s.market.locked(s,o).size()==o.qty
		lines=["交货　收 %d G"%g.budget if ready else "还没备齐。","今晚送到交货箱。"]
		actions=["collect_order" if ready else "more","dismiss"]
		if s.flow.modern:
			lines=["核对这笔订单。"]
			actions=["collect_order"]
	elif g.get("important",false):
		lines=["听他说下去。" if page=="dialog" else "记下了。"]
		actions=["more" if page=="dialog" else "conclude"]
		if page=="more" and s.trade.closing and s.trade.queue.size()==1: lines[0]="记下了，打烊。"
	elif g.has("bench_return"):
		lines=["哪一台？","慢走。"] if page=="dialog" else ["记下了。"]
		actions=["more","dismiss"] if page=="dialog" else ["dismiss"]
	elif not s.flow.modern and page=="more" and s.bench.visiting(s):
		lines[2]="收下唱机。工钱 12 G，后天交。"
		actions[2]="intake"
	return {"lines":lines,"actions":actions}

func _responses_view() -> void:
	if _responses: return
	mouse_default_cursor_shape=Control.CURSOR_ARROW
	if _speech: _speech.hide()
	if _cursor: _cursor.hide()
	if _byline: _byline.hide()
	var last:=_spoken.get_slice("\n",_spoken.count("\n"))
	if _said!="": last="「"+_said+"」"
	_answers(last,_active_answers.lines,_active_answers.actions)

func _bind_trade_pack() -> void:
	if not s.flow.modern or not s.trade.serving: return
	for binding in [KEY_TAB,KEY_B]:
		var key:=KeyMap.key(binding)
		if not shortcuts.has(key): shortcuts[key]="trade_pack"

func _bind_actions(actions: Array) -> void:
	shortcuts.clear()
	for i in mini(actions.size(),4):
		shortcuts[KEY_1+i]=actions[i]

func _answers(last: String, lines: Array, actions: Array, past:=[]) -> void:
	_responses=true
	_active_answers={"lines":lines,"actions":actions}
	_bind_actions(actions)
	var column: bool=page=="talk" or (page=="more" and _visitor.get("id","")=="tao")
	_flow=Reading.new()
	card.add_child(_flow)
	var selected:=int(_preferred.get(page,0))
	_flow.layout(self,last,lines,actions,past,column,selected)
	var mark: Dictionary=_remembered.get(page,{})
	if not mark.is_empty():
		mark.focus=selected
		_flow.restore(mark)
	if page!="talk":
		var g: Dictionary=s.trade.current()
		if not g.get("important",false):
			if "dismiss" in actions: shortcuts[KEY_SPACE]="dismiss"
			if not s.flow.modern or (g.id!="first" and not s.trade.closing): _close_shop(column)
	_bind_trade_pack()
	queue_redraw()

func _close_shop(_column: bool) -> void:
	# A separate till action, never a numbered dialogue response.
	var w:=T.px(172 if show_keys else 120)
	var h:=T.px(52)
	var left:=68
	var top:=844-h
	var close:=T.button(card,"C　提前打烊" if show_keys else "提前打烊",Rect2(left,top,w,h),command.emit.bind("close_early"),false,T.px(20))
	close.add_theme_color_override("font_color",T.SOFT)
	var wash:=Control.new()
	close.add_child(wash)
	wash.show_behind_parent=true
	wash.mouse_filter=MOUSE_FILTER_IGNORE
	wash.draw.connect(func(): T.carbon(wash,Rect2(0,0,w,h).grow(7),.987 if deep_ink else .77))
	_flow.service=close
	close.visible=not _flow.reviewing and not _flow.reading
	shortcuts[KEY_C]="close_early"

func _reserve_guest() -> void:
	var item: Dictionary=s.inv.items.get(arg,{})
	if item.is_empty():
		_choice("已转手","这件已不在店里。","返回","back")
		return
	var t=s.trade
	var names: Dictionary=t.regulars()
	var ids:=names.keys().filter(func(key): return t.can_hold(item,key))
	var current: String=t.held_for(arg)
	var w:=872 if large_type else 704
	var step:=T.px(62)
	var y:=188 if large_type else 155
	_card("预留"+s.inv.info(item.kind).name,w,y+ids.size()*step+step+52,false)
	_label("仍可自用、加工或交单。",44,91,w-88,step,T.px(22),T.SOFT)
	for key in ids:
		var row:=_btn(names[key],"hold_for/"+key,42,y,w-84,false,step-5,T.px(24))
		row.accessibility_name=("已留给" if current==names[key] else "留给")+names[key]
		Layout.mark(row,current==names[key],true)
		y+=step
	_btn("返回","back",42,y+23,185,false,step,T.px(22))
	if current!="": _btn("取消留货","hold_for/free",w-287,y+23,245,false,step,T.px(22))

func _paginate(body: String) -> void:
	var count:=2 if large_type else 3
	for beat in body.split("\n",false):
		var rows:=Reading.rows(beat,int(_speech.size.x),_size)
		for i in range(0,rows.size(),count):
			_phrases.append("\n".join(rows.slice(i,i+count)))

func advance_line() -> void:
	if not _speech or _responses: return
	if _speech.visible_characters>=0 and _speech.visible_ratio<1.0:
		if _reveal: _reveal.kill()
		_speech.visible_characters=-1
		_cursor.show()
		return
	if _phrases.is_empty():
		_responses_view()
		return
	if _reveal: _reveal.kill()
	_speech.text = _phrases.pop_front()
	_place_phrase()
	_speech.visible_characters=-1
	if instant or quiet_motion: return
	_cursor.hide()
	_speech.visible_characters=0
	_reveal=create_tween()
	for i in _speech.text.length():
		var ch := _speech.text[i]
		_reveal.tween_interval(.036)
		_reveal.tween_callback(_speech.set_visible_characters.bind(i+1))
		if ch in "！？。…，" and i+1<_speech.text.length() and _speech.text[i+1] not in "！？。…，":
			_reveal.tween_interval(.06 if ch=="，" else .12)
	_reveal.tween_callback(_cursor.show)

func _goods() -> void:
	var g: Dictionary=s.trade.current()
	var rows: Array=g.offers if g.seller else s.inv.owned()
	if not g.seller:
		rows.sort_custom(func(a,b):
			var ra:=0 if a.kind==g.kind else (1 if s.trade.accepts(g,a.kind) else 2)
			var rb:=0 if b.kind==g.kind else (1 if s.trade.accepts(g,b.kind) else 2)
			return ra<rb if ra!=rb else a.id<b.id)
	var width:=590 if large_type else 464
	var px:=36 if large_type else 24
	var sub:=30 if large_type else 20
	var count:=3 if large_type else 4
	var pages:=maxi(1,ceili(rows.size()/float(count)))
	row_page=clampi(row_page,0,pages-1)
	_area(1544-width,144 if large_type else 212,width,696 if large_type else 628)
	var heading: String=g.name if g.seller else "求购　"+str(s.inv.info(g.kind).name)
	if g.has("purpose"): heading=g.purpose
	_label(heading,28,18,width-56,64,39 if large_type else 26).add_theme_font_override("font",T.story())
	var rule:=ColorRect.new()
	card.add_child(rule)
	rule.position=Vector2(28,89 if large_type else 78)
	rule.size=Vector2(125,1)
	rule.color=T.RULE
	if rows.is_empty(): _label("没有可交易的物品",28,114,width-56,60,px,T.SOFT)
	var focus_index:=0
	for n in count:
		var idx:=row_page*count+n
		if idx>=rows.size(): break
		var item: Dictionary=rows[idx]
		var y: int=(110+n*154) if large_type else (88+n*108)
		var h:=144 if large_type else 98
		var price: int=item.price if g.seller else s.trade.quote(s.inv,item.id)
		var verb: String=("purchase/"+str(idx)) if g.seller else ("bid/"+str(item.id))
		var title: String=s.inv.info(item.kind).name
		var place: String="" if g.seller else SOURCE[item.loc]+"　"
		var amount:="%d G"%price
		if not price:
			amount="超预算" if not s.trade.batch(s.inv,item.id).is_empty() and s.trade.accepts(g,item.kind) else "不收"
		var row:=_btn("",verb,18,y,width-36,false,h,px)
		row.focus_entered.connect(_preview.bind(item.kind))
		row.accessibility_name="%s　%s%d 分　%s"%[title,place,item.q,amount]
		var side:=86 if large_type else 62
		_icon(item.kind,28,y+((h-side)>>1),side)
		var start:=side+(54 if large_type else 46)
		var end:=width-28
		var gap:=ceili(T.FONT.get_string_size(amount,0,-1,px).x)+16
		var text_width:=end-start-gap
		var wrapped:=Reading.rows(title,text_width,px,T.FONT)
		var line:=48 if large_type else 34
		var top:=y+(h-line*(wrapped.size()+1))/2
		var label:=_label("\n".join(wrapped),start,int(top),text_width,wrapped.size()*line,px)
		label.add_theme_constant_override("line_spacing",line-ceili(T.FONT.get_height(px)))
		_label("%s%d 分"%[place,item.q],start,int(top)+line*wrapped.size(),text_width,line,sub,T.SOFT)
		T.label(card,amount,Rect2(end-gap,y,gap,h),px,T.PAPER if price else T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
		if _return_goods==verb.get_slice("/",1): focus_index=n
	var y:=int(card.size.y)-(100 if large_type else 86)
	var h:=78 if large_type else 56
	_btn("返回","back",20,y,135,false,h,33 if large_type else 22)
	if pages>1:
		var turn:=145 if large_type else 98
		if row_page>0: _btn("上一页","prev",width-2*turn-38,y,turn,false,h,sub)
		if row_page+1<pages: _btn("下一页","next",width-turn-22,y,turn,false,h,sub)
		T.label(card,"%d / %d"%[row_page+1,pages],Rect2(148,y,width-2*turn-186,h),27 if large_type else 18,T.SOFT,HORIZONTAL_ALIGNMENT_CENTER)
	_choices[focus_index].grab_focus()

func _preview(kind: String) -> void:
	if page=="goods": preview.emit(kind)

func _receipt() -> void:
	if _resume_quote: expanded=true
	preload("res://ui/receipt.gd").render(self)

const Layout = preload("res://ui/ledger.gd")

var _facility:="store"

func _plans() -> void:
	if s.flow.modern:
		var routes:={"place/decor":"旧物收藏"}
		if not s.gear.current(s).is_empty(): routes["gear"]="星潮"
		if s.flow.rank>=2 and s.day.shop!="open": routes["shop/expand"]="建筑扩建"
		if s.facilities.known: routes["shop/unlocked"]="已解锁蓝图"
		routes["shop/shop"]="设施商城"
		Layout.open(self,"旧物与陈设",566,142+routes.size()*74,626,184+routes.size()*74)
		var row:=0
		for cmd in routes:
			Layout.button(self,routes[cmd],cmd,51,100+row*74,464,row==0,59,22)
			row+=1
		return
	Layout.open(self,"工坊",1080,742,1312,760)
	paint(6,Rect2(-16,108,334,385))
	var bench:={"desk/rack":"手作台"}
	var i:=0
	for cmd in bench:
		Layout.button(self,bench[cmd],cmd,216+187*i,22,177,false,60,22)
		i+=1
	if arg in Workshop.NAMES: _facility=arg
	var active:String=_facility
	var built:bool={"store":s.inv.built,"sign":s.day.sign,"waterworks":s.day.waterworks}[active]
	var effects:={"store":"12 × 8 格","sign":"次晨曝光 +2","waterworks":"原水 → 饮用水"}
	i=0
	for id in Workshop.NAMES:
		var tab:=Layout.button(self,Workshop.NAMES[id],"build/"+id,344+i*232,117,207,false,59,22)
		Layout.mark(tab,id==active)
		i+=1
	Layout.icon(self,active,375,208,113)
	Layout.label(self,effects[active],552,237,460,61,24)
	if built:
		if active=="waterworks": Layout.button(self,"制水","industry/item:water",790,421,218,true)
		Layout.button(self,"移位","place/"+active,525 if active=="waterworks" else 790,421,218,active!="waterworks")
	else:
		i=0
		for k in Workshop.COSTS[active]:
			var need:int=Workshop.COSTS[active][k]
			var have:int=s.inv.count_kind(k)
			var x:=373+i*219
			Layout.icon(self,k,x,341,57)
			var qty:=Layout.label(self,"%d / %d"%[have,need],x+69,341,139,57,22,T.SOFT if have>=need else T.RUST)
			qty.accessibility_name="%s，现有 %d，需要 %d"%[s.inv.info(k).name,have,need]
			i+=1
		Layout.button(self,"选址","place/"+active,807,432,201,true,64)
	_line(529)
	var links:={"industry/queue":"农田与生产","market/expand":"扩建","place/decor":"旧物收藏",
		"gear":"星潮","hall/garden":"温室","hall/brew":"酒坊","hall/mill":"制造间"}
	i=0
	for cmd in links:
		Layout.button(self,links[cmd],cmd,43+250*(i%4),554+(i>>2)*76,239,false,60,22)
		i+=1

func _make() -> void:
	Layout.open(self,"供水台",792,414,1024,478)
	var found := false
	for item in s.inv.owned():
		if item.kind == "raw":
			found = true
			Layout.icon(self,"raw",50,137,64)
			Layout.label(self,"原水  %d 分    →    饮用水  %d 分" % [item.q,item.q],144,145,576,58,24)
			Layout.button(self,"开工   1 小时","produce/"+item.id,466,301,274,true)
			break
	if not found:
		Layout.label(self,"缺原水    ·    雨巷公寓 B1 水箱",52,154,655,58,24,T.RUST)
	Layout.button(self,"返回","build",52,301,185)

func _journal() -> void:
	preload("res://ui/journal.gd").render(self)
