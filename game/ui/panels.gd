extends Control
## Each view is a projection of the session. Only the game controller mutates it.
signal command(id: String)
signal preview(kind: String)
const PAPER_SHEET = preload("res://art/lunch.png")
const PORTRAITS = preload("res://art/portraits.png")
const T = preload("res://ui/theme.gd")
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
var row_page := 0
var _speech: Label
var _cursor: Control
var _face: Sprite2D
var _byline: Label
var _slip := Rect2()
var _return_goods := ""
var expanded := false
var direct_sale:=false
var _responses := false
var large_type := false
var show_keys := true
var auto_zoom := true
const OPTIONS := {
	"large":["large_type","文字大小",false,"150%","100%"],
	"ink":["deep_ink","文字底色",false,"深墨","淡墨"],
	"instant":["instant","对白",false,"即时全文","逐字"],
	"speaker":["speaker","说话人姓名",false],
	"show_keys":["show_keys","按键提示",true],
	"captions":["captions","环境声字幕",false],
	"auto_zoom":["auto_zoom","镜头推近",true],
	"quiet_motion":["quiet_motion","减少界面动效",false]
}
var instant := false
var speaker := false
var quiet_motion := false
var captions := false
var deep_ink := false
var _size := 28
var _phrases: Array[String] = []
var _reveal: Tween
var _fade: Tween
var _choices: Array[Button] = []

func setup(session, audio) -> void:
	T.prepare()
	s = session
	sound = audio
	size = Vector2(1600,900)
	mouse_filter = MOUSE_FILTER_STOP
	hide()

func clear() -> void:
	if page=="radio": sound.radio(-1)
	if _reveal: _reveal.kill()
	if _fade: _fade.kill()
	modulate.a = 1.0
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_speech = null
	_face = null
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
	page = ""
	hide()

func _draw() -> void:
	match page:
		"pack","night","routes","echo","inspect","radio","lock","trunk","skills","phone","hands","sew":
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
				T.shade(self,_slip.grow(96),Vector2(.48,.56),.42)
				T.carbon(self,_slip,.988 if deep_ink else .875)
				if _responses and page in ["dialog","more"]:
					var short: bool=s.trade.current().get("important",false)
					T.carbon(self,Rect2(1186,766 if short else 709,324,89 if short else 146),.98 if deep_ink else .84)
		_:
			if is_instance_valid(card):
				# Keep the far side of the room visible even with a ledger open.
				var body:=Rect2(card.position,card.size).grow(16)
				T.shade(self,body.grow(108),Vector2(.48,.56),.42)
				T.carbon(self,body,.988 if deep_ink else .875)

func _label(body: String, x: int, y: int, w: int, h := 44, sz := 22, color := T.PAPER) -> Label:
	return T.label(card,body,Rect2(x,y,w,h),sz,color)

func _paragraph(body: String, x: int, y: int, w: int, h: int, sz := 23, color := T.PAPER) -> Label:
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

func _btn(title: String, id: String, x: int, y: int, w: int, accent := false, h := 56, sz := 22) -> Button:
	var b := T.button(card,title,Rect2(x,y,w,h),command.emit.bind(id),accent,sz)
	if title!="×": _choices.append(b)
	return b

func _input(ev: InputEvent) -> void:
	if not visible: return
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
			_choices[start if idx<0 else wrapi(idx+direction,0,_choices.size())].grab_focus()
		KEY_ENTER,KEY_KP_ENTER:
			if idx>=0 or owner_control: return # Let the focused button accept the key.
			if _speech: advance_line()
			else: _choices[0].grab_focus()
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
	var anchored:=page in ["booking","hold","skip","time"] or (page=="market" and arg.begins_with("counter"))
	_area((1600-w)*.5 if anchored else 1544-w,835-h if anchored else minf(465-h*.5,856-h),w,h)
	_label(title,42,24,w-140,56,32).add_theme_font_override("font",T.story())
	if with_close:
		_btn("×","back",w-90,28,50,false,48,27)
	_line(100)

func _right(body: String, y: int, sz := 24, tone := T.PAPER) -> Label:
	return T.label(card,body,Rect2(0,y,card.size.x-12,44),sz,tone,HORIZONTAL_ALIGNMENT_RIGHT)

func _choice(title: String, body: String, confirm: String, id: String) -> void:
	_card(title,704,341)
	_paragraph(body,44,130,611,100,24)
	_btn("返回","back",44,241,166)
	_btn(confirm,id,367,241,292,true)

func view(id: String, value := "") -> void:
	_return_goods = arg if page in ["bid","purchase"] and id=="goods" else ""
	if page!=id or arg!=value: expanded=false
	clear()
	page = id
	arg = value
	# Short enough to keep repeat purchases and keyboard use responsive.
	if not quiet_motion and id not in ["more","bid","reserve","access","talk"]:
		modulate.a = 0.62
		_fade = create_tween()
		_fade.tween_property(self,"modulate:a",1.0,0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	show()
	queue_redraw()
	var d = s.day
	var inv = s.inv
	var t = s.trade
	match id:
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
			_area(397,611,778,196)
			var px:=33 if large_type else 27
			_label("Lv.%d　%s"%[t.level,t.level_name()],19,8,417,52,px)
			_right("今日 %d 人"%t.total,11,px)
			_label("%02d:00 收市"%(d.hour+1),20,60,355,47,px-3,T.SOFT)
			_btn("存根","market/counter",6,121,158,false,62,px)
			_btn("电话","phone",177,121,164,false,62,px)
			_btn("寄修","desk/mail",349,121,164,false,62,px)
			_btn("开门","open",555,121,200,true,62,px)
		"dialog","more":
			_dialog()
		"goods": _goods()
		"save_error":
			_card("这次没存上。",670,316,false)
			_paragraph(arg,43,118,580,76,22,T.SOFT)
			_btn("返回","back",48,220,143)
			_btn("另存","slots",245,220,163)
			if not store.auto_blocked(): _btn("重试","retry",450,220,153,true)
		"bid","reserve","purchase": _receipt()
		"time":
			var options := []
			for hour in [12,18,22]:
				if hour > d.hour: options.append(hour)
			_card("第 %d 日　%02d:00　%d°C" % [d.day,d.hour,d.temperature],616,158+options.size()*78)
			for n in options.size():
				var target: int = options[n]
				var desc: String = {12:"午后",18:"入夜",22:"收工"}[target]
				_btn("%02d:00       %s" % [target,desc],"wait/%d" % target,42,128+78*n,532,target==18)
		"skip":
			_choice("等到 %02d:00" % int(arg),"将错过" + ("今天营业" if d.shop=="fresh" else "") + ("和" if d.shop=="fresh" and arg=="22" else "") + ("今晚外出" if arg=="22" else "") + "。","确认等待","confirm/"+arg)
		"night","routes": preload("res://ui/routes.gd").render(self)
		"gear": preload("res://ui/gear.gd").render(self)
		"market": preload("res://ui/market.gd").render(self)
		"booking":
			var deal: Dictionary = s.market.offer_booking(s,t.current())
			if deal.is_empty(): _choice("预订","今天已留过单。","返回","back")
			else:
				var timing:String=s.market.arrival_warning(s,deal)
				_choice(deal.name+"的预订","%s × %d　≥ %d 分　　第 %d 日到期\n定金 %d G　尾款 %d G" % [inv.info(deal.kind).name,deal.qty,deal.min_q,deal.due,deal.deposit,deal.total-deal.deposit]+("\n"+timing if timing!="" else ""),"收下预订","booking")
		"talk":
			_area(0,0,1600,900)
			var answers := ["照常开。","今晚得出去一趟。"]
			var actions := ["reply/open","reply/night"]
			if not s.market.offer(s,true).is_empty():
				answers.append("替你留一瓶。")
				actions.append("market/tao")
			_answers("你这儿明天开吗？",answers,actions)
		"review":
			_card("第三十夜",828,472)
			_paragraph(s.market.review,46,129,728,213,24)
			_btn("收支","market/margins",43,362,194)
			_btn("开门迎客","back",541,362,225,true)
		"supper":
			_card("靠窗的位子",720,410)
			_paragraph("小满把饭盒递过去。老梁没接，先往窗边添了一把椅子。\n「都坐。今天一起吃。」",49,143,628,144,25)
			_btn("坐下","back",427,295,232,true)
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
			var cost := "木板 × 2     螺丝 × 2" + ("" if arg == "sign" else "     金属板 × 1")
			var when := "\n%02d:00   →   %02d:00" % [d.hour,d.hour+1]
			if d.hour==11 and d.shop=="fresh": when="\n完工时已过开门时间，今天开不了店。"
			_choice(Workshop.NAMES[arg],cost+when,"选址","place/"+arg)
		"journal": _journal()
		"pause":
			_card("雾港杂货铺",560,538,false)
			_btn("继续","back",42,133,476,true)
			_btn("操作","help",42,202,232)
			_btn("声音","sound",286,202,232)
			_btn("日志","journal",42,271,232)
			_btn("存档","slots",286,271,232)
			_btn("显示与辅助","access",42,340,232)
			_btn("制作与许可","license",286,340,232)
			_line(426)
			_btn("重新开始","reset",42,449,476,false,50,20)
		"access":
			_card("显示与辅助",636,716)
			var index := 0
			for key in OPTIONS:
				var opt: Array = OPTIONS[key]
				var enabled := bool(get(opt[0]))
				var y := 122+69*index+(18 if index>=6 else 0)
				var b := _btn("","option/"+key,38,y,560,false,62)
				var value_text: String = ("开" if enabled else "关") if opt.size()==3 else opt[3 if enabled else 4]
				_label(opt[1],64,y,294,62,27 if large_type else 22)
				T.label(card,value_text,Rect2(360,y,216,62),27 if large_type else 22,T.PAPER if enabled else T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
				b.accessibility_name = opt[1]+"　"+value_text
				if key==arg: b.grab_focus()
				index+=1
		"first_note":
			_area(239,164,460,580)
			var note_px:=33 if large_type else 27
			_note("封航前夜",0,0,33)
			_note("后厨",0,66,note_px)
			_note("水　%d 瓶" % inv.count_kind("water"),123,66,note_px)
			_note("饭　%d 份" % inv.count_kind("meal"),298,66,note_px)
			_note("陶叔来过。",0,180,note_px)
			_note("他问，明早还开门吗？",0,237,note_px)
			_note("我在门上贴了四个字。",0,351,note_px)
			_note("照 常 营 业",110,408,note_px+4,Color("803f29"))
			var shut:=_btn("合上","back",270,506,169,false,57,31 if large_type else 25)
			for tint in ["font_color","font_pressed_color","font_hover_color","font_focus_color"]:
				shut.add_theme_color_override(tint,Color("30291f") if tint=="font_color" else Color("7d3224"))
			shortcuts[KEY_E]="back"
			shortcuts[KEY_ENTER]="back"
		"settings":
			_card("设置",530,424)
			card.position=Vector2(75,244)
			_btn("显示与辅助","access",46,118,427)
			_btn("声音","sound",46,188,427)
			_btn("操作","help",46,258,427)
			_btn("制作与许可","license",46,328,427)
			_choices[0].grab_focus()
		"slots","load_menu":
			_card("读取存档" if id=="load_menu" else "存档",836,462)
			for n in range(1,4):
				var y:=127+92*(n-1)
				var title: String = store.slot_info(n)
				_label("%02d　%s" % [n,title],44,y,382,53,21)
				_btn("读取","slot_read/"+str(n),465,y,145).disabled = title in ["空档","损坏或版本不兼容"]
				if id=="slots": _btn("写入","slot_write/"+str(n),630,y,150).disabled = d.pressure>=5
		"slot_write","slot_read":
			var write := id=="slot_write"
			_choice("写入存档" if write else "读取存档",store.slot_info(int(arg))+"\n"+("替换这个位置的记录？" if write else "将离开当前进度。"),"确认写入" if write else "确认读取",("write/" if write else "load/")+arg)
		"reset":
			_choice("新的故事" if arg=="title" else "重新开始","自动存档会从第一天重写。手动存档仍会保留。","从第一天开始","new")
			_choices.front().grab_focus()
		"end":
			_card("离港",624,318,false)
			_label("第 %d 天，店主离开了雾港。" % d.day,43,122,540,60,25)
			_btn("账本","journal",43,219,142)
			_btn("读档","slots",185,219,132)
			_btn("重新开始","reset",334,219,246,true)
		"sound":
			_card("声音",620,677)
			for n in sound.LABELS.size():
				_label(sound.LABELS[n],48,130+n*87,105)
				var slide := HSlider.new()
				card.add_child(slide)
				slide.position = Vector2(160,130+n*87)
				slide.size = Vector2(410,48)
				slide.max_value = 1
				slide.step = 0.01
				slide.value = sound.levels[n]
				slide.value_changed.connect(func(v): sound.volume(n,v))
		"help":
			_card("操作",900,787)
			var keys := [
				["A  D","走动"],["W  S","上下楼"],["E","就近互动"],["左键","前往并互动"],
				["B","背包"],["右键物品","快速转移"],["R","旋转"],["F","全部拿取"],
				["H","交互提示"],["Tab  /  滚轮","视角 / 缩放"],["Shift","静步开关"],["T","等待 / 夜结"],
				["1 — 4","对话选项"],["空格","送客"],["Esc","返回 / 暂停"],["F1","操作"],
				["方向键  /  回车","选择 / 确认"],["点对白","补全 / 下一句"],
				["V","查看物品"],["Shift + 左键","快速转移"],
				["F  /  L","手电筒"],["R","检视回声匣"],["Q","回声 / 喝止"],["空格","侧闪"],
				["J","脉冲　体力 −1"],["C","提前打烊"]
			]
			for n in keys.size():
				var x := 48 + n%2*414
				var y := 109 + (n>>1)*50
				_label(keys[n][0],x,y,175,44,22,T.GOLD)
				_label(keys[n][1],x+168,y,230)
		"license":
			_card("制作与许可",1050,665)
			var text := TextEdit.new()
			card.add_child(text)
			text.position = Vector2(44,126)
			text.size = Vector2(962,490)
			text.editable = false
			text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			text.add_theme_font_override("font",T.FONT)
			text.add_theme_font_size_override("font_size",18)
			text.text = "雾港杂货铺  /  Godot Engine\n\n"+Engine.get_license_text()+"\n\n"+FileAccess.get_file_as_string("res://fonts/OFL.txt")
			var licenses := Engine.get_license_info()
			for k in licenses:
				text.text += "\n\n"+str(k)+"\n"+str(licenses[k])
			for entry in Engine.get_copyright_info():
				text.text += "\n"+str(entry)

func _note(body: String,x: int,y: int,px: int,tint:=Color("2f2922")) -> void:
	var l:=_label(body,x,y,466-x,48,px,tint)
	l.add_theme_font_override("font",T.story())
	l.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)

func _water_available() -> bool:
	return s.inv.owned().any(func(i): return i.kind=="water" and i.get("order","")=="" and s.trade.held_for(i.id)=="")

func _dialog() -> void:
	var g: Dictionary = s.trade.current()
	_area(0,0,1600,900)
	if not g.has("pickup"): _portrait(g)
	_size = 42 if large_type else 28
	_slip = Rect2(354,613,817,158) if not large_type else Rect2(290,603,1020,208)
	var x := int(_slip.position.x)+43
	var w := 573 if not large_type else 765
	if not _face: _slip.size.x=w+92
	if speaker or g.get("regular",false) or g.id in ["dockworker","dockreturn","notice","cen"] or g.has("pickup"):
		_byline = _label(g.name,x,int(_slip.position.y)+16,w,34,24 if large_type else 19,T.SOFT)
	_speech = _label("",x,int(_slip.position.y)+(48 if _byline else 18),w,141 if large_type else 115,_size)
	_speech.add_theme_font_override("font",T.story())
	_speech.add_theme_constant_override("line_spacing",4)
	_speech.accessibility_name = g.name
	_cursor = Control.new()
	card.add_child(_cursor)
	_cursor.position = Vector2(x+w,_slip.end.y-28)
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.draw.connect(_draw_prompt)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var body: String = g.more if page=="more" else g.line
	if page=="more" and s.bench.visiting(s):
		body+="\n我还带了台唱机。"+s.bench.request(s.day.day).terms
	if page=="more" and g.id=="tao" and s.lid_read():
		body="星期四是老梁的字。他说回来吃饭的。\n你这儿明天开吗？"
	_paginate(body)
	if g.get("important",false):
		advance_line()
		return
	if g.has("pickup") or g.has("bench_return"):
		shortcuts[KEY_SPACE]="dismiss"
		advance_line()
		return
	if g.id=="dockworker":
		shortcuts[KEY_1]="more"
		shortcuts[KEY_2]="goods"
		shortcuts[KEY_3]="dismiss"
	else:
		for n in 4:
			shortcuts[KEY_1+n] = ["goods","more","reject","dismiss"][n]
	if g.id=="tao" and _water_available(): shortcuts[KEY_1]="offer_water"
	shortcuts[KEY_SPACE] = "dismiss"
	advance_line()

func _draw_prompt() -> void:
	if _cursor: T.pointer(_cursor,Vector2.ZERO,Color("b7b5aaaf"),6.0)

func _responses_view() -> void:
	if _responses: return
	_responses = true
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_speech.hide()
	_cursor.hide()
	if _face: _face.hide()
	if _byline: _byline.hide()
	var g: Dictionary = s.trade.current()
	var lines := ["看看货单。" if g.seller else "看看现货。","问问近况。","今天算了。","慢走。"]
	var actions := ["goods","more","reject","dismiss"]
	if g.id=="tao":
		if _water_available():
			lines[0] = "这瓶给你。"
			actions[0] = "offer_water"
		else: lines[0] = "看看别的。"
		lines[1] = "另一份谁来领？" if "两份" in g.line else "问问近况。"
		lines[2] = "今天不卖了。"
		if page=="more":
			lines[1]="说说明天的安排。"
			actions[1]="talk"
		elif s.lid_read(): lines[1] = "问问盒盖的字。"
	elif page=="more":
		lines[1] = "回到买卖。"
		actions[1] = "dialog"
	if not g.seller and not g.story and not s.market.offer_booking(s,g).is_empty():
		lines[2]="替你订货。"
		actions[2]="booking"
	if g.id=="dockworker":
		lines=["听他说下去" if page=="dialog" else "再听一遍","看看你需要什么","略过顾客"]
		actions=["more","goods","dismiss"]
	elif g.has("pickup"):
		var o: Dictionary=s.market.orders.get(g.pickup,{})
		var ready: bool=not o.is_empty() and s.market.locked(s,o).size()==o.qty
		lines=["交货　收 %d G"%g.budget if ready else "还没备齐。","今晚送到交货箱。"]
		actions=["collect_order" if ready else "more","dismiss"]
	elif g.get("important",false):
		lines=["听他说下去。" if page=="dialog" else "记下了。"]
		actions=["more" if page=="dialog" else "conclude"]
	elif g.has("bench_return"):
		lines=["哪一台？","慢走。"] if page=="dialog" else ["记下了。"]
		actions=["more","dismiss"] if page=="dialog" else ["dismiss"]
	elif page=="more" and s.bench.visiting(s):
		lines[2]="收下唱机。工钱 12 G，后天交。"
		actions[2]="intake"
	_answers(_speech.text.get_slice("\n",_speech.text.count("\n")),lines,actions)
	_service_strip(g)

func _service_strip(g: Dictionary) -> void:
	var t=s.trade
	var text: String="已接待　%d / %d"%[t.served,t.total]
	if g.get("important",false):
		text="听完打烊" if t.closing else text
		_label(text,1198,776,318,58,22,T.SOFT)
		return
	_label(text,1240,719,292,52,23,T.SOFT)
	# Separate the shop command from numbered dialogue and arrow navigation.
	var close:=T.button(card,"C　提前打烊" if show_keys else "提前打烊",Rect2(1208,774,286,60),command.emit.bind("close_early"),false,24)
	close.add_theme_font_override("font",T.story())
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
	_card(s.inv.info(item.kind).name,650,304+ids.size()*62)
	_label("只限制零售。仍可自用、加工或交单。",45,116,567,58,22,T.SOFT)
	var y:=176
	for key in ids:
		_btn(("已留给" if current==names[key] else "留给")+names[key],"hold_for/"+key,42,y,565,false,57,24)
		y+=62
	_btn("返回","back",42,y+23,185)
	if current!="": _btn("取消留货","hold_for/free",358,y+23,229)

func _answers(last: String, lines: Array, actions: Array) -> void:
	var h := 58 if large_type else 50
	var wide := 850 if large_type else 735
	var total := h*lines.size()+75
	var left := 310 if large_type else 415
	var top := 857-total
	_slip=Rect2(left,top,wide,total)
	var px := 26 if large_type else 21
	while T.story().get_string_size(last,0,-1,px).x>wide-92 and px>18: px-=1
	_label(last,left+48,top+10,wide-92,45,px,T.SOFT).add_theme_font_override("font",T.story())
	for n in lines.size():
		shortcuts[KEY_1+n] = actions[n]
		var y := top+55+n*h
		var b := _btn("",actions[n],left+32,y,wide-64,false,h)
		b.accessibility_name = lines[n]
		b.mouse_entered.connect(b.grab_focus)
		if show_keys: _label(str(n+1),left+53,y,35,h,25 if large_type else 20,T.SOFT)
		_label(lines[n],left+(100 if show_keys else 52),y,wide-158,h,35 if large_type else 25).add_theme_font_override("font",T.story())
	_choices[0].grab_focus()
	queue_redraw()

func _paginate(body: String) -> void:
	var face := T.story()
	var units := RegEx.new()
	units.compile("[0-9]+(?:[.：:][0-9]+)?[ 　]*[G份天克小时瓶分]?|……|.")
	for beat in body.split("\n",false):
		var rows: Array[String]=[]
		var line := ""
		for hit in units.search_all(beat):
			var token: String = hit.get_string()
			var w := _speech.size.x
			if face.get_string_size(line+token,0,-1,_size).x>w and not line.is_empty():
				var cut := line.length()
				if token in "，。？！、」”）" or line.right(1) in "「“（": cut-=1
				rows.append(line.left(cut))
				line=line.substr(cut)
			line+=token
		if line!="": rows.append(line)
		while not rows.is_empty():
			var part: String = rows.pop_front()
			if not rows.is_empty(): part+="\n"+str(rows.pop_front())
			_phrases.append(part)

func _portrait(g: Dictionary) -> void:
	var portrait := Sprite2D.new()
	_face=portrait
	card.add_child(portrait)
	portrait.texture = PORTRAITS
	var index := 0 if g.id=="tao" else (2 if g.seller else 1)
	var tile := Vector2(PORTRAITS.get_width()/3.0,PORTRAITS.get_height())
	portrait.region_enabled = true
	portrait.region_rect = Rect2(Vector2(tile.x*index,0),tile).grow(-4.0)
	var cast:=preload("res://world/cast_faces.gd")
	if cast.CELLS.has(g.id):
		portrait.texture=cast.PAINT
		portrait.region_rect=cast.crop(g.id)
		tile=portrait.region_rect.size
	portrait.region_filter_clip_enabled = true
	portrait.position = Vector2(1191,705) if large_type else Vector2(1070,683)
	portrait.scale = Vector2.ONE*139.0/tile.x
	portrait.modulate = Color("f6f4f2")
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ink := ShaderMaterial.new()
	ink.shader = PORTRAIT_INK
	var region := portrait.region_rect
	ink.set_shader_parameter("crop",Vector4(region.position.x,region.position.y,region.size.x,region.size.y))
	portrait.material = ink

const PORTRAIT_INK = preload("res://ui/portrait.gdshader")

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
	_speech.visible_characters=-1
	if instant or quiet_motion: return
	_cursor.hide()
	_speech.visible_characters=0
	_reveal=create_tween()
	for i in _speech.text.length():
		var ch := _speech.text[i]
		_reveal.tween_interval(.036)
		_reveal.tween_callback(_speech.set_visible_characters.bind(i+1))
		if ch in "！？。…，": _reveal.tween_interval(.06 if ch=="，" else .12)
	_reveal.tween_callback(_cursor.show)

func _goods() -> void:
	var g: Dictionary = s.trade.current()
	var rows: Array = g.offers if g.seller else s.inv.owned()
	if not g.seller:
		rows.sort_custom(func(a,b):
			var ra:=0 if a.kind==g.kind else (1 if s.trade.accepts(g,a.kind) else 2)
			var rb:=0 if b.kind==g.kind else (1 if s.trade.accepts(g,b.kind) else 2)
			return ra<rb if ra!=rb else a.id<b.id)
	_area(1131,241,401,598)
	row_page = clampi(row_page,0,maxi(0,(rows.size()-1)>>2))
	var heading: String = g.name if g.seller else "求购  "+str(s.inv.info(g.kind).name)
	if g.has("purpose"): heading=g.purpose
	_label(heading,12,6,315,53,27).add_theme_font_override("font",T.story())
	if rows.is_empty():
		_label("没有可交易的物品",12,114,365,60,24,T.SOFT)
	for n in 4:
		var idx := row_page*4+n
		if idx >= rows.size(): break
		var i: Dictionary = rows[idx]
		var y := 76+n*108
		var price: int = i.price if g.seller else s.trade.quote(s.inv,i.id)
		var verb := ("purchase/"+str(idx)) if g.seller else ("bid/"+str(i.id))
		var name_text: String = s.inv.info(i.kind).name
		var place: String = "" if g.seller else SOURCE[i.loc]+"   "
		# The complete row, including the item illustration, is one target.
		var row := _btn("",verb,0,y,400,false,99,24)
		row.mouse_entered.connect(_preview.bind(i.kind))
		row.focus_entered.connect(_preview.bind(i.kind))
		row.accessibility_name = "%s   %s%d 分   %d G" % [name_text,place,i.q,price]
		_icon(i.kind,8,y+14,65)
		_label(name_text,94,y+5,185,43,24)
		_label("%s%d 分" % [place,i.q],94,y+48,185,36,19,T.SOFT)
		_right("%d G" % price if price else "不收",y+23,24,T.GOLD if price else T.SOFT)
		if _return_goods==verb.get_slice("/",1): row.grab_focus()
	if rows.size()>4:
		if row_page>0: _btn("上一页","prev",0,530,120)
		if (row_page+1)*4<rows.size(): _btn("下一页","next",121,530,120)
	_btn("返回","dialog",273,530,127,false,56,25)

func _preview(kind: String) -> void:
	if page=="goods": preview.emit(kind)

func _receipt() -> void:
	preload("res://ui/receipt.gd").render(self)

func _plans() -> void:
	_card("工坊",886,774)
	_btn("手作台","desk/rack",214,24,152,true,56,24)
	_btn("缝制","sew",375,24,139,false,56,24)
	_btn("旧物收藏","place/decor",556,24,208,false,56,24)
	_btn("组装","skills/bench",42,670,155)
	_btn("星潮","gear",207,670,130)
	_btn("温室","hall/garden",350,670,136)
	_btn("酒坊","hall/brew",503,670,136)
	_btn("制造间","hall/mill",656,670,168)
	_btn("手艺笔记","skills/pick",42,588,205,true)
	_btn("农田与生产","industry/queue",255,588,205)
	_btn("排班","industry/staff",472,588,170)
	_btn("扩建","market/expand",645,588,185)
	var ids := ["store","sign","waterworks"]
	var effects := ["仓库  12 × 8","次晨曝光 +2","原水  →  饮用水"]
	var built := [s.inv.built,s.day.sign,s.day.waterworks]
	for n in ids.size():
		var y := 133+n*142
		var id: String = ids[n]
		_icon(id,44,y+3,78)
		_label(Workshop.NAMES[id],143,y,198,47,26)
		_label(effects[n],143,y+46,204,40,19,T.SOFT)
		if built[n]:
			if n==2: _btn("制水","industry/item:water",670,y+17,161,true)
			_btn("移位","place/"+id,497 if n==2 else 670,y+17,161)
		else:
			var j := 0
			for k in Workshop.COSTS[id]:
				var need: int = Workshop.COSTS[id][k]
				var have: int = s.inv.count_kind(k)
				_icon(k,363+j*85,y,52)
				_label("%d/%d" % [have,need],372+j*85,y+53,74,37,20,T.MINT if have>=need else T.RUST)
				j += 1
			_btn("施工   1 小时","project/"+id,642,y+19,192)
		if n<2: _line(y+118)

func _make() -> void:
	_card("供水台",742,352)
	var found := false
	for item in s.inv.owned():
		if item.kind == "raw":
			found = true
			_icon("raw",50,137,64)
			_label("原水  %d 分    →    饮用水  %d 分" % [item.q,item.q],144,145,536,50,25)
			_btn("开工   1 小时","produce/"+item.id,419,247,274,true)
			break
	if not found:
		_label("缺原水    ·    雨巷公寓 B1 水箱",52,154,600,50,24,T.GOLD)
	_btn("返回","build",52,247,185)

func _journal() -> void:
	_card("港区日志",960,667)
	_label("维克·雷恩　／　老雷",545,29,342,47,22,T.SOFT)
	var logview := RichTextLabel.new()
	card.add_child(logview)
	logview.position = Vector2(48,130)
	logview.size = Vector2(868,482)
	logview.add_theme_font_override("normal_font",T.FONT)
	logview.add_theme_font_size_override("normal_font_size",23)
	logview.add_theme_constant_override("line_separation",9)
	logview.push_color(T.GOLD)
	logview.add_text("第 %d 日    %02d:00\n" % [s.day.day,s.day.hour])
	logview.pop()
	if s.market.flags.get("morning_book",false): logview.add_text("封航前夜，陶叔问明早开不开门。我在门上贴了「照常营业」。\n")
	if s.broadcast: logview.add_text(s.copy["story.radio"]+"\n")
	if s.tao: logview.add_text(s.copy["story.tao"]+"\n")
	if s.lid_read():
		logview.add_text(s.copy["story.seen"]+"\n")
		logview.add_text(s.copy["story.kept" if s.inv.count_kind("clue") else "story.gone"]+"\n")
	if s.harbor.ledger_read: logview.add_text("值班簿上，周四代班的是梁。改班车去了南堤。\n")
	if s.harbor.registered: logview.add_text("老梁和车队六名工人都登记了。\n")
	elif s.harbor.driver_found: logview.add_text("老梁还在南堤。食堂在等他的口信。\n")
	for kind in s.market.holders:
		logview.add_text("%s原件在%s手里。\n" % [s.inv.info(kind).name,s.market.holders[kind]])
	if s.market.flags.get("reunion",false): logview.add_text("小满再也不用把那份饭收到打烊了。\n")
	if not s.tao and not s.note: logview.add_text(s.copy["shop.dawn"]+"\n")
	logview.push_color(T.MINT)
	logview.add_text("\n流水\n")
	logview.pop()
	var records: Array = s.day.log.duplicate()
	records.reverse()
	for entry in records: logview.add_text(entry+"\n")
