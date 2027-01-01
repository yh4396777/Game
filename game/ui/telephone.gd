extends Control
## The key caps, display and contact pages share one coordinate space.
const T = preload("res://ui/theme.gd")
const Icons = preload("res://ui/icons.gd")
const Phone = preload("res://shop/terminal.gd")
const Plate = preload("res://art/terminal.png")
const Ink := T.PEN
const Pen := Color("202937")
const KEYS := "123456789*0#"
var host
var digits := ""
var connected := false
var display: Label
var line := ""

func setup(p) -> void:
	host=p
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_IGNORE
	digits=p.arg
	connected=digits in Phone.contacts()
	_build()

func _draw() -> void:
	draw_texture_rect(Plate,Rect2(0,0,1600,900),false,Color("d6d9dc"))
	for x in [1073,1324]:
		for i in 12:
			draw_line(Vector2(x,268+i*31),Vector2(x+196,268+i*31),Color("3326233b"),1,true)
	if connected:
		var area:=Rect2(916,132,657,635) if T.large else Rect2(984,214,599,466)
		T.shade(self,area.grow(80),Vector2(.47,.48),.7)
		T.carbon(self,area,.985 if host.deep_ink else .945)
		if Phone.contacts()[digits].stock:
			T.text(self,T.money(host.s.day.cash),1323,222 if T.large else 291,T.px(22),T.GOLD,208,HORIZONTAL_ALIGNMENT_RIGHT)
	if not connected:
		draw_line(Vector2(1074,233),Vector2(1268,233),Color("59362e"),2)
		draw_line(Vector2(1324,233),Vector2(1519,233),Color("59362e"),2)
	T.carbon(self,Rect2(561,705,353,76),.84)

func _label(text: String,r: Rect2,px: int,tint: Color) -> Label:
	var l:=T.label(self,text,r,px,tint,HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	return l

func _button(text: String,r: Rect2,id: String,px: int,ink:=false) -> Button:
	var b:=T.button(self,text,r,_act.bind(id),false,px)
	if ink:
		for k in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
			b.add_theme_color_override(k,Pen if k=="font_color" else Color("4f1414"))
		b.add_theme_stylebox_override("hover",T.box(Color("f6ecd948")))
		var mark:=T.box(Color("f6ecd974"))
		mark.border_width_bottom=2
		mark.border_color=Color("682e23")
		b.add_theme_stylebox_override("focus",mark)
	if not id.begins_with("key") or not connected: host._choices.append(b)
	b.set_meta("intent",id)
	b.mouse_entered.connect(host._hover.bind(b))
	b.focus_entered.connect(host._focus_tick)
	return b

func _build() -> void:
	var px:=T.px(22)
	display=_label("",Rect2(605,184,258,81),T.px(28),Ink)
	_update()
	for i in KEYS.length():
		var r:=Rect2(616+(i%3)*86,367+floori(i/3.)*81,65,66)
		var key:=KEYS[i]
		var b:=_button(key,r,"key"+key,T.px(30),true)
		if connected: b.disabled=true
		b.accessibility_name={"*":"退格","#":"拨打"}.get(key,key)
	_button("挂断",Rect2(745,712,150,59),"hang",px)
	if not connected:
		_button("拨打",Rect2(573,712,150,59),"dial",px)
		for i in 6:
			var code: String="0"+str(i+1)
			var x:=1061+253*floori(i/3.)
			var y:=257+124*(i%3)
			var entry: Dictionary=Phone.contacts()[code]
			var b:=_button("",Rect2(x,y,222,98),code,22,true)
			b.accessibility_name=code+" "+entry.name
			_label(code,Rect2(x,y+3,222,38),px,Color("622d20"))
			var name_line:=_label(entry.name,Rect2(x-3,y+40,228,60),T.px(18),Pen)
			name_line.add_theme_font_override("font",T.story())
		if T.hints:
			_label("＊ 退格",Rect2(1061,183,222,48),T.px(18),Ink)
			_label("＃ 拨打",Rect2(1316,183,221,48),T.px(18),Ink)
	else:
		_button("通讯录",Rect2(573,712,150,59),"book",px)
		var person: Dictionary=Phone.contacts()[digits]
		var x:=956 if T.large else 1031
		var top:=167 if T.large else 244
		var width:=1534-x
		var name_text:=T.label(self,person.name,Rect2(x,top,365,70),T.px(26))
		name_text.add_theme_font_override("font",T.story())
		var phrase:=T.label(self,person.line,Rect2(x,top+69,width,134 if T.large else 92),px,T.SOFT)
		phrase.add_theme_font_override("font",T.story())
		phrase.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if digits=="05":
			_button("查看船期和托运柜",Rect2(x,460,width,70),"freight",px)
			if host.s.market.partner_count(host.s)>0:
				_button("街坊批购　%d" % host.s.market.partner_count(host.s),Rect2(x,554,width,70),"buyers",px)
		var y:=383 if T.large else 413
		var h:=110 if T.large else 74
		for kind in person.stock:
			var offer:=Phone.quote(host.s,digits,kind)
			var info: Dictionary=host.s.inv.info(kind)
			var b:=_button("",Rect2(x-5,y,width+10,h),"order"+kind,px)
			var status: String="进一件　"+T.money(-offer.price) if offer.reason=="" else offer.reason
			b.accessibility_name="%s　品质 %d　%s"%[info.name,offer.q,status]
			b.disabled=offer.reason!=""
			if b.disabled:
				b.focus_mode=Control.FOCUS_NONE
				b.accessibility_name+="　"+T.money(offer.price)
				T.label(self,T.money(offer.price),Rect2(x+width-257,y,257,h*.48),T.px(18),T.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
			b.draw.connect(_product.bind(b,kind))
			var w:=width-313
			T.label(self,info.name,Rect2(x+76,y,w,h*.53),px)
			T.label(self,"品质 %d"%offer.q,Rect2(x+76,y+h*.5,w,h*.48),T.px(T.CAPTION),T.SOFT)
			T.label(self,status,Rect2(x+width-237,y+h*(.45 if b.disabled else 0.),237,h*(.55 if b.disabled else 1.)),T.px(18),T.SOFT if b.disabled else T.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
			y+=h+4

func _product(b:Button,kind:String) -> void:
	Icons.draw_item(b,kind,Rect2(17,(b.size.y-54.)*.5,54,54))

func _update() -> void:
	display.text=line if line!="" else ("接通  "+digits if connected else (digits+"  _" if digits.length()<2 else digits))

func _act(id: String) -> void:
	if not is_inside_tree(): return
	if not id.begins_with("order"): host.sound.cue("dial")
	if id=="hang": host.command.emit("back")
	elif id=="book": host.command.emit("phone")
	elif id=="freight": host.command.emit("market/freight")
	elif id=="buyers": host.command.emit("market/buyers")
	elif id.begins_with("order"):
		host.command.emit("order_call/"+digits+":"+id.substr(5)+":"+str(host.s.day.day))
	elif not connected:
		line=""
		if id=="dial" or id=="key#":
			if Phone.contacts().has(digits): host.command.emit("phone/"+digits)
			else: line="查无此号"
		elif id=="key*": digits=digits.left(-1)
		elif id.begins_with("key"): digits=("" if digits.length()>=2 else digits)+id.right(1)
		else: digits=id
		_update()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	var k: int=event.keycode
	if connected: return
	var id:=""
	if k>=KEY_0 and k<=KEY_9: id="key"+str(k-KEY_0)
	elif k>=KEY_KP_0 and k<=KEY_KP_9: id="key"+str(k-KEY_KP_0)
	elif k in [KEY_ASTERISK,KEY_KP_MULTIPLY,KEY_BACKSPACE]: id="key*"
	if event.unicode==42: id="key*"
	if event.unicode==35 or k==KEY_NUMBERSIGN: id="dial"
	if k in [KEY_ENTER,KEY_KP_ENTER] and not get_viewport().gui_get_focus_owner(): id="dial"
	if id=="": return
	get_viewport().set_input_as_handled()
	get_viewport().gui_release_focus()
	_act(id)
