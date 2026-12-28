extends RefCounted
## 街头交谈保留两人的站位。画像与当前发言在同侧，只有听完的内容才出现在上一句。
const Contacts=preload("res://shop/street_contacts.gd")
const Faces=preload("res://world/cast_faces.gd")
const T=preload("res://ui/theme.gd")
const Reading=preload("res://ui/reading.gd")
const Charcoal=preload("res://ui/charcoal.gd")
const Portrait=preload("res://ui/street_portrait.gdshader")
const FirstDay=preload("res://art/portraits.png")
const LINE:=Color("e6e4db")
const LOW:=Color("b9c2c4")
const ASK:="八十？就这一瓶？"

static func render(p,key:String) -> void:
	var s=p.s
	var contact:Dictionary=s.local_trade.BONDS[key]
	var first:bool=not Contacts.knows_address(s,key)
	var replies:=[["street_accept","地址写这儿吧。" if first else "我记着呢。"],["back","我先走了。"]]
	_show(p,contact.partner,Contacts.Cast.name_for(contact.partner),contact.name,Contacts.line(s,key),replies)

static func stall(p,price:bool) -> void:
	var replies:=[["stall_ask",ASK],["back","我就看看。"]]
	var body:="清水，一瓶八十。\n要是洗衣服，后头那桶随便舀。"
	if price:
		body="昨儿打上来的全是锈水。\n从北岸驮这几瓶，得蹬半天车。\n西巷连个卖水的都没了。下夜班的还得往这儿跑。"
		replies=[["stall_decide","西巷？我家楼下倒是空着。"],["back","我再转转。"]]
	_show(p,"vendor","卖水人","港湾街",body,replies,"老雷　"+ASK if price else "")

static func _show(p,who:String,speaker:String,place:String,body:String,options:Array,prior:="") -> void:
	var left:bool=p.get_meta("speaker_left",false)
	var px:=T.px(24)
	var step:=T.px(37)
	var w:=610 if p.large_type else 554
	var rows:=Reading.rows(body,w,px)
	var height:=step*rows.size()
	var x:=78 if left else 1600-78-w
	var offset:=0 if left else x-147
	p._area(0,0,1600,900)
	p.card.set_meta("own_surface",true)
	var paper:=ColorRect.new()
	p.card.add_child(paper)
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	paper.position.x=offset
	paper.size=Vector2(w+225,900)
	var veil:=ShaderMaterial.new()
	veil.shader=Portrait
	veil.set_shader_parameter("backdrop",true)
	veil.set_shader_parameter("left",left)
	veil.set_shader_parameter("density",.995 if p.deep_ink else .936)
	paper.material=veil
	var rise:=58 if prior!="" else 0
	var action_h:=T.px(59)
	var start:=clampi(806-height-rise-action_h*options.size()-62,222,365)
	_portrait(p,who,x,start,speaker,place)
	if prior!="": p._label(prior,x,start,w,rise,T.px(20),LOW).add_theme_font_override("font",T.story())
	var words:Label=p._label("\n".join(rows),x,start+rise,w,height,px,LINE)
	Reading.typeset(words,px,step)
	var line_y:=start+height+rise+22
	var rule:=Node2D.new()
	p.card.add_child(rule)
	rule.draw.connect(func(): Charcoal.line(rule,Vector2(x,line_y),Vector2(x+w,line_y-2),Color(LINE,.48),1.25))
	for i in options.size():
		var act:String=options[i][0]
		var title:String=options[i][1]
		var y:=line_y+20+i*action_h
		var b:Button=p._btn("",act,x,y,w,false,action_h)
		b.set_meta("custom_focus",true)
		b.accessibility_name=title
		var answer:Label=p._label(title,x+62,y,w-62,action_h,T.px(22),LINE)
		answer.add_theme_font_override("font",T.story())
		var n:Label=p._label(str(i+1)+".",x+13,y,48,action_h,T.px(21),LOW)
		n.visible=p.show_keys
		_choice(b,answer,n)
		if i==0: b.grab_focus()
		p.shortcuts[KEY_1+i]=act
	p.shortcuts[p.KeyMap.key(KEY_E)]=options[0][0]

static func _choice(b:Button,answer:Label,n:Label) -> void:
	b.draw.connect(func():
		var selected:=b.has_focus() or b.is_hovered()
		answer.modulate=Color.WHITE if selected else Color(.73,.78,.79)
		n.modulate=answer.modulate
		if selected:
			var tip:=Vector2(0,b.size.y*.5)
			Charcoal.line(b,tip-Vector2(14,10),tip,LINE,2.4)
			Charcoal.line(b,tip,tip-Vector2(15,-10),LINE,2.4))

static func _portrait(p,who:String,x:int,start:int,speaker:String,place:String) -> void:
	var sheet:Texture2D=FirstDay if who=="vendor" else Faces.PAINT
	var crop:=Rect2(1184,0,590,887) if who=="vendor" else Faces.crop(who)
	var head:=Node2D.new()
	p.card.add_child(head)
	var h:=minf(start-47.,291.)
	var w:=h*crop.size.x/crop.size.y
	var dest:=Rect2(x,start-19.-h,w,h)
	var paint:=ShaderMaterial.new()
	paint.shader=Portrait
	var size:=sheet.get_size()
	paint.set_shader_parameter("window",Vector4(crop.position.x/size.x,crop.position.y/size.y,crop.size.x/size.x,crop.size.y/size.y))
	head.material=paint
	head.draw.connect(func(): head.draw_texture_rect_region(sheet,dest,crop))
	var nx:=x+roundi(w)+24
	p._label(speaker,nx,start-173,344,80,T.px(32),LINE).add_theme_font_override("font",T.story())
	p._label(place,nx+1,start-96,344,52,T.px(20),LOW)
